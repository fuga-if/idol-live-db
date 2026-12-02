//! コミュニティ集計 (タグ・お気に入り・ペンライト・お題) の読み取り。
//!
//! 出所は D1 で、`tools/export_community_snapshot.py` が「誰が」を含まない集計だけを
//! `db/community.sql` に落としてある。Web 出面はそれを**焼き込んで**配る。
//!
//! なぜ焼き込むか:
//! - コミュニティの読み取りは App Attest / Play Integrity で守られており、
//!   ブラウザはそのトークンを持てない (出面から D1 を直接叩く道が無い)。
//! - 仮に叩けても、閲覧のたびに D1 を読むと無料枠 (2026-09 時点で 96% 消費) を
//!   確実に超える。出面のランニングコストはゼロという絶対制約に反する。
//!
//! **出面は読むだけ。** 投稿・投票はログインが要るのでアプリへ誘導する。

use std::collections::HashMap;

/// タグの語彙 1 件 (曲・アイドル・ユニットで同じ形)。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct TagRow {
    pub id: String,
    pub name: String,
    pub description: Option<String>,
    pub category: Option<String>,
    /// タグ自身の色 (hex)。無ければ受け手がテーマ色に落とす。
    pub color: Option<String>,
    pub is_official: bool,
}

/// 記事 (用語辞典) の今の版 1 本。公開用の写しには「誰が」を含めない (版の数と書き手の人数だけ)。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ArticleRow {
    pub target_type: String,
    pub target_id: String,
    pub body_md: String,
    pub is_initial_ai: bool,
    pub revision_count: u32,
    pub editor_count: u32,
}

/// 何かに付いたタグ 1 件と、その付与数。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct TaggedRow {
    pub entity_id: String,
    pub tag_id: String,
    pub vote_count: i64,
}

/// ペンライトの色セット 1 件の得票。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PenlightVoteRow {
    pub song_id: String,
    /// 色セットの鍵 (アプリが色に解決する)。
    pub color_set_key: String,
    pub count: i64,
}

/// お題 1 件。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PollRow {
    pub id: String,
    pub title: String,
    pub description: Option<String>,
    /// 何を選ぶお題か (`song` / `idol` / `unit` 等)。
    pub target_type: String,
    pub created_at: Option<String>,
    pub ends_at: Option<String>,
    pub status: String,
}

/// お題の得票 1 行。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PollEntryRow {
    pub poll_id: String,
    pub entity_id: String,
    pub vote_count: i64,
}

/// 読み込んだ集計一式と、引きやすくした索引。
///
/// `Snapshot` と同じ流儀で、**索引はここで 1 回だけ組む**。ページごとに
/// 全行を走査すると 7,000 ページ分の線形探索になる。
#[derive(Debug, Default)]
pub struct CommunitySnapshot {
    pub song_tag_vocab: HashMap<String, TagRow>,
    pub idol_tag_vocab: HashMap<String, TagRow>,
    pub unit_tag_vocab: HashMap<String, TagRow>,
    song_tags: HashMap<String, Vec<TaggedRow>>,
    /// タグ → 付いている曲 (多い順)。タグごとの曲一覧の材料で、`song_tags` と同じ行から組む。
    songs_by_song_tag: HashMap<String, Vec<TaggedRow>>,
    idol_tags: HashMap<String, Vec<TaggedRow>>,
    unit_tags: HashMap<String, Vec<TaggedRow>>,
    favorites: HashMap<String, i64>,
    penlight: HashMap<String, Vec<PenlightVoteRow>>,
    pub polls: Vec<PollRow>,
    poll_entries: HashMap<String, Vec<PollEntryRow>>,
    /// 記事。鍵は (対象の種類, 対象の id)。
    articles: HashMap<(String, String), ArticleRow>,
}

/// 読み込んだ生の行。ローダ (`outbound::community_loader`) が渡す。
pub struct CommunityRows {
    pub song_tag_vocab: Vec<TagRow>,
    pub idol_tag_vocab: Vec<TagRow>,
    pub unit_tag_vocab: Vec<TagRow>,
    pub song_tags: Vec<TaggedRow>,
    pub idol_tags: Vec<TaggedRow>,
    pub unit_tags: Vec<TaggedRow>,
    pub favorites: Vec<(String, i64)>,
    pub penlight: Vec<PenlightVoteRow>,
    pub polls: Vec<PollRow>,
    pub poll_entries: Vec<PollEntryRow>,
    pub articles: Vec<ArticleRow>,
}

/// 付与の行を `key` で束ねる。各束は付与数の多い順、同数は `tie` の昇順
/// (毎回同じ順に並ぶ = 出力が byte 一致する)。相手側から引く索引もタグ側から引く索引も同じ形。
fn grouped(
    rows: impl IntoIterator<Item = TaggedRow>,
    key: impl Fn(&TaggedRow) -> &str,
    tie: impl Fn(&TaggedRow) -> &str,
) -> HashMap<String, Vec<TaggedRow>> {
    let mut map: HashMap<String, Vec<TaggedRow>> = HashMap::new();
    for row in rows {
        map.entry(key(&row).to_string()).or_default().push(row);
    }
    for list in map.values_mut() {
        list.sort_by(|a, b| b.vote_count.cmp(&a.vote_count).then_with(|| tie(a).cmp(tie(b))));
    }
    map
}

impl CommunitySnapshot {
    /// ある種類の記事を全部 (id の昇順。毎回同じ順に出す)。
    pub fn articles_of(&self, target_type: &str) -> Vec<&ArticleRow> {
        let mut v: Vec<&ArticleRow> = self.articles.values().filter(|a| a.target_type == target_type).collect();
        v.sort_by(|a, b| a.target_id.cmp(&b.target_id));
        v
    }

    /// 記事 (用語辞典) 1 本。無ければ `None`。
    pub fn article(&self, target_type: &str, target_id: &str) -> Option<&ArticleRow> {
        self.articles.get(&(target_type.to_string(), target_id.to_string()))
    }

    pub fn build(rows: CommunityRows) -> Self {
        // 説明の空欄 (空文字・空白だけ) はここで `None` に畳む (読む側が毎回 trim しない)。
        let vocab = |v: Vec<TagRow>| -> HashMap<String, TagRow> {
            v.into_iter()
                .map(|mut t| {
                    t.description = t.description.filter(|d| !d.trim().is_empty());
                    (t.id.clone(), t)
                })
                .collect()
        };
        let song_tag_vocab = vocab(rows.song_tag_vocab);
        // タグ側からの逆引きは語彙にあるタグだけ (消えたタグの行は最初から入れない)。
        let songs_by_song_tag = grouped(
            rows.song_tags.iter().filter(|r| song_tag_vocab.contains_key(&r.tag_id)).cloned(),
            |r| r.tag_id.as_str(),
            |r| r.entity_id.as_str(),
        );
        let by_entity = |rows: Vec<TaggedRow>| grouped(rows, |r| r.entity_id.as_str(), |r| r.tag_id.as_str());

        let mut penlight: HashMap<String, Vec<PenlightVoteRow>> = HashMap::new();
        for row in rows.penlight {
            penlight.entry(row.song_id.clone()).or_default().push(row);
        }
        for list in penlight.values_mut() {
            list.sort_by(|a, b| {
                b.count.cmp(&a.count).then_with(|| a.color_set_key.cmp(&b.color_set_key))
            });
        }

        let mut poll_entries: HashMap<String, Vec<PollEntryRow>> = HashMap::new();
        for row in rows.poll_entries {
            poll_entries.entry(row.poll_id.clone()).or_default().push(row);
        }
        for list in poll_entries.values_mut() {
            list.sort_by(|a, b| {
                b.vote_count.cmp(&a.vote_count).then_with(|| a.entity_id.cmp(&b.entity_id))
            });
        }

        let mut polls = rows.polls;
        // 新しい順。`created_at` が無い行は末尾へ (id で安定させる)。
        polls.sort_by(|a, b| {
            b.created_at.cmp(&a.created_at).then_with(|| a.id.cmp(&b.id))
        });

        Self {
            song_tag_vocab,
            idol_tag_vocab: vocab(rows.idol_tag_vocab),
            unit_tag_vocab: vocab(rows.unit_tag_vocab),
            songs_by_song_tag,
            song_tags: by_entity(rows.song_tags),
            idol_tags: by_entity(rows.idol_tags),
            unit_tags: by_entity(rows.unit_tags),
            favorites: rows.favorites.into_iter().collect(),
            penlight,
            polls,
            poll_entries,
            articles: rows
                .articles
                .into_iter()
                .map(|a| ((a.target_type.clone(), a.target_id.clone()), a))
                .collect(),
        }
    }

    /// 曲に付いたタグ (多い順)。語彙に無いタグ id は落とす (消されたタグ)。
    pub fn song_tags(&self, song_id: &str) -> Vec<(&TagRow, i64)> {
        resolve(&self.song_tags, &self.song_tag_vocab, song_id)
    }

    /// そのタグが付いた曲 (付けた人の多い順)。語彙に無いタグ id は空。
    pub fn songs_with_song_tag(&self, tag_id: &str) -> &[TaggedRow] {
        self.songs_by_song_tag.get(tag_id).map(Vec::as_slice).unwrap_or(&[])
    }

    pub fn idol_tags(&self, idol_id: &str) -> Vec<(&TagRow, i64)> {
        resolve(&self.idol_tags, &self.idol_tag_vocab, idol_id)
    }

    pub fn unit_tags(&self, unit_id: &str) -> Vec<(&TagRow, i64)> {
        resolve(&self.unit_tags, &self.unit_tag_vocab, unit_id)
    }

    /// お気に入りに入れている人の数。
    pub fn favorites(&self, song_id: &str) -> i64 {
        self.favorites.get(song_id).copied().unwrap_or(0)
    }

    /// ペンライトの色セット (得票の多い順)。
    pub fn penlight(&self, song_id: &str) -> &[PenlightVoteRow] {
        self.penlight.get(song_id).map(Vec::as_slice).unwrap_or(&[])
    }

    /// お題の得票 (多い順)。
    pub fn poll_entries(&self, poll_id: &str) -> &[PollEntryRow] {
        self.poll_entries.get(poll_id).map(Vec::as_slice).unwrap_or(&[])
    }
}

fn resolve<'a>(
    tagged: &'a HashMap<String, Vec<TaggedRow>>,
    vocab: &'a HashMap<String, TagRow>,
    id: &str,
) -> Vec<(&'a TagRow, i64)> {
    tagged
        .get(id)
        .map(|rows| {
            rows.iter().filter_map(|r| Some((vocab.get(&r.tag_id)?, r.vote_count))).collect()
        })
        .unwrap_or_default()
}

#[cfg(test)]
mod tests {
    use super::*;

    fn tag(id: &str) -> TagRow {
        TagRow {
            id: id.to_string(),
            name: id.to_uppercase(),
            // 空白だけの説明は build で None に畳まれる。
            description: Some("  ".to_string()),
            category: None,
            color: None,
            is_official: false,
        }
    }
    fn tagged(entity: &str, tag_id: &str, n: i64) -> TaggedRow {
        TaggedRow { entity_id: entity.into(), tag_id: tag_id.into(), vote_count: n }
    }

    fn snap() -> CommunitySnapshot {
        CommunitySnapshot::build(CommunityRows {
            song_tag_vocab: vec![tag("a"), tag("b")],
            idol_tag_vocab: vec![],
            unit_tag_vocab: vec![],
            // 語彙に無い "消えた" も混ぜる。
            song_tags: vec![
                tagged("s1", "a", 3),
                tagged("s1", "消えた", 99),
                tagged("s1", "b", 3),
                tagged("s2", "a", 5),
            ],
            idol_tags: vec![],
            unit_tags: vec![],
            favorites: vec![("s1".into(), 12)],
            penlight: vec![],
            polls: vec![],
            poll_entries: vec![],
            articles: vec![],
        })
    }

    #[test]
    fn 付与数の多い順で同数はタグid順() {
        let s = snap();
        let got: Vec<(&str, i64)> =
            s.song_tags("s1").into_iter().map(|(t, n)| (t.id.as_str(), n)).collect();
        assert_eq!(got, vec![("a", 3), ("b", 3)]);
    }

    #[test]
    fn 語彙から消えたタグは出さない() {
        let s = snap();
        assert!(s.song_tags("s1").iter().all(|(t, _)| t.id != "消えた"));
    }

    #[test]
    fn タグ側から曲を引くと多い順で語彙に無いタグは空() {
        let s = snap();
        let got: Vec<(&str, i64)> =
            s.songs_with_song_tag("a").iter().map(|r| (r.entity_id.as_str(), r.vote_count)).collect();
        assert_eq!(got, vec![("s2", 5), ("s1", 3)]);
        assert!(s.songs_with_song_tag("消えた").is_empty());
        assert!(s.songs_with_song_tag("b").iter().all(|r| r.entity_id == "s1"));
    }
}
