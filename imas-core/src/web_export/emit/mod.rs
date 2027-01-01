//! 実データの書き出し。
//!
//! 流れ: `db/master.sql` → 作業用 SQLite → [`Snapshot`] → domain 関数 → DTO → JSON。
//! 「今日」は入口で 1 回だけ確定し、以降の upcoming / past の分割はすべてその 1 個から
//! 決まる (Astro もブラウザも `Date` を触らない)。

pub mod calendar;
pub mod calls;
pub mod context;
pub mod emblems;
pub mod events;
pub mod glossary;
pub mod glyph;
pub mod idols;
pub mod lists;
pub mod places;
pub mod poll_pick;
pub mod producer_card;
pub mod ranking;
pub mod search;
pub mod songs;
pub mod timeline;

use super::dto::*;
use super::writer::Writer;
use super::{restore, theme, Args, Result, Stats, WebExportError};
use crate::domain::jst_day::jst_today;
use crate::domain::snapshot::Snapshot;
use crate::domain::snapshot_build::RawTables;
use crate::outbound::community_loader::load_community;
use crate::outbound::sqlite_loader::{load_raw_tables, load_snapshot};
use context::Ctx;
use std::path::PathBuf;

/// ルート台帳を組み立てながら書き出す。
struct RouteBook {
    routes: Vec<RouteEntry>,
}

impl RouteBook {
    fn new() -> Self {
        Self { routes: Vec::new() }
    }

    /// params を取らないページ。
    fn listing(&mut self, kind: RouteKind, path: &str, data: &str, in_sitemap: bool) {
        self.routes.push(RouteEntry {
            path: path.to_string(),
            kind,
            key: None,
            id: None,
            data: data.to_string(),
            in_sitemap,
        });
    }

    /// params を取る一覧 (`key` に param の生値を入れる)。
    fn param_listing(
        &mut self,
        kind: RouteKind,
        path: &str,
        key: &str,
        data: &str,
        in_sitemap: bool,
    ) {
        self.routes.push(RouteEntry {
            path: path.to_string(),
            kind,
            key: Some(key.to_string()),
            id: None,
            data: data.to_string(),
            in_sitemap,
        });
    }

    /// 詳細ページ。
    fn detail(
        &mut self,
        kind: RouteKind,
        path: &str,
        key: &str,
        id: &str,
        data: &str,
        in_sitemap: bool,
    ) {
        self.routes.push(RouteEntry {
            path: path.to_string(),
            kind,
            key: Some(key.to_string()),
            id: Some(id.to_string()),
            data: data.to_string(),
            in_sitemap,
        });
    }

    fn finish(self) -> RoutesFile {
        let noindex_paths = self
            .routes
            .iter()
            .filter(|r| !r.in_sitemap)
            .map(|r| r.path.clone())
            .collect();
        RoutesFile {
            schema_version: SCHEMA_VERSION,
            routes: self.routes,
            noindex_paths,
        }
    }
}

/// 実データを `out` に書き出す。
pub fn run(args: &Args) -> Result<Stats> {
    if args.out.is_none() && args.api_sql.is_none() {
        return Err(WebExportError::Args("--out か --api-sql が要る".into()));
    }

    // 1) DB を用意する。
    let (db_path, content_hash) = match (&args.sql, &args.db) {
        (Some(sql), None) => {
            let work_db = args
                .work_db
                .clone()
                .unwrap_or_else(|| default_work_db(args.out.as_ref().or(args.api_sql.as_ref()).expect("検査済み")));
            restore::restore(sql, &work_db)?;
            (work_db, Some(restore::content_hash(sql)?))
        }
        (None, Some(db)) => (db.clone(), None),
        _ => {
            return Err(WebExportError::Args(
                "--sql と --db のどちらか一方が要る".into(),
            ))
        }
    };

    let db_path_str = db_path
        .to_str()
        .ok_or_else(|| WebExportError::Db("DB パスが UTF-8 でない".into()))?;
    let snap: Snapshot =
        load_snapshot(db_path_str).map_err(|e| WebExportError::Db(e.to_string()))?;
    // ブラウザへ渡す生テーブル。受け手は snapshot_build::build で索引を組み直す。
    // **派生 (逆引き索引・畳み済み索引) は配らない。**
    let raw_tables = load_raw_tables(db_path_str).map_err(|e| WebExportError::Db(e.to_string()))?;

    // 2) 「今日」をここで 1 回だけ確定する。
    let today = match &args.today {
        Some(t) => {
            validate_ymd(t)?;
            t.clone()
        }
        None => {
            let now = std::time::SystemTime::now()
                .duration_since(std::time::UNIX_EPOCH)
                .map(|d| d.as_secs() as i64)
                .unwrap_or(0);
            jst_today(now)
        }
    };
    // 生成時刻も `today` から作る。実時刻を入れると同じ入力でも出力が毎回変わり、
    // 「2 回流してバイト一致」で再現性を確かめられなくなる。
    let generated_at = format!("{today}T00:00:00Z");

    // コミュニティ集計 (D1 の公開用スナップショット)。無ければ空で続ける。
    let community = load_community(community_path(args)).map_err(|e| WebExportError::Db(e))?;

    // コールガイドの進捗 (Worker の公開エンドポイントの写し)。無ければページごと出さない。
    let calls =
        crate::web_export::calls_dashboard::load(calls_path(args)).map_err(WebExportError::Db)?;

    // 公開データ API 用の SQL。Web の JSON とは独立の出力 (同じ Snapshot を読むだけ)。
    let mut api_stats = None;
    if let Some(path) = &args.api_sql {
        let tags = match &args.facet_tags {
            Some(p) => crate::web_export::data_api::load_facet_tags(p)?,
            None => Default::default(),
        };
        let mut sql = crate::web_export::data_api::render_sql_with_tags(&snap, &today, content_hash.as_deref(), &tags)?;
        crate::web_export::data_api::append_sync_digests(&mut sql, db_path_str)?;
        if let Some(dir) = path.parent() {
            std::fs::create_dir_all(dir)?;
        }
        std::fs::write(path, &sql)?;
        api_stats = Some(Stats { files: 1, bytes: sql.len() as u64, ..Stats::default() });
    }
    let Some(out) = args.out.clone() else {
        return Ok(api_stats.unwrap_or_default());
    };

    let ctx = Ctx::new(&snap, &community, today, generated_at, content_hash);
    write_all(&ctx, &out, args.pretty, raw_tables, calls.as_ref())
}

/// コールガイドの写しの置き場。`--calls` が無ければ `db/calls_dashboard.json` を見る。
fn calls_path(args: &Args) -> &str {
    args.calls.as_deref().unwrap_or("db/calls_dashboard.json")
}

/// コミュニティ集計の置き場。`--community` が無ければ `db/community.sql` を
/// 既定で見る (master.sql の隣に置いてある正本)。
fn community_path(args: &Args) -> &str {
    args.community.as_deref().unwrap_or("db/community.sql")
}

fn default_work_db(out: &std::path::Path) -> PathBuf {
    out.parent()
        .unwrap_or(std::path::Path::new("."))
        .join(".cache/master-web.sqlite")
}

fn validate_ymd(text: &str) -> Result<()> {
    let ok = text.len() == 10
        && text.as_bytes()[4] == b'-'
        && text.as_bytes()[7] == b'-'
        && text
            .bytes()
            .enumerate()
            .all(|(i, b)| i == 4 || i == 7 || b.is_ascii_digit());
    if ok {
        Ok(())
    } else {
        Err(WebExportError::Args(format!(
            "--today は YYYY-MM-DD 形式: {text}"
        )))
    }
}

/// 歌唱者の表示モードの選択肢。**規則もラベルも既定も domain が持つ** ので、
/// ここは DTO の形へ移すだけ。
pub(crate) fn performer_name_options() -> Vec<PerformerNameOptionDto> {
    use crate::domain::event_detail_queries::PerformerNameMode;
    let default_mode = PerformerNameMode::default_mode();
    crate::domain::event_detail_queries::performer_name_options()
        .into_iter()
        .map(|o| PerformerNameOptionDto {
            is_default: o.mode == default_mode,
            raw: o.raw,
            label: o.label,
        })
        .collect()
}

/// セトリの詳しさの選択肢。規則もラベルも既定も domain が持つ。
pub(crate) fn setlist_display_options() -> Vec<SetlistDisplayOptionDto> {
    use crate::domain::screen_composition::{setlist_display_modes, SetlistDisplayMode};
    let default_mode = SetlistDisplayMode::default_mode();
    setlist_display_modes()
        .into_iter()
        .map(|o| SetlistDisplayOptionDto {
            is_default: o.mode == default_mode,
            raw: o.raw,
            label: o.label,
        })
        .collect()
}

/// ブラウザに配ってよい形の生テーブル。
///
/// **出面に出してはいけない列を落とすのはここ 1 箇所。** 生テーブルは
/// 「DB の行そのまま」なので、DB に置いてよいが配ってはいけない列
/// (試聴音源・歌詞の在り処) がそのまま混ざる。行型に列が増えたときは、
/// ここを見て配ってよいかを決める。
fn shippable_tables(ctx: &Ctx, mut raw: RawTables) -> RawTables {
    raw.songs = raw.songs.into_iter().map(shippable_song).collect();
    // チケット受付はブラウザに配らない (画面はサーバ生成の TicketInfo/TicketSaleItem を見る。
    // 生テーブルまで渡すと、正データ (event_page の TicketInfo) と二重に存在してズレても
    // 気づけなくなる)。
    raw.ticket_sales = Vec::new();
    // アイドルの項目は公開データ API (`/facts`) の入力で、ブラウザには要らない。
    raw.idol_facets = Vec::new();
    raw.idol_hairstyles = Vec::new();
    // 曲の項目は楽曲検索 (wasm) が読む。検索に要る欄だけを配る (出典の URL が行の大半を占める)。
    raw.song_facets = raw.song_facets.into_iter().map(shippable_song_facet).collect();
    // ブラウザはタグをサーバに聞けない (`domain::community`) ので、雰囲気などのうちタグで決まる分は
    // 行の形で足して配る。
    let tagged = crate::domain::song_topics::rows_from_tags(ctx.community, ctx.snap, &raw.song_facets);
    raw.song_facets.extend(tagged);
    raw
}

/// 配ってよい形の song_facets 1 行。**全カラムを分解して組み直す** (理由は [`shippable_song`])。
fn shippable_song_facet(row: crate::domain::snapshot::SongFacetRow) -> crate::domain::snapshot::SongFacetRow {
    use crate::domain::snapshot::SongFacetRow;
    let SongFacetRow {
        id: _,
        song,
        facet,
        value,
        date,
        origin: _,
        source_url: _,
        source_note: _,
        sort_order,
    } = row;
    SongFacetRow { song, facet, value, date, sort_order, ..SongFacetRow::default() }
}

/// 配ってよい形の songs 1 行。
///
/// **全カラムを分解して組み直す。** 列が増えるとここがコンパイルエラーになり、
/// 「配ってよいか」を 1 件ずつ決めることになる。`song.preview_url = None` と
/// 書いていた頃は、新しい列が既定で配信される側に倒れていた。
fn shippable_song(song: crate::domain::snapshot::Song) -> crate::domain::snapshot::Song {
    use crate::domain::snapshot::Song;
    let Song {
        id,
        title,
        title_kana,
        brand_id,
        song_type,
        release_date,
        duration_sec,
        composer,
        lyricist,
        arranger,
        cd_series,
        cd_title,
        artwork_url,
        // 試聴音源。アプリの中でだけ鳴らすもので、出面には出さない。
        preview_url: _,
        apple_music_id,
        apple_music_album_id,
        isrc,
        // 歌詞の在り処。歌詞は D1 だけに置く (JASRAC 許諾の条件)。
        lyrics_url: _,
        parent_song_id,
        singer_label,
        unit_name,
        unit_id,
        // ユニットの版。出面は版を出し分けていない (使わない列は配らない)。
        unit_version_id: _,
        series_group,
        jasrac_code,
        joint_brand_ids,
        is_collab,
        has_kamisabi_card,
        note,
        streaming_date,
        cd_release_date,
        first_appearance_note,
        bpm,
    } = song;
    Song {
        id,
        title,
        title_kana,
        brand_id,
        song_type,
        release_date,
        duration_sec,
        composer,
        lyricist,
        arranger,
        cd_series,
        cd_title,
        artwork_url,
        preview_url: None,
        apple_music_id,
        apple_music_album_id,
        isrc,
        lyrics_url: None,
        parent_song_id,
        singer_label,
        unit_name,
        unit_id,
        unit_version_id: None,
        series_group,
        jasrac_code,
        // 合同曲の印。どのブランドの一覧に出すかを出面が決めるのに要る。
        joint_brand_ids,
        is_collab,
        // KAMISABI の収録札。出面の曲ページ・一覧フィルタが読む。
        has_kamisabi_card,
        // 曲の補足。出面の曲ページが読む。
        note,
        // 配信開始日・CD 発売日。出面の曲ページの日付の行 (domain::song_dates) が読む。
        streaming_date,
        cd_release_date,
        first_appearance_note,
        // テンポ。楽曲検索 (「BPM180以上」) が読む。
        bpm,
    }
}

fn write_all(
    ctx: &Ctx,
    out: &std::path::Path,
    pretty: bool,
    raw_tables: RawTables,
    calls: Option<&crate::web_export::calls_dashboard::Dashboard>,
) -> Result<Stats> {
    let mut w = Writer::create(out, pretty)?;
    let mut book = RouteBook::new();

    // --- テーマ ---
    let table = theme::build_table(&ctx.theme_inputs());
    w.write_json("themes.json", &table)?;
    // 単一の themes.css。HTML は data-theme 属性を 1 個置くだけでよくなる。
    w.write_text("themes.css", &theme::build_css(&table))?;

    // --- 詳細ページ ---
    //
    // 7 コレクションで手順が同じ (ページを組む → 書く → ルート台帳に載せる)。
    // 違うのは「どの一覧を回すか」と「どの関数でページを組むか」だけなので、
    // その 2 つだけを渡す。コピペで並べると 1 つだけ `in_sitemap` の判定を
    // 書き忘れる、といった壊れ方をする。
    macro_rules! write_details {
        ($kind:expr, $route:expr, $rows:expr, $page:expr) => {
            for id in $rows {
                let Some(page) = $page(&id) else { continue };
                let data = ctx.data_path($kind, &id);
                w.write_json(&data, &page)?;
                book.detail(
                    $route,
                    &page.path,
                    ctx.expect_key($kind, &id),
                    &id,
                    &data,
                    page.seo.robots == Robots::IndexFollow,
                );
            }
        };
    }

    let ids = |f: fn(&Snapshot) -> Vec<String>| f(ctx.snap);
    write_details!(
        RefKind::Event,
        RouteKind::Event,
        ids(|s| s.events.iter().map(|e| e.id.clone()).collect()),
        |id: &String| events::event_page(ctx, id)
    );
    write_details!(
        RefKind::Show,
        RouteKind::Show,
        ids(|s| s.shows.iter().map(|x| x.id.clone()).collect()),
        |id: &String| events::show_page(ctx, id)
    );
    write_details!(
        RefKind::Song,
        RouteKind::Song,
        ids(|s| s.songs.iter().map(|x| x.id.clone()).collect()),
        |id: &String| songs::song_page(ctx, id)
    );
    write_details!(
        RefKind::Idol,
        RouteKind::Idol,
        ids(|s| s.idols.iter().map(|x| x.id.clone()).collect()),
        |id: &String| idols::idol_page(ctx, id)
    );
    write_details!(
        RefKind::Unit,
        RouteKind::Unit,
        ids(|s| s.units.iter().map(|x| x.id.clone()).collect()),
        |id: &String| idols::unit_page(ctx, id)
    );
    let directory = places::VenueDirectory::load(ctx);
    write_details!(
        RefKind::Venue,
        RouteKind::Venue,
        ids(|s| s.venues.iter().map(|x| x.id.clone()).collect()),
        |id: &String| places::venue_page(ctx, id, &directory)
    );
    write_details!(
        RefKind::Brand,
        RouteKind::Brand,
        ids(|s| s.brands.iter().map(|x| x.id.clone()).collect()),
        |id: &String| places::brand_page(ctx, id)
    );

    // --- 一覧 ---
    // 一覧は「どのルートか」を作る側が知っている (Emitted が持っている) ので、
    // ここで path から逆算しない。
    macro_rules! write_lists {
        ($items:expr) => {
            for item in $items {
                w.write_json(&item.data, &item.page)?;
                let in_sitemap = item.page.seo.robots == Robots::IndexFollow;
                match &item.param_key {
                    Some(key) => {
                        book.param_listing(item.route_kind, &item.path, key, &item.data, in_sitemap)
                    }
                    None => book.listing(item.route_kind, &item.path, &item.data, in_sitemap),
                }
            }
        };
    }
    let event_pages = lists::event_lists(ctx);
    let upcoming = lists::upcoming_items(&event_pages);
    write_lists!(event_pages);
    write_lists!(lists::song_lists(ctx));
    write_lists!(lists::idol_lists(ctx));
    write_lists!(lists::unit_lists(ctx));
    write_lists!(lists::venue_lists(ctx));
    // タグ。曲に付いたタグが 1 つも無ければ一覧ごと出ない (`/songs/` の入口も同じ判断で消える)。
    let (tag_index, tag_pages) = lists::tag_lists(ctx);
    write_lists!(tag_index);
    write_lists!(tag_pages);
    // 用語辞典 (言葉のページと索引)。記事が 1 本も無ければ出さない。
    write_lists!(glossary::word_pages(ctx));
    write_lists!(glossary::glossary_index(ctx));
    // カレンダー (月ごと + 今月の写し)。
    write_lists!(calendar::calendar_pages(ctx));

    // ランキング (全体とブランドごと)。
    write_lists!(ranking::ranking_pages(ctx));
    // 年表 (全体とブランドごと)。
    write_lists!(timeline::timeline_pages(ctx));

    let brands = lists::brand_list(ctx);
    w.write_json("index/brands.json", &brands)?;
    book.listing(RouteKind::BrandList, "/brands/", "index/brands.json", true);

    // お題。ページ (`/polls/*`) は web の Worker がその場で組む (docs/WEB-POLLS.md) ので、
    // ここで出すのは候補ピッカーの索引だけ。`/polls/*` は Worker が先に受けるので別の場所に置く。
    for f in poll_pick::files(ctx) {
        w.write_text(&format!("poll-pick/{}", f.file), &f.json)?;
    }

    // コールガイドの進捗。写しがあるときだけ (お題と同じ扱い)。
    let has_calls = calls.is_some();
    if let Some(dash) = calls {
        let page = calls::call_guide_page(ctx, dash);
        w.write_json("index/calls.json", &page)?;
        book.listing(RouteKind::CallGuide, calls::PATH, "index/calls.json", true);
    }

    // 生テーブル。ブラウザ (wasm) が Snapshot を組み直すための素材。
    w.write_json("snapshot/tables.json", &shippable_tables(ctx, raw_tables))?;

    // P名刺ページ (`/p/`) 用の台帳。名刺の中身は wasm が読み解くので、ここは
    // id → 名前・色・URL の台帳だけ (ページ自体はルート台帳に載せない。中身が
    // fragment にあるので誰にとっても同じ静的ページで、一覧に出す先がない)。
    w.write_json("p/catalog.json", &producer_card::card_catalog(ctx))?;

    let counts = lists::counts(ctx);
    let home = lists::home(ctx, &upcoming, counts);
    w.write_json("index/home.json", &home)?;
    book.listing(RouteKind::Home, "/", "index/home.json", true);

    let about = lists::about(ctx, counts);
    w.write_json("index/about.json", &about)?;
    book.listing(RouteKind::About, "/about/", "index/about.json", true);

    // --- ユニットの判子画像 (Discord のサムネ専用。ページからは参照しない) ---
    emblems::write_unit_emblems(ctx, &mut w)?;

    // --- 検索 ---
    let shards = search::shards(ctx);
    for shard in &shards {
        // 既にシリアライズ済みの本文をそのまま書く (manifest の bytes と同じもの)。
        w.write_text(&format!("search/{}.json", shard.file), &shard.json)?;
    }
    w.write_json("search/manifest.json", &search::manifest(&shards))?;
    w.write_json("index/search.json", &search::search_page())?;
    book.listing(RouteKind::Search, search::PATH, "index/search.json", true);

    w.write_json("parity/fold.json", &search::fold_parity(ctx))?;

    // --- メタとルート台帳 ---
    w.write_json(
        "meta.json",
        &SiteMeta {
            schema_version: SCHEMA_VERSION,
            generated_at: ctx.generated_at.clone(),
            today_jst: ctx.today.clone(),
            today_display: crate::domain::date_display::ymd_ja(&ctx.today),
            data_version: ctx.data_version.clone(),
            content_hash: ctx.content_hash.clone(),
            app: crate::web_export::content::app_links(),
            performer_name_options: performer_name_options(),
            setlist_display_options: setlist_display_options(),
            primary_nav: lists::primary_nav(has_calls),
            utility_nav: lists::utility_nav(),
            footer_notes: crate::web_export::content::footer_notes(),
            lyrics_license_notice: crate::web_export::content::lyrics_license_notice(),
            lyrics_search_url: crate::web_export::content::lyrics_search_url(),
            connect_origins: crate::web_export::content::connect_origins(),
            site_name: crate::web_export::content::SITE_NAME.to_string(),
            not_found: lists::not_found(),
        },
    )?;

    let routes = book.finish();
    w.count_pages(routes.routes.len());
    w.write_json("routes.json", &routes)?;

    let mut stats = w.into_stats();
    stats.fallback_slugs = ctx.fallback_slugs;
    stats.fallback_unsafe = ctx.fallback_unsafe;
    stats.fallback_too_long = ctx.fallback_too_long;
    Ok(stats)
}
