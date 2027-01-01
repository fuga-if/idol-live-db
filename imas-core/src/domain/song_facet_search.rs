//! 曲の項目 (`song_facets`) と、曲についての数 (テンポ・歌う人数・披露回数・年) で探す部分。
//!
//! - 条件の形 ([`SongFacetCondition`]) と、曲が条件に合うか ([`FacetProbe`])
//! - 札の文言 ([`facet_chip`])
//! - 検索欄の文から、その条件になる言葉を拾う ([`find_phrases`])
//!
//! ## 当てかた
//!
//! 条件は「項目 + その値に含まれる言葉」。同じ項目の条件は**同じ 1 行**で全部を満たすこと
//! (「アニマス」「挿入歌」→ `アニマス 挿入歌` の行がある曲)。ただし同じ種類の言葉どうし
//! (「OP」「ED」) はどれか。
//!
//! ゲームの名前は、周年・テーマソング・イベント・タイプの条件があれば**その行のゲーム**のこと
//! (「ミリシタ 周年曲」= `ミリシタ N周年` の行がある曲)。無ければ、そのゲームに入っている曲。
//!
//! 雰囲気・ジャンル・季節や題材は、行のほかに、みんなのタグでも当てる ([`crate::domain::song_topics`])。
//! こちらは同じ項目でも条件ごとに別々に見る (「明るくて爽やかな曲」は両方に当たる曲)。
//!
//! ## 言葉は、当たる行があるときだけ拾う
//!
//! 項目の行がまだ無い DB (古い同梱 DB) では何も拾わず、今までどおり語で探す。

use crate::domain::display_language::{tr, trf};
use crate::domain::snapshot::{Snapshot, SongFacetRow};
use crate::domain::song_facets::facets_of_song;
use crate::domain::song_search::CountRange;
use crate::domain::song_topics::{self, TaggedSongs};

/// 曲の項目の条件 1 つ。`facet` が空ならどの項目でも、`value` が空ならその項目があればよい。
#[derive(uniffi::Record, serde::Serialize, serde::Deserialize, Clone, Debug, PartialEq, Eq, Default)]
#[serde(rename_all = "camelCase", default)]
#[cfg_attr(feature = "web-export", derive(ts_rs::TS), ts(export, export_to = "../../web/src/lib/schema/"))]
pub struct SongFacetCondition {
    /// 項目のキー (`song_facets::SONG_FACETS`)。
    pub facet: String,
    /// 値に含まれる言葉 (`周年` `7周年` `挿入歌`)。ゲームなら名前そのもの。
    pub value: String,
}

impl SongFacetCondition {
    pub fn new(facet: &str, value: &str) -> Self {
        Self { facet: facet.to_string(), value: value.to_string() }
    }
}

const GAME: &str = "game";

/// 値がゲームの名前で始まる項目。ゲームの条件はこの行に掛ける。
const GAME_BOUND: [&str; 4] = ["anniversary", "theme", "game_event", "game_attr"];

/// 収録曲をほぼ全部集めてあるゲーム。ほかのゲームは行が一部しか無いので、「〜の曲」は
/// 収録曲でなくブランドの曲として探す (一部だけを全部のように見せない)。
const COVERED_GAMES: [&str; 4] = ["ミリシタ", "デレステ", "サイスタ", "アケマス"];

// ---------------------------------------------------------------------------
// 評価
// ---------------------------------------------------------------------------

/// 値に言葉があるか。数字と英字は語の切れ目で見る (「1周年」を「11周年」に、「OP」を「POP」に当てない)。
fn has_word(value: &str, word: &str) -> bool {
    let joined = |inner: Option<char>, outer: Option<char>| match (inner, outer) {
        (Some(i), Some(o)) if i.is_ascii_digit() => o.is_ascii_digit(),
        (Some(i), Some(o)) if i.is_ascii_alphabetic() => o.is_ascii_alphanumeric(),
        _ => false,
    };
    value.match_indices(word).any(|(at, _)| {
        !joined(word.chars().next(), value[..at].chars().next_back())
            && !joined(word.chars().next_back(), value[at + word.len()..].chars().next())
    })
}

/// 言葉が指す値の言い方。「主題歌」は OP・ED も、「劇中歌」は挿入歌も言う。
fn spellings<'a>(facet: &str, word: &'a str) -> Vec<&'a str> {
    match (facet, word) {
        ("anime", "主題歌") => vec!["主題歌", "OP", "ED"],
        ("anime", "劇中歌") => vec!["劇中歌", "挿入歌"],
        _ => vec![word],
    }
}

/// 言葉の種類。同じ種類どうしは「どれか」、違う種類どうしは「両方」。
fn slot(facet: &str, word: &str) -> u8 {
    let usage = ["OP", "ED", "挿入歌", "劇中歌", "主題歌", "イメージソング", "特典CD"];
    match facet {
        "anime" if usage.contains(&word) => 1,
        "anniversary" if word == "周年" => 2,
        "anniversary" if word.ends_with("周年") => 1,
        "project" if word.starts_with('第') => 1,
        _ => 0,
    }
}

fn is_game(value: &str, game: &str) -> bool {
    value == game || value.strip_prefix(game).is_some_and(|rest| rest.starts_with('('))
}

/// 1 つの項目の条件 (種類ごとに、どれか当たればよい言葉)。
struct FacetGroup {
    facet: String,
    slots: Vec<(u8, Vec<String>)>,
}

impl FacetGroup {
    fn accepts(&self, row: &SongFacetRow, games: &[String]) -> bool {
        (self.facet.is_empty() || row.facet == self.facet)
            && (games.is_empty()
                || !GAME_BOUND.contains(&self.facet.as_str())
                || games.iter().any(|g| row.value.starts_with(g.as_str())))
            && self.slots.iter().all(|(_, words)| words.iter().any(|w| has_word(&row.value, w)))
    }
}

/// 雰囲気・ジャンル・季節や題材の条件 1 つ。
pub(crate) struct TopicProbe {
    condition: SongFacetCondition,
    /// 行かタグで、当たる曲を言えるか。偽 (雰囲気なのにタグを引けていない) なら絞らない。
    known: bool,
}

impl TopicProbe {
    pub fn new(snap: &Snapshot, condition: &SongFacetCondition, tagged: Option<&TaggedSongs>) -> Self {
        let known = tagged.is_some()
            || !song_topics::has_tag(&condition.facet, &condition.value)
            || snap.song_facets.iter().any(|r| Self::row_matches(condition, r));
        Self { condition: condition.clone(), known }
    }

    fn row_matches(c: &SongFacetCondition, row: &SongFacetRow) -> bool {
        // 季節・題材は値そのものだけ (「春」で「青春」の曲を出さない)。ほかは「アシッドジャズ」を「ジャズ」でも出す。
        row.facet == c.facet && if c.facet == song_topics::SUBJECT { row.value == c.value } else { has_word(&row.value, &c.value) }
    }

    pub fn is_known(&self) -> bool {
        self.known
    }

    /// 行・タグ・曲名のどれかで当たるか (引けていないときは偽)。
    pub fn matches(&self, snap: &Snapshot, song: u32, tagged: Option<&TaggedSongs>) -> bool {
        let c = &self.condition;
        facets_of_song(snap, song).any(|r| Self::row_matches(c, r))
            || tagged.is_some_and(|t| t.contains(&c.facet, &c.value, &snap.songs[song as usize].id))
            || song_topics::title_says(&c.facet, &c.value, &snap.songs[song as usize].title)
    }
}

/// 条件の束。1 曲ずつ [`FacetProbe::accepts`] に掛ける。
pub(crate) struct FacetProbe {
    groups: Vec<FacetGroup>,
    games: Vec<String>,
    topics: Vec<SongFacetCondition>,
}

impl FacetProbe {
    pub fn new(conditions: &[SongFacetCondition]) -> Self {
        let mut groups: Vec<FacetGroup> = Vec::new();
        let mut games = Vec::new();
        let mut topics = Vec::new();
        for c in conditions {
            if song_topics::is_topic(&c.facet) {
                topics.push(c.clone());
                continue;
            }
            if c.facet == GAME && !c.value.is_empty() {
                games.push(c.value.clone());
                continue;
            }
            // 項目を決めない条件は、1 つずつ別の行でよい。
            let at = groups.iter().position(|g| !g.facet.is_empty() && g.facet == c.facet).unwrap_or_else(|| {
                groups.push(FacetGroup { facet: c.facet.clone(), slots: Vec::new() });
                groups.len() - 1
            });
            if c.value.is_empty() {
                continue;
            }
            let words = spellings(&c.facet, &c.value).into_iter().map(str::to_string);
            let kind = slot(&c.facet, &c.value);
            match groups[at].slots.iter_mut().find(|(k, _)| *k == kind) {
                Some((_, all)) => all.extend(words),
                None => groups[at].slots.push((kind, words.collect())),
            }
        }
        Self { groups, games, topics }
    }

    /// 雰囲気・ジャンル・季節や題材の条件 (タグも見るので、行だけの条件とは別に当てる)。
    pub fn topics(&self, snap: &Snapshot, tagged: Option<&TaggedSongs>) -> Vec<TopicProbe> {
        self.topics.iter().map(|c| TopicProbe::new(snap, c, tagged)).collect()
    }

    /// 行だけで当てる条件が無いか。雰囲気などは数えない (その条件だけなら、一覧で隠している
    /// 別バージョンやカバーは隠したままにする)。
    pub fn is_empty(&self) -> bool {
        self.groups.is_empty() && self.games.is_empty()
    }

    pub fn accepts(&self, snap: &Snapshot, song: u32) -> bool {
        let bound = self.groups.iter().any(|g| GAME_BOUND.contains(&g.facet.as_str()));
        let in_games = bound
            || self.games.iter().all(|game| {
                facets_of_song(snap, song).any(|r| r.facet == GAME && is_game(&r.value, game))
            });
        in_games
            && self.groups.iter().all(|g| {
                // 曲タイプが「タイアップ」の曲も、コラボ・タイアップの曲に数える。
                let tie_in = g.facet == "tie_up"
                    && g.slots.is_empty()
                    && snap.songs[song as usize].song_type.as_deref() == Some("tie_in");
                tie_in || facets_of_song(snap, song).any(|r| g.accepts(r, &self.games))
            })
    }

    /// 合う曲が 1 曲でもあるか。
    fn any(&self, snap: &Snapshot) -> bool {
        (0..snap.songs.len() as u32).any(|i| self.accepts(snap, i))
    }
}

/// その曲の役目の名前 (`学マス 初星学園の校歌` → `校歌`)。テーマソングの項目の、最後の言葉。
/// 曲名と同じ重みで当てる: 「校歌」と打つ人は、曲名に「校歌」と付く曲だけを探しているのではない。
pub(crate) fn role_names(snap: &Snapshot, song: u32) -> impl Iterator<Item = &str> + '_ {
    facets_of_song(snap, song)
        .filter(|r| r.facet == "theme")
        .filter_map(|r| r.value.rsplit([' ', 'の']).next())
        .filter(|name| !name.is_empty())
}

/// 曲をもともと歌っている人数。分からない曲は 0。
pub(crate) fn singer_count(snap: &Snapshot, song: u32) -> u32 {
    let mut idols: Vec<u32> =
        snap.artists_by_song[song as usize].iter().filter(|l| l.role == "original").map(|l| l.idol).collect();
    idols.sort_unstable();
    idols.dedup();
    idols.len() as u32
}

// ---------------------------------------------------------------------------
// 札
// ---------------------------------------------------------------------------

/// 値によく出る言葉。札では表示言語で出す (ほかの値は名前なのでデータのまま)。
fn value_label(value: &str) -> String {
    if let Some(n) = value.strip_suffix("周年").and_then(|n| n.parse::<u32>().ok()) {
        return trf("{n}周年", &[("n", &n)]);
    }
    let word = match value {
        "挿入歌" => tr("挿入歌"),
        "劇中歌" => tr("劇中歌"),
        "主題歌" => tr("主題歌"),
        "特典CD" => tr("特典CD"),
        "劇場版" => tr("劇場版"),
        "テーマソング" => tr("テーマソング"),
        "イメージソング" => tr("イメージソング"),
        "総選挙" => tr("総選挙"),
        "投票" => tr("投票"),
        "誕生日記念" => tr("誕生日記念"),
        "エイプリルフール" => tr("エイプリルフール"),
        "越境" => tr("越境"),
        "朗読劇" => tr("朗読劇"),
        "舞台" => tr("舞台"),
        "漫画" => tr("漫画"),
        "MUSICAL" => tr("ミュージカル"),
        "キュート" => tr("キュート"),
        "クール" => tr("クール"),
        "パッション" => tr("パッション"),
        "フィジカル" => tr("フィジカル"),
        "インテリ" => tr("インテリ"),
        "メンタル" => tr("メンタル"),
        "全タイプ" => tr("全タイプ"),
        _ => return value.to_string(),
    };
    word.to_string()
}

/// 札の (種類の小さな字, 名前)。種類は原文で返す (`SearchChip::new` が表示言語にする)。
pub(crate) fn facet_chip(c: &SongFacetCondition) -> (&'static str, String) {
    if let Some(name) = song_topics::topic_label(&c.facet, &c.value) {
        let kind = match c.facet.as_str() {
            song_topics::MOOD => "雰囲気",
            song_topics::GENRE => "ジャンル",
            _ => "季節・題材",
        };
        return (kind, name.to_string());
    }
    let (kind, name) = match (c.facet.as_str(), c.value.as_str()) {
        ("anniversary", "" | "周年") => ("", tr("周年曲")),
        ("anniversary", v) => return ("記念", value_label(v)),
        ("theme", "") => ("", tr("テーマソング")),
        ("anime", "") => ("", tr("アニメの曲")),
        ("anime", v) => return ("アニメ", value_label(v)),
        (GAME, v) => return ("ゲーム", value_label(v)),
        ("game_attr", "") => ("", tr("タイプのある曲")),
        ("game_attr", v) => return ("タイプ", value_label(v)),
        ("game_event", "") => ("", tr("イベント曲")),
        ("game_event", v) => return ("イベント", value_label(v)),
        ("tie_up", "") => ("", tr("コラボ・タイアップ")),
        ("tie_up", v) => return ("タイアップ", value_label(v)),
        ("original", "") => ("", tr("原曲のある曲")),
        ("original", v) => return ("原曲", value_label(v)),
        ("radio", "") => ("", tr("ラジオの曲")),
        ("radio", v) => return ("ラジオ", value_label(v)),
        ("written_for", "" | "書き下ろし") => ("", tr("ライブの書き下ろし")),
        ("written_for", "会場") => ("", tr("会場限定CD")),
        ("written_for", v) => return ("ライブ", value_label(v)),
        ("project", "") => ("", tr("企画の曲")),
        ("project", v) => return ("企画", value_label(v)),
        ("media", "") => ("", tr("舞台・漫画の曲")),
        ("media", v) => return ("作品", value_label(v)),
        (_, v) => return ("", value_label(v)),
    };
    (kind, name.to_string())
}

/// 数の後ろに付ける言葉。
#[derive(Clone, Copy)]
pub(crate) enum RangeUnit {
    /// 数だけ (BPM)。
    Plain,
    People,
    Times,
}

/// 数の幅の文言 (`2人` `180以上` `150〜180`)。
pub(crate) fn range_label(r: &CountRange, unit: RangeUnit) -> String {
    let one = |n: u32, plain, people, times| {
        let text = match unit {
            RangeUnit::Plain => plain,
            RangeUnit::People => people,
            RangeUnit::Times => times,
        };
        trf(text, &[("n", &n)])
    };
    match (r.min, r.max) {
        (Some(a), Some(b)) if a == b => one(a, "{n}", "{n}人", "{n} 回"),
        (Some(a), Some(b)) => {
            let text = match unit {
                RangeUnit::Plain => "{min}〜{max}",
                RangeUnit::People => "{min}〜{max}人",
                RangeUnit::Times => "{min}〜{max} 回",
            };
            trf(text, &[("min", &a), ("max", &b)])
        }
        (Some(a), None) => one(a, "{n}以上", "{n}人以上", "{n} 回以上"),
        (None, Some(b)) => one(b, "{n}以下", "{n}人以下", "{n} 回以下"),
        (None, None) => String::new(),
    }
}

// ---------------------------------------------------------------------------
// 文の中の言葉
// ---------------------------------------------------------------------------

/// 文から拾った条件。
#[derive(Clone, Debug, PartialEq)]
pub(crate) enum Phrase {
    Facet(SongFacetCondition),
    Bpm(CountRange),
    Singers(CountRange),
    Performed(CountRange),
    /// 年の幅。片方だけでもよい。
    Years(Option<i32>, Option<i32>),
}

/// 拾った言葉の、元の文のバイト位置。
#[derive(Clone, Debug, PartialEq)]
pub(crate) struct PhraseHit {
    pub start: usize,
    pub end: usize,
    pub phrase: Phrase,
}

/// 言葉 → (項目, 値)。
const PHRASES: &[(&str, &str, &str)] = &[
    ("周年記念楽曲", "anniversary", "周年"),
    ("周年記念曲", "anniversary", "周年"),
    ("周年記念", "anniversary", "周年"),
    ("周年楽曲", "anniversary", "周年"),
    ("周年曲", "anniversary", "周年"),
    ("周年", "anniversary", "周年"),
    ("アニバーサリー曲", "anniversary", "周年"),
    ("アニバ曲", "anniversary", "周年"),
    ("テレビアニメ", "anime", ""),
    ("TVアニメ", "anime", ""),
    ("アニメソング", "anime", ""),
    ("アニソン", "anime", ""),
    ("アニメ", "anime", ""),
    ("オープニングテーマ", "anime", "OP"),
    ("オープニング", "anime", "OP"),
    ("OP", "anime", "OP"),
    ("エンディングテーマ", "anime", "ED"),
    ("エンディング", "anime", "ED"),
    ("ED", "anime", "ED"),
    ("挿入歌", "anime", "挿入歌"),
    ("劇中歌", "anime", "劇中歌"),
    ("主題歌", "anime", "主題歌"),
    ("特典CD", "anime", "特典CD"),
    ("劇場版", "anime", "劇場版"),
    ("映画", "anime", "劇場版"),
    ("アニマス", "anime", "アニマス"),
    ("ぷちます", "anime", "ぷちます"),
    ("ゼノグラシア", "anime", "ゼノグラシア"),
    ("デレアニ", "anime", "デレアニ"),
    ("シンデレラガールズ劇場", "anime", "しんげき"),
    ("しんげき", "anime", "しんげき"),
    ("U149", "anime", "U149"),
    ("ミリアニ", "anime", "ミリアニ"),
    ("シャニアニ", "anime", "シャニアニ"),
    ("テーマソング", "theme", "テーマソング"),
    ("テーマ曲", "theme", "テーマソング"),
    ("イメージソング", "", "イメージソング"),
    ("コラボ曲", "tie_up", ""),
    ("コラボ", "tie_up", ""),
    ("CMソング", "tie_up", "CM"),
    ("CM曲", "tie_up", "CM"),
    ("CMの曲", "tie_up", "CM"),
    ("ラジオ", "radio", ""),
    ("ミリラジ", "radio", "MillionRADIO"),
    ("デレラジ", "radio", "デレラジ"),
    ("総選挙", "project", "総選挙"),
    ("投票企画", "project", "投票"),
    ("投票で選ばれた", "project", "投票"),
    ("投票で決まった", "project", "投票"),
    ("投票", "project", "投票"),
    ("誕生日記念", "project", "誕生日記念"),
    ("エイプリルフール", "", "エイプリルフール"),
    ("書き下ろし", "written_for", "書き下ろし"),
    ("書下ろし", "written_for", "書き下ろし"),
    ("会場限定CD", "written_for", "会場"),
    ("会場限定", "written_for", "会場"),
    ("越境", "written_for", "越境"),
    ("朗読劇", "media", "朗読劇"),
    ("ミュージカル", "media", "MUSICAL"),
    ("舞台", "media", "舞台"),
    ("漫画", "media", "漫画"),
    ("マンガ", "media", "漫画"),
    ("コミック", "media", "漫画"),
    ("イベント楽曲", "game_event", ""),
    ("イベント曲", "game_event", ""),
    ("イベントの曲", "game_event", ""),
    ("ワンフォーオール", GAME, "OFA"),
    ("OFA", GAME, "OFA"),
    ("マストソングス", GAME, "マストソングス"),
    ("プラチナスターズ", GAME, "プラチナスターズ"),
    ("プラスタ", GAME, "プラチナスターズ"),
    ("ステラステージ", GAME, "ステラステージ"),
    ("シャイニーフェスタ", GAME, "シャイニーフェスタ"),
    ("アイマス2", GAME, "アイマス2"),
    ("箱マス", GAME, "箱マス"),
    ("L4U", GAME, "L4U"),
    ("ツアマス", GAME, "ツアマス"),
    ("ポプマス", GAME, "ポプマス"),
    ("ポップリンクス", GAME, "ポプマス"),
    ("スタマス", GAME, "スターリットシーズン"),
    ("スターリットシーズン", GAME, "スターリットシーズン"),
];

/// ゲームのタイプ。「キュート曲」「クールタイプ」のように後ろが曲・タイプの語か、文にゲームの
/// 名前があるときだけ拾う (「クールな曲」は曲調のこと)。
const TYPE_PHRASES: &[(&str, &str)] = &[
    ("キュート", "キュート"),
    ("Cute", "キュート"),
    ("クール", "クール"),
    ("Cool", "クール"),
    ("パッション", "パッション"),
    ("Passion", "パッション"),
    ("プリンセス", "Princess"),
    ("Princess", "Princess"),
    ("フェアリー", "Fairy"),
    ("Fairy", "Fairy"),
    ("エンジェル", "Angel"),
    ("Angel", "Angel"),
    ("フィジカル", "フィジカル"),
    ("インテリ", "インテリ"),
    ("メンタル", "メンタル"),
    ("全タイプ", "全タイプ"),
    ("オールタイプ", "全タイプ"),
];

/// ゲーム内のイベントの呼び方。文にゲームの名前があるときだけ拾う。
const EVENT_PHRASES: [(&str, &str); 5] = [
    ("グルーヴ", "LIVE Groove"),
    ("パレード", "LIVE Parade"),
    ("カーニバル", "LIVE Carnival"),
    ("プラチナツアー", "プラチナスターツアー"),
    ("プラチナシアター", "プラチナスターシアター"),
];

const TYPE_TAILS: [&str; 5] = ["楽曲", "曲", "の曲", "タイプ", "属性"];

/// 1 文字ずつ揃えた文 (全角の英数字・大文字小文字・カタカナの違いをならす)。記号と空白は残す。
struct Chars {
    /// (揃えた文字, 元の文字, 元のバイト位置)
    items: Vec<(char, char, usize)>,
    len: usize,
}

fn level(c: char) -> char {
    let c = match c {
        '\u{FF01}'..='\u{FF5E}' => char::from_u32(c as u32 - 0xFEE0).unwrap_or(c),
        _ => c,
    };
    imas_text_fold::fold_kana(c.to_ascii_lowercase())
}

fn is_katakana(c: char) -> bool {
    ('\u{30A1}'..='\u{30FC}').contains(&c)
}

impl Chars {
    fn new(text: &str) -> Self {
        Self { items: text.char_indices().map(|(b, c)| (level(c), c, b)).collect(), len: text.len() }
    }

    fn at(&self, i: usize) -> Option<char> {
        self.items.get(i).map(|x| x.0)
    }

    fn byte(&self, i: usize) -> usize {
        self.items.get(i).map_or(self.len, |x| x.2)
    }

    /// `i` から `word` が始まるなら、その終わり。
    fn eat(&self, i: usize, word: &str) -> Option<usize> {
        let mut at = i;
        for c in word.chars() {
            if self.at(at)? != level(c) {
                return None;
            }
            at += 1;
        }
        Some(at)
    }

    fn eat_any(&self, i: usize, words: &[&str]) -> Option<usize> {
        words.iter().find_map(|w| self.eat(i, w))
    }

    fn skip(&self, mut i: usize, chars: &str) -> usize {
        while self.at(i).is_some_and(|c| c.is_whitespace() || chars.contains(c)) {
            i += 1;
        }
        i
    }

    /// `i` から始まる数 (前の文字が数字なら途中なので読まない)。
    fn number(&self, i: usize) -> Option<(u32, usize)> {
        if i > 0 && self.at(i - 1).is_some_and(|c| c.is_ascii_digit()) {
            return None;
        }
        let mut n = 0u32;
        let mut at = i;
        while let Some(d) = self.at(at).and_then(|c| c.to_digit(10)) {
            if at - i >= 4 {
                return None;
            }
            n = n * 10 + d;
            at += 1;
        }
        (at > i).then_some((n, at))
    }

    /// [a, b) が語として切れているか。カタカナの語・英数字の語の途中なら偽
    /// (「アニメロ」の「アニメ」、「STOP」の「OP」)。`taken` はもう拾った所 (そこは語の切れ目)。
    fn whole_word(&self, a: usize, b: usize, taken: &[bool]) -> bool {
        let raw = |i: usize| self.items.get(i).map(|x| x.1);
        let joined = |inner: Option<char>, outer: Option<char>| match (inner, outer) {
            (Some(i), Some(o)) => is_katakana(i) && is_katakana(o) || level(i).is_ascii_alphanumeric() && level(o).is_ascii_alphanumeric(),
            _ => false,
        };
        let before = a > 0 && !taken[a - 1] && joined(raw(a), raw(a - 1));
        let after = b < taken.len() && !taken[b] && joined(raw(b - 1), raw(b));
        !before && !after
    }
}

/// 数の後ろの「以上」「以下」を読む。無ければちょうど。
fn bounds(chars: &Chars, n: u32, at: usize) -> (CountRange, usize) {
    if let Some(end) = chars.eat(at, "以上") {
        (CountRange { min: Some(n), max: None }, end)
    } else if let Some(end) = chars.eat(at, "以下") {
        (CountRange { min: None, max: Some(n) }, end)
    } else {
        (CountRange { min: Some(n), max: Some(n) }, at)
    }
}

/// 「BPM180以上」「BPM150〜170」「180BPM」「テンポ120台」。
fn read_bpm(chars: &Chars, i: usize) -> Option<(CountRange, usize)> {
    if let Some((n, at)) = chars.number(i) {
        let end = chars.eat(chars.skip(at, ""), "bpm")?;
        return Some(bounds(chars, n, chars.skip(end, "")));
    }
    if i > 0 && chars.at(i - 1).is_some_and(|c| c.is_ascii_alphabetic()) {
        return None;
    }
    let at = chars.eat_any(i, &["bpm", "テンポ"])?;
    let (n, at) = chars.number(chars.skip(at, ":=がはの"))?;
    if let Some(end) = chars.eat(at, "台") {
        return Some((CountRange { min: Some(n), max: Some(n + 9) }, end));
    }
    let sep = chars.skip(at, "");
    if chars.at(sep).is_some_and(|c| "〜~-".contains(c)) || chars.eat(sep, "から").is_some() {
        let next = chars.eat(sep, "から").unwrap_or(sep + 1);
        return Some(match chars.number(chars.skip(next, "")) {
            Some((m, end)) => (CountRange { min: Some(n.min(m)), max: Some(n.max(m)) }, end),
            None => (CountRange { min: Some(n), max: None }, next),
        });
    }
    let (range, end) = bounds(chars, n, sep);
    let end = if range.min == range.max { at } else { end };
    Some((range, end))
}

/// 数で始まる言い方 (周年・人数・回数・年)。`elections` は文に総選挙の話があるか (「第8回」を拾う)。
fn read_number(chars: &Chars, i: usize, elections: bool) -> Option<(Phrase, usize)> {
    if let Some(at) = chars.eat(i, "第") {
        let (n, at) = chars.number(at)?;
        let end = chars.eat(at, "回").filter(|_| elections)?;
        return Some((Phrase::Facet(SongFacetCondition::new("project", &format!("第{n}回"))), end));
    }
    if i > 0 && chars.at(i - 1) == Some('第') {
        return None;
    }
    let (n, at) = chars.number(i)?;
    if let Some(end) = chars.eat(at, "周年") {
        let end = chars.eat_any(end, &["記念楽曲", "記念曲", "記念", "楽曲", "曲"]).unwrap_or(end);
        return Some((Phrase::Facet(SongFacetCondition::new("anniversary", &format!("{n}周年"))), end));
    }
    if (1900..2100).contains(&n) {
        let year = n as i32;
        let after = chars.eat(at, "年").unwrap_or(at);
        if after > at {
            if let Some(end) = chars.eat(at, "年代") {
                return Some((Phrase::Years(Some(year), Some(year + 9)), end));
            }
            if let Some(end) = chars.eat(after, "から") {
                return Some((Phrase::Years(Some(year), None), end));
            }
            if let Some(end) = chars.eat(after, "まで") {
                return Some((Phrase::Years(None, Some(year)), end));
            }
        }
        if let Some(end) = chars.eat_any(after, &["以降", "以後"]) {
            return Some((Phrase::Years(Some(year), None), end));
        }
        if let Some(end) = chars.eat(after, "以前") {
            return Some((Phrase::Years(None, Some(year)), end));
        }
        return None;
    }
    if let Some(after) = chars.eat(at, "回") {
        let (range, end) = bounds(chars, n, after);
        if end > after {
            return Some((Phrase::Performed(range), end));
        }
        let end = chars.eat_any(after, &["だけ", "しか", "のみ"])?;
        return Some((Phrase::Performed(range), end));
    }
    if let Some(after) = chars.eat(at, "人") {
        let (range, end) = bounds(chars, n, after);
        let cut = match chars.at(end) {
            None => true,
            Some(c) => c.is_whitespace() || chars.eat_any(end, &["曲", "組", "で", "の", "ユニット"]).is_some(),
        };
        let end = chars.eat(end, "組").unwrap_or(end);
        return (cut && (1..=99).contains(&n)).then_some((Phrase::Singers(range), end));
    }
    None
}

/// 数を書かない言い方。
fn read_count_word(chars: &Chars, i: usize) -> Option<(Phrase, usize)> {
    for (word, n) in [("デュエット", 2), ("デュオ", 2), ("トリオ", 3), ("カルテット", 4)] {
        if let Some(end) = chars.eat(i, word) {
            return Some((Phrase::Singers(CountRange { min: Some(n), max: Some(n) }), end));
        }
    }
    let at = chars.eat_any(i, &["まだ一度も", "一度も", "まだ"]).unwrap_or(i);
    let never = [
        "未披露", "歌われていない", "歌われてない", "歌われたことがない", "歌われたことのない", "披露されていない",
        "披露されてない", "披露されたことがない", "披露されたことのない", "披露のない",
    ];
    let end = chars.eat_any(at, &never)?;
    Some((Phrase::Performed(CountRange { min: Some(0), max: Some(0) }), end))
}

/// 値の言い方の後ろに続く、条件の一部の語 (「しっとり**した**曲」「夏**っぽい**曲」)。
const TOPIC_TAILS: [&str; 13] = [
    "感のある", "っぽい", "らしい", "みたいな", "がテーマ", "をテーマにした", "した", "調", "系", "て", "ナンバー",
    "チューン", "サウンド",
];

/// 「〜の歌」「〜ソング」。曲名の語として残さない。
const TOPIC_SONGS: [&str; 5] = ["の歌", "な歌", "歌", "ソング", "の唄"];

/// 雰囲気・ジャンル・季節や題材の言い方 (「爽やか」「ロック」「夏の曲」)。
fn read_topic(chars: &Chars, i: usize) -> Option<(Phrase, usize)> {
    let (end, word, facet, value) = song_topics::topic_words()
        .filter_map(|(w, f, v)| chars.eat(i, w).map(|end| (end, w, f, v)))
        .max_by_key(|(end, _, _, _)| *end)?;
    let tail = chars.eat_any(end, &TOPIC_TAILS).unwrap_or(end);
    let tail = chars.eat_any(tail, &TOPIC_SONGS).unwrap_or(tail);
    // 漢字 1 文字は「春香」「夏葉」「恋のLesson初級編」に当たる。曲のことだと分かる続きがあり、
    // 前が別の漢字でないときだけ。
    let mut letters = word.chars();
    let single = letters.next().filter(|_| letters.next().is_none());
    if single.is_some() {
        let is_kanji = |c: char| ('\u{4E00}'..='\u{9FFF}').contains(&c);
        // 「冬のバラード」の「冬」。
        let next_topic = || {
            let at = chars.eat(end, "の")?;
            song_topics::topic_words().find_map(|(w, _, _)| chars.eat(at, w).filter(|e| *e > at + 1))
        };
        let about_songs = tail > end
            || chars.eat_any(end, &["の曲", "の楽曲", "曲", "楽曲"]).is_some()
            || next_topic().is_some();
        if !about_songs || i > 0 && chars.at(i - 1).is_some_and(is_kanji) {
            return None;
        }
    }
    Some((Phrase::Facet(SongFacetCondition::new(facet, value)), tail))
}

/// 文の `limit` (バイト位置) までから、条件になる言葉を拾う。
///
/// `is_name(a, b)` は、その言葉を含むもっと長い名前 (シリーズ・CD・曲名) がそこに書かれているか。
/// 真なら拾わない (「ミリオン アニメシリーズ」はシリーズの名前)。
pub(crate) fn find_phrases(
    snap: &Snapshot,
    text: &str,
    limit: usize,
    has_game: bool,
    game_at: &[(usize, usize)],
    is_name: &dyn Fn(usize, usize) -> bool,
) -> Vec<PhraseHit> {
    let chars = Chars::new(text);
    let mut taken: Vec<bool> =
        chars.items.iter().map(|x| game_at.iter().any(|(a, b)| *a <= x.2 && x.2 < *b)).collect();
    let mut out: Vec<PhraseHit> = Vec::new();
    let has_media = ["舞台", "朗読劇", "ミュージカル", "漫画", "マンガ", "コミック"].iter().any(|w| text.contains(w));
    let has_radio = text.contains("ラジオ");
    let elections = text.contains("総選挙") || text.contains("オーディション");
    // 「松田聖子のカバー」の原曲の歌手と、「デレステのアタポン」のイベントの種類は、行の値から拾う。
    let has_cover = text.contains("カバー") || text.contains("原曲");
    let mut from_rows: Vec<(&str, &str)> = snap
        .song_facets
        .iter()
        .filter_map(|r| match r.facet.as_str() {
            "original" if has_cover => Some(("original", r.value.as_str())),
            "game_event" if has_game => {
                let kind = r.value.split_once(' ')?.1.split('「').next()?.trim();
                (!kind.is_empty() && kind != "イベント曲").then_some(("game_event", kind))
            }
            _ => None,
        })
        .collect();
    from_rows.sort_unstable();
    from_rows.dedup();
    let mut i = 0;
    while i < chars.items.len() && chars.byte(i) < limit {
        if taken[i] {
            i += 1;
            continue;
        }
        let hit = read_bpm(&chars, i)
            .map(|(r, end)| (Phrase::Bpm(r), end))
            .or_else(|| read_number(&chars, i, elections))
            .or_else(|| read_count_word(&chars, i))
            .or_else(|| {
                from_rows
                    .iter()
                    .filter_map(|(f, v)| chars.eat(i, v).map(|end| (end, *f, *v)))
                    .max_by_key(|(end, _, _)| *end)
                    .map(|(end, facet, value)| (Phrase::Facet(SongFacetCondition::new(facet, value)), end))
            })
            // 「ミュージカル風」は「ミュージカル」(舞台の曲) より先に読む。
            .or_else(|| read_topic(&chars, i))
            .or_else(|| {
                PHRASES
                    .iter()
                    .filter_map(|(w, f, v)| chars.eat(i, w).map(|end| (end, *f, *v)))
                    .max_by_key(|(end, _, _)| *end)
                    .map(|(end, facet, value)| {
                        // 「朗読劇の主題歌」「ラジオのテーマソング」は、その項目の値を言っている。
                        let facet = match (facet, value) {
                            ("anime", "主題歌") if has_media => "media",
                            ("theme", _) if has_radio => "radio",
                            _ => facet,
                        };
                        (Phrase::Facet(SongFacetCondition::new(facet, value)), end)
                    })
            })
            .or_else(|| {
                let (end, value) = TYPE_PHRASES.iter().find_map(|(w, v)| chars.eat(i, w).map(|end| (end, *v)))?;
                let tail = chars.eat_any(end, &TYPE_TAILS);
                (has_game || tail.is_some()).then(|| {
                    let end = chars.eat_any(end, &["タイプ", "属性"]).unwrap_or(end);
                    (Phrase::Facet(SongFacetCondition::new("game_attr", value)), end)
                })
            })
            .or_else(|| {
                let (end, value) = EVENT_PHRASES.iter().find_map(|(w, v)| chars.eat(i, w).map(|end| (end, *v)))?;
                has_game.then(|| (Phrase::Facet(SongFacetCondition::new("game_event", value)), end))
            })
            .or_else(|| {
                let end = chars.eat(i, "イベント").filter(|_| has_game)?;
                Some((Phrase::Facet(SongFacetCondition::new("game_event", "")), end))
            });
        let Some((phrase, end)) = hit else {
            i += 1;
            continue;
        };
        let (a, b) = (chars.byte(i), chars.byte(end));
        // 「10周年ライブ」「クリスマスのライブ」はライブのこと。
        let live = matches!(&phrase, Phrase::Facet(c) if c.facet == "anniversary" || song_topics::is_topic(&c.facet))
            && chars.eat_any(chars.eat(end, "の").unwrap_or(end), &["ライブ", "live", "公演", "ツアー"]).is_some();
        if b > limit || live || !chars.whole_word(i, end, &taken) || !is_active(snap, &phrase) || is_name(a, b) {
            i += 1;
            continue;
        }
        taken[i..end].iter_mut().for_each(|t| *t = true);
        out.push(PhraseHit { start: a, end: b, phrase });
        i = end;
    }
    out
}

/// 当たる曲がある条件か (項目の行がまだ無い DB では拾わない)。
fn is_active(snap: &Snapshot, phrase: &Phrase) -> bool {
    match phrase {
        Phrase::Facet(c) if c.facet == GAME => {
            snap.song_facets.iter().any(|r| r.facet == GAME && is_game(&r.value, &c.value))
        }
        // タグや曲名で当てる値は、端末の DB に行が無くても当たる曲がある。
        Phrase::Facet(c) if song_topics::is_topic(&c.facet) => {
            c.facet == song_topics::SUBJECT
                || song_topics::has_tag(&c.facet, &c.value)
                || snap.song_facets.iter().any(|r| TopicProbe::row_matches(c, r))
        }
        Phrase::Facet(c) => {
            let probe = FacetProbe::new(std::slice::from_ref(c));
            snap.song_facets.iter().any(|r| probe.groups[0].accepts(r, &[]))
        }
        Phrase::Bpm(_) => snap.songs.iter().any(|s| s.bpm.is_some()),
        Phrase::Singers(_) | Phrase::Performed(_) | Phrase::Years(..) => true,
    }
}

/// 文の中のゲームの名前を、項目の条件にしてよいか。
///
/// ほかの条件がそのゲームの行に掛かる (「ミリシタ 周年曲」) か、収録曲を集めてあるゲームなら真。
/// 偽なら、今までどおり語かブランドで探す。
pub(crate) fn game_is_facet(snap: &Snapshot, game: &str, others: &[SongFacetCondition]) -> bool {
    let mut bound: Vec<SongFacetCondition> =
        others.iter().filter(|c| GAME_BOUND.contains(&c.facet.as_str())).cloned().collect();
    if !bound.is_empty() {
        bound.push(SongFacetCondition::new(GAME, game));
        return FacetProbe::new(&bound).any(snap);
    }
    COVERED_GAMES.contains(&game) && snap.song_facets.iter().any(|r| r.facet == GAME && is_game(&r.value, game))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn 数字と英字は語の切れ目で見る() {
        assert!(has_word("ミリシタ 1周年", "1周年"));
        assert!(!has_word("ミリシタ 11周年", "1周年"));
        assert!(has_word("ミリシタ 11周年", "周年"));
        assert!(has_word("デレアニ OP", "OP"));
        assert!(!has_word("POPLINKS", "OP"));
    }

    #[test]
    fn 札の文言は表示言語で出し_名前はデータのまま() {
        let chip = |facet: &str, value: &str| facet_chip(&SongFacetCondition::new(facet, value)).1;
        assert_eq!(chip("anniversary", "7周年"), "7周年");
        assert_eq!(range_label(&CountRange { min: Some(3), max: Some(3) }, RangeUnit::People), "3人");
        crate::domain::display_language::tests::in_korean(|| {
            assert_eq!(chip("anniversary", "周年"), "주년 기념곡");
            assert_eq!(chip("anniversary", "7周年"), "7주년");
            assert_eq!(chip("anime", "挿入歌"), "삽입곡");
            assert_eq!(chip("game", "ミリシタ"), "ミリシタ");
            assert_eq!(chip("mood", "爽やか"), "상쾌함");
            assert_eq!(chip("subject", "夏"), "여름");
            assert_eq!(range_label(&CountRange { min: Some(180), max: None }, RangeUnit::Plain), "180 이상");
        });
    }

    #[test]
    fn テンポの言い方を読む() {
        let read = |t: &str| read_bpm(&Chars::new(t), 0).map(|(r, end)| (r.min, r.max, end));
        assert_eq!(read("BPM180以上"), Some((Some(180), None, 8)));
        assert_eq!(read("bpm 150〜170 の"), Some((Some(150), Some(170), 11)));
        assert_eq!(read("ＢＰＭ１８０"), Some((Some(180), Some(180), 6)));
        assert_eq!(read("テンポ120台"), Some((Some(120), Some(129), 7)));
        assert_eq!(read("BPM200〜"), Some((Some(200), None, 7)));
        assert_eq!(read("180BPM"), Some((Some(180), Some(180), 6)));
        assert_eq!(read("BPMの高い曲"), None);
    }

    #[test]
    fn 数の言い方を読む() {
        let read = |t: &str| read_number(&Chars::new(t), 0, false).map(|(p, _)| p);
        assert_eq!(read("第3回"), None, "総選挙の話でなければ拾わない");
        let singers = |min, max| Some(Phrase::Singers(CountRange { min, max }));
        assert_eq!(read("3人曲"), singers(Some(3), Some(3)));
        assert_eq!(read("5人以上の曲"), singers(Some(5), None));
        assert_eq!(read("3人目"), None);
        assert_eq!(read("10回以上歌われた"), Some(Phrase::Performed(CountRange { min: Some(10), max: None })));
        assert_eq!(read("2回目"), None);
        assert_eq!(read("2020年以降"), Some(Phrase::Years(Some(2020), None)));
        assert_eq!(read("2010年代"), Some(Phrase::Years(Some(2010), Some(2019))));
        assert_eq!(read("2020年の曲"), None, "ちょうどの年は今までの読み方のまま");
    }
}
