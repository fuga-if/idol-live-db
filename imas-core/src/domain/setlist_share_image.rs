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
use crate::domain::event_detail_queries::{self as detail, PerformerNameMode};
use crate::domain::performance_gap::months_between;
use crate::domain::screen_composition::SetlistDisplayMode;
use crate::domain::setlist_lineup::Lineup;
use crate::domain::setlist_notes::display_notes;
use crate::domain::setlist_row_meta::setlist_row_meta;
use crate::domain::share_text::{show_url, SharePayload, HASHTAG};
use crate::domain::snapshot::Snapshot;
use std::collections::HashMap;

/// 前回からこれだけ空いた曲は強く見せる (太字)。
pub const LONG_GAP_MONTHS: u32 = 6;
/// 歌唱者名の文字色が地に対して満たすコントラスト比 (WCAG AA 本文)。
pub const MIN_TEXT_CONTRAST: f64 = 4.5;
/// 白地の画像の地色 (アプリのシェアカードの off-white と同じ)。
pub const LIGHT_BACKGROUND: &str = "#FAFAF8";
/// 黒地の画像の地色 (アプリのシェアカードの near-black と同じ)。
pub const DARK_BACKGROUND: &str = "#0E0E12";
/// 出演者がこの人数までなら、全員で歌った行も「全員」と言わずに名前を並べる
/// (リリイベの 2 人を「全員（2人）」と書いても何も伝わらない)。
pub const FULL_CAST_NAMES_MAX: usize = 4;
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
    /// 歌唱者の後ろに添える札 (`オリメン`)。原唱者と完全に一致した行だけ。
    pub lineup_mark: Option<String>,
    /// 右端の上の段 (`初披露` / `2 か月ぶり` / `1 日ぶり`)。出すものが無ければ `None`。
    pub history_label: Option<String>,
    /// 右端の下の段 (`15 回目`)。初披露と披露でない行は `None`。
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
        (Some(y), Some(m), Some(d), Some(w)) if y.len() == 4 => format!("{y}.{m}.{d}（{w}）"),
        _ => date.to_string(),
    }
}

/// 曲順の桁 (100 曲以上なら 3 桁)。
fn number_label(number: usize, total: usize) -> String {
    let width = total.to_string().len().max(2);
    format!("{number:0width$}")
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
        .join("・");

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

            let color_in_song = |idol: u32| snap.idol_color_in_song(row.song, idol);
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
            // 名前を並べる行: 歌った行で、歌唱者が分かっていて、全員ではない (出演者が少なければ全員でも並べる)。
            let says_full_cast = full_cast && presence.len() > FULL_CAST_NAMES_MAX;
            let lists_names = sung && !singers.is_empty() && !says_full_cast;
            let singer_text = if lists_names {
                None
            } else if says_full_cast && sung {
                Some(format!("全員（{}人）", presence.len()))
            } else {
                m.and_then(|m| m.performer_label.clone())
            };
            let lineup_mark = m
                .and_then(|m| m.lineup.as_ref())
                .filter(|l| l.kind == Lineup::Original)
                .map(|l| l.label.clone());

            let performance = sung && m.is_some_and(|m| m.ordinal > 0);
            let is_first = performance && m.is_some_and(|m| m.is_first_performance);
            let history_label = if !performance {
                None
            } else if is_first {
                m.map(|m| m.ordinal_label.clone())
            } else {
                m.and_then(|m| m.since_label.clone())
            };
            let ordinal_label = (performance && !is_first).then(|| m.map(|m| m.ordinal_label.clone())).flatten();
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
                lineup_mark,
                history_label,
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
                color: rec.color.as_deref().and_then(share_ink_color),
                song_count,
            }
        })
        .collect();

    let share = SharePayload {
        message: setlist_image_share_message(&title, day_label.as_deref()),
        url: Some(show_url(show_id)),
    };
    Some(SetlistShareImageRecord {
        share,
        title,
        day_label,
        date_venue,
        rows,
        members,
        matrix_song_heading: MATRIX_SONG_HEADING.to_string(),
        matrix_total_label: MATRIX_TOTAL_LABEL.to_string(),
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

    /// ユニットの持ち歌は、ユニットでの色 (unit_members.color) で書く。本人の色ではない。
    #[test]
    fn ユニット曲の歌唱者はユニットでの色() {
        let img = image(KARMA_SHOW);
        let row = &img.rows[0];
        let toru = row.singers.iter().find(|s| s.idol_id == "sc_浅倉透").expect("浅倉透が歌った");
        let color = toru.color.as_ref().expect("色がある");
        assert_eq!(color.base, "#719bad", "Fumage での色 (本人の #50D0D0 ではない)");
        // 歌唱メンバー表の丸も同じ色。
        let col = img.members.iter().position(|m| m.idol_id == "sc_浅倉透").unwrap();
        assert_eq!(row.member_marks[col].as_deref(), Some("#719bad"));
        // 列の見出しは本人の色。
        assert_eq!(img.members[col].color.as_ref().unwrap().base, "#50d0d0");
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
        assert!(img.share.url.is_some());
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
                assert_eq!(mark, "オリメン");
            }
        }
        // 人ごとの曲数は表の印の数と同じ。
        for (col, member) in img.members.iter().enumerate() {
            let marked = img.rows.iter().filter(|r| r.member_marks[col].is_some()).count() as u32;
            assert_eq!(member.song_count, marked, "{}", member.name);
        }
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
