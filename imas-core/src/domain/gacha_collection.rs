//! 称号ガチャに何が入っていて、どこまで集めたか。
//!
//! ガチャ画面の横に並ぶ券 (ALL・楽曲・各ブランド)・「出る称号」の一覧・「好きなSSRを選ぶ」の候補を、
//! 手元のマスタと、サーバーから受け取った持っている称号 (`titles[]`) から作る。
//!
//! コンプリートは、レア度に関係なく、そのガチャのもの (曲・アイドル・ユニット・公演) を 1 つずつ持っていること。
//! ALL には、どのブランドのガチャにも入らないもの (合同の曲・ライブ) も入る。

use std::cmp::Reverse;
use std::collections::HashMap;

use crate::domain::gacha::{
    idol_brand_prefix, is_original_title, GachaItemKind, GachaRarity, GachaTitleInput, GACHA_BRANDS,
    GACHA_EXCLUDED_BRANDS, GACHA_SONGS,
};
use crate::domain::display_language::tr;
use crate::domain::gacha_titles::GachaTitleBrand;
use crate::domain::snapshot::Snapshot;

/// ガチャに入っているもの 1 つ。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct GachaEntry {
    pub kind: GachaItemKind,
    pub id: String,
    pub title: String,
    pub brand_id: Option<String>,
    pub color: Option<String>,
    /// 曲のジャケット。
    pub artwork_url: Option<String>,
    /// 公演の初日 (`2026-12-26`)。
    pub date: Option<String>,
    /// 持っているレア度。持っていなければ None。
    pub rarity: Option<GachaRarity>,
}

/// 種類ごとの集まり具合。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct GachaKindProgress {
    pub kind: GachaItemKind,
    pub label: String,
    pub owned: u32,
    pub total: u32,
}

/// 集めた数の、レア度ごとの内訳。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct GachaRarityCount {
    pub rarity: GachaRarity,
    pub count: u32,
}

/// 横に並ぶ券 1 枚。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct GachaTicket {
    /// None は ALL。楽曲は [`GACHA_SONGS`]。
    pub brand: Option<String>,
    pub name: String,
    pub color: Option<String>,
    pub owned: u32,
    pub total: u32,
    /// コンプリートまでの残り。0 ならコンプリート。
    pub remaining: u32,
    /// 全部 UR までの残り。0 なら、もう引けない。
    pub ur_remaining: u32,
    /// 入っているものが無い種類は出さない。
    pub kinds: Vec<GachaKindProgress>,
    /// 楽曲の券だけ。種類が 1 つなので、種類の代わりに UR からのレア度の内訳を見せる。ほかの券は空。
    pub rarities: Vec<GachaRarityCount>,
    /// 楽曲の券だけ。「出る称号」で、種類の代わりに絞り込めるブランド。ほかの券は空。
    pub brands: Vec<GachaTitleBrand>,
    /// 券に並べる絵 (ジャケットとアイコン)。12 個。少なければその数だけ。
    pub art: Vec<GachaEntry>,
}

/// 「出る称号」の絞り込み。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum GachaOwnedFilter {
    All,
    Owned,
    Missing,
}

/// 「好きなSSRを選ぶ」の中身。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct GachaPickSheet {
    /// 選ぶとなるレア度。ふだんは SSR。SSR より下のものが残っていなければ UR。
    pub rarity: GachaRarity,
    pub entries: Vec<GachaEntry>,
}

/// そのガチャに入っているものの、マスタでの添字 (並びはマスタのまま)。`brand` None は ALL。
///
/// サーバーの `loadPool` と同じ絞り方 (曲は Ver.・Remix・REM@STER を除く、アイドルは選べるブランドの
/// id の頭のもの、ユニットは曲のあるもの、ライブは「〜出演部分」を除く)。
/// Other は ALL にも入れない。ブランドの無いものは ALL に入る。楽曲 ([`GACHA_SONGS`]) は、ALL に入っている曲だけ。
pub fn pool_indexes(snap: &Snapshot, brand: Option<&str>, kind: GachaItemKind) -> Vec<usize> {
    let brand = brand.filter(|b| !b.is_empty());
    if brand == Some(GACHA_SONGS) {
        return if kind == GachaItemKind::Song { pool_indexes(snap, None, kind) } else { Vec::new() };
    }
    let brand_ok = |b: Option<&str>| !b.is_some_and(|b| GACHA_EXCLUDED_BRANDS.contains(&b)) && (brand.is_none() || b == brand);
    match kind {
        GachaItemKind::Song => (0..snap.songs.len())
            .filter(|&i| is_original_title(&snap.songs[i].title) && brand_ok(snap.songs[i].brand_id.as_deref()))
            .collect(),
        GachaItemKind::Idol => (0..snap.idols.len())
            .filter(|&i| {
                let head = idol_brand_prefix(&snap.idols[i].id);
                GACHA_BRANDS.contains(&head) && brand_ok(Some(head))
            })
            .collect(),
        GachaItemKind::Unit => (0..snap.units.len())
            .filter(|&i| {
                snap.songs_by_unit.get(i).is_some_and(|s| !s.is_empty()) && brand_ok(Some(snap.units[i].brand_id.as_str()))
            })
            .collect(),
        GachaItemKind::Event => (0..snap.events.len())
            .filter(|&i| !snap.events[i].name.contains("出演部分") && brand_ok(snap.events[i].brand_id.as_deref()))
            .collect(),
    }
}

/// 持っているもの → いちばん上のレア度。
struct Owned<'a>(HashMap<(GachaItemKind, &'a str), GachaRarity>);

impl<'a> Owned<'a> {
    fn new(titles: &'a [GachaTitleInput]) -> Self {
        let mut map = HashMap::with_capacity(titles.len());
        for t in titles {
            let (Some(kind), Some(rarity)) = (GachaItemKind::parse(&t.kind), GachaRarity::parse(&t.rarity)) else {
                continue;
            };
            map.entry((kind, t.id.as_str())).and_modify(|r: &mut GachaRarity| *r = (*r).max(rarity)).or_insert(rarity);
        }
        Self(map)
    }

    fn rarity(&self, kind: GachaItemKind, id: &str) -> Option<GachaRarity> {
        self.0.get(&(kind, id)).copied()
    }
}

pub(crate) fn id_at(snap: &Snapshot, kind: GachaItemKind, i: usize) -> &str {
    match kind {
        GachaItemKind::Song => &snap.songs[i].id,
        GachaItemKind::Idol => &snap.idols[i].id,
        GachaItemKind::Unit => &snap.units[i].id,
        GachaItemKind::Event => &snap.events[i].id,
    }
}

/// 公演の初日。
fn first_date(snap: &Snapshot, event: usize) -> Option<&str> {
    let shows = snap.shows_by_event.get(event)?;
    shows.iter().map(|&s| snap.shows[s as usize].date.as_str()).filter(|d| !d.is_empty()).min()
}

fn owned_entry(snap: &Snapshot, owned: &Owned, kind: GachaItemKind, i: usize) -> GachaEntry {
    GachaEntry { rarity: owned.rarity(kind, id_at(snap, kind, i)), ..entry(snap, kind, i) }
}

/// マスタの 1 件を、名前と絵にする。レア度は入れない。
pub(crate) fn entry(snap: &Snapshot, kind: GachaItemKind, i: usize) -> GachaEntry {
    let brand_color = |b: Option<&str>| {
        b.and_then(|b| snap.brand_index_by_id.get(b)).and_then(|&i| snap.brands[i as usize].color.clone())
    };
    let id = id_at(snap, kind, i);
    let base = |title: &str, brand_id: Option<String>, color: Option<String>| GachaEntry {
        kind,
        id: id.into(),
        title: title.into(),
        color: color.or_else(|| brand_color(brand_id.as_deref())),
        brand_id,
        artwork_url: None,
        date: None,
        rarity: None,
    };
    match kind {
        GachaItemKind::Song => {
            let s = &snap.songs[i];
            GachaEntry { artwork_url: s.artwork_url.clone().filter(|u| !u.is_empty()), ..base(&s.title, s.brand_id.clone(), None) }
        }
        GachaItemKind::Idol => {
            let d = &snap.idols[i];
            base(&d.name, Some(idol_brand_prefix(&d.id).into()), d.color.clone())
        }
        GachaItemKind::Unit => base(&snap.units[i].name, Some(snap.units[i].brand_id.clone()), None),
        GachaItemKind::Event => {
            let e = &snap.events[i];
            GachaEntry { date: first_date(snap, i).map(Into::into), ..base(&e.name, e.brand_id.clone(), None) }
        }
    }
}

/// 一覧に並べる順。曲と公演は新しい順 (日付の無いものは後ろ)、アイドルとユニットは
/// ブランドの順 → 公式順 (ユニットは名前の順)。
fn sorted(snap: &Snapshot, mut idx: Vec<usize>, kind: GachaItemKind) -> Vec<usize> {
    let brand_rank = |b: &str| GACHA_BRANDS.iter().position(|x| *x == b).unwrap_or(GACHA_BRANDS.len());
    match kind {
        GachaItemKind::Song => idx.sort_by_key(|&i| Reverse(snap.songs[i].release_date.as_deref().unwrap_or(""))),
        GachaItemKind::Event => idx.sort_by_key(|&i| Reverse(first_date(snap, i).unwrap_or(""))),
        GachaItemKind::Idol => {
            idx.sort_by_key(|&i| (brand_rank(idol_brand_prefix(&snap.idols[i].id)), snap.idols[i].official_order_key()))
        }
        GachaItemKind::Unit => {
            idx.sort_by(|&a, &b| {
                let (a, b) = (&snap.units[a], &snap.units[b]);
                (brand_rank(&a.brand_id), &a.name).cmp(&(brand_rank(&b.brand_id), &b.name))
            })
        }
    }
    idx
}

/// 日ごとに変わる並び (同じ日は同じ絵)。FNV-1a。
fn shuffle_key(seed: u32, id: &str) -> u64 {
    seed.to_le_bytes().iter().chain(id.as_bytes()).fold(0xcbf2_9ce4_8422_2325u64, |h, &b| {
        (h ^ u64::from(b)).wrapping_mul(0x0000_0100_0000_01b3)
    })
}

/// 券の絵の数と、そのうちアイドルのアイコンを置く場所 (4 列 × 3 段)。残りはジャケット。
const ART_SLOTS: usize = 12;
const ART_IDOL_SLOTS: [usize; 3] = [2, 7, 8];

/// 券に並べる絵。ALL と楽曲はブランドを順に回して選ぶ。アイドルが足りない場所にはジャケットを置く。
fn art(snap: &Snapshot, owned: &Owned, brand: Option<&str>, songs: &[usize], idols: &[usize], seed: u32) -> Vec<GachaEntry> {
    let brands: Vec<Option<&str>> = match brand {
        Some(b) if b != GACHA_SONGS => vec![Some(b)],
        _ => GACHA_BRANDS.iter().map(|b| Some(*b)).collect(),
    };
    // ブランドごとに、その日の順に並べた列。
    let queues = |idx: &[usize], kind: GachaItemKind| -> Vec<Vec<usize>> {
        brands
            .iter()
            .map(|b| {
                let mut v: Vec<usize> = idx
                    .iter()
                    .copied()
                    .filter(|&i| match kind {
                        GachaItemKind::Song => snap.songs[i].brand_id.as_deref() == *b,
                        _ => Some(idol_brand_prefix(&snap.idols[i].id)) == *b,
                    })
                    .collect();
                // 後ろから取るので、先に使いたいもの (ジャケットのある曲) を後ろに置く。
                let has_picture = |i: usize| match kind {
                    GachaItemKind::Song => snap.songs[i].artwork_url.as_deref().is_some_and(|u| !u.is_empty()),
                    _ => true,
                };
                v.sort_by_cached_key(|&i| (has_picture(i), shuffle_key(seed, id_at(snap, kind, i))));
                v
            })
            .collect()
    };
    let mut song_q = queues(songs, GachaItemKind::Song);
    let mut idol_q = queues(idols, GachaItemKind::Idol);
    // `at` 番のブランドから順に見て、残っている列から 1 つ取る。
    let take = |q: &mut Vec<Vec<usize>>, at: usize| -> Option<usize> {
        let n = q.len();
        (0..n).find_map(|k| q[(at + k) % n].pop())
    };
    let mut out = Vec::with_capacity(ART_SLOTS);
    for slot in 0..ART_SLOTS {
        let turn = slot + seed as usize % brands.len();
        let idol = if ART_IDOL_SLOTS.contains(&slot) { take(&mut idol_q, turn) } else { None };
        let picked = match idol {
            Some(i) => Some((GachaItemKind::Idol, i)),
            None => take(&mut song_q, turn).map(|i| (GachaItemKind::Song, i)),
        };
        if let Some((kind, i)) = picked {
            out.push(owned_entry(snap, owned, kind, i));
        }
    }
    out
}

/// 楽曲の券の色 (どのブランドの色とも重ならない藍)。
const SONGS_COLOR: &str = "#3B3A8C";

/// 横に並ぶ券 (ALL → 楽曲 → 各ブランド)。`seed` は日付などの、絵を選ぶ種。
pub fn tickets(snap: &Snapshot, titles: &[GachaTitleInput], seed: u32) -> Vec<GachaTicket> {
    let owned = Owned::new(titles);
    [None, Some(GACHA_SONGS)]
        .into_iter()
        .chain(GACHA_BRANDS.iter().map(|b| Some(*b)))
        .map(|brand| {
            let pools = GachaItemKind::ALL.map(|k| pool_indexes(snap, brand, k));
            let is_songs = brand == Some(GACHA_SONGS);
            let mut held: Vec<GachaRarity> = Vec::new();
            let kinds: Vec<GachaKindProgress> = GachaItemKind::ALL
                .iter()
                .zip(&pools)
                .map(|(&kind, idx)| {
                    let before = held.len();
                    held.extend(idx.iter().filter_map(|&i| owned.rarity(kind, id_at(snap, kind, i))));
                    GachaKindProgress {
                        kind,
                        label: kind.label().into(),
                        owned: (held.len() - before) as u32,
                        total: idx.len() as u32,
                    }
                })
                .filter(|k| k.total > 0)
                .collect();
            let (have, total) = kinds.iter().fold((0, 0), |(o, t), k| (o + k.owned, t + k.total));
            let count = |r: GachaRarity| held.iter().filter(|h| **h == r).count() as u32;
            let master = brand.and_then(|b| snap.brand_index_by_id.get(b)).map(|&i| &snap.brands[i as usize]);
            GachaTicket {
                brand: brand.map(Into::into),
                name: match brand {
                    None => "ALL".into(),
                    Some(GACHA_SONGS) => tr("楽曲").into(),
                    Some(b) => master.map(|m| m.short_name.clone()).unwrap_or_else(|| b.into()),
                },
                color: if is_songs { Some(SONGS_COLOR.into()) } else { master.and_then(|m| m.color.clone()) },
                owned: have,
                total,
                remaining: total - have,
                ur_remaining: total - count(GachaRarity::Ur),
                art: art(snap, &owned, brand, &pools[0], &pools[1], seed),
                rarities: if is_songs {
                    GachaRarity::ALL.iter().rev().map(|&rarity| GachaRarityCount { rarity, count: count(rarity) }).collect()
                } else {
                    Vec::new()
                },
                brands: if is_songs { brand_options(snap, |b| pools[0].iter().any(|&i| snap.songs[i].brand_id.as_deref() == Some(b))) } else { Vec::new() },
                kinds,
            }
        })
        .collect()
}

/// 絞り込みに並べるブランド (券の順)。`has` は、そのブランドのものがあるか。
pub(crate) fn brand_options(snap: &Snapshot, has: impl Fn(&str) -> bool) -> Vec<GachaTitleBrand> {
    GACHA_BRANDS
        .iter()
        .filter(|b| has(b))
        .map(|b| {
            let master = snap.brand_index_by_id.get(*b).map(|&i| &snap.brands[i as usize]);
            GachaTitleBrand {
                id: (*b).into(),
                name: master.map(|m| m.short_name.clone()).unwrap_or_else(|| (*b).into()),
                color: master.and_then(|m| m.color.clone()),
            }
        })
        .collect()
}

/// 「出る称号」の一覧 (1 種類ぶん)。`within` は、楽曲の券の中で絞り込むブランド (None は全部)。
pub fn contents(
    snap: &Snapshot,
    brand: Option<&str>,
    kind: GachaItemKind,
    within: Option<&str>,
    filter: GachaOwnedFilter,
    titles: &[GachaTitleInput],
) -> Vec<GachaEntry> {
    let owned = Owned::new(titles);
    sorted(snap, pool_indexes(snap, brand, kind), kind)
        .into_iter()
        .map(|i| owned_entry(snap, &owned, kind, i))
        .filter(|e| within.is_none() || e.brand_id.as_deref() == within)
        .filter(|e| match filter {
            GachaOwnedFilter::All => true,
            GachaOwnedFilter::Owned => e.rarity.is_some(),
            GachaOwnedFilter::Missing => e.rarity.is_none(),
        })
        .collect()
}

/// 「好きなSSRを選ぶ」の候補。引いたガチャに入っている、SSR より下のもの (持っていないものも選べる)。
/// 残っていなければ、SSR のものを UR にできる。サーバーの `POST /gacha/pick` と同じ決まり。
pub fn pick_sheet(snap: &Snapshot, brand: Option<&str>, titles: &[GachaTitleInput]) -> GachaPickSheet {
    let owned = Owned::new(titles);
    let all: Vec<GachaEntry> = GachaItemKind::ALL
        .iter()
        .flat_map(|&kind| {
            sorted(snap, pool_indexes(snap, brand, kind), kind).into_iter().map(move |i| (kind, i))
        })
        .map(|(kind, i)| owned_entry(snap, &owned, kind, i))
        .collect();
    let lower = |e: &GachaEntry| e.rarity.is_none_or(|r| r < GachaRarity::Ssr);
    if all.iter().any(lower) {
        GachaPickSheet { rarity: GachaRarity::Ssr, entries: all.into_iter().filter(lower).collect() }
    } else {
        let entries = all.into_iter().filter(|e| e.rarity == Some(GachaRarity::Ssr)).collect();
        GachaPickSheet { rarity: GachaRarity::Ur, entries }
    }
}

/// アプリを開いたときに、下に出す帯を見せるか。無料の 10 連が残っていて、今日まだ閉じていないとき。
///
/// `today` / `closed_day` は日本時間の日付 (`2026-12-27`)。帯から引きに行った日も、閉じた日として渡す。
pub fn shows_entry_band(daily_free: bool, today: &str, closed_day: Option<&str>) -> bool {
    daily_free && closed_day != Some(today)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::domain::gacha::pool_count;
    use crate::test_support::bundle_snapshot;

    fn title(e: &GachaEntry, rarity: &str) -> GachaTitleInput {
        GachaTitleInput { kind: e.kind.id().into(), id: e.id.clone(), rarity: rarity.into(), title: e.title.clone(), brand_id: None, color: None, count: 1, first_drawn_at: None }
    }

    fn everything(brand: Option<&str>, rarity: &str) -> Vec<GachaTitleInput> {
        GachaItemKind::ALL
            .iter()
            .flat_map(|&k| contents(bundle_snapshot(), brand, k, None, GachaOwnedFilter::All, &[]))
            .map(|e| title(&e, rarity))
            .collect()
    }

    #[test]
    fn tickets_are_all_then_brands_and_count_up_to_complete() {
        let snap = bundle_snapshot();
        let t = tickets(snap, &[], 1);
        assert_eq!(t.len(), 10);
        assert_eq!((t[0].brand.as_deref(), t[0].name.as_str()), (None, "ALL"));
        assert_eq!((t[1].brand.as_deref(), t[1].name.as_str()), (Some(GACHA_SONGS), "楽曲"));
        assert_eq!(t[2].brand.as_deref(), Some("765as"));
        for t in &t {
            assert_eq!((t.owned, t.remaining, t.ur_remaining), (0, t.total, t.total), "{}", t.name);
            assert_eq!(t.total, pool_count(snap, t.brand.as_deref()).total);
            assert!(t.kinds.iter().all(|k| k.total > 0));
        }
        // ALL には、どのブランドにも入らないもの (合同の曲など) も入るが、Other は入らない。
        assert!(t[0].total >= t[2..].iter().map(|t| t.total).sum::<u32>());

        let ml = tickets(snap, &everything(Some("ml"), "N"), 1).into_iter().find(|t| t.brand.as_deref() == Some("ml")).unwrap();
        assert_eq!((ml.remaining, ml.ur_remaining), (0, ml.total));
        let ml = tickets(snap, &everything(Some("ml"), "UR"), 1).into_iter().find(|t| t.brand.as_deref() == Some("ml")).unwrap();
        assert_eq!(ml.ur_remaining, 0);
    }

    #[test]
    fn songs_ticket_has_every_song_of_all_and_nothing_else() {
        let snap = bundle_snapshot();
        let songs = contents(snap, None, GachaItemKind::Song, None, GachaOwnedFilter::All, &[]);
        // 楽曲の券で出た曲も、ALL やブランドの券で出た曲も、どちらの数にも入る。
        let have = vec![title(&songs[0], "UR"), title(&songs[1], "N"), title(&songs[2], "N")];
        let t = tickets(snap, &have, 1);
        let (all, s) = (&t[0], &t[1]);
        assert_eq!((s.total, s.owned, s.ur_remaining), (songs.len() as u32, 3, songs.len() as u32 - 1));
        assert_eq!(all.owned, 3);
        assert_eq!(s.kinds.iter().map(|k| k.kind).collect::<Vec<_>>(), vec![GachaItemKind::Song]);
        assert_eq!(s.rarities.iter().map(|r| (r.rarity.label(), r.count)).collect::<Vec<_>>(), vec![("UR", 1), ("SSR", 0), ("SR", 0), ("R", 0), ("N", 2)]);
        assert!(s.art.iter().all(|e| e.kind == GachaItemKind::Song));
        assert!(s.art.iter().filter_map(|e| e.brand_id.as_deref()).collect::<std::collections::HashSet<_>>().len() >= 5);
        assert!(s.brands.iter().any(|b| b.id == "ml") && s.brands.iter().all(|b| b.id != "other"));
        assert!(t.iter().filter(|t| t.brand.as_deref() != Some(GACHA_SONGS)).all(|t| t.rarities.is_empty() && t.brands.is_empty()));
        let ml = contents(snap, Some(GACHA_SONGS), GachaItemKind::Song, Some("ml"), GachaOwnedFilter::All, &[]);
        assert_eq!(ml, contents(snap, Some("ml"), GachaItemKind::Song, None, GachaOwnedFilter::All, &[]));
        assert!(contents(snap, Some(GACHA_SONGS), GachaItemKind::Idol, None, GachaOwnedFilter::All, &[]).is_empty());
        assert!(pick_sheet(snap, Some(GACHA_SONGS), &have).entries.iter().all(|e| e.kind == GachaItemKind::Song));
    }

    #[test]
    fn songs_that_the_server_never_draws_are_not_listed() {
        let snap = bundle_snapshot();
        // サーバーの NOT LIKE '%Ver.%' などと同じ。大文字と小文字を区別しない。
        let never = |title: &str| {
            let t = title.to_ascii_lowercase();
            t.contains("ver.") || t.contains("remix") || t.contains("rem@ster")
        };
        for brand in [None, Some("765as"), Some("cg"), Some("ml"), Some("gakuen")] {
            let songs = contents(snap, brand, GachaItemKind::Song, None, GachaOwnedFilter::All, &[]);
            assert!(!songs.is_empty());
            assert_eq!(songs.iter().filter(|e| never(&e.title)).map(|e| e.title.as_str()).collect::<Vec<_>>(), Vec::<&str>::new(), "{brand:?}");
        }
    }

    #[test]
    fn art_fills_twelve_without_repeats_and_changes_by_day() {
        let snap = bundle_snapshot();
        let ids = |seed| tickets(snap, &[], seed).into_iter().map(|t| t.art.into_iter().map(|e| e.id).collect::<Vec<_>>()).collect::<Vec<_>>();
        let a = ids(20_261_227);
        for art in &a {
            assert_eq!(art.len(), 12);
            assert_eq!(art.iter().collect::<std::collections::HashSet<_>>().len(), 12);
        }
        assert_eq!(a, ids(20_261_227));
        assert_ne!(a, ids(20_261_228));
        // ALL は、いろいろなブランドから。
        let all = &tickets(snap, &[], 1)[0].art;
        assert!(all.iter().filter_map(|e| e.brand_id.as_deref()).collect::<std::collections::HashSet<_>>().len() >= 5);
    }

    #[test]
    fn contents_mark_what_is_owned() {
        let snap = bundle_snapshot();
        let songs = contents(snap, Some("ml"), GachaItemKind::Song, None, GachaOwnedFilter::All, &[]);
        assert!(songs.iter().all(|e| e.rarity.is_none() && e.brand_id.as_deref() == Some("ml")));
        // 前の版で引いた分は、同じものがレア度ごとに分かれていることがある。上のレア度で見せる。
        let have = vec![title(&songs[0], "SR"), title(&songs[0], "N")];
        let owned = contents(snap, Some("ml"), GachaItemKind::Song, None, GachaOwnedFilter::Owned, &have);
        assert_eq!(owned.iter().map(|e| (e.id.as_str(), e.rarity)).collect::<Vec<_>>(), vec![(songs[0].id.as_str(), Some(GachaRarity::Sr))]);
        let missing = contents(snap, Some("ml"), GachaItemKind::Song, None, GachaOwnedFilter::Missing, &have);
        assert_eq!(missing.len(), songs.len() - 1);
        let idols = contents(snap, Some("ml"), GachaItemKind::Idol, None, GachaOwnedFilter::All, &[]);
        assert_eq!(idols.len() as u32, pool_count(snap, Some("ml")).idols);
    }

    #[test]
    fn other_is_left_out_everywhere_and_old_titles_do_not_count() {
        let snap = bundle_snapshot();
        let is_other = |e: &GachaEntry| e.brand_id.as_deref() == Some("other");
        for kind in GachaItemKind::ALL {
            assert!(!contents(snap, None, kind, None, GachaOwnedFilter::All, &[]).iter().any(is_other));
        }
        assert!(!pick_sheet(snap, None, &[]).entries.iter().any(is_other));
        // 外す前に引いた Other の称号は、数にも中身にも入らない。
        let song = snap.songs.iter().find(|s| s.brand_id.as_deref() == Some("other")).unwrap();
        let old = GachaTitleInput {
            kind: "song".into(), id: song.id.clone(), rarity: "SR".into(), title: song.title.clone(), brand_id: None, color: None, count: 1,
            first_drawn_at: None,
        };
        assert_eq!(tickets(snap, std::slice::from_ref(&old), 1)[0], tickets(snap, &[], 1)[0]);
        assert!(contents(snap, None, GachaItemKind::Song, None, GachaOwnedFilter::Owned, &[old]).is_empty());
    }

    #[test]
    fn pick_offers_below_ssr_then_ssr_to_ur() {
        let snap = bundle_snapshot();
        let mut have = everything(Some("961"), "UR");
        have[0].rarity = "SSR".into();
        let s = pick_sheet(snap, Some("961"), &have);
        assert_eq!((s.rarity, s.entries.len()), (GachaRarity::Ur, 1));
        // 持っていないものも選べる。
        let gone = have.pop().unwrap();
        let s = pick_sheet(snap, Some("961"), &have);
        assert_eq!(s.rarity, GachaRarity::Ssr);
        assert_eq!(s.entries.iter().map(|e| e.id.as_str()).collect::<Vec<_>>(), vec![gone.id.as_str()]);
    }

    #[test]
    fn band_shows_once_a_day_while_free() {
        assert!(shows_entry_band(true, "2026-12-27", None));
        assert!(shows_entry_band(true, "2026-12-27", Some("2026-12-26")));
        assert!(!shows_entry_band(true, "2026-12-27", Some("2026-12-27")));
        assert!(!shows_entry_band(false, "2026-12-27", None));
    }
}
