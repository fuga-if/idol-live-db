//! 代表値フィクスチャ (`--emit-fixture`) と、その検証 (`--fixture-check`)。
//!
//! ## 何のためにあるか
//!
//! Astro の実装は DB を読まずに始められた方がよい (cargo を回すのは 1 人だけ、という
//! 取り決めもある)。そこで **DTO の代表値だけを実データと同じ形で書き出す**。
//! web-coder はこれを `web/data` の代わりに読み、ページを組み上げる。
//!
//! 手書きのフィクスチャにしないのは、手で書いた JSON は必ず実スキーマからずれるから。
//! ここから出るものは定義上ずれない (同じ serde 構造体を通っている)。
//!
//! ## 代表値に必ず入れる境界ケース
//!
//! 実データの平均値だけを並べても、崩れるのは端の方なので意味が薄い。以下を必ず 1 件ずつ:
//!
//! * 日本語 + `@` + `×` を含む id (percent-encode の確認)
//! * 危険な文字を含む id → フォールバック slug に落ちたページ
//! * `artworkUrl` が `null` の曲 (ソリッド面フォールバックの確認)
//! * `performers` が空のセトリ行
//! * `deeplink` が `null` のページ
//! * 60 文字の名前 (折り返し・省略の確認)
//! * 空の一覧 (`EmptyState` の確認)
//! * `noindex` のページ (`other` ブランド配下)

use super::content::{self, absolute};
use crate::domain::detail_tabs as detail_tabs_rule;
use super::dto::*;
use super::dto::common::detail_tabs;
use super::emit::context::{json_ld_graph, page_title, simple_json_ld};
use super::theme;
use super::url::{detail_path, path_key, reserved_for};
use super::writer::Writer;
use super::{Result, Stats, WebExportError};
use std::path::Path;
use super::emit::events::ShowContext;
use super::emit::context::TAGS_PATH;
use super::emit::calendar::{month_counts, month_grid, month_path, CALENDAR_PATH};
use crate::domain::date_display::{range_label_ja, until_display, with_weekday};
use crate::domain::setlist_lineup::Lineup;
use crate::domain::idol_list_filtering::{IdolQuery, IdolSortKind};
use crate::domain::list_facets;
use crate::domain::song_list_queries::{SongListFilter, SongQuery};

const TODAY: &str = "2026-09-04";
const GENERATED_AT: &str = "2026-09-04T00:00:00Z";

/// 60 文字ちょうどの名前 (折り返しの確認用)。
const LONG_NAME: &str = "THE IDOLM@STER MILLION LIVE! 10thLIVE TOUR Act-4 ROAD TO MEMORIES 幕張";

// ---------------------------------------------------------------------------
// 小道具
// ---------------------------------------------------------------------------

/// `Ref` を 1 個作る。`path` は必ず [`detail_path`] を通す (TS に href を組ませない)。
fn make_ref(kind: RefKind, id: &str, name: &str, sub: Option<&str>, theme_key: &str) -> Ref {
    let collection = kind.collection();
    let key = path_key(id, reserved_for(collection), collection);
    Ref {
        kind,
        id: id.to_string(),
        name: name.to_string(),
        sub: sub.map(str::to_string),
        path: detail_path(collection, &key),
        theme_key: theme_key.to_string(),
        artwork_url: None,
    }
}

/// 代表値の `<head>`。
///
/// **本番と同じ関数を通す。**タイトルの組み方も JSON-LD の形 (`@graph` に
/// `BreadcrumbList` を同梱する) もフィクスチャで書き直すと、web 側が代表値で作った
/// 画面が実データで崩れる。ここで作るのは「値」だけで、「形」は emit と共有する。
fn seo(title: &str, description: &str, path: &str, robots: Robots, crumbs: &[(&str, &str)]) -> SeoBlock {
    let breadcrumbs: Vec<Crumb> = crumbs
        .iter()
        .map(|(name, path)| Crumb { name: name.to_string(), path: path.to_string() })
        .collect();
    SeoBlock {
        title: page_title(title),
        description: description.to_string(),
        canonical: absolute(path),
        og_image: absolute(content::DEFAULT_OG_IMAGE),
        robots,
        json_ld: json_ld_graph(simple_json_ld("WebPage", title, path), &breadcrumbs),
        breadcrumbs,
    }
}

/// 「基本情報」行 1 つ。
fn fact(label: &str, value: &str, style: &str) -> ProfileRow {
    ProfileRow {
        label: label.to_string(),
        value: value.to_string(),
        style: style.to_string(),
        link: None,
    }
}

/// 件数タイル 1 枚。
fn tile(glyph: &str, value: u32, label: &str, href: Option<&str>) -> StatTile {
    let tile = StatTile::new(glyph, value, label);
    match href {
        Some(href) => tile.with_href(href),
        None => tile,
    }
}

/// サイト全体の件数タイル (代表値)。実データ側と同じ顔ぶれ・同じ順。
fn site_tiles(with_links: bool, with_setlist_items: bool) -> Vec<StatTile> {
    let c = counts();
    let mut rows = vec![
        ("♪", c.events, "ライブ", "/events/"),
        ("▤", c.shows, "公演", "/events/past/"),
        ("♬", c.songs, "楽曲", "/songs/"),
        ("☺", c.idols, "アイドル", "/idols/"),
        ("❋", c.units, "ユニット", "/units/"),
        ("⌂", c.venues, "会場", "/venues/"),
    ];
    if with_setlist_items {
        rows.push(("≡", c.setlist_items, "セトリ項目", "/songs/"));
    }
    rows.into_iter()
        .map(|(glyph, value, label, href)| {
            tile(glyph, value, label, (with_links && label != "セトリ項目").then_some(href))
        })
        .collect()
}


fn counts() -> Counts {
    Counts {
        events: 851,
        shows: 1341,
        songs: 3153,
        idols: 394,
        units: 1539,
        venues: 234,
        brands: 9,
        setlist_items: 13762,
    }
}

fn nav(label: &str, path: &str, current: bool, theme_key: Option<&str>, count: Option<u32>) -> NavLink {
    let mut link = NavLink::new(label, path);
    link.current = current;
    link.theme_key = theme_key.map(str::to_string);
    link.count = count;
    link
}

// ---------------------------------------------------------------------------
// 代表値
// ---------------------------------------------------------------------------

fn brand_ml() -> Ref {
    make_ref(RefKind::Brand, "ml", "アイドルマスター ミリオンライブ!", Some("ML"), "brand:ml")
}
fn brand_cg() -> Ref {
    make_ref(RefKind::Brand, "cg", "アイドルマスター シンデレラガールズ", Some("CG"), "brand:cg")
}
fn brand_other() -> Ref {
    make_ref(RefKind::Brand, "other", "その他", Some("その他"), "neutral")
}

fn idol_mirai() -> Ref {
    idol_ref("ml_kasuga_mirai", "春日未来")
}
fn idol_shizuka() -> Ref {
    idol_ref("ml_mogami_shizuka", "最上静香")
}
fn idol_ref(id: &str, name: &str) -> Ref {
    make_ref(RefKind::Idol, id, name, Some("ミリオンライブ!"), &super::theme::idol_key(id))
}

fn song_sample() -> Ref {
    let mut r = make_ref(RefKind::Song, "ml_sample", "Thank You!", Some("765MILLION ALLSTARS"), "brand:ml");
    r.artwork_url = Some("https://is1-ssl.mzstatic.com/image/thumb/Music/sample/600x600bb.jpg".to_string());
    r
}
/// ジャケ無し (`artworkUrl: null`) の曲。
fn song_no_artwork() -> Ref {
    make_ref(RefKind::Song, "ml_no_artwork", "ジャケットの無い曲", None, "brand:ml")
}
/// 派生曲。
fn song_variant() -> Ref {
    make_ref(RefKind::Song, "ml_sample_variant", "Thank You! (Live ver.)", Some("派生曲"), "brand:ml")
}

fn event_sample() -> Ref {
    make_ref(RefKind::Event, "ev_sample", LONG_NAME, Some("2026"), "brand:ml")
}
/// 日本語 + `@` + `×` を含む id。percent-encode がすべての経路で揃うかの確認用。
fn event_weird_id() -> Ref {
    make_ref(
        RefKind::Event,
        "ev_the_idolm@ster_×_ふたご",
        "THE IDOLM@STER × ふたご星",
        Some("2025"),
        "brand:cg",
    )
}
fn show_sample() -> Ref {
    make_ref(RefKind::Show, "sh_sample_1", "DAY1", Some("2026-04-03"), "brand:ml")
}
fn unit_sample() -> Ref {
    make_ref(RefKind::Unit, "unit_sample", "サンプルユニット", Some("ミリオンライブ!"), "brand:ml")
}
/// 曲もメンバーも持たないユニット (空一覧の確認用)。
fn unit_empty() -> Ref {
    make_ref(RefKind::Unit, "unit_empty", "からっぽユニット", None, "neutral")
}
fn venue_sample() -> Ref {
    make_ref(RefKind::Venue, "venue_makuhari", "幕張メッセ", Some("千葉県"), "neutral")
}
/// 危険な文字 (`/`) を含む id。フォールバック slug に落ちる。
fn venue_broken_id() -> Ref {
    make_ref(
        RefKind::Venue,
        "venue_donalde.stephensconventioncenter/hyattregencyo'hare",
        "Donald E. Stephens Convention Center / Hyatt Regency O'Hare",
        None,
        "neutral",
    )
}

// ---------------------------------------------------------------------------
// ページ
// ---------------------------------------------------------------------------

/// コールガイドの進捗の代表値: ガイドのある曲 / 最近の編集 / 書き手募集中。
fn call_guide_page() -> CallGuidePage {
    let path = "/calls/";
    CallGuidePage {
        schema_version: SCHEMA_VERSION,
        path: path.to_string(),
        title: "コールガイドの進捗".to_string(),
        intro: content::CALL_GUIDE_INTRO.to_string(),
        snapshot_note: "2026-09-06 12:34 (JST) 時点の情報です (日次で更新)。".to_string(),
        stat_tiles: vec![
            tile("♬", 1, "ガイドあり", None),
            tile("✎", 1, "書き手募集中", None),
            tile("#", 3, "コール曲タグ付き", None),
        ],
        with_calls: vec![CallGuideSongRow {
            song: song_sample(),
            detail: "32 件・19 行".to_string(),
            updated_display: with_weekday("2026-09-05"),
            updated_by: "匿名".to_string(),
        }],
        with_calls_empty: None,
        with_calls_note: None,
        recent_edits: vec![CallGuideEditRow {
            song: song_sample(),
            label: "コールを付けた (32 件・19 行)".to_string(),
            at_display: with_weekday("2026-09-05"),
            by: "匿名".to_string(),
        }],
        recent_edits_empty: None,
        wanted_lede: content::CALL_GUIDE_WANTED_LEDE.to_string(),
        wanted: vec![song_no_artwork()],
        wanted_empty: None,
        wanted_note: Some("ほかに「コール曲」タグの付いた 1 曲は歌詞が未登録のため、ここには並べていません (歌詞が入ってから書けるようになります)。".to_string()),
        seo: seo(
            "コールガイドの進捗",
            "コールガイドがある曲、最近の編集、未整備の曲。",
            path,
            Robots::IndexFollow,
            &[("ホーム", "/")],
        ),
    }
}

fn site_meta() -> SiteMeta {
    SiteMeta {
        schema_version: SCHEMA_VERSION,
        generated_at: GENERATED_AT.to_string(),
        today_jst: TODAY.to_string(),
        today_display: crate::domain::date_display::ymd_ja(TODAY),
        data_version: Some("2026090401".to_string()),
        content_hash: Some("6c41f0e2b9d4a7c8e5f1a2b3c4d5e6f708192a3b4c5d6e7f8091a2b3c4d5e6f7".to_string()),
        app: content::app_links(),
        // 代表値でも本番と同じ関数を通す (フィクスチャだけ違う文言が出ない)。
        performer_name_options: super::emit::performer_name_options(),
        setlist_display_options: super::emit::setlist_display_options(),
        // 代表値にはお題が無いので、ナビにも出ない (本番と同じ判断を通す)。
        primary_nav: super::emit::lists::primary_nav(true),
        utility_nav: super::emit::lists::utility_nav(),
        footer_notes: content::footer_notes(),
        lyrics_license_notice: content::lyrics_license_notice(),
        lyrics_search_url: content::lyrics_search_url(),
        connect_origins: content::connect_origins(),
        site_name: content::SITE_NAME.to_string(),
        not_found: super::emit::lists::not_found(),
    }
}

/// テーマ表。実データでは 404 件 (アイドル 394 + ブランド 9 + neutral) になる。
/// 代表値では 4 件だけ出し、**値は実際に `color_engine::derive` を通した結果**にする
/// (手で書いた hex を置くと、web 側が見た目を合わせ込んだ後に実データで動く)。
fn theme_table() -> ThemeTable {
    use crate::domain::color_engine::{derive, theme_hex, ImasThemeColors};

    fn tokens(c: &ImasThemeColors) -> ThemeTokens {
        ThemeTokens {
            accent: theme_hex(c.accent),
            on_accent: theme_hex(c.on_accent),
            accent_ink: theme_hex(c.accent),
            tint: theme_hex(c.tint),
            tint_strong: theme_hex(c.tint_strong),
            chip_bg: theme_hex(c.chip_bg),
            chip_text: theme_hex(c.chip_text),
            ring: theme_hex(c.ring),
            bar: theme_hex(c.bar),
            dot: theme_hex(c.dot),
            grad_from: theme_hex(c.grad_from),
            grad_to: theme_hex(c.grad_to),
            separator: theme_hex(c.separator),
            hero_surface: theme_hex(c.hero_surface),
        }
    }
    fn pair(seed: Option<&str>, brand: Option<&str>) -> ThemePair {
        ThemePair {
            light: tokens(&derive(seed, brand, false)),
            dark: tokens(&derive(seed, brand, true)),
        }
    }

    let mut themes = std::collections::BTreeMap::new();
    // ブランド色は brands.color の値だけを渡す。**ブランド id を seed に渡さない**
    // (first_valid_hex の doc: "876" が #887766 として通ってしまう)。
    themes.insert("neutral".to_string(), pair(None, None));
    themes.insert("brand:ml".to_string(), pair(None, Some("#ffc30b")));
    themes.insert("brand:cg".to_string(), pair(None, Some("#2681c8")));
    themes.insert("idol:ml_kasuga_mirai".to_string(), pair(Some("#f39800"), Some("#ffc30b")));
    themes.insert("idol:ml_mogami_shizuka".to_string(), pair(Some("#0077dd"), Some("#ffc30b")));
    ThemeTable { schema_version: SCHEMA_VERSION, themes }
}

fn event_page(reference: &Ref, empty: bool) -> EventPage {
    let key = path_key(&reference.id, reserved_for("events"), "events");
    EventPage {
        schema_version: SCHEMA_VERSION,
        id: reference.id.clone(),
        path: reference.path.clone(),
        name: reference.name.clone(),
        name_kana: Some("さんぷるらいぶ".to_string()),
        theme_key: reference.theme_key.clone(),
        brand: Some(brand_ml()),
        joint_brands: if empty { vec![] } else { vec![brand_cg()] },
        kind: "live".to_string(),
        kind_label: content::kind_label("live").to_string(),
        date_display: range_label_ja(Some("2026-04-03"), Some("2026-04-04"), "2026-04-01"),
        date_badge: Some(DateBadge::from_ymd("2026-04-03")),
        is_upcoming: true,
        ticket: Some(TicketInfo {
            sales: vec![TicketSaleItem {
                id: "ts_sample".to_string(),
                name: "先行抽選".to_string(),
                kind_label: "抽選".to_string(),
                shows_label: None,
                period: Some("2/1 (日) 〜 2/20 (金)".to_string()),
                result: Some("2/25 (水)".to_string()),
                url: Some("https://example.com/apply".to_string()),
                note: None,
                source_url: "https://example.com/info".to_string(),
            }],
            url: Some("https://example.com/ticket".to_string()),
        }),
        // 0 の数は落とす規則なので、公演ゼロのライブでは帯そのものが無い。
        stat_tiles: if empty {
            vec![]
        } else {
            vec![
                tile("▤", 2, "公演", None),
                tile("≡", 46, "のべ曲数", None),
                tile("♬", 41, "異なり曲数", None),
                tile("☺", 18, "出演者", None),
            ]
        },
        // 公演ゼロのライブ (空一覧の確認)。
        shows: if empty { vec![] } else { vec![show_summary(ShowContext::InEvent)] },
        shows_empty: content::empty_text(empty, content::EMPTY_EVENT_SHOWS, None),
        tabs: detail_tabs(detail_tabs_rule::event_detail_tabs(!empty, !empty)),
        cast: if empty {
            // event_attendance は None を返しうる。
            None
        } else {
            Some(EventCast {
                shows: vec![EventCastShow {
                    show: show_sample(),
                    performers: vec![
                        EventCastMember { reference: idol_mirai(), is_lead: true, is_guest: false },
                        EventCastMember {
                            reference: idol_shizuka(),
                            is_lead: false,
                            is_guest: true,
                        },
                    ],
                }],
            })
        },
        releases: if empty {
            vec![]
        } else {
            vec![ReleaseInfo {
                id: "rel_sample".to_string(),
                title: "Blu-ray BOX".to_string(),
                kind: Some("bluray".to_string()),
                kind_label: "Blu-ray".to_string(),
                release_date: Some("2026-10-01".to_string()),
                url: None,
                display: content::release_display("Blu-ray BOX", Some("2026-10-01")),
            }]
        },
        venues: if empty { vec![] } else { vec![venue_sample()] },
        app: content::app_open_deeplink("event", &super::url::url_segment(&key)),
        article: None,
        seo: seo(
            &reference.name,
            "ライブの公演・セットリスト・出演者。",
            &reference.path,
            Robots::IndexFollow,
            &[("ホーム", "/"), ("ライブ", "/events/")],
        ),
    }
}

/// 公演の要約。本番と同じ規則で文脈ごとに形が変わる (見出し・副題・会場名)。
fn show_summary(context: ShowContext) -> ShowSummary {
    let (title, show_label) = match context {
        ShowContext::InEvent => ("DAY1".to_string(), None),
        ShowContext::Home | ShowContext::AtVenue => (event_sample().name, Some("DAY1".to_string())),
    };
    ShowSummary {
        reference: show_sample(),
        title,
        show_label,
        date: "2026-04-03".to_string(),
        date_badge: DateBadge::from_ymd("2026-04-03"),
        venue_label: (context != ShowContext::AtVenue).then(|| "幕張メッセ".to_string()),
        hall: Some("イベントホール".to_string()),
        start_time_display: Some("17:00 開演".to_string()),
        setlist_count: 23,
    }
}

fn show_page() -> ShowPage {
    let reference = show_sample();
    let event = event_sample();
    ShowPage {
        schema_version: SCHEMA_VERSION,
        is_character_live: false,
        id: reference.id.clone(),
        path: reference.path.clone(),
        heading: event.name.clone(),
        show_label: Some("DAY1".to_string()),
        date_badge: DateBadge::from_ymd("2026-04-03"),
        is_upcoming: false,
        theme_key: reference.theme_key.clone(),
        event,
        brand: Some(brand_ml()),
        fact_rows: vec![
            fact("開演", "17:00", "plain"),
            ProfileRow {
                label: "会場".to_string(),
                value: "幕張メッセ".to_string(),
                style: "plain".to_string(),
                link: Some(venue_sample().path),
            },
            fact("ホール", "イベントホール", "plain"),
            fact("所在地", "千葉市", "plain"),
        ],
        stat_tiles: vec![tile("≡", 3, "曲", None), tile("☺", 2, "出演者", None)],
        setlist_sections: vec![
            SetlistSection {
                label: None,
                rows: vec![
                    // 原唱者 2 人のうち 1 人だけが歌う行 (オリメン一部・いたのに歌わなかった人付き)。
                    SetlistRow {
                        id: "si_1".to_string(),
                        number: Some(1),
                        notes: Some("M@STER VERSION".to_string()),
                        unit_label: Some("765MILLION ALLSTARS".to_string()),
                        song: song_sample(),
                        performers: vec![PerformerRef {
                            reference: idol_mirai(),
                            cast_name: Some("山崎はるか".to_string()),
                            cast_kind: CastKind::Voice,
                        }],
                        full_cast_label: None,
                        lineup: Some(LineupNote {
                            kind: Lineup::Partial,
                            label: "オリメン 1/2".to_string(),
                            missing: Some(MissingOriginals {
                                label: "不参加".to_string(),
                                idols: vec![idol_shizuka()],
                            }),
                        }),
                        is_cover: false,
                        first_performance_label: None,
                        first_performance_note: None,
                    new_performer_debut_labels: Vec::new(),
                        history: Vec::new(),
                        // 共通衣装は「全員」と書かず、着用者の括弧を付けない。
                        costumes: vec![SetlistCostume {
                            id: "cos_sample_common".to_string(),
                            label: "THE@TER WAVE 共通衣装".to_string(),
                        }],
                    },
                    // 歌唱メンバーが記録されていない行 (実データに多い)。
                    SetlistRow {
                        id: "si_2".to_string(),
                        number: Some(2),
                        notes: Some("映像のみ".to_string()),
                        unit_label: None,
                        song: song_no_artwork(),
                        performers: vec![],
                        full_cast_label: None,
                        lineup: None,
                        is_cover: true,
                        // 着用者つきの衣装 (名前に括弧で人が付く形)。
                        // 歌唱メンバーが空でも衣装だけ分かることがある。
                        costumes: vec![SetlistCostume {
                            id: "cos_sample_solo".to_string(),
                            label: "ソロステージ衣装（春日未来）".to_string(),
                        }],
                        first_performance_label: None,
                        first_performance_note: None,
                    new_performer_debut_labels: Vec::new(),
                        history: Vec::new(),
                    },
                ],
            },
            // アンコール: 出演者全員で歌う行 (名前は畳む)。
            SetlistSection {
                label: Some("アンコール".to_string()),
                rows: vec![SetlistRow {
                    id: "si_3".to_string(),
                    number: Some(3),
                    notes: None,
                    unit_label: None,
                    song: song_sample(),
                    performers: vec![
                        PerformerRef {
                            reference: idol_mirai(),
                            cast_name: Some("山崎はるか".to_string()),
                            cast_kind: CastKind::Voice,
                        },
                        PerformerRef {
                            reference: idol_shizuka(),
                            cast_name: Some("田所あずさ".to_string()),
                            cast_kind: CastKind::Voice,
                        },
                    ],
                    full_cast_label: Some("全員".to_string()),
                    lineup: Some(LineupNote {
                        kind: Lineup::Original,
                        label: "オリメン".to_string(),
                        missing: None,
                    }),
                    is_cover: false,
                    first_performance_label: None,
                    first_performance_note: None,
                    new_performer_debut_labels: Vec::new(),
                        history: Vec::new(),
                    // 衣装の記録が無い行 (実データではこちらが大多数)。
                    costumes: vec![],
                }],
            },
        ],
        setlist_empty: None,
        costumes: vec![
            ShowCostume {
                id: "cos_sample_common".to_string(),
                name: "THE@TER WAVE 共通衣装".to_string(),
                attribution: None,
                description: Some("白基調にブランドカラーのライン".to_string()),
                source_url: Some("https://example.com/costume".to_string()),
                where_label: "1 曲目".to_string(),
            },
            // 人ごとに違う衣装 (ソロコーナー)。曲までは特定できていない記録。
            ShowCostume {
                id: "cos_sample_solo".to_string(),
                name: "ソロステージ衣装".to_string(),
                attribution: Some("春日未来".to_string()),
                description: None,
                source_url: None,
                where_label: "公演のどこか".to_string(),
            },
        ],
        // 本物は開催前でセトリが無い公演にだけ付く。器の描画を確かめるためにここへ置く。
        forecast: Some(ShowForecast {
            title: content::FORECAST_TITLE.to_string(),
            lede: content::forecast_lede(1200),
            songs: vec![
                ForecastRow {
                    rank: 1,
                    song: song_sample(),
                    percent: 83,
                    reasons: vec!["前日に歌った".to_string(), "全体曲の定番".to_string()],
                    originals: Some("オリメン 2/3: 春日未来・最上静香 · 欠席 伊吹翼".to_string()),
                },
                ForecastRow { rank: 2, song: song_no_artwork(), percent: 4, reasons: vec![], originals: None },
            ],
            notes: vec!["出演者未発表のため精度が低い".to_string()],
        }),
        cast: vec![idol_mirai(), idol_shizuka()],
        sibling_nav: super::emit::events::sibling_nav(1),
        sibling_shows: vec![show_sample()],
        app: content::app_open_deeplink("show", "sh_sample_1"),
        seo: seo(
            "DAY1",
            "セットリストと歌唱メンバー。",
            &reference.path,
            Robots::IndexFollow,
            &[("ホーム", "/"), ("ライブ", "/events/")],
        ),
    }
}

fn song_page(reference: &Ref, minimal: bool) -> SongPage {
    SongPage {
        schema_version: SCHEMA_VERSION,
        // 代表値でも本番と同じ判断 (content::LYRICS_ON_WEB) を通す。
        lyrics: LyricsBlock {
            available: content::LYRICS_ON_WEB,
            status_label: content::lyrics_status_label(),
            note: content::lyrics_note(),
            // 掲示するのは出面の許諾番号だけ (アプリの番号を出面に掲示しない)。
            license_note: content::web_license_number().map(content::lyrics_on_web_note),
            source_url: content::LYRICS_ON_WEB
                .then(|| format!("{}/songs/ml_mirai/lyrics", content::API_ORIGIN)),
            read_label: content::LYRICS_ON_WEB.then(|| content::LYRICS_READ_LABEL.to_string()),
            call_guide: content::LYRICS_ON_WEB.then(content::call_guide_vocabulary),
            // 代表値は 2 人で歌う曲として、パート分けの色と名前が描ける形にしておく。
            part_cast: if minimal {
                Vec::new()
            } else {
                vec![
                    LyricPartCastMember {
                        id: "ml_kasuga_mirai".to_string(),
                        name: "未来".to_string(),
                        theme_key: super::theme::idol_key("ml_kasuga_mirai"),
                    },
                    LyricPartCastMember {
                        id: "ml_mogami_shizuka".to_string(),
                        name: "静香".to_string(),
                        theme_key: super::theme::idol_key("ml_mogami_shizuka"),
                    },
                ]
            },
            // 代表値は 2 人で歌う曲なので、塗るのはブランドの色。
            share_theme_key: super::theme::brand_key("ml"),
        },
        // 代表値でもコミュニティ集計が入る形にしておく (器だけ空にしない)。
        community: SongCommunity {
            tags: vec![tag_kawaii_chip()],
            favorites: 34,
            penlight: vec![PenlightSetDto { key: "pink_white".to_string(), count: 5 }],
        },
        has_community: true,
        tabs: detail_tabs(detail_tabs_rule::song_detail_tabs(true)),
        id: reference.id.clone(),
        path: reference.path.clone(),
        title: reference.name.clone(),
        title_kana: if minimal { None } else { Some("さんきゅー".to_string()) },
        theme_key: reference.theme_key.clone(),
        brand: Some(brand_ml()),
        // 合同曲は参加ブランドを添えて札を出す。ふつうの曲は空 + None。
        joint_brands: if minimal { vec![] } else { vec![brand_cg()] },
        collab_label: (!minimal).then(|| content::SONG_COLLAB_LABEL.to_string()),
        kamisabi_label: (!minimal).then(|| content::SONG_KAMISABI_LABEL.to_string()),
        note: (!minimal).then(|| "ミリシタ 1 周年記念楽曲".to_string()),
        // 種別は実データの語彙 (solo / unit / all / cover / tie_in) から取る。
        song_type_label: content::song_type_label(if minimal { "cover" } else { "all" })
            .map(str::to_string),
        release_date: if minimal { None } else { Some("2019-03-13".to_string()) },
        credits: if minimal {
            vec![]
        } else {
            vec![
                CreditGroup {
                    role: "作詞".to_string(),
                    display: "山崎寛子".to_string(),
                },
                CreditGroup {
                    role: "作曲".to_string(),
                    display: "睦月周平 / EFFY".to_string(),
                },
            ]
        },
        artwork_url: reference.artwork_url.clone(),
        apple_music_url: if minimal {
            None
        } else {
            Some("https://music.apple.com/jp/song/1451234567".to_string())
        },
        original_artists: if minimal { vec![] } else { vec![idol_mirai(), idol_shizuka()] },
        other_artists: vec![],
        unit: if minimal { None } else { Some(unit_sample()) },
        unit_label: if minimal { None } else { Some("765MILLION ALLSTARS".to_string()) },
        parent_note: None,
        variants: if minimal { vec![] } else { vec![song_variant()] },
        performance_count: if minimal { 0 } else { 12 },
        stat_tiles: if minimal {
            vec![]
        } else {
            vec![
                tile("♪", 12, "回披露", Some("#song-history")),
                tile("☺", 2, "歌唱アイドル", None),
            ]
        },
        history_empty: content::empty_text(minimal, content::EMPTY_SONG_HISTORY, None),
        performance_history: if minimal {
            vec![]
        } else {
            vec![PerformanceRow {
                show: show_sample(),
                event: event_sample(),
                date: "2026-04-03".to_string(),
                date_badge: DateBadge::from_ymd("2026-04-03"),
                venue: Some("幕張メッセ".to_string()),
                number: 1,
                place_display: "DAY1 ・ 幕張メッセ".to_string(),
                performers_display: Some("春日未来・最上静香・伊吹翼 ほか 9 人".to_string()),
                ordinal_label: crate::domain::song_detail_queries::performance_ordinal_label(12),
            }]
        },
        frequent_singers: if minimal {
            vec![]
        } else {
            vec![SingerRow { idol: idol_mirai(), times: 8, total: 12 }]
        },
        co_occurring: if minimal {
            vec![]
        } else {
            vec![CoOccurRow { song: song_variant(), together: 5 }]
        },
        related: if minimal { vec![] } else { vec![song_variant()] },
        // 曲に deeplink は無い (DeeplinkRouter が受けない)。
        fact_rows: if minimal {
            vec![]
        } else {
            vec![
                fact("リリース", "2019-03-13", "monospaced"),
                fact("収録", "Thank You!", "plain"),
                fact("シリーズ", "THE IDOLM@STER MILLION THE@TER WAVE", "plain"),
                fact("再生時間", "4:32", "monospaced"),
                fact("JASRAC 作品コード", "123-4567-8", "monospaced"),
            ]
        },
        app: content::app_open_plain(),
        // 読みもの (曲の記事) の見本。最小の版は記事なし。
        article: (!minimal).then(|| WebArticle {
            title: content::ARTICLE_SECTION_TITLE.to_string(),
            kind_label: "曲".to_string(),
            notice: None,
            blocks: vec![
                WebArticleBlock {
                    kind: WebArticleBlockKind::Heading,
                    runs: vec![WebArticleRun { text: "ライブでの見どころ".to_string(), href: None }],
                    items: vec![],
                },
                WebArticleBlock {
                    kind: WebArticleBlockKind::Paragraph,
                    runs: vec![
                        WebArticleRun { text: "サビでは客席が".to_string(), href: None },
                        WebArticleRun { text: "ペンラ芸".to_string(), href: Some(word_penlight_path()) },
                        WebArticleRun { text: "でそろう。".to_string(), href: None },
                    ],
                    items: vec![],
                },
            ],
            footnote: content::article_footnote(2, 2),
            glossary_link: nav(content::GLOSSARY_LINK_LABEL, GLOSSARY_FIXTURE_PATH, false, None, None),
        }),
        seo: seo(
            &reference.name,
            "クレジット・歌唱アイドル・披露履歴。",
            &reference.path,
            Robots::IndexFollow,
            &[("ホーム", "/"), ("楽曲", "/songs/")],
        ),
    }
}

/// 派生曲 (親へのリンクを持つ)。
fn song_variant_page() -> SongPage {
    let reference = song_variant();
    let mut page = song_page(&reference, false);
    page.parent_note = Some(LinkedNote {
        before: content::PARENT_SONG_NOTE_BEFORE.to_string(),
        link: song_sample(),
        after: content::PARENT_SONG_NOTE_AFTER.to_string(),
    });
    page.variants = vec![];
    page.song_type_label = content::song_type_label("solo").map(str::to_string);
    page
}

fn idol_page(reference: &Ref) -> IdolPage {
    IdolPage {
        schema_version: SCHEMA_VERSION,
        tabs: detail_tabs(detail_tabs_rule::idol_detail_tabs(true)),
        live_empty: None,
        stat_tiles: vec![
            tile("♪", 2, "持ち曲", Some("#idol-songs")),
            tile("▤", 1, "出演公演", Some("#idol-shows")),
        ],
        tags: vec![tag_genki_chip()],
        id: reference.id.clone(),
        path: reference.path.clone(),
        name: reference.name.clone(),
        name_kana: Some("かすがみらい".to_string()),
        theme_key: reference.theme_key.clone(),
        brand: Some(brand_ml()),
        brands: vec![brand_ml()],
        profile_rows: vec![
            ProfileRow {
                label: "よみ".to_string(),
                value: "かすがみらい".to_string(),
                style: "plain".to_string(),
                link: None,
            },
            ProfileRow {
                label: "誕生日".to_string(),
                value: "4月3日".to_string(),
                style: "plain".to_string(),
                link: Some("/idols/birth-month/4/".to_string()),
            },
            ProfileRow {
                label: "カラー".to_string(),
                value: "#f39800".to_string(),
                style: "colorSwatch".to_string(),
                link: None,
            },
        ],
        current_voice_actor: Some("山崎はるか".to_string()),
        // CV の交代が無いアイドルでは履歴は空 (現任の行と同じことしか言わないので出さない)。
        voice_actor_history: vec![],
        units: vec![unit_sample()],
        songs_empty: None,
        song_sections: vec![IdolSongSection {
            heading: "ユニット曲".to_string(),
            short_heading: "ユニット".to_string(),
            anchor: "idol-songs-unit".to_string(),
            songs: vec![IdolSongRow {
                song: song_sample(),
                role: Some("original".to_string()),
                release_date: Some("2019-03-13".to_string()),
                release_display: Some("2019年3月13日(水)".to_string()),
                performance_count: 12,
                subtitle: Some("765MILLION ALLSTARS ・ 2019年3月13日(水) ・ 12 回披露".to_string()),
            }],
        }],
        performed_songs: vec![IdolPerformedRow {
            song: song_variant(),
            times: 3,
            subtitle: Some("派生曲 ・ 3 回披露".to_string()),
        }],
        shows: vec![IdolShowRow {
            show: show_sample(),
            event: event_sample(),
            date: "2026-04-03".to_string(),
            date_badge: DateBadge::from_ymd("2026-04-03"),
            venue_label: Some("幕張メッセ".to_string()),
            song_count: 7,
            subtitle: Some("DAY1 ・ 幕張メッセ".to_string()),
        }],
        description: None,
        app: content::app_open_plain(),
        article: None,
        seo: seo(
            &reference.name,
            "プロフィール・CV・所属ユニット・持ち曲・出演公演。",
            &reference.path,
            Robots::IndexFollow,
            &[("ホーム", "/"), ("アイドル", "/idols/")],
        ),
    }
}

fn unit_page(reference: &Ref, empty: bool) -> UnitPage {
    UnitPage {
        schema_version: SCHEMA_VERSION,
        tabs: detail_tabs(detail_tabs_rule::unit_detail_tabs(!empty)),
        tags: vec![tag_genki_chip()],
        id: reference.id.clone(),
        path: reference.path.clone(),
        name: reference.name.clone(),
        name_kana: if empty { None } else { Some("さんぷるゆにっと".to_string()) },
        name_alt: if empty { None } else { Some("Sample Unit".to_string()) },
        theme_key: reference.theme_key.clone(),
        kind_label: content::unit_kind_label(!empty).to_string(),
        brand: if empty { None } else { Some(brand_ml()) },
        members: if empty { vec![] } else { vec![idol_mirai(), idol_shizuka()] },
        members_empty: content::empty_text(empty, content::EMPTY_UNIT_MEMBERS, None),
        songs: if empty { vec![] } else { vec![song_sample()] },
        songs_empty: content::empty_text(empty, content::EMPTY_UNIT_SONGS, None),
        app: content::app_open_plain(),
        article: None,
        seo: seo(
            &reference.name,
            "メンバーとユニット曲。",
            &reference.path,
            Robots::IndexFollow,
            &[("ホーム", "/"), ("ユニット", "/units/")],
        ),
    }
}

fn venue_page(reference: &Ref, minimal: bool) -> VenuePage {
    VenuePage {
        schema_version: SCHEMA_VERSION,
        id: reference.id.clone(),
        path: reference.path.clone(),
        name: reference.name.clone(),
        name_kana: if minimal { None } else { Some("まくはりめっせ".to_string()) },
        theme_key: "neutral".to_string(),
        // 都道府県が空の会場が 35 件ある。一覧では「未分類」に集める。
        prefecture: if minimal { None } else { Some("千葉県".to_string()) },
        location_display: if minimal { None } else { Some("千葉県 千葉市美浜区".to_string()) },
        capacity: if minimal { None } else { Some(9000) },
        halls: if minimal {
            vec![]
        } else {
            vec![super::emit::places::hall_row("イベントホール".to_string(), Some(9000))]
        },
        past_names: if minimal {
            vec![]
        } else {
            vec![VenueNameRow {
                name: "日本コンベンションセンター".to_string(),
                period_display: Some("〜 1999-03-31".to_string()),
            }]
        },
        fact_rows: if minimal {
            vec![]
        } else {
            vec![
                fact("所在", "千葉県 千葉市美浜区", "plain"),
                fact("収容人数", "9000人", "monospaced"),
                fact("別名", "幕張", "plain"),
            ]
        },
        events: if minimal { vec![] } else { vec![event_sample()] },
        shows: if minimal { vec![] } else { vec![show_summary(ShowContext::AtVenue)] },
        shows_empty: content::empty_text(minimal, content::EMPTY_SHOW_RECORDS, None),
        app: content::app_open_plain(),
        seo: seo(
            &reference.name,
            "この会場で行われたライブと公演。",
            &reference.path,
            Robots::IndexFollow,
            &[("ホーム", "/"), ("会場", "/venues/")],
        ),
    }
}

fn brand_page(reference: &Ref, noindex: bool) -> BrandPage {
    BrandPage {
        schema_version: SCHEMA_VERSION,
        id: reference.id.clone(),
        path: reference.path.clone(),
        name: reference.name.clone(),
        short_name: reference.sub.clone(),
        theme_key: reference.theme_key.clone(),
        idols: if noindex { vec![] } else { vec![idol_mirai(), idol_shizuka()] },
        idols_empty: content::empty_text(noindex, content::EMPTY_BRAND_IDOLS, None),
        units: if noindex { vec![] } else { vec![unit_sample()] },
        recent_events: if noindex { vec![] } else { vec![event_sample()] },
        top_songs: if noindex { vec![] } else { vec![song_sample()] },
        // `other` (他フランチャイズの合同ライブ曲) は一覧の入口をひとつも作らない。
        // 作ると「既定フィルタは other を含めない」というコアの規則と、一覧の入口が
        // 存在するという事実が食い違う。到達は検索と個別ページからだけ
        // (`Ctx::brand_list_path` が `other` に None を返す)。
        stat_tiles: if noindex {
            vec![]
        } else {
            vec![
                tile("♪", 210, "ライブ", Some("/events/brand/ml/")),
                tile("♬", 600, "楽曲", Some("/songs/brand/ml/")),
                tile("☺", 52, "アイドル", Some("/idols/brand/ml/")),
                tile("❋", 300, "ユニット", Some("/units/brand/ml/")),
            ]
        },
        seo: seo(
            &reference.name,
            "ブランドのアイドル・ユニット・ライブ・楽曲。",
            &reference.path,
            if noindex { Robots::NoindexFollow } else { Robots::IndexFollow },
            &[("ホーム", "/"), ("ブランド", "/brands/")],
        ),
    }
}

// --- 一覧 -------------------------------------------------------------------

fn event_list_item(reference: &Ref, kind: &str) -> EventListItem {
    EventListItem {
        reference: reference.clone(),
        date_badge: Some(DateBadge::from_ymd("2026-04-03")),
        end_display: until_display(Some("2026-04-03"), Some("2026-04-04")),
        brand_mark: Some(brand_ml()),
        venue_display: Some("幕張メッセ".to_string()),
        show_count_display: Some("2 公演".to_string()),
        kind: kind.to_string(),
        kind_label: content::kind_chip(kind).map(str::to_string),
    }
}

fn event_list_page(path: &str, title: &str, kind: EventListKind, empty: bool) -> EventListPage {
    EventListPage {
        schema_version: SCHEMA_VERSION,
        path: path.to_string(),
        title: title.to_string(),
        kind,
        groups: if empty {
            vec![]
        } else {
            vec![
                YearGroup {
                    year: "2026年".to_string(),
                    events: vec![event_list_item(&event_sample(), "live")],
                    months: vec![MonthSpan { number: "9".to_string(), unit: "月".to_string(), count: 1 }],
                },
                YearGroup {
                    year: "2025年".to_string(),
                    events: vec![event_list_item(&event_weird_id(), "festival")],
                    months: vec![MonthSpan { number: "9".to_string(), unit: "月".to_string(), count: 1 }],
                },
            ]
        },
        // 入口だけ開催済みの最新の年を添え、続きへ送る。
        recent_past: (path == "/events/").then(|| YearGroup {
            year: "2025年".to_string(),
            events: vec![event_list_item(&event_weird_id(), "festival")],
            months: vec![MonthSpan { number: "9".to_string(), unit: "月".to_string(), count: 1 }],
        }),
        recent_past_title: (path == "/events/").then(|| "開催済み (2025年)".to_string()),
        next: (path == "/events/")
            .then(|| nav("開催済みのライブをすべて見る", "/events/past/", false, None, Some(827))),
        scope: FilterAxis::new(
            content::FILTER_SCOPE_EVENTS,
            vec![
                nav("今後のライブ", "/events/upcoming/", path == "/events/upcoming/", None, Some(24)),
                nav("開催済み", "/events/past/", path == "/events/past/", None, Some(827)),
                nav(content::CALENDAR_TITLE, CALENDAR_PATH, false, None, None),
            ],
        ),
        // 本番と同じ規則: 年の軸は開催済みの側だけ。
        filters: filter_axes([
            FilterAxis::new(
                content::FILTER_AXIS_YEAR,
                if matches!(kind, EventListKind::Past | EventListKind::PastYear) {
                    vec![
                        nav("2026", "/events/past/2026/", false, None, Some(40)),
                        nav("2025", "/events/past/2025/", false, None, Some(52)),
                    ]
                } else {
                    vec![]
                },
            ),
            FilterAxis::new(
                content::FILTER_AXIS_BRAND,
                vec![
                    nav("すべて", "/events/", path == "/events/", None, None),
                    nav("ミリオンライブ!", "/events/brand/ml/", path == "/events/brand/ml/", Some("brand:ml"), Some(210)),
                    nav("シンデレラガールズ", "/events/brand/cg/", false, Some("brand:cg"), Some(180)),
                ],
            ),
        ]),
        total: if empty { 0 } else { 2 },
        empty: content::empty_text(
            empty,
            if kind == EventListKind::Upcoming { content::EMPTY_UPCOMING_EVENTS } else { content::EMPTY_EVENTS },
            Some(content::EMPTY_EVENTS_BODY),
        ),
        seo: seo(title, "ライブの一覧。", path, Robots::IndexFollow, &[("ホーム", "/")]),
    }
}

fn song_list_page(path: &str, title: &str, kind: SongListKind) -> SongListPage {
    let items = vec![
        SongListItem {
            reference: song_sample(),
            release_date: Some("2019-03-13".to_string()),
            release_display: Some("2019年3月13日(水)".to_string()),
            unit_label: Some("765MILLION ALLSTARS".to_string()),
            artists_label: Some("春日未来".to_string()),
            song_type_label: Some("ユニット曲".to_string()),
            // 合同曲の札が付く行 (ブランド別の一覧でも見分けられる)。
            collab_label: Some(content::SONG_COLLAB_LABEL.to_string()),
            kamisabi_label: Some(content::SONG_KAMISABI_LABEL.to_string()),
            composer_credit: Some("作曲 高田暁".to_string()),
            cd_credit: Some("収録 THE IDOLM@STER LIVE THE@TER PERFORMANCE 01".to_string()),
            performance_count: Some(12),
            subtitle: Some("765MILLION ALLSTARS ・ 春日未来 ・ 2019年3月13日(水)".to_string()),
        },
        // `/songs/all/` の軽い行 (ref だけ・ジャケも原唱者も披露回数も無い)。
        SongListItem {
            reference: song_no_artwork(),
            release_date: None,
            release_display: None,
            unit_label: None,
            artists_label: None,
            song_type_label: None,
            collab_label: None,
            kamisabi_label: None,
            composer_credit: None,
            cd_credit: None,
            performance_count: None,
            subtitle: None,
        },
    ];
    SongListPage {
        schema_version: SCHEMA_VERSION,
        path: path.to_string(),
        title: title.to_string(),
        kind,
        brand: if matches!(kind, SongListKind::Brand) { Some(brand_ml()) } else { None },
        rows_are_light: matches!(kind, SongListKind::All),
        // 代表値でも本番と同じ関数を通す (フィクスチャだけ違うキーが出ない)。
        // ブランド別の一覧はブランドの軸をページが決めている (本番と同じ組み方)。
        query_base: (!matches!(kind, SongListKind::All)).then(|| {
            SongQuery::from_filter(&SongListFilter {
                brand_ids: if matches!(kind, SongListKind::Brand) { vec![brand_ml().id] } else { vec![] },
                ..SongListFilter::default()
            })
        }),
        fixed_axes: if matches!(kind, SongListKind::Brand) { vec!["brandIds".to_string()] } else { vec![] },
        page_sort: list_facets::song_page_sort(),
        kana_sections: vec![
            KanaSection { label: "さ".to_string(), start_index: 0 },
            KanaSection { label: "英数".to_string(), start_index: 1 },
        ],
        items,
        filters: vec![FilterAxis::new(
            content::FILTER_AXIS_BRAND,
            vec![
                nav("すべて", "/songs/", path == "/songs/", None, Some(2040)),
                nav("ミリオンライブ!", "/songs/brand/ml/", path == "/songs/brand/ml/", Some("brand:ml"), Some(600)),
            ],
        )
        .also_in_island("brandIds")],
        all_songs_link: if path == "/songs/" {
            Some(nav("派生曲・ライブ限定曲を含む全件", "/songs/all/", false, None, Some(3153)))
        } else {
            None
        },
        tags_link: if path == "/songs/" {
            Some(nav(content::TAG_LIST_LINK_LABEL, TAGS_PATH, false, None, Some(1)))
        } else {
            None
        },
        total: 2,
        empty: None,
        seo: seo(
            title,
            "楽曲の一覧。",
            path,
            // /songs/all/ は詳細ページを孤立させないためだけのハブなので index させない。
            if matches!(kind, SongListKind::All) { Robots::NoindexFollow } else { Robots::IndexFollow },
            &[("ホーム", "/")],
        ),
    }
}

fn birth_month_path(month: u32) -> String {
    format!("/idols/birth-month/{month}/")
}

/// 表の 1 行。値は `columns` と同じ並びで渡す (本番と同じ不変条件)。
fn idol_list_item(
    reference: Ref,
    name_kana: &str,
    voice_actor: &str,
    birthday: &str,
    age: &str,
    height: &str,
) -> IdolListItem {
    IdolListItem {
        reference,
        name_kana: Some(name_kana.to_string()),
        cells: [voice_actor, birthday, age, height]
            .into_iter()
            .map(|v| Some(v.to_string()))
            .collect(),
    }
}

fn idol_list_page(path: &str, title: &str, kind: IdolListKind, empty: bool) -> IdolListPage {
    IdolListPage {
        schema_version: SCHEMA_VERSION,
        path: path.to_string(),
        title: title.to_string(),
        kind,
        brand: if matches!(kind, IdolListKind::Brand) { Some(brand_ml()) } else { None },
        // 代表値でも本番と同じ組み方 (土台は絞らず、ページが決めている軸は `fixed_axes`)。
        query_base: IdolQuery::default(),
        fixed_axes: match kind {
            IdolListKind::Brand => vec!["brandIds".to_string()],
            IdolListKind::BirthMonth => vec!["birthMonth".to_string()],
            IdolListKind::Index => vec![],
        },
        page_sort: list_facets::idol_page_sort(),
        items: if empty {
            vec![]
        } else {
            vec![
                idol_list_item(idol_mirai(), "かすがみらい", "山崎はるか", "4月3日", "14歳", "156cm"),
                idol_list_item(idol_shizuka(), "もがみしずか", "田所あずさ", "6月26日", "15歳", "159cm"),
            ]
        },
        // 本番と同じ並び (`emit::lists::idol_columns` から空の列を落としたもの)。
        columns: [
            (content::IDOL_COLUMN_VOICE_ACTOR, false, None),
            (content::IDOL_COLUMN_BIRTHDAY, false, Some(IdolSortKind::Birthday)),
            (content::IDOL_COLUMN_AGE, true, Some(IdolSortKind::Age)),
            (content::IDOL_COLUMN_HEIGHT, true, Some(IdolSortKind::Height)),
        ]
        .into_iter()
        .map(|(label, numeric, sort): (&str, bool, Option<IdolSortKind>)| IdolColumn {
            label: label.to_string(),
            numeric,
            sort_key: sort.map(|k| k.key().to_string()),
        })
        .collect(),
        name_column: IdolColumn {
            label: content::IDOL_COLUMN_NAME.to_string(),
            numeric: false,
            sort_key: Some(IdolSortKind::NameKana.key().to_string()),
        },
        filters: vec![
            FilterAxis::new(
                content::FILTER_AXIS_BRAND,
                vec![
                    nav("すべて", "/idols/", path == "/idols/", None, Some(394)),
                    nav("ミリオンライブ!", "/idols/brand/ml/", path == "/idols/brand/ml/", Some("brand:ml"), Some(52)),
                ],
            )
            .also_in_island("brandIds"),
            FilterAxis::new(
                content::FILTER_AXIS_BIRTH_MONTH,
                (1..=12)
                    .map(|m| nav(&format!("{m}月"), &birth_month_path(m), path == birth_month_path(m), None, None))
                    .collect(),
            )
            .also_in_island("birthMonth"),
        ],
        total: if empty { 0 } else { 2 },
        empty: content::empty_text(empty, content::EMPTY_IDOLS, Some(content::EMPTY_IDOLS_BODY)),
        seo: seo(title, "アイドルの一覧。", path, Robots::IndexFollow, &[("ホーム", "/")]),
    }
}

/// 曲のタグの素性。曲ページの札とタグ一覧・タグページで同じもの。
fn tag_kawaii_badge() -> TagBadge {
    TagBadge {
        id: "tag_kawaii".to_string(),
        name: "かわいい".to_string(),
        // 色を持つタグ。札は themes.css の `tag:<id>` を data-theme で引く。
        theme_key: Some(theme::tag_key("tag_kawaii")),
        is_official: false,
    }
}

fn tag_kawaii_path() -> String {
    detail_path("tags", "tag_kawaii")
}

/// 曲ページの札。曲のタグなので押せる (一覧がある)。
fn tag_kawaii_chip() -> TagChipDto {
    let badge = tag_kawaii_badge();
    TagChipDto {
        id: badge.id,
        name: badge.name,
        count: 12,
        theme_key: badge.theme_key,
        is_official: badge.is_official,
        path: Some(tag_kawaii_path()),
    }
}

/// アイドル・ユニットのタグの札。一覧ページが無いので押せない (path 無し)。
fn tag_genki_chip() -> TagChipDto {
    TagChipDto {
        id: "tag_genki".to_string(),
        name: "元気".to_string(),
        count: 7,
        // 色を持たないタグ。囲む要素のテーマを継ぐので data-theme は置かない。
        theme_key: None,
        is_official: true,
        path: None,
    }
}

fn tag_list_page() -> TagListPage {
    TagListPage {
        schema_version: SCHEMA_VERSION,
        path: TAGS_PATH.to_string(),
        title: content::TAG_LIST_TITLE.to_string(),
        lede: content::TAG_LIST_LEDE.to_string(),
        items: vec![TagListItem {
            badge: tag_kawaii_badge(),
            path: tag_kawaii_path(),
            description: Some("かわいい曲につけるタグ".to_string()),
            official_label: None,
            song_count: 2,
        }],
        total: 1,
        seo: seo(
            content::TAG_LIST_TITLE,
            content::TAG_LIST_DESCRIPTION,
            TAGS_PATH,
            Robots::IndexFollow,
            &[("ホーム", "/"), ("楽曲", "/songs/")],
        ),
    }
}

const GLOSSARY_FIXTURE_PATH: &str = "/glossary/";

fn word_penlight_path() -> String {
    detail_path("words", "ペンラ芸")
}

/// 言葉のページの見本 (人が書き直した版: AI の断りなし)。
fn word_page() -> WordPage {
    let path = word_penlight_path();
    let title = "ペンラ芸".to_string();
    WordPage {
        schema_version: SCHEMA_VERSION,
        path: path.clone(),
        article: WebArticle {
            title: content::ARTICLE_SECTION_TITLE.to_string(),
            kind_label: content::GLOSSARY_KIND_WORD.to_string(),
            notice: None,
            blocks: vec![
                WebArticleBlock {
                    kind: WebArticleBlockKind::Heading,
                    runs: vec![WebArticleRun { text: "概要".to_string(), href: None }],
                    items: vec![],
                },
                WebArticleBlock {
                    kind: WebArticleBlockKind::Paragraph,
                    runs: vec![
                        WebArticleRun { text: "ペンライトの色や振り方で曲を彩ること。".to_string(), href: None },
                        WebArticleRun { text: "かわいい".to_string(), href: Some(tag_kawaii_path()) },
                        WebArticleRun { text: "曲でもよく見られる。".to_string(), href: None },
                    ],
                    items: vec![],
                },
            ],
            footnote: content::article_footnote(3, 2),
            glossary_link: nav(content::GLOSSARY_LINK_LABEL, GLOSSARY_FIXTURE_PATH, false, None, None),
        },
        seo: seo(
            &title,
            &content::word_page_description(&title, Some("ペンライトの色や振り方で曲を彩ること。")),
            &path,
            Robots::IndexFollow,
            &[("ホーム", "/"), (content::GLOSSARY_TITLE, GLOSSARY_FIXTURE_PATH)],
        ),
        title,
    }
}

/// 用語辞典の索引の見本 (曲のタグと言葉が同じ行に混ざる)。
fn glossary_page() -> GlossaryPage {
    GlossaryPage {
        schema_version: SCHEMA_VERSION,
        path: GLOSSARY_FIXTURE_PATH.to_string(),
        title: content::GLOSSARY_TITLE.to_string(),
        lede: content::GLOSSARY_LEDE.to_string(),
        sections: vec![
            GlossarySection {
                label: "か".to_string(),
                items: vec![GlossaryItem {
                    name: "かわいい".to_string(),
                    path: tag_kawaii_path(),
                    kind_label: None,
                    preview: Some("かわいらしさが前に出る曲に付けるタグ。".to_string()),
                }],
            },
            GlossarySection {
                label: "は".to_string(),
                items: vec![GlossaryItem {
                    name: "ペンラ芸".to_string(),
                    path: word_penlight_path(),
                    kind_label: Some(content::GLOSSARY_KIND_WORD.to_string()),
                    preview: Some("ペンライトの色や振り方で曲を彩ること。".to_string()),
                }],
            },
        ],
        total: 2,
        seo: seo(
            content::GLOSSARY_TITLE,
            content::GLOSSARY_DESCRIPTION,
            GLOSSARY_FIXTURE_PATH,
            Robots::IndexFollow,
            &[("ホーム", "/")],
        ),
    }
}

fn tag_page() -> TagPage {
    let path = tag_kawaii_path();
    let title = content::tag_page_title("かわいい");
    TagPage {
        schema_version: SCHEMA_VERSION,
        path: path.clone(),
        badge: tag_kawaii_badge(),
        description: Some("かわいい曲につけるタグ".to_string()),
        lede: content::tag_page_lede("かわいい"),
        // 記事のある見本 (AI の最初の版・リンクの付いた文と付かない文・箇条書き)。
        article: Some(WebArticle {
            title: content::ARTICLE_SECTION_TITLE.to_string(),
            kind_label: content::GLOSSARY_KIND_SONG_TAG.to_string(),
            notice: Some(content::ARTICLE_INITIAL_AI_NOTICE.to_string()),
            blocks: vec![
                WebArticleBlock {
                    kind: WebArticleBlockKind::Heading,
                    runs: vec![WebArticleRun { text: "概要".to_string(), href: None }],
                    items: vec![],
                },
                WebArticleBlock {
                    kind: WebArticleBlockKind::Paragraph,
                    runs: vec![
                        WebArticleRun { text: "かわいらしさが前に出る曲に付けるタグ。似たタグに".to_string(), href: None },
                        WebArticleRun { text: "かわいい".to_string(), href: Some(path.clone()) },
                        WebArticleRun { text: "がある。".to_string(), href: None },
                    ],
                    items: vec![],
                },
                WebArticleBlock {
                    kind: WebArticleBlockKind::List,
                    runs: vec![],
                    items: vec![
                        vec![WebArticleRun { text: "振り付けが愛らしい".to_string(), href: None }],
                        vec![WebArticleRun { text: "歌い方が甘い".to_string(), href: None }],
                    ],
                },
            ],
            footnote: content::article_footnote(1, 1),
            glossary_link: nav(content::GLOSSARY_LINK_LABEL, GLOSSARY_FIXTURE_PATH, false, None, None),
        }),
        items: vec![
            TagSongRow {
                reference: song_sample(),
                subtitle: Some("765MILLION ALLSTARS ・ 春日未来 ・ 2019年3月13日(水)".to_string()),
                votes: 12,
                rank: 1,
            },
            // 副題もジャケも無い行。
            TagSongRow { reference: song_no_artwork(), subtitle: None, votes: 1, rank: 2 },
        ],
        total: 2,
        all_tags_link: nav(content::TAG_LIST_TITLE, TAGS_PATH, false, None, Some(1)),
        seo: seo(
            &title,
            &content::tag_page_description("かわいい", 2),
            &path,
            Robots::IndexFollow,
            &[("ホーム", "/"), ("楽曲", "/songs/"), (content::TAG_LIST_TITLE, TAGS_PATH)],
        ),
        title,
    }
}

/// カレンダー。今月 (`/calendar/`) と月のページで同じ形。2026 年 9 月の枠に、公演・リリース・
/// 誕生日・記念日・チケットを 1 つずつ置く (色と押し先の有無の組み合わせを網羅する)。
/// 枠は emit と同じ `month_grid` で組む (代表値だけ別の形にならないように)。
fn calendar_page(path: &str, key: &str) -> CalendarPage {
    use std::collections::BTreeMap;
    let show = || CalendarItem {
        sub: Some("DAY1 ・ 幕張メッセ".to_string()),
        path: Some("/shows/sh_sample_1/".to_string()),
        ..CalendarItem::new(CalendarItemKind::Show, content::CALENDAR_KIND_SHOW, "サンプルライブ", "brand:ml".to_string())
    };
    let release = || CalendarItem {
        refs: vec![song_sample(), song_no_artwork()],
        ..CalendarItem::new(CalendarItemKind::Release, content::CALENDAR_KIND_RELEASE, content::calendar_release_label(2), "neutral".to_string())
    };
    let birthday = || CalendarItem {
        path: Some("/idols/ml_kasuga_mirai/".to_string()),
        ..CalendarItem::new(CalendarItemKind::Birthday, content::CALENDAR_KIND_BIRTHDAY, "春日未来", "idol:ml_kasuga_mirai".to_string())
    };
    let anniversary = || CalendarItem {
        path: Some("/brands/ml/".to_string()),
        ..CalendarItem::new(CalendarItemKind::Anniversary, content::CALENDAR_KIND_ANNIVERSARY, content::anniversary_display("シリーズ開始", 21), "brand:ml".to_string())
    };
    let ticket = || CalendarItem {
        path: Some("/events/ev_sample/".to_string()),
        ..CalendarItem::new(CalendarItemKind::Ticket, content::CALENDAR_KIND_TICKET_DEADLINE, "サンプルライブ", "brand:ml".to_string())
    };
    let items: BTreeMap<String, Vec<CalendarItem>> = [
        ("2026-09-01", vec![ticket()]),
        ("2026-09-03", vec![release()]),
        // 4 件 = 枠には 3 件と +1。
        ("2026-09-05", vec![show(), show(), birthday(), anniversary()]),
        ("2026-09-06", vec![show()]),
    ]
    .into_iter()
    .map(|(d, v)| (d.to_string(), v))
    .collect();
    let first = chrono::NaiveDate::from_ymd_opt(2026, 9, 1).expect("実在する日付");
    let last = chrono::NaiveDate::from_ymd_opt(2026, 9, 30).expect("実在する日付");
    let weeks = month_grid(first, last, "2026-09-06", &items);
    let days: Vec<CalendarDayGroup> = items
        .into_iter()
        .map(|(date, items)| CalendarDayGroup { date_badge: DateBadge::from_ymd(&date), items })
        .collect();
    // 本番と同じ数え方 (公演 3 ・ リリース曲 2 ・ 誕生日 1 ・ 記念日 1)。
    let counts = month_counts(&days);
    let title = content::calendar_month_title(2026, 9);
    let is_index = path == CALENDAR_PATH;
    let mut seo = seo(
        if is_index { content::CALENDAR_TITLE } else { &title },
        content::CALENDAR_DESCRIPTION,
        path,
        Robots::IndexFollow,
        &[("ホーム", "/"), (content::CALENDAR_TITLE, CALENDAR_PATH)],
    );
    if is_index {
        seo.canonical = absolute(&month_path(key));
    }
    CalendarPage {
        schema_version: SCHEMA_VERSION,
        path: path.to_string(),
        title,
        summary: content::calendar_summary(&counts),
        prev: None,
        next: None,
        today_link: (!is_index).then(|| nav(content::CALENDAR_TODAY_LINK, CALENDAR_PATH, false, None, None)),
        filters: vec![
            FilterAxis::new(content::FILTER_AXIS_YEAR, vec![nav("2026", &month_path(key), true, None, Some(3))]),
            FilterAxis::new(content::FILTER_AXIS_MONTH, vec![nav("9月", &month_path(key), true, None, Some(3))]),
        ],
        weekday_labels: content::CALENDAR_WEEKDAYS.iter().map(|w| w.to_string()).collect(),
        weeks,
        empty: content::empty_text(days.is_empty(), content::EMPTY_CALENDAR_MONTH, None),
        days,
        seo,
    }
}

fn unit_list_page(path: &str, title: &str) -> UnitListPage {
    UnitListPage {
        schema_version: SCHEMA_VERSION,
        path: path.to_string(),
        title: title.to_string(),
        brand: if path.contains("/brand/") { Some(brand_ml()) } else { None },
        items: vec![
            UnitListItem {
                reference: unit_sample(),
                brand: Some(brand_ml()),
                note: None,
                member_count: 2,
                song_count: 1,
            },
            UnitListItem {
                reference: unit_empty(),
                brand: None,
                note: Some(content::UNIT_LIMITED_LABEL.to_string()),
                member_count: 0,
                song_count: 0,
            },
        ],
        kana_sections: vec![KanaSection { label: "あ".to_string(), start_index: 0 }],
        filters: vec![FilterAxis::new(
            content::FILTER_AXIS_BRAND,
            vec![
                nav("すべて", "/units/", path == "/units/", None, Some(1539)),
                nav("ミリオンライブ!", "/units/brand/ml/", path == "/units/brand/ml/", Some("brand:ml"), Some(300)),
            ],
        )],
        total: 2,
        empty: None,
        seo: seo(title, "ユニットの一覧。", path, Robots::IndexFollow, &[("ホーム", "/")]),
    }
}

/// 都道府県が空の会場をまとめる 1 ページ (実データで 35 件ある)。
const UNCLASSIFIED_PREFECTURE: &str = "未分類";

fn pref_path(prefecture: &str) -> String {
    format!("/venues/pref/{}/", super::url::url_segment(prefecture))
}

fn venue_list_page(path: &str, title: &str, prefecture: Option<&str>) -> VenueListPage {
    VenueListPage {
        schema_version: SCHEMA_VERSION,
        path: path.to_string(),
        title: title.to_string(),
        prefecture: prefecture.map(str::to_string),
        items: vec![
            VenueListItem {
                reference: venue_sample(),
                prefecture: Some("千葉県".to_string()),
                location_display: Some("千葉県 千葉市美浜区".to_string()),
                capacity: Some(9000),
                show_count: 24,
            },
            VenueListItem {
                reference: venue_broken_id(),
                prefecture: None,
                location_display: None,
                capacity: None,
                show_count: 1,
            },
        ],
        filters: vec![FilterAxis::new(
            content::FILTER_AXIS_PREFECTURE,
            vec![
                nav("すべて", "/venues/", path == "/venues/", None, Some(234)),
                nav("東京都", &pref_path("東京都"), path == pref_path("東京都"), None, Some(105)),
                nav(
                    UNCLASSIFIED_PREFECTURE,
                    &pref_path(UNCLASSIFIED_PREFECTURE),
                    path == pref_path(UNCLASSIFIED_PREFECTURE),
                    None,
                    Some(35),
                ),
            ],
        )],
        total: 2,
        empty: None,
        seo: seo(title, "会場の一覧。", path, Robots::IndexFollow, &[("ホーム", "/")]),
    }
}

fn brand_list_item(reference: &Ref) -> BrandListItem {
    BrandListItem {
        glyph: super::emit::glyph::brand_glyph(&reference.id, reference.sub.as_deref().unwrap_or(&reference.name)),
        reference: reference.clone(),
        short_name: reference.sub.clone(),
        preview_display: "ライブ 210 ・ 楽曲 600 ・ アイドル 52 ・ ユニット 300".to_string(),
    }
}

fn brand_list_page() -> BrandListPage {
    BrandListPage {
        schema_version: SCHEMA_VERSION,
        path: "/brands/".to_string(),
        title: "ブランド".to_string(),
        items: vec![brand_list_item(&brand_ml()), brand_list_item(&brand_cg()), brand_list_item(&brand_other())],
        seo: seo("ブランド", "ブランドの一覧。", "/brands/", Robots::IndexFollow, &[("ホーム", "/")]),
    }
}

fn rank_row(rank: Option<u32>, reference: Ref, value: u32, unit: &str, share_permille: u32) -> RankRow {
    RankRow { rank, reference, value, unit: unit.to_string(), share_permille }
}

fn year_bar(year: &str, value: u32, share_permille: u32, is_planned: bool) -> YearBar {
    YearBar { year: year.to_string(), short: year[2..].to_string(), value, share_permille, is_planned }
}

/// ランキング。`brand` があればそのブランドのページ (ブランド別の楽曲数は空)。
fn ranking_page(path: &str, title: &str, brand: bool) -> RankingPage {
    RankingPage {
        schema_version: SCHEMA_VERSION,
        path: path.to_string(),
        title: title.to_string(),
        lede: content::RANKING_LEDE.to_string(),
        scope: FilterAxis::new(
            content::FILTER_AXIS_BRAND,
            vec![
                nav("すべて", "/ranking/", !brand, None, None),
                nav("ミリオンライブ!", "/ranking/brand/ml/", brand, Some("brand:ml"), None),
            ],
        ),
        songs: vec![
            rank_row(Some(1), song_sample(), 42, "回", 1000),
            rank_row(Some(2), song_no_artwork(), 3, "回", 71),
        ],
        idols: vec![
            rank_row(Some(1), idol_mirai(), 120, "公演", 1000),
            rank_row(Some(2), idol_shizuka(), 118, "公演", 983),
        ],
        brand_songs: if brand {
            Vec::new()
        } else {
            vec![rank_row(None, brand_ml(), 600, "曲", 1000), rank_row(None, brand_cg(), 450, "曲", 750)]
        },
        years: vec![year_bar("2025", 40, 1000, false), year_bar("2026", 12, 300, true)],
        years_note: Some(content::ranking_years_note("2026")),
        seo: seo(title, "ランキング。", path, Robots::IndexFollow, &[("ホーム", "/")]),
    }
}

/// 年表。図は小さな手組み (2 年ぶん・各段 1 つずつ)。
fn timeline_page(path: &str, title: &str, brand: bool) -> TimelinePage {
    TimelinePage {
        schema_version: SCHEMA_VERSION,
        path: path.to_string(),
        title: title.to_string(),
        lede: content::TIMELINE_LEDE.to_string(),
        scope: FilterAxis::new(
            content::FILTER_AXIS_BRAND,
            vec![
                nav("すべて", "/timeline/", !brand, None, None),
                nav("ミリオンライブ!", "/timeline/brand/ml/", brand, Some("brand:ml"), None),
            ],
        ),
        chart: TimelineChartDto {
            width: 1100.0,
            height: 260.0,
            gutter: 76.0,
            ruler_height: 26.0,
            years: vec![
                TimelineYearTick { year: 2025, label: "2025".to_string(), x: 76.0, width: 512.0, label_x: 332.0 },
                TimelineYearTick { year: 2026, label: "2026".to_string(), x: 588.0, width: 512.0, label_x: 844.0 },
            ],
            lanes: vec![
                TimelineLaneBand { label: "節目".to_string(), y: 26.0, height: 60.0, label_y: 48.0 },
                TimelineLaneBand { label: "ライブ".to_string(), y: 86.0, height: 40.0, label_y: 111.0 },
                TimelineLaneBand { label: "楽曲".to_string(), y: 126.0, height: 134.0, label_y: 148.0 },
            ],
            milestones: vec![TimelineMilestoneMark {
                x: 600.0,
                y: 44.0,
                date_display: "2026.1.10".to_string(),
                label: "アニメ放映開始".to_string(),
                theme_key: Some("brand:ml".to_string()),
                text_x: 608.0,
                flip: false,
                date_y: 48.0,
                label_y: 63.0,
            }],
            lives: vec![TimelineLiveDot {
                x: 900.0,
                y: 110.0,
                r: 5.5,
                path: event_sample().path,
                title: "サンプル (2026.9.26)".to_string(),
                featured: true,
                theme_key: "brand:ml".to_string(),
            }],
            releases: vec![TimelineReleaseBar {
                year: 2025,
                count: 12,
                x: 86.0,
                y: 138.0,
                width: 492.0,
                height: 96.0,
                label_x: 332.0,
                label_y: 247.0,
            }],
            today_x: Some(960.0),
        },
        legend: vec![TimelineLegend { label: "節目".to_string(), note: "ゲーム・アニメの始まり。".to_string() }],
        year_lives_title: "2026年のライブ".to_string(),
        year_lives: vec![TimelineLiveRow {
            date_display: "9.26".to_string(),
            date_badge: DateBadge::from_ymd("2026-09-26"),
            event: event_sample(),
            chip: Some(content::TIMELINE_FEATURED_CHIP.to_string()),
        }],
        year_milestones_title: "2026年の節目".to_string(),
        year_milestones: vec![],
        seo: seo(title, "年表。", path, Robots::IndexFollow, &[("ホーム", "/")]),
    }
}

fn home_page() -> HomePage {
    HomePage {
        schema_version: SCHEMA_VERSION,
        path: "/".to_string(),
        today_display: "2026.09.24 THU".to_string(),
        next_countdown: Some(Countdown {
            lead: "あと".to_string(),
            value: "2".to_string(),
            unit: "日".to_string(),
            spoken: "あと2日".to_string(),
        }),
        upcoming: vec![event_list_item(&event_sample(), "live")],
        upcoming_empty: None,
        recent_shows: vec![show_summary(ShowContext::Home)],
        recent_shows_empty: None,
        recent_shows_more: nav("開催済みのライブへ", "/events/past/", false, None, None),
        polls: super::emit::lists::home_polls(),
        app_note: content::app_note(),
        stat_tiles: site_tiles(true, false),
        brands: vec![brand_list_item(&brand_ml()), brand_list_item(&brand_cg())],
        app: content::app_links(),
        seo: seo(content::SITE_NAME, content::SITE_TAGLINE, "/", Robots::IndexFollow, &[]),
    }
}

fn about_page() -> AboutPage {
    AboutPage {
        schema_version: SCHEMA_VERSION,
        path: "/about/".to_string(),
        stat_tiles: site_tiles(false, true),
        data_version: Some("2026090401".to_string()),
        content_hash: Some("6c41f0e2b9d4a7c8".to_string()),
        generated_at: GENERATED_AT.to_string(),
        today_jst: TODAY.to_string(),
        app: content::app_links(),
        // About の文面はコアが正。フィクスチャで書き直すと実物とずれる。
        sections: content::about_sections(),
        seo: seo("このサイトについて", "非公式・版権・ライセンス・アプリ。", "/about/", Robots::IndexFollow, &[("ホーム", "/")]),
    }
}

// --- 検索 / パリティ ---------------------------------------------------------

fn search_shard(kind: RefKind, prefix: &str, rows: Vec<SearchRow>) -> SearchShard {
    SearchShard {
        schema_version: SCHEMA_VERSION,
        kind,
        sep: "\u{0001}".to_string(),
        path_prefix: prefix.to_string(),
        rows,
    }
}

fn search_row(name: &str, sub: Option<&str>, key: &str, folded: &[&str]) -> SearchRow {
    SearchRow {
        n: name.to_string(),
        s: sub.map(str::to_string),
        k: key.to_string(),
        i: None,
        f: folded.join("\u{0001}"),
    }
}

fn fold_parity() -> FoldParity {
    // 代表値では手で書いた期待値を置く (実データ版は C3 が
    // `text_search_index::prepare_needle` の出力から生成する)。
    let cases = [
        ("Thank You!", "thankyou"),
        ("オネガイ！シンデレラ", "おねがいしんでれら"),
        ("ハルカ", "はるか"),
        ("HARUKA", "haruka"),
        ("か\u{3099}っこう", "がっこう"),
        ("ヴィジョン", "ゔぃじょん"),
        ("ラ・ラ・ラ", "ららら"),
        ("ＧＯ ＭＹ ＷＡＹ！！", "gomyway"),
        ("ｱｲﾄﾞﾙ", "あいどる"),
        ("ー", "ー"),
        ("ΑΣ", "ασ"),
        ("", ""),
    ];
    FoldParity {
        schema_version: SCHEMA_VERSION,
        cases: cases
            .iter()
            .map(|(i, o)| FoldCase { input: (*i).to_string(), output: (*o).to_string() })
            .collect(),
    }
}

// ---------------------------------------------------------------------------
// 書き出し
// ---------------------------------------------------------------------------

/// 代表値を `dir` に書き出す。実データは読まない。
pub fn emit(dir: &Path, pretty: bool) -> Result<Stats> {
    // フィクスチャは人が読んで直すものなので、`--pretty` の指定に関わらず常に整形する。
    let _ = pretty;
    let mut w = Writer::create(dir, true)?;

    let ev_sample = event_sample();
    let ev_weird = event_weird_id();
    let ev_empty = make_ref(RefKind::Event, "ev_empty", "公演未定のライブ", None, "neutral");
    let venue_broken = venue_broken_id();
    let broken_key = path_key(&venue_broken.id, reserved_for("venues"), "venues");

    w.write_json("meta.json", &site_meta())?;
    // themes.json だけでなく themes.css も出す。web が読むのは CSS の方で、
    // 無いと `copyGeneratedAssets` が警告してスキップし、フィクスチャで開発した
    // 画面だけが全ページ無彩色になる (`/themes.css` も 404 になる)。
    // 実データ側と同じ `theme::build_css` を通すので、色の出方も揃う。
    let themes = theme_table();
    w.write_json("themes.json", &themes)?;
    w.write_text("themes.css", &crate::web_export::theme::build_css(&themes))?;

    // --- 詳細 ---
    for (rel, page) in [
        (format!("events/{}.json", path_key(&ev_sample.id, reserved_for("events"), "events")), event_page(&ev_sample, false)),
        (format!("events/{}.json", path_key(&ev_weird.id, reserved_for("events"), "events")), event_page(&ev_weird, false)),
        (format!("events/{}.json", path_key(&ev_empty.id, reserved_for("events"), "events")), event_page(&ev_empty, true)),
    ] {
        w.write_json(&rel, &page)?;
    }
    w.write_json("shows/sh_sample_1.json", &show_page())?;
    w.write_json("songs/ml_sample.json", &song_page(&song_sample(), false))?;
    w.write_json("songs/ml_sample_variant.json", &song_variant_page())?;
    w.write_json("songs/ml_no_artwork.json", &song_page(&song_no_artwork(), true))?;
    w.write_json("idols/ml_kasuga_mirai.json", &idol_page(&idol_mirai()))?;
    w.write_json("idols/ml_mogami_shizuka.json", &idol_page(&idol_shizuka()))?;
    w.write_json("units/unit_sample.json", &unit_page(&unit_sample(), false))?;
    w.write_json("units/unit_empty.json", &unit_page(&unit_empty(), true))?;
    w.write_json("venues/venue_makuhari.json", &venue_page(&venue_sample(), false))?;
    w.write_json(&format!("venues/{broken_key}.json"), &venue_page(&venue_broken, true))?;
    w.write_json("brands/ml.json", &brand_page(&brand_ml(), false))?;
    w.write_json("brands/cg.json", &brand_page(&brand_cg(), false))?;
    w.write_json("brands/other.json", &brand_page(&brand_other(), true))?;

    // --- 一覧 ---
    w.write_json("index/home.json", &home_page())?;
    w.write_json("index/about.json", &about_page())?;
    w.write_json("index/calls.json", &call_guide_page())?;
    w.write_json("index/events.json", &event_list_page("/events/", "ライブ", EventListKind::Index, false))?;
    w.write_json("index/events-upcoming.json", &event_list_page("/events/upcoming/", "今後のライブ", EventListKind::Upcoming, false))?;
    w.write_json("index/events-past.json", &event_list_page("/events/past/", "開催済みのライブ", EventListKind::Past, false))?;
    w.write_json("index/events-past-2026.json", &event_list_page("/events/past/2026/", "2026年のライブ", EventListKind::PastYear, false))?;
    // 空の一覧 (EmptyState の確認用)。
    w.write_json("index/events-brand-ml.json", &event_list_page("/events/brand/ml/", "ミリオンライブ! のライブ", EventListKind::Brand, true))?;
    w.write_json("index/events-brand-cg.json", &event_list_page("/events/brand/cg/", "シンデレラガールズ のライブ", EventListKind::Brand, false))?;
    w.write_json("index/events-past-2025.json", &event_list_page("/events/past/2025/", "2025年のライブ", EventListKind::PastYear, false))?;
    w.write_json("index/songs.json", &song_list_page("/songs/", "楽曲", SongListKind::Index))?;
    w.write_json("index/songs-brand-ml.json", &song_list_page("/songs/brand/ml/", "ミリオンライブ! の楽曲", SongListKind::Brand))?;
    w.write_json("index/songs-brand-cg.json", &song_list_page("/songs/brand/cg/", "シンデレラガールズ の楽曲", SongListKind::Brand))?;
    w.write_json("index/songs-all.json", &song_list_page("/songs/all/", "楽曲 (全件)", SongListKind::All))?;
    w.write_json("index/idols.json", &idol_list_page("/idols/", "アイドル", IdolListKind::Index, false))?;
    w.write_json("index/idols-brand-ml.json", &idol_list_page("/idols/brand/ml/", "ミリオンライブ! のアイドル", IdolListKind::Brand, false))?;
    w.write_json("index/idols-brand-cg.json", &idol_list_page("/idols/brand/cg/", "シンデレラガールズ のアイドル", IdolListKind::Brand, false))?;
    // 誕生月は 12 ページ全部出す。1 枚だけだと月ナビのリンク切れを web 側で踏む。
    // 4 月だけ空にしてあるのは EmptyState の確認用。
    for month in 1..=12u32 {
        w.write_json(
            &format!("index/idols-birth-month-{month}.json"),
            &idol_list_page(
                &birth_month_path(month),
                &format!("{month}月生まれのアイドル"),
                IdolListKind::BirthMonth,
                month == 4,
            ),
        )?;
    }
    w.write_json("index/units.json", &unit_list_page("/units/", "ユニット"))?;
    w.write_json("index/units-brand-ml.json", &unit_list_page("/units/brand/ml/", "ミリオンライブ! のユニット"))?;
    w.write_json("index/units-brand-cg.json", &unit_list_page("/units/brand/cg/", "シンデレラガールズ のユニット"))?;
    w.write_json("index/tags.json", &tag_list_page())?;
    w.write_json("index/tags-tag_kawaii.json", &tag_page())?;
    w.write_json("glossary/index.json", &glossary_page())?;
    w.write_json("glossary/words-ペンラ芸.json", &word_page())?;
    w.write_json("index/calendar.json", &calendar_page(CALENDAR_PATH, "2026-09"))?;
    w.write_json("index/calendar-2026-09.json", &calendar_page("/calendar/2026-09/", "2026-09"))?;
    w.write_json("index/venues.json", &venue_list_page("/venues/", "会場", None))?;
    for pref in ["東京都", UNCLASSIFIED_PREFECTURE] {
        w.write_json(
            &format!("index/venues-pref-{pref}.json"),
            &venue_list_page(&pref_path(pref), &format!("{pref}の会場"), Some(pref)),
        )?;
    }
    w.write_json("index/brands.json", &brand_list_page())?;
    w.write_json("index/ranking.json", &ranking_page("/ranking/", "ランキング", false))?;
    w.write_json("index/timeline.json", &timeline_page("/timeline/", "年表", false))?;
    w.write_json("index/timeline-brand-ml.json", &timeline_page("/timeline/brand/ml/", "ミリオンライブ!の年表", true))?;
    w.write_json("index/ranking-brand-ml.json", &ranking_page("/ranking/brand/ml/", "ミリオンライブ!のランキング", true))?;

    // P名刺 (`/p/`) の台帳。無いと `/p/` だけビルドが落ちる (ページが静的に読むため)。
    w.write_json("p/catalog.json", &card_catalog())?;

    // --- 検索 ---
    let shards = [
        (RefKind::Song, "楽曲", "/songs/", "songs"),
        (RefKind::Idol, "アイドル", "/idols/", "idols"),
        (RefKind::Event, "ライブ", "/events/", "events"),
        (RefKind::Venue, "会場", "/venues/", "venues"),
    ];
    let mut shard_metas = Vec::new();
    for (kind, label, prefix, file) in shards {
        let rows = match kind {
            RefKind::Song => vec![
                search_row("Thank You!", Some("765MILLION ALLSTARS"), "ml_sample", &["thank you!", "さんきゅー"]),
                search_row("ジャケットの無い曲", None, "ml_no_artwork", &["じゃけっとの無い曲"]),
            ],
            RefKind::Idol => vec![
                search_row("春日未来", Some("ミリオンライブ!"), "ml_kasuga_mirai", &["春日未来", "かすがみらい"]),
                search_row("最上静香", Some("ミリオンライブ!"), "ml_mogami_shizuka", &["最上静香", "もがみしずか"]),
            ],
            RefKind::Event => vec![
                search_row(LONG_NAME, Some("2026"), "ev_sample", &["the idolm@ster million live! 10thlive tour act-4 road to memories 幕張"]),
                search_row("THE IDOLM@STER × ふたご星", Some("2025"), "ev_the_idolm@ster_×_ふたご", &["the idolm@ster × ふたご星"]),
            ],
            RefKind::Venue => vec![
                search_row("幕張メッセ", Some("千葉県"), "venue_makuhari", &["幕張めっせ", "まくはりめっせ"]),
                search_row("Donald E. Stephens Convention Center", None, &broken_key, &["donald e. stephens convention center"]),
            ],
            _ => vec![],
        };
        let shard = search_shard(kind, prefix, rows);
        let rel = format!("search/{file}.json");
        let bytes = serde_json::to_string(&shard)?.len() as u32;
        shard_metas.push(SearchShardMeta {
            kind,
            url: format!("/search/{file}.json"),
            label: label.to_string(),
            count: shard.rows.len() as u32,
            bytes,
        });
        w.write_json(&rel, &shard)?;
    }
    w.write_json("search/manifest.json", &SearchManifest { schema_version: SCHEMA_VERSION, shards: shard_metas })?;
    // 検索ページの文面は本番と同じ関数 (定数だけで組むので代表値も同じものになる)。
    w.write_json("index/search.json", &super::emit::search::search_page())?;
    w.write_json("parity/fold.json", &fold_parity())?;

    // --- ルート台帳 ---
    let routes = routes(&broken_key);
    w.count_pages(routes.routes.len());
    w.write_json("routes.json", &routes)?;

    let mut stats = w.into_stats();
    // 代表値のフォールバックは「危険な文字を含む会場 id」1 件だけ (長さ超過は入れていない)。
    stats.fallback_unsafe =
        routes.routes.iter().filter(|r| r.id.is_some() && r.id != r.key).count();
    stats.fallback_slugs = stats.fallback_unsafe;
    Ok(stats)
}

/// P名刺の台帳の代表値。担当 2 人 (同じブランド) と、今後の公演 1 件。
fn card_catalog() -> CardCatalog {
    let app = content::app_open_plain();
    CardCatalog {
        schema_version: SCHEMA_VERSION,
        idols: vec![idol_mirai(), idol_shizuka()],
        idol_brand_ids: [("ml_kasuga_mirai", "ml"), ("ml_mogami_shizuka", "ml")]
            .into_iter()
            .map(|(i, b)| (i.to_string(), b.to_string()))
            .collect(),
        brand_labels: [("ml", "ミリオン"), ("cg", "シンデレラ")]
            .into_iter()
            .map(|(b, l)| (b.to_string(), l.to_string()))
            .collect(),
        upcoming_shows: vec![show_sample()],
        app_store_url: app.app_store_url,
        deeplink_prefix: format!("{}://p#", content::DEEPLINK_SCHEME),
        app_open_title: app.title,
        app_open_note: app.note,
        unreadable_text: "この名刺は読み取れませんでした".to_string(),
        // 本番と同じく JSON-LD・パンくずは持たない (どこにも位置しないページ)。
        seo: SeoBlock {
            json_ld: serde_json::json!({}),
            ..seo("P名刺", "QR で受け取った P名刺を表示します。", crate::domain::producer_card::CARD_PATH, Robots::NoindexFollow, &[])
        },
    }
}

/// 代表値ぶんのルート台帳。
fn routes(broken_key: &str) -> RoutesFile {
    fn detail(kind: RouteKind, collection: &str, id: &str, key: &str, in_sitemap: bool) -> RouteEntry {
        RouteEntry {
            path: detail_path(collection, key),
            kind,
            key: Some(key.to_string()),
            id: Some(id.to_string()),
            data: format!("{collection}/{key}.json"),
            in_sitemap,
        }
    }
    /// params を取らない一覧 (`/events/` など)。
    fn listing(kind: RouteKind, path: &str, data: &str, in_sitemap: bool) -> RouteEntry {
        RouteEntry { path: path.to_string(), kind, key: None, id: None, data: data.to_string(), in_sitemap }
    }
    /// params を取る一覧 (`/events/past/[year]/` など)。`key` に param の生値を入れる。
    fn param_listing(kind: RouteKind, path: &str, key: &str, data: &str, in_sitemap: bool) -> RouteEntry {
        RouteEntry {
            path: path.to_string(),
            kind,
            key: Some(key.to_string()),
            id: None,
            data: data.to_string(),
            in_sitemap,
        }
    }

    let mut routes = vec![
        listing(RouteKind::Home, "/", "index/home.json", true),
        listing(RouteKind::About, "/about/", "index/about.json", true),
        listing(RouteKind::CallGuide, "/calls/", "index/calls.json", true),
        listing(RouteKind::Search, "/search/", "index/search.json", true),
        listing(RouteKind::EventListIndex, "/events/", "index/events.json", true),
        listing(RouteKind::EventListUpcoming, "/events/upcoming/", "index/events-upcoming.json", true),
        listing(RouteKind::EventListPast, "/events/past/", "index/events-past.json", true),
        param_listing(RouteKind::EventListPastYear, "/events/past/2026/", "2026", "index/events-past-2026.json", true),
        param_listing(RouteKind::EventListPastYear, "/events/past/2025/", "2025", "index/events-past-2025.json", true),
        param_listing(RouteKind::EventListBrand, "/events/brand/ml/", "ml", "index/events-brand-ml.json", true),
        param_listing(RouteKind::EventListBrand, "/events/brand/cg/", "cg", "index/events-brand-cg.json", true),
        listing(RouteKind::SongListIndex, "/songs/", "index/songs.json", true),
        param_listing(RouteKind::SongListBrand, "/songs/brand/ml/", "ml", "index/songs-brand-ml.json", true),
        param_listing(RouteKind::SongListBrand, "/songs/brand/cg/", "cg", "index/songs-brand-cg.json", true),
        listing(RouteKind::SongListAll, "/songs/all/", "index/songs-all.json", false),
        listing(RouteKind::IdolListIndex, "/idols/", "index/idols.json", true),
        param_listing(RouteKind::IdolListBrand, "/idols/brand/ml/", "ml", "index/idols-brand-ml.json", true),
        param_listing(RouteKind::IdolListBrand, "/idols/brand/cg/", "cg", "index/idols-brand-cg.json", true),
        // `other` 配下は掲載するが index させない。
        listing(RouteKind::UnitListIndex, "/units/", "index/units.json", true),
        param_listing(RouteKind::UnitListBrand, "/units/brand/ml/", "ml", "index/units-brand-ml.json", true),
        param_listing(RouteKind::UnitListBrand, "/units/brand/cg/", "cg", "index/units-brand-cg.json", true),
        listing(RouteKind::TagListIndex, TAGS_PATH, "index/tags.json", true),
        listing(RouteKind::CalendarIndex, CALENDAR_PATH, "index/calendar.json", true),
        param_listing(RouteKind::CalendarMonth, "/calendar/2026-09/", "2026-09", "index/calendar-2026-09.json", true),
        param_listing(RouteKind::Tag, &tag_kawaii_path(), "tag_kawaii", "index/tags-tag_kawaii.json", true),
        listing(RouteKind::GlossaryIndex, GLOSSARY_FIXTURE_PATH, "glossary/index.json", true),
        param_listing(RouteKind::Word, &word_penlight_path(), "ペンラ芸", "glossary/words-ペンラ芸.json", true),
        listing(RouteKind::VenueListIndex, "/venues/", "index/venues.json", true),
        listing(RouteKind::BrandList, "/brands/", "index/brands.json", true),
        listing(RouteKind::Ranking, "/ranking/", "index/ranking.json", true),
        listing(RouteKind::Timeline, "/timeline/", "index/timeline.json", true),
        param_listing(RouteKind::TimelineBrand, "/timeline/brand/ml/", "ml", "index/timeline-brand-ml.json", true),
        param_listing(RouteKind::RankingBrand, "/ranking/brand/ml/", "ml", "index/ranking-brand-ml.json", true),
        detail(RouteKind::Event, "events", "ev_sample", "ev_sample", true),
        detail(RouteKind::Event, "events", "ev_the_idolm@ster_×_ふたご", "ev_the_idolm@ster_×_ふたご", true),
        detail(RouteKind::Event, "events", "ev_empty", "ev_empty", true),
        detail(RouteKind::Show, "shows", "sh_sample_1", "sh_sample_1", true),
        detail(RouteKind::Song, "songs", "ml_sample", "ml_sample", true),
        detail(RouteKind::Song, "songs", "ml_sample_variant", "ml_sample_variant", true),
        detail(RouteKind::Song, "songs", "ml_no_artwork", "ml_no_artwork", true),
        detail(RouteKind::Idol, "idols", "ml_kasuga_mirai", "ml_kasuga_mirai", true),
        detail(RouteKind::Idol, "idols", "ml_mogami_shizuka", "ml_mogami_shizuka", true),
        detail(RouteKind::Unit, "units", "unit_sample", "unit_sample", true),
        detail(RouteKind::Unit, "units", "unit_empty", "unit_empty", true),
        detail(RouteKind::Venue, "venues", "venue_makuhari", "venue_makuhari", true),
        detail(
            RouteKind::Venue,
            "venues",
            "venue_donalde.stephensconventioncenter/hyattregencyo'hare",
            broken_key,
            true,
        ),
        detail(RouteKind::Brand, "brands", "ml", "ml", true),
        detail(RouteKind::Brand, "brands", "cg", "cg", true),
        detail(RouteKind::Brand, "brands", "other", "other", false),
    ];
    routes.extend((1..=12u32).map(|month| {
        param_listing(
            RouteKind::IdolListBirthMonth,
            &birth_month_path(month),
            &month.to_string(),
            &format!("index/idols-birth-month-{month}.json"),
            true,
        )
    }));
    routes.extend(["東京都", UNCLASSIFIED_PREFECTURE].iter().map(|pref| {
        param_listing(
            RouteKind::VenueListPref,
            &pref_path(pref),
            pref,
            &format!("index/venues-pref-{pref}.json"),
            true,
        )
    }));
    let noindex_paths = routes.iter().filter(|r| !r.in_sitemap).map(|r| r.path.clone()).collect();
    RoutesFile { schema_version: SCHEMA_VERSION, routes, noindex_paths }
}

// ---------------------------------------------------------------------------
// 検証
// ---------------------------------------------------------------------------

/// `dir` 以下の JSON が、対応する DTO でデシリアライズできるかを確かめる。
///
/// 手書きのフィクスチャを使い続ける場合の安全網。認識のズレはここで必ず露見する。
pub fn check(dir: &Path) -> Result<Stats> {
    let mut stats = Stats::default();
    let mut files = Vec::new();
    collect_json(dir, dir, &mut files)?;
    files.sort();
    for rel in &files {
        let path = dir.join(rel);
        let text = std::fs::read_to_string(&path)?;
        verify(rel, &text).map_err(|e| {
            WebExportError::Invariant(format!("{rel} が DTO と一致しない: {e}"))
        })?;
        stats.files += 1;
        stats.bytes += text.len() as u64;
    }
    if stats.files == 0 {
        return Err(WebExportError::Invariant(format!(
            "{} に JSON が 1 本も無い",
            dir.display()
        )));
    }
    Ok(stats)
}

/// 相対パスから型を決めてデシリアライズする。
fn verify(rel: &str, text: &str) -> std::result::Result<(), serde_json::Error> {
    fn as_<T: serde::de::DeserializeOwned>(text: &str) -> std::result::Result<(), serde_json::Error> {
        serde_json::from_str::<T>(text).map(|_| ())
    }
    let name = rel.rsplit('/').next().unwrap_or(rel);
    match rel.split('/').next().unwrap_or("") {
        _ if rel == "meta.json" => as_::<SiteMeta>(text),
        _ if rel == "themes.json" => as_::<ThemeTable>(text),
        _ if rel == "routes.json" => as_::<RoutesFile>(text),
        "index" if name == "home.json" => as_::<HomePage>(text),
        "index" if name == "about.json" => as_::<AboutPage>(text),
        "index" if name == "search.json" => as_::<SearchPage>(text),
        "index" if name == "brands.json" => as_::<BrandListPage>(text),
        "index" if name.starts_with("events") => as_::<EventListPage>(text),
        "index" if name.starts_with("songs") => as_::<SongListPage>(text),
        "index" if name == "tags.json" => as_::<TagListPage>(text),
        "index" if name.starts_with("tags-") => as_::<TagPage>(text),
        "index" if name.starts_with("calendar") => as_::<CalendarPage>(text),
        "index" if name.starts_with("idols") => as_::<IdolListPage>(text),
        "index" if name.starts_with("units") => as_::<UnitListPage>(text),
        "index" if name.starts_with("venues") => as_::<VenueListPage>(text),
        "events" => as_::<EventPage>(text),
        "shows" => as_::<ShowPage>(text),
        "songs" => as_::<SongPage>(text),
        "idols" => as_::<IdolPage>(text),
        "units" => as_::<UnitPage>(text),
        "venues" => as_::<VenuePage>(text),
        "brands" => as_::<BrandPage>(text),
        "search" if name == "manifest.json" => as_::<SearchManifest>(text),
        "search" => as_::<SearchShard>(text),
        "parity" => as_::<FoldParity>(text),
        // 未知のファイルは JSON として妥当なことだけ確かめる。
        _ => as_::<serde_json::Value>(text),
    }
}

/// `.json` を再帰的に集める (返すのは `root` からの相対パス)。
fn collect_json(root: &Path, dir: &Path, out: &mut Vec<String>) -> Result<()> {
    for entry in std::fs::read_dir(dir)? {
        let entry = entry?;
        let path = entry.path();
        if path.is_dir() {
            collect_json(root, &path, out)?;
        } else if path.extension().is_some_and(|e| e == "json") {
            let rel = path.strip_prefix(root).unwrap_or(&path).to_string_lossy().replace('\\', "/");
            out.push(rel);
        }
    }
    Ok(())
}
