//! 曲送り (前の曲・次の曲) とプレイリストの並びの規則。
//!
//! プレイリストは端末ローカル唯一データ (`playlists` / `playlist_items`)。並びは曲の id だけで持つ。
//! 鳴らすのは Apple Music (iOS の ApplicationMusicPlayer / Android の MusicKit) で、
//! ここは「どこへ送るか」「何を足すか」だけを決める。

/// 「前の曲」で、曲の頭へ戻すだけにする境目 (ms)。これより進んでいれば頭出し (音楽アプリの慣習)。
pub const RESTART_THRESHOLD_MS: i64 = 3_000;

/// 「前の曲」を押したときに鳴らす曲の添字。今の曲の頭出しなら `index` をそのまま返す。
pub fn previous_index(index: u32, position_ms: i64) -> u32 {
    if index == 0 || position_ms > RESTART_THRESHOLD_MS {
        index
    } else {
        index - 1
    }
}

/// 「次の曲」の添字。最後の曲なら `None` (先頭へは戻らない)。
pub fn next_index(index: u32, len: u32) -> Option<u32> {
    let next = index.checked_add(1)?;
    (next < len).then_some(next)
}

/// プレイリストに曲を足した後の並び。既にある曲は足さない (同じ曲を 2 回入れない)。
/// 足す側の中の重複も 1 つにまとめる。並びは既存の後ろに、足した順で付ける。
pub fn append_songs(existing: &[String], adding: &[String]) -> Vec<String> {
    let mut out = existing.to_vec();
    for id in adding {
        if !out.contains(id) {
            out.push(id.clone());
        }
    }
    out
}

/// 曲を 1 つ動かした後の並び (`from` の曲を `to` の位置へ)。範囲外なら元のまま。
pub fn move_song(ids: &[String], from: u32, to: u32) -> Vec<String> {
    let (from, to) = (from as usize, to as usize);
    let mut out = ids.to_vec();
    if from >= out.len() || to >= out.len() {
        return out;
    }
    let id = out.remove(from);
    out.insert(to, id);
    out
}

// 再生の並びの「外す・動かす」。プレイヤーの並びと画面の並びを、同じ答えで一緒に変える。
// 曲は ID でなく**位置**で指す (同じ曲が 2 回入っている並びで、別の方を動かさないため)。

/// 並べ替えたあとの並び。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PlayQueueOrder {
    /// 新しい並び。中身は元の位置。
    pub order: Vec<u32>,
    /// 今流れている曲の、新しい位置。
    pub current: Option<u32>,
}

/// `from` の曲を `to` の位置へ動かす (`to` は動かし終わったあとの位置)。
/// 今の曲か、範囲の外か、同じ位置なら `None`。
pub fn reorder(len: u32, current: Option<u32>, from: u32, to: u32) -> Option<PlayQueueOrder> {
    if from >= len || to >= len || from == to || current == Some(from) {
        return None;
    }
    let mut order: Vec<u32> = (0..len).collect();
    let item = order.remove(from as usize);
    order.insert(to as usize, item);
    Some(with_current(order, current))
}

/// `at` の曲を並びから外す。今の曲か、範囲の外なら `None`。
pub fn remove(len: u32, current: Option<u32>, at: u32) -> Option<PlayQueueOrder> {
    if at >= len || current == Some(at) {
        return None;
    }
    Some(with_current((0..len).filter(|&i| i != at).collect(), current))
}

/// 曲が替わったとき、その曲が並びの何番目か。同じ曲が 2 回入っていたら、今の位置にいちばん近い方
/// (同じ近さなら後ろ。曲はふつう後ろへ進む)。今の位置そのものは選ばない (替わったと分かっているため)。
/// ほかに無ければ今の位置のまま (1 曲をくり返した)。
pub fn locate(ids: &[String], current: Option<u32>, song_id: &str) -> Option<u32> {
    let found = || ids.iter().enumerate().filter(|(_, id)| *id == song_id).map(|(i, _)| i as u32);
    let Some(now) = current else { return found().next() };
    found().filter(|&i| i != now).min_by_key(|&i| (i.abs_diff(now), i < now)).or_else(|| found().next())
}

fn with_current(order: Vec<u32>, current: Option<u32>) -> PlayQueueOrder {
    let current = current.and_then(|c| order.iter().position(|&i| i == c)).map(|i| i as u32);
    PlayQueueOrder { order, current }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn ids(v: &[&str]) -> Vec<String> {
        v.iter().map(|s| s.to_string()).collect()
    }

    #[test]
    fn previous_restarts_when_past_threshold_or_first() {
        assert_eq!(previous_index(2, 3_001), 2);
        assert_eq!(previous_index(2, 3_000), 1);
        assert_eq!(previous_index(2, 0), 1);
        assert_eq!(previous_index(0, 0), 0);
    }

    #[test]
    fn next_stops_at_end() {
        assert_eq!(next_index(0, 3), Some(1));
        assert_eq!(next_index(2, 3), None);
        assert_eq!(next_index(0, 0), None);
        assert_eq!(next_index(u32::MAX, u32::MAX), None);
    }

    #[test]
    fn append_skips_duplicates() {
        assert_eq!(append_songs(&ids(&["a", "b"]), &ids(&["b", "c", "c"])), ids(&["a", "b", "c"]));
    }

    #[test]
    fn move_song_reorders_and_ignores_out_of_range() {
        assert_eq!(move_song(&ids(&["a", "b", "c"]), 0, 2), ids(&["b", "c", "a"]));
        assert_eq!(move_song(&ids(&["a", "b", "c"]), 2, 0), ids(&["c", "a", "b"]));
        assert_eq!(move_song(&ids(&["a", "b"]), 5, 0), ids(&["a", "b"]));
    }

    fn applied(songs: &[&str], result: Option<PlayQueueOrder>) -> (String, Option<u32>) {
        let r = result.unwrap();
        (r.order.iter().map(|&i| songs[i as usize]).collect(), r.current)
    }

    #[test]
    fn 同じ曲が2回入った並びでも_指した方だけが動く() {
        let songs = ["a", "b", "c", "b"];
        // 後ろの b を、今の曲 (1 番目の b) の次へ。
        assert_eq!(applied(&songs, reorder(4, Some(1), 3, 2)), ("abbc".into(), Some(1)));
        assert_eq!(reorder(4, Some(1), 3, 2).unwrap().order, vec![0, 1, 3, 2]);
        assert_eq!(applied(&songs, remove(4, Some(1), 3)), ("abc".into(), Some(1)));
    }

    #[test]
    fn 今の曲をまたいで動かす_前の曲を外すと_今の位置がずれる() {
        let songs = ["a", "b", "c", "d"];
        assert_eq!(applied(&songs, reorder(4, Some(2), 0, 3)), ("bcda".into(), Some(1)));
        assert_eq!(applied(&songs, reorder(4, Some(1), 3, 0)), ("dabc".into(), Some(2)));
        assert_eq!(applied(&songs, remove(4, Some(2), 0)), ("bcd".into(), Some(1)));
        assert_eq!(applied(&songs, remove(4, None, 0)), ("bcd".into(), None));
    }

    #[test]
    fn 今の曲と範囲の外は_動かさない() {
        assert_eq!(reorder(4, Some(2), 2, 0), None);
        assert_eq!(remove(4, Some(2), 2), None);
        assert_eq!(reorder(4, Some(0), 1, 4), None);
        assert_eq!(reorder(4, Some(0), 4, 1), None);
        assert_eq!(reorder(4, Some(0), 1, 1), None);
        assert_eq!(remove(0, None, 0), None);
    }

    #[test]
    fn 替わった曲の位置は_今にいちばん近い方() {
        let list = ids(&["a", "b", "c", "b", "d", "b"]);
        assert_eq!(locate(&list, Some(2), "b"), Some(3));
        assert_eq!(locate(&list, Some(3), "b"), Some(5));
        assert_eq!(locate(&list, Some(5), "b"), Some(3));
        assert_eq!(locate(&list, Some(4), "c"), Some(2));
        assert_eq!(locate(&list, None, "b"), Some(1));
        assert_eq!(locate(&list, Some(0), "a"), Some(0));
        assert_eq!(locate(&list, Some(0), "z"), None);
    }
}
