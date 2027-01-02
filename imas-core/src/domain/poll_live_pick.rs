//! 披露のお題を、ライブ → セトリの順に選ぶ規則 (docs/POLLS-V2.md「披露をライブから選ぶ」)。
//!
//! - 選べるライブは、歌った曲の記録がある公演を 1 つでも持つもの (種別は問わない)。
//! - ブランド限定のお題は **曲** のブランドで絞る (「曲から」選ぶ画面と同じ)。合同ライブも、
//!   そのブランドの曲を歌っていれば出る。
//! - 候補を公演で決めたお題は、今の指定候補 (`show_id|song_id`) に公演の曲を展開して持つ。
//!   サーバーは公演のまとまりを知らないので、まとまりはここで候補の id から読み戻す。

use std::collections::{HashMap, HashSet};

use crate::domain::date_display::range_with_weekday;
use crate::domain::event_list_queries::EventListRecord;
use crate::domain::poll_v2::{POLL_MANUAL_MAX, poll_performance_key, poll_performance_parts};
use crate::domain::show_naming::{day_token, show_identity};
use crate::domain::show_page::show_page_day_date;
use crate::domain::snapshot::Snapshot;
use crate::domain::song_credit_label::song_credit_label;

/// 指定候補の選択を押したあとの候補。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollCandidateToggle {
    /// 候補の id (選んだ順)。
    pub ids: Vec<String>,
    /// 足すと上限を超えるので、何も足さなかった。
    pub over_limit: bool,
}

/// 公演の中の、選べる曲 1 つ。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollLiveSong {
    /// 候補の id (`show_id|song_id`)。
    pub entity_id: String,
    pub song_id: String,
    /// セトリの中の曲順。
    pub position: u32,
    pub title: String,
    /// 名義 (曲の一覧の行と同じ。無ければ空)。
    pub credit: String,
    pub artwork_url: Option<String>,
    pub brand_id: Option<String>,
}

/// ライブの中の公演 1 つ。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollLiveShow {
    pub show_id: String,
    /// 切り替えに出す短い名前 (「DAY1」「昼公演」。見分けが無ければ日付)。
    pub label: String,
    /// `label` に添える日付 (「11/7（土）」。`label` が日付のときは空)。
    pub date_label: String,
    /// 選べる曲の候補の id (曲順。同じ曲は 1 つ)。
    pub entity_ids: Vec<String>,
}

/// 選べるライブ 1 本。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollLive {
    pub event: EventListRecord,
    /// 期間 (「2026-11-07 (土) 〜 2026-11-08 (日)」)。
    pub date_range: Option<String>,
    /// 選べる公演 (日付の順)。空にはならない。
    pub shows: Vec<PollLiveShow>,
    /// 全公演の選べる曲の数。
    pub song_count: u32,
    /// 名前で探すときの綴り (ライブ名・公演名・会場)。
    pub search_fields: Vec<String>,
}

/// 公演の選べる曲の候補の行 (曲の添字・曲順)。歌った行だけ、同じ曲は最初の 1 つ。
fn sung_songs(snap: &Snapshot, show: u32, brand_ids: Option<&HashSet<&str>>) -> Vec<(u32, i64)> {
    let mut seen = HashSet::new();
    snap.sung_items_by_show(show)
        .map(|i| &snap.setlist_items[i as usize])
        .filter(|item| {
            brand_ids.is_none_or(|ids| snap.songs[item.song as usize].brand_id.as_deref().is_some_and(|b| ids.contains(b)))
        })
        .filter(|item| seen.insert(item.song))
        .map(|item| (item.song, item.position))
        .collect()
}

/// 1 本のライブを組む。`pick` が公演ごとの候補の id を返す (空の公演は出さない)。
fn live(snap: &Snapshot, event: u32, pick: impl Fn(u32) -> Vec<String>) -> Option<PollLive> {
    let e = &snap.events[event as usize];
    let all = &snap.shows_by_event[event as usize];
    // 「DAY1」が 2 つある (都市ごとに DAY1 から数える) ライブでは、DAY だけだと見分けが付かない。
    let tokens: Vec<Option<String>> = all.iter().map(|&s| day_token(&snap.shows[s as usize].name)).collect();
    let shows: Vec<(u32, PollLiveShow)> = all
        .iter()
        .enumerate()
        .map(|(i, &s)| {
            let show = &snap.shows[s as usize];
            let short = show_identity(&e.name, &show.name, &show.date).short;
            let token = tokens[i].clone().filter(|t| tokens.iter().flatten().filter(|o| *o == t).count() == 1);
            let named = short.is_name();
            (
                s,
                PollLiveShow {
                    show_id: show.id.clone(),
                    label: token.unwrap_or_else(|| short.into_text()),
                    date_label: if named { show_page_day_date(&show.date) } else { String::new() },
                    entity_ids: pick(s),
                },
            )
        })
        .collect();
    // 番号は全公演に振ってから、選べない公演を落とす (選んだ公演だけで振ると、2 つ目だけの候補が 1 つ目の名前になる)。
    let shows: Vec<_> = numbered(shows).into_iter().filter(|(_, s)| !s.entity_ids.is_empty()).collect();
    let (first, last) = (shows.first()?.0, shows.last()?.0);
    let mut search_fields = vec![e.name.clone()];
    for (s, _) in &shows {
        let show = &snap.shows[*s as usize];
        for text in [Some(show.name.as_str()), show.venue.as_deref()].into_iter().flatten() {
            if !text.is_empty() && !search_fields.iter().any(|f| f == text) {
                search_fields.push(text.to_string());
            }
        }
    }
    Some(PollLive {
        event: EventListRecord::from(e),
        date_range: range_with_weekday(Some(&snap.shows[first as usize].date), Some(&snap.shows[last as usize].date)),
        song_count: shows.iter().map(|(_, s)| s.entity_ids.len() as u32).sum(),
        shows: shows.into_iter().map(|(_, s)| s).collect(),
        search_fields,
    })
}

/// 同じ日に同じ名前の公演が並ぶライブ (1 日に何回もあるステージ) は、2 つ目から番号を添える。
fn numbered(shows: Vec<(u32, PollLiveShow)>) -> Vec<(u32, PollLiveShow)> {
    let mut seen: HashMap<(String, String), u32> = HashMap::new();
    shows
        .into_iter()
        .map(|(s, mut show)| {
            let n = seen.entry((show.label.clone(), show.date_label.clone())).or_insert(0);
            *n += 1;
            if *n > 1 {
                show.label = format!("{} ({n})", show.label);
            }
            (s, show)
        })
        .collect()
}

fn entity_id(snap: &Snapshot, show: u32, song: u32) -> String {
    poll_performance_key(&snap.shows[show as usize].id, &snap.songs[song as usize].id)
}

/// 披露のお題で選べるライブ (最後の公演の新しい順)。`brand_ids` は曲のブランドの限定 (None なら全部)。
pub fn poll_lives(snap: &Snapshot, brand_ids: Option<&[String]>) -> Vec<PollLive> {
    let brands: Option<HashSet<&str>> = brand_ids.map(|ids| ids.iter().map(String::as_str).collect());
    let mut order: Vec<u32> = (0..snap.events.len() as u32).collect();
    let last_date = |e: u32| snap.shows_by_event[e as usize].last().map_or("", |&s| snap.shows[s as usize].date.as_str());
    order.sort_by(|&a, &b| last_date(b).cmp(last_date(a)).then(a.cmp(&b)));
    order
        .into_iter()
        .filter_map(|e| {
            live(snap, e, |s| sung_songs(snap, s, brands.as_ref()).into_iter().map(|(song, _)| entity_id(snap, s, song)).collect())
        })
        .collect()
}

/// 候補の id の並びを、ライブ → 公演にまとめる (候補に最初に出てくる順)。マスタに無い公演は落とす。
pub fn poll_candidate_lives(snap: &Snapshot, entity_ids: &[String]) -> Vec<PollLive> {
    let show_index: HashMap<&str, u32> = snap.shows.iter().enumerate().map(|(i, s)| (s.id.as_str(), i as u32)).collect();
    let mut by_show: HashMap<u32, Vec<String>> = HashMap::new();
    let mut events: Vec<u32> = Vec::new();
    for id in entity_ids {
        let Some(&show) = poll_performance_parts(id).as_ref().and_then(|p| show_index.get(p.show_id.as_str())) else { continue };
        by_show.entry(show).or_default().push(id.clone());
        let event = snap.shows[show as usize].event;
        if !events.contains(&event) {
            events.push(event);
        }
    }
    events.into_iter().filter_map(|e| live(snap, e, |s| by_show.get(&s).cloned().unwrap_or_default())).collect()
}

/// 指定候補で、ライブ・公演・曲を 1 回押したあとの候補。`group` は押したものに入る候補の id。
/// 全部入っていれば外し、1 つでも抜けていれば残りを足す。上限を超えるときは途中まで足さずに断る。
pub fn poll_toggle_candidates(selected: &[String], group: &[String]) -> PollCandidateToggle {
    let have: HashSet<&String> = selected.iter().collect();
    let missing: Vec<String> = group.iter().filter(|id| !have.contains(id)).cloned().collect();
    if missing.is_empty() {
        let gone: HashSet<&String> = group.iter().collect();
        return PollCandidateToggle { ids: selected.iter().filter(|id| !gone.contains(id)).cloned().collect(), over_limit: false };
    }
    if selected.len() + missing.len() > POLL_MANUAL_MAX as usize {
        return PollCandidateToggle { ids: selected.to_vec(), over_limit: true };
    }
    PollCandidateToggle { ids: [selected, &missing].concat(), over_limit: false }
}

/// 候補の曲の行。セトリの順に並べる (順位を伏せたお題は候補が id の順で届く)。マスタに無い曲は落とす。
pub fn poll_live_songs(snap: &Snapshot, entity_ids: &[String]) -> Vec<PollLiveSong> {
    let show_index: HashMap<&str, u32> = snap.shows.iter().enumerate().map(|(i, s)| (s.id.as_str(), i as u32)).collect();
    let mut out: Vec<(u32, PollLiveSong)> = entity_ids
        .iter()
        .filter_map(|id| {
            let parts = poll_performance_parts(id)?;
            let &show = show_index.get(parts.show_id.as_str())?;
            let song = snap.song(&parts.song_id)?;
            let position = snap
                .sung_items_by_show(show)
                .map(|i| &snap.setlist_items[i as usize])
                .find(|item| snap.songs[item.song as usize].id == song.id)
                .map_or(0, |item| item.position.max(0) as u32);
            let names: Vec<&str> = snap.song_artists(&song.id, Some("original")).into_iter().map(|i| i.name.as_str()).collect();
            Some((
                show,
                PollLiveSong {
                    entity_id: id.clone(),
                    song_id: song.id.clone(),
                    position,
                    title: song.title.clone(),
                    credit: song_credit_label(song.unit_name.as_deref(), song.singer_label.as_deref(), &names.join("・")),
                    artwork_url: song.artwork_url.clone(),
                    brand_id: song.brand_id.clone(),
                },
            ))
        })
        .collect();
    out.sort_by_key(|(show, s)| (*show, s.position));
    out.into_iter().map(|(_, s)| s).collect()
}

/// 指定候補の披露のお題を、公演ごとにまとめて見せるか。
///
/// 公演で決めた候補 (1 公演に何曲もある) だけをまとめる。「この曲はどの公演がよかった？」のように
/// 1 曲を公演で比べるお題は、まとめると 1 曲ずつの箱が並ぶだけなので、今までどおり 1 列に並べる。
/// Web の Worker にも同じ規則がある (`web/src/lib/poll-view.ts` の `groupsByShow`)。
pub fn poll_groups_by_show(entity_ids: &[String]) -> bool {
    let shows: HashSet<String> = entity_ids.iter().filter_map(|id| poll_performance_parts(id)).map(|p| p.show_id).collect();
    !shows.is_empty() && entity_ids.len() >= shows.len() * 2
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::test_support::bundle_snapshot;

    const FINAL: &str = "ev_学園アイドルマスター_live_tour_-標-_kアリーナ横浜公演_final";

    #[test]
    fn 歌った記録のあるライブだけを新しい順に出す() {
        let snap = bundle_snapshot();
        let lives = poll_lives(snap, None);
        assert!(lives.len() > 500);
        assert!(lives.iter().all(|l| !l.shows.is_empty() && l.shows.iter().all(|s| !s.entity_ids.is_empty())));
        assert!(lives.iter().all(|l| l.song_count as usize == l.shows.iter().map(|s| s.entity_ids.len()).sum::<usize>()));
        let l = lives.iter().find(|l| l.event.id == FINAL).unwrap();
        assert_eq!(l.shows.iter().map(|s| (s.label.as_str(), s.date_label.as_str())).collect::<Vec<_>>(), [
            ("DAY1", "11/7（土）"),
            ("DAY2", "11/8（日）")
        ]);
        assert!(l.search_fields.iter().any(|f| f == "Kアリーナ横浜"));
    }

    #[test]
    fn 公演の名前は同じライブの中で見分けが付く() {
        for l in poll_lives(bundle_snapshot(), None) {
            let mut labels: Vec<_> = l.shows.iter().map(|s| (&s.label, &s.date_label)).collect();
            let n = labels.len();
            labels.sort();
            labels.dedup();
            assert!(l.shows.iter().all(|s| !s.label.is_empty()), "{}", l.event.id);
            assert_eq!(labels.len(), n, "{}: {labels:?}", l.event.id);
        }
    }

    #[test]
    fn ブランド限定は曲のブランドで絞る() {
        let snap = bundle_snapshot();
        let ids = ["ml".to_string()];
        let lives = poll_lives(snap, Some(&ids));
        assert!(!lives.is_empty());
        for id in lives.iter().flat_map(|l| &l.shows).flat_map(|s| &s.entity_ids) {
            let song = snap.song(&poll_performance_parts(id).unwrap().song_id).unwrap();
            assert_eq!(song.brand_id.as_deref(), Some("ml"));
        }
        assert!(lives.iter().any(|l| l.event.brand_id.as_deref() != Some("ml")), "合同ライブも出る");
    }

    #[test]
    fn 候補の_idからライブと公演に読み戻せる() {
        let snap = bundle_snapshot();
        let all = poll_lives(snap, None);
        let l = all.iter().find(|l| l.event.id == FINAL).unwrap();
        let ids: Vec<String> = l.shows[1].entity_ids.iter().cloned().chain(["消えた公演|x".to_string()]).collect();
        let back = poll_candidate_lives(snap, &ids);
        assert_eq!(back.len(), 1);
        assert_eq!(back[0].shows.len(), 1);
        assert_eq!(back[0].shows[0], l.shows[1]);
        assert!(poll_candidate_lives(snap, &[]).is_empty());

        // 同じ日に同じ名前の公演が並ぶライブで 2 つ目だけを候補にしても、選ぶ画面と同じ番号が付く。
        let second = all.iter().flat_map(|l| &l.shows).find(|s| s.label.ends_with(" (2)")).unwrap();
        assert_eq!(&poll_candidate_lives(snap, &second.entity_ids)[0].shows[0], second);
    }

    #[test]
    fn 曲の行はセトリの順() {
        let snap = bundle_snapshot();
        let all = poll_lives(snap, None);
        let show = &all.iter().find(|l| l.event.id == FINAL).unwrap().shows[0];
        let mut shuffled = show.entity_ids.clone();
        shuffled.sort();
        let songs = poll_live_songs(snap, &shuffled);
        assert_eq!(songs.iter().map(|s| s.entity_id.clone()).collect::<Vec<_>>(), show.entity_ids);
        assert!(songs.iter().all(|s| !s.title.is_empty() && s.position > 0));
    }

    #[test]
    fn まとめるのは公演で決めた候補だけ() {
        let k = |v: &[&str]| v.iter().map(|s| s.to_string()).collect::<Vec<_>>();
        assert!(poll_groups_by_show(&k(&["a|1", "a|2"])));
        assert!(poll_groups_by_show(&k(&["a|1", "a|2", "a|3", "b|1"])));
        assert!(!poll_groups_by_show(&k(&["a|1", "b|1", "c|1"])), "1 曲を公演で比べるお題");
        assert!(!poll_groups_by_show(&[]));
    }

    #[test]
    fn 押すと足りない分を足し_全部あれば外し_上限を超えるなら何もしない() {
        let ids = |r: std::ops::Range<u32>| r.map(|i| format!("sh|{i}")).collect::<Vec<_>>();
        let one = poll_toggle_candidates(&ids(0..2), &ids(1..4));
        assert_eq!(one, PollCandidateToggle { ids: ids(0..4), over_limit: false });
        assert_eq!(poll_toggle_candidates(&one.ids, &ids(1..4)).ids, ids(0..1));
        let full = ids(0..POLL_MANUAL_MAX);
        assert_eq!(poll_toggle_candidates(&ids(0..480), &ids(480..POLL_MANUAL_MAX)).ids, full);
        let over = poll_toggle_candidates(&ids(0..480), &ids(470..501));
        assert_eq!(over, PollCandidateToggle { ids: ids(0..480), over_limit: true });
    }
}
