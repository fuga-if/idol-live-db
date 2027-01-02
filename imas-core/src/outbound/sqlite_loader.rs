//! master.sqlite → Snapshot の一括ローダ。
//!
//! READ_ONLY で開く: 書き込み権を持たないので、GRDB (iOS) / Room (Android) の writer と
//! 排他競合しない。journal_mode=DELETE 運用 (iOS の既存規律) にも影響を与えない。
//! ロードは起動時 + CloudKit sync 完了後のみ。失敗時は呼び出し側が旧スナップショット
//! (または SQL 経路) を維持する。
//!
//! カラムは Bundle スキーマ基準で明示列挙する (SELECT * を使わない)。アプリ側
//! マイグレーションが Documents DB にだけ足す列 (events/shows の has_streaming ・
//! has_live_viewing、brands.icon_url) と表 (event_releases) は、PRAGMA table_info /
//! sqlite_master で有無を動的検出して「あれば読む・無ければ既定値 (None / 空)」にする。
//! これで Bundle DB と移行済み Documents DB のどちらを渡されても同じコードが通る。
//!
//! 行は**主キー順**で読む (ORDER BY id。複合主キーの表はその列の順)。スナップショットの
//! 添字の順 = 主キー順にしておくと、並べ替えの最後のタイブレーク (添字) が id 順になり、
//! 同順位の並びが DB の物理的な行順 (同梱 DB と、Android の同期で作られた DB で違う) に
//! 左右されない。Web の生テーブルもこの順で配るので、3 つの面で同じ並びになる。
//!
//! song_videos は意図して読まない (理由は domain/snapshot.rs 冒頭)。
//!
//! FK 孤児 (参照整合が壊れた行) は黙って捨てて継続する。起動を壊すより読み飛ばす方が
//! 被害が小さい (過去に FK 孤児で起動クラッシュ→審査 reject の事故があった系譜のデータ)。

use crate::domain::snapshot::{
    Anniversary, Brand, Costume, CostumeWear, Creator, Event, EventRelease, Idol, IdolVoiceActor,
    SetlistItem, Show, ShowArchiveRow, Snapshot, Song, SongFacetRow, SongStreamRow, Staff, TicketSaleRow, Unit, Venue, VenueHall, VenueName,
};
use crate::domain::ticket_sales::ticket_sale_kind_from_raw;
use rusqlite::{Connection, OpenFlags};
use std::collections::{BTreeMap, HashMap, HashSet};
use crate::domain::snapshot_build::{self, RawTables};

/// DB から `Snapshot` を組む。索引構築は `domain::snapshot_build` が持つ。
pub fn load_snapshot(db_path: &str) -> Result<Snapshot, String> {
    Ok(snapshot_build::build(load_raw_tables(db_path)?))
}

/// 名前を表示する言語の表記にした `Snapshot` を組む。訳の表が無い言語では [`load_snapshot`] と同じ。
pub fn load_snapshot_in(db_path: &str, language: &str) -> Result<Snapshot, String> {
    let mut raw = load_raw_tables(db_path)?;
    let originals = crate::domain::name_translations::translate_names(&mut raw, language);
    let mut snap = snapshot_build::build(raw);
    crate::domain::name_translations::add_original_spellings(&mut snap, originals);
    Ok(snap)
}

/// DB から生テーブルだけを読む。
///
/// Web 出面がこれをそのまま JSON にして配り、ブラウザが `snapshot_build::build` で
/// Snapshot を組む。**配るのは生テーブルだけ**で、逆引き索引や畳み済み索引 (派生) は
/// 配らない — 派生を配ると正データと二重に存在してズレても気づけないため。
pub fn load_raw_tables(db_path: &str) -> Result<RawTables, String> {
    let conn = Connection::open_with_flags(
        db_path,
        OpenFlags::SQLITE_OPEN_READ_ONLY | OpenFlags::SQLITE_OPEN_NO_MUTEX,
    )
    .map_err(|e| format!("open失敗 {db_path}: {e}"))?;

    let songs = load_songs(&conn)?;
    let idols = load_idols(&conn)?;
    let events = load_events(&conn)?;
    let units = load_units(&conn)?;
    let brands = load_brands(&conn)?;
    let creators = load_creators(&conn)?;
    let venues = load_venues(&conn)?;
    let staff = load_staff(&conn)?;
    let anniversaries = load_anniversaries(&conn)?;
    let meta = load_meta(&conn)?;

    let song_index_by_id: HashMap<String, u32> =
        songs.iter().enumerate().map(|(i, s)| (s.id.clone(), i as u32)).collect();
    let idol_index_by_id: HashMap<String, u32> =
        idols.iter().enumerate().map(|(i, s)| (s.id.clone(), i as u32)).collect();
    let event_index_by_id: HashMap<String, u32> =
        events.iter().enumerate().map(|(i, e)| (e.id.clone(), i as u32)).collect();
    let venue_index_by_id: HashMap<String, u32> =
        venues.iter().enumerate().map(|(i, v)| (v.id.clone(), i as u32)).collect();

    // shows は event 添字リンクを張るため events の索引を先に作ってからロードする。
    let shows = load_shows(&conn, &event_index_by_id)?;
    let show_index_by_id: HashMap<String, u32> =
        shows.iter().enumerate().map(|(i, s)| (s.id.clone(), i as u32)).collect();

    // setlist_items は show / song 両方の添字リンクを張る。
    let setlist_items = load_setlist_items(&conn, &show_index_by_id, &song_index_by_id)?;

    // 添字リンクつきの従属テーブル群 (親の索引ができてからロードする)。
    let venue_names = load_venue_names(&conn, &venue_index_by_id)?;
    let venue_halls = load_venue_halls(&conn, &venue_index_by_id)?;
    let idol_voice_actors = load_voice_actors(&conn, &idol_index_by_id)?;
    let event_releases = load_event_releases(&conn, &event_index_by_id, &show_index_by_id)?;

    // 衣装は setlist_items の添字も要るので、そこまで揃ってから読む。
    let setlist_item_index_by_id: HashMap<String, u32> =
        setlist_items.iter().enumerate().map(|(i, it)| (it.id.clone(), i as u32)).collect();
    let costumes = load_costumes(&conn)?;
    let costume_index_by_id: HashMap<String, u32> =
        costumes.iter().enumerate().map(|(i, c)| (c.id.clone(), i as u32)).collect();
    let costume_wears = load_costume_wears(
        &conn,
        &costume_index_by_id,
        &show_index_by_id,
        &setlist_item_index_by_id,
        &idol_index_by_id,
    )?;

    let ticket_sales = load_ticket_sales(&conn, &event_index_by_id)?;
    let show_archives = load_show_archives(&conn, &show_index_by_id)?;
    let song_streams = load_song_streams(&conn, &song_index_by_id)?;
    let song_facets = load_song_facets(&conn, &song_index_by_id)?;
    let idol_facets = load_idol_facets(&conn)?;
    let idol_hairstyles = load_idol_hairstyles(&conn)?;

    // 結合表は素の行のまま読む (添字への解決と索引構築は domain 側)。
    let song_artists = load_song_artists(&conn)?;
    let setlist_performers = load_setlist_performers(&conn)?;
    let show_cast = load_show_cast(&conn)?;
    let show_cast_performers = load_show_cast_performers(&conn)?;
    let unit_members = load_unit_members(&conn)?;
    let unit_member_colors = load_unit_member_colors(&conn)?;
    let idol_brands = load_idol_brands(&conn)?;

    // 以降 (索引構築) は SQLite に依存しないので domain 側に置いてある。
    Ok(RawTables {
        songs,
        idols,
        events,
        units,
        brands,
        creators,
        venues,
        staff,
        anniversaries,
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
        show_archives,
        song_streams,
        idol_facets,
        idol_hairstyles,
        song_facets,
        song_artists,
        setlist_performers,
        show_cast,
        show_cast_performers,
        unit_members,
        unit_member_colors,
        idol_brands,
    })
}

/// PRAGMA table_info の列名集合。Documents 専用列の有無検出に使う。
fn table_columns(conn: &Connection, table: &str) -> Result<HashSet<String>, String> {
    let mut stmt = conn
        .prepare(&format!("PRAGMA table_info({table})"))
        .map_err(|e| e.to_string())?;
    let rows = stmt
        .query_map([], |r| r.get::<_, String>(1))
        .map_err(|e| e.to_string())?;
    rows.collect::<Result<_, _>>().map_err(|e| e.to_string())
}

/// 表の有無 (Documents 専用表の検出)。
fn table_exists(conn: &Connection, table: &str) -> Result<bool, String> {
    conn.query_row(
        "SELECT COUNT(*) FROM sqlite_master WHERE type = 'table' AND name = ?",
        [table],
        |r| r.get::<_, i64>(0),
    )
    .map(|n| n > 0)
    .map_err(|e| e.to_string())
}

/// Documents 専用列の SELECT 断片: あれば列名・無ければ `NULL AS 列名`。
/// 列が無い DB でも同じ列数・同じ添字で読めるようにするための細工。
fn optional_col(cols: &HashSet<String>, name: &str) -> String {
    if cols.contains(name) {
        name.to_string()
    } else {
        format!("NULL AS {name}")
    }
}

fn load_songs(conn: &Connection) -> Result<Vec<Song>, String> {
    // jasrac_code は Android の Room に無い列 (同期でも配らない: schema_registry::COLUMNS_NOT_SYNCED)。
    // 無ければ NULL を選ぶ: 列の有無でスナップショット全体を落とさないため。
    let jasrac = if table_columns(conn, "songs")?.contains("jasrac_code") {
        "jasrac_code"
    } else {
        "NULL AS jasrac_code"
    };
    // 合同曲の 2 列も同じ扱い (古いスキーマのままの端末でスナップショットを落とさない)。
    let columns = table_columns(conn, "songs")?;
    let joint = if columns.contains("joint_brand_ids") {
        "joint_brand_ids"
    } else {
        "NULL AS joint_brand_ids"
    };
    let collab = if columns.contains("is_collab") { "is_collab" } else { "0 AS is_collab" };
    // KAMISABI 収録フラグも同じ扱い (この列を持たない旧 Documents DB でも読めるように)。
    let kamisabi = if columns.contains("has_kamisabi_card") {
        "has_kamisabi_card"
    } else {
        "0 AS has_kamisabi_card"
    };
    // 曲の補足も同じ扱い。
    let note = if columns.contains("note") { "note" } else { "NULL AS note" };
    // 配信開始日・CD 発売日も同じ扱い。
    let streaming = optional_col(&columns, "streaming_date");
    let cd_release = optional_col(&columns, "cd_release_date");
    let first_note = optional_col(&columns, "first_appearance_note");
    // テンポも同じ扱い。
    let bpm = optional_col(&columns, "bpm");
    // ユニットの版も同じ扱い。
    let unit_version =
        if columns.contains("unit_version_id") { "unit_version_id" } else { "NULL AS unit_version_id" };
    let mut stmt = conn
        .prepare(
            &format!("SELECT id, title, title_kana, brand_id, song_type, release_date, duration_sec,
                    composer, lyricist, arranger, cd_series, cd_title, artwork_url, preview_url,
                    apple_music_id, apple_music_album_id, isrc, lyrics_url, parent_song_id,
                    singer_label, unit_name, unit_id, series_group, {jasrac}, {joint}, {collab},
                    {kamisabi}, {unit_version}, {note}, {streaming}, {cd_release}, {first_note}, {bpm}
             FROM songs ORDER BY id"),
        )
        .map_err(|e| e.to_string())?;
    let rows = stmt
        .query_map([], |r| {
            Ok(Song {
                id: r.get(0)?,
                title: r.get(1)?,
                title_kana: r.get(2)?,
                brand_id: r.get(3)?,
                song_type: r.get(4)?,
                release_date: r.get(5)?,
                duration_sec: r.get(6)?,
                composer: r.get(7)?,
                lyricist: r.get(8)?,
                arranger: r.get(9)?,
                cd_series: r.get(10)?,
                cd_title: r.get(11)?,
                artwork_url: r.get(12)?,
                preview_url: r.get(13)?,
                apple_music_id: r.get(14)?,
                apple_music_album_id: r.get(15)?,
                isrc: r.get(16)?,
                lyrics_url: r.get(17)?,
                parent_song_id: r.get(18)?,
                singer_label: r.get(19)?,
                unit_name: r.get(20)?,
                unit_id: r.get(21)?,
                unit_version_id: r.get(27)?,
                series_group: r.get(22)?,
                jasrac_code: r.get(23)?,
                joint_brand_ids: r.get(24)?,
                is_collab: r.get::<_, i64>(25)? != 0,
                has_kamisabi_card: r.get::<_, i64>(26)? != 0,
                note: r.get(28)?,
                streaming_date: r.get(29)?,
                cd_release_date: r.get(30)?,
                first_appearance_note: r.get(31)?,
                bpm: r.get(32)?,
            })
        })
        .map_err(|e| e.to_string())?;
    rows.collect::<Result<_, _>>().map_err(|e| e.to_string())
}

fn load_idols(conn: &Connection) -> Result<Vec<Idol>, String> {
    // サブ属性は後から足した列 (旧スキーマのままの端末でもスナップショットを落とさない)。
    let sub_attribute = optional_col(&table_columns(conn, "idols")?, "sub_attribute");
    let mut stmt = conn
        .prepare(&format!(
            "SELECT id, brand_id, name, name_kana, name_romaji, color, sort_order, birthday,
                    blood_type, height, weight, birth_place, age, bust, waist, hip,
                    constellation, hobbies, talents, description, gender, handedness,
                    family_name, given_name, nickname, debut_date, attribute, is_external,
                    aliases, {sub_attribute}
             FROM idols ORDER BY id"
        ))
        .map_err(|e| e.to_string())?;
    let rows = stmt
        .query_map([], |r| {
            Ok(Idol {
                id: r.get(0)?,
                brand_id: r.get(1)?,
                name: r.get(2)?,
                name_kana: r.get(3)?,
                name_romaji: r.get(4)?,
                color: r.get(5)?,
                sort_order: r.get(6)?,
                birthday: r.get(7)?,
                blood_type: r.get(8)?,
                height: r.get(9)?,
                weight: r.get(10)?,
                birth_place: r.get(11)?,
                age: r.get(12)?,
                bust: r.get(13)?,
                waist: r.get(14)?,
                hip: r.get(15)?,
                constellation: r.get(16)?,
                hobbies: r.get(17)?,
                talents: r.get(18)?,
                description: r.get(19)?,
                gender: r.get(20)?,
                handedness: r.get(21)?,
                family_name: r.get(22)?,
                given_name: r.get(23)?,
                nickname: r.get(24)?,
                debut_date: r.get(25)?,
                attribute: r.get(26)?,
                is_external: r.get::<_, Option<i64>>(27)?.unwrap_or(0) != 0,
                aliases: r.get(28)?,
                sub_attribute: r.get(29)?,
            })
        })
        .map_err(|e| e.to_string())?;
    rows.collect::<Result<_, _>>().map_err(|e| e.to_string())
}

fn load_events(conn: &Connection) -> Result<Vec<Event>, String> {
    let cols = table_columns(conn, "events")?;
    // ticket_open_date / ticket_deadline / ticket_lottery_date は読まない (廃止。
    // ticket_sales が正)。列自体は旧版アプリのために DB に残っている。
    let sql = format!(
        "SELECT id, brand_id, name, event_type, is_streaming, is_solo, kind,
                ticket_url, joint_brand_ids, {has_streaming}, {has_live_viewing}, {name_kana}
         FROM events ORDER BY id",
        has_streaming = optional_col(&cols, "has_streaming"),
        has_live_viewing = optional_col(&cols, "has_live_viewing"),
        // 後から足した列。移行前の DB (Android の Room 版が上がる前) には無いので守る。
        name_kana = optional_col(&cols, "name_kana"),
    );
    let mut stmt = conn.prepare(&sql).map_err(|e| e.to_string())?;
    let rows = stmt
        .query_map([], |r| {
            Ok(Event {
                id: r.get(0)?,
                brand_id: r.get(1)?,
                name: r.get(2)?,
                event_type: r.get(3)?,
                is_streaming: r.get::<_, Option<i64>>(4)?.unwrap_or(0) != 0,
                is_solo: r.get::<_, Option<i64>>(5)?.unwrap_or(1) != 0,
                // NOT NULL DEFAULT 'live' の既定を NULL にも適用 (防御)。
                kind: r.get::<_, Option<String>>(6)?.unwrap_or_else(|| "live".to_string()),
                ticket_url: r.get(7)?,
                joint_brand_ids: r.get(8)?,
                // Documents 専用列。列が無い DB では NULL 定数列 → None。
                has_streaming: r.get::<_, Option<i64>>(9)?.map(|v| v != 0),
                has_live_viewing: r.get::<_, Option<i64>>(10)?.map(|v| v != 0),
                name_kana: r.get(11)?,
            })
        })
        .map_err(|e| e.to_string())?;
    rows.collect::<Result<_, _>>().map_err(|e| e.to_string())
}

/// shows をロードする。親 event が存在しない FK 孤児は読み飛ばす
/// (孤児 show を残すと添字リンクが張れず、履歴系クエリすべてが Option を舐める羽目になる)。
fn load_shows(
    conn: &Connection,
    event_index_by_id: &HashMap<String, u32>,
) -> Result<Vec<Show>, String> {
    let cols = table_columns(conn, "shows")?;
    let sql = format!(
        "SELECT id, event_id, name, date, venue, venue_city, start_time, sort_order,
                performer_type, venue_id, hall, stream_platform,
                {has_streaming}, {has_live_viewing}, {venue_mode}
         FROM shows ORDER BY id",
        has_streaming = optional_col(&cols, "has_streaming"),
        has_live_viewing = optional_col(&cols, "has_live_viewing"),
        // 古い端末の Documents DB には列がまだ無いことがある (移行前)。
        venue_mode = optional_col(&cols, "venue_mode"),
    );
    let mut stmt = conn.prepare(&sql).map_err(|e| e.to_string())?;
    let rows = stmt
        .query_map([], |r| {
            Ok((
                (
                    r.get::<_, String>(0)?,
                    r.get::<_, String>(1)?,
                    r.get::<_, String>(2)?,
                    r.get::<_, String>(3)?,
                    r.get::<_, Option<String>>(4)?,
                    r.get::<_, Option<String>>(5)?,
                    r.get::<_, Option<String>>(6)?,
                    r.get::<_, Option<i64>>(7)?,
                ),
                (
                    r.get::<_, Option<String>>(8)?,
                    r.get::<_, Option<String>>(9)?,
                    r.get::<_, Option<String>>(10)?,
                    r.get::<_, Option<String>>(11)?,
                    r.get::<_, Option<i64>>(12)?,
                    r.get::<_, Option<i64>>(13)?,
                    r.get::<_, Option<String>>(14)?,
                ),
            ))
        })
        .map_err(|e| e.to_string())?;
    let mut shows = Vec::new();
    for row in rows {
        let (
            (id, event_id, name, date, venue, venue_city, start_time, sort_order),
            (performer_type, venue_id, hall, stream_platform, has_streaming, has_live_viewing, venue_mode),
        ) = row.map_err(|e| e.to_string())?;
        let Some(&event) = event_index_by_id.get(&event_id) else { continue };
        shows.push(Show {
            id,
            event,
            name,
            date,
            venue,
            venue_city,
            start_time,
            sort_order: sort_order.unwrap_or(0),
            performer_type,
            venue_id,
            hall,
            stream_platform,
            venue_mode,
            has_streaming: has_streaming.map(|v| v != 0),
            has_live_viewing: has_live_viewing.map(|v| v != 0),
        });
    }
    Ok(shows)
}

/// setlist_items をロードする。show / song どちらかが FK 孤児の行は読み飛ばす。
fn load_setlist_items(
    conn: &Connection,
    show_index_by_id: &HashMap<String, u32>,
    song_index_by_id: &HashMap<String, u32>,
) -> Result<Vec<SetlistItem>, String> {
    // kind は後から足した列。古い DB (Documents の移行前) に無くても読めるようにする。
    let columns = table_columns(conn, "setlist_items")?;
    let kind = optional_col(&columns, "kind");
    let mut stmt = conn
        .prepare(&format!(
            "SELECT id, show_id, song_id, position, section, notes, unit_name, {kind}
             FROM setlist_items ORDER BY id"
        ))
        .map_err(|e| e.to_string())?;
    let rows = stmt
        .query_map([], |r| {
            Ok((
                r.get::<_, String>(0)?,
                r.get::<_, String>(1)?,
                r.get::<_, String>(2)?,
                r.get::<_, Option<i64>>(3)?,
                r.get::<_, Option<String>>(4)?,
                r.get::<_, Option<String>>(5)?,
                r.get::<_, Option<String>>(6)?,
                r.get::<_, Option<String>>(7)?,
            ))
        })
        .map_err(|e| e.to_string())?;
    let mut items = Vec::new();
    for row in rows {
        let (id, show_id, song_id, position, section, notes, unit_name, kind) =
            row.map_err(|e| e.to_string())?;
        let (Some(&show), Some(&song)) =
            (show_index_by_id.get(&show_id), song_index_by_id.get(&song_id))
        else {
            continue;
        };
        items.push(SetlistItem {
            id,
            show,
            song,
            position: position.unwrap_or(0),
            section,
            notes,
            unit_name,
            kind,
        });
    }
    Ok(items)
}

fn load_units(conn: &Connection) -> Result<Vec<Unit>, String> {
    // name_kana は後から足した列。スキーマ適用より先にここが走る経路でも
    // 落ちないよう、列の有無を見てから引く (brands の icon_url と同じ扱い)。
    let cols = table_columns(conn, "units")?;
    let sql = format!(
        "SELECT id, brand_id, name, is_permanent, name_alt, {name_kana} FROM units ORDER BY id",
        name_kana = optional_col(&cols, "name_kana"),
    );
    let mut stmt = conn.prepare(&sql).map_err(|e| e.to_string())?;
    let rows = stmt
        .query_map([], |r| {
            Ok(Unit {
                id: r.get(0)?,
                brand_id: r.get(1)?,
                name: r.get(2)?,
                is_permanent: r.get::<_, Option<i64>>(3)?.unwrap_or(1) != 0,
                name_alt: r.get(4)?,
                name_kana: r.get(5)?,
            })
        })
        .map_err(|e| e.to_string())?;
    rows.collect::<Result<_, _>>().map_err(|e| e.to_string())
}

fn load_brands(conn: &Connection) -> Result<Vec<Brand>, String> {
    let cols = table_columns(conn, "brands")?;
    let sql = format!(
        "SELECT id, name, short_name, color, sort_order, {icon_url} FROM brands ORDER BY id",
        icon_url = optional_col(&cols, "icon_url"),
    );
    let mut stmt = conn.prepare(&sql).map_err(|e| e.to_string())?;
    let rows = stmt
        .query_map([], |r| {
            Ok(Brand {
                id: r.get(0)?,
                name: r.get(1)?,
                short_name: r.get(2)?,
                color: r.get(3)?,
                sort_order: r.get::<_, Option<i64>>(4)?.unwrap_or(0),
                icon_url: r.get(5)?,
            })
        })
        .map_err(|e| e.to_string())?;
    rows.collect::<Result<_, _>>().map_err(|e| e.to_string())
}

/// 作家の読み。テーブルが無い DB (旧スキーマの端末) では空で返す。
///
/// 空でも一覧やクレジット表示は動く (かなで引けなくなるだけ) ので、
/// ここで読み込みを失敗させて**スナップショット全体を落とす方が損失が大きい**。
/// Android は `idol_voice_actors` を持たない等、端末ごとに表が欠けることが実際にある。
fn load_creators(conn: &Connection) -> Result<Vec<Creator>, String> {
    let mut stmt = match conn.prepare("SELECT id, name, name_kana, aliases FROM creators ORDER BY id") {
        Ok(s) => s,
        Err(_) => return Ok(Vec::new()),
    };
    let rows = stmt
        .query_map([], |r| {
            Ok(Creator {
                id: r.get(0)?,
                name: r.get(1)?,
                name_kana: r.get(2)?,
                aliases: r.get(3)?,
            })
        })
        .map_err(|e| e.to_string())?;
    rows.collect::<Result<_, _>>().map_err(|e| e.to_string())
}

fn load_venues(conn: &Connection) -> Result<Vec<Venue>, String> {
    let mut stmt = conn
        .prepare(
            "SELECT id, name, name_kana, prefecture, city, aliases, capacity, sort_order
             FROM venues ORDER BY id",
        )
        .map_err(|e| e.to_string())?;
    let rows = stmt
        .query_map([], |r| {
            Ok(Venue {
                id: r.get(0)?,
                name: r.get(1)?,
                name_kana: r.get(2)?,
                prefecture: r.get(3)?,
                city: r.get(4)?,
                aliases: r.get(5)?,
                capacity: r.get(6)?,
                sort_order: r.get::<_, Option<i64>>(7)?.unwrap_or(0),
            })
        })
        .map_err(|e| e.to_string())?;
    rows.collect::<Result<_, _>>().map_err(|e| e.to_string())
}

/// venue_names をロードする。親 venue が存在しない FK 孤児は読み飛ばす。
fn load_venue_names(
    conn: &Connection,
    venue_index_by_id: &HashMap<String, u32>,
) -> Result<Vec<VenueName>, String> {
    let mut stmt = conn
        .prepare("SELECT id, venue_id, name, valid_from, valid_to FROM venue_names ORDER BY id")
        .map_err(|e| e.to_string())?;
    let rows = stmt
        .query_map([], |r| {
            Ok((
                r.get::<_, String>(0)?,
                r.get::<_, String>(1)?,
                r.get::<_, String>(2)?,
                r.get::<_, Option<String>>(3)?,
                r.get::<_, Option<String>>(4)?,
            ))
        })
        .map_err(|e| e.to_string())?;
    let mut names = Vec::new();
    for row in rows {
        let (id, venue_id, name, valid_from, valid_to) = row.map_err(|e| e.to_string())?;
        let Some(&venue) = venue_index_by_id.get(&venue_id) else { continue };
        names.push(VenueName { id, venue, name, valid_from, valid_to });
    }
    Ok(names)
}

/// venue_halls をロードする。親 venue が存在しない FK 孤児は読み飛ばす。
fn load_venue_halls(
    conn: &Connection,
    venue_index_by_id: &HashMap<String, u32>,
) -> Result<Vec<VenueHall>, String> {
    let mut stmt = conn
        .prepare("SELECT id, venue_id, name, capacity FROM venue_halls ORDER BY id")
        .map_err(|e| e.to_string())?;
    let rows = stmt
        .query_map([], |r| {
            Ok((
                r.get::<_, String>(0)?,
                r.get::<_, String>(1)?,
                r.get::<_, String>(2)?,
                r.get::<_, Option<i64>>(3)?,
            ))
        })
        .map_err(|e| e.to_string())?;
    let mut halls = Vec::new();
    for row in rows {
        let (id, venue_id, name, capacity) = row.map_err(|e| e.to_string())?;
        let Some(&venue) = venue_index_by_id.get(&venue_id) else { continue };
        halls.push(VenueHall { id, venue, name, capacity });
    }
    Ok(halls)
}

/// costumes をロードする。表が無い DB (移行前の Documents) では空で続ける。
fn load_costumes(conn: &Connection) -> Result<Vec<Costume>, String> {
    if !table_exists(conn, "costumes")? {
        return Ok(Vec::new());
    }
    let mut stmt = conn
        .prepare(
            "SELECT id, brand_id, name, name_kana, unit_id, idol_id, description, source_url,
                    sort_order
             FROM costumes ORDER BY id",
        )
        .map_err(|e| e.to_string())?;
    let rows = stmt
        .query_map([], |r| {
            Ok(Costume {
                id: r.get(0)?,
                brand_id: r.get(1)?,
                name: r.get(2)?,
                name_kana: r.get(3)?,
                unit_id: r.get(4)?,
                idol_id: r.get(5)?,
                description: r.get(6)?,
                source_url: r.get(7)?,
                sort_order: r.get::<_, Option<i64>>(8)?.unwrap_or(0),
            })
        })
        .map_err(|e| e.to_string())?;
    rows.collect::<Result<_, _>>().map_err(|e| e.to_string())
}

/// costume_wears をロードする。
///
/// 衣装・公演は必須なので、どちらかが引けない孤児行は読み飛ばす。
/// **曲とアイドルは「分からない」が正規の状態**なので、NULL はそのまま None にする。
/// ただし id が入っているのに引けない (= 消えた曲を指している) 行は、
/// 「全員・公演どまり」に化けてしまうと嘘になるので落とす。
fn load_costume_wears(
    conn: &Connection,
    costume_index_by_id: &HashMap<String, u32>,
    show_index_by_id: &HashMap<String, u32>,
    setlist_item_index_by_id: &HashMap<String, u32>,
    idol_index_by_id: &HashMap<String, u32>,
) -> Result<Vec<CostumeWear>, String> {
    if !table_exists(conn, "costume_wears")? {
        return Ok(Vec::new());
    }
    let mut stmt = conn
        .prepare(
            "SELECT id, costume_id, show_id, setlist_item_id, idol_id, sort_order
             FROM costume_wears ORDER BY id",
        )
        .map_err(|e| e.to_string())?;
    let rows = stmt
        .query_map([], |r| {
            Ok((
                r.get::<_, String>(0)?,
                r.get::<_, String>(1)?,
                r.get::<_, String>(2)?,
                r.get::<_, Option<String>>(3)?,
                r.get::<_, Option<String>>(4)?,
                r.get::<_, Option<i64>>(5)?.unwrap_or(0),
            ))
        })
        .map_err(|e| e.to_string())?;
    let mut wears = Vec::new();
    for row in rows {
        let (id, costume_id, show_id, item_id, idol_id, sort_order) =
            row.map_err(|e| e.to_string())?;
        let (Some(&costume), Some(&show)) =
            (costume_index_by_id.get(&costume_id), show_index_by_id.get(&show_id))
        else {
            continue;
        };
        let setlist_item = match &item_id {
            Some(k) => match setlist_item_index_by_id.get(k) {
                Some(&i) => Some(i),
                None => continue,
            },
            None => None,
        };
        let idol = match &idol_id {
            Some(k) => match idol_index_by_id.get(k) {
                Some(&i) => Some(i),
                None => continue,
            },
            None => None,
        };
        wears.push(CostumeWear { id, costume, show, setlist_item, idol, sort_order });
    }
    Ok(wears)
}

fn load_staff(conn: &Connection) -> Result<Vec<Staff>, String> {
    let mut stmt = conn
        .prepare(
            "SELECT id, brand_id, name, name_kana, name_romaji, role, birthday, sort_order
             FROM staff ORDER BY id",
        )
        .map_err(|e| e.to_string())?;
    let rows = stmt
        .query_map([], |r| {
            Ok(Staff {
                id: r.get(0)?,
                brand_id: r.get(1)?,
                name: r.get(2)?,
                name_kana: r.get(3)?,
                name_romaji: r.get(4)?,
                role: r.get(5)?,
                birthday: r.get(6)?,
                sort_order: r.get::<_, Option<i64>>(7)?.unwrap_or(0),
            })
        })
        .map_err(|e| e.to_string())?;
    rows.collect::<Result<_, _>>().map_err(|e| e.to_string())
}

fn load_anniversaries(conn: &Connection) -> Result<Vec<Anniversary>, String> {
    let mut stmt = conn
        .prepare("SELECT id, brand_id, label, date, kind, sort_order FROM anniversaries ORDER BY id")
        .map_err(|e| e.to_string())?;
    let rows = stmt
        .query_map([], |r| {
            Ok(Anniversary {
                id: r.get(0)?,
                brand_id: r.get(1)?,
                label: r.get(2)?,
                date: r.get(3)?,
                kind: r.get(4)?,
                sort_order: r.get::<_, Option<i64>>(5)?.unwrap_or(0),
            })
        })
        .map_err(|e| e.to_string())?;
    rows.collect::<Result<_, _>>().map_err(|e| e.to_string())
}

/// idol_voice_actors をロードする。親 idol が存在しない FK 孤児は読み飛ばす。
///
/// ⚠️ このテーブルは iOS (GRDB) にしか無い。Android の Room はエンティティを持たず、
/// SeedImporter が「Room と seed の両方にあるテーブル」しか取り込まないため実機に存在しない。
/// 無ければ空で継続する (ここで失敗させるとスナップショット全体がロード不能になる)。
/// Android に載せれば CV 名検索もコアへ寄せられる。
fn load_voice_actors(
    conn: &Connection,
    idol_index_by_id: &HashMap<String, u32>,
) -> Result<Vec<IdolVoiceActor>, String> {
    if !table_exists(conn, "idol_voice_actors")? {
        return Ok(Vec::new());
    }
    let mut stmt = conn
        .prepare("SELECT id, idol_id, name, valid_from, valid_to FROM idol_voice_actors ORDER BY id")
        .map_err(|e| e.to_string())?;
    let rows = stmt
        .query_map([], |r| {
            Ok((
                r.get::<_, String>(0)?,
                r.get::<_, String>(1)?,
                r.get::<_, String>(2)?,
                r.get::<_, Option<String>>(3)?,
                r.get::<_, Option<String>>(4)?,
            ))
        })
        .map_err(|e| e.to_string())?;
    let mut actors = Vec::new();
    for row in rows {
        let (id, idol_id, name, valid_from, valid_to) = row.map_err(|e| e.to_string())?;
        let Some(&idol) = idol_index_by_id.get(&idol_id) else { continue };
        actors.push(IdolVoiceActor { id, idol, name, valid_from, valid_to });
    }
    Ok(actors)
}

/// event_releases をロードする。Documents 専用表なので、表が無い DB (Bundle) では空を返す。
/// 親 event が孤児の行は読み飛ばす。show_id は孤児でも行自体は残す (イベント全体 BOX と
/// 同じ「公演不明」扱いに落とす方が、円盤ごと消すより被害が小さい)。
fn load_event_releases(
    conn: &Connection,
    event_index_by_id: &HashMap<String, u32>,
    show_index_by_id: &HashMap<String, u32>,
) -> Result<Vec<EventRelease>, String> {
    if !table_exists(conn, "event_releases")? {
        return Ok(Vec::new());
    }
    let mut stmt = conn
        .prepare(
            "SELECT id, event_id, show_id, product_type, title, catalog_number, release_date,
                    jacket_url, purchase_url, sort_order
             FROM event_releases ORDER BY id",
        )
        .map_err(|e| e.to_string())?;
    let rows = stmt
        .query_map([], |r| {
            Ok((
                r.get::<_, String>(0)?,
                r.get::<_, String>(1)?,
                r.get::<_, Option<String>>(2)?,
                r.get::<_, String>(3)?,
                r.get::<_, String>(4)?,
                r.get::<_, Option<String>>(5)?,
                r.get::<_, Option<String>>(6)?,
                r.get::<_, Option<String>>(7)?,
                r.get::<_, Option<String>>(8)?,
                r.get::<_, Option<i64>>(9)?,
            ))
        })
        .map_err(|e| e.to_string())?;
    let mut releases = Vec::new();
    for row in rows {
        let (id, event_id, show_id, product_type, title, catalog_number, release_date, jacket_url, purchase_url, sort_order) =
            row.map_err(|e| e.to_string())?;
        let Some(&event) = event_index_by_id.get(&event_id) else { continue };
        let show = show_id.as_ref().and_then(|sid| show_index_by_id.get(sid)).copied();
        releases.push(EventRelease {
            id,
            event,
            show,
            product_type,
            title,
            catalog_number,
            release_date,
            jacket_url,
            purchase_url,
            sort_order: sort_order.unwrap_or(0),
        });
    }
    Ok(releases)
}

/// ticket_sales をロードする。
///
/// 表が無い DB (この移行より前の Documents DB。Android は Room の移行でしか表を作らない)
/// では空を返す。宙に浮いた event_id (FK 孤児) と、知らない kind の行はどちらも落とす
/// (件数だけログしたいところだが、ローダは Result<Vec<_>, String> しか返せないので、
/// 呼び出し側 (SnapshotStats 等) が要れば別途足す)。`show_ids` は CSV の生 id のまま持つ
/// (show への添字解決はしない。理由は snapshot.rs の TicketSaleRow doc)。
fn load_ticket_sales(
    conn: &Connection,
    event_index_by_id: &HashMap<String, u32>,
) -> Result<Vec<TicketSaleRow>, String> {
    if !table_exists(conn, "ticket_sales")? {
        return Ok(Vec::new());
    }
    let mut stmt = conn
        .prepare(
            "SELECT id, event_id, show_ids, kind, name, starts_at, ends_at, result_at,
                    url, note, source_url, sort_order
             FROM ticket_sales ORDER BY id",
        )
        .map_err(|e| e.to_string())?;
    type Row = (
        String,
        String,
        Option<String>,
        String,
        String,
        Option<String>,
        Option<String>,
        Option<String>,
        Option<String>,
        Option<String>,
        Option<String>,
        Option<i64>,
    );
    let rows: Vec<Row> = stmt
        .query_map([], |r| {
            Ok((
                r.get(0)?,
                r.get(1)?,
                r.get(2)?,
                r.get(3)?,
                r.get(4)?,
                r.get(5)?,
                r.get(6)?,
                r.get(7)?,
                r.get(8)?,
                r.get(9)?,
                r.get(10)?,
                r.get(11)?,
            ))
        })
        .map_err(|e| e.to_string())?
        .collect::<Result<_, _>>()
        .map_err(|e| e.to_string())?;
    let mut sales = Vec::new();
    for (id, event_id, show_ids_raw, kind_raw, name, starts_at, ends_at, result_at, url, note, source_url, sort_order) in rows {
        let Some(&event) = event_index_by_id.get(&event_id) else { continue };
        let Some(kind) = ticket_sale_kind_from_raw(&kind_raw) else { continue };
        // 対象公演の生 id は宙に浮いていても捨てない (公演の増減より受付の対象範囲を
        // 保つ方を優先する。表示側 (show_labels) は解決できなかった id を無視するだけ)。
        let show_ids: Vec<String> = crate::domain::snapshot::split_csv(show_ids_raw.as_deref())
            .map(str::to_string)
            .collect();
        sales.push(TicketSaleRow {
            id,
            event,
            show_ids,
            kind,
            name,
            starts_at,
            ends_at,
            result_at,
            url,
            note,
            source_url: source_url.unwrap_or_default(),
            sort_order: sort_order.unwrap_or(0),
        });
    }
    Ok(sales)
}

/// 配信のアーカイブ期間 (`show_tickets` の期間の入った行だけ)。表や列が無い DB
/// (期間の列を足す前の端末 DB) では空を返す。宙に浮いた show_id の行は捨てる。
/// song_streams (曲がサブスク・ストアにあるか) をロードする。表が無い DB (この移行より前の
/// Documents DB) では空。宙に浮いた song_id の行は落とす。
fn load_song_streams(
    conn: &Connection,
    song_index_by_id: &HashMap<String, u32>,
) -> Result<Vec<SongStreamRow>, String> {
    if !table_exists(conn, "song_streams")? {
        return Ok(Vec::new());
    }
    let mut stmt = conn
        .prepare(
            "SELECT song_id, service, service_id, available, checked_at
             FROM song_streams ORDER BY song_id, service",
        )
        .map_err(|e| e.to_string())?;
    let rows = stmt
        .query_map([], |r| {
            Ok((
                r.get::<_, String>(0)?,
                r.get::<_, String>(1)?,
                r.get::<_, Option<String>>(2)?,
                r.get::<_, Option<i64>>(3)?,
                r.get::<_, Option<String>>(4)?,
            ))
        })
        .map_err(|e| e.to_string())?
        .collect::<Result<Vec<_>, _>>()
        .map_err(|e| e.to_string())?;
    Ok(rows
        .into_iter()
        .filter_map(|(song_id, service, service_id, available, checked_at)| {
            let &song = song_index_by_id.get(&song_id)?;
            Some(SongStreamRow {
                song,
                service,
                service_id: service_id.filter(|v| !v.is_empty()),
                available: available.unwrap_or(0) != 0,
                checked_at: checked_at.unwrap_or_default(),
            })
        })
        .collect())
}

/// song_facets (曲の項目) をロードする。表が無い DB (この移行より前の Documents DB・古い同梱 DB) では空。
/// 宙に浮いた song_id の行は落とす。
fn load_song_facets(
    conn: &Connection,
    song_index_by_id: &HashMap<String, u32>,
) -> Result<Vec<SongFacetRow>, String> {
    if !table_exists(conn, "song_facets")? {
        return Ok(Vec::new());
    }
    let mut stmt = conn
        .prepare(
            "SELECT id, song_id, facet, value, date, origin, source_url, source_note, sort_order
             FROM song_facets ORDER BY song_id, facet, sort_order, id",
        )
        .map_err(|e| e.to_string())?;
    let rows = stmt
        .query_map([], |r| {
            Ok((
                r.get::<_, String>(1)?,
                SongFacetRow {
                    id: r.get(0)?,
                    song: 0, // 下で song_id から引く
                    facet: r.get(2)?,
                    value: r.get(3)?,
                    date: r.get::<_, Option<String>>(4)?.filter(|d| !d.is_empty()),
                    origin: r.get::<_, Option<String>>(5)?.unwrap_or_else(|| "official".into()),
                    source_url: r.get(6)?,
                    source_note: r.get(7)?,
                    sort_order: r.get::<_, Option<i64>>(8)?.unwrap_or(0),
                },
            ))
        })
        .map_err(|e| e.to_string())?
        .collect::<Result<Vec<_>, _>>()
        .map_err(|e| e.to_string())?;
    Ok(rows
        .into_iter()
        .filter_map(|(song_id, row)| {
            let &song = song_index_by_id.get(&song_id)?;
            Some(SongFacetRow { song, ..row })
        })
        .collect())
}

fn load_show_archives(
    conn: &Connection,
    show_index_by_id: &HashMap<String, u32>,
) -> Result<Vec<ShowArchiveRow>, String> {
    if !table_exists(conn, "show_tickets")? {
        return Ok(Vec::new());
    }
    let cols = table_columns(conn, "show_tickets")?;
    if !cols.contains("archive_starts_at") || !cols.contains("archive_ends_at") {
        return Ok(Vec::new());
    }
    let mut stmt = conn
        .prepare(
            "SELECT id, show_id, archive_starts_at, archive_ends_at FROM show_tickets
             WHERE COALESCE(archive_starts_at, '') <> '' OR COALESCE(archive_ends_at, '') <> ''
             ORDER BY show_id, id",
        )
        .map_err(|e| e.to_string())?;
    let rows: Vec<(String, String, Option<String>, Option<String>)> = stmt
        .query_map([], |r| Ok((r.get(0)?, r.get(1)?, r.get(2)?, r.get(3)?)))
        .map_err(|e| e.to_string())?
        .collect::<Result<_, _>>()
        .map_err(|e| e.to_string())?;
    let non_empty = |v: Option<String>| v.filter(|s| !s.trim().is_empty());
    Ok(rows
        .into_iter()
        .filter_map(|(ticket_id, show_id, starts, ends)| {
            let &show = show_index_by_id.get(&show_id)?;
            Some(ShowArchiveRow {
                ticket_id,
                show,
                archive_starts_at: non_empty(starts),
                archive_ends_at: non_empty(ends),
            })
        })
        .collect())
}

/// meta 表 (key → value)。value NULL の行は載せない (getValue の観測結果は行なしと同じ)。
fn load_meta(conn: &Connection) -> Result<BTreeMap<String, String>, String> {
    let mut stmt = conn.prepare("SELECT key, value FROM meta ORDER BY key").map_err(|e| e.to_string())?;
    let rows = stmt
        .query_map([], |r| Ok((r.get::<_, String>(0)?, r.get::<_, Option<String>>(1)?)))
        .map_err(|e| e.to_string())?;
    let mut meta = BTreeMap::new();
    for row in rows {
        let (key, value) = row.map_err(|e| e.to_string())?;
        if let Some(value) = value {
            meta.insert(key, value);
        }
    }
    Ok(meta)
}

/// song_artists の生行 (song_id, idol_id, role)。
fn load_song_artists(conn: &Connection) -> Result<Vec<(String, String, Option<String>)>, String> {
    let mut stmt = conn
        .prepare("SELECT song_id, idol_id, role FROM song_artists ORDER BY song_id, idol_id, role")
        .map_err(|e| e.to_string())?;
    let rows = stmt
        .query_map([], |r| {
            Ok((r.get::<_, String>(0)?, r.get::<_, String>(1)?, r.get::<_, Option<String>>(2)?))
        })
        .map_err(|e| e.to_string())?;
    rows.collect::<Result<_, _>>().map_err(|e| e.to_string())
}

/// setlist_performers の生行 (setlist_item_id, idol_id)。
fn load_setlist_performers(conn: &Connection) -> Result<Vec<(String, String)>, String> {
    let mut stmt = conn
        .prepare("SELECT setlist_item_id, idol_id FROM setlist_performers ORDER BY setlist_item_id, idol_id")
        .map_err(|e| e.to_string())?;
    let rows = stmt
        .query_map([], |r| Ok((r.get::<_, String>(0)?, r.get::<_, String>(1)?)))
        .map_err(|e| e.to_string())?;
    rows.collect::<Result<_, _>>().map_err(|e| e.to_string())
}

/// show_cast の生行 (show_id, idol_id, cast_role)。
fn load_show_cast(conn: &Connection) -> Result<Vec<(String, String, Option<String>)>, String> {
    let mut stmt = conn
        .prepare("SELECT show_id, idol_id, cast_role FROM show_cast ORDER BY show_id, idol_id")
        .map_err(|e| e.to_string())?;
    let rows = stmt
        .query_map([], |r| {
            Ok((r.get::<_, String>(0)?, r.get::<_, String>(1)?, r.get::<_, Option<String>>(2)?))
        })
        .map_err(|e| e.to_string())?;
    rows.collect::<Result<_, _>>().map_err(|e| e.to_string())
}

/// show_cast_performers の生行 (show_id, idol_id, performer_name)。
///
/// 後から足した表なので、まだ作っていない DB (古い Documents DB・古い同梱) では空で続ける。
fn load_show_cast_performers(conn: &Connection) -> Result<Vec<(String, String, String)>, String> {
    if !table_exists(conn, "show_cast_performers")? {
        return Ok(Vec::new());
    }
    let mut stmt = conn
        .prepare(
            "SELECT show_id, idol_id, performer_name FROM show_cast_performers ORDER BY show_id, idol_id",
        )
        .map_err(|e| e.to_string())?;
    let rows = stmt
        .query_map([], |r| {
            Ok((r.get::<_, String>(0)?, r.get::<_, String>(1)?, r.get::<_, String>(2)?))
        })
        .map_err(|e| e.to_string())?;
    rows.collect::<Result<_, _>>().map_err(|e| e.to_string())
}

/// unit_members の生行 (unit_id, idol_id)。
fn load_unit_members(conn: &Connection) -> Result<Vec<(String, String)>, String> {
    let mut stmt = conn
        .prepare("SELECT unit_id, idol_id FROM unit_members ORDER BY unit_id, idol_id")
        .map_err(|e| e.to_string())?;
    let rows = stmt
        .query_map([], |r| Ok((r.get::<_, String>(0)?, r.get::<_, String>(1)?)))
        .map_err(|e| e.to_string())?;
    rows.collect::<Result<_, _>>().map_err(|e| e.to_string())
}

/// unit_members.color の入った行 (unit_id, idol_id, color)。
/// 列は後から足したので、列の無い古い DB では空。
fn load_unit_member_colors(conn: &Connection) -> Result<Vec<(String, String, String)>, String> {
    if !table_columns(conn, "unit_members")?.contains("color") {
        return Ok(Vec::new());
    }
    let mut stmt = conn
        .prepare(
            "SELECT unit_id, idol_id, color FROM unit_members \
             WHERE color IS NOT NULL AND color <> '' ORDER BY unit_id, idol_id",
        )
        .map_err(|e| e.to_string())?;
    let rows = stmt
        .query_map([], |r| Ok((r.get::<_, String>(0)?, r.get::<_, String>(1)?, r.get::<_, String>(2)?)))
        .map_err(|e| e.to_string())?;
    rows.collect::<Result<_, _>>().map_err(|e| e.to_string())
}

/// idol_brands の生行 (idol_id, brand_id, is_primary)。
fn load_idol_brands(conn: &Connection) -> Result<Vec<(String, String, Option<i64>)>, String> {
    let mut stmt = conn
        .prepare("SELECT idol_id, brand_id, is_primary FROM idol_brands ORDER BY idol_id, brand_id")
        .map_err(|e| e.to_string())?;
    let rows = stmt
        .query_map([], |r| {
            Ok((r.get::<_, String>(0)?, r.get::<_, String>(1)?, r.get::<_, Option<i64>>(2)?))
        })
        .map_err(|e| e.to_string())?;
    rows.collect::<Result<_, _>>().map_err(|e| e.to_string())
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::test_support::{bundle_conn, bundle_path, bundle_snapshot};

    #[test]
    fn loads_bundle_db_with_consistent_indexes() {
        let s = bundle_snapshot();
        assert!(s.songs.len() >= 3000, "songs={}", s.songs.len());
        assert!(s.idols.len() >= 300, "idols={}", s.idols.len());
        assert!(s.events.len() >= 500, "events={}", s.events.len());
        assert!(s.shows.len() >= 1000, "shows={}", s.shows.len());
        assert!(s.setlist_items.len() >= 10000, "items={}", s.setlist_items.len());
        assert!(s.units.len() >= 1000, "units={}", s.units.len());
        assert!(s.brands.len() >= 5, "brands={}", s.brands.len());
        assert!(s.venues.len() >= 100, "venues={}", s.venues.len());
        // 「◯◯_by_△△」は△△側と同じ長さ (添字リンクの前提)。
        assert_eq!(s.songs.len(), s.artists_by_song.len());
        assert_eq!(s.songs.len(), s.performance_counts.len());
        assert_eq!(s.songs.len(), s.setlist_items_by_song.len());
        assert_eq!(s.songs.len(), s.variants_by_song.len());
        assert_eq!(s.idols.len(), s.songs_by_idol.len());
        assert_eq!(s.idols.len(), s.performed_items_by_idol.len());
        assert_eq!(s.idols.len(), s.cast_shows_by_idol.len());
        assert_eq!(s.idols.len(), s.units_by_idol.len());
        assert_eq!(s.idols.len(), s.brands_by_idol.len());
        assert_eq!(s.idols.len(), s.voice_actors_by_idol.len());
        assert_eq!(s.events.len(), s.shows_by_event.len());
        assert_eq!(s.events.len(), s.releases_by_event.len());
        assert_eq!(s.shows.len(), s.setlist_items_by_show.len());
        assert_eq!(s.shows.len(), s.cast_by_show.len());
        assert_eq!(s.setlist_items.len(), s.performers_by_item.len());
        assert_eq!(s.units.len(), s.members_by_unit.len());
        assert_eq!(s.units.len(), s.songs_by_unit.len());
        assert_eq!(s.brands.len(), s.idols_by_brand.len());
        assert_eq!(s.venues.len(), s.names_by_venue.len());
        assert_eq!(s.venues.len(), s.halls_by_venue.len());
        // 全体並びは全件をちょうど 1 回ずつ含む
        assert_eq!(s.brand_order.len(), s.brands.len());
        assert_eq!(s.idol_order.len(), s.idols.len());
        assert_eq!(s.unit_order.len(), s.units.len());
        assert_eq!(s.venue_order.len(), s.venues.len());
        assert_eq!(s.anniversary_order.len(), s.anniversaries.len());
        assert_eq!(s.shows_in_date_order.len(), s.shows.len());
        assert_eq!(s.events_by_name_order.len(), s.events.len());
        // 索引の往復整合
        for (i, song) in s.songs.iter().enumerate().step_by(97) {
            assert_eq!(s.song_index_by_id[&song.id] as usize, i);
        }
        for (i, show) in s.shows.iter().enumerate().step_by(53) {
            assert_eq!(s.show_index_by_id[&show.id] as usize, i);
        }
        for (i, ev) in s.events.iter().enumerate().step_by(31) {
            assert_eq!(s.event_index_by_id[&ev.id] as usize, i);
        }
        for (i, unit) in s.units.iter().enumerate().step_by(41) {
            assert_eq!(s.unit_index_by_id[&unit.id] as usize, i);
        }
        for (i, brand) in s.brands.iter().enumerate() {
            assert_eq!(s.brand_index_by_id[&brand.id] as usize, i);
        }
        for (i, venue) in s.venues.iter().enumerate().step_by(13) {
            assert_eq!(s.venue_index_by_id[&venue.id] as usize, i);
        }
    }

    #[test]
    fn row_counts_match_sql_after_orphan_policy() {
        // Bundle DB は FK 整合済みのはずなので、孤児読み飛ばし後も SQL の COUNT と一致する。
        // ずれたら「Bundle に孤児が混入した」ことを意味する (審査 reject 事故の再来を検知)。
        let s = bundle_snapshot();
        let c = bundle_conn();
        let count = |sql: &str| -> usize {
            c.query_row(sql, [], |r| r.get::<_, i64>(0)).unwrap() as usize
        };
        assert_eq!(s.events.len(), count("SELECT COUNT(*) FROM events"));
        assert_eq!(s.shows.len(), count("SELECT COUNT(*) FROM shows"));
        assert_eq!(s.setlist_items.len(), count("SELECT COUNT(*) FROM setlist_items"));
        assert_eq!(s.units.len(), count("SELECT COUNT(*) FROM units"));
        assert_eq!(s.brands.len(), {
            // 「アイマス他」は brands に行が無く、使う曲があれば 1 つ増える。
            count("SELECT (SELECT COUNT(*) FROM brands) + EXISTS (SELECT 1 FROM songs WHERE brand_id = 'imas')")
        });
        assert_eq!(s.venues.len(), count("SELECT COUNT(*) FROM venues"));
        assert_eq!(s.venue_names.len(), count("SELECT COUNT(*) FROM venue_names"));
        assert_eq!(s.venue_halls.len(), count("SELECT COUNT(*) FROM venue_halls"));
        assert_eq!(s.staff.len(), count("SELECT COUNT(*) FROM staff"));
        assert_eq!(s.anniversaries.len(), count("SELECT COUNT(*) FROM anniversaries"));
        assert_eq!(s.idol_voice_actors.len(), count("SELECT COUNT(*) FROM idol_voice_actors"));
        assert_eq!(s.meta.len(), count("SELECT COUNT(*) FROM meta WHERE value IS NOT NULL"));
        let performer_links: usize = s.performers_by_item.iter().map(Vec::len).sum();
        assert_eq!(performer_links, count("SELECT COUNT(*) FROM setlist_performers"));
        let cast_links: usize = s.cast_by_show.iter().map(Vec::len).sum();
        assert_eq!(cast_links, count("SELECT COUNT(*) FROM show_cast"));
        let member_links: usize = s.members_by_unit.iter().map(Vec::len).sum();
        assert_eq!(member_links, count("SELECT COUNT(*) FROM unit_members"));
        let brand_links: usize = s.idols_by_brand.iter().map(Vec::len).sum();
        assert_eq!(
            brand_links,
            count(
                "SELECT COUNT(*) FROM idol_brands WHERE is_primary = 1 OR brand_id != 'other'
                    OR NOT EXISTS (SELECT 1 FROM songs WHERE brand_id = 'imas')"
            )
        );
        let brand_links_rev: usize = s.brands_by_idol.iter().map(Vec::len).sum();
        assert_eq!(brand_links, brand_links_rev);
        // event_releases は Documents 専用表 → Bundle には無く空でロードされる
        assert!(s.event_releases.is_empty());
        assert!(s.releases_by_event.iter().all(Vec::is_empty));
    }

    #[test]
    fn performance_counts_match_sql_group_by() {
        // 披露回数は SQL 時代 (COUNT(*) GROUP BY song_id) と同じ値になること。
        // 上映会 (誰も歌わない公演) の行は披露に数えない。
        let s = bundle_snapshot();
        let c = bundle_conn();
        let mut stmt =
            c.prepare(
            "SELECT si.song_id, COUNT(*) FROM setlist_items si JOIN shows sh ON sh.id = si.show_id
             WHERE COALESCE(sh.performer_type, '') <> 'screening'
                   AND COALESCE(sh.venue_mode, '') <> 'online'
                   AND COALESCE(TRIM(si.kind), '') = '' GROUP BY si.song_id",
        )
        .unwrap();
        let rows: Vec<(String, i64)> = stmt
            .query_map([], |r| Ok((r.get(0)?, r.get(1)?)))
            .unwrap()
            .collect::<Result<_, _>>()
            .unwrap();
        assert!(!rows.is_empty());
        for (song_id, cnt) in rows {
            let si = s.song_index_by_id[&song_id] as usize;
            assert_eq!(s.performance_counts[si] as i64, cnt, "song={song_id}");
            assert_eq!(s.setlist_items_by_song[si].len() as i64, cnt);
        }
    }

    #[test]
    fn shows_by_event_are_sorted_by_date_then_sort_order() {
        let s = bundle_snapshot();
        for list in &s.shows_by_event {
            let keys: Vec<(&String, i64)> = list
                .iter()
                .map(|&i| (&s.shows[i as usize].date, s.shows[i as usize].sort_order))
                .collect();
            assert!(keys.windows(2).all(|w| w[0] <= w[1]));
            // event 添字リンクが自分に戻ること
            if let Some(&first) = list.first() {
                let ev = s.shows[first as usize].event as usize;
                assert!(s.shows_by_event[ev].contains(&first));
            }
        }
    }

    #[test]
    fn performance_history_matches_sql_order_and_fields() {
        // 披露履歴 (fetchSongPerformanceHistory 相当) を最多披露曲で SQL と突き合わせる。
        // SQL は date DESC のみで同日内が未規定なので、集合一致 + 日付の降順単調性で見る。
        let s = bundle_snapshot();
        let (top_song, _) = s
            .performance_counts
            .iter()
            .enumerate()
            .max_by_key(|(_, &c)| c)
            .unwrap();
        let items = &s.setlist_items_by_song[top_song];
        assert!(items.len() >= 10, "最多披露曲の披露数={}", items.len());

        let dates: Vec<&String> =
            items.iter().map(|&i| &s.shows[s.setlist_items[i as usize].show as usize].date).collect();
        assert!(dates.windows(2).all(|w| w[0] >= w[1]), "date DESC が崩れている");

        let c = bundle_conn();
        let mut stmt = c
            .prepare(
                "SELECT si.id FROM setlist_items si
                 JOIN shows sh ON si.show_id = sh.id
                 JOIN events e ON sh.event_id = e.id
                 WHERE si.song_id = ? AND COALESCE(sh.performer_type, '') <> 'screening'
                   AND COALESCE(sh.venue_mode, '') <> 'online'
                 ORDER BY sh.date DESC",
            )
            .unwrap();
        let sql_ids: Vec<String> = stmt
            .query_map([&s.songs[top_song].id], |r| r.get(0))
            .unwrap()
            .collect::<Result<_, _>>()
            .unwrap();
        let snap_ids: std::collections::HashSet<&str> =
            items.iter().map(|&i| s.setlist_items[i as usize].id.as_str()).collect();
        assert_eq!(sql_ids.len(), snap_ids.len());
        assert!(sql_ids.iter().all(|id| snap_ids.contains(id.as_str())));
    }

    #[test]
    fn performers_resolve_singers_like_sql() {
        // setlist_performers の歌い手解決を、適当な披露 1 件で SQL と突き合わせる。
        let s = bundle_snapshot();
        let ti = s
            .performers_by_item
            .iter()
            .position(|l| l.len() >= 2)
            .expect("複数人歌唱の披露がある");
        let item = &s.setlist_items[ti];
        let c = bundle_conn();
        let mut stmt = c
            .prepare(
                "SELECT sp.idol_id FROM setlist_performers sp
                 WHERE sp.setlist_item_id = ?",
            )
            .unwrap();
        let sql_ids: std::collections::HashSet<String> = stmt
            .query_map([&item.id], |r| r.get(0))
            .unwrap()
            .collect::<Result<_, _>>()
            .unwrap();
        let snap_ids: std::collections::HashSet<String> = s.performers_by_item[ti]
            .iter()
            .map(|&i| s.idols[i as usize].id.clone())
            .collect();
        assert_eq!(sql_ids, snap_ids);
        // 並びは sort_order 昇順
        let orders: Vec<i64> = s.performers_by_item[ti]
            .iter()
            .map(|&i| s.idols[i as usize].sort_order.unwrap_or(i64::MAX))
            .collect();
        assert!(orders.windows(2).all(|w| w[0] <= w[1]));
    }

    #[test]
    fn songs_by_idol_are_release_date_desc_with_roles() {
        let s = bundle_snapshot();
        let total_links: usize = s.songs_by_idol.iter().map(Vec::len).sum();
        // performer (ライブ歌唱歴) はセトリから組む。bundle_conn の song_artists は同じ形の一時ビュー。
        let sql_links: usize = bundle_conn()
            .query_row("SELECT COUNT(*) FROM song_artists", [], |r| r.get::<_, i64>(0))
            .unwrap() as usize;
        assert_eq!(total_links, sql_links);
        for links in s.songs_by_idol.iter().step_by(11) {
            // release_date DESC (NULL 末尾)。Option<&String> の逆順比較で検証。
            let dates: Vec<Option<&String>> =
                links.iter().map(|l| s.songs[l.song as usize].release_date.as_ref()).collect();
            assert!(dates.windows(2).all(|w| match (w[0], w[1]) {
                (Some(a), Some(b)) => a >= b,
                (Some(_), None) => true,  // 値あり → NULL の順
                (None, Some(_)) => false, // NULL の後に値が来たら並び崩れ
                (None, None) => true,
            }));
        }
    }

    #[test]
    fn performer_artists_come_from_setlists_not_the_stale_table() {
        // 表の performer 行は古いまま (Crossing! はロコ 1 人だけ) だった。
        // セトリから組むので、披露のある全体曲には大勢が並ぶ。
        let s = bundle_snapshot();
        let names: Vec<&str> = s
            .song_artists("ml_crossing", Some("performer"))
            .iter()
            .map(|i| i.id.as_str())
            .collect();
        assert!(names.len() > 10, "Crossing! のライブ歌唱歴: {names:?}");
        assert!(names.contains(&"ml_春日未来"));
    }

    #[test]
    fn variants_form_families_with_sorted_children() {
        let s = bundle_snapshot();
        let parent = s
            .variants_by_song
            .iter()
            .position(|v| v.len() >= 2)
            .expect("派生曲を複数持つ親がいる (Crossing! のソロ群等)");
        for &child in &s.variants_by_song[parent] {
            assert_eq!(
                s.songs[child as usize].parent_song_id.as_deref(),
                Some(s.songs[parent].id.as_str())
            );
            // 子から根に戻れる (fetchVariantSongs の root 解決)
            assert_eq!(s.variant_root(child) as usize, parent);
        }
        // 子は (title_kana, title) 昇順
        let keys: Vec<(Option<&String>, &String)> = s.variants_by_song[parent]
            .iter()
            .map(|&i| (s.songs[i as usize].title_kana.as_ref(), &s.songs[i as usize].title))
            .collect();
        assert!(keys.windows(2).all(|w| w[0] <= w[1]));
    }

    #[test]
    fn unit_links_resolve_members_and_songs() {
        let s = bundle_snapshot();
        // メンバーのいるユニットと曲のあるユニットがそれぞれ十分いる
        let with_members = s.members_by_unit.iter().filter(|m| !m.is_empty()).count();
        assert!(with_members > 500, "メンバー付きユニット={with_members}");
        // songs.unit_id → songs_by_unit の往復
        for (i, song) in s.songs.iter().enumerate() {
            if let Some(ui) = song.unit_id.as_ref().and_then(|id| s.unit_index_by_id.get(id)) {
                assert!(s.songs_by_unit[*ui as usize].contains(&(i as u32)));
            }
        }
        // units_by_idol は unit.name 昇順
        for list in s.units_by_idol.iter().step_by(13) {
            let names: Vec<&String> = list.iter().map(|&i| &s.units[i as usize].name).collect();
            assert!(names.windows(2).all(|w| w[0] <= w[1]));
        }
        // songs.unit_version_id は SQL の値のまま載る (版を持つ曲はまだ少ないので全件で比べる)
        let conn = bundle_conn();
        let mut stmt =
            conn.prepare("SELECT id, unit_version_id FROM songs WHERE unit_version_id IS NOT NULL").unwrap();
        let versioned: Vec<(String, String)> =
            stmt.query_map([], |r| Ok((r.get(0)?, r.get(1)?))).unwrap().map(Result::unwrap).collect();
        assert!(!versioned.is_empty(), "版を持つ曲が無いと、この照合が空振りする");
        for (id, version) in &versioned {
            let song = &s.songs[s.song_index_by_id[id] as usize];
            assert_eq!(song.unit_version_id.as_deref(), Some(version.as_str()), "{id}");
        }
        assert_eq!(s.songs.iter().filter(|x| x.unit_version_id.is_some()).count(), versioned.len());
    }

    #[test]
    fn idols_by_brand_match_sql_membership_query() {
        // fetchIdols(brandId:) 相当:
        //   SELECT DISTINCT i.* FROM idols i JOIN idol_brands ib ON i.id = ib.idol_id
        //   WHERE ib.brand_id = ? AND i.is_external = 0 ORDER BY i.sort_order
        // を全ブランドで突き合わせる (Bundle は idols.sort_order がユニークなので逐語一致)。
        let s = bundle_snapshot();
        let c = bundle_conn();
        for (bi, brand) in s.brands.iter().enumerate() {
            let mut stmt = c
                .prepare(
                    "SELECT DISTINCT i.id FROM idols i
                     JOIN idol_brands ib ON i.id = ib.idol_id
                     WHERE ib.brand_id = ? AND i.is_external = 0
                       -- 「Other」を分けたあとは、主ブランドがほかにある人の other を使わない (snapshot_build)。
                       AND (ib.is_primary = 1 OR ib.brand_id != 'other'
                            OR NOT EXISTS (SELECT 1 FROM songs WHERE brand_id = 'imas'))
                     ORDER BY i.sort_order",
                )
                .unwrap();
            let sql_ids: Vec<String> = stmt
                .query_map([&brand.id], |r| r.get(0))
                .unwrap()
                .collect::<Result<_, _>>()
                .unwrap();
            let snap_ids: Vec<&str> = s.idols_by_brand[bi]
                .iter()
                .filter(|l| !s.idols[l.idol as usize].is_external)
                .map(|l| s.idols[l.idol as usize].id.as_str())
                .collect();
            assert_eq!(sql_ids, snap_ids, "brand={}", brand.id);
        }
        // 逆引きの往復: brands_by_idol に載る brand の idols_by_brand に自分がいる
        for (ii, links) in s.brands_by_idol.iter().enumerate().step_by(7) {
            for l in links {
                assert!(s.idols_by_brand[l.brand as usize]
                    .iter()
                    .any(|m| m.idol as usize == ii && m.is_primary == l.is_primary));
            }
        }
    }

    #[test]
    fn voice_actor_resolution_matches_sql() {
        // fetchCurrentVoiceActor / fetchVoiceActorHistory / fetchIdolsByVoiceActor の3クエリを
        // 全アイドル・全 CV 名で SQL と突き合わせる。
        let s = bundle_snapshot();
        let c = bundle_conn();
        for (ii, idol) in s.idols.iter().enumerate() {
            // 現任: WHERE valid_to IS NULL ORDER BY IFNULL(valid_from,'') DESC LIMIT 1
            let sql_current: Option<String> = c
                .query_row(
                    "SELECT name FROM idol_voice_actors
                     WHERE idol_id = ? AND valid_to IS NULL
                     ORDER BY IFNULL(valid_from, '') DESC
                     LIMIT 1",
                    [&idol.id],
                    |r| r.get(0),
                )
                .ok();
            assert_eq!(
                s.current_voice_actor(ii as u32).map(|va| va.name.clone()),
                sql_current,
                "idol={}",
                idol.id
            );
            // 履歴: ORDER BY IFNULL(valid_from,'') DESC (同値は未規定 → 集合一致 + 単調性)
            let mut stmt = c
                .prepare(
                    "SELECT id FROM idol_voice_actors WHERE idol_id = ?
                     ORDER BY IFNULL(valid_from, '') DESC",
                )
                .unwrap();
            let sql_ids: Vec<String> = stmt
                .query_map([&idol.id], |r| r.get(0))
                .unwrap()
                .collect::<Result<_, _>>()
                .unwrap();
            let snap: Vec<&IdolVoiceActor> = s.voice_actors_by_idol[ii]
                .iter()
                .map(|&i| &s.idol_voice_actors[i as usize])
                .collect();
            let snap_ids: std::collections::HashSet<&str> =
                snap.iter().map(|va| va.id.as_str()).collect();
            assert_eq!(sql_ids.len(), snap_ids.len());
            assert!(sql_ids.iter().all(|id| snap_ids.contains(id.as_str())));
            let keys: Vec<String> =
                snap.iter().map(|va| va.valid_from.clone().unwrap_or_default()).collect();
            assert!(keys.windows(2).all(|w| w[0] >= w[1]), "valid_from DESC が崩れている");
        }
        // CV 名逆引き (歴代すべて対象・DISTINCT・sort_order 順)
        for (name, idol_indexes) in &s.idols_by_voice_actor_name {
            let mut stmt = c
                .prepare(
                    "SELECT DISTINCT i.id FROM idols i
                     JOIN idol_voice_actors v ON v.idol_id = i.id
                     WHERE v.name = ?
                     ORDER BY i.sort_order",
                )
                .unwrap();
            let sql_ids: Vec<String> = stmt
                .query_map([name], |r| r.get(0))
                .unwrap()
                .collect::<Result<_, _>>()
                .unwrap();
            let snap_ids: Vec<&str> =
                idol_indexes.iter().map(|&i| s.idols[i as usize].id.as_str()).collect();
            assert_eq!(sql_ids, snap_ids, "va={name}");
        }
    }

    #[test]
    fn venue_directory_matches_sql() {
        let s = bundle_snapshot();
        let c = bundle_conn();
        // venue_order: Bundle は sort_order ユニークなので逐語一致
        let mut stmt = c.prepare("SELECT id FROM venues ORDER BY sort_order").unwrap();
        let sql_ids: Vec<String> =
            stmt.query_map([], |r| r.get(0)).unwrap().collect::<Result<_, _>>().unwrap();
        let snap_ids: Vec<&str> =
            s.venue_order.iter().map(|&i| s.venues[i as usize].id.as_str()).collect();
        assert_eq!(sql_ids, snap_ids);
        // names / halls の親リンクが正しく束なっていること
        for (vi, names) in s.names_by_venue.iter().enumerate() {
            for &ni in names {
                assert_eq!(s.venue_names[ni as usize].venue as usize, vi);
            }
        }
        for (vi, halls) in s.halls_by_venue.iter().enumerate() {
            for &hi in halls {
                assert_eq!(s.venue_halls[hi as usize].venue as usize, vi);
            }
        }
        let name_links: usize = s.names_by_venue.iter().map(Vec::len).sum();
        assert_eq!(name_links, s.venue_names.len());
        let hall_links: usize = s.halls_by_venue.iter().map(Vec::len).sum();
        assert_eq!(hall_links, s.venue_halls.len());
    }

    #[test]
    fn shows_by_venue_match_sql() {
        // showsByVenue 相当 (venue_id = ? OR venue = ? / ORDER BY date DESC) を
        // 公演数の多い venue_id で突き合わせる。同日内は SQL 未規定 → 集合一致 + 単調性。
        let s = bundle_snapshot();
        let c = bundle_conn();
        let (vid, list) = s
            .shows_by_venue_id
            .iter()
            .max_by_key(|(_, v)| v.len())
            .expect("venue_id つき公演がある");
        assert!(list.len() >= 5, "最多会場の公演数={}", list.len());
        let mut stmt = c
            .prepare("SELECT id FROM shows WHERE venue_id = ? ORDER BY date DESC")
            .unwrap();
        let sql_ids: Vec<String> =
            stmt.query_map([vid], |r| r.get(0)).unwrap().collect::<Result<_, _>>().unwrap();
        let snap_ids: std::collections::HashSet<&str> =
            list.iter().map(|&i| s.shows[i as usize].id.as_str()).collect();
        assert_eq!(sql_ids.len(), snap_ids.len());
        assert!(sql_ids.iter().all(|id| snap_ids.contains(id.as_str())));
        let dates: Vec<&String> = list.iter().map(|&i| &s.shows[i as usize].date).collect();
        assert!(dates.windows(2).all(|w| w[0] >= w[1]), "date DESC が崩れている");
        // 生文字列マップ: shows.venue を持つ全行が自分のラベルの下に入っている
        for (i, show) in s.shows.iter().enumerate() {
            if let Some(label) = &show.venue {
                assert!(s.shows_by_venue_label[label].contains(&(i as u32)));
            }
        }
    }

    #[test]
    fn shows_in_date_order_supports_calendar_range() {
        // カレンダーの範囲抽出 (WHERE date BETWEEN ? AND ? ORDER BY date, sort_order) が
        // 二分探索 + 部分列で SQL と一致すること。同 (date, sort_order) は未規定 → 集合一致。
        let s = bundle_snapshot();
        let c = bundle_conn();
        let (start, end) = ("2023-01-01", "2023-12-31");
        let lo = s
            .shows_in_date_order
            .partition_point(|&i| s.shows[i as usize].date.as_str() < start);
        let hi = s
            .shows_in_date_order
            .partition_point(|&i| s.shows[i as usize].date.as_str() <= end);
        let range = &s.shows_in_date_order[lo..hi];
        let mut stmt = c
            .prepare("SELECT id FROM shows WHERE date >= ? AND date <= ? ORDER BY date, sort_order")
            .unwrap();
        let sql_ids: Vec<String> = stmt
            .query_map([start, end], |r| r.get(0))
            .unwrap()
            .collect::<Result<_, _>>()
            .unwrap();
        assert!(!sql_ids.is_empty(), "2023 年に公演がない Bundle はおかしい");
        let snap_ids: std::collections::HashSet<&str> =
            range.iter().map(|&i| s.shows[i as usize].id.as_str()).collect();
        assert_eq!(sql_ids.len(), snap_ids.len());
        assert!(sql_ids.iter().all(|id| snap_ids.contains(id.as_str())));
        let keys: Vec<(&String, i64)> = range
            .iter()
            .map(|&i| (&s.shows[i as usize].date, s.shows[i as usize].sort_order))
            .collect();
        assert!(keys.windows(2).all(|w| w[0] <= w[1]));
        // 末尾 = 最新公演 (fetchLatestShow の ORDER BY date DESC LIMIT 1 と同じ date)
        let sql_latest: String = c
            .query_row("SELECT MAX(date) FROM shows", [], |r| r.get(0))
            .unwrap();
        let last = *s.shows_in_date_order.last().unwrap();
        assert_eq!(s.shows[last as usize].date, sql_latest);
    }

    #[test]
    fn anniversaries_and_staff_match_sql() {
        let s = bundle_snapshot();
        let c = bundle_conn();
        // Timeline milestoneBars の ORDER BY date (同日は未規定 → 単調性 + 集合一致)
        let mut stmt = c.prepare("SELECT id FROM anniversaries ORDER BY date").unwrap();
        let sql_ids: Vec<String> =
            stmt.query_map([], |r| r.get(0)).unwrap().collect::<Result<_, _>>().unwrap();
        let snap_ids: std::collections::HashSet<&str> = s
            .anniversary_order
            .iter()
            .map(|&i| s.anniversaries[i as usize].id.as_str())
            .collect();
        assert_eq!(sql_ids.len(), snap_ids.len());
        assert!(sql_ids.iter().all(|id| snap_ids.contains(id.as_str())));
        let dates: Vec<&String> =
            s.anniversary_order.iter().map(|&i| &s.anniversaries[i as usize].date).collect();
        assert!(dates.windows(2).all(|w| w[0] <= w[1]));
        // staff: カレンダーが使う birthday つきの行が SQL と同数
        let sql_staff_bd: usize = c
            .query_row("SELECT COUNT(*) FROM staff WHERE birthday IS NOT NULL", [], |r| {
                r.get::<_, i64>(0)
            })
            .unwrap() as usize;
        let snap_staff_bd = s.staff.iter().filter(|st| st.birthday.is_some()).count();
        assert_eq!(snap_staff_bd, sql_staff_bd);
    }

    #[test]
    fn documents_only_columns_and_tables_load_when_present() {
        // 移行済み Documents DB を模したミニ DB で動的検出の「あれば読む」側を検証する。
        // has_streaming / has_live_viewing / brands.icon_url / event_releases が実値で返ること。
        let dir = std::env::temp_dir();
        let path = dir.join(format!("imas_core_docs_schema_{}.sqlite", std::process::id()));
        let path_str = path.to_str().unwrap().to_string();
        let _ = std::fs::remove_file(&path);
        {
            let c = Connection::open(&path).unwrap();
            c.execute_batch(
                "CREATE TABLE songs (id TEXT PRIMARY KEY, title TEXT NOT NULL, title_kana TEXT,
                     brand_id TEXT, song_type TEXT, release_date TEXT, duration_sec INTEGER,
                     composer TEXT, lyricist TEXT, arranger TEXT, cd_series TEXT, cd_title TEXT,
                     artwork_url TEXT, preview_url TEXT, apple_music_id TEXT,
                     apple_music_album_id TEXT, isrc TEXT, lyrics_url TEXT, parent_song_id TEXT,
                     singer_label TEXT, unit_name TEXT, unit_id TEXT, series_group TEXT,
                     jasrac_code TEXT);
                 CREATE TABLE idols (id TEXT PRIMARY KEY, brand_id TEXT, name TEXT NOT NULL,
                     name_kana TEXT, name_romaji TEXT, color TEXT, sort_order INTEGER,
                     birthday TEXT, blood_type TEXT, height REAL, weight REAL, birth_place TEXT,
                     age INTEGER, bust REAL, waist REAL, hip REAL, constellation TEXT,
                     hobbies TEXT, talents TEXT, description TEXT, gender TEXT, handedness TEXT,
                     family_name TEXT, given_name TEXT, nickname TEXT, debut_date TEXT,
                     attribute TEXT, is_external INTEGER NOT NULL DEFAULT 0, aliases TEXT);
                 CREATE TABLE events (id TEXT PRIMARY KEY, brand_id TEXT, name TEXT NOT NULL,
                     event_type TEXT NOT NULL, is_streaming INTEGER NOT NULL DEFAULT 0,
                     is_solo INTEGER NOT NULL DEFAULT 1, kind TEXT NOT NULL DEFAULT 'live',
                     ticket_deadline TEXT, ticket_lottery_date TEXT, ticket_url TEXT,
                     joint_brand_ids TEXT, ticket_open_date TEXT,
                     has_streaming INTEGER, has_live_viewing INTEGER);
                 CREATE TABLE shows (id TEXT PRIMARY KEY, event_id TEXT NOT NULL,
                     name TEXT NOT NULL, date TEXT NOT NULL, venue TEXT, venue_city TEXT,
                     start_time TEXT, sort_order INTEGER NOT NULL DEFAULT 0, performer_type TEXT,
                     venue_id TEXT, hall TEXT, stream_platform TEXT, venue_mode TEXT,
                     has_streaming INTEGER, has_live_viewing INTEGER);
                 CREATE TABLE setlist_items (id TEXT PRIMARY KEY, show_id TEXT NOT NULL,
                     song_id TEXT NOT NULL, position INTEGER, section TEXT, notes TEXT,
                     unit_name TEXT);
                 CREATE TABLE setlist_performers (setlist_item_id TEXT NOT NULL,
                     idol_id TEXT NOT NULL);
                 CREATE TABLE show_cast (show_id TEXT NOT NULL, idol_id TEXT NOT NULL,
                     cast_role TEXT NOT NULL DEFAULT 'member');
                 CREATE TABLE units (id TEXT PRIMARY KEY, brand_id TEXT NOT NULL,
                     name TEXT NOT NULL, is_permanent INTEGER NOT NULL DEFAULT 1, name_alt TEXT);
                 CREATE TABLE unit_members (unit_id TEXT NOT NULL, idol_id TEXT NOT NULL);
                 CREATE TABLE song_artists (song_id TEXT NOT NULL, idol_id TEXT NOT NULL,
                     role TEXT);
                 CREATE TABLE brands (id TEXT PRIMARY KEY, name TEXT NOT NULL,
                     short_name TEXT NOT NULL, color TEXT, sort_order INTEGER NOT NULL,
                     icon_url TEXT);
                 CREATE TABLE idol_brands (idol_id TEXT NOT NULL, brand_id TEXT NOT NULL,
                     is_primary INTEGER NOT NULL DEFAULT 0);
                 CREATE TABLE venues (id TEXT PRIMARY KEY, name TEXT NOT NULL, name_kana TEXT,
                     prefecture TEXT, city TEXT, aliases TEXT, capacity INTEGER,
                     sort_order INTEGER NOT NULL DEFAULT 0);
                 CREATE TABLE venue_names (id TEXT PRIMARY KEY, venue_id TEXT NOT NULL,
                     name TEXT NOT NULL, valid_from TEXT, valid_to TEXT);
                 CREATE TABLE venue_halls (id TEXT PRIMARY KEY, venue_id TEXT NOT NULL,
                     name TEXT NOT NULL, capacity INTEGER);
                 CREATE TABLE staff (id TEXT PRIMARY KEY, brand_id TEXT NOT NULL,
                     name TEXT NOT NULL, name_kana TEXT, name_romaji TEXT, role TEXT,
                     birthday TEXT, sort_order INTEGER NOT NULL DEFAULT 0);
                 CREATE TABLE anniversaries (id TEXT PRIMARY KEY, brand_id TEXT NOT NULL,
                     label TEXT NOT NULL, date TEXT NOT NULL, kind TEXT NOT NULL,
                     sort_order INTEGER NOT NULL DEFAULT 0);
                 CREATE TABLE idol_voice_actors (id TEXT PRIMARY KEY, idol_id TEXT NOT NULL,
                     name TEXT NOT NULL, valid_from TEXT, valid_to TEXT);
                 CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT);
                 CREATE TABLE event_releases (id TEXT PRIMARY KEY, event_id TEXT NOT NULL,
                     show_id TEXT, product_type TEXT NOT NULL, title TEXT NOT NULL,
                     catalog_number TEXT, release_date TEXT, jacket_url TEXT, purchase_url TEXT,
                     sort_order INTEGER NOT NULL DEFAULT 0);
                 INSERT INTO events (id, name, event_type, has_streaming, has_live_viewing)
                     VALUES ('ev1', 'テストライブ', 'live', 1, 0);
                 INSERT INTO shows (id, event_id, name, date, has_streaming, has_live_viewing)
                     VALUES ('sh1', 'ev1', 'DAY1', '2026-01-01', 0, 1),
                            ('sh2', 'ev1', 'DAY2', '2026-01-02', NULL, NULL);
                 INSERT INTO brands (id, name, short_name, sort_order, icon_url)
                     VALUES ('b1', 'テストブランド', 'TB', 1, 'https://example.com/icon.png');
                 INSERT INTO event_releases (id, event_id, show_id, product_type, title,
                                             release_date, sort_order)
                     VALUES ('er2', 'ev1', NULL, 'dvd_box', 'BOX', NULL, 5),
                            ('er1', 'ev1', 'sh1', 'blu_ray', 'DAY1 BD', '2026-06-01', 1),
                            ('er3', 'ev1', 'ghost_show', 'dvd', '孤児show', '2026-06-01', 0),
                            ('er4', 'ghost_event', 'sh1', 'dvd', '孤児event', NULL, 0);
                 INSERT INTO meta (key, value) VALUES ('data_version', '42'), ('nil_key', NULL);",
            )
            .unwrap();
        }
        let s = load_snapshot(&path_str).expect("Documents 相当のミニ DB もロードできる");
        let _ = std::fs::remove_file(&path);

        let ev = s.event("ev1").unwrap();
        assert_eq!(ev.has_streaming, Some(true));
        assert_eq!(ev.has_live_viewing, Some(false));
        let sh1 = s.show("sh1").unwrap();
        assert_eq!(sh1.has_streaming, Some(false));
        assert_eq!(sh1.has_live_viewing, Some(true));
        let sh2 = s.show("sh2").unwrap();
        assert_eq!(sh2.has_streaming, None);
        assert_eq!(sh2.has_live_viewing, None);
        assert_eq!(s.brand("b1").unwrap().icon_url.as_deref(), Some("https://example.com/icon.png"));

        // event_releases: 親 event 孤児 (er4) だけ落ち、show 孤児 (er3) は show=None で残る。
        assert_eq!(s.event_releases.len(), 3);
        let ei = s.event_index_by_id["ev1"] as usize;
        let titles: Vec<&str> = s.releases_by_event[ei]
            .iter()
            .map(|&i| s.event_releases[i as usize].title.as_str())
            .collect();
        // (release_date ASC NULL 先頭, sort_order ASC): BOX(NULL,5) → 孤児show(6/1,0) → DAY1 BD(6/1,1)
        assert_eq!(titles, vec!["BOX", "孤児show", "DAY1 BD"]);
        let orphan = s.event_releases.iter().find(|er| er.title == "孤児show").unwrap();
        assert!(orphan.show.is_none());
        let day1 = s.event_releases.iter().find(|er| er.title == "DAY1 BD").unwrap();
        assert_eq!(day1.show.map(|i| s.shows[i as usize].id.clone()).as_deref(), Some("sh1"));

        // meta: NULL 値の行は「行なし」と同じ観測になる
        assert_eq!(s.meta_value("data_version"), Some("42"));
        assert_eq!(s.meta_value("nil_key"), None);
    }

    /// 衣装が読めること。**曲と人の NULL は落とさない** (「公演のどこかで全員」が
    /// 正規の記録)。逆に、消えた曲・消えた人を指す行は「全員」に化けると嘘になるので落とす。
    #[test]
    fn costume_wears_keep_null_refs_but_drop_dangling_ones() {
        let dir = std::env::temp_dir();
        let path = dir.join(format!("imas_core_costumes_{}.sqlite", std::process::id()));
        let path_str = path.to_str().unwrap().to_string();
        let _ = std::fs::remove_file(&path);
        {
            let c = Connection::open(&path).unwrap();
            // 実機の DB には孤児行がありうる (Android の Room は衣装の表に FK を宣言していない:
            // AppDatabase.kt の MIGRATION_14_15)。このテストはローダがそれを落とす契約を見るので、
            // FK を明示的に切る。既定値は SQLite のビルドで違い、bundled (Linux の CI) は ON、
            // macOS の system SQLite は OFF なので、書かないと CI でだけ下の INSERT が落ちる。
            c.execute_batch("PRAGMA foreign_keys = OFF;").unwrap();
            let fk: i64 = c.query_row("PRAGMA foreign_keys", [], |r| r.get(0)).unwrap();
            assert_eq!(fk, 0, "孤児行を入れるので FK は切れていること");
            // 表の形はコアが持つ正本から起こす (ここで DDL を手写しすると、
            // スキーマを変えたときテストだけ古い形のまま通ってしまう)。
            c.execute_batch(crate::domain::schema_ddl::MASTER_SCHEMA_SQL).unwrap();
            c.execute_batch(
                "INSERT INTO events (id, name, event_type) VALUES ('ev1', 'ライブ', 'live');
                 INSERT INTO shows (id, event_id, name, date, sort_order)
                     VALUES ('sh1', 'ev1', 'DAY1', '2026-01-01', 0);
                 INSERT INTO songs (id, title, song_type) VALUES ('so1', 'READY!!', 'original');
                 INSERT INTO idols (id, brand_id, name, sort_order)
                     VALUES ('id1', '765as', '天海春香', 0);
                 INSERT INTO setlist_items (id, show_id, song_id, position)
                     VALUES ('it1', 'sh1', 'so1', 1);
                 INSERT INTO costumes (id, name) VALUES ('c1', '共通衣装');
                 INSERT INTO costume_wears (id, costume_id, show_id, setlist_item_id, idol_id, sort_order)
                     VALUES ('w_song_and_idol', 'c1', 'sh1', 'it1', 'id1', 1),
                            ('w_show_only',     'c1', 'sh1', NULL,  NULL,  2),
                            ('w_dead_song',     'c1', 'sh1', 'gone', NULL, 3),
                            ('w_dead_idol',     'c1', 'sh1', NULL,  'gone', 4),
                            ('w_dead_show',     'c1', 'gone', NULL, NULL,  5),
                            ('w_dead_costume',  'gone', 'sh1', NULL, NULL, 6);",
            )
            .unwrap();
        }
        let s = load_snapshot(&path_str).expect("衣装つきの DB もロードできる");
        let _ = std::fs::remove_file(&path);

        let kept: Vec<&str> = s.costume_wears.iter().map(|w| w.id.as_str()).collect();
        // 行は主キー順に読む (Q-07)。
        assert_eq!(kept, vec!["w_show_only", "w_song_and_idol"]);

        let by_show = &s.wears_by_show[s.show_index_by_id["sh1"] as usize];
        assert_eq!(by_show.len(), 2);
        let by_item = &s.wears_by_setlist_item[s.setlist_item_index_by_id["it1"] as usize];
        assert_eq!(by_item.len(), 1, "公演どまりの記録は曲側の索引に入らない");
        assert_eq!(s.costume("c1").unwrap().name, "共通衣装");
    }

    #[test]
    fn missing_file_is_an_error_not_a_panic() {
        assert!(load_snapshot("/nonexistent/never.sqlite").is_err());
    }
    /// Android (Room) は idol_voice_actors エンティティを持たず、SeedImporter が
    /// 「Room と seed の両方にあるテーブル」しか取り込まないため実機 DB に存在しない。
    /// songs.jasrac_code も iOS 専用列。どちらも欠けた DB でロードが通ることを固定する
    /// (以前はここで load 全体が失敗し、Android のスナップショットが常に未ロードだった)。
    #[test]
    fn loads_when_ios_only_table_and_column_are_absent() {
        let dir = std::env::temp_dir().join(format!("imas_core_android_shape_{}", std::process::id()));
        let _ = std::fs::create_dir_all(&dir);
        let path = dir.join("android_like.sqlite");
        let _ = std::fs::remove_file(&path);
        {
            let src = Connection::open_with_flags(bundle_path(), OpenFlags::SQLITE_OPEN_READ_ONLY).unwrap();
            let names: Vec<String> = {
                let mut stmt = src
                    .prepare("SELECT name FROM sqlite_master WHERE type='table' AND name <> 'idol_voice_actors'")
                    .unwrap();
                let rows = stmt.query_map([], |r| r.get::<_, String>(0)).unwrap();
                rows.filter_map(Result::ok).collect()
            };
            let dst = Connection::open(&path).unwrap();
            dst.execute("ATTACH DATABASE ? AS src", [bundle_path()]).unwrap();
            for t in &names {
                let sql: Option<String> = src
                    .query_row("SELECT sql FROM sqlite_master WHERE type='table' AND name=?", [t], |r| r.get(0))
                    .unwrap_or(None);
                let Some(mut sql) = sql else { continue };
                if t == "songs" {
                    // iOS 専用列を落とした songs を作る
                    sql = sql.replace(", jasrac_code TEXT", "").replace("jasrac_code TEXT,", "");
                }
                if dst.execute_batch(&sql).is_err() { continue }
                let cols: Vec<String> = {
                    let mut stmt = dst.prepare(&format!("PRAGMA table_info({t})")).unwrap();
                    let rows = stmt.query_map([], |r| r.get::<_, String>(1)).unwrap();
                    rows.filter_map(Result::ok).collect()
                };
                let list = cols.join(",");
                let _ = dst.execute_batch(&format!("INSERT INTO {t} ({list}) SELECT {list} FROM src.{t}"));
            }
            dst.execute_batch("DETACH DATABASE src").unwrap();
        }

        let snap = load_snapshot(path.to_str().unwrap())
            .expect("iOS 専用の表・列が無くてもロードできる");
        assert!(snap.songs.len() >= 3000, "songs={}", snap.songs.len());
        assert!(snap.songs.iter().all(|s| s.jasrac_code.is_none()));
        let _ = std::fs::remove_file(&path);
    }
}

/// idol_facets をロードする。昇格待ちの表なので、無い DB (db/master.sql の古い写し・同梱 DB) では空。
fn load_idol_facets(conn: &Connection) -> Result<Vec<crate::domain::snapshot::IdolFacetRow>, String> {
    if !table_exists(conn, "idol_facets")? {
        return Ok(Vec::new());
    }
    let mut stmt = conn
        .prepare(
            "SELECT id, idol_id, facet, value, origin, source_note, sort_order \
             FROM idol_facets ORDER BY idol_id, facet, sort_order, id",
        )
        .map_err(|e| e.to_string())?;
    let rows = stmt
        .query_map([], |r| {
            Ok(crate::domain::snapshot::IdolFacetRow {
                id: r.get(0)?,
                idol_id: r.get(1)?,
                facet: r.get(2)?,
                value: r.get(3)?,
                origin: r.get::<_, Option<String>>(4)?.unwrap_or_else(|| "official".into()),
                source_note: r.get(5)?,
                sort_order: r.get::<_, Option<i64>>(6)?.unwrap_or(0),
            })
        })
        .map_err(|e| e.to_string())?;
    rows.collect::<Result<_, _>>().map_err(|e| e.to_string())
}

/// '、' 区切りの複数値列 → 配列。
fn split_multi(v: Option<String>) -> Vec<String> {
    v.map(|t| t.split('、').map(str::trim).filter(|s| !s.is_empty()).map(String::from).collect())
        .unwrap_or_default()
}

/// idol_hairstyles をロードする。idol_facets と同じく、表が無い DB では空。
fn load_idol_hairstyles(conn: &Connection) -> Result<Vec<crate::domain::snapshot::IdolHairstyleRow>, String> {
    if !table_exists(conn, "idol_hairstyles")? {
        return Ok(Vec::new());
    }
    let mut stmt = conn
        .prepare(
            "SELECT id, idol_id, label, is_main, hair_color, hair_color_secondary, hair_length, styles, \
                    bangs, accessories, origin, source_note, sort_order \
             FROM idol_hairstyles ORDER BY idol_id, sort_order, id",
        )
        .map_err(|e| e.to_string())?;
    let rows = stmt
        .query_map([], |r| {
            Ok(crate::domain::snapshot::IdolHairstyleRow {
                id: r.get(0)?,
                idol_id: r.get(1)?,
                label: r.get(2)?,
                is_main: r.get::<_, Option<i64>>(3)?.unwrap_or(0) != 0,
                hair_color: r.get(4)?,
                hair_color_secondary: r.get(5)?,
                hair_length: r.get(6)?,
                styles: split_multi(r.get(7)?),
                bangs: r.get(8)?,
                accessories: split_multi(r.get(9)?),
                origin: r.get::<_, Option<String>>(10)?.unwrap_or_else(|| "official".into()),
                source_note: r.get(11)?,
                sort_order: r.get::<_, Option<i64>>(12)?.unwrap_or(0),
            })
        })
        .map_err(|e| e.to_string())?;
    rows.collect::<Result<_, _>>().map_err(|e| e.to_string())
}
