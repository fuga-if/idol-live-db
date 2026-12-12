//! 自分の記録 (user_marks: 参加・お気に入り・回収・所有・メモ・担当・座席・習熟度…) を
//! アカウントで同期する規則。アプリ (iOS・Android) と Web が同じ API (`POST /me/marks/sync`) を使う。
//!
//! - 1 行の鍵は (entity_type, entity_id, kind)。行は消さない (外したマークは bool が false・文字が空の行)。
//!   なので「外した」も普通の書き換えとして運べ、墓標を別に持たなくてよい。
//! - 新しい方が勝つ (updated_at の時刻で比べる)。時刻の書き方は端末で違う
//!   (iOS は秒まで、Android は Instant の可変桁) ので、送るときは必ず [`wire_time`] で
//!   ミリ秒 3 桁の UTC に揃える。API はこの形だけを受け取り、文字列のまま比べる。
//! - kind は canonical (iOS 表記)。Android は送る前と受けた後に `backup_kind_to_*` で変える。
//! - 収支 (expenses) は端末だけに置く方針なので、ここでは扱わない。

use chrono::{DateTime, NaiveDateTime, SecondsFormat, Utc};
use serde::{Deserialize, Serialize};

use crate::domain::backup_summary::{is_meaningful_mark, BackupUserMarkRecord};

/// 1 回の同期で送る行の上限 (API と同じ)。超える分は次の呼び出しで送る。
pub const MARK_SYNC_MAX_CHANGES: usize = 500;

/// 時刻が読めない行の時刻 (いちばん古い扱い。どの記録にも負ける)。
const EPOCH_WIRE: &str = "1970-01-01T00:00:00.000Z";

/// 端末の updated_at をミリ秒に。読めなければ None。
pub fn parse_time(s: &str) -> Option<i64> {
    let t = s.trim();
    if let Ok(d) = DateTime::parse_from_rfc3339(t) {
        return Some(d.with_timezone(&Utc).timestamp_millis());
    }
    // タイムゾーンの無い "YYYY-MM-DD HH:MM:SS" (SQLite の datetime) は UTC とみなす。
    for f in ["%Y-%m-%d %H:%M:%S%.f", "%Y-%m-%dT%H:%M:%S%.f"] {
        if let Ok(n) = NaiveDateTime::parse_from_str(t, f) {
            return Some(n.and_utc().timestamp_millis());
        }
    }
    None
}

/// 送るときの時刻の形 (`2026-12-13T03:45:00.000Z`)。読めない時刻は 1970 年にする。
pub fn wire_time(s: &str) -> String {
    match parse_time(s).and_then(DateTime::<Utc>::from_timestamp_millis) {
        Some(d) => d.to_rfc3339_opts(SecondsFormat::Millis, true),
        None => EPOCH_WIRE.to_string(),
    }
}

/// `a` が `b` より新しいか (読めない時刻はいちばん古い)。
pub fn is_newer(a: &str, b: &str) -> bool {
    parse_time(a).unwrap_or(i64::MIN) > parse_time(b).unwrap_or(i64::MIN)
}

fn same_key(a: &BackupUserMarkRecord, b: &BackupUserMarkRecord) -> bool {
    a.entity_type == b.entity_type && a.entity_id == b.entity_id && a.kind == b.kind
}

/// 送る行を選んだ結果。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct MarkPushPlan {
    /// 送る行の添字 (入力順、多くても [`MARK_SYNC_MAX_CHANGES`])。
    pub indices: Vec<u32>,
    /// 送り終えたら覚えておく印 (次はこれより新しい行だけを送る)。送るものが無ければ今の印のまま。
    pub watermark: Option<String>,
    /// まだ送り残しがある (上限で切った)。同じ印でもう 1 回呼ぶ。
    pub more: bool,
}

/// 端末の行のうち、前回送った印 (`watermark`) より後に書き換わった行を選ぶ。
/// 印が無い (初めて・別のアカウントに入った) ときは、付いている行だけを全部送る
/// (外した行は送っても相手に何も足さないので、初回は省く)。
///
/// 印は `now_ms` (この端末の今) より先へは進めない。時計が進んだ別の端末の行を受けて
/// 書いたとき、その未来の時刻まで印が飛ぶと、この端末でその後に付けた記録が送られなくなる。
pub fn rows_to_push(rows: &[BackupUserMarkRecord], watermark: Option<&str>, now_ms: i64) -> MarkPushPlan {
    let mark = watermark.and_then(parse_time);
    let mut picked: Vec<(i64, u32)> = rows
        .iter()
        .enumerate()
        .filter_map(|(i, r)| {
            let t = parse_time(&r.updated_at).unwrap_or(0);
            let take = match mark {
                Some(m) => t > m,
                None => is_meaningful_mark(r),
            };
            take.then_some((t, i as u32))
        })
        .collect();
    // 古い順に送る (上限で切ったとき、印を「送り終えた所」まで進めるため)。
    picked.sort();
    let more = picked.len() > MARK_SYNC_MAX_CHANGES;
    picked.truncate(MARK_SYNC_MAX_CHANGES);
    let next = picked
        .last()
        .map(|(t, _)| (*t).min(now_ms).max(mark.unwrap_or(i64::MIN)))
        .and_then(DateTime::<Utc>::from_timestamp_millis)
        .map(|d| d.to_rfc3339_opts(SecondsFormat::Millis, true));
    MarkPushPlan {
        indices: picked.into_iter().map(|(_, i)| i).collect(),
        watermark: next.or_else(|| watermark.map(str::to_string)),
        more,
    }
}

/// 受け取った行のうち、端末に書くべき行の添字。端末に無い鍵は付いている行だけ、
/// 有る鍵は受け取った方が新しいときだけ書く (同じ時刻なら端末のまま)。
pub fn rows_to_apply(local: &[BackupUserMarkRecord], remote: &[BackupUserMarkRecord]) -> Vec<u32> {
    remote
        .iter()
        .enumerate()
        .filter(|(_, r)| match local.iter().find(|l| same_key(l, r)) {
            Some(l) => is_newer(&r.updated_at, &l.updated_at),
            None => is_meaningful_mark(r),
        })
        .map(|(i, _)| i as u32)
        .collect()
}

// ---------------------------------------------------------------------------
// API とのやりとり (JSON は camelCase)
// ---------------------------------------------------------------------------

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
#[serde(rename_all = "camelCase")]
struct WireMark {
    entity_type: String,
    entity_id: String,
    kind: String,
    bool_value: bool,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    text_value: Option<String>,
    updated_at: String,
}

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
struct WireRequest<'a> {
    #[serde(skip_serializing_if = "Option::is_none")]
    since: Option<i64>,
    #[serde(skip_serializing_if = "Option::is_none")]
    page: Option<&'a str>,
    changes: Vec<WireMark>,
}

/// `POST /me/marks/sync` の本体。`since` は前回の `cursor` (初回は None で全部)、
/// `page` は前の応答の `next` (続きを読むとき)。時刻は [`wire_time`] に揃えて送る。
pub fn request_json(changes: &[BackupUserMarkRecord], since: Option<i64>, page: Option<&str>) -> String {
    let changes = changes
        .iter()
        .map(|r| WireMark {
            entity_type: r.entity_type.clone(),
            entity_id: r.entity_id.clone(),
            kind: r.kind.clone(),
            bool_value: r.bool_value,
            text_value: r.text_value.clone(),
            updated_at: wire_time(&r.updated_at),
        })
        .collect();
    serde_json::to_string(&WireRequest { since, page, changes }).unwrap_or_else(|_| "{}".into())
}

/// `POST /me/marks/sync` の応答。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct MarkSyncResponse {
    /// アカウントの行 (`since` 以降に書き換わったもの)。そのまま [`rows_to_apply`] に渡す。
    pub marks: Vec<BackupUserMarkRecord>,
    /// 続きがあるときの印。同じ `since` と一緒に `page` に入れてもう 1 回呼ぶ。
    pub next: Option<String>,
    /// 読み終えたら覚えておく位置 (次の `since`)。
    pub cursor: Option<i64>,
}

/// 応答を読む。読めなければ None (同期しなかったことにする)。
pub fn parse_response(json: &str) -> Option<MarkSyncResponse> {
    #[derive(Deserialize)]
    struct R {
        marks: Vec<WireMark>,
        #[serde(default)]
        next: Option<String>,
        #[serde(default)]
        cursor: Option<i64>,
    }
    let r: R = serde_json::from_str(json).ok()?;
    Some(MarkSyncResponse {
        marks: r
            .marks
            .into_iter()
            .map(|m| BackupUserMarkRecord {
                entity_type: m.entity_type,
                entity_id: m.entity_id,
                kind: m.kind,
                bool_value: m.bool_value,
                text_value: m.text_value,
                updated_at: m.updated_at,
            })
            .collect(),
        next: r.next,
        cursor: r.cursor,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    /// テストの「今」(どの行より後)。
    const NOW: i64 = 4_000_000_000_000;

    fn mark(kind: &str, b: bool, text: Option<&str>, at: &str) -> BackupUserMarkRecord {
        BackupUserMarkRecord {
            entity_type: "show".into(),
            entity_id: "s1".into(),
            kind: kind.into(),
            bool_value: b,
            text_value: text.map(Into::into),
            updated_at: at.into(),
        }
    }

    #[test]
    fn time_is_normalized_across_platforms() {
        // iOS (秒まで)・Android (Instant の可変桁)・SQLite の datetime が同じ形になる。
        assert_eq!(wire_time("2026-12-13T03:45:00Z"), "2026-12-13T03:45:00.000Z");
        assert_eq!(wire_time("2026-12-13T03:45:00.123456Z"), "2026-12-13T03:45:00.123Z");
        assert_eq!(wire_time("2026-12-13T12:45:00+09:00"), "2026-12-13T03:45:00.000Z");
        assert_eq!(wire_time("2026-12-13 03:45:00"), "2026-12-13T03:45:00.000Z");
        assert_eq!(wire_time("きのう"), EPOCH_WIRE);
        // 文字列のままだと "00Z" と "00.500Z" の大小が逆になる。時刻で比べる。
        assert!(is_newer("2026-12-13T03:45:00.500Z", "2026-12-13T03:45:00Z"));
        assert!(!is_newer("壊れた", "2026-01-01T00:00:00Z"));
    }

    #[test]
    fn first_push_sends_only_set_marks() {
        let rows = vec![
            mark("attended", true, Some("live"), "2026-12-01T00:00:00Z"),
            mark("favorite", false, None, "2026-12-02T00:00:00Z"),
            mark("mastery", false, Some("3"), "2026-12-03T00:00:00Z"),
        ];
        let p = rows_to_push(&rows, None, NOW);
        assert_eq!(p.indices, vec![0, 2]);
        assert_eq!(p.watermark.as_deref(), Some("2026-12-03T00:00:00.000Z"));
        assert!(!p.more);
    }

    #[test]
    fn later_pushes_send_changes_after_watermark_including_unmarks() {
        let rows = vec![
            mark("attended", true, None, "2026-12-01T00:00:00Z"),
            mark("favorite", false, None, "2026-12-05T00:00:00Z"),
        ];
        let p = rows_to_push(&rows, Some("2026-12-03T00:00:00.000Z"), NOW);
        assert_eq!(p.indices, vec![1]);
        let none = rows_to_push(&rows, Some("2026-12-06T00:00:00.000Z"), NOW);
        assert!(none.indices.is_empty());
        assert_eq!(none.watermark.as_deref(), Some("2026-12-06T00:00:00.000Z"));
    }

    #[test]
    fn push_is_chunked_oldest_first() {
        // 新しい順に並んでいても、古い方から上限まで送る。
        let n = MARK_SYNC_MAX_CHANGES + 3;
        let rows: Vec<_> = (0..n)
            .map(|i| {
                let mut m = mark("favorite", true, None, "");
                m.entity_id = format!("e{i}");
                let t = DateTime::<Utc>::from_timestamp(1_800_000_000 + (n - i) as i64, 0).unwrap();
                m.updated_at = t.to_rfc3339_opts(SecondsFormat::Secs, true);
                m
            })
            .collect();
        let p = rows_to_push(&rows, None, NOW);
        assert!(p.more);
        assert_eq!(p.indices.len(), MARK_SYNC_MAX_CHANGES);
        // 残った 3 行は印より新しいので、次の呼び出しで送られる。
        let rest = rows_to_push(&rows, p.watermark.as_deref(), NOW);
        assert_eq!(rest.indices.len(), 3);
        assert!(!rest.more);
    }

    #[test]
    fn watermark_never_runs_ahead_of_this_device() {
        // 時計が 1 時間進んだ端末から来た行を書いた。印は今で止め、その後の自分の記録を送れるようにする。
        let now = parse_time("2026-12-13T00:00:00Z").unwrap();
        let rows = vec![mark("favorite", true, None, "2026-12-13T01:00:00Z")];
        let p = rows_to_push(&rows, Some("2026-12-12T00:00:00.000Z"), now);
        assert_eq!(p.watermark.as_deref(), Some("2026-12-13T00:00:00.000Z"));
        let mine = vec![rows[0].clone(), mark("attended", true, None, "2026-12-13T00:10:00Z")];
        assert_eq!(rows_to_push(&mine, p.watermark.as_deref(), now + 600_001).indices.len(), 2);
    }

    #[test]
    fn apply_newer_remote_only() {
        let local = vec![mark("attended", true, Some("live"), "2026-12-05T00:00:00Z")];
        let remote = vec![
            // 別の端末で外した (新しい) → 書く
            mark("attended", false, None, "2026-12-06T00:00:00.000Z"),
            // 端末に無い外した行 → 書かない
            mark("favorite", false, None, "2026-12-06T00:00:00.000Z"),
            // 端末に無い付いた行 → 書く
            mark("owned", true, None, "2026-12-01T00:00:00.000Z"),
        ];
        assert_eq!(rows_to_apply(&local, &remote), vec![0, 2]);
        // 同じ時刻・古い → 端末のまま
        let old = vec![mark("attended", false, None, "2026-12-05T00:00:00.000Z")];
        assert!(rows_to_apply(&local, &old).is_empty());
    }

    #[test]
    fn wire_round_trip() {
        let json = request_json(&[mark("note", false, Some("最高"), "2026-12-13T03:45:00Z")], Some(42), None);
        assert!(json.contains(r#""since":42"#));
        assert!(json.contains(r#""updatedAt":"2026-12-13T03:45:00.000Z""#));
        assert!(json.contains(r#""textValue":"最高""#));
        let r = parse_response(
            r#"{"marks":[{"entityType":"show","entityId":"s1","kind":"attended","boolValue":true,"textValue":"live","updatedAt":"2026-12-13T03:45:00.000Z"}],"next":null,"cursor":99}"#,
        )
        .unwrap();
        assert_eq!(r.marks.len(), 1);
        assert_eq!(r.cursor, Some(99));
        assert!(r.next.is_none());
        assert!(parse_response("壊れた").is_none());
    }
}
