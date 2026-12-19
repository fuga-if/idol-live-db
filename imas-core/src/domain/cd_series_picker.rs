//! 「CDシリーズで絞る」の中身 (楽曲の絞り込みシートから開く画面)。
//!
//! 以前は 1,106 件の CD を文字コード順に 1 列で並べていた (うち 600 件超は配信の
//! `- Single` / `- EP`)。ブランドでも絞れず、目当ての CD に辿り着けなかった。
//! ここでは:
//!
//! - CD をシリーズ (`series_group`) でまとめ、新しい順に並べる。配信のシングルは最後に 1 行
//! - ブランドの札で絞る
//! - 検索欄はファンの呼び方で当てる: 略称 (スタマス・MA4・LTP。[`SERIES_ALIASES`])・番号
//!   (「スタマス 30」で 30 番を先頭)・CD 名に入ったアイドル名・曲名。アイドル名なら
//!   「◯◯が歌っているCD」へ進む行も出す
//!
//! 行の名前は、どの CD にも付く作品名 (`THE IDOLM@STER CINDERELLA GIRLS ` など) を落とす。

use crate::domain::display_join::non_empty;
use crate::domain::entity_resolution::{resolve_with_total, EntityKind};
use crate::domain::event_naming::event_short_name;
use crate::domain::name_spellings;
use crate::domain::snapshot::Snapshot;
use crate::domain::text_search_index::FoldedNeedle;
use std::collections::{BTreeMap, HashMap, HashSet};

/// シリーズの別名 (ファンの呼び方)。左の語 1 つを右の語に読み替えてから当てる。
///
/// 右は CD 名・シリーズ名にそのまま出てくる綴りにする (読み替えた後は普通の部分一致)。
/// `MA4` のように番号まで含む呼び方は番号ごと読み替える。
pub const SERIES_ALIASES: &[(&str, &str)] = &[
    ("スタマス", "STARLIGHT MASTER"),
    ("シンマス", "CINDERELLA MASTER"),
    ("プラナン", "STARLIGHT MASTER PLATINUM NUMBER"),
    ("MA", "MASTER ARTIST"),
    ("MA2", "MASTER ARTIST 2"),
    ("MA3", "MASTER ARTIST 3"),
    ("MA4", "MASTER ARTIST 4"),
    ("LTP", "LIVE THE@TER PERFORMANCE"),
    ("LTH", "LIVE THE@TER HARMONY"),
    ("LTD", "LIVE THE@TER DREAMERS"),
    ("LTF", "LIVE THE@TER FORWARD"),
    ("MTG", "MILLION THE@TER GENERATION"),
    ("MTW", "MILLION THE@TER WAVE"),
    ("SSR", "SPECIAL SOLO RECORDS"),
    ("ぷちます", "PETIT IDOLM@STER"),
    ("ソンプリ", "Song for Prism"),
];

/// 一覧に出す CD 名。どの CD にも付く作品名を 1 つ落とす (ライブ名の行表示と同じ表)。
pub fn cd_display_name(cd_series: &str) -> String {
    event_short_name(cd_series).to_string()
}

/// 配信のシングル (シリーズに属さない `- Single` / `- EP`)。
fn is_streaming_single(cd: &str) -> bool {
    let t = cd.trim_end();
    t.ends_with("- Single") || t.ends_with("- EP")
}

/// 行の種類 (押したときの行き先)。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq)]
pub enum CdPickerRowKind {
    /// シリーズ。押すとシリーズの中へ。
    Series,
    /// CD 1 枚。押すとその CD で絞る。
    Cd,
    /// 配信のシングルのまとまり。押すと中へ。
    Singles,
    /// 「◯◯が歌っているCD」。押すとそのアイドルの CD の一覧へ。
    SungBy,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct CdPickerRow {
    pub kind: CdPickerRowKind,
    /// シリーズ名 / cd_series / アイドル id (配信のシングルは空)。
    pub value: String,
    pub title: String,
    /// `52枚　最新 2026.07.15` / `シンデレラ　2015.09.12` / `2026.07.15　9曲`。
    pub subtitle: String,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct CdPickerSection {
    /// `シリーズ` / `CD` / `CD名に「律子」`。空なら見出しを出さない。
    pub title: String,
    pub count: Option<u32>,
    pub rows: Vec<CdPickerRow>,
}

/// シリーズ (または配信のシングル・あるアイドルの CD) の中。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct CdPickerGroup {
    pub title: String,
    /// `このシリーズ全部（52枚）`。押すとシリーズ丸ごとで絞る。
    pub all_label: String,
    /// シリーズ丸ごとを選んだときの `series_groups` (シリーズのとき)。
    pub all_series_group: Option<String>,
    /// シリーズ丸ごとを選んだときの `cd_series` (配信のシングル・アイドルの CD のとき)。
    pub all_cd_series: Vec<String>,
    /// 並びの説明 (`新しい順`)。
    pub order_label: String,
    pub rows: Vec<CdPickerRow>,
}

/// CD 1 枚ぶんの集計。
struct Cd<'a> {
    name: &'a str,
    group: Option<&'a str>,
    brands: Vec<&'a str>,
    latest: Option<&'a str>,
    songs: Vec<u32>,
}

/// スナップショットから CD を集める (cd_series の値ごと)。並びは cd_series の名前順。
fn collect_cds<'a>(snap: &'a Snapshot, brand_ids: &[String]) -> Vec<Cd<'a>> {
    let wanted: HashSet<&str> = brand_ids.iter().map(String::as_str).collect();
    let mut by_name: BTreeMap<&str, Cd> = BTreeMap::new();
    for (i, s) in snap.songs.iter().enumerate() {
        let Some(name) = non_empty(&s.cd_series) else { continue };
        let cd = by_name.entry(name).or_insert_with(|| Cd { name, group: None, brands: Vec::new(), latest: None, songs: Vec::new() });
        if cd.group.is_none() {
            cd.group = non_empty(&s.series_group);
        }
        for b in s.brand_ids() {
            if !cd.brands.contains(&b) {
                cd.brands.push(b);
            }
        }
        if let Some(d) = non_empty(&s.release_date) {
            if cd.latest.is_none_or(|l| d > l) {
                cd.latest = Some(d);
            }
        }
        cd.songs.push(i as u32);
    }
    by_name
        .into_values()
        .filter(|cd| wanted.is_empty() || cd.brands.iter().any(|b| wanted.contains(b)))
        .collect()
}

fn dotted(date: Option<&str>) -> String {
    date.map(|d| d.replace('-', ".")).unwrap_or_default()
}

fn brand_label<'a>(snap: &'a Snapshot, cd: &Cd) -> &'a str {
    cd.brands.first().and_then(|b| snap.brand_short_name(Some(b))).unwrap_or("")
}

/// 新しい順 (日付の無いものは最後)、同じ日は名前順。
fn newest_first(cds: &mut [&Cd]) {
    cds.sort_by(|a, b| b.latest.cmp(&a.latest).then(a.name.cmp(b.name)));
}

fn cd_row_in_group(cd: &Cd) -> CdPickerRow {
    // シリーズの中では、どの CD にも付くシリーズ名も省く (「SPECIAL SOLO RECORDS 秋月律子」→「秋月律子」)。
    let display = cd_display_name(cd.name);
    let title = cd
        .group
        .and_then(|g| display.strip_prefix(g))
        .map(|rest| rest.trim_start_matches([' ', '　', '#', '-']).trim())
        .filter(|rest| rest.chars().count() >= 2)
        .map(str::to_string)
        .unwrap_or(display);
    CdPickerRow {
        kind: CdPickerRowKind::Cd,
        value: cd.name.to_string(),
        title,
        subtitle: format!("{}　{}曲", dotted(cd.latest), cd.songs.len()),
    }
}

fn cd_row_in_search(snap: &Snapshot, cd: &Cd) -> CdPickerRow {
    CdPickerRow {
        kind: CdPickerRowKind::Cd,
        value: cd.name.to_string(),
        title: cd_display_name(cd.name),
        subtitle: format!("{}　{}", brand_label(snap, cd), dotted(cd.latest)),
    }
}

/// 「CDシリーズで絞る」の一覧。`query` が空ならシリーズの一覧、あれば当たった CD とシリーズ。
pub fn cd_picker(snap: &Snapshot, brand_ids: &[String], query: &str) -> Vec<CdPickerSection> {
    let cds = collect_cds(snap, brand_ids);
    if query.trim().is_empty() {
        return series_sections(&cds);
    }
    search_sections(snap, &cds, query)
}

fn series_sections(cds: &[Cd]) -> Vec<CdPickerSection> {
    let mut groups: HashMap<&str, (u32, Option<&str>)> = HashMap::new();
    let mut singles = 0u32;
    for cd in cds {
        match cd.group {
            Some(g) => {
                let e = groups.entry(g).or_insert((0, None));
                e.0 += 1;
                if cd.latest.is_some_and(|d| e.1.is_none_or(|l| d > l)) {
                    e.1 = cd.latest;
                }
            }
            None if is_streaming_single(cd.name) => singles += 1,
            None => {}
        }
    }
    let mut rows: Vec<(&str, u32, Option<&str>)> = groups.into_iter().map(|(g, (n, d))| (g, n, d)).collect();
    rows.sort_by(|a, b| b.2.cmp(&a.2).then(a.0.cmp(b.0)));
    let mut sections = vec![CdPickerSection {
        title: "シリーズ".to_string(),
        count: Some(rows.len() as u32),
        rows: rows
            .into_iter()
            .map(|(g, n, d)| CdPickerRow {
                kind: CdPickerRowKind::Series,
                value: g.to_string(),
                title: g.to_string(),
                subtitle: format!("{n}枚　最新 {}", dotted(d)),
            })
            .collect(),
    }];
    if singles > 0 {
        sections.push(CdPickerSection {
            title: String::new(),
            count: None,
            rows: vec![CdPickerRow {
                kind: CdPickerRowKind::Singles,
                value: String::new(),
                title: "配信のシングル".to_string(),
                subtitle: format!("{singles}"),
            }],
        });
    }
    sections
}

/// 検索語を語に分け、別名を読み替える。
fn expand_terms(query: &str) -> Vec<String> {
    let mut out = Vec::new();
    for term in query.split_whitespace() {
        let folded = imas_text_fold::fold(term);
        match SERIES_ALIASES.iter().find(|(alias, _)| imas_text_fold::fold(alias) == folded) {
            Some((_, full)) => out.push((*full).to_string()),
            None => out.push(term.to_string()),
        }
    }
    out
}

/// 語が数字だけか (番号として扱い、名前の中で早く出るものを先に並べる)。
fn is_number(term: &str) -> bool {
    !term.is_empty() && imas_text_fold::fold(term).chars().all(|c| c.is_ascii_digit())
}

/// 「◯◯が歌っているCD」と打たれたら、◯◯ を返す。
fn sung_by_phrase(query: &str) -> Option<&str> {
    const SUFFIXES: [&str; 6] = ["が歌っているCD", "が歌ってるCD", "が歌ったCD", "の歌っているCD", "が歌っているＣＤ", "の曲が入ったCD"];
    let q = query.trim();
    SUFFIXES.iter().find_map(|s| q.strip_suffix(s)).map(str::trim).filter(|s| !s.is_empty())
}

/// 語がちょうど 1 人のアイドルに決まるなら、その添字。
fn unique_idol(snap: &Snapshot, query: &str) -> Option<u32> {
    let found = resolve_with_total(snap, query, &[EntityKind::Idol], 2);
    if found.total != 1 {
        return None;
    }
    let id = &found.hits.first()?.id;
    snap.idol_index_by_id.get(id).copied()
}

/// そのアイドルが持ち歌として歌っている曲の入った CD。
fn cds_sung_by<'a, 'b>(snap: &Snapshot, cds: &'b [Cd<'a>], idol: u32) -> Vec<&'b Cd<'a>> {
    cds.iter()
        .filter(|cd| {
            cd.songs.iter().any(|&s| {
                snap.artists_by_song[s as usize].iter().any(|l| l.idol == idol && l.role == "original")
            })
        })
        .collect()
}

fn search_sections(snap: &Snapshot, cds: &[Cd], query: &str) -> Vec<CdPickerSection> {
    if let Some(name) = sung_by_phrase(query) {
        if let Some(idol) = unique_idol(snap, name) {
            let mut list = cds_sung_by(snap, cds, idol);
            newest_first(&mut list);
            return vec![CdPickerSection {
                title: format!("{}が歌っているCD", snap.idols[idol as usize].name),
                count: Some(list.len() as u32),
                rows: list.into_iter().map(|cd| cd_row_in_search(snap, cd)).collect(),
            }];
        }
    }
    let terms = expand_terms(query);
    let needles: Vec<FoldedNeedle> = terms.iter().map(|t| FoldedNeedle::new(t)).collect();
    let numbers: Vec<String> = terms.iter().filter(|t| is_number(t)).map(|t| imas_text_fold::fold(t)).collect();

    // CD: 名前 (読み・文字に戻した綴りも)・シリーズ名・収録曲の曲名に、語が全部当たる。
    let mut hits: Vec<(&Cd, usize)> = cds
        .iter()
        .filter(|cd| {
            let names = name_spellings::cd_spellings(cd.name, cd.group);
            let groups = cd.group.map(name_spellings::series_spellings).unwrap_or_default();
            needles.iter().all(|n| {
                names.iter().any(|x| n.matches(x))
                    || groups.iter().any(|x| n.matches(x))
                    || cd.songs.iter().any(|&s| snap.song_search[s as usize].matches(n.as_bytes()))
            })
        })
        .map(|cd| {
            // 番号は名前の中で早く出るものほど「その番号の CD」。
            let folded = imas_text_fold::fold(cd.name);
            let rank = numbers.iter().filter_map(|n| folded.find(n.as_str())).min().unwrap_or(usize::MAX);
            (cd, rank)
        })
        .collect();
    hits.sort_by(|(a, ra), (b, rb)| ra.cmp(rb).then(b.latest.cmp(&a.latest)).then(a.name.cmp(b.name)));

    // シリーズ: シリーズ名 (と別名の読み替え) に語が全部当たる。
    let mut series: BTreeMap<&str, (u32, &Cd)> = BTreeMap::new();
    for cd in cds {
        if let Some(g) = cd.group {
            let e = series.entry(g).or_insert((0, cd));
            e.0 += 1;
        }
    }
    let series_terms: Vec<&FoldedNeedle> =
        needles.iter().zip(&terms).filter(|(_, t)| !is_number(t)).map(|(n, _)| n).collect();
    let series_rows: Vec<CdPickerRow> = if series_terms.is_empty() {
        Vec::new()
    } else {
        series
            .iter()
            .filter(|(g, _)| {
                let spellings = name_spellings::series_spellings(g);
                series_terms.iter().all(|n| spellings.iter().any(|x| n.matches(x)))
            })
            .map(|(g, (n, cd))| CdPickerRow {
                kind: CdPickerRowKind::Series,
                value: g.to_string(),
                title: g.to_string(),
                subtitle: format!("{}　{n}枚", brand_label(snap, cd)),
            })
            .collect()
    };

    let idol = unique_idol(snap, query.trim());
    let mut sections = vec![CdPickerSection {
        title: if idol.is_some() { format!("CD名に「{}」", query.trim()) } else { "CD".to_string() },
        count: Some(hits.len() as u32),
        rows: hits.iter().map(|(cd, _)| cd_row_in_search(snap, cd)).collect(),
    }];
    if let Some(idol) = idol {
        let n = cds_sung_by(snap, cds, idol).len();
        if n > 0 {
            sections.push(CdPickerSection {
                title: String::new(),
                count: None,
                rows: vec![CdPickerRow {
                    kind: CdPickerRowKind::SungBy,
                    value: snap.idols[idol as usize].id.clone(),
                    title: format!("{}が歌っているCD", snap.idols[idol as usize].name),
                    subtitle: format!("{n}枚"),
                }],
            });
        }
    }
    if !series_rows.is_empty() {
        sections.push(CdPickerSection { title: "シリーズ".to_string(), count: None, rows: series_rows });
    }
    sections
}

/// シリーズの中。`kind` が `Singles` なら配信のシングル、`SungBy` ならそのアイドル (`value` = id) の CD。
pub fn cd_picker_group(snap: &Snapshot, brand_ids: &[String], kind: CdPickerRowKind, value: &str) -> CdPickerGroup {
    let cds = collect_cds(snap, brand_ids);
    let (title, mut list, series): (String, Vec<&Cd>, Option<String>) = match kind {
        CdPickerRowKind::Singles => (
            "配信のシングル".to_string(),
            cds.iter().filter(|cd| cd.group.is_none() && is_streaming_single(cd.name)).collect(),
            None,
        ),
        CdPickerRowKind::SungBy => {
            let idol = snap.idol_index_by_id.get(value).copied();
            (
                idol.map(|i| format!("{}が歌っているCD", snap.idols[i as usize].name)).unwrap_or_default(),
                idol.map(|i| cds_sung_by(snap, &cds, i)).unwrap_or_default(),
                None,
            )
        }
        CdPickerRowKind::Series | CdPickerRowKind::Cd => (
            value.to_string(),
            cds.iter().filter(|cd| cd.group == Some(value)).collect(),
            Some(value.to_string()),
        ),
    };
    newest_first(&mut list);
    CdPickerGroup {
        title,
        all_label: if series.is_some() {
            format!("このシリーズ全部（{}枚）", list.len())
        } else {
            format!("すべて（{}枚）", list.len())
        },
        all_cd_series: if series.is_some() { Vec::new() } else { list.iter().map(|cd| cd.name.to_string()).collect() },
        all_series_group: series,
        order_label: "新しい順".to_string(),
        rows: list.into_iter().map(cd_row_in_group).collect(),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::test_support::bundle_snapshot;

    fn ml() -> Vec<String> {
        vec!["ml".to_string()]
    }

    #[test]
    fn series_are_listed_newest_first_with_singles_last() {
        let sections = cd_picker(bundle_snapshot(), &ml(), "");
        let series = &sections[0];
        assert_eq!(series.title, "シリーズ");
        assert!(series.rows.len() > 10);
        assert_eq!(series.rows[0].title, "SPECIAL SOLO RECORDS", "{:?}", &series.rows[..3]);
        assert!(series.rows[0].subtitle.starts_with("52枚　最新 2026."), "{}", series.rows[0].subtitle);
        let dates: Vec<&str> = series.rows.iter().map(|r| r.subtitle.rsplit(' ').next().unwrap()).collect();
        assert!(dates.windows(2).all(|w| w[0] >= w[1]), "新しい順 {dates:?}");
        let last = sections.last().unwrap();
        assert_eq!(last.rows[0].kind, CdPickerRowKind::Singles);
        assert_eq!(last.rows[0].title, "配信のシングル");
    }

    #[test]
    fn brand_chip_narrows_the_series() {
        let cg = cd_picker(bundle_snapshot(), &["cg".to_string()], "");
        assert!(cg[0].rows.iter().any(|r| r.title == "STARLIGHT MASTER"));
        assert!(!cg[0].rows.iter().any(|r| r.title == "SPECIAL SOLO RECORDS"));
    }

    #[test]
    fn inside_a_series_all_and_newest_first() {
        let g = cd_picker_group(bundle_snapshot(), &[], CdPickerRowKind::Series, "SPECIAL SOLO RECORDS");
        assert_eq!(g.all_label, "このシリーズ全部（52枚）");
        assert_eq!(g.all_series_group.as_deref(), Some("SPECIAL SOLO RECORDS"));
        assert_eq!(g.order_label, "新しい順");
        assert_eq!(g.rows.len(), 52);
        assert!(!g.rows[0].title.starts_with("THE IDOLM@STER"), "作品名を落とす: {}", g.rows[0].title);
        assert!(!g.rows[0].title.starts_with("SPECIAL SOLO RECORDS"), "シリーズ名も落とす: {}", g.rows[0].title);
        assert!(g.rows[0].subtitle.ends_with("曲"));
    }

    #[test]
    fn abbreviation_and_number_put_that_cd_first() {
        let s = cd_picker(bundle_snapshot(), &[], "スタマス 30");
        let cds = &s[0];
        assert!(!cds.rows.is_empty());
        assert!(cds.rows[0].title.starts_with("STARLIGHT MASTER 30"), "{:?}", cds.rows);
        let s = cd_picker(bundle_snapshot(), &[], "スタマス");
        assert!(s.iter().any(|sec| sec.title == "シリーズ" && sec.rows.iter().any(|r| r.title == "STARLIGHT MASTER")));
        let s = cd_picker(bundle_snapshot(), &[], "MA4");
        assert!(s[0].rows.iter().all(|r| r.title.contains("MASTER ARTIST 4")), "{:?}", s[0].rows);
        assert!(!s[0].rows.is_empty());
        let s = cd_picker(bundle_snapshot(), &[], "LTP");
        assert!(!s[0].rows.is_empty());
    }

    #[test]
    fn idol_name_offers_the_cds_she_sings_on() {
        let s = cd_picker(bundle_snapshot(), &[], "律子");
        assert_eq!(s[0].title, "CD名に「律子」");
        assert!(!s[0].rows.is_empty());
        assert!(s[0].rows.iter().all(|r| imas_text_fold::fold(&r.title).contains("律子")), "{:?}", s[0].rows);
        let sung = s.iter().flat_map(|sec| &sec.rows).find(|r| r.kind == CdPickerRowKind::SungBy).expect("歌っているCD の行");
        assert_eq!(sung.title, "秋月律子が歌っているCD");
        let g = cd_picker_group(bundle_snapshot(), &[], CdPickerRowKind::SungBy, &sung.value);
        assert_eq!(format!("{}枚", g.rows.len()), sung.subtitle);
        let direct = cd_picker(bundle_snapshot(), &[], "律子が歌っているCD");
        assert_eq!(direct[0].rows.len(), g.rows.len());
    }

    #[test]
    fn readings_find_the_series_and_cds() {
        let s = cd_picker(bundle_snapshot(), &[], "リフラクションズ");
        assert!(s.iter().any(|sec| sec.title == "シリーズ" && sec.rows.iter().any(|r| r.title == "PJ: REFRAC7IONS")), "{s:?}");
        assert!(!s[0].rows.is_empty());
        let s = cd_picker(bundle_snapshot(), &[], "スターライトマスター 30");
        assert!(s[0].rows[0].title.starts_with("STARLIGHT MASTER 30"), "{:?}", s[0].rows);
        let s = cd_picker(bundle_snapshot(), &[], "refractions");
        assert!(!s[0].rows.is_empty());
    }

    #[test]
    fn song_title_finds_the_cd() {
        let s = cd_picker(bundle_snapshot(), &[], "蒼い鳥");
        assert!(!s[0].rows.is_empty());
    }
}
