//! 一覧の絞り込み・並べ替えをブラウザで行うための薄いラッパ。
//!
//! **規則はここに無い。** やることは 3 つだけ:
//!   1. Web 出面が配った生テーブル (JSON) を `RawTables` に戻す
//!   2. `snapshot_build::build` で Snapshot を組む (索引はここで組み直す。派生は配らない)
//!   3. `song_list_indexes` / `list_facets` などコアの関数をそのまま呼び、結果を JSON で返す
//!
//! 条件の解釈も並び順も、選択肢の集合も `imas-core` の domain が持っているので、アプリと web で
//! 結果が食い違う余地が無い。選択肢の型 (`SongFacets` / `IdolFacets`) も domain にあり、
//! TS 側の型は ts-rs が出す。

use imas_core::domain::snapshot::Snapshot;
use imas_core::domain::snapshot_build::{self, RawTables};
use imas_core::domain::song_list_queries::{song_list_indexes, SongQuery};
use imas_core::domain::idol_list_filtering::{
    filter_idol_list, idol_list_entries, sort_idol_list, IdolListEntry, IdolQuery,
};
use imas_core::domain::producer_card::{
    card_link_view, card_qr_link_view, decode_producer_card, producer_card_display_design,
    producer_card_face, CardLinkView, CardOshiEntry,
};
use imas_core::domain::{idol_queries, list_facets};
use imas_core::domain::lyric_display::{lyric_line_display, LyricDisplayCall};
use imas_core::domain::lyric_sync::LyricPartBreak;
use imas_core::domain::poll_v2::{voter_attributes_from_account, voter_attrs_payload};
use wasm_bindgen::prelude::*;

pub mod notes;

/// 組み立て済みの Snapshot を握るハンドル。
///
/// 生テーブルの JSON は 10MB あり、パースと索引構築で数百 ms かかる。呼ぶたびに
/// やり直さないよう、1 度だけ組んで JS 側に持たせる。
#[wasm_bindgen]
pub struct Query {
    snap: Snapshot,
    /// アイドル一覧の行。`filter_idol_list` は行の列を渡す形なので、
    /// 打鍵のたびに組み直さないよう 1 度だけ作る。
    idol_entries: Vec<IdolListEntry>,
    /// idol_id → 現任 CV 名。検索対象なので条件に毎回渡す。
    cast_names: std::collections::HashMap<String, String>,
}

#[wasm_bindgen]
impl Query {
    /// 生テーブルの JSON から組む。**索引はここで組み直す** (配られたものは使わない)。
    #[wasm_bindgen(constructor)]
    pub fn new(tables_json: &str) -> Result<Query, JsValue> {
        let raw: RawTables = serde_json::from_str(tables_json)
            .map_err(|e| JsValue::from_str(&format!("生テーブルを読めない: {e}")))?;
        let snap = snapshot_build::build(raw);
        let idol_entries = idol_list_entries(&snap);
        let cast_names = idol_queries::idol_cast_names(&snap);
        Ok(Query { snap, idol_entries, cast_names })
    }

    /// 条件に合う曲 id を、並び順どおりに返す。**絞り込みも並び替えもコアがやる。**
    ///
    /// 添字ではなく id を返すのは、ページの行と Snapshot の添字を結び付けないため。
    /// 添字で渡すと、配った生テーブルとページの生成が同じ版であることが暗黙の前提になる。
    pub fn song_ids(&self, query_json: &str) -> Result<Vec<String>, JsValue> {
        let q: SongQuery = serde_json::from_str(query_json)
            .map_err(|e| JsValue::from_str(&format!("条件を読めない: {e}")))?;
        let indexes =
            song_list_indexes(&self.snap, &q.to_filter(), q.sort_order(), q.ascending, &[], &[]);
        Ok(indexes.iter().map(|&i| self.snap.songs[i as usize].id.clone()).collect())
    }

    /// 楽曲一覧の選択肢 (`list_facets::SongFacets` の JSON)。**中身を決めるのは domain** で、JS は並べるだけ。
    pub fn facets(&self) -> Result<String, JsValue> {
        to_json(&list_facets::song_facets(&self.snap, &self.idol_entries))
    }

    /// 条件に合うアイドル id を、並び順どおりに返す。
    ///
    /// 曲と同じで、**絞り込みも並べ替えもコアがやる**。アプリの
    /// `filter_idol_list` / `sort_idol_list` をそのまま通す。
    pub fn idol_ids(&self, query_json: &str) -> Result<Vec<String>, JsValue> {
        let q: IdolQuery = serde_json::from_str(query_json)
            .map_err(|e| JsValue::from_str(&format!("条件を読めない: {e}")))?;
        let kept = filter_idol_list(&self.idol_entries, &q.to_criteria(self.cast_names.clone()));
        // 絞ったあとの行を並べ替える (アプリと同じ順序: 絞る → 並べる)。
        let kept_entries: Vec<IdolListEntry> =
            kept.iter().map(|&i| self.idol_entries[i as usize].clone()).collect();
        let order = sort_idol_list(&kept_entries, q.sort_kind(), q.ascending);
        Ok(order.iter().map(|&i| kept_entries[i as usize].idol_id.clone()).collect())
    }

    /// アイドル一覧の選択肢 (`list_facets::IdolFacets` の JSON)。
    pub fn idol_facets(&self) -> Result<String, JsValue> {
        to_json(&list_facets::idol_facets(&self.snap, &self.idol_entries))
    }

    /// 曲の総数。
    pub fn song_count(&self) -> usize {
        self.snap.songs.len()
    }
}

fn to_json(value: &impl serde::Serialize) -> Result<String, JsValue> {
    serde_json::to_string(value).map_err(|e| JsValue::from_str(&format!("選択肢を組めない: {e}")))
}

// ---------------------------------------------------------------------------
// P名刺 (`/p/`) — Snapshot を要らない、入口だけの読み解き。
// ---------------------------------------------------------------------------
//
// 名刺の形式の正は `imas_core::domain::producer_card`。ここは `decode_producer_card` /
// `card_link_view` を呼んで、ページがそのまま描ける形の JSON に詰め替えるだけ
// (TS には読み解きの判断を 1 行も書かせない)。
// `Query` (Snapshot 組み直し) を経由しないのは、名刺の読み解きが生テーブル
// (10MB 級) を要らないため。名刺ページはこれだけを wasm から呼ぶ。

/// 名刺の中身をそのまま描ける形にしたもの。フィールド名は JS 側で camelCase になる
/// (`#[serde(rename_all = "camelCase")]`)。
#[derive(serde::Serialize)]
#[serde(rename_all = "camelCase")]
struct CardView {
    name: String,
    message: String,
    since_year: Option<u16>,
    /// `p/catalog.json` の `idols` と突き合わせる。並び順は名刺の並び順のまま。
    oshi_idol_ids: Vec<String>,
    /// `card_link_view` まで通した形 (label/display/url)。TS は URL を組まない。
    links: Vec<CardLinkView>,
    show_count: Option<u32>,
    song_count: Option<u32>,
    /// `p/catalog.json` の `upcomingShows` と突き合わせる。今後の公演でなければ
    /// (台帳に無ければ) ページ側が欄ごと出さない。
    next_show_id: Option<String>,
    attended_count: u32,
    attended_truncated: bool,
    /// `"YYYY.MM.DD 時点"`。`issued_on` (`YYYY-MM-DD`、producer_card が保証する形) を
    /// 区切りだけ変えたもの (日付の規則ではなく表記の整形なので wasm 側でやる)。
    issued_on_display: String,
    /// 名刺のデザインのキー (`card_design_info().key`。既定のデザインも必ず入る)。
    /// Web は自作の画像を持たない (QR に画像は入らない) ので、自作の画像の名刺は入場証になる。
    /// ページは `data-design` に置き、CSS が並びと同梱の書体 (`/fonts/card/`) を引く。
    design: String,
    /// 自分の QR (リンクの 1 本の形。題は「QR」)。無ければ `null`。
    qr_link: Option<CardLinkView>,
}

/// 名刺の URL (または `#` の後ろだけ) を読み解く。名刺でなければ `null`。
#[wasm_bindgen]
pub fn decode_producer_card_json(text: &str) -> Result<JsValue, JsValue> {
    let Some(card) = decode_producer_card(text) else {
        return Ok(JsValue::NULL);
    };
    let design = producer_card_display_design(&card, false).key;
    let qr_link = card.qr_url.as_deref().map(card_qr_link_view);
    let view = CardView {
        name: card.name,
        message: card.message,
        since_year: card.since_year,
        oshi_idol_ids: card.oshi_idol_ids,
        links: card.links.iter().map(card_link_view).collect(),
        show_count: card.show_count,
        song_count: card.song_count,
        next_show_id: card.next_show_id,
        attended_count: card.attended.len() as u32,
        attended_truncated: card.attended_truncated,
        issued_on_display: issued_on_display(&card.issued_on),
        design,
        qr_link,
    };
    let json = to_json(&view)?;
    Ok(JsValue::from_str(&json))
}

/// 名刺の表 (91:55) に載せるもの (`producer_card_face`: 表に並べる担当をブランドごとにまとめたもの・
/// 判子の下の 1 行・数で畳んだ人数・ハンドル 1 つ・P 歴の印字)。`drawable_json` は台帳
/// (`p/catalog.json`) にある担当の `CardOshiEntry` の配列の JSON (`[{idolId, name, brandId, brandLabel}]`。
/// ページが台帳から詰めたもの)。名刺でなければ `null`。
#[wasm_bindgen]
pub fn producer_card_face_json(text: &str, drawable_json: &str) -> Result<JsValue, JsValue> {
    let Some(card) = decode_producer_card(text) else {
        return Ok(JsValue::NULL);
    };
    let drawable: Vec<CardOshiEntry> =
        serde_json::from_str(drawable_json).map_err(|e| JsValue::from_str(&e.to_string()))?;
    let json = to_json(&producer_card_face(&card, &drawable))?;
    Ok(JsValue::from_str(&json))
}

/// 歌詞の行 1 本 (Worker の `GET /songs/:id/lyrics` の `lines[]` のうち、置き方に要るところだけ)。
#[derive(serde::Deserialize)]
#[serde(rename_all = "camelCase")]
struct LyricLineInput {
    #[serde(default)]
    text: String,
    #[serde(default)]
    singers: Vec<String>,
    #[serde(default)]
    part_breaks: Vec<LyricPartBreakInput>,
    #[serde(default)]
    calls: Vec<LyricDisplayCall>,
}

#[derive(serde::Deserialize)]
struct LyricPartBreakInput {
    at: u32,
    #[serde(default)]
    singers: Vec<String>,
}

/// 歌詞 1 曲の行ごとの置き方 (`lyric_line_display`: 振り仮名・脇の字・歌う人・歌詞と同じ文字のコール)。
/// `lines_json` は Worker が返した `lines` の配列、`cast_json` はパート分けを出す原唱者の id の配列
/// (ソロ曲などパート分けを出さない曲は空。ページの `lyrics.partCast` から詰める)。
/// 返すのは行と同じ順の `LyricLineDisplay` の配列の JSON。
#[wasm_bindgen]
pub fn lyric_lines_display_json(lines_json: &str, cast_json: &str) -> Result<String, JsValue> {
    let lines: Vec<LyricLineInput> =
        serde_json::from_str(lines_json).map_err(|e| JsValue::from_str(&e.to_string()))?;
    let cast: Vec<String> = serde_json::from_str(cast_json).map_err(|e| JsValue::from_str(&e.to_string()))?;
    let out: Vec<_> = lines
        .iter()
        .map(|l| {
            let breaks: Vec<LyricPartBreak> =
                l.part_breaks.iter().map(|b| LyricPartBreak { at: b.at, singers: b.singers.clone() }).collect();
            lyric_line_display(&l.text, &l.singers, &breaks, &l.calls, &cast)
        })
        .collect();
    to_json(&out)
}

/// 投票の本文に添える投票者の属性 (`attrs`) の JSON。アプリと同じくコアの `voter_attrs_payload` が決める。
/// `account_body` は `GET /users/me/voter-attributes` の応答本文、`current_year` は P 歴の区分を数える年。
/// Web からは担当 (端末にだけある) が見えないので、担当ブランドは添えない (docs/WEB-POLLS.md)。
/// 保存していない・何も答えていないなら `None` (= 添えない)。
#[wasm_bindgen]
pub fn voter_attrs_payload_json(account_body: &str, current_year: u32) -> Option<String> {
    let attrs = voter_attributes_from_account(account_body)?;
    voter_attrs_payload(&attrs, &[], current_year)
}

/// ペアのお題の候補 id (2 人の id を小さい順に `|` でつなぐ)。同じ人や形の悪い id は `None`。
/// Web の候補ピッカーが 2 人を選んだときに使う (アプリの `pollPairKey` と同じ関数)。
#[wasm_bindgen]
pub fn poll_pair_key(a: &str, b: &str) -> Option<String> {
    imas_core::domain::poll_v2::poll_pair_key(a, b)
}

/// 締切後の属性別の結果 (男女・年代・P歴・担当のタブ)。アプリと同じくコアの `poll_segment_view` が組む。
///
/// - `segments_json`: API の `GET /polls/:id/segments` の応答本文。
/// - `overall_json`: 全体のランキング `[{"entityId","voteCount"}]` (票の多い順)。「全体では N 位」に使う。
/// - `brands_json`: `poll-pick/brands.json` の本文 (担当の区分の名前に使う)。
///
/// 返すのは画面がそのまま描ける JSON。読めなければ `None`。
#[wasm_bindgen]
pub fn poll_segment_view_json(segments_json: &str, overall_json: &str, brands_json: &str) -> Option<String> {
    use imas_core::domain::poll_v2::{poll_segment_view, BrandShortName, PollSegmentAxis, PollSegmentEntryInput};
    #[derive(serde::Deserialize)]
    #[serde(rename_all = "camelCase")]
    struct Overall {
        entity_id: String,
        vote_count: u32,
    }
    #[derive(serde::Deserialize)]
    #[serde(rename_all = "camelCase")]
    struct Brand {
        brand_id: String,
        short_name: String,
    }
    #[derive(serde::Deserialize)]
    struct Brands {
        brands: Vec<Brand>,
    }
    let overall: Vec<Overall> = serde_json::from_str(overall_json).ok()?;
    let overall: Vec<PollSegmentEntryInput> =
        overall.into_iter().map(|o| PollSegmentEntryInput { entity_id: o.entity_id, vote_count: o.vote_count }).collect();
    let brands: Vec<BrandShortName> = serde_json::from_str::<Brands>(brands_json)
        .map(|b| b.brands.into_iter().map(|b| BrandShortName { brand_id: b.brand_id, short_name: b.short_name }).collect())
        .unwrap_or_default();
    let view = poll_segment_view(segments_json, &overall, &brands)?;
    let axis = |a: PollSegmentAxis| match a {
        PollSegmentAxis::Gender => "gender",
        PollSegmentAxis::Age => "age",
        PollSegmentAxis::Career => "career",
        PollSegmentAxis::Brand => "brand",
    };
    let tabs: Vec<serde_json::Value> = view
        .tabs
        .iter()
        .map(|t| {
            serde_json::json!({
                "axis": axis(t.axis),
                "label": t.label,
                "winnersOnly": t.winners_only,
                "sections": t.sections.iter().map(|s| serde_json::json!({
                    "key": s.key,
                    "title": s.title,
                    "votersLabel": s.voters_label,
                    "hiddenNote": s.hidden_note,
                    "rows": s.rows.iter().map(|r| serde_json::json!({
                        "rank": r.rank,
                        "entityId": r.entity_id,
                        "voteCount": r.vote_count,
                        "overallNote": r.overall_note,
                    })).collect::<Vec<_>>(),
                })).collect::<Vec<_>>(),
            })
        })
        .collect();
    Some(
        serde_json::json!({
            "totalVoters": view.total_voters,
            "answeredVoters": view.answered_voters,
            "unansweredNote": view.unanswered_note,
            "tabs": tabs,
        })
        .to_string(),
    )
}

/// 披露のお題の候補 id (`show_id|song_id`)。Web の候補ピッカーが曲と公演を選んだときに使う。
#[wasm_bindgen]
pub fn poll_performance_key(show_id: &str, song_id: &str) -> String {
    imas_core::domain::poll_v2::poll_performance_key(show_id, song_id)
}

/// お題を作るページの題・説明の欄 (`field` = `"title"` / `"description"`)。アプリと同じくコアの
/// `community_limits` が数える (サーバの `.length` と同じ UTF-16 の単位・前後の空白の扱い)。
/// 返すのは `{"length","max","clamped","acceptable"}`。知らない欄は `None`。
#[wasm_bindgen]
pub fn poll_input_json(field: &str, text: &str) -> Option<String> {
    use imas_core::domain::community_limits::{clamp_input, input_is_acceptable, input_length, input_max, InputField};
    let f = match field {
        "title" => InputField::PollTitle,
        "description" => InputField::PollDescription,
        _ => return None,
    };
    let clamped = clamp_input(f, text);
    serde_json::to_string(&serde_json::json!({
        "length": input_length(f, &clamped),
        "max": input_max(f),
        "clamped": clamped,
        "acceptable": input_is_acceptable(f, text),
    }))
    .ok()
}

/// お題の 1 日の作成枠 (`GET /polls/quota` の応答本文) から作る画面の 1 文。アプリと同じくコアの
/// `poll_create_quota_note`。戻る時刻は `reset_at` (UTC) を日本時間に直したもの (サイトは日本時間で出す)。
/// 返すのは `{"text","isExhausted"}`。読めなければ `None` (出さない・送信も止めない)。
#[wasm_bindgen]
pub fn poll_create_quota_note_json(quota_body: &str) -> Option<String> {
    #[derive(serde::Deserialize)]
    struct Quota {
        limit: u32,
        remaining: u32,
        reset_at: String,
    }
    let q: Quota = serde_json::from_str(quota_body).ok()?;
    // "2026-12-20T00:00:00.000Z" の時と分。
    let time = q.reset_at.get(11..16)?;
    let hour: u32 = time.get(0..2)?.parse().ok()?;
    let minute: u32 = time.get(3..5)?.parse().ok()?;
    let note = imas_core::domain::community_limits::poll_create_quota_note(q.remaining, q.limit, (hour + 9) % 24, minute);
    serde_json::to_string(&serde_json::json!({ "text": note.text, "isExhausted": note.is_exhausted })).ok()
}

/// `"2026-10-06"` → `"2026.10.06 時点"`。既に `YYYY-MM-DD` である前提
/// (`producer_card::encode_producer_card` が保証する) で、壊れていれば原文を出す。
fn issued_on_display(issued_on: &str) -> String {
    let parts: Vec<&str> = issued_on.split('-').collect();
    match parts.as_slice() {
        [y, m, d] => format!("{y}.{m}.{d} 時点"),
        _ => issued_on.to_string(),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    /// 投票に添える属性: アカウントの値から性別・年代・P 歴の区分だけを出し、担当ブランドは出さない。
    #[test]
    fn segment_view_is_built_by_the_core() {
        let segments = r#"{"total_voters":12,"answered_voters":10,"axes":[{"axis":"gender","segments":[{"segment":"female","voters":10,"entries":[{"entity_id":"b","vote_count":6},{"entity_id":"a","vote_count":4}]},{"segment":"male","voters":2,"hidden":true,"entries":[]}]}]}"#;
        let overall = r#"[{"entityId":"a","voteCount":9},{"entityId":"b","voteCount":7}]"#;
        let json = poll_segment_view_json(segments, overall, r#"{"brands":[]}"#).expect("組める");
        let v: serde_json::Value = serde_json::from_str(&json).unwrap();
        assert_eq!(v["tabs"][0]["axis"], "gender");
        let sections = v["tabs"][0]["sections"].as_array().unwrap();
        let female = sections.iter().find(|s| s["key"] == "female").unwrap();
        assert_eq!(female["rows"][0]["entityId"], "b");
        assert_eq!(female["rows"][0]["overallNote"], "全体では 2 位");
        let male = sections.iter().find(|s| s["key"] == "male").unwrap();
        assert!(male["hiddenNote"].is_string(), "10 人に満たない区分は伏せる");
        assert!(v["unansweredNote"].as_str().unwrap().contains("2 人"));
        assert_eq!(poll_segment_view_json("broken", overall, "{}"), None);
    }

    #[test]
    fn poll_candidate_keys_match_the_core() {
        assert_eq!(poll_pair_key("b", "a").as_deref(), Some("a|b"));
        assert_eq!(poll_pair_key("a", "a"), None);
        assert_eq!(poll_performance_key("sh", "s1"), "sh|s1");
    }

    #[test]
    fn voter_attrs_payload_from_account_body() {
        let body = r#"{"voter_attributes":{"gender":"female","age":"20s","career_start_year":2020,"share_brands":true,"prompted":true}}"#;
        let json = voter_attrs_payload_json(body, 2026).expect("答えた属性がある");
        let v: serde_json::Value = serde_json::from_str(&json).unwrap();
        assert_eq!(v, serde_json::json!({ "gender": "female", "age": "20s", "career": "5-10" }));
        assert_eq!(voter_attrs_payload_json(r#"{"voter_attributes":null}"#, 2026), None);
        assert_eq!(voter_attrs_payload_json(r#"{"voter_attributes":{"prompted":true}}"#, 2026), None);
        assert_eq!(voter_attrs_payload_json("broken", 2026), None);
    }

    /// ブラウザで組んだ Snapshot が、DB から組んだものと同じ絞り込み結果を返すこと。
    ///
    /// **この出面の正しさの根拠。** 生テーブルだけを配って受け手が `build` で
    /// 組み直す方式なので、「配ったもので組んだ Snapshot」と「DB から組んだ Snapshot」が
    /// 同じ答えを出すことを固定しておく。ズレたら派生の組み直しが壊れている。
    #[test]
    fn tables_shipped_to_the_browser_give_the_same_answers_as_the_db() {
        let db = format!("{}/../../../ImasLiveDB/Resources/master.sqlite", env!("CARGO_MANIFEST_DIR"));
        let raw = imas_core::outbound::sqlite_loader::load_raw_tables(&db).expect("生テーブル");
        let from_db = imas_core::outbound::sqlite_loader::load_snapshot(&db).expect("DB から");

        // 配る経路と同じく JSON を経由させる (serde の往復も含めて確かめる)。
        let json = serde_json::to_string(&raw).expect("JSON にできる");
        let query = Query::new(&json).expect("生テーブルから組める");

        assert_eq!(query.song_count(), from_db.songs.len());

        for q in [
            r#"{}"#,
            r#"{"brandIds":["ml"]}"#,
            r#"{"brandIds":["ml"],"songType":"solo"}"#,
            r#"{"sort":"performance"}"#,
            r#"{"sort":"release","ascending":true}"#,
            r#"{"songwriter":"BNSI"}"#,
            r#"{"title":"みらい"}"#,
        ] {
            let got = query.song_ids(q).expect(q);
            let want: Vec<String> = {
                let sq: SongQuery = serde_json::from_str(q).unwrap();
                imas_core::domain::song_list_queries::song_list_indexes(
                    &from_db, &sq.to_filter(), sq.sort_order(), sq.ascending, &[], &[],
                )
                .iter()
                .map(|&i| from_db.songs[i as usize].id.clone())
                .collect()
            };
            assert_eq!(got, want, "条件 {q} で結果が違う");
        }

        // アイドル一覧も同じく、DB から組んだ Snapshot と同じ結果になること。
        let db_entries = idol_list_entries(&from_db);
        let db_casts = idol_queries::idol_cast_names(&from_db);
        for q in [
            r#"{}"#,
            r#"{"brandIds":["cg"]}"#,
            r#"{"attribute":"cute"}"#,
            r#"{"birthMonth":3}"#,
            r#"{"searchText":"はるか"}"#,
            r#"{"sort":"height"}"#,
            r#"{"sort":"kana","ascending":true}"#,
            r#"{"brandIds":["ml"],"birthMonth":7,"sort":"age"}"#,
        ] {
            let got = query.idol_ids(q).expect(q);
            let want: Vec<String> = {
                let iq: IdolQuery = serde_json::from_str(q).unwrap();
                let kept = filter_idol_list(&db_entries, &iq.to_criteria(db_casts.clone()));
                let kept_entries: Vec<IdolListEntry> =
                    kept.iter().map(|&i| db_entries[i as usize].clone()).collect();
                sort_idol_list(&kept_entries, iq.sort_kind(), iq.ascending)
                    .iter()
                    .map(|&i| kept_entries[i as usize].idol_id.clone())
                    .collect()
            };
            assert_eq!(got, want, "アイドルの条件 {q} で結果が違う");
            assert!(!want.is_empty(), "条件 {q} が 0 件では確かめたことにならない");
        }
    }

    #[test]
    fn poll_create_inputs_are_counted_by_the_core() {
        let v: serde_json::Value = serde_json::from_str(&poll_input_json("title", &"あ".repeat(90)).unwrap()).unwrap();
        assert_eq!(v["max"], 80);
        assert_eq!(v["length"], 80);
        assert_eq!(v["acceptable"], false);
        assert_eq!(v["clamped"].as_str().unwrap().chars().count(), 80);
        let blank: serde_json::Value = serde_json::from_str(&poll_input_json("title", "\u{3000}").unwrap()).unwrap();
        assert_eq!(blank["acceptable"], false, "全角空白だけは空");
        let desc: serde_json::Value = serde_json::from_str(&poll_input_json("description", "").unwrap()).unwrap();
        assert_eq!(desc["acceptable"], true, "説明は任意");
        assert!(poll_input_json("other", "x").is_none());
    }

    #[test]
    fn poll_create_quota_note_is_worded_by_the_core() {
        let left: serde_json::Value =
            serde_json::from_str(&poll_create_quota_note_json(r#"{"used":2,"limit":5,"remaining":3,"reset_at":"2026-12-20T00:00:00.000Z"}"#).unwrap()).unwrap();
        assert_eq!(left["isExhausted"], false);
        assert!(left["text"].as_str().unwrap().contains("あと3件"));
        let none: serde_json::Value =
            serde_json::from_str(&poll_create_quota_note_json(r#"{"used":5,"limit":5,"remaining":0,"reset_at":"2026-12-20T00:00:00.000Z"}"#).unwrap()).unwrap();
        assert_eq!(none["isExhausted"], true);
        assert!(none["text"].as_str().unwrap().contains("9:00"), "UTC の 0 時は日本時間の 9 時");
        assert!(poll_create_quota_note_json("{}").is_none());
    }
}
