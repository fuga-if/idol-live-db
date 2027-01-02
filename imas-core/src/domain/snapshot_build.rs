//! 生テーブル群 → `Snapshot` の索引構築 (純粋・DB 非依存)。
//!
//! SQLite から読んだ生の行 (`RawTables`) だけを入力に取り、`Snapshot` の逆引き索引と
//! 前計算済みの並びを組み立てる。ここに SQLite ドライバは持ち込まない: ブラウザ (wasm) からも
//! 同じ構築コードで `Snapshot` を作れるようにするため
//! (`outbound` は wasm 対象から除外されている)。
//!
//! 並び順の規約は `domain/snapshot.rs` の各フィールド doc が正。

use std::collections::{BTreeMap, HashMap, HashSet};

use crate::domain::search_slang;
use crate::domain::snapshot::{
    inside_brand, INSIDE_BRAND_ID, OUTSIDE_BRAND_ID,
    Anniversary, Brand, BrandMemberLink, Costume, CostumeWear, Creator, Event, EventRelease, Idol,
    IdolBrandLink, IdolSongLink,
    IdolVoiceActor, SetlistItem, Show, ShowCastLink, ShowCastPerformer, Snapshot, Song, SongArtistLink, Staff,
    IdolFacetRow, IdolHairstyleRow, ShowArchiveRow, SongFacetRow, SongStreamRow, TicketSaleRow, Unit, Venue, VenueHall, VenueName,
};
use crate::domain::text_search_index::TextSearchIndex;

/// song_artists.role のうち、ライブ歌唱歴を表す値。表の行は読まずセトリから組む (`build`)。
const PERFORMER_ROLE: &str = "performer";

/// `Snapshot` を組むのに要る生テーブル一式。
///
/// 添字リンク (`Show::event` など) を持つ表は、親の id→添字マップで解決済みの状態で渡す
/// (どこで読んだかに依らず、ここに来る時点でリンクは張られている)。
/// 結合表 5 つ (`song_artists` / `setlist_performers` / `show_cast` / `unit_members` /
/// `idol_brands`) だけは素の行のまま渡し、添字への解決は `build` が行う。
#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct RawTables {
    pub songs: Vec<Song>,
    pub idols: Vec<Idol>,
    pub events: Vec<Event>,
    pub units: Vec<Unit>,
    pub brands: Vec<Brand>,
    pub creators: Vec<Creator>,
    pub venues: Vec<Venue>,
    pub staff: Vec<Staff>,
    pub anniversaries: Vec<Anniversary>,
    /// **順序の決まった型で持つ。** ここは配る形でもあるので、`HashMap` だと
    /// 実行のたびに JSON のキー順が変わり、出力が byte 一致しなくなる。
    pub meta: BTreeMap<String, String>,
    pub shows: Vec<Show>,
    pub setlist_items: Vec<SetlistItem>,
    pub venue_names: Vec<VenueName>,
    pub venue_halls: Vec<VenueHall>,
    pub idol_voice_actors: Vec<IdolVoiceActor>,
    pub event_releases: Vec<EventRelease>,
    pub costumes: Vec<Costume>,
    pub costume_wears: Vec<CostumeWear>,
    /// 後から足した表。古い tables.json (wasm が読む) には無いことがあるので既定値を許す。
    #[serde(default)]
    pub ticket_sales: Vec<TicketSaleRow>,
    /// 配信のアーカイブ期間 (`show_tickets` の期間の入った行だけ)。同じく後から足した表。
    #[serde(default)]
    pub show_archives: Vec<ShowArchiveRow>,
    /// サブスク・ストアの記録 (`song_streams`)。後から足した表なので既定値を許す。
    #[serde(default)]
    pub song_streams: Vec<SongStreamRow>,
    /// アイドルの項目 (idol_facets)。ブラウザには配らない (`shippable_tables` が空にする)。
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub idol_facets: Vec<IdolFacetRow>,
    /// アイドルの髪型 (idol_hairstyles)。同じくブラウザには配らない。
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub idol_hairstyles: Vec<IdolHairstyleRow>,
    /// 曲の項目 (song_facets)。ブラウザの楽曲検索も読む (配る欄は `shippable_tables` が絞る)。
    /// 後から足した表なので、古い tables.json に無くても読めるよう既定値を許す。
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub song_facets: Vec<SongFacetRow>,
    /// (song_id, idol_id, role)
    pub song_artists: Vec<(String, String, Option<String>)>,
    /// (setlist_item_id, idol_id)
    pub setlist_performers: Vec<(String, String)>,
    /// (show_id, idol_id, cast_role)
    pub show_cast: Vec<(String, String, Option<String>)>,
    /// (show_id, idol_id, performer_name)。声優以外が演じた公演だけの行。
    /// 後から足した表なので、古い tables.json に無くても読めるよう既定値を許す。
    #[serde(default)]
    pub show_cast_performers: Vec<(String, String, String)>,
    /// (unit_id, idol_id)
    pub unit_members: Vec<(String, String)>,
    /// (unit_id, idol_id, color)。そのユニットで歌うときだけのアイドルの色
    /// (シャニマスの PJ: REFRAC7IONS のように、ユニットごとに色が変わる)。
    /// `unit_members.color` の入った行だけ。後から足したので古い tables.json に無くても読める。
    #[serde(default)]
    pub unit_member_colors: Vec<(String, String, String)>,
    /// (idol_id, brand_id, is_primary)
    pub idol_brands: Vec<(String, String, Option<i64>)>,
}

/// 生テーブルから `Snapshot` を組む。
pub fn build(raw: RawTables) -> Snapshot {
    let RawTables {
        songs,
        idols,
        events,
        units,
        mut brands,
        creators,
        venues,
        staff,
        mut anniversaries,
        meta,
        shows,
        setlist_items,
        venue_names,
        venue_halls,
        idol_voice_actors,
        event_releases,
        costumes,
        costume_wears,
        ticket_sales,
        mut show_archives,
        song_streams,
        mut idol_facets,
        mut idol_hairstyles,
        mut song_facets,
        song_artists,
        setlist_performers,
        show_cast,
        show_cast_performers,
        unit_members,
        unit_member_colors,
        mut idol_brands,
    } = raw;

    // 「アイマス他」を使う行があるときだけ、その区分を足す (`INSIDE_BRAND_ID` の doc)。
    let has_inside = songs.iter().any(|s| s.brand_id.as_deref() == Some(INSIDE_BRAND_ID))
        || events.iter().any(|e| e.brand_id.as_deref() == Some(INSIDE_BRAND_ID))
        || units.iter().any(|u| u.brand_id == INSIDE_BRAND_ID);
    if has_inside && !brands.iter().any(|b| b.id == INSIDE_BRAND_ID) {
        brands.push(inside_brand());
        // 記念日は `brands` への外部キーがあって「アイマス他」を書けないので、マスタでは `other` のまま。
        // 中身はどれもアイマスの節目 (ゼノグラシア・ポップリンクスなど) なので読み替える。
        for a in &mut anniversaries {
            if a.brand_id == OUTSIDE_BRAND_ID {
                a.brand_id = INSIDE_BRAND_ID.to_string();
            }
        }
        // 主ブランドがほかにあるアイドルの `other` は、分ける前の寄せ集めの名残り。
        // 残すと美希や冬馬のページに「カバー・外部」と出る。
        idol_brands.retain(|(_, brand, primary)| brand != OUTSIDE_BRAND_ID || primary.unwrap_or(0) != 0);
    }

    let song_index_by_id: HashMap<String, u32> =
        songs.iter().enumerate().map(|(i, s)| (s.id.clone(), i as u32)).collect();
    let idol_index_by_id: HashMap<String, u32> =
        idols.iter().enumerate().map(|(i, s)| (s.id.clone(), i as u32)).collect();
    let event_index_by_id: HashMap<String, u32> =
        events.iter().enumerate().map(|(i, e)| (e.id.clone(), i as u32)).collect();
    let unit_index_by_id: HashMap<String, u32> =
        units.iter().enumerate().map(|(i, u)| (u.id.clone(), i as u32)).collect();
    let brand_index_by_id: HashMap<String, u32> =
        brands.iter().enumerate().map(|(i, b)| (b.id.clone(), i as u32)).collect();
    let venue_index_by_id: HashMap<String, u32> =
        venues.iter().enumerate().map(|(i, v)| (v.id.clone(), i as u32)).collect();

    let show_index_by_id: HashMap<String, u32> =
        shows.iter().enumerate().map(|(i, s)| (s.id.clone(), i as u32)).collect();

    // 以降は逆引き索引の構築。並び順の規約 (どの SQL の ORDER BY を前計算したものか) は
    // domain/snapshot.rs の各フィールド doc が正。ここでは同じ順序でソートを払う。

    // song_artists → 双方向リンク。
    //
    // **role = 'performer' (ライブ歌唱歴) の行は読まない。** セトリの出演者
    // (setlist_performers) から下で組み直す。表の performer 行は誰も更新しておらず、
    // セトリを足しても直しても古いまま残っていた (2026-10-13 時点で 1,713 曲・7,276 行の
    // 抜けと、出演者を直した後の 53 行の残骸。Crossing! の歌唱歴がロコだけ、など)。
    let mut artists_by_song: Vec<Vec<SongArtistLink>> = vec![Vec::new(); songs.len()];
    let mut songs_by_idol: Vec<Vec<IdolSongLink>> = vec![Vec::new(); idols.len()];
    {
        for (song_id, idol_id, role) in song_artists {
            let role = role.unwrap_or_default();
            if role == PERFORMER_ROLE {
                continue;
            }
            let (Some(&si), Some(&ii)) =
                (song_index_by_id.get(&song_id), idol_index_by_id.get(&idol_id))
            else {
                continue;
            };
            artists_by_song[si as usize].push(SongArtistLink { idol: ii, role: role.clone() });
            songs_by_idol[ii as usize].push(IdolSongLink { song: si, role });
        }
    }

    // shows_by_event: (date ASC, sort_order ASC)。
    let mut shows_by_event: Vec<Vec<u32>> = vec![Vec::new(); events.len()];
    for (i, show) in shows.iter().enumerate() {
        shows_by_event[show.event as usize].push(i as u32);
    }
    for list in &mut shows_by_event {
        list.sort_by(|&a, &b| {
            let (sa, sb) = (&shows[a as usize], &shows[b as usize]);
            (&sa.date, sa.sort_order, a).cmp(&(&sb.date, sb.sort_order, b))
        });
    }

    // setlist_items_by_show: position ASC / setlist_items_by_song: show.date DESC。
    let mut setlist_items_by_show: Vec<Vec<u32>> = vec![Vec::new(); shows.len()];
    let mut setlist_items_by_song: Vec<Vec<u32>> = vec![Vec::new(); songs.len()];
    let mut all_setlist_items_by_song: Vec<Vec<u32>> = vec![Vec::new(); songs.len()];
    // 上映会・配信だけのライブの行と、DJ・BGM などの音源再生の行 (`SetlistItem::is_sung`) は
    // セトリには並ぶが、曲の披露には数えない。
    // 披露回数・何回目・履歴・歌唱履歴・回収は全部この索引から出るので、ここで外せば揃う。
    let is_performance = |item: &SetlistItem| {
        shows[item.show as usize].counts_as_performance() && item.is_sung()
    };
    for (i, item) in setlist_items.iter().enumerate() {
        setlist_items_by_show[item.show as usize].push(i as u32);
        all_setlist_items_by_song[item.song as usize].push(i as u32);
        if is_performance(item) {
            setlist_items_by_song[item.song as usize].push(i as u32);
        }
    }
    for list in &mut setlist_items_by_show {
        list.sort_by_key(|&i| (setlist_items[i as usize].position, i));
    }
    let history_key = |i: u32| {
        // 披露履歴の表示順: 日付 DESC → 同日は sort_order ASC → position ASC → 添字。
        let item = &setlist_items[i as usize];
        let show = &shows[item.show as usize];
        (std::cmp::Reverse(&show.date), show.sort_order, item.position, i)
    };
    for list in setlist_items_by_song.iter_mut().chain(all_setlist_items_by_song.iter_mut()) {
        list.sort_by_key(|&i| history_key(i));
    }

    // 披露回数 = setlist_items_by_song の各長さ。SQL の COUNT(*) GROUP BY song_id と
    // 一致する (孤児行を読み飛ばした後の世界で数える。履歴に出せない行は数えない)。
    let performance_counts: Vec<u32> =
        setlist_items_by_song.iter().map(|v| v.len() as u32).collect();

    // 何回目か。履歴は新しい順だが同日内は昇順なので、末尾から数えるだけでは昼夜が
    // 入れ替わる。同じ日付の連なり [a, b) を見つけ、その j 番目は (h - b) + 1 + j 回目。
    let mut ordinal_by_item: Vec<u32> = vec![0; setlist_items.len()];
    for list in &setlist_items_by_song {
        let h = list.len();
        let date_of = |i: u32| &shows[setlist_items[i as usize].show as usize].date;
        let mut a = 0;
        while a < h {
            let mut b = a + 1;
            while b < h && date_of(list[b]) == date_of(list[a]) {
                b += 1;
            }
            for (j, &i) in list[a..b].iter().enumerate() {
                ordinal_by_item[i as usize] = (h - b + 1 + j) as u32;
            }
            a = b;
        }
    }

    // setlist_performers → 双方向リンク。
    let mut performers_by_item: Vec<Vec<u32>> = vec![Vec::new(); setlist_items.len()];
    let mut performed_items_by_idol: Vec<Vec<u32>> = vec![Vec::new(); idols.len()];
    {
        // setlist_item の String id → 添字 (この関数内でしか要らない一時索引)。
        let item_index_by_id: HashMap<&str, u32> = setlist_items
            .iter()
            .enumerate()
            .map(|(i, it)| (it.id.as_str(), i as u32))
            .collect();
        for (item_id, idol_id) in setlist_performers {
            let (Some(&ti), Some(&ii)) =
                (item_index_by_id.get(item_id.as_str()), idol_index_by_id.get(&idol_id))
            else {
                continue;
            };
            performers_by_item[ti as usize].push(ii);
            performed_items_by_idol[ii as usize].push(ti);
        }
    }
    for list in &mut performers_by_item {
        list.sort_by_key(|&i| idol_sort_key(&idols, i));
    }

    // ライブ歌唱歴 (role = 'performer') = 披露に数えるセトリ行の出演者の和集合。
    // 上映会・配信だけの行は setlist_items_by_song に入っていないので、ここでも数えない。
    for (si, items) in setlist_items_by_song.iter().enumerate() {
        let mut seen: HashSet<u32> = HashSet::new();
        for &item in items {
            for &ii in &performers_by_item[item as usize] {
                if seen.insert(ii) {
                    artists_by_song[si]
                        .push(SongArtistLink { idol: ii, role: PERFORMER_ROLE.to_string() });
                    songs_by_idol[ii as usize]
                        .push(IdolSongLink { song: si as u32, role: PERFORMER_ROLE.to_string() });
                }
            }
        }
    }
    for links in &mut artists_by_song {
        links.sort_by_key(|l| idol_sort_key(&idols, l.idol));
    }
    for links in &mut songs_by_idol {
        // release_date DESC (NULL 末尾)。同日は song 添字で決定的に。
        links.sort_by_key(|l| (release_desc_key(&songs, l.song), l.song));
    }
    for list in &mut performed_items_by_idol {
        list.sort_by_key(|&i| history_key(i));
    }

    // show_cast → 双方向リンク。
    let mut cast_by_show: Vec<Vec<ShowCastLink>> = vec![Vec::new(); shows.len()];
    let mut cast_shows_by_idol: Vec<Vec<u32>> = vec![Vec::new(); idols.len()];
    {
        for (show_id, idol_id, cast_role) in show_cast {
            let (Some(&si), Some(&ii)) =
                (show_index_by_id.get(&show_id), idol_index_by_id.get(&idol_id))
            else {
                continue;
            };
            cast_by_show[si as usize].push(ShowCastLink {
                idol: ii,
                // スキーマ既定 'member' を NULL にも適用 (NOT NULL DEFAULT 'member' の再現)。
                cast_role: cast_role.unwrap_or_else(|| "member".to_string()),
            });
            cast_shows_by_idol[ii as usize].push(si);
        }
    }
    for list in &mut cast_by_show {
        list.sort_by_key(|l| idol_sort_key(&idols, l.idol));
    }

    // show_cast_performers → 公演ごとの演者。親の無い孤児行は読み飛ばす。
    let mut cast_performers_by_show: Vec<Vec<ShowCastPerformer>> = vec![Vec::new(); shows.len()];
    for (show_id, idol_id, name) in show_cast_performers {
        let (Some(&si), Some(&ii)) =
            (show_index_by_id.get(&show_id), idol_index_by_id.get(&idol_id))
        else {
            continue;
        };
        cast_performers_by_show[si as usize].push(ShowCastPerformer { idol: ii, name });
    }
    for list in &mut cast_performers_by_show {
        list.sort_by_key(|p| p.idol);
    }
    for list in &mut cast_shows_by_idol {
        list.sort_by_key(|&i| {
            let show = &shows[i as usize];
            (std::cmp::Reverse(&show.date), show.sort_order, i)
        });
    }

    // unit_members → 双方向リンク。
    let mut members_by_unit: Vec<Vec<u32>> = vec![Vec::new(); units.len()];
    let mut units_by_idol: Vec<Vec<u32>> = vec![Vec::new(); idols.len()];
    {
        for (unit_id, idol_id) in unit_members {
            let (Some(&ui), Some(&ii)) =
                (unit_index_by_id.get(&unit_id), idol_index_by_id.get(&idol_id))
            else {
                continue;
            };
            members_by_unit[ui as usize].push(ii);
            units_by_idol[ii as usize].push(ui);
        }
    }
    for list in &mut members_by_unit {
        list.sort_by_key(|&i| idol_sort_key(&idols, i));
    }
    // そのユニットでのアイドルの色。所属していない組の色は読まない (所属表が正)。
    let mut member_colors_by_unit: Vec<Vec<(u32, String)>> = vec![Vec::new(); units.len()];
    for (unit_id, idol_id, color) in unit_member_colors {
        let (Some(&ui), Some(&ii)) = (unit_index_by_id.get(&unit_id), idol_index_by_id.get(&idol_id)) else {
            continue;
        };
        if members_by_unit[ui as usize].contains(&ii) {
            member_colors_by_unit[ui as usize].push((ii, color));
        }
    }
    for list in &mut member_colors_by_unit {
        list.sort();
    }
    for list in &mut units_by_idol {
        // unit.name 昇順 (バイト列比較 = SQLite BINARY 照合と同じ)。
        list.sort_by(|&a, &b| {
            (&units[a as usize].name, a).cmp(&(&units[b as usize].name, b))
        });
    }

    // songs.unit_id → ユニット持ち曲 (release_date ASC, NULL 先頭 = SQLite ASC)。
    let mut songs_by_unit: Vec<Vec<u32>> = vec![Vec::new(); units.len()];
    for (i, song) in songs.iter().enumerate() {
        if let Some(ui) = song.unit_id.as_ref().and_then(|id| unit_index_by_id.get(id)) {
            songs_by_unit[*ui as usize].push(i as u32);
        }
    }
    for list in &mut songs_by_unit {
        list.sort_by(|&a, &b| {
            (&songs[a as usize].release_date, a).cmp(&(&songs[b as usize].release_date, b))
        });
    }

    // parent_song_id → 派生曲一族 (子は title_kana → title 昇順、NULL 先頭 = SQLite ASC)。
    let mut variants_by_song: Vec<Vec<u32>> = vec![Vec::new(); songs.len()];
    for (i, song) in songs.iter().enumerate() {
        if let Some(pi) = song.parent_song_id.as_ref().and_then(|id| song_index_by_id.get(id)) {
            variants_by_song[*pi as usize].push(i as u32);
        }
    }
    for list in &mut variants_by_song {
        list.sort_by(|&a, &b| {
            let (sa, sb) = (&songs[a as usize], &songs[b as usize]);
            (&sa.title_kana, &sa.title, a).cmp(&(&sb.title_kana, &sb.title, b))
        });
    }

    // idol_brands → 双方向リンク (is_primary つき)。is_external の除外はクエリ層。
    let mut idols_by_brand: Vec<Vec<BrandMemberLink>> = vec![Vec::new(); brands.len()];
    let mut brands_by_idol: Vec<Vec<IdolBrandLink>> = vec![Vec::new(); idols.len()];
    {
        for (idol_id, brand_id, is_primary) in idol_brands {
            let (Some(&ii), Some(&bi)) =
                (idol_index_by_id.get(&idol_id), brand_index_by_id.get(&brand_id))
            else {
                continue;
            };
            let is_primary = is_primary.unwrap_or(0) != 0;
            idols_by_brand[bi as usize].push(BrandMemberLink { idol: ii, is_primary });
            brands_by_idol[ii as usize].push(IdolBrandLink { brand: bi, is_primary });
        }
    }
    for links in &mut idols_by_brand {
        links.sort_by_key(|l| idol_sort_key(&idols, l.idol));
    }
    for links in &mut brands_by_idol {
        links.sort_by_key(|l| (brands[l.brand as usize].sort_order, l.brand));
    }

    // idol_voice_actors → 履歴索引 + CV 名逆引き。
    let mut voice_actors_by_idol: Vec<Vec<u32>> = vec![Vec::new(); idols.len()];
    for (i, va) in idol_voice_actors.iter().enumerate() {
        voice_actors_by_idol[va.idol as usize].push(i as u32);
    }
    for list in &mut voice_actors_by_idol {
        // IFNULL(valid_from,'') DESC (NULL='' は DESC で末尾)。同値は添字で決定的に。
        list.sort_by_key(|&i| {
            let va = &idol_voice_actors[i as usize];
            (std::cmp::Reverse(va.valid_from.as_deref().unwrap_or_default()), i)
        });
    }
    let mut idols_by_voice_actor_name: HashMap<String, Vec<u32>> = HashMap::new();
    for va in &idol_voice_actors {
        idols_by_voice_actor_name.entry(va.name.clone()).or_default().push(va.idol);
    }
    for list in idols_by_voice_actor_name.values_mut() {
        // DISTINCT + ORDER BY sort_order。キーに添字が入るので同一 idol は隣接し dedup で消える。
        list.sort_by_key(|&i| idol_sort_key(&idols, i));
        list.dedup();
    }

    // venue_names / venue_halls → venue 添字で束ねる (並びはテーブル出現順のまま)。
    let mut names_by_venue: Vec<Vec<u32>> = vec![Vec::new(); venues.len()];
    for (i, vn) in venue_names.iter().enumerate() {
        names_by_venue[vn.venue as usize].push(i as u32);
    }
    let mut halls_by_venue: Vec<Vec<u32>> = vec![Vec::new(); venues.len()];
    for (i, vh) in venue_halls.iter().enumerate() {
        halls_by_venue[vh.venue as usize].push(i as u32);
    }

    // 会場 → 公演 (date DESC)。venue_id と生文字列の両方を持つのは、
    // ID 未付与の過去公演を「ID 一致 or 生文字列一致」の OR で拾う後方互換のため。
    let show_date_desc_key = |i: u32| {
        let s = &shows[i as usize];
        (std::cmp::Reverse(&s.date), s.sort_order, i)
    };
    let mut shows_by_venue_id: HashMap<String, Vec<u32>> = HashMap::new();
    let mut shows_by_venue_label: HashMap<String, Vec<u32>> = HashMap::new();
    for (i, show) in shows.iter().enumerate() {
        if let Some(vid) = &show.venue_id {
            shows_by_venue_id.entry(vid.clone()).or_default().push(i as u32);
        }
        if let Some(label) = &show.venue {
            shows_by_venue_label.entry(label.clone()).or_default().push(i as u32);
        }
    }
    for list in shows_by_venue_id.values_mut() {
        list.sort_by_key(|&i| show_date_desc_key(i));
    }
    for list in shows_by_venue_label.values_mut() {
        list.sort_by_key(|&i| show_date_desc_key(i));
    }

    // event_releases → (release_date ASC NULL 先頭, sort_order ASC)。
    let mut releases_by_event: Vec<Vec<u32>> = vec![Vec::new(); events.len()];
    for (i, er) in event_releases.iter().enumerate() {
        releases_by_event[er.event as usize].push(i as u32);
    }
    for list in &mut releases_by_event {
        list.sort_by(|&a, &b| {
            let (ra, rb) = (&event_releases[a as usize], &event_releases[b as usize]);
            (&ra.release_date, ra.sort_order, a).cmp(&(&rb.release_date, rb.sort_order, b))
        });
    }

    // ticket_sales → (sort_order ASC, starts_at ASC (None 末尾), id ASC)。
    // domain::ticket_sales::sort_sales と同じ並び規約 (文字列としての ISO 表記の順で足りる)。
    // song_streams → 曲ごと、サービス名の昇順。
    let mut streams_by_song: Vec<Vec<u32>> = vec![Vec::new(); songs.len()];
    for (i, st) in song_streams.iter().enumerate() {
        if let Some(list) = streams_by_song.get_mut(st.song as usize) {
            list.push(i as u32);
        }
    }
    for list in &mut streams_by_song {
        list.sort_by(|&a, &b| song_streams[a as usize].service.cmp(&song_streams[b as usize].service));
    }

    let mut ticket_sales_by_event: Vec<Vec<u32>> = vec![Vec::new(); events.len()];
    for (i, sale) in ticket_sales.iter().enumerate() {
        ticket_sales_by_event[sale.event as usize].push(i as u32);
    }
    for list in &mut ticket_sales_by_event {
        list.sort_by(|&a, &b| {
            let (sa, sb) = (&ticket_sales[a as usize], &ticket_sales[b as usize]);
            (sa.sort_order, sa.starts_at.is_none(), &sa.starts_at, &sa.id)
                .cmp(&(sb.sort_order, sb.starts_at.is_none(), &sb.starts_at, &sb.id))
        });
    }

    // idol_facets → (idol_id, facet, sort_order, id) の並びと、アイドル添字ごとの逆引き。
    idol_facets.sort_by(|a, b| {
        (&a.idol_id, &a.facet, a.sort_order, &a.id).cmp(&(&b.idol_id, &b.facet, b.sort_order, &b.id))
    });
    idol_hairstyles
        .sort_by(|a, b| (&a.idol_id, a.sort_order, &a.id).cmp(&(&b.idol_id, b.sort_order, &b.id)));
    let mut idol_hairstyles_by_idol: Vec<Vec<u32>> = vec![Vec::new(); idols.len()];
    for (i, row) in idol_hairstyles.iter().enumerate() {
        if let Some(&ii) = idol_index_by_id.get(&row.idol_id) {
            idol_hairstyles_by_idol[ii as usize].push(i as u32);
        }
    }
    let mut idol_facets_by_idol: Vec<Vec<u32>> = vec![Vec::new(); idols.len()];
    for (i, row) in idol_facets.iter().enumerate() {
        if let Some(&ii) = idol_index_by_id.get(&row.idol_id) {
            idol_facets_by_idol[ii as usize].push(i as u32);
        }
    }
    // song_facets → (曲の添字, facet, sort_order, id) の並びと、曲の添字ごとの逆引き。
    // 安定ソートなので、id を落として配った行 (ブラウザ) でも DB から読んだときと同じ並びになる。
    song_facets.sort_by(|a, b| {
        (a.song, &a.facet, a.sort_order, &a.id).cmp(&(b.song, &b.facet, b.sort_order, &b.id))
    });
    let mut facets_by_song: Vec<Vec<u32>> = vec![Vec::new(); songs.len()];
    for (i, row) in song_facets.iter().enumerate() {
        if let Some(list) = facets_by_song.get_mut(row.song as usize) {
            list.push(i as u32);
        }
    }
    // show_archives → (show 添字, ticket_id)。読んだ経路 (DB / tables.json) に依らず並びを揃える。
    show_archives.sort_by(|a, b| (a.show, &a.ticket_id).cmp(&(b.show, &b.ticket_id)));

    let setlist_item_index_by_id: HashMap<String, u32> =
        setlist_items.iter().enumerate().map(|(i, it)| (it.id.clone(), i as u32)).collect();

    // 衣装 → 着用記録。入力順 (sort_order) は「本編の進行順」を表せるようにしてある。
    let costume_index_by_id: HashMap<String, u32> =
        costumes.iter().enumerate().map(|(i, c)| (c.id.clone(), i as u32)).collect();
    let mut wears_by_show: Vec<Vec<u32>> = vec![Vec::new(); shows.len()];
    let mut wears_by_setlist_item: Vec<Vec<u32>> = vec![Vec::new(); setlist_items.len()];
    let mut wears_by_costume: Vec<Vec<u32>> = vec![Vec::new(); costumes.len()];
    for (i, w) in costume_wears.iter().enumerate() {
        wears_by_show[w.show as usize].push(i as u32);
        if let Some(item) = w.setlist_item {
            wears_by_setlist_item[item as usize].push(i as u32);
        }
        wears_by_costume[w.costume as usize].push(i as u32);
    }
    let wear_order_key = |i: u32| (costume_wears[i as usize].sort_order, i);
    for list in wears_by_show.iter_mut().chain(&mut wears_by_setlist_item) {
        list.sort_by_key(|&i| wear_order_key(i));
    }
    for list in &mut wears_by_costume {
        // 「最近いつ着たか」が先頭に来る並び。公演日で降順、同日は入力順。
        list.sort_by_key(|&i| {
            let w = &costume_wears[i as usize];
            (show_date_desc_key(w.show), w.sort_order, i)
        });
    }
    let mut costume_order: Vec<u32> = (0..costumes.len() as u32).collect();
    costume_order.sort_by_key(|&i| (costumes[i as usize].sort_order, i));

    // 全体並びの前計算 (SQL 時代に毎回払っていた ORDER BY)。
    let mut brand_order: Vec<u32> = (0..brands.len() as u32).collect();
    brand_order.sort_by_key(|&i| (brands[i as usize].sort_order, i));
    let mut idol_order: Vec<u32> = (0..idols.len() as u32).collect();
    idol_order.sort_by_key(|&i| idol_sort_key(&idols, i));
    let mut unit_order: Vec<u32> = (0..units.len() as u32).collect();
    unit_order.sort_by(|&a, &b| {
        let (ua, ub) = (&units[a as usize], &units[b as usize]);
        (&ua.brand_id, &ua.name, a).cmp(&(&ub.brand_id, &ub.name, b))
    });
    let mut venue_order: Vec<u32> = (0..venues.len() as u32).collect();
    venue_order.sort_by_key(|&i| (venues[i as usize].sort_order, i));
    let mut anniversary_order: Vec<u32> = (0..anniversaries.len() as u32).collect();
    anniversary_order.sort_by(|&a, &b| {
        (&anniversaries[a as usize].date, a).cmp(&(&anniversaries[b as usize].date, b))
    });
    let mut shows_in_date_order: Vec<u32> = (0..shows.len() as u32).collect();
    shows_in_date_order.sort_by(|&a, &b| {
        let (sa, sb) = (&shows[a as usize], &shows[b as usize]);
        (&sa.date, sa.sort_order, a).cmp(&(&sb.date, sb.sort_order, b))
    });
    let mut events_by_name_order: Vec<u32> = (0..events.len() as u32).collect();
    events_by_name_order.sort_by(|&a, &b| {
        (&events[a as usize].name, a).cmp(&(&events[b as usize].name, b))
    });

    // 検索用の畳み込みは**ここで 1 回だけ**やる。打鍵ごとに行を畳むと
    // 1 文字ごとに char::to_lowercase が走り、曲名検索が 7.4ms かかっていた。
    let song_search = songs
        .iter()
        .map(|s| {
            // 文字に戻した綴りも入れる (「idolmaster」で `THE IDOLM@STER` が当たるように)。
            let letters = crate::domain::name_spellings::letter_spelling(&s.title);
            TextSearchIndex::new([Some(s.title.as_str()), s.title_kana.as_deref(), letters.as_deref()].into_iter().flatten())
        })
        .collect();
    // 横断検索は名前と読みだけ (元 SQL がそう)。広げると当たり方が変わる。
    let idol_search = idols
        .iter()
        .map(|d| TextSearchIndex::new([Some(d.name.as_str()), d.name_kana.as_deref()].into_iter().flatten()))
        .collect();
    // ピッカーはローマ字・別名・CV 名まで見る (声優名で探すのが主要な導線)。
    let idol_picker_search = idols
        .iter()
        .enumerate()
        .map(|(i, d)| {
            let mut v: Vec<&str> = [
                Some(d.name.as_str()),
                d.name_kana.as_deref(),
                d.name_romaji.as_deref(),
                d.aliases.as_deref(),
            ]
            .into_iter()
            .flatten()
            .collect();
            v.extend(
                voice_actors_by_idol[i]
                    .iter()
                    .map(|&a| idol_voice_actors[a as usize].name.as_str()),
            );
            v.extend(search_slang::idol_slang(&d.name));
            TextSearchIndex::new(v)
        })
        .collect();
    let event_search = events
        .iter()
        .map(|e| {
            // 文字に戻した綴り (`IDOLMASTER`) と、何回も開かれるライブの呼び方 (`MOIW`) も入れる。
            let letters = crate::domain::name_spellings::letter_spelling(&e.name);
            let mut v: Vec<&str> =
                [Some(e.name.as_str()), e.name_kana.as_deref(), letters.as_deref()].into_iter().flatten().collect();
            v.extend(search_slang::event_slang(&e.name));
            TextSearchIndex::new(v)
        })
        .collect();
    let show_venue_search = shows
        .iter()
        .map(|sh| TextSearchIndex::new(sh.venue.as_deref()))
        .collect();
    let venue_search = venues
        .iter()
        .map(|v| {
            let mut spellings: Vec<&str> =
                [Some(v.name.as_str()), v.name_kana.as_deref()].into_iter().flatten().collect();
            // 別名は改行区切り (改名前の名前・略称)。1 行ずつ別のフィールドにする。
            if let Some(a) = &v.aliases {
                spellings.extend(a.lines().map(str::trim).filter(|l| !l.is_empty()));
            }
            spellings.extend(search_slang::venue_slang(&v.name));
            TextSearchIndex::new(spellings)
        })
        .collect();

    // ユニットとブランドは名前・読み・別表記だけ (メンバー名は混ぜない —
    // 混ぜるとメンバー 1 人の名前でユニットが並び、当たり方が別の意味になる)。
    // 文字の代わりに記号・数字を書いた名前 (`M@STER` `REFRAC7IONS`) は、文字に戻した綴りも入れる
    // (`master` `refractions` と打っても当たるように。`name_spellings`)。
    let unit_search = units
        .iter()
        .map(|u| {
            let letters = crate::domain::name_spellings::letter_spelling(&u.name);
            TextSearchIndex::new(
                [Some(u.name.as_str()), u.name_kana.as_deref(), u.name_alt.as_deref(), letters.as_deref()]
                    .into_iter()
                    .flatten()
                    .chain(search_slang::unit_slang(&u.name)),
            )
        })
        .collect();
    // 略称・通称・id も綴りに入れる (「ミリオン」「デレマス」「ml」で当たる根拠。詳細は Snapshot の注記)。
    let brand_search = brands
        .iter()
        .map(|b| {
            let nicknames = crate::domain::brand_label::brand_nicknames(&b.id);
            TextSearchIndex::new(
                [b.id.as_str(), b.name.as_str(), b.short_name.as_str()]
                    .into_iter()
                    .chain(nicknames.iter().copied()),
            )
        })
        .collect();

    Snapshot {
        song_search,
        idol_search,
        idol_picker_search,
        event_search,
        show_venue_search,
        venue_search,
        song_profile_search: std::sync::OnceLock::new(),
        unit_search,
        brand_search,
        original_names: Default::default(),
        songs,
        idols,
        events,
        shows,
        setlist_items,
        units,
        brands,
        creator_spellings: creators
            .iter()
            .map(|c| {
                // 読み・表記・別表記をまとめて 1 人ぶんの綴り列にする。
                // `aliases` は改行区切り (曲側に現れる「烏屋茶房」以外の書き方)。
                let mut v = vec![c.name.clone(), c.name_kana.clone()];
                if let Some(a) = &c.aliases {
                    v.extend(a.lines().map(str::trim).filter(|l| !l.is_empty()).map(str::to_string));
                }
                v
            })
            .collect(),
        creators,
        venues,
        venue_names,
        venue_halls,
        staff,
        anniversaries,
        idol_voice_actors,
        event_releases,
        costumes,
        costume_wears,
        ticket_sales,
        show_archives,
        song_streams,
        idol_facets,
        idol_facets_by_idol,
        idol_hairstyles,
        idol_hairstyles_by_idol,
        song_facets,
        facets_by_song,
        meta,
        artists_by_song,
        songs_by_idol,
        performance_counts,
        ordinal_by_item,
        shows_by_event,
        setlist_items_by_show,
        setlist_items_by_song,
        all_setlist_items_by_song,
        performers_by_item,
        performed_items_by_idol,
        cast_by_show,
        cast_shows_by_idol,
        cast_performers_by_show,
        members_by_unit,
        member_colors_by_unit,
        units_by_idol,
        songs_by_unit,
        variants_by_song,
        idols_by_brand,
        brands_by_idol,
        voice_actors_by_idol,
        idols_by_voice_actor_name,
        names_by_venue,
        halls_by_venue,
        shows_by_venue_id,
        shows_by_venue_label,
        releases_by_event,
        ticket_sales_by_event,
        streams_by_song,
        wears_by_show,
        wears_by_setlist_item,
        wears_by_costume,
        costume_order,
        brand_order,
        idol_order,
        unit_order,
        venue_order,
        anniversary_order,
        shows_in_date_order,
        events_by_name_order,
        song_index_by_id,
        idol_index_by_id,
        event_index_by_id,
        show_index_by_id,
        setlist_item_index_by_id,
        unit_index_by_id,
        brand_index_by_id,
        venue_index_by_id,
        costume_index_by_id,
    }
}

/// sort_order NULL は末尾 (Q-07。出席表など他の並びも同じキーを使う)。同値は添字で決定的に。
fn idol_sort_key(idols: &[Idol], idol: u32) -> (i64, u32) {
    (idols[idol as usize].official_order_key(), idol)
}

/// release_date DESC のキー。NULL は末尾 (SQLite の DESC は NULL を最後に置く)。
fn release_desc_key(songs: &[Song], song: u32) -> std::cmp::Reverse<Option<&str>> {
    // Option の Ord は None < Some なので、Reverse すると None (=NULL) が末尾に落ちる。
    std::cmp::Reverse(songs[song as usize].release_date.as_deref())
}

#[cfg(test)]
mod playback_tests {
    //! DJ・BGM などの音源再生の行 (`setlist_items.kind = 'playback'`) の扱い。
    use super::*;
    use crate::domain::event_detail_queries::PerformerNameMode;
    use crate::domain::performance_gap::is_performance;
    use crate::domain::screen_composition::SetlistDisplayMode;
    use crate::domain::setlist_row_meta::setlist_row_meta;
    use crate::domain::setlist_sections::numbered_setlist;
    use crate::domain::snapshot::{Event, Idol, SetlistItem, Show, Song, Unit, SETLIST_KIND_PLAYBACK};

    fn show(id: &str, date: &str) -> Show {
        Show {
            id: id.into(),
            event: 0,
            name: id.into(),
            date: date.into(),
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

    fn item(id: &str, show: u32, position: i64, kind: Option<&str>, unit: Option<&str>) -> SetlistItem {
        SetlistItem {
            id: id.into(),
            show,
            song: 0,
            position,
            section: None,
            notes: None,
            unit_name: unit.map(Into::into),
            kind: kind.map(Into::into),
        }
    }

    /// 曲 Tulip (名義 LiPPS) を、1 公演目で歌い、2 公演目は DJ がかけたあとに歌った。
    fn snap() -> Snapshot {
        build(snap_raw())
    }

    fn snap_raw() -> RawTables {
        RawTables {
            songs: vec![Song {
                id: "tulip".into(),
                title: "Tulip".into(),
                unit_name: Some("LiPPS".into()),
                ..Song::default()
            }],
            idols: vec![],
            events: vec![Event {
                id: "e".into(),
                brand_id: Some("cg".into()),
                name: "PARTY".into(),
                name_kana: None,
                event_type: "live".into(),
                is_streaming: false,
                is_solo: false,
                kind: "live".into(),
                ticket_url: None,
                joint_brand_ids: None,
                has_streaming: None,
                has_live_viewing: None,
            }],
            units: vec![],
            brands: vec![],
            creators: vec![],
            venues: vec![],
            staff: vec![],
            anniversaries: vec![],
            meta: Default::default(),
            shows: vec![show("day1", "2026-11-01"), show("day2", "2026-11-28")],
            setlist_items: vec![
                item("a", 0, 1, None, None),
                item("dj", 1, 2, Some(SETLIST_KIND_PLAYBACK), Some("DJ 篠崎あやと")),
                item("b", 1, 3, None, None),
            ],
            venue_names: vec![],
            venue_halls: vec![],
            idol_voice_actors: vec![],
            event_releases: vec![],
            costumes: vec![],
            costume_wears: vec![],
            ticket_sales: vec![],
            show_archives: vec![],
            song_streams: Vec::new(),
            idol_facets: vec![],
            idol_hairstyles: vec![],
            song_facets: vec![],
            song_artists: vec![],
            setlist_performers: vec![],
            show_cast: vec![],
            show_cast_performers: vec![],
            unit_members: vec![],
            unit_member_colors: vec![],
            idol_brands: vec![],
        }
    }

    fn idx(s: &Snapshot, id: &str) -> u32 {
        s.setlist_items.iter().position(|it| it.id == id).unwrap() as u32
    }

    /// 「Other」を分けたあとのマスタの形: 曲とライブが `imas`、brands の行は `other` だけ。
    fn split_raw() -> RawTables {
        let brand = |id: &str, name: &str, sort_order| Brand {
            id: id.into(),
            name: name.into(),
            short_name: name.into(),
            color: None,
            sort_order,
            icon_url: None,
        };
        let mut raw = snap_raw();
        raw.brands = vec![brand("gakuen", "学マス", 8), brand("other", "カバー・外部", 99)];
        raw.songs[0].brand_id = Some(INSIDE_BRAND_ID.into());
        raw.songs.push(Song { id: "voyger".into(), brand_id: Some("joint".into()), ..Song::default() });
        raw.anniversaries = vec![Anniversary { id: "xeno".into(), brand_id: OUTSIDE_BRAND_ID.into(), label: "ゼノグラシア".into(), date: "2007-04-02".into(), kind: "anime_start".into(), sort_order: 0 }];
        raw
    }

    #[test]
    fn アイマス他は学マスの次でカバー外部は最後() {
        use crate::domain::idol_queries::{brand_records, event_brand_records, song_brand_records};
        let s = build(split_raw());
        let ids = |r: Vec<crate::domain::idol_queries::BrandRecord>| r.into_iter().map(|b| b.id).collect::<Vec<_>>();
        assert_eq!(ids(song_brand_records(&s)), ["gakuen", "imas", "joint", "other"]);
        assert_eq!(ids(event_brand_records(&s)), ["gakuen", "imas", "other"]);
        assert_eq!(ids(brand_records(&s)), ["gakuen", "other"], "アイドルやクイズの並びには出さない");
        assert_eq!(s.brand_short_name(Some("imas")), Some("アイマス他"));
        assert_eq!(s.anniversaries[0].brand_id, "imas");
    }

    #[test]
    fn 使う行が無ければアイマス他は出ない() {
        let mut raw = split_raw();
        raw.songs[0].brand_id = None;
        let s = build(raw);
        assert!(s.brand("imas").is_none());
        assert_eq!(s.anniversaries[0].brand_id, "other");
    }

    #[test]
    fn 音源再生の行は披露に数えない() {
        let s = snap();
        let (a, dj, b) = (idx(&s, "a"), idx(&s, "dj"), idx(&s, "b"));
        assert_eq!(s.performance_counts[0], 2, "DJ の行を披露回数に入れている");
        assert!(!s.setlist_items_by_song[0].contains(&dj));
        assert!(s.all_setlist_items_by_song[0].contains(&dj), "引き当て用の索引には残す");
        assert_eq!((s.ordinal_by_item[a as usize], s.ordinal_by_item[b as usize]), (1, 2));
        assert_eq!(s.ordinal_by_item[dj as usize], 0);
        assert!(!is_performance(&s, dj) && is_performance(&s, b));
    }

    #[test]
    fn 音源再生の行はセトリに並ぶが番号は振らない() {
        let s = snap();
        let (dj, b) = (idx(&s, "dj"), idx(&s, "b"));
        assert_eq!(s.setlist_items_by_show[1], vec![dj, b]);
        assert_eq!(numbered_setlist(&s, 1).collect::<Vec<_>>(), vec![(1, b)]);
    }

    #[test]
    fn 音源再生の行は曲の名義を歌唱者として出さない() {
        let s = snap();
        let bundle =
            setlist_row_meta(&s, "day2", PerformerNameMode::IdolOnly, SetlistDisplayMode::Detailed, &[], &[]);
        let label = |id: &str| {
            bundle.rows.iter().find(|r| r.item_id == id).unwrap().performer_label.clone()
        };
        assert_eq!(label("dj").as_deref(), Some("DJ 篠崎あやと"));
        assert_eq!(label("b").as_deref(), Some("LiPPS"));
        let dj_row = bundle.rows.iter().find(|r| r.item_id == "dj").unwrap();
        assert!(dj_row.note_groups.is_empty(), "披露の段を出している: {:?}", dj_row.note_groups);
    }

    #[test]
    fn 音源再生の行は聴いても回収にならない() {
        let s = snap();
        let attended = ["day2".to_string()];
        let bundle = setlist_row_meta(
            &s,
            "day2",
            PerformerNameMode::IdolOnly,
            SetlistDisplayMode::Detailed,
            &attended,
            &[],
        );
        let row = |id: &str| bundle.rows.iter().find(|r| r.item_id == id).unwrap();
        assert!(row("dj").note_groups.is_empty(), "DJ の行に回収の段: {:?}", row("dj").note_groups);
        assert!(!row("b").note_groups.is_empty(), "歌った行には回収の段が出るはず");
        let dj = idx(&s, "dj");
        let gap = crate::domain::collection_gap::collection_gap(&s, dj, &[1u32].into_iter().collect());
        assert_eq!(gap.ordinal, 0, "DJ の行が初回収に化けている");
    }

    #[test]
    fn kind_の規則() {
        use crate::domain::snapshot::is_sung_kind;
        assert!(is_sung_kind(None) && is_sung_kind(Some("")) && is_sung_kind(Some("  ")));
        assert!(!is_sung_kind(Some(SETLIST_KIND_PLAYBACK)));
    }

    /// 冬優子はストレイライトでは緑、I'm a Cutie Finder では水色 (PJ: REFRAC7IONS)。
    #[test]
    fn ユニットでの色はそのユニットの曲だけに使う() {
        let unit = |id: &str| Unit {
            id: id.into(),
            brand_id: "sc".into(),
            name: id.into(),
            is_permanent: true,
            name_alt: None,
            name_kana: None,
        };
        let song = |id: &str, unit: Option<&str>| Song { id: id.into(), title: id.into(), unit_id: unit.map(Into::into), ..Song::default() };
        let idol = |id: &str, color: Option<&str>| Idol { id: id.into(), name: id.into(), color: color.map(Into::into), ..Idol::default() };
        let raw = RawTables {
            songs: vec![song("cutie", Some("cutie")), song("stray", Some("stray")), song("solo", None)],
            idols: vec![idol("fuyuko", Some("#5AFF19")), idol("chiyoko", Some("#F93B90")), idol("nocolor", None)],
            units: vec![unit("cutie"), unit("stray")],
            unit_members: vec![
                ("cutie".into(), "fuyuko".into()),
                ("cutie".into(), "chiyoko".into()),
                ("cutie".into(), "nocolor".into()),
                ("stray".into(), "fuyuko".into()),
            ],
            unit_member_colors: vec![
                ("cutie".into(), "fuyuko".into(), "#7DF9FF".into()),
                ("cutie".into(), "nocolor".into(), "#CEC5F0".into()),
                // 所属していない組の色は読まない。
                ("stray".into(), "chiyoko".into(), "#000000".into()),
            ],
            ..snap_raw()
        };
        let s = build(raw);
        let (si, ii) = (|id: &str| s.song_index_by_id[id], |id: &str| s.idol_index_by_id[id]);
        assert_eq!(s.idol_color_in_song(si("cutie"), ii("fuyuko")), Some("#7DF9FF"));
        assert_eq!(s.idol_color_in_song(si("stray"), ii("fuyuko")), Some("#5AFF19"), "別ユニットの曲に色が漏れている");
        assert_eq!(s.idol_color_in_song(si("solo"), ii("fuyuko")), Some("#5AFF19"));
        assert_eq!(s.idol_color_in_song(si("cutie"), ii("chiyoko")), Some("#F93B90"), "色の無いメンバーはイメージカラー");
        assert_eq!(s.idol_color_in_song(si("stray"), ii("chiyoko")), Some("#F93B90"));
        assert_eq!(s.idol_color_in_song(si("cutie"), ii("nocolor")), Some("#CEC5F0"));
        assert_eq!(s.idol_color_in_song(si("solo"), ii("nocolor")), None);
    }
}
