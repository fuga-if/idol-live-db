//! 折ったサイリウム (UO・UW…) の本数の記録。純粋ロジック。
//!
//! 参加した公演のセトリの 1 行 (= その披露) ごとに、**色ごとの本数**を持つ。
//! 回収・参加と同じ端末ローカルの記録で、保存先は `user_marks`
//! (`entity_type = "setlist_item"`, `kind = "glowsticks"`) の `text_value`。
//!
//! # 保存の形
//!
//! `orange:3,white:1` のように `色のキー:本数` を `,` でつなぐ。並びは [`GLOWSTICK_KINDS`] の順で、
//! 0 本の色は書かない。1 色も残らなければ `None` (= マークごと外す)。
//! キーは英字で持つので、画面の呼び名 (`UO` など) を変えても記録は迷子にならない。
//!
//! **知らないキーは消さない。** 新しい版が色を足したあと古い端末で数を直しても、
//! その色の記録が消えないよう、読めなかったものは書くときに後ろへ残す
//! ([`crate::domain::attendance`] の知らない形態と同じ約束)。
//!
//! # ここに置くもの
//!
//! 色の一覧と並び・読み書き・足し引き (上限と下限)・表記・公演と全体の集計。
//! 区切りや丸めや並びを各 OS に書くと、同じ記録が端末ごとに違う字になる。

use std::collections::HashMap;

use crate::domain::display_language::{tr, trf};
use crate::domain::snapshot::Snapshot;

/// 1 色・1 行に記録できる本数の上限。打ち間違いの桁あふれを止めるだけの値。
pub const GLOWSTICK_MAX_PER_KIND: u32 = 99;

/// 行を引いてひと手間で足す色。いちばん多く折られる UO。
pub const GLOWSTICK_QUICK_KIND: &str = "orange";

/// `user_marks.entity_type`。
pub const GLOWSTICK_ENTITY_TYPE: &str = "setlist_item";
/// `user_marks.kind`。
pub const GLOWSTICK_MARK_KIND: &str = "glowsticks";

const SEPARATOR: char = ',';
const PAIR: char = ':';

/// サイリウムの種類 1 つ。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct GlowstickKind {
    /// 保存するキー (英字)。
    pub key: String,
    /// 行や集計に出す短い呼び名 (`UO`)。
    pub short_label: String,
    /// 選ぶ画面に出す名前 (`ウルトラオレンジ`)。
    pub name: String,
    /// 光の色 (`0xRRGGBB`)。ペンライトの棒の色に使う。
    pub rgb: u32,
}

/// 種類の定義。並びが画面と保存の並び。
/// 色の値はペンラ芸の決まった色 ([`crate::domain::lyric_penlight`]) と揃える。
const KINDS: [(&str, &str, &str, u32); 8] = [
    ("orange", "UO", "ウルトラオレンジ", 0xFF6A00),
    ("white", "UW", "ウルトラホワイト", 0xFFFFFF),
    ("blue", "UB", "ウルトラブルー", 0x1E50FF),
    ("green", "グリーン", "グリーン", 0x2DBE3C),
    ("yellow", "イエロー", "イエロー", 0xFFE100),
    ("pink", "ピンク", "ピンク", 0xFF4FA0),
    ("red", "レッド", "レッド", 0xE60012),
    ("purple", "パープル", "パープル", 0x9B3CE6),
];

/// 種類の一覧 (画面に並べる順)。
pub fn glowstick_kinds() -> Vec<GlowstickKind> {
    KINDS
        .iter()
        .map(|&(key, short_label, name, rgb)| GlowstickKind {
            key: key.into(),
            short_label: tr(short_label).into(),
            name: tr(name).into(),
            rgb,
        })
        .collect()
}

/// 1 色ぶんの本数。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct GlowstickCount {
    pub kind: GlowstickKind,
    pub count: u32,
}

fn kind_position(key: &str) -> Option<usize> {
    KINDS.iter().position(|(k, ..)| *k == key)
}

/// `text_value` を (キー, 本数) に読む。壊れた欠片 (数でない・0) は読み飛ばす。
/// 同じキーが 2 度出たら先のものを使う。
fn parse_pairs(text_value: Option<&str>) -> Vec<(String, u32)> {
    let mut out: Vec<(String, u32)> = Vec::new();
    for token in text_value.unwrap_or("").split(SEPARATOR) {
        let Some((key, n)) = token.split_once(PAIR) else { continue };
        let key = key.trim();
        let Ok(n) = n.trim().parse::<u32>() else { continue };
        if key.is_empty() || n == 0 || out.iter().any(|(k, _)| k == key) {
            continue;
        }
        out.push((key.to_string(), n.min(GLOWSTICK_MAX_PER_KIND)));
    }
    out
}

/// (キー, 本数) → `text_value`。知る色は定義の順、知らない色は出てきた順で後ろ。
fn write_pairs(pairs: &[(String, u32)]) -> Option<String> {
    let mut known: Vec<&(String, u32)> = pairs.iter().filter(|(k, n)| *n > 0 && kind_position(k).is_some()).collect();
    known.sort_by_key(|(k, _)| kind_position(k));
    let unknown = pairs.iter().filter(|(k, n)| *n > 0 && kind_position(k).is_none());
    let parts: Vec<String> = known.into_iter().chain(unknown).map(|(k, n)| format!("{k}{PAIR}{n}")).collect();
    (!parts.is_empty()).then(|| parts.join(&SEPARATOR.to_string()))
}

/// `text_value` → 知る色の本数 (定義の順・0 本は含めない)。
pub fn glowstick_counts(text_value: Option<&str>) -> Vec<GlowstickCount> {
    let pairs = parse_pairs(text_value);
    glowstick_kinds()
        .into_iter()
        .filter_map(|kind| {
            let count = pairs.iter().find(|(k, _)| *k == kind.key)?.1;
            Some(GlowstickCount { kind, count })
        })
        .collect()
}

/// 1 色の本数を `count` にしたあとの `text_value`。`None` ならマークごと外す。
/// 知らない色のキーは書かない (選べない色を増やさない)。上限は [`GLOWSTICK_MAX_PER_KIND`]。
pub fn glowstick_set(current: Option<&str>, kind: &str, count: u32) -> Option<String> {
    let mut pairs = parse_pairs(current);
    if kind_position(kind).is_none() {
        return write_pairs(&pairs);
    }
    pairs.retain(|(k, _)| k != kind);
    pairs.push((kind.to_string(), count.min(GLOWSTICK_MAX_PER_KIND)));
    write_pairs(&pairs)
}

/// 1 色の本数を `delta` だけ動かしたあとの `text_value` (0 本より下にはしない)。
pub fn glowstick_add(current: Option<&str>, kind: &str, delta: i32) -> Option<String> {
    let now = parse_pairs(current).into_iter().find(|(k, _)| k == kind).map_or(0, |(_, n)| n);
    let next = (now as i64 + delta as i64).clamp(0, GLOWSTICK_MAX_PER_KIND as i64) as u32;
    glowstick_set(current, kind, next)
}

/// 合計の本数。
pub fn glowstick_total(counts: &[GlowstickCount]) -> u32 {
    counts.iter().map(|c| c.count).sum()
}

/// 「UO 2・UW 1」。1 本も無ければ空。
pub fn glowstick_label(counts: &[GlowstickCount]) -> String {
    counts
        .iter()
        .filter(|c| c.count > 0)
        .map(|c| format!("{} {}", c.kind.short_label, c.count))
        .collect::<Vec<_>>()
        .join(tr("・"))
}

/// 読み上げの文 (「ウルトラオレンジ 2 本、ウルトラホワイト 1 本」)。
pub fn glowstick_accessibility_label(counts: &[GlowstickCount]) -> String {
    let parts: Vec<String> = counts
        .iter()
        .filter(|c| c.count > 0)
        .map(|c| trf("{name} {n} 本", &[("name", &c.kind.name), ("n", &c.count)]))
        .collect();
    if parts.is_empty() {
        tr("折ったサイリウムなし").into()
    } else {
        trf("折ったサイリウム {list}", &[("list", &parts.join(tr("、")))])
    }
}

// ---- 集計 ----

/// アプリから渡す記録 1 行 (`user_marks` の glowsticks 行そのまま)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct GlowstickMark {
    pub setlist_item_id: String,
    pub text_value: Option<String>,
}

/// 本数のまとまり (公演 1 つ・曲 1 つ・全体)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct GlowstickTally {
    pub total: u32,
    /// 定義の順・0 本は含めない。
    pub counts: Vec<GlowstickCount>,
    /// 「UO 10・UW 2」。
    pub label: String,
    pub accessibility_label: String,
}

fn tally_from(sums: &HashMap<String, u32>) -> GlowstickTally {
    let counts: Vec<GlowstickCount> = glowstick_kinds()
        .into_iter()
        .filter_map(|kind| {
            let count = *sums.get(&kind.key)?;
            (count > 0).then_some(GlowstickCount { kind, count })
        })
        .collect();
    GlowstickTally {
        total: glowstick_total(&counts),
        label: glowstick_label(&counts),
        accessibility_label: glowstick_accessibility_label(&counts),
        counts,
    }
}

fn add_into(sums: &mut HashMap<String, u32>, counts: &[GlowstickCount]) {
    for c in counts {
        *sums.entry(c.kind.key.clone()).or_default() += c.count;
    }
}

/// 公演の頭に出す、その公演で折った本数。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct GlowstickShowSummary {
    /// 「折ったサイリウム」。
    pub heading: String,
    pub tally: GlowstickTally,
    /// 1 本以上折った曲の数。
    pub song_count: u32,
    /// 合計の下に添える「8 曲ぶんの合計」。合計の数そのものは `tally.total` を大きく出す。
    pub detail: String,
}

/// 見出しの語。行の段・公演の頭・統計で同じ語を使う。
pub const GLOWSTICK_HEADING: &str = "折ったサイリウム";

/// その公演で折った本数。その公演の行に 1 本も記録が無ければ `None` (頭に何も出さない)。
pub fn glowstick_show_summary(snap: &Snapshot, show_id: &str, marks: &[GlowstickMark]) -> Option<GlowstickShowSummary> {
    let show = *snap.show_index_by_id.get(show_id)?;
    let mut sums: HashMap<String, u32> = HashMap::new();
    let mut song_count = 0u32;
    for mark in marks {
        let Some(&item) = snap.setlist_item_index_by_id.get(mark.setlist_item_id.as_str()) else { continue };
        if snap.setlist_items[item as usize].show != show {
            continue;
        }
        let counts = glowstick_counts(mark.text_value.as_deref());
        if counts.is_empty() {
            continue;
        }
        song_count += 1;
        add_into(&mut sums, &counts);
    }
    let tally = tally_from(&sums);
    (tally.total > 0).then(|| GlowstickShowSummary {
        heading: tr(GLOWSTICK_HEADING).into(),
        detail: trf("{n} 曲ぶんの合計", &[("n", &song_count)]),
        tally,
        song_count,
    })
}

/// 統計の 1 曲。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct GlowstickSongStat {
    pub song_id: String,
    pub title: String,
    pub artwork_url: Option<String>,
    pub brand_id: Option<String>,
    pub tally: GlowstickTally,
    /// 折った披露の数 (公演をまたいで何回折ったか)。
    pub performance_count: u32,
}

/// 統計の画面 1 つ分。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct GlowstickStats {
    pub heading: String,
    pub tally: GlowstickTally,
    /// 1 本以上折った公演の数。
    pub show_count: u32,
    /// 合計の下に添える「3 公演ぶんの合計」。
    pub detail: String,
    /// 折った本数の多い曲 (同数は折った披露の多い順 → 曲名順)。
    pub top_songs: Vec<GlowstickSongStat>,
}

/// これまでに折った本数の統計。マスタに無い行 (消えたセトリ) の記録は数えない。
/// 1 本も無ければ `None`。
pub fn glowstick_stats(snap: &Snapshot, marks: &[GlowstickMark], top_limit: u32) -> Option<GlowstickStats> {
    let mut total: HashMap<String, u32> = HashMap::new();
    let mut by_song: HashMap<u32, (HashMap<String, u32>, u32)> = HashMap::new();
    let mut shows: std::collections::HashSet<u32> = std::collections::HashSet::new();
    for mark in marks {
        let Some(&item) = snap.setlist_item_index_by_id.get(mark.setlist_item_id.as_str()) else { continue };
        let counts = glowstick_counts(mark.text_value.as_deref());
        if counts.is_empty() {
            continue;
        }
        let row = &snap.setlist_items[item as usize];
        shows.insert(row.show);
        add_into(&mut total, &counts);
        let entry = by_song.entry(row.song).or_default();
        add_into(&mut entry.0, &counts);
        entry.1 += 1;
    }
    let tally = tally_from(&total);
    if tally.total == 0 {
        return None;
    }
    let mut top_songs: Vec<GlowstickSongStat> = by_song
        .into_iter()
        .map(|(song, (sums, performance_count))| {
            let s = &snap.songs[song as usize];
            GlowstickSongStat {
                song_id: s.id.clone(),
                title: s.title.clone(),
                artwork_url: s.artwork_url.clone(),
                brand_id: s.brand_id.clone(),
                tally: tally_from(&sums),
                performance_count,
            }
        })
        .collect();
    top_songs.sort_by(|a, b| {
        b.tally
            .total
            .cmp(&a.tally.total)
            .then(b.performance_count.cmp(&a.performance_count))
            .then_with(|| a.title.cmp(&b.title))
            .then_with(|| a.song_id.cmp(&b.song_id))
    });
    top_songs.truncate(top_limit as usize);
    let show_count = shows.len() as u32;
    Some(GlowstickStats {
        heading: tr(GLOWSTICK_HEADING).into(),
        detail: trf("{n} 公演ぶんの合計", &[("n", &show_count)]),
        tally,
        show_count,
        top_songs,
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::domain::snapshot::{SetlistItem, Show, Song};

    fn keys(counts: &[GlowstickCount]) -> Vec<(String, u32)> {
        counts.iter().map(|c| (c.kind.key.clone(), c.count)).collect()
    }

    #[test]
    fn 読みは定義の順で壊れた欠片を飛ばす() {
        assert!(glowstick_counts(None).is_empty());
        assert!(glowstick_counts(Some("")).is_empty());
        assert_eq!(
            keys(&glowstick_counts(Some("white:1, orange:3,blue:x,green:0,neo:2,orange:9"))),
            vec![("orange".into(), 3), ("white".into(), 1)]
        );
        assert_eq!(keys(&glowstick_counts(Some("orange:500"))), vec![("orange".into(), 99)], "上限で止める");
    }

    #[test]
    fn 足し引きと外す() {
        assert_eq!(glowstick_add(None, "orange", 1), Some("orange:1".into()));
        assert_eq!(glowstick_add(Some("orange:1"), "orange", 1), Some("orange:2".into()));
        assert_eq!(glowstick_add(Some("white:1"), "orange", 1), Some("orange:1,white:1".into()), "定義の順に並ぶ");
        assert_eq!(glowstick_add(Some("orange:1"), "orange", -1), None, "最後の 1 本を引くとマークごと外す");
        assert_eq!(glowstick_add(None, "orange", -1), None, "0 より下にしない");
        assert_eq!(glowstick_add(Some("orange:99"), "orange", 1), Some("orange:99".into()));
        assert_eq!(glowstick_set(Some("orange:3,white:1"), "orange", 0), Some("white:1".into()));
        assert_eq!(glowstick_set(None, "nope", 3), None, "知らない色は書かない");
    }

    #[test]
    fn 知らない色は古い端末で直しても残る() {
        assert_eq!(glowstick_add(Some("neo:2,orange:1"), "orange", 1), Some("orange:2,neo:2".into()));
        assert_eq!(glowstick_set(Some("neo:2,orange:1"), "orange", 0), Some("neo:2".into()));
        assert!(glowstick_counts(Some("neo:2")).is_empty(), "読める色は無い");
    }

    #[test]
    fn 表記() {
        let c = glowstick_counts(Some("orange:2,white:1"));
        assert_eq!(glowstick_label(&c), "UO 2・UW 1");
        assert_eq!(glowstick_total(&c), 3);
        assert_eq!(glowstick_accessibility_label(&c), "折ったサイリウム ウルトラオレンジ 2 本、ウルトラホワイト 1 本");
        assert_eq!(glowstick_label(&[]), "");
    }

    fn show(id: &str) -> Show {
        Show {
            id: id.into(),
            event: 0,
            name: id.into(),
            date: "2025-01-01".into(),
            venue: None,
            venue_city: None,
            start_time: None,
            sort_order: 0,
            performer_type: None,
            venue_id: None,
            hall: None,
            stream_platform: None,
            venue_mode: None,
            has_streaming: None,
            has_live_viewing: None,
        }
    }

    fn item(id: &str, show: u32, song: u32, position: i64) -> SetlistItem {
        SetlistItem { id: id.into(), show, song, position, section: None, notes: None, unit_name: None, kind: None }
    }

    fn snap() -> Snapshot {
        let mut s = Snapshot {
            songs: vec![
                Song { id: "s1".into(), title: "READY!!".into(), ..Song::default() },
                Song { id: "s2".into(), title: "M@STERPIECE".into(), ..Song::default() },
            ],
            shows: vec![show("sh1"), show("sh2")],
            setlist_items: vec![item("a1", 0, 0, 1), item("a2", 0, 1, 2), item("b1", 1, 1, 1)],
            ..Snapshot::default()
        };
        s.show_index_by_id = s.shows.iter().enumerate().map(|(i, x)| (x.id.clone(), i as u32)).collect();
        s.setlist_item_index_by_id = s.setlist_items.iter().enumerate().map(|(i, x)| (x.id.clone(), i as u32)).collect();
        s
    }

    fn mark(id: &str, text: &str) -> GlowstickMark {
        GlowstickMark { setlist_item_id: id.into(), text_value: Some(text.into()) }
    }

    #[test]
    fn 公演の頭はその公演の行だけ数える() {
        let s = snap();
        let marks = vec![mark("a1", "orange:2"), mark("a2", "orange:1,white:1"), mark("b1", "orange:5"), mark("gone", "orange:9")];
        let sum = glowstick_show_summary(&s, "sh1", &marks).unwrap();
        assert_eq!(sum.tally.total, 4);
        assert_eq!(sum.tally.label, "UO 3・UW 1");
        assert_eq!(sum.song_count, 2);
        assert_eq!(sum.detail, "2 曲ぶんの合計");
        assert!(glowstick_show_summary(&s, "sh1", &[mark("b1", "orange:5")]).is_none(), "記録が無ければ出さない");
        assert!(glowstick_show_summary(&s, "nope", &marks).is_none());
    }

    #[test]
    fn 統計は曲ごとに公演をまたいで足す() {
        let s = snap();
        let marks = vec![mark("a1", "orange:2"), mark("a2", "orange:1,white:1"), mark("b1", "orange:5"), mark("gone", "orange:9")];
        let st = glowstick_stats(&s, &marks, 10).unwrap();
        assert_eq!(st.tally.total, 9, "マスタに無い行は数えない");
        assert_eq!(st.show_count, 2);
        assert_eq!(st.detail, "2 公演ぶんの合計");
        assert_eq!(st.top_songs.len(), 2);
        assert_eq!(st.top_songs[0].song_id, "s2");
        assert_eq!(st.top_songs[0].tally.label, "UO 6・UW 1");
        assert_eq!(st.top_songs[0].performance_count, 2);
        assert_eq!(glowstick_stats(&s, &marks, 1).unwrap().top_songs.len(), 1);
        assert!(glowstick_stats(&s, &[], 10).is_none());
    }
}
