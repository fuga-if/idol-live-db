//! 実データを読むテストの入口。DB のパスを直書きせず、ここを通す。
//!
//! どの DB を読むかは [`test_db`] が決める (既定は `db/master.sql` から復元したもの。
//! `IMAS_CORE_TEST_DB` で差し替えられる)。

pub(crate) mod test_db;

use crate::domain::snapshot::Snapshot;
use crate::inbound::snapshot_store::SnapshotStore;
use crate::outbound::sqlite_loader::load_snapshot;
use rusqlite::{Connection, OpenFlags};
use std::collections::HashMap;
use std::sync::{Arc, OnceLock};

/// 実データ DB のパス。
pub(crate) fn bundle_path() -> &'static str {
    test_db::path()
}

/// 実データのスナップショット。全テストで 1 つを共有する (不変なので安全で、ロードも 1 回で済む)。
pub(crate) fn bundle_snapshot() -> &'static Snapshot {
    static SNAP: OnceLock<Snapshot> = OnceLock::new();
    SNAP.get_or_init(|| load_snapshot(bundle_path()).expect("実データ DB からスナップショットを組める"))
}

/// 実データ DB への素の読み取り専用接続 (一時ビュー無し。スキーマを見るテスト用)。
pub(crate) fn bundle_conn_raw() -> Connection {
    Connection::open_with_flags(
        bundle_path(),
        OpenFlags::SQLITE_OPEN_READ_ONLY | OpenFlags::SQLITE_OPEN_NO_MUTEX,
    )
    .expect("実データ DB を開ける")
}

/// 実データ DB への読み取り専用の接続 (SQL と突き合わせるテスト用)。
///
/// `song_artists` は一時ビューで覆い、スナップショットと同じ中身に揃える:
/// role = 'performer' (ライブ歌唱歴) は表の行ではなく、披露に数える公演のセトリ出演者から
/// 組む (`snapshot_build::build`)。素の表を見たいときは `main.song_artists` と書くか、
/// 表の形そのものを見るなら [`bundle_conn_raw`] を使う。
pub(crate) fn bundle_conn() -> Connection {
    let conn = bundle_conn_raw();
    conn.execute_batch(
        "CREATE TEMP VIEW song_artists AS
             SELECT song_id, idol_id, role FROM main.song_artists
             WHERE IFNULL(role, '') <> 'performer'
         UNION
             SELECT DISTINCT si.song_id, sp.idol_id, 'performer'
             FROM setlist_items si
             JOIN shows sh ON sh.id = si.show_id
             JOIN events e ON e.id = sh.event_id
             JOIN setlist_performers sp ON sp.setlist_item_id = si.id
             JOIN songs so ON so.id = si.song_id
             JOIN idols i ON i.id = sp.idol_id
             WHERE IFNULL(sh.performer_type, '') <> 'screening'
               AND IFNULL(sh.venue_mode, '') <> 'online'
               AND COALESCE(TRIM(si.kind), '') = '';",
    )
    .expect("song_artists の一時ビューを作れる");
    conn
}

/// 実データを読み込んだ SnapshotStore (inbound の委譲を確かめるテスト用)。呼ぶたびに新しく作る。
pub(crate) fn bundle_store() -> Arc<SnapshotStore> {
    let store = SnapshotStore::new();
    store.load(bundle_path().to_string(), None).expect("実データ DB を SnapshotStore に読み込める");
    store
}

/// 禁止する文字列の束 (歌詞・試聴の URL など) のどれかが、文字列に含まれていないかを調べる。
///
/// 束の全部について `text.contains(v)` を回すと、かかる時間は (束の大きさ × 文字列の長さ) になる。
/// 実データでは束が数千件、D1 に流す SQL は 30MB あり、debug ビルドで 1 テスト 4 分かかっていた。
/// ここでは束を末尾 [`TAIL`] バイトで引ける表にしておき、文字列を 1 回だけ走査する。
/// 各位置で、そこで終わる [`TAIL`] バイトを (まずビット表で篩ってから) 表で引き、
/// 当たった候補だけを末尾一致で確かめる。UTF-8 は途中のバイトから別の文字が始まらないので、
/// バイト列での一致は `str::contains` と同じ答えになる。
pub(crate) struct Needles<'a> {
    /// [`TAIL`] バイトより短いもの (表で引けないので素朴に探す)。
    short: Vec<&'a str>,
    /// 末尾 [`TAIL`] バイト (little endian の u64) → その末尾を持つ要素。
    by_tail: HashMap<u64, Vec<&'a str>>,
    /// 末尾の u64 を [`bloom_bit`] で落としたビット表。ここで外れた位置は表を引かない。
    bloom: Vec<u64>,
}

/// 表を引く末尾のバイト数。URL は末尾 (ID) で分かれるので、先頭より末尾で引く方が候補が絞れる。
const TAIL: usize = 8;
/// ビット表の大きさ (2^16 ビット = 8KB)。
const BLOOM_BITS: u32 = 16;

fn bloom_bit(tail: u64) -> usize {
    (tail.wrapping_mul(0x9E37_79B9_7F4A_7C15) >> (64 - BLOOM_BITS)) as usize
}

impl<'a> Needles<'a> {
    pub(crate) fn new(needles: impl IntoIterator<Item = &'a str>) -> Self {
        let mut short = Vec::new();
        let mut by_tail: HashMap<u64, Vec<&'a str>> = HashMap::new();
        let mut bloom = vec![0u64; 1 << (BLOOM_BITS - 6)];
        for v in needles {
            let b = v.as_bytes();
            if b.len() < TAIL {
                short.push(v);
            } else {
                let tail = u64::from_le_bytes(b[b.len() - TAIL..].try_into().unwrap());
                let bit = bloom_bit(tail);
                bloom[bit / 64] |= 1 << (bit % 64);
                by_tail.entry(tail).or_default().push(v);
            }
        }
        Needles { short, by_tail, bloom }
    }

    /// `text` に含まれる束の要素を 1 つ返す (無ければ `None`)。
    pub(crate) fn find_in(&self, text: &str) -> Option<&'a str> {
        if let Some(v) = self.short.iter().find(|v| text.contains(**v)) {
            return Some(v);
        }
        let b = text.as_bytes();
        // window は直前の TAIL バイトを little endian で詰めた値 (先頭 TAIL-1 バイトでは未完成)。
        let mut window = 0u64;
        for (i, &byte) in b.iter().enumerate() {
            window = (window >> 8) | (u64::from(byte) << 56);
            if i + 1 < TAIL {
                continue;
            }
            let bit = bloom_bit(window);
            if self.bloom[bit / 64] & (1 << (bit % 64)) == 0 {
                continue;
            }
            if let Some(hits) = self.by_tail.get(&window) {
                if let Some(v) = hits.iter().find(|v| b[..=i].ends_with(v.as_bytes())) {
                    return Some(v);
                }
            }
        }
        None
    }
}

#[cfg(test)]
mod tests {
    // test_db.rs は tests/web_export.rs にも #[path] で入るので、2 回走らないようこちらに置く。
    use super::test_db::load_dump;
    use std::path::Path;

    /// 外部キーが既定で ON の SQLite (Linux の bundled) でも復元できる。
    #[test]
    fn restores_the_dump_even_when_foreign_keys_default_on() {
        let dump = Path::new(env!("CARGO_MANIFEST_DIR")).join("../db/master.sql");
        let sql = std::fs::read_to_string(dump).unwrap();
        let conn = rusqlite::Connection::open_in_memory().unwrap();
        conn.pragma_update(None, "foreign_keys", true).unwrap();
        load_dump(&conn, &sql).unwrap();
        let brands: i64 = conn.query_row("SELECT COUNT(*) FROM brands", [], |r| r.get(0)).unwrap();
        assert!(brands > 0);
    }

    /// 素朴な `contains` と同じ答えを返す (末尾が重なる要素・短い要素・多バイト文字の境目・ちょうど TAIL バイトの要素)。
    #[test]
    fn needles_agree_with_contains() {
        use super::Needles;
        let set = ["https://a.example/xyz12345", "https://b.example/xyz12345", "短い", "https://c.example/曲", "abcdefgh"];
        let needles = Needles::new(set);
        for text in [
            "",
            "前 https://b.example/xyz12345 後",
            "https://a.example/xyz1234",
            "ここは短いです",
            "https://c.example/曲",
            "https://c.example/曲名",
            "無関係な文書",
            "abcdefgh",
            "abcdefg",
            "xabcdefghx",
        ] {
            let naive = set.iter().find(|v| text.contains(**v)).copied();
            assert_eq!(needles.find_in(text).is_some(), naive.is_some(), "{text}");
            if let Some(hit) = needles.find_in(text) {
                assert!(text.contains(hit), "{text}");
            }
        }
    }
}
