//! ライブを見ながらセトリをメモする (運営だけの画面)。
//!
//! 流れ: 公演のセットリストタブの「セトリをメモする」→ メモ (候補を押す・探す・MC / アンコールで区切る・
//! 1 つ戻す・並べ替え。押すたびに端末に保存) → 終演後の確認 (歌った人を元の歌唱メンバーで下書きし、
//! 違う曲だけ直す) →「まとめて反映する」で今のセトリ編集と同じ `POST /edits` を 1 回。
//!
//! ここに置くのは規則だけ:
//!
//! - 入口を出すか ([`live_memo_available`]) と、出すときのタブ ([`live_memo_show_tabs`])
//! - メモの行の番号と区切りの読み方 ([`live_memo_rows`])
//! - 候補 = 前の公演で「同じころ」に歌った曲 ([`live_memo_candidates`])
//! - 探す対象の曲 ([`live_memo_song_pool`]。照合は `TextSearchCatalog`)
//! - 確認の下書き (区切り・歌った人の初期値・歌った人の 1 行) ([`live_memo_draft`] / [`live_memo_singers_line`])
//!
//! メモそのものの保存と送信 (`POST /edits`) はアプリが持つ。

use crate::domain::display_language::{tr, trf};
use crate::domain::event_detail_queries::show_presence;
use crate::domain::setlist_sections::{display_heading, DOUBLE_ENCORE_LABEL, ENCORE_LABEL, TRIPLE_ENCORE_LABEL};
use crate::domain::show_page::{show_page_tabs, ShowPageTab, ShowPageTabItem};
use crate::domain::snapshot::Snapshot;
use std::collections::{BTreeSet, HashSet};

pub const MC_LABEL: &str = "MC";
pub const ANNOUNCEMENT_LABEL: &str = "告知";
pub const COSTUME_CHANGE_LABEL: &str = "衣装替え";

/// 候補に出す曲の数。
pub const LIVE_MEMO_CANDIDATE_COUNT: u32 = 3;
/// 出演者がこの人数を超えて全員が歌う行は「全員（N人）」と書く (少ないときは名前を並べる)。
pub const LIVE_MEMO_FULL_CAST_NAMES_MAX: usize = 6;

/// メモの 1 行の種類。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum LiveMemoEntryKind {
    /// 曲 (`song_id` がある)。
    Song,
    /// MC の区切り (データには残らない。メモの見通しのためだけ)。
    Mc,
    /// アンコールの区切り (以降の曲の `section` が変わる)。
    Encore,
    /// 告知の区切り (データには残らない)。
    Announcement,
    /// 衣装替えの区切り (データには残らない)。
    CostumeChange,
}

/// メモの 1 行 (端末に保存する形と同じ)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct LiveMemoEntry {
    pub kind: LiveMemoEntryKind,
    /// 曲の行だけ。
    pub song_id: Option<String>,
    /// 行の短い補足 (`setlist_items.notes` に入る。曲の行だけ)。
    pub note: Option<String>,
    /// 歌った人を決めてあれば (ユニットを選んだ・ひとりずつ選んだ)。`None` は元の歌唱メンバーのまま。
    pub singer_ids: Option<Vec<String>>,
}

/// メモの画面に並べる 1 行。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct LiveMemoRow {
    pub kind: LiveMemoEntryKind,
    /// 曲順 (曲の行だけ。1 始まり)。
    pub number: Option<u32>,
    /// 曲名か、区切りの言葉 (`MC` / `アンコール` / `ダブルアンコール` / `告知` / `衣装替え`)。
    pub label: String,
    pub song_id: Option<String>,
    /// 曲名の下に小さく出す 1 行 (決めた歌った人 (ユニット名か名前) と補足を ` / ` でつなぐ)。無ければ空。
    pub detail: String,
}

/// 歌った人をまとめて選ぶためのユニット。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct LiveMemoUnit {
    pub unit_id: String,
    pub name: String,
    /// メンバーの idol_id (並び順)。
    pub member_ids: Vec<String>,
    /// メンバー全員がこの公演に出ているか (出ているユニットを先に並べる)。
    pub all_present: bool,
}

/// 候補と探す対象の 1 曲。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct LiveMemoSong {
    pub song_id: String,
    pub title: String,
    /// よみ (無ければ空)。
    pub title_kana: String,
}

/// 候補の一覧と、その見出し。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct LiveMemoCandidates {
    /// `DAY1 で同じころに歌った曲`。手がかりにする公演が無ければ空文字 (見出しを出さない)。
    pub heading: String,
    pub songs: Vec<LiveMemoSong>,
}

/// 確認の画面の 1 行。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct LiveMemoDraftRow {
    /// 区切りの行なら `Some(見出し)` (曲の行は `None`)。MC は確認には出さない。
    pub divider: Option<String>,
    /// 以下は曲の行だけ。
    pub number: u32,
    pub song_id: String,
    pub title: String,
    /// 送る `setlist_items.section` (本編は `None`)。
    pub section: Option<String>,
    /// 送る `setlist_items.notes` (メモの補足)。
    pub note: Option<String>,
    /// 歌った人の下書き (元の歌唱メンバーのうち、この公演に出ている人)。
    pub singer_ids: Vec<String>,
}

/// 確認の画面の文言。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct LiveMemoTexts {
    pub entry_title: String,
    pub entry_message: String,
    pub entry_button: String,
    pub entry_resume_button: String,
    pub memo_title: String,
    pub saved: String,
    pub mc: String,
    pub encore: String,
    pub announcement: String,
    pub costume_change: String,
    pub note_placeholder: String,
    pub units_heading: String,
    pub pick_individually: String,
    pub reset_singers: String,
    pub undo: String,
    pub search_placeholder: String,
    pub search_heading: String,
    pub to_review: String,
    pub review_title: String,
    pub review_note: String,
    pub pick_singers: String,
    pub submit: String,
}

/// 画面の文言 (iOS / Android で同じ言葉にする)。
pub fn live_memo_texts() -> LiveMemoTexts {
    LiveMemoTexts {
        entry_title: tr("セトリはまだありません").into(),
        entry_message: format!(
            "{}\n{}",
            tr("見ながら曲をメモしておくと、"),
            tr("終演後にそのまま反映できます。")
        ),
        entry_button: tr("セトリをメモする").into(),
        entry_resume_button: tr("メモの続きを書く").into(),
        memo_title: tr("セトリをメモ").into(),
        saved: tr("保存済み").into(),
        mc: MC_LABEL.into(),
        encore: tr(ENCORE_LABEL).into(),
        announcement: tr(ANNOUNCEMENT_LABEL).into(),
        costume_change: tr(COSTUME_CHANGE_LABEL).into(),
        note_placeholder: tr("補足 (例: Piano ver.・サプライズ)").into(),
        units_heading: tr("ユニットで選ぶ").into(),
        pick_individually: tr("ひとりずつ選ぶ").into(),
        reset_singers: tr("元の歌唱メンバーに戻す").into(),
        undo: tr("1つ戻す").into(),
        search_placeholder: tr("曲名やよみで探す").into(),
        search_heading: tr("探した曲").into(),
        to_review: tr("確認へ").into(),
        review_title: tr("反映する前の確認").into(),
        review_note: tr("歌った人は元の歌唱メンバーで入れてあります。違う曲だけ直してください。").into(),
        pick_singers: tr("歌った人を選ぶ").into(),
        submit: tr("まとめて反映する").into(),
    }
}

/// メモの入口を出すか。運営のアカウントで、セトリがまだ無く、公演の日 (JST) を迎えている公演だけ。
/// `show_date` / `today` は `yyyy-MM-dd`。
pub fn live_memo_available(show_date: &str, today: &str, has_setlist: bool, is_admin: bool) -> bool {
    is_admin && !has_setlist && !show_date.is_empty() && show_date <= today
}

/// 公演の画面のタブ。メモを書けるときは、これからの公演 (当日) でもセットリストのタブを先頭に出す
/// (入口がセットリストのタブにあるため)。それ以外は [`show_page_tabs`] のまま。
pub fn live_memo_show_tabs(is_upcoming: bool, has_setlist: bool, memo_available: bool) -> Vec<ShowPageTabItem> {
    let mut tabs = show_page_tabs(is_upcoming, has_setlist);
    if memo_available && !tabs.iter().any(|t| t.tab == ShowPageTab::Setlist) {
        tabs.insert(0, ShowPageTabItem { tab: ShowPageTab::Setlist, label: tr("セットリスト").into() });
    }
    tabs
}

/// n 回目のアンコールの見出し。`setlist_items.section` として送るので日本語のまま (1 = アンコール、2 = ダブルアンコール、3 = トリプルアンコール)。
fn encore_label(count: u32) -> String {
    match count {
        0 | 1 => ENCORE_LABEL.to_string(),
        2 => DOUBLE_ENCORE_LABEL.to_string(),
        3 => TRIPLE_ENCORE_LABEL.to_string(),
        n => format!("{ENCORE_LABEL}{n}"),
    }
}

/// [`encore_label`] を画面に出すときの言葉。
fn encore_heading(count: u32) -> String {
    match count {
        0..=3 => display_heading(&encore_label(count)),
        n => format!("{}{n}", tr(ENCORE_LABEL)),
    }
}

fn song_title(snap: &Snapshot, song_id: &str) -> String {
    snap.song_index_by_id
        .get(song_id)
        .map(|&i| snap.songs[i as usize].title.clone())
        .unwrap_or_default()
}

/// メモの行 (曲に番号を振り、区切りに言葉を付ける)。曲が見つからない行も id のまま残す (消さない)。
pub fn live_memo_rows(snap: &Snapshot, show_id: &str, entries: &[LiveMemoEntry]) -> Vec<LiveMemoRow> {
    let mut number = 0u32;
    let mut encores = 0u32;
    entries
        .iter()
        .map(|entry| {
            let divider = |label: String| LiveMemoRow {
                kind: entry.kind,
                number: None,
                label,
                song_id: None,
                detail: String::new(),
            };
            match entry.kind {
                LiveMemoEntryKind::Song => {
                    number += 1;
                    let id = entry.song_id.clone().unwrap_or_default();
                    let singers = entry
                        .singer_ids
                        .as_ref()
                        .map(|ids| live_memo_singers_line(snap, show_id, ids))
                        .filter(|line| !line.is_empty());
                    let note = entry.note.as_deref().map(str::trim).filter(|n| !n.is_empty()).map(str::to_string);
                    LiveMemoRow {
                        kind: entry.kind,
                        number: Some(number),
                        label: song_title(snap, &id),
                        song_id: Some(id),
                        detail: [singers, note].into_iter().flatten().collect::<Vec<_>>().join(" / "),
                    }
                }
                LiveMemoEntryKind::Mc => divider(MC_LABEL.into()),
                LiveMemoEntryKind::Announcement => divider(tr(ANNOUNCEMENT_LABEL).into()),
                LiveMemoEntryKind::CostumeChange => divider(tr(COSTUME_CHANGE_LABEL).into()),
                LiveMemoEntryKind::Encore => {
                    encores += 1;
                    divider(encore_heading(encores))
                }
            }
        })
        .collect()
}

/// 歌った人をまとめて選ぶユニット。公演のブランドのユニット (2 人以上) で、メンバー全員が出ている
/// ユニット → それ以外、の順。同じ組の中は持ち歌の多い順 (同じなら名前順)。
pub fn live_memo_units(snap: &Snapshot, show_id: &str) -> Vec<LiveMemoUnit> {
    let Some(&show) = snap.show_index_by_id.get(show_id) else { return Vec::new() };
    let brands = show_brands(snap, show);
    let presence: HashSet<u32> = show_presence(snap, show).into_iter().collect();
    let mut units: Vec<(bool, usize, u32)> = (0..snap.units.len() as u32)
        .filter(|&ui| brands.is_empty() || brands.contains(&snap.units[ui as usize].brand_id))
        .filter(|&ui| snap.members_by_unit[ui as usize].len() >= 2)
        .map(|ui| {
            let all = !presence.is_empty() && snap.members_by_unit[ui as usize].iter().all(|i| presence.contains(i));
            (all, snap.songs_by_unit[ui as usize].len(), ui)
        })
        .collect();
    units.sort_by(|a, b| {
        b.0.cmp(&a.0)
            .then(b.1.cmp(&a.1))
            .then_with(|| snap.units[a.2 as usize].name.cmp(&snap.units[b.2 as usize].name))
    });
    units
        .into_iter()
        .map(|(all, _, ui)| LiveMemoUnit {
            unit_id: snap.units[ui as usize].id.clone(),
            name: snap.units[ui as usize].name.clone(),
            member_ids: snap.members_by_unit[ui as usize].iter().map(|&i| snap.idols[i as usize].id.clone()).collect(),
            all_present: all,
        })
        .collect()
}

/// 手がかりにする公演: 同じライブの前の日 (セトリのあるいちばん近いもの)。無ければ、同じブランドの
/// ライブでこの公演より前にあった、セトリのあるいちばん新しい公演。返すのは (公演の添字, 見出しの名前)。
fn reference_show(snap: &Snapshot, show: u32) -> Option<(u32, String)> {
    let rec = &snap.shows[show as usize];
    let has_setlist = |s: u32| snap.setlist_items_by_show[s as usize].iter().any(|&i| snap.setlist_items[i as usize].is_sung());
    let same_event = snap.shows_by_event[rec.event as usize]
        .iter()
        .copied()
        .take_while(|&s| s != show)
        .filter(|&s| has_setlist(s))
        .last();
    if let Some(s) = same_event {
        return Some((s, snap.shows[s as usize].name.trim().to_string()));
    }
    let brand = snap.events[rec.event as usize].brand_id.as_deref()?;
    (0..snap.shows.len() as u32)
        .filter(|&s| {
            let other = &snap.shows[s as usize];
            s != show
                && other.date < rec.date
                && snap.events[other.event as usize].brand_id.as_deref() == Some(brand)
                && has_setlist(s)
        })
        .max_by(|&a, &b| {
            let (sa, sb) = (&snap.shows[a as usize], &snap.shows[b as usize]);
            (&sa.date, sa.sort_order).cmp(&(&sb.date, sb.sort_order))
        })
        .map(|s| {
            let date = &snap.shows[s as usize].date;
            let md = crate::domain::show_page::show_page_day_date(date);
            (s, trf("{md}の公演", &[("md", &md)]))
        })
}

fn memo_song(snap: &Snapshot, song: u32) -> LiveMemoSong {
    let s = &snap.songs[song as usize];
    LiveMemoSong {
        song_id: s.id.clone(),
        title: s.title.clone(),
        title_kana: s.title_kana.clone().unwrap_or_default(),
    }
}

/// 次に歌いそうな曲。手がかりの公演で、メモの曲数と同じころ (曲順の差が小さい順。同じ差なら前の曲) に
/// 歌った曲を、まだメモに無いものから `limit` 曲。手がかりが無ければ空。
pub fn live_memo_candidates(
    snap: &Snapshot,
    show_id: &str,
    entries: &[LiveMemoEntry],
    limit: u32,
) -> LiveMemoCandidates {
    let empty = LiveMemoCandidates { heading: String::new(), songs: Vec::new() };
    let Some(&show) = snap.show_index_by_id.get(show_id) else { return empty };
    let Some((reference, name)) = reference_show(snap, show) else { return empty };
    let memo_songs: HashSet<&str> = entries.iter().filter_map(|e| e.song_id.as_deref()).collect();
    let next = entries.iter().filter(|e| e.kind == LiveMemoEntryKind::Song).count();
    let mut seen = HashSet::new();
    let mut sung: Vec<(usize, u32)> = snap.setlist_items_by_show[reference as usize]
        .iter()
        .map(|&i| &snap.setlist_items[i as usize])
        .filter(|item| item.is_sung())
        .map(|item| item.song)
        .filter(|&song| seen.insert(song))
        .enumerate()
        .filter(|&(_, song)| !memo_songs.contains(snap.songs[song as usize].id.as_str()))
        .collect();
    // 安定ソート: 同じ差なら前の曲が先。
    sung.sort_by_key(|&(index, _)| index.abs_diff(next));
    LiveMemoCandidates {
        heading: trf("{name} で同じころに歌った曲", &[("name", &name)]),
        songs: sung.into_iter().take(limit as usize).map(|(_, song)| memo_song(snap, song)).collect(),
    }
}

/// 公演のブランド (ライブのブランドと合同のブランド)。分からなければ空。
fn show_brands(snap: &Snapshot, show: u32) -> BTreeSet<String> {
    let event = &snap.events[snap.shows[show as usize].event as usize];
    event
        .brand_id
        .iter()
        .cloned()
        .chain(
            event
                .joint_brand_ids
                .iter()
                .flat_map(|ids| ids.split(',').map(|s| s.trim().to_string()).collect::<Vec<_>>()),
        )
        .filter(|b| !b.is_empty())
        .collect()
}

/// 探す対象の曲。公演のブランドの曲 (合同ライブは合同のブランドも)。ブランドが分からなければ全曲。
/// 並びはよく歌われる順 (同じなら曲名順) — 当たりが多いとき、ライブで出やすい曲が上に来る。
pub fn live_memo_song_pool(snap: &Snapshot, show_id: &str) -> Vec<LiveMemoSong> {
    let Some(&show) = snap.show_index_by_id.get(show_id) else { return Vec::new() };
    let brands = show_brands(snap, show);
    let mut songs: Vec<u32> = (0..snap.songs.len() as u32)
        .filter(|&i| {
            brands.is_empty()
                || snap.songs[i as usize].brand_ids().any(|b| brands.contains(b))
        })
        .collect();
    songs.sort_by(|&a, &b| {
        snap.performance_counts[b as usize]
            .cmp(&snap.performance_counts[a as usize])
            .then_with(|| snap.songs[a as usize].title.cmp(&snap.songs[b as usize].title))
    });
    songs.into_iter().map(|i| memo_song(snap, i)).collect()
}

/// 確認の下書き。区切り (アンコールの見出し) と曲の行。曲の `section` はその前のアンコールの数で決まり、
/// 歌った人は元の歌唱メンバー (`song_artists` の original) のうち、この公演に出ている人
/// (出演がまだ登録されていなければ元の歌唱メンバー全員)。MC は確認に出さない。
pub fn live_memo_draft(snap: &Snapshot, show_id: &str, entries: &[LiveMemoEntry]) -> Vec<LiveMemoDraftRow> {
    let presence: Option<HashSet<u32>> = snap
        .show_index_by_id
        .get(show_id)
        .map(|&show| show_presence(snap, show).into_iter().collect())
        .filter(|p: &HashSet<u32>| !p.is_empty());
    let mut rows = Vec::new();
    let mut number = 0u32;
    let mut encores = 0u32;
    for entry in entries {
        match entry.kind {
            LiveMemoEntryKind::Mc | LiveMemoEntryKind::Announcement | LiveMemoEntryKind::CostumeChange => {}
            LiveMemoEntryKind::Encore => {
                encores += 1;
                rows.push(LiveMemoDraftRow {
                    divider: Some(encore_heading(encores)),
                    number: 0,
                    song_id: String::new(),
                    title: String::new(),
                    section: None,
                    note: None,
                    singer_ids: Vec::new(),
                });
            }
            LiveMemoEntryKind::Song => {
                number += 1;
                let song_id = entry.song_id.clone().unwrap_or_default();
                let original = || -> Vec<String> { snap
                    .song_index_by_id
                    .get(&song_id)
                    .map(|&si| {
                        snap.artists_by_song[si as usize]
                            .iter()
                            .filter(|l| l.role == "original")
                            .map(|l| l.idol)
                            .filter(|idol| presence.as_ref().is_none_or(|p| p.contains(idol)))
                            .map(|idol| snap.idols[idol as usize].id.clone())
                            .collect()
                    })
                    .unwrap_or_default() };
                let singer_ids = entry.singer_ids.clone().unwrap_or_else(original);
                rows.push(LiveMemoDraftRow {
                    divider: None,
                    number,
                    title: song_title(snap, &song_id),
                    song_id,
                    section: (encores > 0).then(|| encore_label(encores)),
                    note: entry.note.as_deref().map(str::trim).filter(|n| !n.is_empty()).map(str::to_string),
                    singer_ids,
                });
            }
        }
    }
    rows
}

/// 確認の行に出す歌った人の 1 行。出演者が多く、出演者全員なら `全員（N人）`、それ以外は名前を
/// 出演の並びで `、` でつなぐ。誰もいなければ空文字 (画面は「歌った人を選ぶ」を出す)。
pub fn live_memo_singers_line(snap: &Snapshot, show_id: &str, idol_ids: &[String]) -> String {
    let chosen: HashSet<u32> = idol_ids.iter().filter_map(|id| snap.idol_index_by_id.get(id).copied()).collect();
    if chosen.is_empty() {
        return String::new();
    }
    let presence = snap
        .show_index_by_id
        .get(show_id)
        .map(|&show| show_presence(snap, show))
        .unwrap_or_default();
    if presence.len() > LIVE_MEMO_FULL_CAST_NAMES_MAX
        && presence.len() == chosen.len()
        && presence.iter().all(|i| chosen.contains(i))
    {
        return trf("全員（{n}人）", &[("n", &presence.len())]);
    }
    // ユニットのメンバー全員とちょうど一致すればユニット名 (共有画像と同じ判定)。
    if let Some(ui) = (0..snap.units.len() as u32).find(|&ui| {
        let members = &snap.members_by_unit[ui as usize];
        members.len() >= 2 && members.len() == chosen.len() && members.iter().all(|i| chosen.contains(i))
    }) {
        return snap.units[ui as usize].name.clone();
    }
    // 出演の並び → 出演に居ない人はアイドルの並び順。
    let mut ordered: Vec<u32> = presence.iter().copied().filter(|i| chosen.contains(i)).collect();
    let mut rest: Vec<u32> = chosen.iter().copied().filter(|i| !presence.contains(i)).collect();
    rest.sort();
    ordered.extend(rest);
    ordered.iter().map(|&i| snap.idols[i as usize].name.clone()).collect::<Vec<_>>().join(tr("、"))
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::test_support::bundle_snapshot;

    const DAY1: &str = "sh_学園アイドルマスター_live_tour_-標-_kアリーナ横浜公演_final_1";
    const DAY2: &str = "sh_学園アイドルマスター_live_tour_-標-_kアリーナ横浜公演_final_2";

    fn song(snap: &Snapshot, title: &str) -> LiveMemoEntry {
        let s = snap.songs.iter().find(|s| s.title == title).unwrap_or_else(|| panic!("{title}"));
        LiveMemoEntry { kind: LiveMemoEntryKind::Song, song_id: Some(s.id.clone()), note: None, singer_ids: None }
    }
    fn mark(kind: LiveMemoEntryKind) -> LiveMemoEntry {
        LiveMemoEntry { kind, song_id: None, note: None, singer_ids: None }
    }

    #[test]
    fn 入口は運営で当日以降でセトリが無いときだけ() {
        assert!(live_memo_available("2026-12-19", "2026-12-19", false, true));
        assert!(live_memo_available("2026-12-01", "2026-12-19", false, true));
        assert!(!live_memo_available("2026-12-20", "2026-12-19", false, true));
        assert!(!live_memo_available("2026-12-19", "2026-12-19", true, true));
        assert!(!live_memo_available("2026-12-19", "2026-12-19", false, false));
        assert!(!live_memo_available("", "2026-12-19", false, true));
    }

    #[test]
    fn 当日のタブにセットリストを足す() {
        let tabs = live_memo_show_tabs(true, false, true);
        assert_eq!(tabs[0].tab, ShowPageTab::Setlist);
        assert!(tabs.iter().any(|t| t.tab == ShowPageTab::Prediction));
        assert_eq!(live_memo_show_tabs(true, false, false), show_page_tabs(true, false));
        assert_eq!(live_memo_show_tabs(false, false, true), show_page_tabs(false, false));
    }

    #[test]
    fn 番号は曲だけに振り区切りに言葉を付ける() {
        let snap = bundle_snapshot();
        let entries = vec![
            song(snap, "標"),
            mark(LiveMemoEntryKind::Mc),
            song(snap, "初"),
            mark(LiveMemoEntryKind::Encore),
            song(snap, "ガラクタロード"),
            mark(LiveMemoEntryKind::Encore),
            mark(LiveMemoEntryKind::Announcement),
            mark(LiveMemoEntryKind::CostumeChange),
        ];
        let rows = live_memo_rows(snap, DAY2, &entries);
        let labels: Vec<_> = rows.iter().map(|r| (r.number, r.label.as_str())).collect();
        assert_eq!(
            labels,
            vec![(Some(1), "標"), (None, "MC"), (Some(2), "初"), (None, "アンコール"), (Some(3), "ガラクタロード"), (None, "ダブルアンコール"), (None, "告知"), (None, "衣装替え")]
        );
    }

    #[test]
    fn 候補は前の日の同じころの曲でメモ済みを除く() {
        let snap = bundle_snapshot();
        let empty = live_memo_candidates(snap, DAY2, &[], 3);
        assert_eq!(empty.heading, "DAY1 で同じころに歌った曲");
        let day1: Vec<String> = live_memo_rows(
            snap,
            DAY1,
            &snap.setlist_items_by_show[snap.show_index_by_id[DAY1] as usize]
                .iter()
                .map(|&i| LiveMemoEntry {
                    kind: LiveMemoEntryKind::Song,
                    song_id: Some(snap.songs[snap.setlist_items[i as usize].song as usize].id.clone()),
                    note: None,
                    singer_ids: None,
                })
                .collect::<Vec<_>>(),
        )
        .into_iter()
        .map(|r| r.label)
        .collect();
        // 何も無いとき: DAY1 の 1 曲目から。
        assert_eq!(empty.songs[0].title, day1[0]);
        assert_eq!(empty.songs.len(), 3);
        // 1 曲目をメモすると、それは候補から消え、2 曲目あたりが先頭に来る。
        let first = LiveMemoEntry {
            kind: LiveMemoEntryKind::Song,
            song_id: Some(empty.songs[0].song_id.clone()),
            note: None,
            singer_ids: None,
        };
        let next = live_memo_candidates(snap, DAY2, &[first], 3);
        assert!(next.songs.iter().all(|s| s.song_id != empty.songs[0].song_id));
        assert_eq!(next.songs[0].title, day1[1]);
    }

    #[test]
    fn 探す対象は公演のブランドの曲() {
        let snap = bundle_snapshot();
        let pool = live_memo_song_pool(snap, DAY2);
        assert!(pool.iter().any(|s| s.title == "標"));
        assert!(pool.iter().any(|s| s.title == "→→→SP"), "学マスも参加している合同曲は入る");
        let gakumas = snap.events[snap.shows[snap.show_index_by_id[DAY2] as usize].event as usize].brand_id.clone().unwrap();
        assert!(pool.iter().all(|s| snap.song(&s.song_id).unwrap().belongs_to_brand(&gakumas)));
        assert!(live_memo_song_pool(snap, "nope").is_empty());
    }

    #[test]
    fn 下書きは区切りで_section_を決め元の歌唱メンバーを出演者で絞る() {
        let snap = bundle_snapshot();
        let entries = vec![
            song(snap, "雨上がりのアイリス"),
            mark(LiveMemoEntryKind::Mc),
            mark(LiveMemoEntryKind::Encore),
            song(snap, "ガラクタロード"),
        ];
        let draft = live_memo_draft(snap, DAY2, &entries);
        assert_eq!(draft.len(), 3, "MC は出さない");
        assert_eq!(draft[0].number, 1);
        assert_eq!(draft[0].section, None);
        assert!(!draft[0].singer_ids.is_empty());
        assert_eq!(draft[1].divider.as_deref(), Some("アンコール"));
        assert_eq!(draft[2].number, 2);
        assert_eq!(draft[2].section.as_deref(), Some("アンコール"));
        let presence: HashSet<String> = show_presence(snap, snap.show_index_by_id[DAY2])
            .into_iter()
            .map(|i| snap.idols[i as usize].id.clone())
            .collect();
        assert!(draft.iter().flat_map(|r| &r.singer_ids).all(|id| presence.contains(id)));
    }

    const KARMA_SHOW: &str =
        "sh_the_idolm@ster_shiny_colors_song_for_prism_karma_naraku_発売記念イベント_2";

    /// ユニットを選ぶとメンバー全員が歌った人に入り、行と確認ではユニット名で読める。補足は notes に入る。
    #[test]
    fn ユニットで選んだ歌った人と補足() {
        let snap = bundle_snapshot();
        let units = live_memo_units(snap, KARMA_SHOW);
        let fumage = units.iter().find(|u| u.name == "Fumage").expect("Fumage がある");
        assert!(fumage.all_present, "出演している 2 人のユニットは先に出る");
        assert!(units[0].all_present);
        let mut entry = song(snap, "Karma");
        entry.singer_ids = Some(fumage.member_ids.clone());
        entry.note = Some(" Piano ver. ".into());
        let rows = live_memo_rows(snap, KARMA_SHOW, &[entry.clone(), mark(LiveMemoEntryKind::CostumeChange)]);
        assert_eq!(rows[0].detail, "Fumage / Piano ver.");
        assert_eq!(rows[1].number, None, "衣装替えは曲数に数えない");
        let draft = live_memo_draft(snap, KARMA_SHOW, &[mark(LiveMemoEntryKind::Announcement), entry]);
        assert_eq!(draft.len(), 1, "告知は確認に出さない");
        assert_eq!(draft[0].singer_ids, fumage.member_ids);
        assert_eq!(draft[0].note.as_deref(), Some("Piano ver."));
        assert_eq!(live_memo_singers_line(snap, KARMA_SHOW, &fumage.member_ids), "Fumage");
    }

    #[test]
    fn 歌った人の一行() {
        let snap = bundle_snapshot();
        let show = snap.show_index_by_id[DAY2];
        let all: Vec<String> = show_presence(snap, show).into_iter().map(|i| snap.idols[i as usize].id.clone()).collect();
        assert_eq!(live_memo_singers_line(snap, DAY2, &all), format!("全員（{}人）", all.len()));
        assert_eq!(live_memo_singers_line(snap, DAY2, &[]), "");
        let two = vec![all[1].clone(), all[0].clone()];
        let first = snap.idols[snap.idol_index_by_id[&all[0]] as usize].name.clone();
        assert!(live_memo_singers_line(snap, DAY2, &two).starts_with(&first), "出演の並び");
    }
}
