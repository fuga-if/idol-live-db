//! 公演のセトリを画像にして共有する (X 向け) ための中身を、1 公演ぶんまとめて組む。
//!
//! 画像は 2 種類:
//!
//! - **セトリ** … 横長 2 段組。各曲に曲順・ジャケット・曲名・歌唱者 (1 人ずつアイドルの色)・
//!   右端に「初披露」か「N か月ぶり」と「N 回目」。前回から [`LONG_GAP_MONTHS`] か月以上
//!   空いた曲は強く見せる。
//! - **歌唱メンバー表** … 行 = 曲、列 = 出演者。歌った所にその曲での色の丸、最後に人ごとの曲数。
//!
//! 画面 (iOS / Android) はここが返したものを並べて描くだけにする。名義・全員・オリメン・
//! 何回目・いつぶりは [`crate::domain::setlist_row_meta`] の答えをそのまま使い、
//! ここで足すのは「画像で何を出すか」の判断 (オリメンの札は完全一致だけ・長い間隔の強調・
//! 文字色を地に合わせて読める濃さにする・表の列と曲数) だけ。
//!
//! # 色
//!
//! 歌唱者の色は [`Snapshot::idol_color_in_song`] — ユニットの持ち歌ならユニットでの色
//! (`unit_members.color`。シャニマスの PJ: REFRAC7IONS は本人の色と違う)。
//! 文字に使うので、白地・黒地それぞれで [`MIN_TEXT_CONTRAST`] を満たすまで明度をずらした
//! 2 色を返す (丸は地の色に関係なく元の色)。

use crate::domain::color_engine::{contrast, hex_string, hex_to_rgb, hsl_to_rgb, normalized_hex, rgb_to_hsl};
use crate::domain::color_match::Rgb;
use crate::domain::date_display::date_parts;
use crate::domain::display_language::{tr, trf};
use crate::domain::event_detail_queries::{self as detail, PerformerNameMode};
use crate::domain::performance_gap::{months_between, OUTSIDE_RELEASE_EVENTS_NOTE};
use crate::domain::song_detail_queries::FIRST_PERFORMANCE_LABEL;
use crate::domain::screen_composition::SetlistDisplayMode;
use crate::domain::setlist_lineup::Lineup;
use crate::domain::setlist_notes::display_notes;
use crate::domain::setlist_row_meta::setlist_row_meta;
use crate::domain::share_text::{SharePayload, HASHTAG, WEB_ORIGIN};
use crate::domain::web_path::{detail_path, path_key, reserved_for};
use crate::domain::snapshot::Snapshot;
use crate::domain::unit_queries::{exact_matching_units, song_unit_sung_by_members};
use std::collections::{HashMap, HashSet};

/// 前回からこれだけ空いた曲は強く見せる (太字)。
pub const LONG_GAP_MONTHS: u32 = 6;
/// 歌唱者名の文字色が地に対して満たすコントラスト比 (WCAG AA 本文)。
pub const MIN_TEXT_CONTRAST: f64 = 4.5;
/// 白地の画像の地色 (アプリのシェアカードの off-white と同じ)。
pub const LIGHT_BACKGROUND: &str = "#FAFAF8";
/// 黒地の画像の地色 (アプリのシェアカードの near-black と同じ)。
pub const DARK_BACKGROUND: &str = "#0E0E12";
/// 出演者がこの人数までなら、全員で歌った行も「全員」と言わずに名前を並べる (リリイベの数人を
/// 「全員（2人）」と書いても何も伝わらない)。2026-12-19 に 6 人と決めた: 歌唱者の欄は 1 行 30 字ほどで、
/// 名前は平均 4 字なので 6 人まで 1 行に収まる。
pub const FULL_CAST_NAMES_MAX: usize = 6;
/// 名義と違う人が歌った曲 (原唱者が 1 人も歌っていない) に添える言葉。
pub const COVER_LABEL: &str = "カバー";
/// 歌唱メンバー表の最後の行の見出し。
pub const MATRIX_TOTAL_LABEL: &str = "歌った曲";
/// 歌唱メンバー表の曲の列の見出し。
pub const MATRIX_SONG_HEADING: &str = "曲";

/// 色 1 つを、白地・黒地それぞれで文字に使える濃さにしたもの。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct ShareInkColor {
    /// 元の色 (`#rrggbb`)。丸・小さな帯など、文字でないところに使う。
    pub base: String,
    /// 白地 ([`LIGHT_BACKGROUND`]) の上の文字色。
    pub on_light: String,
    /// 黒地 ([`DARK_BACKGROUND`]) の上の文字色。
    pub on_dark: String,
}

/// 歌唱者 1 人 (セトリの画像の 1 行に並べる)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct SetlistShareSinger {
    pub idol_id: String,
    /// 名前 (名前の出し方の設定に従う。併記はしない — 1 行に収めるため)。
    pub name: String,
    /// その曲を歌うときの色。分からなければ `None` (地の文字色で書く)。
    pub color: Option<ShareInkColor>,
}

/// セトリの 1 曲。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct SetlistShareRow {
    pub item_id: String,
    pub song_id: String,
    /// 曲順 (`01`)。曲数に合わせて桁を揃える。
    pub number_label: String,
    pub title: String,
    /// 曲名に小さく添える注記 (`… ver.`)。無ければ `None`。
    pub title_note: Option<String>,
    pub artwork_url: Option<String>,
    /// ジャケットが無いときに塗る色 (最初の歌唱者の色)。
    pub fallback_color: Option<String>,
    /// 歌唱者を 1 人ずつ。`singer_text` があるときは空。
    pub singers: Vec<SetlistShareSinger>,
    /// 歌唱者を名前で並べない行の 1 行 (`全員（13人）`・ユニット名・`DJ ○○`)。
    pub singer_text: Option<String>,
    /// 歌った人がユニットのメンバー全員と一致したら、そのユニット名 (`singer_text` にも入れてある)。
    pub unit_name: Option<String>,
    /// ユニットの色。DB にユニットの色が無いので今は常に `None` (地の文字色で書く)。
    pub unit_color: Option<ShareInkColor>,
    /// 歌唱者の後ろに添える札 (`オリメン` / `カバー`)。オリメンは原唱者と完全に一致した行、
    /// カバーは原唱者が 1 人も歌っていない行 (名義と違う人が歌った)。どちらも薄い色で書く。
    pub lineup_mark: Option<String>,
    /// 右端の上の段 (`初披露` / `2 か月ぶり` / `1 日ぶり`)。出すものが無ければ `None`。
    pub history_label: Option<String>,
    /// 上の段の横に小さく灰色で添える言葉。リリイベでしか歌っていなかった曲を
    /// リリイベ以外で初めて歌った行だけ `（リリイベ以外）`。
    pub history_note: Option<String>,
    /// 右端の下の段 (`15 回目`)。初披露と披露でない行は `None`。
    /// `（リリイベ以外）` の行は間隔と回数を並べる (`5 か月ぶり・3 回目`)。
    pub ordinal_label: Option<String>,
    pub is_first_performance: bool,
    /// 前回から [`LONG_GAP_MONTHS`] か月以上空いた (`history_label` を太字にする)。
    pub is_long_gap: bool,
    /// 歌唱メンバー表のこの行の印。`members` と同じ並びで、歌った人にその曲での色
    /// (色が分からなければ空文字)、歌っていない人は `None`。
    pub member_marks: Vec<Option<String>>,
}

/// 歌唱メンバー表の列 (出演者 1 人)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct SetlistShareMember {
    pub idol_id: String,
    pub name: String,
    /// その人のイメージカラー (見出しの小さな帯)。
    pub color: Option<ShareInkColor>,
    /// この公演で歌った曲数。
    pub song_count: u32,
}

/// 公演 1 つぶんの共有画像の中身。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct SetlistShareImageRecord {
    /// 頭の大きな名前 (ライブ名)。
    pub title: String,
    /// 日の名前 (`DAY2`)。ライブ名と同じ・含まれるときは `None`。
    pub day_label: Option<String>,
    /// `2026.11.08（日）・Kアリーナ横浜`。
    pub date_venue: String,
    pub rows: Vec<SetlistShareRow>,
    /// 歌唱メンバー表の列 (出演者 ∪ 歌唱者。出演の並び)。
    pub members: Vec<SetlistShareMember>,
    pub matrix_song_heading: String,
    pub matrix_total_label: String,
    /// 画像に添える本文と着地先 (この公演のページ)。曲目は画像に刷ってあるので本文は名前とタグだけ。
    pub share: SharePayload,
}

/// 公開サイトの公演ページ (`{WEB_ORIGIN}/shows/{id}/`)。画像を見た人がセトリの全体を開ける先。
/// API ドメインの着地ページ (`share_text::show_url`) は App Store への誘導しか無いので使わない。
/// パスは出面の書き出しと同じ規約 ([`crate::domain::web_path`])。
pub fn show_page_url(show_id: &str) -> String {
    let key = path_key(show_id, reserved_for("shows"), "shows");
    format!("{WEB_ORIGIN}{}", detail_path("shows", &key))
}

/// 画像に添える一言 (`<ライブ名> DAY2 のセトリ\n\n#アイドルライブDB`)。タグは画像に無くても
/// 本文に無いと X で検索に出ないので必ず付ける。
pub fn setlist_image_share_message(title: &str, day_label: Option<&str>) -> String {
    let name = match day_label {
        Some(day) => format!("{title} {day}"),
        None => title.to_string(),
    };
    format!("{name} のセトリ\n\n{HASHTAG}")
}

/// 色を、白地・黒地それぞれの文字色にする。無効な hex は `None`。
pub fn share_ink_color(hex: &str) -> Option<ShareInkColor> {
    let normalized = normalized_hex(hex)?;
    let base = hex_to_rgb(&normalized);
    Some(ShareInkColor {
        base: hex_string(base),
        on_light: hex_string(ink_on(base, LIGHT_BACKGROUND, true)),
        on_dark: hex_string(ink_on(base, DARK_BACKGROUND, false)),
    })
}

/// 色相・彩度を保ったまま、地から離れる向き (白地は暗く・黒地は明るく) に明度をずらして
/// [`MIN_TEXT_CONTRAST`] を満たす色。`color_engine::ensure_contrast` は向きを「地と比べて
/// 明るいか」で決めるので、白地より明るい色 (`#EFFDFF`) をさらに明るくしようとして止まる。
/// 画像の地は白か黒に決まっているので、向きは地で決める。
fn ink_on(fg: Rgb, bg_hex: &str, darken: bool) -> Rgb {
    let bg = hex_to_rgb(bg_hex);
    let hsl = rgb_to_hsl(fg);
    let mut l = hsl.l;
    let mut current = fg;
    while contrast(current, bg) < MIN_TEXT_CONTRAST {
        l += if darken { -0.01 } else { 0.01 };
        if !(0.0..=1.0).contains(&l) {
            break;
        }
        current = hsl_to_rgb(hsl.h, hsl.s, l);
    }
    current
}

/// `2026.11.08（日）`。読めない日付は原文。
pub fn share_date_label(date: &str) -> String {
    let parts = date_parts(date);
    let mut it = date.split('-');
    match (it.next(), it.next(), it.next(), parts.weekday) {
        (Some(y), Some(m), Some(d), Some(w)) if y.len() == 4 => trf("{y}.{m}.{d}（{w}）", &[("y", &y), ("m", &m), ("d", &d), ("w", &w)]),
        _ => date.to_string(),
    }
}

/// 曲順の桁 (100 曲以上なら 3 桁)。
fn number_label(number: usize, total: usize) -> String {
    let width = total.to_string().len().max(2);
    format!("{number:0width$}")
}

/// その曲を歌うときの色。曲の持ち主のユニットでの色 (`unit_members.color`) があればそれ、
/// 無ければこの公演でその人がユニットとして歌ったときの色 ([`show_unit_colors`])、無ければ本人の色。
fn color_in_show<'a>(snap: &'a Snapshot, show_colors: &'a HashMap<u32, String>, song: u32, idol: u32) -> Option<&'a str> {
    let own_unit = snap.songs[song as usize]
        .unit_id
        .as_ref()
        .and_then(|id| snap.unit_index_by_id.get(id))
        .and_then(|&ui| snap.member_colors_by_unit[ui as usize].iter().find(|(i, _)| *i == idol))
        .map(|(_, c)| c.as_str());
    own_unit
        .or(show_colors.get(&idol).map(String::as_str))
        .or(snap.idols[idol as usize].color.as_deref())
        .filter(|c| !c.is_empty())
}

/// この公演で、ユニットごとの色を持つユニット (シャニマスの PJ: REFRAC7IONS など) として歌った人の色。
///
/// ユニットの色は曲の持ち主のユニットにしか付かないので、そのままだとカバー曲 (Fumage が歌う「また明日」) や
/// 全員曲では本人の通常の色に戻ってしまう。公演の中で「歌った人が全員そのユニットのメンバー」の行
/// (曲の持ち主のユニットを先に、無ければ人数のいちばん少ないユニット) から、メンバーの色を拾っておき、
/// その公演の中ではその人をずっとその色で書く。先に出た行の色が勝つ。
pub fn show_unit_colors(snap: &Snapshot, items: &[u32]) -> HashMap<u32, String> {
    let mut colors: HashMap<u32, String> = HashMap::new();
    for &item in items {
        let row = &snap.setlist_items[item as usize];
        if !row.is_sung() {
            continue;
        }
        let singers: HashSet<u32> = snap.performers_by_item[item as usize].iter().copied().collect();
        if singers.is_empty() {
            continue;
        }
        let covers = |ui: u32| {
            !snap.member_colors_by_unit[ui as usize].is_empty()
                && singers.iter().all(|i| snap.members_by_unit[ui as usize].contains(i))
        };
        let own = snap.songs[row.song as usize]
            .unit_id
            .as_ref()
            .and_then(|id| snap.unit_index_by_id.get(id))
            .copied()
            .filter(|&ui| covers(ui));
        let unit = own.or_else(|| {
            (0..snap.units.len() as u32)
                .filter(|&ui| covers(ui))
                .min_by_key(|&ui| (snap.members_by_unit[ui as usize].len(), ui))
        });
        if let Some(ui) = unit {
            for (idol, color) in &snap.member_colors_by_unit[ui as usize] {
                if singers.contains(idol) && !color.is_empty() {
                    colors.entry(*idol).or_insert_with(|| color.clone());
                }
            }
        }
    }
    colors
}

/// 歌った人とメンバーがちょうど一致するユニット (2 人以上)。曲の持ち主のユニットを先に見て、
/// 無ければ持ち歌のあるユニットから 1 つだけ一致するもの (2 ユニット合同などは名前を並べる)。
pub fn matching_unit(snap: &Snapshot, song: u32, singers: &HashSet<u32>) -> Option<u32> {
    if singers.len() < 2 {
        return None;
    }
    let exact = |ui: u32| {
        let members: HashSet<u32> = snap.members_by_unit[ui as usize].iter().copied().collect();
        members == *singers
    };
    let own = snap.songs[song as usize].unit_id.as_ref().and_then(|id| snap.unit_index_by_id.get(id)).copied();
    if let Some(ui) = own.filter(|&ui| exact(ui)) {
        return Some(ui);
    }
    // 名義ユニットのメンバーだけで歌った (欠けた人がいる) 行もユニット歌唱。
    if let Some(ui) = song_unit_sung_by_members(snap, song, singers) {
        return Some(ui);
    }
    match exact_matching_units(snap, singers, &HashSet::new()).as_slice() {
        [ui] if exact(*ui) => Some(*ui),
        _ => None,
    }
}

/// 共有画像の中身。未知の show_id は `None`。
///
/// `venue` はプラットフォームが解決した会場名 (当時名)。`None` なら公演の会場文字列。
pub fn setlist_share_image(
    snap: &Snapshot,
    show_id: &str,
    mode: PerformerNameMode,
    venue: Option<&str>,
) -> Option<SetlistShareImageRecord> {
    let &show = snap.show_index_by_id.get(show_id)?;
    let show_rec = &snap.shows[show as usize];
    let event_name = snap.events[show_rec.event as usize].name.trim().to_string();
    let title = if event_name.is_empty() { show_rec.name.clone() } else { event_name.clone() };
    let day_label = Some(show_rec.name.trim().to_string())
        .filter(|name| !name.is_empty() && !event_name.contains(name.as_str()));
    let venue = venue
        .map(str::to_string)
        .or_else(|| show_rec.venue.clone())
        .map(|v| v.trim().to_string())
        .filter(|v| !v.is_empty());
    let date_venue = [Some(share_date_label(&show_rec.date)), venue]
        .into_iter()
        .flatten()
        .filter(|s| !s.is_empty())
        .collect::<Vec<_>>()
        .join(tr("・"));

    let is_character_live = detail::is_character_live(show_rec.performer_type.as_deref());
    // 名義・全員・オリメン・何回目・いつぶりはセトリの行と同じ答えを使う (詳細表示の答え。
    // 参加記録は渡さない — 画像は人に見せるもので、自分の回収は載せない)。
    let meta: HashMap<String, _> = setlist_row_meta(
        snap,
        show_id,
        mode,
        SetlistDisplayMode::Detailed,
        &[],
        &[],
    )
    .rows
    .into_iter()
    .map(|m| (m.item_id.clone(), m))
    .collect();
    let performers_by_item = detail::setlist_performers_by_item(snap, show_id);

    // 列: 出演者 ∪ 歌唱者 (出演の並び → 歌唱者の初出順)。
    let presence = detail::show_presence(snap, show);
    let column_of: HashMap<u32, usize> =
        presence.iter().enumerate().map(|(i, &idol)| (idol, i)).collect();
    let mut counts = vec![0u32; presence.len()];

    let items = &snap.setlist_items_by_show[show as usize];
    let total = items.len();
    let show_colors = show_unit_colors(snap, items);
    let rows: Vec<SetlistShareRow> = items
        .iter()
        .enumerate()
        .map(|(index, &item)| {
            let row = &snap.setlist_items[item as usize];
            let song = &snap.songs[row.song as usize];
            let m = meta.get(&row.id);
            let sung = row.is_sung();
            let empty = Vec::new();
            let performers = performers_by_item.get(&row.id).unwrap_or(&empty);

            let color_in_song = |idol: u32| color_in_show(snap, &show_colors, row.song, idol);
            let singers: Vec<SetlistShareSinger> = performers
                .iter()
                .map(|p| {
                    let idol = snap.idol_index_by_id.get(&p.idol_id).copied();
                    SetlistShareSinger {
                        idol_id: p.idol_id.clone(),
                        name: detail::performer_display_name(p, mode, is_character_live).primary,
                        color: idol.and_then(color_in_song).and_then(share_ink_color),
                    }
                })
                .collect();
            let full_cast = m.is_some_and(|m| m.is_full_cast);
            let singer_set: HashSet<u32> = snap.performers_by_item[item as usize].iter().copied().collect();
            // ユニットのメンバー全員と一致 → ユニット名 (全員曲は「全員」のほうを優先)。
            let unit = if sung && !(full_cast && presence.len() > FULL_CAST_NAMES_MAX) {
                matching_unit(snap, row.song, &singer_set)
            } else {
                None
            };
            // 名前を並べる行: 歌った行で、歌唱者が分かっていて、全員ではない (出演者が少なければ全員でも並べる)。
            let says_full_cast = full_cast && presence.len() > FULL_CAST_NAMES_MAX;
            let lists_names = sung && !singers.is_empty() && !says_full_cast && unit.is_none();
            let singer_text = if lists_names {
                None
            } else if says_full_cast && sung {
                Some(trf("全員（{n}人）", &[("n", &presence.len())]))
            } else if let Some(ui) = unit {
                Some(snap.units[ui as usize].name.clone())
            } else {
                m.and_then(|m| m.performer_label.clone())
            };
            let lineup_mark = m.and_then(|m| m.lineup.as_ref()).and_then(|l| match l.kind {
                Lineup::Original => Some(l.label.clone()),
                Lineup::Cover => Some(tr(COVER_LABEL).to_string()),
                _ => None,
            });

            let performance = sung && m.is_some_and(|m| m.ordinal > 0);
            let outside_release = performance && m.is_some_and(|m| m.is_first_outside_release_events);
            let is_first = performance && (outside_release || m.is_some_and(|m| m.is_first_performance));
            let history_label = if !performance {
                None
            } else if outside_release {
                Some(tr(FIRST_PERFORMANCE_LABEL).to_string())
            } else if is_first {
                m.map(|m| m.ordinal_label.clone())
            } else {
                m.and_then(|m| m.since_label.clone())
            };
            let history_note = outside_release.then(|| tr(OUTSIDE_RELEASE_EVENTS_NOTE).to_string());
            let ordinal_label = if outside_release {
                m.map(|m| {
                    [m.since_label.clone(), Some(m.ordinal_label.clone())]
                        .into_iter()
                        .flatten()
                        .collect::<Vec<_>>()
                        .join(tr("・"))
                })
            } else {
                (performance && !is_first).then(|| m.map(|m| m.ordinal_label.clone())).flatten()
            };
            let is_long_gap = performance
                && !is_first
                && m.and_then(|m| m.previous_date.as_deref())
                    .and_then(|prev| months_between(prev, &show_rec.date))
                    .is_some_and(|months| months >= LONG_GAP_MONTHS);

            let mut member_marks: Vec<Option<String>> = vec![None; presence.len()];
            if sung {
                for &idol in &snap.performers_by_item[item as usize] {
                    if let Some(&col) = column_of.get(&idol) {
                        member_marks[col] = Some(
                            color_in_song(idol)
                                .and_then(normalized_hex)
                                .map(|h| format!("#{h}"))
                                .unwrap_or_default(),
                        );
                        counts[col] += 1;
                    }
                }
            }

            SetlistShareRow {
                item_id: row.id.clone(),
                song_id: song.id.clone(),
                number_label: number_label(index + 1, total),
                title: song.title.clone(),
                title_note: display_notes(row.notes.as_deref()).filter(|n| !n.trim().is_empty()),
                artwork_url: song.artwork_url.clone().filter(|u| !u.is_empty()),
                fallback_color: singers.iter().find_map(|s| s.color.as_ref().map(|c| c.base.clone())),
                singers: if lists_names { singers } else { Vec::new() },
                singer_text,
                unit_name: unit.map(|ui| snap.units[ui as usize].name.clone()),
                unit_color: None,
                lineup_mark,
                history_label,
                history_note,
                ordinal_label,
                is_first_performance: is_first,
                is_long_gap,
                member_marks,
            }
        })
        .collect();

    let members = presence
        .iter()
        .zip(counts)
        .map(|(&idol, song_count)| {
            let rec = &snap.idols[idol as usize];
            let performer = detail::show_performer(snap, show, idol);
            let record = detail::SetlistPerformerRecord {
                idol_id: rec.id.clone(),
                display_name: performer.as_ref().map_or_else(|| rec.name.clone(), |p| p.name.clone()),
                idol_name: rec.name.clone(),
                idol_color: rec.color.clone(),
                performer_kind: performer.map_or(detail::PerformerKind::Voice, |p| p.kind),
            };
            SetlistShareMember {
                idol_id: rec.id.clone(),
                name: detail::performer_display_name(&record, mode, is_character_live).primary,
                color: show_colors
                    .get(&idol)
                    .map(String::as_str)
                    .or(rec.color.as_deref())
                    .and_then(share_ink_color),
                song_count,
            }
        })
        .collect();

    let share = SharePayload {
        message: setlist_image_share_message(&title, day_label.as_deref()),
        url: Some(show_page_url(show_id)),
    };
    Some(SetlistShareImageRecord {
        share,
        title,
        day_label,
        date_venue,
        rows,
        members,
        matrix_song_heading: tr(MATRIX_SONG_HEADING).to_string(),
        matrix_total_label: tr(MATRIX_TOTAL_LABEL).to_string(),
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::test_support::bundle_snapshot;

    const KARMA_SHOW: &str =
        "sh_the_idolm@ster_shiny_colors_song_for_prism_karma_naraku_発売記念イベント_2";
    const GAKUMAS_FINAL_DAY2: &str = "sh_学園アイドルマスター_live_tour_-標-_kアリーナ横浜公演_final_2";

    fn image(show_id: &str) -> SetlistShareImageRecord {
        setlist_share_image(bundle_snapshot(), show_id, PerformerNameMode::IdolOnly, None)
            .expect("公演がある")
    }

    #[test]
    fn 未知の公演は何も返さない() {
        assert!(setlist_share_image(bundle_snapshot(), "nope", PerformerNameMode::IdolOnly, None).is_none());
    }

    /// ユニットのメンバー全員で歌った曲はユニット名で書く。歌唱メンバー表は人ごとの丸で、
    /// 丸はユニットでの色 (unit_members.color)。本人の色ではない。
    #[test]
    fn ユニット曲はユニット名で表はユニットでの色() {
        let img = image(KARMA_SHOW);
        let row = &img.rows[0];
        assert_eq!(row.singer_text.as_deref(), Some("Fumage"));
        assert_eq!(row.unit_name.as_deref(), Some("Fumage"));
        assert!(row.singers.is_empty());
        assert_eq!(row.lineup_mark.as_deref(), Some("オリメン"));
        // 歌唱メンバー表の丸も同じ色。
        let col = img.members.iter().position(|m| m.idol_id == "sc_浅倉透").unwrap();
        assert_eq!(row.member_marks[col].as_deref(), Some("#719bad"));
        // 列の見出しも、この公演でユニットとして歌ったときの色 (本人の #50D0D0 ではない)。
        assert_eq!(img.members[col].color.as_ref().unwrap().base, "#719bad");
    }

    /// リリイベ (2024-01-21) でしか歌っていなかった Imitation Ghost を 2024-03-03 のライブで歌った。
    /// 上の段は `初披露` + 小さく `（リリイベ以外）`、下の段に間隔と回数を残す。
    #[test]
    fn リリイベ以外の初披露は印に添えて間隔と回数を残す() {
        let img = image("sh_L0887");
        let row = img.rows.iter().find(|r| r.song_id == "sc_imitation_ghost").expect("歌っている");
        assert!(row.is_first_performance);
        assert_eq!(row.history_label.as_deref(), Some("初披露"));
        assert_eq!(row.history_note.as_deref(), Some("（リリイベ以外）"));
        assert_eq!(row.ordinal_label.as_deref(), Some("1 か月ぶり・3 回目"));
        // リリイベの公演そのものでは今までどおり。
        let release = image("sh_L0872");
        let r = release.rows.iter().find(|r| r.song_id == "sc_imitation_ghost").expect("歌っている");
        assert_eq!((r.history_label.as_deref(), r.history_note.as_deref()), (Some("初披露"), None));
    }

    /// 名義ユニットのメンバーだけで歌えば、欠けた人がいてもユニット名で書く
    /// (2025-12-28 の公演でアンティーカ 5 人のうち 3 人が歌った『橙より未来』)。
    #[test]
    fn メンバーが欠けてもユニットのメンバーだけならユニット名() {
        let img = image("sh_L1220");
        let row = img.rows.iter().find(|r| r.song_id == "sc_橙より未来").expect("歌っている");
        assert_eq!(row.unit_name.as_deref(), Some("アンティーカ"));
        assert_eq!(row.singer_text.as_deref(), Some("アンティーカ"));
        assert!(row.singers.is_empty());
    }

    #[test]
    fn 文字色は白地でも黒地でも読める濃さ() {
        for hex in ["#EFFDFF", "#F8C112", "#A2FD47", "#0E0E12", "#719BAD"] {
            let c = share_ink_color(hex).unwrap();
            let light = contrast(hex_to_rgb(&c.on_light), hex_to_rgb(LIGHT_BACKGROUND));
            let dark = contrast(hex_to_rgb(&c.on_dark), hex_to_rgb(DARK_BACKGROUND));
            assert!(light >= MIN_TEXT_CONTRAST, "{hex} 白地 {light}");
            assert!(dark >= MIN_TEXT_CONTRAST, "{hex} 黒地 {dark}");
        }
        assert!(share_ink_color("not a color").is_none());
    }

    #[test]
    fn 頭はライブ名と日と日付会場() {
        let img = image(GAKUMAS_FINAL_DAY2);
        assert!(img.title.contains("LIVE TOUR -標-"), "{}", img.title);
        assert_eq!(img.day_label.as_deref(), Some("DAY2"));
        assert!(img.date_venue.starts_with("2026.11.08（日）"), "{}", img.date_venue);
        // 会場は画面が渡した名前を使う。
        let named = setlist_share_image(
            bundle_snapshot(), GAKUMAS_FINAL_DAY2, PerformerNameMode::IdolOnly, Some("会場X"),
        )
        .unwrap();
        assert_eq!(named.date_venue, "2026.11.08（日）・会場X");
        assert!(img.share.message.ends_with("DAY2 のセトリ\n\n#アイドルライブDB"), "{}", img.share.message);
        assert_eq!(
            img.share.url.as_deref(),
            Some("https://idollivedb.fugaapp.site/shows/sh_学園アイドルマスター_live_tour_-標-_kアリーナ横浜公演_final_2/")
                .map(|_| show_page_url(GAKUMAS_FINAL_DAY2))
                .as_deref()
        );
        assert_eq!(
            show_page_url("sh_shiny_the_first_refrac7ions_still_blue_1"),
            "https://idollivedb.fugaapp.site/shows/sh_shiny_the_first_refrac7ions_still_blue_1/"
        );
    }

    #[test]
    fn 行は曲順と右端の札と表の印が揃う() {
        let img = image(GAKUMAS_FINAL_DAY2);
        assert!(!img.rows.is_empty());
        assert_eq!(img.rows[0].number_label, "01");
        for row in &img.rows {
            assert_eq!(row.member_marks.len(), img.members.len());
            // 名前を並べる行と 1 行で言う行は排他。
            assert!(row.singers.is_empty() || row.singer_text.is_none(), "{}", row.title);
            if row.is_first_performance {
                assert_eq!(row.history_label.as_deref(), Some("初披露"));
                assert!(row.ordinal_label.is_none());
                assert!(!row.is_long_gap);
            }
            if let Some(ord) = &row.ordinal_label {
                assert!(ord.ends_with("回目"), "{ord}");
            }
            if let Some(mark) = &row.lineup_mark {
                assert!(mark == "オリメン" || mark == COVER_LABEL, "{mark}");
            }
        }
        // 人ごとの曲数は表の印の数と同じ。
        for (col, member) in img.members.iter().enumerate() {
            let marked = img.rows.iter().filter(|r| r.member_marks[col].is_some()).count() as u32;
            assert_eq!(member.song_count, marked, "{}", member.name);
        }
    }

    /// カバー曲 (曲の持ち主にユニットの色が無い) でも、公演でユニットとして歌った人はユニットでの色。
    /// 「また明日」をカバーした Fumage の浅倉透は Fumage での色 (#719BAD)。本人の色 (#50D0D0) ではない。
    #[test]
    fn カバーでも公演のユニットでの色() {
        let snap = bundle_snapshot();
        let show = snap.show_index_by_id[KARMA_SHOW];
        let colors = show_unit_colors(snap, &snap.setlist_items_by_show[show as usize]);
        let toru = snap.idol_index_by_id["sc_浅倉透"];
        assert_eq!(colors.get(&toru).map(String::as_str), Some("#719BAD"));
        // 持ち主のユニットに色の無い曲 (また明日) でも、この公演の色になる。
        let song = snap.song_index_by_id["sc_また明日"];
        assert_eq!(color_in_show(snap, &colors, song, toru), Some("#719BAD"));
        // 公演の色が無い人は本人の色。
        let empty = HashMap::new();
        assert_eq!(color_in_show(snap, &empty, song, toru), Some("#50D0D0"));
    }

    /// 原唱者が 1 人も歌っていない曲はカバー。
    #[test]
    fn 名義と違う人が歌った曲はカバー() {
        let snap = bundle_snapshot();
        // カバーのある公演を実データから探す (どこか 1 公演で足りる)。
        let found = snap.shows.iter().take(3000).find_map(|show| {
            let img = setlist_share_image(snap, &show.id, PerformerNameMode::IdolOnly, None)?;
            img.rows.into_iter().find(|r| r.lineup_mark.as_deref() == Some(COVER_LABEL))
        });
        let row = found.expect("カバーの行がある公演");
        assert!(row.singer_text.is_some() || !row.singers.is_empty());
    }

    #[test]
    fn 全員曲で名前を並べるのは6人まで() {
        assert_eq!(FULL_CAST_NAMES_MAX, 6);
    }

    #[test]
    fn 全員の行は人数で言う() {
        let img = image(GAKUMAS_FINAL_DAY2);
        let n = img.members.len();
        let full: Vec<_> = img.rows.iter().filter(|r| r.singer_text.as_deref() == Some(&format!("全員（{n}人）"))).collect();
        assert!(!full.is_empty(), "全体曲がある");
        assert!(full.iter().all(|r| r.singers.is_empty()));
    }

    #[test]
    fn 長い間隔は6か月から() {
        assert_eq!(months_between("2026-05-08", "2026-11-08"), Some(6));
        assert_eq!(months_between("2026-05-09", "2026-11-08"), Some(5));
        assert_eq!(share_date_label("2026-11-08"), "2026.11.08（日）");
        assert_eq!(share_date_label("2026-11"), "2026-11");
        assert_eq!(number_label(3, 29), "03");
        assert_eq!(number_label(3, 120), "003");
    }
}
