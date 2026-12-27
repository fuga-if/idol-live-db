//! 曲まわりのスナップショットクエリ (FFI 面・impl 分割)。
//!
//! SQL 時代の対応: AppDatabase+SongQueries.swift / Android SongDao。
//! ここは Snapshot への委譲だけ。絞り込み等の非自明ロジックは domain に置く。

use super::snapshot_store::{SnapshotError, SnapshotStore};

/// その曲を歌うときのアイドルの色 1 人分。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct SongSingerColor {
    pub idol_id: String,
    /// `#RRGGBB`。ユニットでの色が決まっていればそれ、無ければイメージカラー。
    pub color: String,
}

/// 曲のページに出すテンポ (`172` `120〜180`)。`bpm` は曲の `bpm` 列のまま渡す。分からない曲は `None`。
#[uniffi::export]
pub fn song_tempo_label(bpm: Option<String>) -> Option<String> {
    crate::domain::song_tempo::tempo_label(bpm.as_deref())
}

#[uniffi::export]
impl SnapshotStore {
    /// 原唱者がその曲を歌うときの色 (sort_order 順)。色の無い人は入らない。
    /// 歌詞のパート分けとペンライトの「アイドルの色」はこれで塗る
    /// (シャニマスの PJ: REFRAC7IONS のユニット曲は、ユニットごとの色になる)。
    pub fn song_singer_colors(&self, song_id: String) -> Result<Vec<SongSingerColor>, SnapshotError> {
        let snap = self.current()?;
        let Some(&si) = snap.song_index_by_id.get(&song_id) else { return Ok(Vec::new()) };
        Ok(snap.artists_by_song[si as usize]
            .iter()
            .filter(|l| l.role == "original")
            .filter_map(|l| {
                snap.idol_color_in_song(si, l.idol).map(|c| SongSingerColor {
                    idol_id: snap.idols[l.idol as usize].id.clone(),
                    color: c.to_string(),
                })
            })
            .collect())
    }

    /// 歌唱者のアイドル id 列 (sort_order 順)。SQL 時代の fetchSongArtists(ByRole) 相当。
    pub fn song_artist_ids(&self, song_id: String, role: Option<String>) -> Result<Vec<String>, SnapshotError> {
        let snap = self.current()?;
        Ok(snap.song_artists(&song_id, role.as_deref()).into_iter().map(|i| i.id.clone()).collect())
    }

    /// 披露回数 (setlist_items 集計) を song_id ごとに返す。未知 id は 0。
    pub fn song_performance_counts(&self, song_ids: Vec<String>) -> Result<Vec<u32>, SnapshotError> {
        let snap = self.current()?;
        Ok(song_ids
            .iter()
            .map(|id| {
                snap.song_index_by_id
                    .get(id)
                    .map_or(0, |&i| snap.performance_counts[i as usize])
            })
            .collect())
    }
}

#[cfg(test)]
mod tests {
    use crate::test_support::bundle_store;

    #[test]
    fn artist_ids_come_back_for_known_songs() {
        let store = bundle_store();
        // original ロールは全曲登録の運用ルール (feedback) — 適当な実在曲で空でないこと
        let snap = store.current().unwrap();
        let with_artists = (0..snap.songs.len())
            .filter(|&i| !snap.artists_by_song[i].is_empty())
            .count();
        assert!(with_artists > 1000, "歌唱者つき曲数={with_artists}");
        let sample = &snap.songs[snap
            .artists_by_song
            .iter()
            .position(|l| !l.is_empty())
            .unwrap()];
        assert!(!store.song_artist_ids(sample.id.clone(), None).unwrap().is_empty());
    }

    /// 冬優子は I'm a Cutie Finder の曲では水色、ストレイライトの曲ではイメージカラー (PJ: REFRAC7IONS)。
    #[test]
    fn singer_colors_follow_the_song_unit() {
        let store = bundle_store();
        let color = |song: &str, idol: &str| {
            store
                .song_singer_colors(song.into())
                .unwrap()
                .into_iter()
                .find(|c| c.idol_id == idol)
                .map(|c| c.color)
        };
        let cutie = store.song_singer_colors("sc_カウントダウンラブ".into()).unwrap();
        assert_eq!(cutie.len(), 5, "原唱者 5 人全員に色が付く: {cutie:?}");
        assert_eq!(color("sc_カウントダウンラブ", "sc_黛冬優子").as_deref(), Some("#7DF9FF"));
        assert_eq!(color("sc_destined_rival", "sc_黛冬優子").as_deref(), Some("#5CE626"));
        assert!(store.song_singer_colors("存在しないid".into()).unwrap().is_empty());
    }

    #[test]
    fn performance_counts_align_with_ids() {
        let store = bundle_store();
        let counts = store
            .song_performance_counts(vec!["存在しないid".into()])
            .unwrap();
        assert_eq!(counts, vec![0]);
    }
}
