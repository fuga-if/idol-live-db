//! 「ライブで絞る」の中身 (楽曲の絞り込みシートから開く画面)。
//!
//! 以前は 767 件のライブを文字コード順に 1 列で並べていて、ブランドでも年でも
//! 絞れなかった。ここでは年ごとの見出しで新しい順に並べ、ブランドの札と検索欄
//! (ライブ名・会場・年。当たり方はライブ一覧の検索と同じ [`event_indexes_matching_search`])
//! で絞る。
//!
//! 出すのはセトリが 1 行でもあるライブだけ (曲を絞る画面なので、セトリの無いライブを
//! 選ぶと必ず 0 件になる)。

use crate::domain::display_language::trf;
use crate::domain::event_list_queries::event_indexes_matching_search;
use crate::domain::event_naming::event_short_name;
use crate::domain::snapshot::{split_csv, Snapshot};
use std::collections::HashSet;

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct LivePickerRow {
    pub event_id: String,
    /// 初日の `12.19`。
    pub date: String,
    /// 作品名を落とした名前。
    pub name: String,
    /// 初日の会場。
    pub venue: String,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct LivePickerSection {
    /// `2026年`。
    pub title: String,
    /// `58 ライブ`。
    pub count_label: String,
    pub rows: Vec<LivePickerRow>,
}

/// 年ごとの見出しで、新しい順。
pub fn live_picker(snap: &Snapshot, brand_ids: &[String], query: &str) -> Vec<LivePickerSection> {
    let wanted: HashSet<&str> = brand_ids.iter().map(String::as_str).collect();
    let matched: Option<HashSet<u32>> =
        (!query.trim().is_empty()).then(|| event_indexes_matching_search(snap, query).into_iter().collect());
    let mut events: Vec<(u32, u32)> = (0..snap.events.len() as u32)
        .filter(|&e| {
            let ev = &snap.events[e as usize];
            let brand_ok = wanted.is_empty()
                || ev.brand_id.as_deref().is_some_and(|b| wanted.contains(b))
                || split_csv(ev.joint_brand_ids.as_deref()).any(|b| wanted.contains(b));
            brand_ok && matched.as_ref().is_none_or(|m| m.contains(&e))
        })
        .filter_map(|e| {
            let shows = &snap.shows_by_event[e as usize];
            let has_setlist = shows.iter().any(|&s| !snap.setlist_items_by_show[s as usize].is_empty());
            // shows_by_event は (date, sort_order) の昇順なので先頭が初日。
            (has_setlist).then(|| shows.first().map(|&s| (e, s))).flatten()
        })
        .collect();
    events.sort_by(|&(ea, sa), &(eb, sb)| {
        let (a, b) = (&snap.shows[sa as usize], &snap.shows[sb as usize]);
        b.date.cmp(&a.date).then(b.sort_order.cmp(&a.sort_order)).then(ea.cmp(&eb))
    });

    let mut sections: Vec<LivePickerSection> = Vec::new();
    for (e, s) in events {
        let show = &snap.shows[s as usize];
        let year = show.date.get(..4).unwrap_or("").to_string();
        let title = trf("{y}年", &[("y", &year)]);
        if sections.last().is_none_or(|sec| sec.title != title) {
            sections.push(LivePickerSection { title, count_label: String::new(), rows: Vec::new() });
        }
        let section = sections.last_mut().expect("直前に積んだ");
        section.rows.push(LivePickerRow {
            event_id: snap.events[e as usize].id.clone(),
            date: show.date.get(5..10).unwrap_or("").replace('-', "."),
            name: event_short_name(&snap.events[e as usize].name).to_string(),
            venue: show.venue.clone().unwrap_or_default(),
        });
    }
    for sec in &mut sections {
        sec.count_label = trf("{n} ライブ", &[("n", &sec.rows.len())]);
    }
    sections
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::domain::event_list_queries::event_ids_matching_search;
    use crate::test_support::bundle_snapshot;

    #[test]
    fn years_newest_first() {
        let sections = live_picker(bundle_snapshot(), &[], "");
        assert!(sections.len() > 10);
        let years: Vec<&str> = sections.iter().map(|s| s.title.as_str()).collect();
        assert!(years.windows(2).all(|w| w[0] > w[1]), "{years:?}");
        assert!(sections[0].count_label.ends_with(" ライブ"));
        let first = &sections[0].rows;
        assert!(first.windows(2).all(|w| w[0].date >= w[1].date));
    }

    #[test]
    fn brand_and_query_narrow() {
        let ml = live_picker(bundle_snapshot(), &["ml".to_string()], "");
        let all = live_picker(bundle_snapshot(), &[], "");
        let n = |s: &[LivePickerSection]| s.iter().map(|x| x.rows.len()).sum::<usize>();
        assert!(n(&ml) < n(&all) && n(&ml) > 20);
        let budokan = live_picker(bundle_snapshot(), &[], "武道館");
        assert!(n(&budokan) > 5);
        assert!(budokan.iter().flat_map(|s| &s.rows).all(|r| r.venue.contains("武道館")), "{budokan:?}");
        let y2025 = live_picker(bundle_snapshot(), &[], "2025");
        // 2025 年に開いたライブ (と、名前に 2025 が入ったライブ)。
        assert!(
            y2025.iter().flat_map(|s| s.rows.iter().map(move |r| (s, r))).all(|(s, r)| s.title == "2025年" || r.name.contains("2025")),
            "{y2025:?}"
        );
        assert!(y2025.iter().any(|s| s.title == "2025年"));
    }

    // ---- ライブ一覧の検索 (event_ids_matching_search) ----

    #[test]
    fn venue_finds_lives_held_there() {
        assert_eq!(event_ids_matching_search(bundle_snapshot(), "日本武道館").len(), 19);
    }

    #[test]
    fn brand_nickname_and_name_are_anded() {
        let ids = event_ids_matching_search(bundle_snapshot(), "ミリ 10th");
        let names: Vec<&str> = ids.iter().map(|id| bundle_snapshot().event(id).unwrap().name.as_str()).collect();
        assert!(names.iter().all(|n| n.contains("MILLION") && n.contains("10th")), "{names:?}");
        // 開催済みは 10thLIVE TOUR の 4 本 (もう 1 本は 2027 年の予定)。
        let held: Vec<&&str> = ids
            .iter()
            .zip(&names)
            .filter(|(id, _)| {
                let e = bundle_snapshot().event_index_by_id[*id];
                bundle_snapshot().shows_by_event[e as usize]
                    .iter()
                    .all(|&s| bundle_snapshot().shows[s as usize].date.as_str() < "2026-12-20")
            })
            .map(|(_, n)| n)
            .collect();
        assert_eq!(held.len(), 4, "{held:?}");
    }

    #[test]
    fn fullwidth_at_mark_matches() {
        let snap = bundle_snapshot();
        let ids = event_ids_matching_search(snap, "idolm@ster");
        let fullwidth: Vec<&String> =
            ids.iter().filter(|id| snap.event(id).unwrap().name.contains('＠')).collect();
        assert_eq!(fullwidth.len(), 31);
    }

    #[test]
    fn spaces_in_names_are_ignored() {
        let snap = bundle_snapshot();
        let ids = event_ids_matching_search(snap, "菊地真");
        assert!(ids.iter().any(|id| snap.event(id).unwrap().name.contains("菊地 真")), "{ids:?}");
    }

    #[test]
    fn reading_matches() {
        let snap = bundle_snapshot();
        let kana = snap.events.iter().find_map(|e| e.name_kana.clone().filter(|k| !k.is_empty())).unwrap();
        assert!(!event_ids_matching_search(snap, &kana).is_empty());
    }
}
