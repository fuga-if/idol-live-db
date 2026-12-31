//! 曲の雰囲気・ジャンル・季節や題材。値と、検索欄での言い方と、みんなのタグとの結び付き。
//!
//! 3 つの項目は、曲の項目 (`song_facets`) の行と、みんなが曲に付けたタグの両方で当てる。
//!
//! | 項目 | 行 (出どころのページがある事実) | タグ |
//! |---|---|---|
//! | `mood` 雰囲気 | 持たない (感じ方なので、事実の表に入れない) | [`MIN_TAG_VOTES`] 人以上が付けた曲 |
//! | `genre` ジャンル | ある | 同じ意味のタグがあれば、同じく |
//! | `subject` 季節・題材 | ある | 同じ意味のタグがあれば、同じく。曲名に言葉がある曲も出す ([`title_says`]) |
//!
//! タグの付いた曲は端末の DB に無い。要るタグを [`needed_tag_ids`] で聞き、OS がサーバから引いて
//! `SongSearchContext::tag_votes` で渡す。ブラウザには、人数の足りた曲を項目の行の形で配る ([`rows_from_tags`])。

use crate::domain::community::CommunitySnapshot;
use crate::domain::display_language::tr;
use crate::domain::snapshot::{Snapshot, SongFacetRow};
use crate::domain::song_search::SongSearchQuery;
use std::collections::{HashMap, HashSet};

/// 何人が付けたタグから、その曲の性質として扱うか。1 人だけの感じ方は検索に出さない。
pub const MIN_TAG_VOTES: i64 = 2;

pub const MOOD: &str = "mood";
pub const GENRE: &str = "genre";
pub const SUBJECT: &str = "subject";

/// 曲に付いたタグ 1 件と、付けた人の数。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct SongTagVotes {
    pub tag_id: String,
    pub song_id: String,
    pub votes: i64,
}

/// 値 1 つ。
struct Topic {
    facet: &'static str,
    value: &'static str,
    /// 同じ意味のタグ (`song_tags.tag_id`)。無ければ空。
    tag: &'static str,
    /// 検索欄での言い方。漢字 1 文字は人の名前や曲名の一部に当たりやすいので、後ろに
    /// 「の曲」などが続くときだけ拾う (`song_facet_search::read_topic`)。
    words: &'static [&'static str],
}

const fn topic(facet: &'static str, value: &'static str, tag: &'static str, words: &'static [&'static str]) -> Topic {
    Topic { facet, value, tag, words }
}

const TOPICS: &[Topic] = &[
    topic(MOOD, "明るい", "tag_5piO44KL44GE", &["明るい", "明るく"]),
    topic(MOOD, "かっこいい", "tag_44GL44Gj44GT44GE", &["かっこいい", "カッコいい", "カッコイイ", "かっこよく", "格好いい"]),
    topic(MOOD, "爽やか", "tag_54i944KE44GL", &["爽やか", "さわやか"]),
    topic(MOOD, "エモーショナル", "tag_44Ko44Oi44O844K3", &["エモーショナル", "エモい"]),
    topic(MOOD, "おしゃれ", "tag_44GK44GX44KD44KM", &["おしゃれ", "オシャレ", "お洒落"]),
    topic(MOOD, "かわいい", "tag_44GL44KP44GE44GE", &["かわいい", "カワイイ", "かわいく", "可愛い"]),
    topic(MOOD, "泣ける", "tag_5rOj44GR44KL", &["泣ける"]),
    topic(MOOD, "壮大", "tag_5aOu5aSn", &["壮大"]),
    topic(MOOD, "ダーク", "tag_44OA44O844Kv", &["ダーク"]),
    topic(MOOD, "チル", "tag_44OB44Or", &["チルい", "チル"]),
    topic(MOOD, "セクシー", "tag_44K744Kv44K344O8", &["セクシー"]),
    topic(MOOD, "しっとり", "tag_44GX44Gj44Go44KK", &["しっとり"]),
    topic(MOOD, "疾走感", "tag_55a-6LWw5oSf", &["疾走感"]),
    topic(GENRE, "ロック", "tag_44Ot44OD44Kv", &["ロック", "ロックンロール"]),
    topic(GENRE, "メタル", "tag_44Oh44K_44Or", &["メタル", "ヘヴィメタル", "ヘビーメタル"]),
    topic(GENRE, "パンク", "", &["パンク"]),
    topic(GENRE, "バラード", "tag_44OQ44Op44O844OJ", &["バラード"]),
    topic(GENRE, "ダンス", "tag_44OA44Oz44K5", &["ダンス", "ダンサブル", "ダンスミュージック"]),
    topic(GENRE, "EDM", "", &["EDM"]),
    topic(GENRE, "テクノ", "tag_44OG44Kv44OO", &["テクノ", "テクノポップ"]),
    topic(GENRE, "エレクトロ", "", &["エレクトロ"]),
    topic(GENRE, "クラブミュージック", "", &["クラブミュージック", "クラブサウンド"]),
    topic(GENRE, "ハウス", "", &["ハウスミュージック"]),
    topic(GENRE, "トランス", "", &["トランス"]),
    topic(GENRE, "ユーロビート", "", &["ユーロビート"]),
    topic(GENRE, "ドラムンベース", "", &["ドラムンベース"]),
    topic(GENRE, "ダブステップ", "tag_44OA44OW44K544OG", &["ダブステップ"]),
    topic(GENRE, "フューチャーベース", "", &["フューチャーベース"]),
    topic(GENRE, "ラップ", "tag_44Op44OD44OX", &["ラップ", "ヒップホップ"]),
    topic(GENRE, "ファンク", "", &["ファンク"]),
    topic(GENRE, "ディスコ", "", &["ディスコ"]),
    topic(GENRE, "R&B", "", &["R&B"]),
    topic(GENRE, "K-POP風", "", &["K-POP風", "K-POP"]),
    topic(GENRE, "ジャズ", "", &["ジャズ", "ジャジー"]),
    topic(GENRE, "スウィング", "tag_44K544Km44Kj44Oz", &["スウィング", "スイング"]),
    topic(GENRE, "シティポップ", "tag_44K344OG44Kj44O8", &["シティポップ", "シティーポップ"]),
    topic(GENRE, "ラテン", "", &["ラテン"]),
    topic(GENRE, "サンバ", "", &["サンバ"]),
    topic(GENRE, "タンゴ", "", &["タンゴ"]),
    topic(GENRE, "スカ", "", &["スカ", "スカパンク"]),
    topic(GENRE, "レゲエ", "", &["レゲエ"]),
    topic(GENRE, "和風", "tag_5ZKM6aKo", &["和風", "和ロック"]),
    topic(GENRE, "沖縄音楽", "", &["沖縄音楽", "沖縄民謡"]),
    topic(GENRE, "演歌", "", &["演歌"]),
    topic(GENRE, "音頭", "", &["音頭"]),
    topic(GENRE, "歌謡曲", "", &["歌謡曲"]),
    topic(GENRE, "エスニック", "tag_44Ko44K544OL44OD", &["エスニック", "民族音楽"]),
    topic(GENRE, "ミュージカル風", "tag_44Of44Ol44O844K4", &["ミュージカル風", "ミュージカル調"]),
    topic(GENRE, "シンフォニック", "", &["シンフォニック"]),
    topic(GENRE, "アシッドジャズ", "", &["アシッドジャズ"]),
    topic(GENRE, "シンセポップ", "", &["シンセポップ"]),
    topic(GENRE, "フレンチポップ", "", &["フレンチポップ"]),
    topic(GENRE, "UKガラージ", "", &["UKガラージ"]),
    topic(GENRE, "レゲトン", "", &["レゲトン"]),
    topic(GENRE, "ロカビリー", "", &["ロカビリー"]),
    topic(GENRE, "ブルース", "", &["ブルース"]),
    topic(GENRE, "フォークロア", "", &["フォークロア"]),
    topic(GENRE, "渋谷系", "", &["渋谷系"]),
    topic(GENRE, "チップチューン", "", &["チップチューン"]),
    topic(GENRE, "特撮ソング風", "", &["特撮ソング"]),
    topic(GENRE, "ワルツ", "tag_44Ov44Or44OE", &["ワルツ"]),
    topic(GENRE, "マーチ", "", &["マーチ", "行進曲"]),
    topic(GENRE, "電波ソング", "", &["電波ソング", "電波曲"]),
    topic(SUBJECT, "春", "tag_5pil", &["春"]),
    topic(SUBJECT, "桜", "", &["桜"]),
    topic(SUBJECT, "夏", "tag_5aSP", &["夏", "真夏", "サマーソング"]),
    topic(SUBJECT, "海", "tag_5rW3", &["海"]),
    topic(SUBJECT, "花火", "", &["花火"]),
    topic(SUBJECT, "お祭り", "tag_44GK56Wt44KK", &["お祭り", "夏祭り"]),
    topic(SUBJECT, "秋", "", &["秋"]),
    topic(SUBJECT, "冬", "tag_5Yas", &["冬", "真冬", "ウインターソング"]),
    topic(SUBJECT, "ハロウィン", "tag_44OP44Ot44Km44Kj", &["ハロウィン", "ハロウィーン"]),
    topic(SUBJECT, "クリスマス", "tag_44Kv44Oq44K544Oe", &["クリスマス"]),
    topic(SUBJECT, "お正月", "", &["お正月", "正月", "新年"]),
    topic(SUBJECT, "バレンタイン", "tag_44OQ44Os44Oz44K_", &["バレンタイン", "バレンタインデー"]),
    topic(SUBJECT, "ホワイトデー", "tag_44Ob44Ov44Kk44OI", &["ホワイトデー"]),
    topic(SUBJECT, "ウェディング", "tag_57WQ5ama", &["ウェディング", "ウエディング", "結婚式", "結婚"]),
    topic(SUBJECT, "恋愛", "tag_5oGL5oSb44K944Oz", &["恋愛", "ラブソング", "恋"]),
    topic(SUBJECT, "失恋", "tag_5aSx5oGL44K944Oz", &["失恋"]),
    topic(SUBJECT, "青春", "tag_6Z2S5pil", &["青春"]),
    topic(SUBJECT, "応援", "tag_5b-c5o-044K944Oz", &["応援歌", "応援"]),
    topic(SUBJECT, "別れ", "", &["別れ"]),
    topic(SUBJECT, "ホラー", "tag_44Ob44Op44O8", &["ホラー"]),
    topic(SUBJECT, "宇宙", "", &["宇宙"]),
    topic(SUBJECT, "星空", "", &["星空", "夜空", "星"]),
    topic(SUBJECT, "おとぎ話", "", &["おとぎ話", "童話"]),
    topic(SUBJECT, "遊園地", "", &["遊園地", "テーマパーク"]),
    topic(SUBJECT, "スポーツ", "", &["スポーツ"]),
    topic(SUBJECT, "野球", "", &["野球"]),
    topic(SUBJECT, "プロレス", "", &["プロレス"]),
    topic(SUBJECT, "食べ物", "", &["食べ物", "料理"]),
    topic(SUBJECT, "旅", "", &["旅"]),
];

pub(crate) fn is_topic(facet: &str) -> bool {
    matches!(facet, MOOD | GENRE | SUBJECT)
}

fn find(facet: &str, value: &str) -> Option<&'static Topic> {
    TOPICS.iter().find(|t| t.facet == facet && t.value == value)
}

/// 検索欄での言い方 → (項目, 値)。
pub(crate) fn topic_words() -> impl Iterator<Item = (&'static str, &'static str, &'static str)> {
    TOPICS.iter().flat_map(|t| t.words.iter().map(move |w| (*w, t.facet, t.value)))
}

/// 語がちょうど値の言い方なら (項目, 値)。「夏」「青春」だけを打ったとき、その語が曲名に付く曲と
/// 並べて、それを題材にした曲も出すのに使う。
pub(crate) fn topic_of_word(word: &str) -> Option<(&'static str, &'static str)> {
    let word = imas_text_fold::fold(word);
    topic_words().find(|(w, _, _)| imas_text_fold::fold(w) == word).map(|(_, f, v)| (f, v))
}

/// 札に出す値の名前 (表示言語)。知らない値は `None`。
pub(crate) fn topic_label(facet: &str, value: &str) -> Option<&'static str> {
    find(facet, value).map(|t| tr(t.value))
}

/// 値がタグでも決まるか。
pub(crate) fn has_tag(facet: &str, value: &str) -> bool {
    find(facet, value).is_some_and(|t| !t.tag.is_empty())
}

/// 曲名にその題材の言葉があるか (「桜の曲」で「桜の頃」、「星の曲」で「星をめざして」)。
/// 季節・題材だけ。ジャンルは曲名に偶然入る (「オーバークロック!」の「ロック」)。
/// 歌唱者を並べた丸括弧 (「(…紫雲清夏… ver.)」) と、別の言葉の一部 (「青春」の「春」、「初星」の「星」) は見ない。
pub(crate) fn title_says(facet: &str, value: &str, title: &str) -> bool {
    if facet != SUBJECT {
        return false;
    }
    let Some(topic) = find(facet, value) else { return false };
    let mut depth = 0;
    let bare: String = title
        .chars()
        .filter(|c| {
            depth += i32::from(matches!(c, '(' | '（'));
            let outside = depth <= 0;
            depth -= i32::from(matches!(c, ')' | '）'));
            outside
        })
        .collect();
    topic.words.iter().any(|w| {
        let others = TOPICS.iter().filter(|t| t.facet == SUBJECT && t.value != value).flat_map(|t| t.words.iter().copied());
        let longer = others.chain(["初星"]).filter(|o| o.len() > w.len() && o.contains(w));
        longer.fold(bare.clone(), |s, o| s.replace(o, " ")).contains(w)
    })
}

/// クエリを引くのに要るタグの id。OS はこの id のタグが付いた曲を引いて
/// `SongSearchContext::tag_votes` に入れる。空なら何も引かなくてよい。
pub fn needed_tag_ids(q: &SongSearchQuery) -> Vec<String> {
    let conditions = q.facets.iter().map(|c| (c.facet.as_str(), c.value.as_str()));
    let words = q.words.iter().filter_map(|w| topic_of_word(w));
    let mut out: Vec<String> = Vec::new();
    for t in conditions.chain(words).filter_map(|(f, v)| find(f, v)).filter(|t| !t.tag.is_empty()) {
        if !out.iter().any(|id| id == t.tag) {
            out.push(t.tag.to_string());
        }
    }
    out
}

/// (項目, 値) → 人数の足りた曲の id。
pub(crate) struct TaggedSongs<'a> {
    by_tag: HashMap<&'a str, HashSet<&'a str>>,
}

impl<'a> TaggedSongs<'a> {
    /// `None` は「引けなかった」。
    pub fn new(votes: Option<&'a [SongTagVotes]>) -> Option<Self> {
        let mut by_tag: HashMap<&str, HashSet<&str>> = HashMap::new();
        for v in votes?.iter().filter(|v| v.votes >= MIN_TAG_VOTES) {
            by_tag.entry(v.tag_id.as_str()).or_default().insert(v.song_id.as_str());
        }
        Some(Self { by_tag })
    }

    pub fn contains(&self, facet: &str, value: &str, song_id: &str) -> bool {
        find(facet, value)
            .filter(|t| !t.tag.is_empty())
            .and_then(|t| self.by_tag.get(t.tag))
            .is_some_and(|songs| songs.contains(song_id))
    }
}

/// 人数の足りたタグを、曲の項目の行の形にする (ブラウザに配る `tables.json` 用。DB には入れない)。
/// `rows` にもうある値は足さない。
pub fn rows_from_tags(community: &CommunitySnapshot, snap: &Snapshot, rows: &[SongFacetRow]) -> Vec<SongFacetRow> {
    let have: HashSet<(u32, &str, &str)> =
        rows.iter().map(|r| (r.song, r.facet.as_str(), r.value.as_str())).collect();
    TOPICS
        .iter()
        .filter(|t| !t.tag.is_empty())
        .flat_map(|t| community.songs_with_song_tag(t.tag).iter().map(move |row| (t, row)))
        .filter(|(_, row)| row.vote_count >= MIN_TAG_VOTES)
        .filter_map(|(t, row)| Some((t, *snap.song_index_by_id.get(&row.entity_id)?)))
        .filter(|(t, song)| !have.contains(&(*song, t.facet, t.value)))
        .map(|(t, song)| SongFacetRow {
            song,
            facet: t.facet.to_string(),
            value: t.value.to_string(),
            ..SongFacetRow::default()
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::domain::community::{CommunityRows, TagRow, TaggedRow};
    use crate::domain::song_facet_search::SongFacetCondition;
    use crate::test_support::bundle_snapshot;

    #[test]
    fn titles_count_only_when_the_word_is_the_subject() {
        for (value, title, want) in [
            ("夏", "夏のBang!!", true),
            ("夏", "修楽旅行 (倉本千奈・紫雲清夏・秦谷美鈴・十王星南 ver.)", false),
            ("春", "春と光", true),
            ("春", "青春コンプレックス", false),
            ("青春", "青春コンプレックス", true),
            ("星空", "星をめざして", true),
            ("星空", "初星体操第一", false),
            ("桜", "初恋 〜一章 片想いの桜〜", true),
        ] {
            assert_eq!(title_says(SUBJECT, value, title), want, "{value} / {title}");
        }
        assert!(!title_says(GENRE, "ロック", "オーバークロック!"));
    }

    #[test]
    fn 値と言い方は重ならない() {
        let mut values = HashSet::new();
        let mut words = HashSet::new();
        let mut tags = HashSet::new();
        for t in TOPICS {
            assert!(is_topic(t.facet), "{}", t.facet);
            assert!(values.insert((t.facet, t.value)), "値が重なる: {}", t.value);
            assert!(t.tag.is_empty() || tags.insert(t.tag), "タグが重なる: {}", t.value);
            for w in t.words {
                assert!(words.insert(*w), "言い方が重なる: {w}");
            }
            // 雰囲気は行を持たないので、タグが無いと何も当たらない。
            assert!(t.facet != MOOD || !t.tag.is_empty(), "{}", t.value);
        }
    }

    #[test]
    fn 要るタグは条件と曲名の語から集める() {
        let q = SongSearchQuery {
            words: vec!["青春".into(), "GO MY WAY".into()],
            facets: vec![
                SongFacetCondition::new(MOOD, "爽やか"),
                SongFacetCondition::new(GENRE, "EDM"),
                SongFacetCondition::new("anime", "OP"),
                SongFacetCondition::new(SUBJECT, "青春"),
            ],
            ..SongSearchQuery::default()
        };
        assert_eq!(needed_tag_ids(&q), ["tag_54i944KE44GL", "tag_6Z2S5pil"]);
        assert!(needed_tag_ids(&SongSearchQuery::default()).is_empty());
    }

    #[test]
    fn 一人だけのタグは行にしない() {
        let snap = bundle_snapshot();
        let tag = "tag_54i944KE44GL";
        let tagged = |song: &str, votes| TaggedRow { entity_id: song.into(), tag_id: tag.into(), vote_count: votes };
        let community = CommunitySnapshot::build(CommunityRows {
            song_tag_vocab: vec![TagRow {
                id: tag.into(),
                name: "爽やか".into(),
                description: None,
                category: None,
                color: None,
                is_official: false,
            }],
            idol_tag_vocab: vec![],
            unit_tag_vocab: vec![],
            song_tags: vec![tagged("ml_union", 2), tagged("ml_flyers", 1), tagged("消えた曲", 9)],
            idol_tags: vec![],
            unit_tags: vec![],
            favorites: vec![],
            penlight: vec![],
            polls: vec![],
            poll_entries: vec![],
            articles: vec![],
        });
        let rows = rows_from_tags(&community, snap, &[]);
        let got: Vec<(&str, &str, &str)> =
            rows.iter().map(|r| (snap.songs[r.song as usize].id.as_str(), r.facet.as_str(), r.value.as_str())).collect();
        assert_eq!(got, [("ml_union", MOOD, "爽やか")]);
        assert!(rows_from_tags(&community, snap, &rows).is_empty(), "もうある値は足さない");
    }
}
