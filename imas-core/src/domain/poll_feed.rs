//! お題の一覧 (開催中) の 4 つの並びと、行に添える言葉、順位を伏せたお題の左の絵 (2026-12-25)。
//!
//! fuga「盛り上がっているお題　みたいなところあってもいいかも。ランキング/急上昇/新着/本日締め切り でワンタッチで
//! 切り替えられるようにする」。並べるのはサーバ (`GET /polls` の `sort`)。急上昇の式も API
//! (imas-live-api routes/polls.ts) が持つ。ここは名前・並び順・日付の読み方だけを決める。

use crate::domain::display_language::{tr, trf};
use crate::domain::jst_day::jst;
use crate::domain::poll_result_card::PollCardTarget;
use crate::domain::poll_v2::{poll_close_at_or_after, poll_pair_members, poll_performance_parts};
use chrono::{DateTime, Datelike, Timelike};

/// 開催中の一覧の並び。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum PollFeed {
    /// 票の多い順。
    Ranking,
    /// この 2 日の伸び。
    Hot,
    /// 作った順 (新しい方から)。
    New,
    /// 締切の近い順。今日のぶんの下に、明日以降が続く。
    EndingToday,
}

/// 並び 1 つの名前と、API の `sort` の値。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollFeedOption {
    pub feed: PollFeed,
    pub label: String,
    /// `GET /polls` の `sort`。
    pub sort: String,
    /// `GET /polls` の `order` が昇順か。
    pub ascending: bool,
    /// 行の頭に順位の数字を出すか。
    pub shows_rank: bool,
}

/// 切り替えに並べる順。
pub fn poll_feed_options() -> Vec<PollFeedOption> {
    [
        (PollFeed::Ranking, "ランキング", "votes", false, true),
        (PollFeed::Hot, "急上昇", "hot", false, false),
        (PollFeed::New, "新着", "created", false, false),
        (PollFeed::EndingToday, "本日締切", "ends", true, false),
    ]
    .into_iter()
    .map(|(feed, label, sort, ascending, shows_rank)| PollFeedOption {
        feed,
        label: tr(label).into(),
        sort: sort.into(),
        ascending,
        shows_rank,
    })
    .collect()
}

/// 開いたときの並び。ランキングは日が変わってもほぼ同じ顔ぶれなので、入れ替わりのある急上昇にする。
pub fn poll_feed_default() -> PollFeed {
    PollFeed::Hot
}

/// 締切までの日数。1 日はお題を締め切る朝 4 時 (日本時間) で区切る。次の 4 時までに締め切るなら 0。
/// 毎日の画像の「本日締切」(daily_poll_post) と同じ区切り。
pub fn days_until_deadline(ends_at_ms: i64, now_ms: i64) -> i64 {
    (poll_close_at_or_after(ends_at_ms) - poll_close_at_or_after(now_ms + 1)) / 86_400_000
}

/// 今日のうち (次の朝 4 時まで) に締め切るか。「本日締切」の一覧を、今日のぶんと明日以降に分ける。
pub fn poll_ends_today(ends_at_ms: i64, now_ms: i64) -> bool {
    ends_at_ms > now_ms && days_until_deadline(ends_at_ms, now_ms) == 0
}

/// 「本日締切」の行の札。時刻を出すので、日は日本時間の日付のとおりに書く
/// (昼に見る翌朝 4 時の締切は「明日 4:00 締切」)。ほかに「14:40 締切」「12/27 4:00 締切」。
pub fn poll_deadline_badge(ends_at_ms: i64, now_ms: i64) -> String {
    if ends_at_ms <= now_ms {
        return tr("終了").into();
    }
    let at = in_japan(ends_at_ms);
    let time = format!("{}:{:02}", at.hour(), at.minute());
    match at.date_naive().num_days_from_ce() - in_japan(now_ms).date_naive().num_days_from_ce() {
        0 => trf("{time} 締切", &[("time", &time)]),
        1 => trf("明日 {time} 締切", &[("time", &time)]),
        _ => trf("{time} 締切", &[("time", &format!("{}/{} {time}", at.month(), at.day()))]),
    }
}

/// 結果を公式の X に投稿したお題の札 (「X投稿 12/28」)。終了の一覧で、運営にだけ出す。
pub fn poll_x_posted_badge(posted_at_ms: i64) -> String {
    let at = in_japan(posted_at_ms);
    trf("X投稿 {date}", &[("date", &format!("{}/{}", at.month(), at.day()))])
}

/// 結果を公式の X に投稿した日時 (「12/28 14:25」)。シェアの画面の「Xに投稿済み」の下に添える。
pub fn poll_x_posted_time(posted_at_ms: i64) -> String {
    let at = in_japan(posted_at_ms);
    format!("{}/{} {}:{:02}", at.month(), at.day(), at.hour(), at.minute())
}

/// 日本時間の日時。
fn in_japan(ms: i64) -> DateTime<chrono::FixedOffset> {
    DateTime::from_timestamp_millis(ms).unwrap_or(DateTime::UNIX_EPOCH).with_timezone(&jst())
}

/// 急上昇の行に添える「2日で14人」(API の `recent_voters`、直近 48 時間)。0 人・値が無いときは出さない。
pub fn poll_recent_voters_label(recent_voters: Option<u32>) -> Option<String> {
    recent_voters.filter(|n| *n > 0).map(|n| trf("2日で{n}人", &[("n", &n)]))
}

/// 順位を伏せたお題の左に重ねる絵の数。
const FACE_COUNT: usize = 3;

/// 順位を伏せたお題で、まだ投票していない人に見せる絵の id を 3 つまで選ぶ (アイドル・曲・ユニットの id)。
///
/// `keys` は**選べる候補** (範囲が「全て」「ブランド限定」ならマスタの id、「候補指定」ならお題の候補)。
/// 票の入った候補を渡さないこと (順位の手がかりになる)。選び方はお題の id と候補の id だけで決まるので、
/// 開き直しても、どの端末でも同じ 3 つになる。候補が増えても、選ばれた 3 つはほとんど変わらない。
/// ペア (`a|b`) は 2 人に、披露 (`show|song`) は曲に読み替える。
pub fn poll_face_ids(poll_id: &str, target: PollCardTarget, keys: &[String]) -> Vec<String> {
    let mut ids: Vec<String> = keys
        .iter()
        .flat_map(|key| match target {
            PollCardTarget::Pair if key.contains('|') => poll_pair_members(key),
            PollCardTarget::Performance => match poll_performance_parts(key) {
                Some(parts) => vec![parts.song_id],
                None => vec![key.clone()],
            },
            _ => vec![key.clone()],
        })
        .collect();
    ids.sort_unstable();
    ids.dedup();
    let mut scored: Vec<(u64, String)> = ids.into_iter().map(|id| (stable_hash(poll_id, &id), id)).collect();
    scored.sort_unstable();
    scored.into_iter().take(FACE_COUNT).map(|(_, id)| id).collect()
}

/// 版や端末で変わらないハッシュ (FNV-1a に仕上げの混ぜ合わせ)。標準の `DefaultHasher` は値が保証されない。
fn stable_hash(a: &str, b: &str) -> u64 {
    let mut h: u64 = 0xcbf2_9ce4_8422_2325;
    for byte in a.bytes().chain([0]).chain(b.bytes()) {
        h = (h ^ byte as u64).wrapping_mul(0x0000_0100_0000_01b3);
    }
    h = (h ^ (h >> 33)).wrapping_mul(0xff51_afd7_ed55_8ccd);
    h = (h ^ (h >> 33)).wrapping_mul(0xc4ce_b9fe_1a85_ec53);
    h ^ (h >> 33)
}

#[cfg(test)]
mod tests {
    use super::*;

    const MIN: i64 = 60_000;
    const HOUR: i64 = 60 * MIN;
    /// 2026-12-25 01:40 JST。
    const NOW: i64 = 1_798_130_400_000;

    #[test]
    fn options_are_in_screen_order_and_default_is_hot() {
        let options = poll_feed_options();
        assert_eq!(options.iter().map(|o| o.label.as_str()).collect::<Vec<_>>(), ["ランキング", "急上昇", "新着", "本日締切"]);
        assert_eq!(options.iter().map(|o| o.sort.as_str()).collect::<Vec<_>>(), ["votes", "hot", "created", "ends"]);
        assert!(options.iter().any(|o| o.feed == poll_feed_default() && o.label == "急上昇"));
        assert_eq!(options.iter().filter(|o| o.shows_rank).count(), 1);
        assert!(options.iter().all(|o| o.ascending == (o.feed == PollFeed::EndingToday)));
    }

    #[test]
    fn today_lasts_until_four_in_the_morning() {
        // NOW は 1:40。4:00 ちょうどの締切までが今日で、それを過ぎると明日のぶん。
        let four = NOW + 2 * HOUR + 20 * MIN;
        assert!(poll_ends_today(four, NOW));
        assert!(!poll_ends_today(four + 1, NOW));
        assert!(!poll_ends_today(NOW, NOW));
        // 4:00 になったら、次の朝 4 時までが今日。
        assert!(!poll_ends_today(four, four));
        assert!(poll_ends_today(four + 24 * HOUR, four));
        assert_eq!(days_until_deadline(four + 72 * HOUR, four + 8 * HOUR), 2);
    }

    #[test]
    fn deadline_badge_names_the_day_only_when_not_today() {
        // 12:00 に見る翌朝 4 時の締切は、「本日締切」に入っていても明日の時刻。
        assert_eq!(poll_deadline_badge(NOW + 26 * HOUR + 20 * MIN, NOW + 10 * HOUR + 20 * MIN), "明日 4:00 締切");
        assert_eq!(poll_deadline_badge(NOW + 2 * HOUR + 20 * MIN, NOW), "4:00 締切");
        assert_eq!(poll_deadline_badge(NOW + 13 * HOUR, NOW), "14:40 締切");
        assert_eq!(poll_deadline_badge(NOW + 26 * MIN, NOW), "2:06 締切");
        assert_eq!(poll_deadline_badge(NOW + 37 * HOUR, NOW), "明日 14:40 締切");
        assert_eq!(poll_deadline_badge(NOW + 61 * HOUR, NOW), "12/27 14:40 締切");
        assert_eq!(poll_deadline_badge(NOW - 1, NOW), "終了");
    }

    #[test]
    fn x_posted_labels_are_in_japan_time() {
        // 2026-12-28 05:25 UTC = 14:25 JST
        assert_eq!(poll_x_posted_badge(1_798_435_500_000), "X投稿 12/28");
        assert_eq!(poll_x_posted_time(1_798_435_500_000), "12/28 14:25");
        // UTC では前の日の 15:05 = 日本時間の 0:05
        assert_eq!(poll_x_posted_badge(1_798_383_900_000), "X投稿 12/28");
        assert_eq!(poll_x_posted_time(1_798_383_900_000), "12/28 0:05");
    }

    #[test]
    fn recent_voters_label_is_hidden_when_empty() {
        assert_eq!(poll_recent_voters_label(Some(14)).as_deref(), Some("2日で14人"));
        assert_eq!(poll_recent_voters_label(Some(0)), None);
        assert_eq!(poll_recent_voters_label(None), None);
    }

    #[test]
    fn faces_depend_only_on_the_poll_and_the_candidates() {
        let keys: Vec<String> = (0..40).map(|i| format!("idol_{i}")).collect();
        let mut reversed = keys.clone();
        reversed.reverse();
        let faces = poll_face_ids("poll-a", PollCardTarget::Idol, &keys);
        assert_eq!(faces.len(), 3);
        // 渡す順が違っても同じ。お題が違えば別の顔ぶれ。
        assert_eq!(faces, poll_face_ids("poll-a", PollCardTarget::Idol, &reversed));
        assert_ne!(faces, poll_face_ids("poll-b", PollCardTarget::Idol, &keys));
        assert_eq!(poll_face_ids("poll-a", PollCardTarget::Idol, &keys[..2]).len(), 2);
        assert!(poll_face_ids("poll-a", PollCardTarget::Idol, &[]).is_empty());
    }

    #[test]
    fn faces_read_pair_and_performance_keys() {
        let pair = poll_face_ids("p", PollCardTarget::Pair, &["a|b".to_string()]);
        assert_eq!(pair.len(), 2);
        assert!(pair.contains(&"a".to_string()) && pair.contains(&"b".to_string()));
        let songs = poll_face_ids("p", PollCardTarget::Performance, &["show1|s1".to_string(), "show2|s1".to_string()]);
        assert_eq!(songs, ["s1"]);
    }
}
