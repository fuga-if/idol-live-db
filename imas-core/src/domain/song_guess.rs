//! 曲当て: 曲名で答えると、伏せた曲と合っている項目が点灯する推理ゲーム。
//!
//! 着想元は個人製作の「アイマス楽曲当てクイズ」(famiellie.github.io/imas-song-quiz)。
//! 製作者の了承を得て、遊び方だけを参考に**このアプリの曲データで作り直した**もの
//! (コード・データ・見た目は借りていない)。画面には着想元のクレジットを必ず出す。
//!
//! ## 出題する曲
//!
//! - カバー (`song_type = 'cover'`) と派生曲 (`parent_song_id` あり: リミックス・別 Ver.) は出さない。
//! - ブランドが無い曲・`other` の曲は出さない (アイマスの曲だけで遊ぶ)。
//! - 歌唱の手がかりが無い曲は出さない: 原唱者 (`role = 'original'`) が 1 人以上いるか全体曲。
//! - 答えられる曲 (候補に出る曲) も同じ条件。出題ブランドで絞るのは正解の側だけで、
//!   回答にはいつでも全ブランドの曲を使える。
//!
//! ## 比べる項目 (並び順もこの順)
//!
//! | 項目 | 一致 | 一部一致 | 不一致 |
//! |---|---|---|---|
//! | ブランド | 参加ブランドの集合が同じ | 重なりがある | 重なりなし |
//! | 歌唱 | 原唱者の集合が同じ | 重なりがある | 重なりなし |
//! | 初出年 | 同じ年 | — | 違う年 (正解が前か後かを添える) |
//! | 作曲 / 作詞 | 作家の集合が同じ | 重なりがある | 重なりなし |
//!
//! - 全体曲 (`song_type = 'all'`) の歌唱は人を並べず「〇〇 全体曲」1 つにまとめる。
//!   全体曲の原唱者は編成ごと入っていて (追加メンバー込み) 人数が多すぎ、人で比べても推理にならない。
//! - 作家は [`split_credits`] で人ごとに割り、[`canonical_credit_key`] で所属表記の揺れを寄せて比べる
//!   (`BNSI(椎名豪)` と `椎名豪` は同じ人)。
//! - 回答した曲の側に情報が無い項目は「情報なし」([`SongGuessVerdict::Unknown`]) で、一致にならない。
//!   正解の側に情報が無ければ重なりようがないので不一致。
//!
//! ## 点
//!
//! 正解できたら `MAX + 1 - 回答数` 点 (1 回目で当てれば 10 点、10 回目で 1 点)。回数無制限でも
//! 最低 1 点。当てられなければ 0 点。満点は 10 で、グレードの閾値はほかのクイズと同じ。

use std::collections::HashSet;

use crate::domain::name_translations::{display_name, NameKind};
use crate::domain::credit_names::{canonical_credit_key, split_credits};
use crate::domain::display_language::{tr, trf};
use crate::domain::prng::SplitMix64;
use crate::domain::quiz_generation::{accuracy_session_result, QuizSessionResult};
use crate::domain::snapshot::{is_mixed_brand, Snapshot};
use crate::domain::text_search_index::{FoldedNeedle, MatchTier};

/// 1 ゲームで答えられる回数 (無制限モード以外)。0 曲目 (自動で出す 1 曲) は数えない。
pub const SONG_GUESS_MAX_GUESSES: u32 = 10;
/// 真剣モードの 1 回の持ち時間 (秒)。
pub const SONG_GUESS_TIME_LIMIT_SECS: u32 = 30;
/// 候補に出す曲数の上限。
const CANDIDATE_LIMIT: usize = 20;
/// 出題に要る最低曲数 (正解 + 0 曲目)。
const MIN_POOL: usize = 2;
/// 全体曲の歌唱の札の後ろに付ける語。
const ALL_SONG_SUFFIX: &str = " 全体曲";
/// 情報が無い項目に出す語。
const UNKNOWN_LABEL: &str = "情報なし";

/// 遊び方。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum SongGuessMode {
    /// 10 回まで。
    Standard,
    /// 回数の上限なし (初心者向け)。
    Unlimited,
    /// 10 回まで、1 回 30 秒。時間切れは適当な曲を答えたことになる。
    Timed,
}

impl SongGuessMode {
    /// 答えられる回数 (`None` = 無制限)。
    pub fn max_guesses(self) -> Option<u32> {
        match self {
            Self::Standard | Self::Timed => Some(SONG_GUESS_MAX_GUESSES),
            Self::Unlimited => None,
        }
    }

    /// 1 回の持ち時間 (`None` = 無制限)。
    pub fn time_limit_secs(self) -> Option<u32> {
        match self {
            Self::Timed => Some(SONG_GUESS_TIME_LIMIT_SECS),
            Self::Standard | Self::Unlimited => None,
        }
    }
}

/// 比べる項目。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum SongGuessClueKind {
    Brand,
    Singers,
    Year,
    Composer,
    Lyricist,
}

/// 項目ごとの判定。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum SongGuessVerdict {
    /// 正解と同じ。
    Match,
    /// 一部が重なる (ブランド・歌唱・作曲・作詞)。
    Partial,
    /// 重なりなし。
    Miss,
    /// 回答した曲にこの項目の情報が無い (一致にはならない)。
    Unknown,
}

/// 初出年が外れたとき、正解がどちらにあるか。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum SongGuessDirection {
    /// 正解はもっと後の年。
    Later,
    /// 正解はもっと前の年。
    Earlier,
}

/// 項目に並べる 1 つ (人・ブランド・年)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct SongGuessToken {
    pub label: String,
    /// 正解の曲にも入っているか (一部一致のとき、重なった名前に印を付ける)。
    pub is_shared: bool,
}

/// 1 項目の判定結果。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct SongGuessClue {
    pub kind: SongGuessClueKind,
    pub verdict: SongGuessVerdict,
    /// 回答した曲の値 (情報が無ければ「情報なし」1 つ)。
    pub tokens: Vec<SongGuessToken>,
    /// 初出年が外れたときだけ。
    pub direction: Option<SongGuessDirection>,
    /// 盤面の 1 マスに収める短い値 (「春日未来 他2」「2017」「—」)。一部一致なら重なった名前を先に出す。
    pub summary: String,
}

impl SongGuessClue {
    fn new(kind: SongGuessClueKind, verdict: SongGuessVerdict, tokens: Vec<SongGuessToken>, direction: Option<SongGuessDirection>) -> Self {
        let summary = clue_summary(kind, verdict, &tokens);
        Self { kind, verdict, tokens, direction, summary }
    }
}

/// 初出年の札 (「2017年」) の数字だけ。札の「年」は表示する言語で変わる。
fn year_digits(label: &str) -> &str {
    label.trim_end_matches(|c: char| !c.is_ascii_digit())
}

/// 盤面の 1 マスの値。
fn clue_summary(kind: SongGuessClueKind, verdict: SongGuessVerdict, tokens: &[SongGuessToken]) -> String {
    if verdict == SongGuessVerdict::Unknown || tokens.is_empty() {
        return "—".to_string();
    }
    if kind == SongGuessClueKind::Year {
        return year_digits(&tokens[0].label).to_string();
    }
    let lead = tokens.iter().find(|t| t.is_shared).unwrap_or(&tokens[0]);
    match tokens.len() {
        1 => lead.label.clone(),
        n => trf("{name} 他{n}", &[("name", &lead.label), ("n", &(n - 1))]),
    }
}

/// 回答 1 回ぶん (0 曲目も同じ形)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct SongGuessRow {
    pub song_id: String,
    pub title: String,
    pub artwork_url: Option<String>,
    pub is_correct: bool,
    pub clues: Vec<SongGuessClue>,
}

/// 1 ゲームの始まり。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct SongGuessGame {
    pub answer_song_id: String,
    pub answer_title: String,
    pub answer_artwork_url: Option<String>,
    /// 結果画面で曲名の下に添える「765AS · 如月千早 · 2005年」。
    pub answer_detail: String,
    /// 結果画面の試聴 (Apple Music の公式プレビュー)。
    pub answer_preview_url: Option<String>,
    pub answer_apple_music_id: Option<String>,
    /// 0 曲目 (正解ではない曲を 1 つ、最初から判定して見せる)。
    pub opening: SongGuessRow,
}

/// 回答欄の候補 1 曲。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct SongGuessCandidate {
    pub song_id: String,
    pub title: String,
    /// 「ミリオン · 春日未来」のような補足 (同名曲を見分ける)。
    pub detail: String,
    pub artwork_url: Option<String>,
}

/// 出題設定画面の候補数。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct SongGuessPoolEstimate {
    pub song_count: u32,
    pub is_sufficient: bool,
}

// ---------------------------------------------------------------------------
// 曲の比べる値
// ---------------------------------------------------------------------------

/// 比べるための値 (key) と見せる名前 (label) の組。
#[derive(Clone, Debug, PartialEq, Eq)]
pub(crate) struct Keyed {
    pub key: String,
    pub label: String,
}

#[cfg(test)]
impl Keyed {
    fn same(text: impl Into<String>) -> Self {
        let text = text.into();
        Self { key: text.clone(), label: text }
    }
}

/// 1 曲の比べる値。
#[derive(Clone, Debug, PartialEq, Eq, Default)]
pub(crate) struct SongFacts {
    pub brands: Vec<Keyed>,
    pub singers: Vec<Keyed>,
    pub year: Option<u32>,
    pub composers: Vec<Keyed>,
    pub lyricists: Vec<Keyed>,
}

/// 作家欄を人ごとに割り、同じ人を 1 つにまとめる。
fn credit_people(raw: Option<&str>) -> Vec<Keyed> {
    let mut seen = HashSet::new();
    split_credits(raw.unwrap_or_default())
        .into_iter()
        .filter_map(|name| {
            let key = canonical_credit_key(&name);
            (!key.is_empty() && seen.insert(key.clone())).then(|| Keyed { label: display_name(NameKind::Creator, &key), key })
        })
        .collect()
}

fn brand_label(snap: &Snapshot, brand_id: &str) -> String {
    snap.brands
        .iter()
        .find(|b| b.id == brand_id)
        .map(|b| b.short_name.clone())
        .unwrap_or_else(|| brand_id.to_string())
}

fn song_facts(snap: &Snapshot, song: u32) -> SongFacts {
    let s = &snap.songs[song as usize];
    let brand_ids: Vec<&str> = {
        let mut seen = HashSet::new();
        s.brand_ids().filter(|b| seen.insert(*b)).collect()
    };
    let brands = brand_ids
        .iter()
        .map(|b| Keyed { key: (*b).to_string(), label: brand_label(snap, b) })
        .collect::<Vec<_>>();
    let singers = if is_all_song(s) {
        brands
            .iter()
            .map(|b| Keyed { key: format!("all:{}", b.key), label: format!("{}{}", b.label, tr(ALL_SONG_SUFFIX)) })
            .collect()
    } else {
        snap.song_artists(&s.id, Some("original"))
            .into_iter()
            .map(|idol| Keyed { key: idol.id.clone(), label: idol.name.clone() })
            .collect()
    };
    SongFacts {
        brands,
        singers,
        year: s.release_date.as_deref().and_then(release_year),
        composers: credit_people(s.composer.as_deref()),
        lyricists: credit_people(s.lyricist.as_deref()),
    }
}

fn release_year(date: &str) -> Option<u32> {
    date.get(..4).and_then(|y| y.parse().ok())
}

fn is_all_song(s: &crate::domain::snapshot::Song) -> bool {
    s.song_type.as_deref() == Some("all")
}

// ---------------------------------------------------------------------------
// 判定 (純粋関数)
// ---------------------------------------------------------------------------

fn unknown_tokens() -> Vec<SongGuessToken> {
    vec![SongGuessToken { label: tr(UNKNOWN_LABEL).to_string(), is_shared: false }]
}

/// 集合どうしを比べる (ブランド・歌唱・作曲・作詞)。
pub(crate) fn compare_sets(kind: SongGuessClueKind, guess: &[Keyed], answer: &[Keyed]) -> SongGuessClue {
    if guess.is_empty() {
        return SongGuessClue::new(kind, SongGuessVerdict::Unknown, unknown_tokens(), None);
    }
    let answer_keys: HashSet<&str> = answer.iter().map(|k| k.key.as_str()).collect();
    let guess_keys: HashSet<&str> = guess.iter().map(|k| k.key.as_str()).collect();
    let tokens: Vec<SongGuessToken> = guess
        .iter()
        .map(|k| SongGuessToken { label: k.label.clone(), is_shared: answer_keys.contains(k.key.as_str()) })
        .collect();
    let verdict = if guess_keys == answer_keys {
        SongGuessVerdict::Match
    } else if tokens.iter().any(|t| t.is_shared) {
        SongGuessVerdict::Partial
    } else {
        SongGuessVerdict::Miss
    };
    SongGuessClue::new(kind, verdict, tokens, None)
}

/// 初出年を比べる。
pub(crate) fn compare_year(guess: Option<u32>, answer: Option<u32>) -> SongGuessClue {
    let kind = SongGuessClueKind::Year;
    let Some(g) = guess else {
        return SongGuessClue::new(kind, SongGuessVerdict::Unknown, unknown_tokens(), None);
    };
    let (verdict, direction) = match answer {
        Some(a) if a == g => (SongGuessVerdict::Match, None),
        Some(a) if a > g => (SongGuessVerdict::Miss, Some(SongGuessDirection::Later)),
        Some(_) => (SongGuessVerdict::Miss, Some(SongGuessDirection::Earlier)),
        None => (SongGuessVerdict::Miss, None),
    };
    SongGuessClue::new(
        kind,
        verdict,
        vec![SongGuessToken { label: trf("{y}年", &[("y", &g)]), is_shared: verdict == SongGuessVerdict::Match }],
        direction,
    )
}

/// 回答した曲の値を正解と比べる (項目の並びは表示順)。
pub(crate) fn judge_facts(guess: &SongFacts, answer: &SongFacts) -> Vec<SongGuessClue> {
    vec![
        compare_sets(SongGuessClueKind::Brand, &guess.brands, &answer.brands),
        compare_sets(SongGuessClueKind::Singers, &guess.singers, &answer.singers),
        compare_year(guess.year, answer.year),
        compare_sets(SongGuessClueKind::Composer, &guess.composers, &answer.composers),
        compare_sets(SongGuessClueKind::Lyricist, &guess.lyricists, &answer.lyricists),
    ]
}

/// 当てたときの点。外したら 0。
pub fn song_guess_points(solved: bool, guesses_used: u32) -> u32 {
    if !solved {
        return 0;
    }
    (SONG_GUESS_MAX_GUESSES + 1).saturating_sub(guesses_used).max(1)
}

/// 1 ゲームの結果 (ほかのクイズと同じ形。1 問 10 点満点のクイズとして記録する)。
pub fn song_guess_result(solved: bool, guesses_used: u32) -> QuizSessionResult {
    accuracy_session_result(song_guess_points(solved, guesses_used), SONG_GUESS_MAX_GUESSES, u32::from(solved), 1)
}

/// 残りの回数で終わりか (当てた / 回数を使い切った)。
pub fn song_guess_is_over(mode: SongGuessMode, solved: bool, guesses_used: u32) -> bool {
    solved || mode.max_guesses().is_some_and(|max| guesses_used >= max)
}

/// シェア用の 1 行 (項目ごとに 1 マス)。
fn share_cells(row: &SongGuessRow) -> String {
    row.clues
        .iter()
        .map(|c| match c.verdict {
            SongGuessVerdict::Match => '🟩',
            SongGuessVerdict::Partial => '🟨',
            SongGuessVerdict::Miss | SongGuessVerdict::Unknown => '⬜',
        })
        .collect()
}

/// シェア文 (正解の曲名は出さない。これから遊ぶ人のネタばれにしない)。
pub fn song_guess_share_text(mode: SongGuessMode, rows: &[SongGuessRow], solved: bool) -> String {
    let used = rows.len() as u32;
    let score = match (solved, mode.max_guesses()) {
        (true, Some(max)) => format!("{used}/{max}"),
        (true, None) => format!("{used}回"),
        (false, Some(max)) => format!("X/{max}"),
        (false, None) => "降参".to_string(),
    };
    let mut lines = vec![format!("曲当て {score}")];
    lines.extend(rows.iter().map(share_cells));
    lines.join("\n")
}

// ---------------------------------------------------------------------------
// スナップショット上の操作
// ---------------------------------------------------------------------------

/// 遊べる曲か (正解にも回答にも使える)。モジュールコメントの「出題する曲」。
fn is_playable(snap: &Snapshot, song: u32) -> bool {
    let s = &snap.songs[song as usize];
    if s.parent_song_id.is_some() || s.song_type.as_deref() == Some("cover") {
        return false;
    }
    match s.brand_id.as_deref() {
        None | Some("") => return false,
        Some(b) if is_mixed_brand(b) => return false,
        Some(_) => {}
    }
    is_all_song(s) || snap.artists_by_song[song as usize].iter().any(|l| l.role == "original")
}

/// 正解に選べる曲 (出題ブランドで絞る。空 = 全ブランド)。
fn answer_pool(snap: &Snapshot, brand_ids: &[String]) -> Vec<u32> {
    let wanted: HashSet<&str> = brand_ids.iter().map(String::as_str).collect();
    (0..snap.songs.len() as u32)
        .filter(|&i| is_playable(snap, i))
        .filter(|&i| wanted.is_empty() || snap.songs[i as usize].brand_ids().any(|b| wanted.contains(b)))
        .collect()
}

pub fn pool_estimate(snap: &Snapshot, brand_ids: &[String]) -> SongGuessPoolEstimate {
    let n = answer_pool(snap, brand_ids).len();
    SongGuessPoolEstimate { song_count: n as u32, is_sufficient: n >= MIN_POOL }
}

fn row(snap: &Snapshot, guess: u32, answer: u32) -> SongGuessRow {
    let s = &snap.songs[guess as usize];
    SongGuessRow {
        song_id: s.id.clone(),
        title: s.title.clone(),
        artwork_url: s.artwork_url.clone().filter(|u| !u.is_empty()),
        is_correct: guess == answer,
        clues: judge_facts(&song_facts(snap, guess), &song_facts(snap, answer)),
    }
}

/// 1 ゲームを始める (正解と 0 曲目を選ぶ)。候補が足りなければ `None`。
pub fn start(snap: &Snapshot, brand_ids: &[String], rng: &mut SplitMix64) -> Option<SongGuessGame> {
    let pool = answer_pool(snap, brand_ids);
    if pool.len() < MIN_POOL {
        return None;
    }
    let answer = pool[rng.next_below(pool.len() as u64) as usize];
    let others: Vec<u32> = pool.iter().copied().filter(|&i| i != answer).collect();
    let opening = others[rng.next_below(others.len() as u64) as usize];
    let a = &snap.songs[answer as usize];
    Some(SongGuessGame {
        answer_song_id: a.id.clone(),
        answer_title: a.title.clone(),
        answer_artwork_url: a.artwork_url.clone().filter(|u| !u.is_empty()),
        answer_detail: answer_detail(snap, answer),
        answer_preview_url: a.preview_url.clone().filter(|u| !u.is_empty()),
        answer_apple_music_id: a.apple_music_id.clone().filter(|u| !u.is_empty()),
        opening: row(snap, opening, answer),
    })
}

/// 判定のうち、見比べに使う部分 (判定・方向・重なった名前)。表示用の値は比べない。
fn clue_signature(clues: &[SongGuessClue]) -> Vec<(SongGuessVerdict, Option<SongGuessDirection>, Vec<bool>)> {
    clues.iter().map(|c| (c.verdict, c.direction, c.tokens.iter().map(|t| t.is_shared).collect())).collect()
}

/// まだ答えの候補として残っている曲の数。
///
/// 出題ブランドの範囲で正解になりうる曲のうち、もし答えだったら**これまでの全回答
/// (0 曲目を含む) がいま見えているのと同じ判定になる**曲を数える。もう答えた曲は外す
/// (当たっていれば終わっているので)。正解の曲は必ず残るので、1 以上になる。
pub fn remaining_count(snap: &Snapshot, brand_ids: &[String], answer_song_id: &str, guessed_song_ids: &[String]) -> u32 {
    let Some(&answer) = snap.song_index_by_id.get(answer_song_id) else { return 0 };
    let guessed: Vec<u32> = guessed_song_ids.iter().filter_map(|id| snap.song_index_by_id.get(id).copied()).collect();
    let guessed_facts: Vec<SongFacts> = guessed.iter().map(|&g| song_facts(snap, g)).collect();
    let answer_facts = song_facts(snap, answer);
    let seen: Vec<_> = guessed_facts.iter().map(|g| clue_signature(&judge_facts(g, &answer_facts))).collect();
    let mut count = 0;
    for c in answer_pool(snap, brand_ids) {
        if c != answer && guessed.contains(&c) {
            continue;
        }
        let facts = song_facts(snap, c);
        if guessed_facts.iter().zip(&seen).all(|(g, want)| clue_signature(&judge_facts(g, &facts)) == *want) {
            count += 1;
        }
    }
    count
}

/// 回答した曲を判定する。どちらかの id が知らない曲・遊べない曲なら `None`。
pub fn judge(snap: &Snapshot, answer_song_id: &str, guess_song_id: &str) -> Option<SongGuessRow> {
    let answer = *snap.song_index_by_id.get(answer_song_id)?;
    let guess = *snap.song_index_by_id.get(guess_song_id)?;
    is_playable(snap, guess).then(|| row(snap, guess, answer))
}

fn candidate(snap: &Snapshot, song: u32) -> SongGuessCandidate {
    let s = &snap.songs[song as usize];
    let facts = song_facts(snap, song);
    let brand = facts.brands.first().map(|b| b.label.clone()).unwrap_or_default();
    let singers: Vec<&str> = facts.singers.iter().map(|k| k.label.as_str()).collect();
    let singer = if singers.len() > 3 {
        trf("{names} ほか{n}人", &[("names", &singers[..2].join(tr("・"))), ("n", &(singers.len() - 2))])
    } else {
        singers.join(tr("・"))
    };
    SongGuessCandidate {
        song_id: s.id.clone(),
        title: s.title.clone(),
        detail: [brand, singer].into_iter().filter(|t| !t.is_empty()).collect::<Vec<_>>().join(" · "),
        artwork_url: s.artwork_url.clone().filter(|u| !u.is_empty()),
    }
}

/// 結果画面の説明行 (候補と同じ「ブランド · 歌唱」に初出年を足す)。
fn answer_detail(snap: &Snapshot, song: u32) -> String {
    let base = candidate(snap, song).detail;
    match song_facts(snap, song).year {
        Some(y) if base.is_empty() => trf("{y}年", &[("y", &y)]),
        Some(y) => trf("{detail} · {y}年", &[("detail", &base), ("y", &y)]),
        None => base,
    }
}

/// 回答欄に打った文字に合う曲 (曲名・読みの部分一致。当たり方の強い順、同じ強さは読み順)。
/// もう答えた曲 (`exclude_song_ids`) は出さない。空の入力は何も返さない。
pub fn candidates(snap: &Snapshot, query: &str, exclude_song_ids: &[String]) -> Vec<SongGuessCandidate> {
    let needle = FoldedNeedle::new(query.trim());
    if needle.is_empty() {
        return vec![];
    }
    let exclude: HashSet<&str> = exclude_song_ids.iter().map(String::as_str).collect();
    let mut hits: Vec<(MatchTier, &str, u32)> = (0..snap.songs.len() as u32)
        .filter(|&i| snap.song_search[i as usize].matches(needle.as_bytes()))
        .filter(|&i| !exclude.contains(snap.songs[i as usize].id.as_str()))
        .filter(|&i| is_playable(snap, i))
        .map(|i| {
            let s = &snap.songs[i as usize];
            let original = snap.original_names.get(NameKind::Song, &s.id);
            (needle.tier(&[Some(s.title.as_str()), s.title_kana.as_deref(), original]), s.reading(), i)
        })
        .collect();
    hits.sort_unstable();
    hits.into_iter().take(CANDIDATE_LIMIT).map(|(_, _, i)| candidate(snap, i)).collect()
}

/// 時間切れのときに答えたことにする曲 (正解ともう答えた曲は選ばない)。
pub fn timeout_pick(
    snap: &Snapshot,
    answer_song_id: &str,
    exclude_song_ids: &[String],
    rng: &mut SplitMix64,
) -> Option<String> {
    let exclude: HashSet<&str> =
        exclude_song_ids.iter().map(String::as_str).chain(std::iter::once(answer_song_id)).collect();
    let pool: Vec<u32> = (0..snap.songs.len() as u32)
        .filter(|&i| is_playable(snap, i) && !exclude.contains(snap.songs[i as usize].id.as_str()))
        .collect();
    if pool.is_empty() {
        return None;
    }
    Some(snap.songs[pool[rng.next_below(pool.len() as u64) as usize] as usize].id.clone())
}

// ---------------------------------------------------------------------------
// 推理メモ (これまでの回答から分かったこと)
// ---------------------------------------------------------------------------

/// 推理メモ 1 項目の分かり具合。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum SongGuessNoteState {
    /// まだ何も分からない。
    Unknown,
    /// 絞れている (含む名前がある / 違うものが分かった / 年の幅)。
    Narrowed,
    /// 確定 (その項目が一致した回答がある)。
    Confirmed,
}

/// 推理メモの 1 行。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct SongGuessNote {
    pub kind: SongGuessClueKind,
    pub state: SongGuessNoteState,
    /// 「ミリオン」「春日未来を含む」「2015〜2018年」「3人は違う」「？」。
    pub value: String,
}

/// 名前を重ねずに足す。
fn push_unique(list: &mut Vec<String>, label: &str) {
    if !list.iter().any(|l| l == label) {
        list.push(label.to_string());
    }
}

fn set_note(kind: SongGuessClueKind, clues: &[&SongGuessClue]) -> SongGuessNote {
    if let Some(hit) = clues.iter().find(|c| c.verdict == SongGuessVerdict::Match) {
        let names: Vec<&str> = hit.tokens.iter().map(|t| t.label.as_str()).collect();
        return SongGuessNote { kind, state: SongGuessNoteState::Confirmed, value: names.join(tr("、")) };
    }
    let mut includes = Vec::new();
    let mut excludes = Vec::new();
    for c in clues {
        match c.verdict {
            SongGuessVerdict::Partial => c.tokens.iter().for_each(|t| {
                if t.is_shared { push_unique(&mut includes, &t.label) } else { push_unique(&mut excludes, &t.label) }
            }),
            SongGuessVerdict::Miss => c.tokens.iter().for_each(|t| push_unique(&mut excludes, &t.label)),
            SongGuessVerdict::Match | SongGuessVerdict::Unknown => {}
        }
    }
    let (state, value) = if !includes.is_empty() {
        (SongGuessNoteState::Narrowed, trf("{names}を含む", &[("names", &includes.join(tr("、")))]))
    } else if excludes.is_empty() {
        (SongGuessNoteState::Unknown, "？".to_string())
    } else if kind == SongGuessClueKind::Brand {
        (SongGuessNoteState::Narrowed, trf("{names}ではない", &[("names", &excludes.join(tr("・")))]))
    } else {
        (SongGuessNoteState::Narrowed, trf("{n}人は違う", &[("n", &excludes.len())]))
    };
    SongGuessNote { kind, state, value }
}

fn year_note(clues: &[&SongGuessClue]) -> SongGuessNote {
    let kind = SongGuessClueKind::Year;
    let year_of = |c: &SongGuessClue| c.tokens.first().and_then(|t| year_digits(&t.label).parse::<u32>().ok());
    if let Some(y) = clues.iter().find(|c| c.verdict == SongGuessVerdict::Match).and_then(|c| year_of(c)) {
        return SongGuessNote { kind, state: SongGuessNoteState::Confirmed, value: trf("{y}年", &[("y", &y)]) };
    }
    let (mut lo, mut hi): (Option<u32>, Option<u32>) = (None, None);
    for c in clues {
        let Some(y) = year_of(c) else { continue };
        match c.direction {
            Some(SongGuessDirection::Later) => lo = Some(lo.map_or(y + 1, |l| l.max(y + 1))),
            Some(SongGuessDirection::Earlier) => hi = Some(hi.map_or(y.saturating_sub(1), |h| h.min(y.saturating_sub(1)))),
            None => {}
        }
    }
    let value = match (lo, hi) {
        (Some(l), Some(h)) if l == h => return SongGuessNote { kind, state: SongGuessNoteState::Confirmed, value: trf("{y}年", &[("y", &l)]) },
        (Some(l), Some(h)) => trf("{from}〜{to}年", &[("from", &l), ("to", &h)]),
        (Some(l), None) => trf("{y}年以降", &[("y", &l)]),
        (None, Some(h)) => trf("{y}年以前", &[("y", &h)]),
        (None, None) => return SongGuessNote { kind, state: SongGuessNoteState::Unknown, value: "？".to_string() },
    };
    SongGuessNote { kind, state: SongGuessNoteState::Narrowed, value }
}

/// これまでの回答 (0 曲目を含む) から、答えの曲について分かったことを項目ごとにまとめる。
/// 並びは回答の項目と同じ。回答を見比べて自分で絞る手間を消すためのもの。
pub fn song_guess_notes(rows: &[SongGuessRow]) -> Vec<SongGuessNote> {
    let kinds = [
        SongGuessClueKind::Brand,
        SongGuessClueKind::Singers,
        SongGuessClueKind::Year,
        SongGuessClueKind::Composer,
        SongGuessClueKind::Lyricist,
    ];
    kinds
        .into_iter()
        .map(|kind| {
            let clues: Vec<&SongGuessClue> = rows.iter().flat_map(|r| r.clues.iter()).filter(|c| c.kind == kind).collect();
            if kind == SongGuessClueKind::Year { year_note(&clues) } else { set_note(kind, &clues) }
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::test_support::bundle_snapshot;

    fn tok(label: &str, shared: bool) -> SongGuessToken {
        SongGuessToken { label: label.into(), is_shared: shared }
    }

    fn row_with(clues: Vec<SongGuessClue>) -> SongGuessRow {
        SongGuessRow { song_id: "x".into(), title: "x".into(), artwork_url: None, is_correct: false, clues }
    }

    fn clue(kind: SongGuessClueKind, verdict: SongGuessVerdict, tokens: Vec<SongGuessToken>, direction: Option<SongGuessDirection>) -> SongGuessClue {
        SongGuessClue::new(kind, verdict, tokens, direction)
    }

    #[test]
    fn notes_gather_what_is_known() {
        use SongGuessClueKind::*;
        use SongGuessVerdict::*;
        let rows = vec![
            row_with(vec![
                clue(Brand, Miss, vec![tok("765AS", false)], None),
                clue(Singers, Partial, vec![tok("春日未来", true), tok("伊吹翼", false)], None),
                clue(Year, Miss, vec![tok("2014年", false)], Some(SongGuessDirection::Later)),
                clue(Composer, Miss, vec![tok("椎名豪", false), tok("佐藤貴文", false)], None),
            ]),
            row_with(vec![
                clue(Brand, Match, vec![tok("ミリオン", true)], None),
                clue(Year, Miss, vec![tok("2019年", false)], Some(SongGuessDirection::Earlier)),
                clue(Composer, Unknown, vec![tok("情報なし", false)], None),
            ]),
        ];
        let notes = song_guess_notes(&rows);
        let v: Vec<(SongGuessNoteState, &str)> = notes.iter().map(|n| (n.state, n.value.as_str())).collect();
        assert_eq!(v, vec![
            (SongGuessNoteState::Confirmed, "ミリオン"),
            (SongGuessNoteState::Narrowed, "春日未来を含む"),
            (SongGuessNoteState::Narrowed, "2015〜2018年"),
            (SongGuessNoteState::Narrowed, "2人は違う"),
            (SongGuessNoteState::Unknown, "？"),
        ]);
    }

    /// 年の札は表示言語で変わるが、メモが札から読み戻す年は変わらない。
    #[test]
    fn year_note_reads_the_korean_label() {
        crate::domain::display_language::tests::in_korean(|| {
            let rows = vec![row_with(vec![compare_year(Some(2016), Some(2018)), compare_year(Some(2020), Some(2018))])];
            assert_eq!(rows[0].clues[0].tokens[0].label, "2016년");
            assert_eq!(rows[0].clues[0].summary, "2016");
            assert_eq!(song_guess_notes(&rows)[2].value, "2017~2019년");
        });
    }

    #[test]
    fn notes_year_bounds_meet() {
        let rows = vec![row_with(vec![
            clue(SongGuessClueKind::Year, SongGuessVerdict::Miss, vec![tok("2016年", false)], Some(SongGuessDirection::Later)),
            clue(SongGuessClueKind::Year, SongGuessVerdict::Miss, vec![tok("2018年", false)], Some(SongGuessDirection::Earlier)),
        ])];
        let year = &song_guess_notes(&rows)[2];
        assert_eq!((year.state, year.value.as_str()), (SongGuessNoteState::Confirmed, "2017年"));
        let brand = &song_guess_notes(&[row_with(vec![clue(SongGuessClueKind::Brand, SongGuessVerdict::Miss, vec![tok("765AS", false)], None)])])[0];
        assert_eq!(brand.value, "765ASではない");
    }

    fn keyed(items: &[&str]) -> Vec<Keyed> {
        items.iter().map(|s| Keyed::same(*s)).collect()
    }

    #[test]
    fn sets_match_partial_miss_unknown() {
        let a = keyed(&["春日未来", "最上静香"]);
        assert_eq!(compare_sets(SongGuessClueKind::Singers, &keyed(&["最上静香", "春日未来"]), &a).verdict, SongGuessVerdict::Match);
        let partial = compare_sets(SongGuessClueKind::Singers, &keyed(&["春日未来", "伊吹翼"]), &a);
        assert_eq!(partial.verdict, SongGuessVerdict::Partial);
        assert_eq!(partial.tokens.iter().map(|t| t.is_shared).collect::<Vec<_>>(), vec![true, false]);
        assert_eq!(partial.summary, "春日未来 他1");
        // 重なった名前を先に見せる。
        assert_eq!(compare_sets(SongGuessClueKind::Singers, &keyed(&["伊吹翼", "最上静香"]), &a).summary, "最上静香 他1");
        // 正解の一部だけを答えても一致ではない。
        assert_eq!(compare_sets(SongGuessClueKind::Singers, &keyed(&["春日未来"]), &a).verdict, SongGuessVerdict::Partial);
        assert_eq!(compare_sets(SongGuessClueKind::Singers, &keyed(&["伊吹翼"]), &a).verdict, SongGuessVerdict::Miss);
        let unknown = compare_sets(SongGuessClueKind::Composer, &[], &a);
        assert_eq!(unknown.verdict, SongGuessVerdict::Unknown);
        assert_eq!(unknown.tokens[0].label, "情報なし");
        // 正解の側に情報が無ければ重なりようがない。
        assert_eq!(compare_sets(SongGuessClueKind::Composer, &a, &[]).verdict, SongGuessVerdict::Miss);
    }

    #[test]
    fn year_points_to_the_answer() {
        let later = compare_year(Some(2015), Some(2017));
        assert_eq!((later.verdict, later.direction), (SongGuessVerdict::Miss, Some(SongGuessDirection::Later)));
        let earlier = compare_year(Some(2020), Some(2017));
        assert_eq!(earlier.direction, Some(SongGuessDirection::Earlier));
        assert_eq!(compare_year(Some(2017), Some(2017)).verdict, SongGuessVerdict::Match);
        assert_eq!(compare_year(None, Some(2017)).verdict, SongGuessVerdict::Unknown);
        assert_eq!(compare_year(Some(2017), Some(2017)).tokens[0].label, "2017年");
        assert_eq!(compare_year(Some(2017), Some(2017)).summary, "2017");
        assert_eq!(compare_year(None, Some(2017)).summary, "—");
    }

    #[test]
    fn credits_compare_people_not_spellings() {
        let a = credit_people(Some("BNSI(椎名豪)"));
        let b = credit_people(Some("椎名豪、森由里子"));
        let clue = compare_sets(SongGuessClueKind::Composer, &b, &a);
        assert_eq!(clue.verdict, SongGuessVerdict::Partial);
        assert_eq!(clue.tokens[0], SongGuessToken { label: "椎名豪".into(), is_shared: true });
        assert!(credit_people(Some("-")).is_empty());
        assert!(credit_people(None).is_empty());
    }

    #[test]
    fn points_and_end() {
        assert_eq!(song_guess_points(true, 1), 10);
        assert_eq!(song_guess_points(true, 10), 1);
        assert_eq!(song_guess_points(true, 25), 1);
        assert_eq!(song_guess_points(false, 3), 0);
        let r = song_guess_result(true, 1);
        assert_eq!((r.points, r.out_of, r.correct, r.questions), (10, 10, 1, 1));
        assert!(song_guess_is_over(SongGuessMode::Standard, false, 10));
        assert!(!song_guess_is_over(SongGuessMode::Unlimited, false, 50));
        assert!(song_guess_is_over(SongGuessMode::Unlimited, true, 50));
        assert_eq!(SongGuessMode::Timed.time_limit_secs(), Some(30));
    }

    #[test]
    fn share_text_hides_the_title() {
        let clue = |v| SongGuessClue::new(SongGuessClueKind::Brand, v, vec![], None);
        let r = SongGuessRow {
            song_id: "x".into(),
            title: "ひみつの曲".into(),
            artwork_url: None,
            is_correct: false,
            clues: vec![clue(SongGuessVerdict::Match), clue(SongGuessVerdict::Partial), clue(SongGuessVerdict::Unknown)],
        };
        let text = song_guess_share_text(SongGuessMode::Standard, &[r.clone(), r], true);
        assert_eq!(text, "曲当て 2/10\n🟩🟨⬜\n🟩🟨⬜");
        assert!(!text.contains("ひみつの曲"));
        assert_eq!(song_guess_share_text(SongGuessMode::Unlimited, &[], false), "曲当て 降参");
    }

    #[test]
    fn bundle_pool_excludes_covers_variants_and_other() {
        let snap = bundle_snapshot();
        let pool = answer_pool(snap, &[]);
        assert!(pool.len() > 1000, "遊べる曲が少なすぎる: {}", pool.len());
        for &i in &pool {
            let s = &snap.songs[i as usize];
            assert!(s.parent_song_id.is_none() && s.song_type.as_deref() != Some("cover"));
            assert_ne!(s.brand_id.as_deref(), Some("other"));
        }
        let ml = answer_pool(snap, &["ml".to_string()]);
        assert!(!ml.is_empty() && ml.len() < pool.len());
        assert!(ml.iter().all(|&i| snap.songs[i as usize].brand_ids().any(|b| b == "ml")));
    }

    #[test]
    fn bundle_game_judges_itself_as_correct() {
        let snap = bundle_snapshot();
        let game = start(snap, &[], &mut SplitMix64(7)).expect("出題できる");
        assert!(!game.opening.is_correct);
        assert_ne!(game.opening.song_id, game.answer_song_id);
        assert_eq!(game.opening.clues.len(), 5);
        assert!(!game.answer_detail.is_empty());
        let hit = judge(snap, &game.answer_song_id, &game.answer_song_id).unwrap();
        assert!(hit.is_correct);
        // 自分自身との比較は、情報がある項目は全部一致。
        assert!(hit.clues.iter().all(|c| matches!(c.verdict, SongGuessVerdict::Match | SongGuessVerdict::Unknown)));
        // 同じシードなら同じ出題。
        assert_eq!(start(snap, &[], &mut SplitMix64(7)), Some(game));
    }

    #[test]
    fn bundle_all_songs_group_singers() {
        let snap = bundle_snapshot();
        let i = (0..snap.songs.len() as u32)
            .find(|&i| is_playable(snap, i) && is_all_song(&snap.songs[i as usize]))
            .expect("全体曲がある");
        let facts = song_facts(snap, i);
        assert!(!facts.singers.is_empty());
        assert!(facts.singers.iter().all(|k| k.label.ends_with("全体曲")));
    }

    #[test]
    fn bundle_candidates_find_by_reading_and_skip_guessed() {
        let snap = bundle_snapshot();
        let hits = candidates(snap, "あおいとり", &[]);
        let first = hits.first().expect("読みで当たる");
        assert_eq!(first.title, "蒼い鳥");
        assert!(first.detail.contains("765AS"), "{}", first.detail);
        let again = candidates(snap, "あおいとり", &[first.song_id.clone()]);
        assert!(again.iter().all(|c| c.song_id != first.song_id));
        assert!(candidates(snap, "  ", &[]).is_empty());
        assert!(hits.len() <= CANDIDATE_LIMIT);
    }

    #[test]
    fn bundle_remaining_shrinks_and_keeps_the_answer() {
        let snap = bundle_snapshot();
        let game = start(snap, &[], &mut SplitMix64(11)).unwrap();
        let all = pool_estimate(snap, &[]).song_count;
        let after_opening = remaining_count(snap, &[], &game.answer_song_id, &[game.opening.song_id.clone()]);
        assert!(after_opening >= 1 && after_opening < all, "{after_opening} / {all}");
        let extra = timeout_pick(snap, &game.answer_song_id, &[game.opening.song_id.clone()], &mut SplitMix64(5)).unwrap();
        let after_two = remaining_count(snap, &[], &game.answer_song_id, &[game.opening.song_id.clone(), extra]);
        assert!(after_two >= 1 && after_two <= after_opening);
        // 正解を答えたら、残りは正解の 1 曲だけ。
        let solved = remaining_count(snap, &[], &game.answer_song_id, &[game.opening.song_id.clone(), game.answer_song_id.clone()]);
        assert_eq!(solved, 1);
    }

    #[test]
    fn bundle_timeout_pick_never_answers() {
        let snap = bundle_snapshot();
        let game = start(snap, &[], &mut SplitMix64(3)).unwrap();
        for seed in 0..20 {
            let pick = timeout_pick(snap, &game.answer_song_id, &[], &mut SplitMix64(seed)).unwrap();
            assert_ne!(pick, game.answer_song_id);
            assert!(judge(snap, &game.answer_song_id, &pick).is_some());
        }
    }
}
