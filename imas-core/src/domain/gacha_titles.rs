//! 集めた称号の並べ方と探し方。
//!
//! 数が増えても探せるように、種類・ブランドで絞り、レア度順か新しい順に並べ、名前で探す。
//! 「集めた称号」と、付ける称号を選ぶ画面が同じものを使う。
//!
//! 名前で探すと、持っているもの・そのアイドルの曲とユニット・まだ持っていないもの の順に出る。
//! 「この曲の称号を持っているか」が、一覧を送らずに分かる。

use std::cmp::Reverse;
use std::collections::{HashMap, HashSet};

use chrono::{DateTime, NaiveDate};

use crate::domain::display_language::{tr, trf};
use crate::domain::gacha::{GachaItemKind, GachaRarity, GachaTitleInput, GACHA_BRANDS};
use crate::domain::gacha_collection::{entry, id_at, pool_indexes, GachaEntry};
use crate::domain::jst_day::jst;
use crate::domain::snapshot::Snapshot;
use crate::domain::text_search_index::prepare_needle;

/// これより多く持っていたら、検索とブランドと種類の切り替えを出す。少ないうちは一目で見える。
const TOOLS_OVER: usize = 30;
/// これより多く並ぶときだけ、レア度へ飛ぶ印を出す。
const JUMP_OVER: usize = 60;
/// 探して出す、まだ持っていないものの数の上限。
const MISSING_LIMIT: usize = 30;
/// 名前に当たったアイドルがこれより多いときは、曲とユニットまでは出さない (「あ」の 1 字など)。
const IDOL_LIMIT: usize = 3;

#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum GachaTitleOrder {
    /// UR から。同じレア度の中は、あとから出たものが先。
    Rarity,
    /// はじめて出た日が新しいものから。
    Newest,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct GachaTitleQuery {
    /// None はすべて。
    pub kind: Option<GachaItemKind>,
    /// None は全ブランド。名前で探しているときは見ない。
    pub brand: Option<String>,
    pub order: GachaTitleOrder,
    /// 検索欄の文字。空なら探していない。
    pub text: String,
    /// 日本時間の今日 (`2026-12-28`)。
    pub today: String,
    /// 探したときに、まだ持っていないものも出すか。付ける称号を選ぶ画面では出さない。
    pub includes_missing: bool,
}

/// 種類の切り替え 1 つ。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct GachaTitleTab {
    /// None はすべて。
    pub kind: Option<GachaItemKind>,
    pub label: String,
    /// 持っている数 (探しているときは、そのうち当たった数)。
    pub count: u32,
}

/// 絞り込めるブランド (1 つでも持っているもの)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct GachaTitleBrand {
    pub id: String,
    pub name: String,
    pub color: Option<String>,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct GachaTitleEntry {
    /// 種類と id。一覧の中で 1 つだけ。
    pub key: String,
    pub entry: GachaEntry,
    /// 出た回数。持っていなければ 0。
    pub count: u32,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct GachaTitleSection {
    pub id: String,
    /// レア度順のときの、そのレア度。見出しは札で出す。
    pub rarity: Option<GachaRarity>,
    /// 「今日」「持っている」。レア度順のときは「SSR」。
    pub label: String,
    pub entries: Vec<GachaTitleEntry>,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct GachaTitleShelf {
    /// 検索・ブランド・種類の切り替えを出すか。
    pub shows_tools: bool,
    /// 右端に、レア度へ飛ぶ印を出すか。
    pub shows_jump: bool,
    pub tabs: Vec<GachaTitleTab>,
    pub brands: Vec<GachaTitleBrand>,
    /// 空の区切りは入らない。
    pub sections: Vec<GachaTitleSection>,
}

/// 持っている称号 1 つ。
struct Held {
    entry: GachaEntry,
    count: u32,
    /// はじめて出た日時 (サーバーの ISO 8601)。
    first: String,
    /// マスタでの添字。アプリの曲のデータがまだ古いと無い。
    index: Option<usize>,
}

impl Held {
    fn item(&self) -> GachaTitleEntry {
        GachaTitleEntry { key: key_of(self.entry.kind, &self.entry.id), entry: self.entry.clone(), count: self.count }
    }
}

fn key_of(kind: GachaItemKind, id: &str) -> String {
    format!("{}:{id}", kind.id())
}

fn index_of(snap: &Snapshot, kind: GachaItemKind, id: &str) -> Option<usize> {
    let map = match kind {
        GachaItemKind::Song => &snap.song_index_by_id,
        GachaItemKind::Idol => &snap.idol_index_by_id,
        GachaItemKind::Unit => &snap.unit_index_by_id,
        GachaItemKind::Event => &snap.event_index_by_id,
    };
    map.get(id).map(|&i| i as usize)
}

/// サーバーの `titles[]` を、手元の名前・絵と合わせる。前の版の応答では同じものがレア度ごとに分かれているので、
/// いちばん上のレア度の 1 つにまとめる。
fn held(snap: &Snapshot, titles: &[GachaTitleInput]) -> Vec<Held> {
    let mut at: HashMap<(GachaItemKind, &str), usize> = HashMap::with_capacity(titles.len());
    let mut out: Vec<Held> = Vec::with_capacity(titles.len());
    for t in titles {
        let (Some(kind), Some(rarity)) = (GachaItemKind::parse(&t.kind), GachaRarity::parse(&t.rarity)) else { continue };
        let first = t.first_drawn_at.clone().unwrap_or_default();
        if let Some(&i) = at.get(&(kind, t.id.as_str())) {
            let h = &mut out[i];
            h.entry.rarity = h.entry.rarity.max(Some(rarity));
            h.count += t.count;
            if h.first.is_empty() || (!first.is_empty() && first < h.first) {
                h.first = first;
            }
            continue;
        }
        let index = index_of(snap, kind, &t.id);
        let mut e = match index {
            Some(i) => entry(snap, kind, i),
            None => GachaEntry {
                kind, id: t.id.clone(), title: t.title.clone(), brand_id: t.brand_id.clone(), color: t.color.clone(),
                artwork_url: None, date: None, rarity: None,
            },
        };
        e.rarity = Some(rarity);
        at.insert((kind, t.id.as_str()), out.len());
        out.push(Held { entry: e, count: t.count, first, index });
    }
    out
}

fn matches(snap: &Snapshot, kind: GachaItemKind, i: usize, needle: &[u8]) -> bool {
    let index = match kind {
        GachaItemKind::Song => &snap.song_search,
        GachaItemKind::Idol => &snap.idol_search,
        GachaItemKind::Unit => &snap.unit_search,
        GachaItemKind::Event => &snap.event_search,
    };
    index.get(i).is_some_and(|x| x.matches(needle))
}

/// はじめて出た日から今日まで何日か。読めなければ None。
fn days_since(first: &str, today: &str) -> Option<i64> {
    let day = DateTime::parse_from_rfc3339(first).ok()?.with_timezone(&jst()).date_naive();
    let today = NaiveDate::parse_from_str(today, "%Y-%m-%d").ok()?;
    Some((today - day).num_days())
}

/// 新しい順の見出し。
fn age_label(days: Option<i64>) -> (&'static str, &'static str) {
    match days {
        Some(d) if d <= 0 => ("today", tr("今日")),
        Some(1) => ("yesterday", tr("昨日")),
        Some(2..=6) => ("week", tr("7日以内")),
        Some(7..=29) => ("month", tr("30日以内")),
        _ => ("older", tr("それより前")),
    }
}

fn section(id: impl Into<String>, label: impl Into<String>, entries: Vec<GachaTitleEntry>) -> Option<GachaTitleSection> {
    (!entries.is_empty()).then(|| GachaTitleSection { id: id.into(), rarity: None, label: label.into(), entries })
}

/// 集めた称号。`titles` はサーバーの並び (レア度の高い順、同じレア度の中は最後に出た順) のまま渡す。
pub fn title_shelf(snap: &Snapshot, titles: &[GachaTitleInput], q: &GachaTitleQuery) -> GachaTitleShelf {
    let all = held(snap, titles);
    let shows_tools = all.len() > TOOLS_OVER;
    let brands = GACHA_BRANDS
        .iter()
        .filter(|b| all.iter().any(|h| h.entry.brand_id.as_deref() == Some(**b)))
        .map(|b| {
            let master = snap.brand_index_by_id.get(*b).map(|&i| &snap.brands[i as usize]);
            GachaTitleBrand {
                id: (*b).into(),
                name: master.map(|m| m.short_name.clone()).unwrap_or_else(|| (*b).into()),
                color: master.and_then(|m| m.color.clone()),
            }
        })
        .collect();

    let text = q.text.trim();
    if !text.is_empty() {
        let (tabs, sections) = search(snap, &all, q, text);
        return GachaTitleShelf { shows_tools, shows_jump: false, tabs, brands, sections };
    }

    let in_brand: Vec<&Held> =
        all.iter().filter(|h| q.brand.is_none() || h.entry.brand_id == q.brand).collect();
    let tabs = tabs(&in_brand);
    let mut shown: Vec<&Held> = in_brand.into_iter().filter(|h| q.kind.is_none_or(|k| h.entry.kind == k)).collect();
    let sections: Vec<GachaTitleSection> = match q.order {
        GachaTitleOrder::Rarity => GachaRarity::ALL
            .iter()
            .rev()
            .filter_map(|&r| {
                let rows = shown.iter().filter(|h| h.entry.rarity == Some(r)).map(|h| h.item()).collect();
                section(r.label(), r.label(), rows).map(|s| GachaTitleSection { rarity: Some(r), ..s })
            })
            .collect(),
        GachaTitleOrder::Newest => {
            // 同じ 10 連で出たものは日時が同じ。受け取った順のまま残す。
            shown.sort_by_key(|h| Reverse(h.first.as_str()));
            let mut out: Vec<GachaTitleSection> = Vec::new();
            for h in &shown {
                let (id, label) = age_label(days_since(&h.first, &q.today));
                match out.last_mut() {
                    Some(s) if s.id == id => s.entries.push(h.item()),
                    _ => out.extend(section(id, label, vec![h.item()])),
                }
            }
            out
        }
    };
    let shows_jump = q.order == GachaTitleOrder::Rarity && shown.len() > JUMP_OVER && sections.len() > 1;
    GachaTitleShelf { shows_tools, shows_jump, tabs, brands, sections }
}

fn tabs(of: &[&Held]) -> Vec<GachaTitleTab> {
    std::iter::once(GachaTitleTab { kind: None, label: tr("すべて").into(), count: of.len() as u32 })
        .chain(GachaItemKind::ALL.map(|k| GachaTitleTab {
            kind: Some(k),
            label: k.label().into(),
            count: of.iter().filter(|h| h.entry.kind == k).count() as u32,
        }))
        .collect()
}

/// 曲を歌っている人数。曲でなければ 0。
fn singer_count(snap: &Snapshot, h: &Held) -> usize {
    match (h.entry.kind, h.index) {
        (GachaItemKind::Song, Some(i)) => snap.artists_by_song[i].iter().filter(|a| a.role == "original").count(),
        _ => 0,
    }
}

fn search(snap: &Snapshot, all: &[Held], q: &GachaTitleQuery, text: &str) -> (Vec<GachaTitleTab>, Vec<GachaTitleSection>) {
    let needle = prepare_needle(text);
    let kind_ok = |k: GachaItemKind| q.kind.is_none_or(|x| x == k);
    // 手元のマスタに無いものは、サーバーから来た名前で見る。
    let hit = |h: &Held| match h.index {
        Some(i) => matches(snap, h.entry.kind, i, &needle),
        None => crate::domain::text_search_index::TextSearchIndex::new([&h.entry.title]).matches(&needle),
    };
    let mut mine: Vec<&Held> = all.iter().filter(|h| hit(h)).collect();
    mine.sort_by_key(|h| Reverse(h.entry.rarity));
    let tabs = tabs(&mine);
    let mut used: HashSet<(GachaItemKind, &str)> = mine.iter().map(|h| (h.entry.kind, h.entry.id.as_str())).collect();
    let owned = mine.iter().filter(|h| kind_ok(h.entry.kind)).map(|h| h.item()).collect();
    let mut sections: Vec<GachaTitleSection> = section("owned", tr("持っている"), owned).into_iter().collect();

    // 名前に当たったアイドルの、曲とユニット。
    let idols: Vec<usize> =
        pool_indexes(snap, None, GachaItemKind::Idol).into_iter().filter(|&i| matches(snap, GachaItemKind::Idol, i, &needle)).collect();
    if idols.len() <= IDOL_LIMIT {
        let label = |name: &str| match q.kind {
            None => Some(trf("{name}の曲とユニット", &[("name", &name)])),
            Some(GachaItemKind::Song) => Some(trf("{name}の曲", &[("name", &name)])),
            Some(GachaItemKind::Unit) => Some(trf("{name}のユニット", &[("name", &name)])),
            Some(GachaItemKind::Idol | GachaItemKind::Event) => None,
        };
        let by_index: HashMap<(GachaItemKind, usize), &Held> =
            all.iter().filter_map(|h| h.index.map(|i| ((h.entry.kind, i), h))).collect();
        for idol in idols {
            let Some(label) = label(&snap.idols[idol].name) else { continue };
            let songs = snap.songs_by_idol[idol].iter().filter(|l| l.role == "original").map(|l| (GachaItemKind::Song, l.song as usize));
            let units = snap.units_by_idol[idol].iter().map(|&u| (GachaItemKind::Unit, u as usize));
            let mut rows: Vec<&Held> = songs
                .chain(units)
                .filter(|&(k, _)| kind_ok(k))
                .filter_map(|x| by_index.get(&x).copied())
                .filter(|h| used.insert((h.entry.kind, h.entry.id.as_str())))
                .collect();
            // 歌っている人数の少ない曲 (ソロ) から。
            rows.sort_by_key(|h| (h.entry.kind != GachaItemKind::Song, singer_count(snap, h), Reverse(h.entry.rarity)));
            sections.extend(section(format!("idol:{}", snap.idols[idol].id), label, rows.iter().map(|h| h.item()).collect()));
        }
    }

    if q.includes_missing {
        let have: HashSet<(GachaItemKind, &str)> = all.iter().map(|h| (h.entry.kind, h.entry.id.as_str())).collect();
        let missing = GachaItemKind::ALL
            .iter()
            .filter(|&&k| kind_ok(k))
            .flat_map(|&k| pool_indexes(snap, None, k).into_iter().map(move |i| (k, i)))
            .filter(|&(k, i)| !have.contains(&(k, id_at(snap, k, i))) && matches(snap, k, i, &needle))
            .take(MISSING_LIMIT)
            .map(|(k, i)| GachaTitleEntry { key: key_of(k, id_at(snap, k, i)), entry: entry(snap, k, i), count: 0 })
            .collect();
        sections.extend(section("missing", tr("持っていない"), missing));
    }
    (tabs, sections)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::test_support::bundle_snapshot;

    const TODAY: &str = "2026-12-28";

    fn query() -> GachaTitleQuery {
        GachaTitleQuery {
            kind: None, brand: None, order: GachaTitleOrder::Rarity, text: String::new(), today: TODAY.into(), includes_missing: true,
        }
    }

    fn title(kind: GachaItemKind, id: &str, rarity: &str, first: &str) -> GachaTitleInput {
        GachaTitleInput {
            kind: kind.id().into(), id: id.into(), rarity: rarity.into(), title: "サーバーの名前".into(),
            brand_id: None, color: None, count: 1, first_drawn_at: Some(first.into()),
        }
    }

    fn song(name: &str) -> &'static str {
        &bundle_snapshot().songs.iter().find(|s| s.title == name && s.brand_id.as_deref() != Some("other")).unwrap().id
    }

    fn idol(name: &str) -> &'static str {
        &bundle_snapshot().idols.iter().find(|i| i.name == name).unwrap().id
    }

    /// ミリオンの曲を先頭から `n` 個。
    fn songs(n: usize) -> Vec<GachaTitleInput> {
        let snap = bundle_snapshot();
        pool_indexes(snap, Some("ml"), GachaItemKind::Song)
            .into_iter()
            .take(n)
            .map(|i| title(GachaItemKind::Song, &snap.songs[i].id, if i % 2 == 0 { "N" } else { "SR" }, "2026-12-27T00:00:00.000Z"))
            .collect()
    }

    fn labels(s: &GachaTitleShelf) -> Vec<(&str, usize)> {
        s.sections.iter().map(|s| (s.label.as_str(), s.entries.len())).collect()
    }

    #[test]
    fn tools_and_jump_appear_only_when_there_are_many() {
        let snap = bundle_snapshot();
        let few = title_shelf(snap, &songs(30), &query());
        assert!(!few.shows_tools && !few.shows_jump);
        assert!(title_shelf(snap, &songs(31), &query()).shows_tools);
        let many = title_shelf(snap, &songs(100), &query());
        assert!(many.shows_tools && many.shows_jump);
        assert!(!title_shelf(snap, &songs(100), &GachaTitleQuery { order: GachaTitleOrder::Newest, ..query() }).shows_jump);
        assert!(title_shelf(snap, &[], &query()).sections.is_empty());
    }

    #[test]
    fn rarity_order_goes_from_ur_and_keeps_the_given_order_inside() {
        let snap = bundle_snapshot();
        let t = vec![
            title(GachaItemKind::Song, song("Thank You!"), "N", "2026-12-20T00:00:00.000Z"),
            title(GachaItemKind::Idol, idol("最上静香"), "UR", "2026-12-01T00:00:00.000Z"),
            title(GachaItemKind::Song, song("蒼い鳥"), "N", "2026-12-27T00:00:00.000Z"),
        ];
        let s = title_shelf(snap, &t, &query());
        assert_eq!(labels(&s), vec![("UR", 1), ("N", 2)]);
        assert_eq!(s.sections[0].rarity, Some(GachaRarity::Ur));
        assert_eq!(s.sections[1].entries.iter().map(|e| e.entry.title.as_str()).collect::<Vec<_>>(), vec!["Thank You!", "蒼い鳥"]);
        assert_eq!(s.tabs.iter().map(|t| t.count).collect::<Vec<_>>(), vec![3, 2, 1, 0, 0]);
        assert_eq!(s.brands.iter().map(|b| b.id.as_str()).collect::<Vec<_>>(), vec!["765as", "ml"]);

        let ml = title_shelf(snap, &t, &GachaTitleQuery { brand: Some("ml".into()), ..query() });
        assert_eq!(ml.tabs.iter().map(|t| t.count).collect::<Vec<_>>(), vec![2, 1, 1, 0, 0]);
        let ml_songs = title_shelf(snap, &t, &GachaTitleQuery { brand: Some("ml".into()), kind: Some(GachaItemKind::Song), ..query() });
        assert_eq!(labels(&ml_songs), vec![("N", 1)]);
    }

    #[test]
    fn newest_order_is_split_by_japanese_days() {
        let snap = bundle_snapshot();
        let ids = songs(6);
        let firsts = [
            Some("2026-12-27T14:59:00.000Z"), // 日本時間では 27 日
            Some("2026-12-27T15:00:00.000Z"), // 日本時間では 28 日
            Some("2026-12-22T00:00:00.000Z"),
            Some("2026-11-29T00:00:00.000Z"),
            Some("2026-11-28T00:00:00.000Z"),
            None,
        ];
        let t: Vec<_> = ids.into_iter().zip(firsts).map(|(t, f)| GachaTitleInput { first_drawn_at: f.map(Into::into), ..t }).collect();
        let s = title_shelf(snap, &t, &GachaTitleQuery { order: GachaTitleOrder::Newest, ..query() });
        assert_eq!(labels(&s), vec![("今日", 1), ("昨日", 1), ("7日以内", 1), ("30日以内", 1), ("それより前", 2)]);
        assert_eq!(s.sections[0].entries[0].entry.id, t[1].id);
        assert!(s.sections.iter().all(|s| s.rarity.is_none()));
    }

    #[test]
    fn search_tells_owned_from_missing() {
        let snap = bundle_snapshot();
        let q = GachaTitleQuery { text: "さんきゅー".into(), kind: Some(GachaItemKind::Song), ..query() };
        let t = [title(GachaItemKind::Song, song("Thank You!"), "SSR", "2026-12-20T00:00:00.000Z")];
        let s = title_shelf(snap, &t, &q);
        assert_eq!((s.sections[0].id.as_str(), s.sections[0].entries[0].entry.title.as_str()), ("owned", "Thank You!"));
        let s = title_shelf(snap, &[], &q);
        assert_eq!(s.sections.len(), 1);
        let missing = &s.sections[0];
        assert_eq!(missing.id, "missing");
        assert!(missing.entries.iter().any(|e| e.entry.title == "Thank You!" && e.entry.rarity.is_none() && e.count == 0));
        assert!(title_shelf(snap, &[], &GachaTitleQuery { includes_missing: false, ..q }).sections.is_empty());
    }

    #[test]
    fn searching_an_idol_also_shows_their_songs_solo_first() {
        let snap = bundle_snapshot();
        let t = [
            title(GachaItemKind::Song, song("Thank You!"), "UR", "2026-12-20T00:00:00.000Z"),
            title(GachaItemKind::Song, song("Precious Grain"), "N", "2026-12-20T00:00:00.000Z"),
            title(GachaItemKind::Song, song("蒼い鳥"), "N", "2026-12-20T00:00:00.000Z"),
            title(GachaItemKind::Idol, idol("最上静香"), "SR", "2026-12-20T00:00:00.000Z"),
        ];
        let q = GachaTitleQuery { text: "もがみしずか".into(), brand: Some("765as".into()), includes_missing: false, ..query() };
        let s = title_shelf(snap, &t, &q);
        assert_eq!(s.sections[0].entries[0].entry.title, "最上静香");
        assert_eq!(s.sections[1].label, "最上静香の曲とユニット");
        assert_eq!(s.sections[1].entries[0].entry.title, "Precious Grain");
        assert!(!s.sections[1].entries.iter().any(|e| e.entry.title == "蒼い鳥"));
        let songs = title_shelf(snap, &t, &GachaTitleQuery { kind: Some(GachaItemKind::Song), ..q.clone() });
        assert_eq!(songs.sections[0].label, "最上静香の曲");
        assert!(title_shelf(snap, &t, &GachaTitleQuery { kind: Some(GachaItemKind::Event), ..q }).sections.is_empty());
    }

    #[test]
    fn split_rows_become_one_and_unknown_items_keep_the_server_name() {
        let snap = bundle_snapshot();
        let id = song("蒼い鳥");
        let t = [
            title(GachaItemKind::Song, id, "SR", "2026-12-27T00:00:00.000Z"),
            title(GachaItemKind::Song, id, "N", "2026-12-01T00:00:00.000Z"),
            title(GachaItemKind::Song, "song_not_yet_here", "R", "2026-12-27T00:00:00.000Z"),
        ];
        let s = title_shelf(snap, &t, &query());
        assert_eq!(labels(&s), vec![("SR", 1), ("R", 1)]);
        assert_eq!(s.sections[0].entries[0].count, 2);
        assert_eq!(s.sections[1].entries[0].entry.title, "サーバーの名前");
        let found = title_shelf(snap, &t, &GachaTitleQuery { text: "サーバー".into(), includes_missing: false, ..query() });
        assert_eq!(labels(&found), vec![("持っている", 1)]);
    }
}
