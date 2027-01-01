//! P 活動報告の曲の集計: 初披露・久しぶりに歌われた曲・はじめて回収した曲。
//!
//! 数だけでは何の曲か読めないので、曲名と、どの公演で歌われたかを一緒に返す (2026-12-26 ユーザー
//! 「中身が書かれないとわからない」)。
//!
//! - 見る公演: その年の**現地**の公演。現地の公演が 1 つも無い年だけ、配信・LV の公演を見る
//!   (呼び手が選んで渡す)。現地の年に配信の曲を混ぜない。
//! - 曲の単位: ver 違いは原曲に畳む ([`SongFamilies`]、回収と同じ)。題とジャケットは原曲のもの。
//! - 初披露・いつぶりか: その公演の時点から見る。披露に数える行と日付の読み方は
//!   [`crate::domain::performance_gap`] と同じで、履歴だけ一族ぜんぶを合わせる
//!   (ver 違いで歌った回を「初披露」にしない)。

use std::collections::{HashMap, HashSet};

use crate::domain::display_language::{tr, trf};
use crate::domain::performance_gap::{
    chronological_key, is_performance, months_between, since_label,
};
use crate::domain::snapshot::Snapshot;
use crate::domain::song_family::SongFamilies;

/// 「久しぶりに歌われた曲」に入れる間隔 (か月)。前の披露から 3 年以上。
pub(crate) const COMEBACK_MONTHS: u32 = 36;
/// 担当の曲として先に選ぶのは、この人数までの歌唱 (全体曲は担当の曲と呼ばない)。
const OSHI_SONG_MAX_SINGERS: usize = 8;

/// はじめて回収した曲 (原曲) の 1 つ。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct YearReportCollectedSong {
    pub song_id: String,
    pub title: String,
    /// 原曲のジャケット。原曲に無ければ聴いた ver 違いのジャケット。
    pub artwork_url: Option<String>,
    pub brand_id: Option<String>,
    /// 「初披露」「16 年 1 か月ぶり」(3 年以上のときだけ)。どちらでもなければ無し。
    pub note: Option<String>,
}

/// 同じジャケットの曲のまとまり (同じ盤の曲はジャケットを 1 枚だけ出す)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct YearReportJacket {
    pub artwork_url: Option<String>,
    /// [`YearReportCollectedGroup::songs`] の添字。
    pub songs: Vec<u32>,
}

/// 曲を、歌われたライブごとにまとめた 1 つ (同じライブの DAY はまとめる)。
/// 「はじめて回収した曲」と「初披露を生で見た曲」で使う。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct YearReportCollectedGroup {
    pub event_id: String,
    /// 「4/25」「4/25–26」。
    pub date_label: String,
    /// 短いライブ名。
    pub title: String,
    pub brand_id: Option<String>,
    /// 「11 曲」。
    pub count_label: String,
    /// 歌われた順。
    pub songs: Vec<YearReportCollectedSong>,
    /// ジャケットごと。2 曲以上のまとまりが先、1 曲ずつの物が後 (それぞれ歌われた順)。
    pub jackets: Vec<YearReportJacket>,
}

/// 久しぶりに歌われた曲の 1 行。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct YearReportComeback {
    pub song_id: String,
    pub title: String,
    pub brand_id: Option<String>,
    /// 「16 年 1 か月ぶり」。
    pub since_label: String,
    /// 「前は 2010 年 7 月」。
    pub previous_label: String,
    /// 歌われた公演 (「3/15 ミリオン 11thLIVE」)。
    pub show_label: String,
}

/// その年に初披露を見た曲。
#[derive(Clone, Debug)]
pub(crate) struct Debut {
    pub root: u32,
    pub show: u32,
    /// 担当が 8 人以下で歌った (画像に入りきらないときに先に選ぶ)。
    pub is_oshi: bool,
}

/// その年に久しぶりに歌われた曲。
#[derive(Clone, Debug)]
pub(crate) struct Comeback {
    pub root: u32,
    /// 久しぶりに歌われた公演。
    pub show: u32,
    pub months: u32,
    /// 「16 年 1 か月ぶり」。
    pub label: String,
    /// 「前は 2010 年 7 月」。
    pub previous_label: String,
}

/// はじめて回収した曲。
#[derive(Clone, Debug)]
pub(crate) struct Collected {
    pub root: u32,
    /// 実際に聴いた曲 (ver 違いならその曲)。
    pub heard: u32,
    pub show: u32,
}

#[derive(Clone, Debug, Default)]
pub(crate) struct YearSongs {
    /// 見た順。
    pub debuts: Vec<Debut>,
    /// 間隔の長い順。
    pub comebacks: Vec<Comeback>,
    /// 回収した順。
    pub collected: Vec<Collected>,
}

/// 公演 (古い順) から 3 つの一覧を作る。
///
/// - `shows`: 見る公演 (その年の現地、無ければ配信)。
/// - `before`: 前の年までに聴いたことにする公演 (`shows` と同じ種類の公演)。
pub(crate) fn year_songs(
    snap: &Snapshot,
    families: &SongFamilies,
    shows: &[u32],
    before: &[u32],
    oshi: &HashSet<u32>,
) -> YearSongs {
    let root_of = |item: u32| families.root_of[snap.setlist_items[item as usize].song as usize];
    let has_brand = |root: u32| snap.songs[root as usize].brand_id.is_some();
    let mut known: HashSet<u32> =
        before.iter().flat_map(|&s| snap.sung_items_by_show(s)).map(root_of).collect();
    let mut histories: HashMap<u32, Vec<u32>> = HashMap::new();
    let mut debuted: HashSet<u32> = HashSet::new();
    let mut comebacks: HashMap<u32, Comeback> = HashMap::new();
    let mut out = YearSongs::default();
    for &show in shows {
        for item in snap.sung_items_by_show(show) {
            let root = root_of(item);
            if has_brand(root) && known.insert(root) {
                let heard = snap.setlist_items[item as usize].song;
                out.collected.push(Collected { root, heard, show });
            }
            if !is_performance(snap, item) {
                continue;
            }
            let history =
                histories.entry(root).or_insert_with(|| family_history(snap, families, root));
            let at = history.iter().position(|&i| i == item).unwrap_or(0);
            let Some(previous) = at.checked_sub(1).map(|p| history[p]) else {
                if debuted.insert(root) {
                    let singers = &snap.performers_by_item[item as usize];
                    out.debuts.push(Debut {
                        root,
                        show,
                        is_oshi: singers.len() <= OSHI_SONG_MAX_SINGERS
                            && singers.iter().any(|i| oshi.contains(i)),
                    });
                }
                continue;
            };
            let from = show_date(snap, previous);
            let to = show_date(snap, item);
            let months = months_between(from, to).unwrap_or(0);
            let longer = comebacks.get(&root).is_none_or(|c| c.months < months);
            if months >= COMEBACK_MONTHS && longer {
                if let Some(label) = since_label(from, to) {
                    let previous_label = previous_label(from);
                    comebacks.insert(root, Comeback { root, show, months, label, previous_label });
                }
            }
        }
    }
    out.comebacks = comebacks.into_values().collect();
    out.comebacks.sort_by(|a, b| {
        let title = |c: &Comeback| snap.songs[c.root as usize].title.as_str();
        b.months.cmp(&a.months).then_with(|| title(a).cmp(title(b))).then(a.root.cmp(&b.root))
    });
    out
}

/// 一族ぜんぶの披露 (古い順)。
fn family_history(snap: &Snapshot, families: &SongFamilies, root: u32) -> Vec<u32> {
    let mut items: Vec<u32> = families
        .counted_members(root)
        .into_iter()
        .flat_map(|song| snap.setlist_items_by_song[song as usize].iter().copied())
        .filter(|&i| is_performance(snap, i))
        .collect();
    items.sort_by(|&a, &b| chronological_key(snap, a).cmp(&chronological_key(snap, b)));
    items
}

fn show_date(snap: &Snapshot, item: u32) -> &str {
    snap.shows[snap.setlist_items[item as usize].show as usize].date.as_str()
}

/// 前の披露の年月 (「前は 2010 年 7 月」)。
fn previous_label(date: &str) -> String {
    let part = |range| date.get(range).and_then(|v: &str| v.parse::<u32>().ok()).unwrap_or(0);
    trf("前は {year} 年 {month} 月", &[("year", &part(0..4)), ("month", &part(5..7))])
}

/// 画面に出す形の「初披露を生で見た曲」(見た順)。全部が初披露なので札は付けない。
pub(crate) fn debut_rows(snap: &Snapshot, songs: &YearSongs) -> Vec<YearReportCollectedSong> {
    songs
        .debuts
        .iter()
        .map(|d| {
            let r = &snap.songs[d.root as usize];
            YearReportCollectedSong {
                song_id: r.id.clone(),
                title: r.title.clone(),
                artwork_url: r.artwork_url.clone().filter(|u| !u.is_empty()),
                brand_id: r.brand_id.clone(),
                note: None,
            }
        })
        .collect()
}

/// 画面に出す形の「久しぶりに歌われた曲」(間隔の長い順)。`show_label` は公演 → 「3/15 ミリオン 11thLIVE」。
pub(crate) fn comeback_rows(
    snap: &Snapshot,
    songs: &YearSongs,
    show_label: &dyn Fn(u32) -> String,
) -> Vec<YearReportComeback> {
    songs
        .comebacks
        .iter()
        .map(|c| {
            let r = &snap.songs[c.root as usize];
            YearReportComeback {
                song_id: r.id.clone(),
                title: r.title.clone(),
                brand_id: r.brand_id.clone(),
                since_label: c.label.clone(),
                previous_label: c.previous_label.clone(),
                show_label: show_label(c.show),
            }
        })
        .collect()
}

/// 画面に出す形の「はじめて回収した曲」(回収した順)。
pub(crate) fn collected_rows(snap: &Snapshot, songs: &YearSongs) -> Vec<YearReportCollectedSong> {
    let debuts: HashSet<u32> = songs.debuts.iter().map(|d| d.root).collect();
    let since: HashMap<u32, &str> =
        songs.comebacks.iter().map(|c| (c.root, c.label.as_str())).collect();
    songs
        .collected
        .iter()
        .map(|c| {
            let r = &snap.songs[c.root as usize];
            YearReportCollectedSong {
                song_id: r.id.clone(),
                title: r.title.clone(),
                artwork_url: r
                    .artwork_url
                    .clone()
                    .or_else(|| snap.songs[c.heard as usize].artwork_url.clone())
                    .filter(|u| !u.is_empty()),
                brand_id: r.brand_id.clone(),
                note: if debuts.contains(&c.root) {
                    Some(tr("初披露").to_string())
                } else {
                    since.get(&c.root).map(|s| s.to_string())
                },
            }
        })
        .collect()
}

/// 同じライブの曲をまとめる。`shows` は `songs` の曲ごとの歌われた公演、`row_of_show` は公演 → 参加した公演の行の番号、`rows` は行の頭
/// (催しの id・日付・短いライブ名・ブランド)。曲の無い行は出さない。
pub(crate) fn song_groups(
    shows: impl Iterator<Item = u32>,
    songs: &[YearReportCollectedSong],
    row_of_show: &HashMap<u32, usize>,
    rows: &[(String, String, String, Option<String>)],
) -> Vec<YearReportCollectedGroup> {
    let mut by_row: Vec<Vec<YearReportCollectedSong>> = vec![Vec::new(); rows.len()];
    for (show, song) in shows.zip(songs) {
        if let Some(&row) = row_of_show.get(&show) {
            by_row[row].push(song.clone());
        }
    }
    rows.iter()
        .zip(by_row)
        .filter(|(_, songs)| !songs.is_empty())
        .map(|((event_id, date_label, title, brand_id), songs)| YearReportCollectedGroup {
            event_id: event_id.clone(),
            date_label: date_label.clone(),
            title: title.clone(),
            brand_id: brand_id.clone(),
            count_label: trf("{n} 曲", &[("n", &songs.len())]),
            jackets: jackets(&songs),
            songs,
        })
        .collect()
}

/// 同じジャケットの曲をまとめる。ジャケットの無い曲はまとめない。
fn jackets(songs: &[YearReportCollectedSong]) -> Vec<YearReportJacket> {
    let mut out: Vec<YearReportJacket> = Vec::new();
    for (i, song) in songs.iter().enumerate() {
        let same = out
            .iter_mut()
            .find(|j| j.artwork_url.is_some() && j.artwork_url == song.artwork_url);
        match same {
            Some(j) => j.songs.push(i as u32),
            None => out.push(YearReportJacket {
                artwork_url: song.artwork_url.clone(),
                songs: vec![i as u32],
            }),
        }
    }
    // 安定な並べ替えなので、それぞれの中は歌われた順のまま。
    out.sort_by_key(|j| j.songs.len() == 1);
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    fn song(id: &str, url: Option<&str>) -> YearReportCollectedSong {
        YearReportCollectedSong {
            song_id: id.into(),
            title: id.into(),
            artwork_url: url.map(Into::into),
            brand_id: None,
            note: None,
        }
    }

    #[test]
    fn songs_on_the_same_disc_share_one_jacket() {
        let songs = [
            song("a", Some("u1")),
            song("b", Some("u2")),
            song("c", None),
            song("d", Some("u2")),
            song("e", None),
        ];
        let got: Vec<Vec<u32>> = jackets(&songs).into_iter().map(|j| j.songs).collect();
        // まとまった盤が先。ジャケットの無い曲どうしはまとめない。
        assert_eq!(got, vec![vec![1, 3], vec![0], vec![2], vec![4]]);
    }
}
