//! お題の候補ピッカーの索引 (`poll-pick/*.json`)。docs/WEB-POLLS.md「候補ピッカー」。
//!
//! Web のお題のページで、まだ票の無い候補にも投票するために選ぶ一覧。アプリのピッカーと同じ候補を並べる:
//!
//! - 曲・アイドル・ユニット: 全件。アイドルは CV 名でも引ける (`idol_picker_search`。アプリの IdolPickerView と同じ)。
//! - ライブ: 種別 `live` で公演のあるものだけ、初日の新しい順 (アプリの PollLivePickerView と同じ
//!   `events_with_first_date(None, false, true, None)`)。
//! - 公演: 全件、新しい順。公演名・ライブ名・会場で引く。
//! - 披露: 曲を選んでから、その曲を歌った公演を選ぶ (`performances.json`)。
//!   ライブから選ぶときは `lives.json` → `setlists.json`。
//! - ブランドの短い名前と色 (`brands.json`)。締切後の担当別の結果の区分の名前と、お題の共有画像の帯に使う。
//! - アイドルの判子の略称 (`idol-marks.json`)。お題のリンクの画像に使う (アプリの判子と同じ名前)。
//! - お題のページの決まった言葉 (`texts.json`。コメントの節)。Worker が静的アセットとして読む。
//!
//! 照合の綴りはコアの [`TextSearchIndex`] の畳み済みフィールドをそのまま配る (検索索引と同じ。
//! ブラウザは `includes` するだけ)。ブランドで絞るお題は行の `b` で絞る。

use super::context::Ctx;
use super::search::SEP;
use crate::domain::date_display;
use crate::domain::event_list_queries::events_with_first_date;
use crate::domain::poll_live_pick::poll_lives;
use crate::domain::text_search_index::TextSearchIndex;
use crate::web_export::dto::*;
use std::collections::HashMap;

/// 書き出す 1 本 (ファイル名と本文)。
pub struct PickFile {
    pub file: String,
    pub json: String,
}

fn folded(index: &TextSearchIndex) -> String {
    index.folded_str_fields().join(SEP)
}

fn index(target: &str, rows: Vec<PollPickRow>) -> PollPickIndex {
    PollPickIndex { schema_version: SCHEMA_VERSION, target: target.to_string(), sep: SEP.to_string(), rows }
}

fn brand_short(ctx: &Ctx, brand_id: Option<&str>) -> Option<String> {
    brand_id.and_then(|b| ctx.brand(b)).map(|b| b.short_name.clone())
}

pub fn songs(ctx: &Ctx) -> PollPickIndex {
    let rows = ctx
        .snap
        .songs
        .iter()
        .enumerate()
        .map(|(i, s)| PollPickRow {
            i: s.id.clone(),
            n: s.title.clone(),
            s: s.unit_id
                .as_deref()
                .and_then(|u| ctx.snap.unit(u))
                .map(|u| u.name.clone())
                .or_else(|| s.unit_name.clone()),
            b: s.brand_id.clone(),
            f: folded(&ctx.snap.song_search[i]),
        })
        .collect();
    index("song", rows)
}

pub fn idols(ctx: &Ctx) -> PollPickIndex {
    let rows = ctx
        .snap
        .idols
        .iter()
        .enumerate()
        .map(|(i, idol)| PollPickRow {
            i: idol.id.clone(),
            n: idol.name.clone(),
            s: brand_short(ctx, idol.brand_id.as_deref()),
            b: idol.brand_id.clone(),
            f: folded(&ctx.snap.idol_picker_search[i]),
        })
        .collect();
    index("idol", rows)
}

pub fn units(ctx: &Ctx) -> PollPickIndex {
    let rows = ctx
        .snap
        .units
        .iter()
        .enumerate()
        .map(|(i, u)| PollPickRow {
            i: u.id.clone(),
            n: u.name.clone(),
            s: brand_short(ctx, Some(&u.brand_id)),
            b: Some(u.brand_id.clone()),
            f: folded(&ctx.snap.unit_search[i]),
        })
        .collect();
    index("unit", rows)
}

pub fn events(ctx: &Ctx) -> PollPickIndex {
    let by_id: HashMap<&str, usize> = ctx.snap.events.iter().enumerate().map(|(i, e)| (e.id.as_str(), i)).collect();
    let rows = events_with_first_date(ctx.snap, None, false, true, None)
        .into_iter()
        .filter_map(|r| by_id.get(r.event.id.as_str()).copied())
        .map(|i| {
            let e = &ctx.snap.events[i];
            let (first, last) = &ctx.event_dates[i];
            PollPickRow {
                i: e.id.clone(),
                n: e.name.clone(),
                s: date_display::range_with_weekday(first.as_deref(), last.as_deref()),
                b: e.brand_id.clone(),
                f: folded(&ctx.snap.event_search[i]),
            }
        })
        .collect();
    index("event", rows)
}

/// 公演の添字を新しい順に (同じ日はライブの中の並び順)。`show.json` の並びで、`performances.json` が指す先。
fn show_order(ctx: &Ctx) -> Vec<usize> {
    let mut order: Vec<usize> = (0..ctx.snap.shows.len()).collect();
    order.sort_by(|&a, &b| {
        let (sa, sb) = (&ctx.snap.shows[a], &ctx.snap.shows[b]);
        sb.date.cmp(&sa.date).then(sa.sort_order.cmp(&sb.sort_order)).then(a.cmp(&b))
    });
    order
}

pub fn shows(ctx: &Ctx, order: &[usize]) -> PollPickIndex {
    let rows = order
        .iter()
        .map(|&i| {
            let show = &ctx.snap.shows[i];
            let event = &ctx.snap.events[show.event as usize];
            let mut fields = vec![show.name.as_str(), event.name.as_str()];
            if let Some(v) = show.venue.as_deref() {
                fields.push(v);
            }
            PollPickRow {
                i: show.id.clone(),
                n: show.name.clone(),
                s: Some(format!("{} · {}", date_display::ymd_ja(&show.date), event.name)),
                b: event.brand_id.clone(),
                f: folded(&TextSearchIndex::new(fields)),
            }
        })
        .collect();
    index("show", rows)
}

pub fn performances(ctx: &Ctx, order: &[usize]) -> PollPickPerformances {
    let mut row_of_show = vec![0u32; ctx.snap.shows.len()];
    for (row, &i) in order.iter().enumerate() {
        row_of_show[i] = row as u32;
    }
    let by_song = (0..ctx.snap.songs.len())
        .map(|si| {
            let mut v: Vec<(u32, u32)> = ctx.snap.setlist_items_by_song[si]
                .iter()
                .map(|&ii| {
                    let item = &ctx.snap.setlist_items[ii as usize];
                    (row_of_show[item.show as usize], item.position.max(0) as u32)
                })
                .collect();
            // show.json の並び (新しい順) に揃える。同じ公演で 2 回歌ったら曲順で。
            v.sort();
            v.dedup();
            v
        })
        .collect();
    PollPickPerformances { schema_version: SCHEMA_VERSION, by_song }
}

/// 披露をライブから選ぶときのライブ (コアの [`poll_lives`])。公演は `show.json` の行で指す。
pub fn lives(ctx: &Ctx, order: &[usize]) -> PollPickLives {
    let row_of_show: HashMap<&str, u32> = order.iter().enumerate().map(|(row, &i)| (ctx.snap.shows[i].id.as_str(), row as u32)).collect();
    let (rows, shows) = poll_lives(ctx.snap, None)
        .into_iter()
        .map(|l| {
            let days = l
                .shows
                .iter()
                .map(|s| PollPickLiveShow { r: row_of_show[s.show_id.as_str()], l: s.label.clone(), d: s.date_label.clone() })
                .collect();
            let row = PollPickRow {
                i: l.event.id,
                n: l.event.name,
                s: l.date_range,
                b: l.event.brand_id,
                f: folded(&TextSearchIndex::new(&l.search_fields)),
            };
            (row, days)
        })
        .unzip();
    PollPickLives { schema_version: SCHEMA_VERSION, sep: SEP.to_string(), rows, shows }
}

/// 公演ごとの歌った曲 (show.json の行の並び)。曲順で、同じ曲は 1 つ。
pub fn setlists(ctx: &Ctx, order: &[usize]) -> PollPickSetlists {
    let by_show = order
        .iter()
        .map(|&show| {
            let mut seen = std::collections::HashSet::new();
            ctx.snap
                .sung_items_by_show(show as u32)
                .map(|ii| ctx.snap.setlist_items[ii as usize].song)
                .filter(|song| seen.insert(*song))
                .collect()
        })
        .collect();
    PollPickSetlists { schema_version: SCHEMA_VERSION, by_show }
}

/// 書き出す全部。1 回のシリアライズで本文を作る。
pub fn files(ctx: &Ctx) -> Vec<PickFile> {
    let order = show_order(ctx);
    let mut out: Vec<PickFile> = [songs(ctx), idols(ctx), units(ctx), events(ctx), shows(ctx, &order)]
        .into_iter()
        .map(|idx| PickFile { file: format!("{}.json", idx.target), json: serde_json::to_string(&idx).unwrap_or_default() })
        .collect();
    out.push(PickFile {
        file: "performances.json".to_string(),
        json: serde_json::to_string(&performances(ctx, &order)).unwrap_or_default(),
    });
    out.push(PickFile {
        file: "setlists.json".to_string(),
        json: serde_json::to_string(&setlists(ctx, &order)).unwrap_or_default(),
    });
    out.push(PickFile { file: "lives.json".to_string(), json: serde_json::to_string(&lives(ctx, &order)).unwrap_or_default() });
    out.push(PickFile { file: "brands.json".to_string(), json: serde_json::to_string(&brands(ctx)).unwrap_or_default() });
    out.push(PickFile { file: "idol-marks.json".to_string(), json: serde_json::to_string(&idol_marks(ctx)).unwrap_or_default() });
    out.push(PickFile { file: "texts.json".to_string(), json: serde_json::to_string(&texts()).unwrap_or_default() });
    out.push(PickFile { file: "create.json".to_string(), json: serde_json::to_string(&create_form(ctx)).unwrap_or_default() });
    out
}

/// お題を作るページの選択肢と上限 (アプリの作る画面と同じ表から)。
pub fn create_form(ctx: &Ctx) -> PollCreateForm {
    use crate::domain::community_limits::{input_max, poll_scope_brand_selectable, InputField, VOTE_LIMIT_PER_TARGET};
    use crate::domain::poll_category::poll_category_options;
    use crate::domain::poll_v2::{poll_subject_from_wire, poll_target_meta, POLL_DAY_OPTIONS, POLL_DEFAULT_DAYS, POLL_MANUAL_MAX, POLL_TARGETS_IN_ORDER};
    PollCreateForm {
        schema_version: SCHEMA_VERSION,
        vote_limit: VOTE_LIMIT_PER_TARGET,
        title_max: input_max(InputField::PollTitle),
        description_max: input_max(InputField::PollDescription),
        days: POLL_DAY_OPTIONS.to_vec(),
        default_days: POLL_DEFAULT_DAYS,
        manual_max: POLL_MANUAL_MAX,
        targets: POLL_TARGETS_IN_ORDER
            .into_iter()
            .map(|t| {
                let meta = poll_target_meta(t);
                PollCreateTarget {
                    subject: poll_subject_from_wire(&meta.wire).is_some(),
                    wire: meta.wire,
                    label: meta.label,
                    categories: poll_category_options(t)
                        .into_iter()
                        .map(|c| PollCreateCategory { wire: c.wire, label: c.label, hint: c.hint })
                        .collect(),
                }
            })
            .collect(),
        scope_brands: ctx
            .snap
            .brands
            .iter()
            .filter(|b| poll_scope_brand_selectable(&b.id))
            .map(|b| PollCreateBrand { brand_id: b.id.clone(), name: b.name.clone() })
            .collect(),
    }
}

/// お題のページの決まった言葉 (アプリと同じ言葉の写し)。
pub fn texts() -> PollWebTexts {
    let t = crate::domain::poll_comments::poll_comment_texts();
    PollWebTexts {
        schema_version: SCHEMA_VERSION,
        comments_title: t.section_title,
        comment_reported: t.reported_collapsed,
        comments_empty: t.empty_title,
        comments_in_app: t.web_open_in_app,
    }
}

/// ブランドの短い名前 (アプリの担当別の区分と同じ名前の素)。候補に曲もライブも来るので、
/// 「アイマス他」と「合同」も入れる (無いとブランド別の見出しが id のまま出る)。
pub fn brands(ctx: &Ctx) -> PollPickBrands {
    PollPickBrands {
        schema_version: SCHEMA_VERSION,
        brands: ctx
            .snap
            .song_brands()
            .into_iter()
            .map(|b| PollPickBrand { brand_id: b.id, short_name: b.short_name, color: b.color })
            .collect(),
    }
}

/// アイドルの判子の略称 (アプリの判子と同じ `Idol::short_name`)。
pub fn idol_marks(ctx: &Ctx) -> PollIdolMarks {
    PollIdolMarks {
        schema_version: SCHEMA_VERSION,
        idols: ctx.snap.idols.iter().map(|i| PollIdolMark { id: i.id.clone(), mark: i.short_name().to_string() }).collect(),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::domain::community::CommunitySnapshot;
    use crate::domain::text_search_index::prepare_needle;
    use crate::test_support::bundle_snapshot;

    fn with_ctx(f: impl FnOnce(&Ctx)) {
        let snap = bundle_snapshot();
        let community = CommunitySnapshot::default();
        let ctx = Ctx::new(snap, &community, "2026-12-01".to_string(), "2026-12-01T00:00:00Z".to_string(), None);
        f(&ctx);
    }

    fn hits(idx: &PollPickIndex, query: &str) -> Vec<String> {
        let needle = String::from_utf8(prepare_needle(query)).unwrap();
        idx.rows.iter().filter(|r| r.f.contains(&needle)).map(|r| r.i.clone()).collect()
    }

    #[test]
    fn 判子の略称は下の名前で全員分ある() {
        with_ctx(|ctx| {
            let marks = idol_marks(ctx);
            assert_eq!(marks.idols.len(), ctx.snap.idols.len());
            assert!(marks.idols.iter().all(|m| !m.mark.is_empty()));
            assert!(marks.idols.iter().any(|m| m.id == "sidem_天峰秀" && m.mark == "秀"));
        });
    }

    #[test]
    fn 公演ごとの歌った曲は曲順で音源再生の行を含まない() {
        with_ctx(|ctx| {
            let order = show_order(ctx);
            let sl = setlists(ctx, &order);
            assert_eq!(sl.by_show.len(), order.len());
            let mut checked = 0;
            for (row, &show) in order.iter().enumerate() {
                let sung: Vec<u32> = ctx.snap.sung_items_by_show(show as u32).map(|ii| ctx.snap.setlist_items[ii as usize].song).collect();
                let mut uniq = Vec::new();
                for s in sung {
                    if !uniq.contains(&s) {
                        uniq.push(s);
                    }
                }
                assert_eq!(sl.by_show[row], uniq);
                if !uniq.is_empty() {
                    checked += 1;
                }
            }
            assert!(checked > 0, "セトリのある公演がある");
            // 音源再生の行は入らない。
            for item in ctx.snap.setlist_items.iter().filter(|i| !i.is_sung()) {
                let row = order.iter().position(|&s| s as u32 == item.show).unwrap();
                let sung_same = ctx.snap.sung_items_by_show(item.show).any(|ii| ctx.snap.setlist_items[ii as usize].song == item.song);
                assert_eq!(sl.by_show[row].contains(&item.song), sung_same);
            }
        });
    }

    #[test]
    fn ライブから選ぶ一覧は公演の行とセトリを指す() {
        with_ctx(|ctx| {
            let order = show_order(ctx);
            let (sh, sl, l) = (shows(ctx, &order), setlists(ctx, &order), lives(ctx, &order));
            let all = poll_lives(ctx.snap, None);
            assert_eq!(l.rows.len(), all.len());
            assert_eq!(l.shows.len(), all.len());
            for ((row, days), live) in l.rows.iter().zip(&l.shows).zip(&all) {
                assert_eq!(row.i, live.event.id);
                for (day, show) in days.iter().zip(&live.shows) {
                    assert_eq!(sh.rows[day.r as usize].i, show.show_id);
                    assert_eq!(sl.by_show[day.r as usize].len(), show.entity_ids.len());
                }
            }
        });
    }

    #[test]
    fn 作る画面の選択肢はアプリと同じ表から出る() {
        with_ctx(|ctx| {
            let f = create_form(ctx);
            let wires: Vec<&str> = f.targets.iter().map(|t| t.wire.as_str()).collect();
            assert_eq!(wires, ["song", "idol", "unit", "pair", "event", "show", "performance"]);
            let pair = f.targets.iter().find(|t| t.wire == "pair").unwrap();
            assert!(!pair.subject, "ペアは主役にならない");
            assert!(pair.categories.iter().any(|c| c.wire == "looks"), "ペアはアイドル系の組");
            assert!(f.targets.iter().find(|t| t.wire == "show").unwrap().categories.iter().any(|c| c.wire == "live"));
            assert_eq!((f.title_max, f.description_max, f.vote_limit), (80, 280, 3));
            assert_eq!(f.days, [7, 14, 30]);
            assert!(f.days.contains(&f.default_days));
            assert!(!f.scope_brands.is_empty());
            assert!(f.scope_brands.iter().all(|b| b.brand_id != "other"));
        });
    }

    #[test]
    fn 曲とアイドルとユニットは全件で_idはそのまま票のentity_idになる() {
        with_ctx(|ctx| {
            let s = songs(ctx);
            assert_eq!(s.rows.len(), ctx.snap.songs.len());
            assert!(s.rows.iter().zip(&ctx.snap.songs).all(|(r, song)| r.i == song.id));
            assert_eq!(idols(ctx).rows.len(), ctx.snap.idols.len());
            assert_eq!(units(ctx).rows.len(), ctx.snap.units.len());
            assert!(units(ctx).rows.iter().all(|r| r.b.is_some()), "ユニットは必ずブランドを持つ");
        });
    }

    #[test]
    fn 照合はコアの索引と同じに当たる() {
        with_ctx(|ctx| {
            let s = songs(ctx);
            let song = &ctx.snap.songs[0];
            assert!(hits(&s, &song.title).contains(&song.id));
            // アイドルは CV 名でも当たる (ピッカー用の索引)。
            let i = idols(ctx);
            if let Some(va) = ctx.snap.idol_voice_actors.first() {
                let idol = &ctx.snap.idols[va.idol as usize];
                assert!(hits(&i, &va.name).contains(&idol.id), "CV 名 {} で {} が出る", va.name, idol.name);
            }
        });
    }

    #[test]
    fn ライブはアプリのピッカーと同じく公演のあるliveだけ() {
        with_ctx(|ctx| {
            let e = events(ctx);
            let expected: Vec<String> =
                events_with_first_date(ctx.snap, None, false, true, None).into_iter().map(|r| r.event.id).collect();
            assert_eq!(e.rows.iter().map(|r| r.i.clone()).collect::<Vec<_>>(), expected);
        });
    }

    #[test]
    fn 披露は曲の行から公演の行を指し新しい順に並ぶ() {
        with_ctx(|ctx| {
            let order = show_order(ctx);
            let sh = shows(ctx, &order);
            let p = performances(ctx, &order);
            assert_eq!(sh.rows.len(), ctx.snap.shows.len());
            assert_eq!(p.by_song.len(), ctx.snap.songs.len());
            assert!(sh.rows.windows(2).all(|w| {
                let d = |id: &str| ctx.snap.shows.iter().find(|s| s.id == id).unwrap().date.clone();
                d(&w[0].i) >= d(&w[1].i)
            }));
            // 最も歌われた曲で、履歴の公演がそろっていることを確かめる。
            let (si, _) = ctx.snap.performance_counts.iter().enumerate().max_by_key(|(_, &c)| c).unwrap();
            let song_id = &ctx.snap.songs[si].id;
            let mut want: Vec<String> = crate::domain::song_detail_queries::performance_history(ctx.snap, song_id)
                .into_iter()
                .map(|h| h.show_id)
                .collect();
            want.sort();
            want.dedup();
            let mut got: Vec<String> = p.by_song[si].iter().map(|&(row, _)| sh.rows[row as usize].i.clone()).collect();
            got.dedup();
            got.sort();
            got.dedup();
            assert_eq!(got, want);
            assert!(p.by_song[si].windows(2).all(|w| w[0].0 <= w[1].0), "公演の新しい順");
        });
    }
}
