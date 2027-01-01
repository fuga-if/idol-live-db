//! 運営が X に手で出す「お題の画像」の中身。受付中のお題から載せるものを選び、画像 1 行の
//! 分け方 (大きく見せる言葉と続き) と投稿の文を決める。描くのは OS 側。
//!
//! 見た目と決まりは 2026-12-23 に fuga が決めた (tools/daily_polls/README.md)。
//! tools/daily_polls (画像を毎朝作る Python) と同じ結果になる。両方を直すこと
//! (`tests/fixtures/daily_poll_words.tsv` は Python で書き出したもの)。
//!
//! 同じお題・同じ時刻・同じ「外す」からは必ず同じ結果になる (開き直しても中身が変わらない)。

use std::collections::{BTreeSet, HashMap, HashSet};

use crate::domain::jst_day::{jst_today, JST_OFFSET_SECONDS};
use crate::domain::poll_v2::poll_close_at_or_after;
use crate::domain::sha256::sha256_digest;
use crate::domain::share_text::WEB_ORIGIN;

/// 1 枚に並べる数。スマホの幅で続きの文まで読めるのは 12〜14 件だった。
const PER_SHEET: usize = 12;
/// 本日締切は全部載せる。これを超えたら 2 枚に分ける (X は 1 投稿 4 枚まで)。
const MAX_TODAY_PER_SHEET: usize = 14;
const NEW_DAYS: i64 = 3;
const NEW_PER_AUTHOR: usize = 3;
const OTHERS_PER_AUTHOR: usize = 2;
/// その他のお題はこの日数で一回りする。
const ROTATION_DAYS: i64 = 14;
/// 当番の日まであと何日のお題から順に使うか。0 (当番) が先頭で、足りない分は当番から離れたもので
/// 埋める。k を使う日の翌日に k-1 を使うと 2 日続けて同じお題が出るので、隣り合う数は離して置く。
const FILL_ORDER: [i64; ROTATION_DAYS as usize] = [0, 7, 3, 10, 5, 12, 8, 4, 11, 6, 13, 9, 2, 1];

/// 投稿の文に入れるお題の数。
const POST_PICKS: usize = 3;
/// X の 1 投稿の上限 (数え方は `x_length`)。
const POST_MAX_LENGTH: usize = 280;

const HOUR_MS: i64 = 3_600_000;
const DAY_MS: i64 = 24 * HOUR_MS;
/// `0001-01-01` を 1 とする通し日 (Python の `date.toordinal`) と epoch 日の差。
const EPOCH_ORDINAL: i64 = 719_163;

/// 受付中のお題 1 件 (サーバーの一覧から)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct DailyPollInput {
    pub id: String,
    pub title: String,
    /// 曲を選ぶお題か (画像の色を分ける)。
    pub is_song: bool,
    /// 作った人。同じ人のお題が並びすぎないようにするためだけに使う。分からなければ None (数えない)。
    pub author: Option<String>,
    pub created_at_ms: i64,
    pub ends_at_ms: i64,
    pub votes: u32,
}

/// 画像の 1 行。`before` + `word` + `after` で題の全文 (間の空白を除く)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct DailyPollRow {
    pub id: String,
    pub title: String,
    /// `word` の上に小さく置く前置き。無ければ空。
    pub before: String,
    /// 大きく見せる言葉。
    pub word: String,
    /// `word` の右に小さく置く続き。無ければ空。
    pub after: String,
    pub is_song: bool,
    /// 締切の時刻 (「21:03」)。本日締切の画像だけ。全部が朝 4 時の日は None (見出しの横の字で分かる)。
    pub closing: Option<String>,
}

/// 画像 1 枚。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct DailyPollSheet {
    /// 画像を見分ける値 (`today` / `today2` / `new` / `others`)。
    pub key: String,
    /// 「本日締切」「新しいお題」「その他のお題」。
    pub title: String,
    /// 見出しの横の小さい字 (「明日の朝4時まで」)。
    pub note: Option<String>,
    /// 右上の日付 (「12.23」)。
    pub date_label: String,
    pub rows: Vec<DailyPollRow>,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct DailyPollPost {
    /// 「12/23 11:58 の時点」。
    pub taken_at_label: String,
    /// 載せるお題がある画像だけ。並び順のまま投稿する。
    pub sheets: Vec<DailyPollSheet>,
    /// 投稿の文。
    pub text: String,
}

/// お題の画像と投稿の文を組む。`removed` は運営が外したお題の ID で、空いた所には次のお題が入る。
pub fn daily_poll_post(polls: &[DailyPollInput], removed: &[String], now_ms: i64) -> DailyPollPost {
    let removed: HashSet<&str> = removed.iter().map(String::as_str).collect();
    // 大きく見せる言葉は「ほかの題にあまり出ない」ことも見て選ぶ。外すたびに言葉が変わらないよう、
    // 外したお題も含めた全部の題から数える。
    let titles: Vec<Vec<char>> = polls.iter().map(|p| normalized_title(&p.title)).collect();
    let finder = CoreFinder::new(&titles);
    let candidates: Vec<Candidate> = polls
        .iter()
        .zip(&titles)
        .filter(|(p, title)| !title.is_empty() && !removed.contains(p.id.as_str()))
        .map(|(poll, title)| Candidate::new(poll, title, &finder))
        .collect();

    let selection = select(&candidates, now_ms);
    let day = jst_today(now_ms.div_euclid(1000));
    let (month, date) = month_and_day(&day);
    let date_label = format!("{month}.{date}");
    // 日付が変わってから朝 4 時までに開いたときは、同じ日の朝なので「明日の」を付けない。
    let is_same_day = jst_day_number(today_ends(now_ms)) == jst_day_number(now_ms);
    let closing_note = if is_same_day { "朝4時まで" } else { "明日の朝4時まで" };
    let shows_times = selection.today.iter().any(|c| c.poll.ends_at_ms != today_ends(now_ms));
    let sheet = |key: &str, title: &str, polls: &[&Candidate], note: Option<&str>| DailyPollSheet {
        key: key.into(),
        title: title.into(),
        note: note.map(Into::into),
        date_label: date_label.clone(),
        rows: polls.iter().map(|c| c.row(note.is_some() && shows_times)).collect(),
    };

    let mut sheets = Vec::new();
    for (key, page) in ["today", "today2"].iter().zip(split_today(&selection.today)) {
        sheets.push(sheet(key, "本日締切", page, Some(closing_note)));
    }
    if !selection.new.is_empty() {
        sheets.push(sheet("new", "新しいお題", &selection.new, None));
    }
    if !selection.others.is_empty() {
        sheets.push(sheet("others", "その他のお題", &selection.others, None));
    }
    DailyPollPost {
        taken_at_label: format!("{month}/{date} {} の時点", clock(now_ms)),
        sheets,
        text: post_text(&selection, &format!("{month}/{date}"), now_ms),
    }
}

// ── 選び方 ─────────────────────────────────────────────

struct Candidate<'a> {
    poll: &'a DailyPollInput,
    title: String,
    before: String,
    word: String,
    after: String,
    /// ぱっと見て何のお題か分かるもの。その他のお題は数が多いので、ここから選ぶ。
    easy_to_read: bool,
}

impl<'a> Candidate<'a> {
    fn new(poll: &'a DailyPollInput, title: &[char], finder: &CoreFinder) -> Self {
        let core = finder.find(title);
        let (before, word, after) = split_title(title, &core);
        let easy_to_read = core.sure && title.len() <= 26 && word.len() >= 3 && before.len() <= 8;
        let text = |chars: &[char]| chars.iter().collect::<String>();
        Self { poll, title: text(title), before: text(&before), word: text(&word), after: text(&after), easy_to_read }
    }

    fn row(&self, shows_closing: bool) -> DailyPollRow {
        DailyPollRow {
            id: self.poll.id.clone(),
            title: self.title.clone(),
            before: self.before.clone(),
            word: self.word.clone(),
            after: self.after.clone(),
            is_song: self.poll.is_song,
            closing: shows_closing.then(|| closing_time(self.poll.ends_at_ms)),
        }
    }
}

#[derive(Default)]
struct Selection<'a> {
    today: Vec<&'a Candidate<'a>>,
    new: Vec<&'a Candidate<'a>>,
    others: Vec<&'a Candidate<'a>>,
}

fn select<'a>(candidates: &'a [Candidate<'a>], now_ms: i64) -> Selection<'a> {
    let jst_day = jst_day_number(now_ms);
    let today_ends = today_ends(now_ms);
    // 次の投稿は明日の同じころ。
    let next_post = now_ms + DAY_MS;
    let is_open = |c: &&Candidate| c.poll.created_at_ms <= now_ms && now_ms < c.poll.ends_at_ms;
    let (mut today, rest): (Vec<_>, Vec<_>) =
        candidates.iter().filter(is_open).partition(|c| c.poll.ends_at_ms <= today_ends);
    today.sort_by_key(|c| by_deadline(c));

    let mut newest: Vec<_> =
        rest.iter().copied().filter(|c| c.poll.created_at_ms > now_ms - NEW_DAYS * DAY_MS).collect();
    newest.sort_by(|a, b| {
        (b.poll.created_at_ms, &b.poll.id).cmp(&(a.poll.created_at_ms, &a.poll.id))
    });
    let new = take(&newest, PER_SHEET, NEW_PER_AUTHOR);
    let shown: HashSet<&str> = new.iter().map(|c| c.poll.id.as_str()).collect();
    let rest: Vec<_> = rest.into_iter().filter(|c| !shown.contains(c.poll.id.as_str())).collect();

    // 次の投稿までに締め切るお題は「本日締切」に載る機会が無いので、先に入れる。
    let mut others: Vec<_> = rest.iter().copied().filter(|c| c.poll.ends_at_ms <= next_post).collect();
    others.sort_by_key(|c| by_deadline(c));
    others.truncate(PER_SHEET);
    // 次の投稿の「本日締切」に載るものは、ここでは出さない。
    // その次の昼までのものは次の投稿で先に入るので、2 日続けて出ないように後回しにする。
    let mut pool: Vec<_> =
        rest.iter().copied().filter(|c| c.poll.ends_at_ms > today_ends + DAY_MS && c.easy_to_read).collect();
    pool.sort_by_cached_key(|c| (c.poll.ends_at_ms <= next_post + DAY_MS, turn(&c.poll.id, jst_day)));
    others.extend(take(&pool, PER_SHEET - others.len(), OTHERS_PER_AUTHOR));
    Selection { today, new, others }
}

fn by_deadline<'a>(c: &&'a Candidate<'a>) -> (i64, &'a str) {
    (c.poll.ends_at_ms, c.poll.id.as_str())
}

/// 前から `limit` 件。同じ人のお題は `per_author` 件まで。
fn take<'a>(polls: &[&'a Candidate<'a>], limit: usize, per_author: usize) -> Vec<&'a Candidate<'a>> {
    let mut seen: HashMap<&str, usize> = HashMap::new();
    polls
        .iter()
        .copied()
        .filter(|c| match c.poll.author.as_deref() {
            Some(author) => {
                let count = seen.entry(author).or_default();
                *count += 1;
                *count <= per_author
            }
            None => true,
        })
        .take(limit)
        .collect()
}

/// その他のお題に出る順番。小さいほど先。載せた記録を持たずに回すため、ID から当番の日を決める。
fn turn(id: &str, jst_day: i64) -> (usize, u64) {
    let ordinal = jst_day + EPOCH_ORDINAL;
    let days_left = (hash(id) as i128 - ordinal as i128).rem_euclid(ROTATION_DAYS as i128) as i64;
    let rank = FILL_ORDER.iter().position(|d| *d == days_left).unwrap_or(FILL_ORDER.len());
    (rank, hash(&format!("{id}:{}", ordinal.div_euclid(ROTATION_DAYS))))
}

fn hash(text: &str) -> u64 {
    let digest = sha256_digest(text.as_bytes());
    digest[..8].iter().fold(0, |acc, b| (acc << 8) | u64::from(*b))
}

fn split_today<'s, 'a>(today: &'s [&'a Candidate<'a>]) -> Vec<&'s [&'a Candidate<'a>]> {
    match today.len() {
        0 => vec![],
        n if n <= MAX_TODAY_PER_SHEET => vec![today],
        n => {
            let (a, b) = today.split_at(n.div_ceil(2));
            vec![a, b]
        }
    }
}

// ── 時刻 ───────────────────────────────────────────────

/// 「本日締切」に入れる締切の終わり。お題は朝 4 時に締め切るので、昼に出す画像では翌朝 4 時。
/// 4 時に締め切るようになる前のお題 (時刻はばらばら) も、同じ区切りで分ける。
fn today_ends(now_ms: i64) -> i64 {
    poll_close_at_or_after(now_ms + 1)
}

fn jst_ms(epoch_ms: i64) -> i64 {
    epoch_ms + JST_OFFSET_SECONDS as i64 * 1000
}

fn jst_day_number(epoch_ms: i64) -> i64 {
    jst_ms(epoch_ms).div_euclid(DAY_MS)
}

fn hour_and_minute(epoch_ms: i64) -> (i64, i64) {
    let of_day = jst_ms(epoch_ms).rem_euclid(DAY_MS);
    (of_day / HOUR_MS, of_day % HOUR_MS / 60_000)
}

fn clock(epoch_ms: i64) -> String {
    let (h, m) = hour_and_minute(epoch_ms);
    format!("{h}:{m:02}")
}

/// 締切の時刻。その日の終わりちょうどは「0:00」ではなく「24:00」。
fn closing_time(epoch_ms: i64) -> String {
    match hour_and_minute(epoch_ms) {
        (0, 0) => "24:00".into(),
        _ => clock(epoch_ms),
    }
}

/// `"2026-12-03"` → (12, 3)。
fn month_and_day(day: &str) -> (u32, u32) {
    let mut parts = day.split('-').skip(1).map(|p| p.parse().unwrap_or(0));
    (parts.next().unwrap_or(0), parts.next().unwrap_or(0))
}

// ── 投稿の文 ───────────────────────────────────────────

/// X に出す文 (2026-12-25 に fuga が決めた形)。題は画像のとおりに写し、件数や票数は入れない。
fn post_text(selection: &Selection, day_label: &str, now_ms: i64) -> String {
    let titles: Vec<&str> = post_picks(selection, day_label, now_ms).iter().map(|c| c.title.as_str()).collect();
    compose(&titles, day_label)
}

fn compose(titles: &[&str], day_label: &str) -> String {
    let mut blocks = vec!["【開催中のお題一覧】".to_string(), format!("{day_label} 時点の開催中お題です")];
    if !titles.is_empty() {
        blocks.push(titles.iter().map(|t| format!("・{t}")).collect::<Vec<_>>().join("\n"));
    }
    blocks.push("投票お願いします！".into());
    blocks.push(format!("{WEB_ORIGIN}/polls/"));
    blocks.push("#アイドルライブDB".into());
    blocks.join("\n\n")
}

/// 文に入れるお題。今夜締め切るもの (18 時から翌朝 4 時) から先に、足りなければ新しいお題などから足す。
/// 先の 2 つが曲のお題だけ・アイドルのお題だけなら、3 つ目はもう一方から選ぶ。
fn post_picks<'a>(selection: &Selection<'a>, day_label: &str, now_ms: i64) -> Vec<&'a Candidate<'a>> {
    let evening = today_ends(now_ms) - 10 * HOUR_MS;
    let (mut tonight, mut daytime): (Vec<_>, Vec<_>) =
        selection.today.iter().copied().partition(|c| c.poll.ends_at_ms >= evening);
    tonight.sort_by(|a, b| (b.poll.votes, &b.poll.id).cmp(&(a.poll.votes, &a.poll.id)));
    daytime.reverse();
    let mut ranked = Vec::new();
    for mut group in [tonight, selection.new.clone(), selection.others.clone(), daytime] {
        group.retain(|c| is_safe_in_post(&c.title));
        // 一目で分かる題を先に (並びは保つ)。
        group.sort_by_key(|c| !c.easy_to_read);
        ranked.extend(group);
    }

    let mut picks: Vec<&'a Candidate<'a>> = Vec::new();
    while picks.len() < POST_PICKS {
        let mut titles: Vec<&str> = picks.iter().map(|c| c.title.as_str()).collect();
        let fits: Vec<&'a Candidate<'a>> = ranked
            .iter()
            .copied()
            .filter(|c| {
                titles.push(&c.title);
                let ok = x_length(&compose(&titles, day_label)) <= POST_MAX_LENGTH;
                titles.pop();
                ok && !picks.iter().any(|p| p.poll.id == c.poll.id)
            })
            .collect();
        let is_last = picks.len() == POST_PICKS - 1;
        let other_kind = match picks.first() {
            Some(first) if is_last && picks.iter().all(|p| p.poll.is_song == first.poll.is_song) => {
                fits.iter().find(|c| c.poll.is_song != first.poll.is_song)
            }
            _ => None,
        };
        let Some(next) = other_kind.or(fits.first()) else { break };
        picks.push(next);
    }
    picks
}

/// X の数え方での長さ (全角は 2、半角は 1、URL は長さによらず 23)。
fn x_length(text: &str) -> usize {
    text.split_inclusive(char::is_whitespace)
        .map(|word| {
            let body = word.trim_end();
            if body.starts_with("https://") {
                return 23 + word.chars().count() - body.chars().count();
            }
            word.chars()
                .map(|c| match c as u32 {
                    0..=0x10FF | 0x2000..=0x200D | 0x2010..=0x201F | 0x2032..=0x2037 => 1,
                    _ => 2,
                })
                .sum()
        })
        .sum()
}

/// 題を文に入れてよいか。知らない人への通知・別のリンク・タグになってしまう題は入れない。
fn is_safe_in_post(title: &str) -> bool {
    let chars: Vec<char> = title.chars().collect();
    let lower = title.to_ascii_lowercase();
    let looks_like_domain = chars.windows(4).any(|w| {
        (w[0].is_alphanumeric() || w[0] == '_') && w[1] == '.' && w[2].is_ascii_alphabetic() && w[3].is_ascii_alphabetic()
    });
    !chars.iter().any(|c| "@＠#＃$".contains(*c))
        && !lower.contains("http:")
        && !lower.contains("https:")
        && !looks_like_domain
}

// ── 大きく見せる言葉 (核) ───────────────────────────────
//
// 題の言葉も順番も変えない。決めるのは題の中の位置だけなので、外れた選び方をしても全文はそのまま読める。

/// どの題にも出てくる言葉。大きくしても何のお題か分からないので選ばない。
const STOP: &str = "アイドル 楽曲 曲 カバー アイマス 人 誰 一番 自分 中 時 他 歌 他ブランド ブランド 担当 プロデューサー \
好 似合 得意 強 時間 今 本当 最初 思 聴 聞 欲 上手 様 方 何 前 後 回 一人 名前 以外 以上 意外 タイプ \
年上アイドル 全ブランド ペアアイドル 他ブランド曲 ユニット 相手 心配 印象 相性 小学校 人気 一緒 タイトル \
シリーズ 2人 ドル 子供 アイマスソング 次 合同ライブ 毎日 実 際 最後 一番最後 苦手 一面 期待 絶対 ライブ \
作 出 入 登場曲";

/// ふつうの言葉の幅の上限 (全角 1 字 = 1)。
const MAX_WIDTH: f64 = 10.0;
/// かぎかっこの中は途中で切らないので、少し長くても丸ごと使う。
const MAX_QUOTED_WIDTH: f64 = 14.0;
/// かぎかっこの中を丸ごと使うときの加点。
const WHOLE: f64 = 4.0;
/// かぎかっこの中を途中で切るときの減点 (外に言葉が無いときだけ選ばれる)。
const INSIDE_QUOTE: f64 = -10.0;

/// 題の中の範囲 (字の位置)。
type Span = (usize, usize);

#[derive(Debug, PartialEq, Eq)]
struct Core {
    span: Span,
    /// false = 選べる言葉が無く、決まり文句を外した残りを使った。
    sure: bool,
}

#[derive(Clone, Copy)]
struct WordCandidate {
    span: Span,
    bonus: f64,
}

/// 改行や続いた空白を 1 つの空白にする。
fn normalized_title(title: &str) -> Vec<char> {
    title.split_whitespace().collect::<Vec<_>>().join(" ").chars().collect()
}

fn is_kanji(c: char) -> bool {
    matches!(c, '一'..='龠' | '々' | '〆' | 'ヶ')
}

fn is_hiragana(c: char) -> bool {
    matches!(c, 'ぁ'..='ん')
}

/// 言葉のかたまりになる字 (漢字・カタカナ・英数)。
fn is_word_char(c: char) -> bool {
    is_kanji(c)
        || matches!(c, 'ァ'..='ヴ' | 'ー' | 'ｦ'..='ﾟ' | '・' | '0'..='9' | '０'..='９' | 'Ａ'..='Ｚ' | '○' | '×' | '&' | '♡')
        || c.is_ascii_alphabetic()
}

/// 「歌い出し」「お祭り」の、漢字と漢字の間に挟まる送りがな。
fn is_inner_okurigana(c: char) -> bool {
    "けりしいきみちせえ".contains(c)
}

fn is_open_bracket(c: char) -> bool {
    "「『《｢".contains(c)
}

fn is_close_bracket(c: char) -> bool {
    "」』》｣".contains(c)
}

fn is_tilde(c: char) -> bool {
    c == '〜' || c == '～'
}

fn starts_with(chars: &[char], text: &str) -> bool {
    let mut i = 0;
    text.chars().all(|c| {
        i += 1;
        chars.get(i - 1) == Some(&c)
    })
}

/// `start` から始まる言葉のかたまりの終わり。始まらなければ None。
fn unit_end(title: &[char], start: usize) -> Option<usize> {
    let mut end = start;
    if matches!(title.get(end), Some('お' | 'ご')) {
        end += 1;
    }
    let body = end;
    while title.get(end).is_some_and(|c| is_word_char(*c)) {
        end += 1;
    }
    if end == body {
        return None;
    }
    if title.get(end).is_some_and(|c| is_inner_okurigana(*c)) && title.get(end + 1).is_some_and(|c| is_kanji(*c)) {
        end += 1;
        while title.get(end).is_some_and(|c| is_kanji(*c)) {
            end += 1;
        }
    }
    Some(end)
}

/// 「の」「、」空白でつながった言葉のかたまりの並び。
fn joined_units(title: &[char]) -> Vec<Vec<Span>> {
    let mut out = Vec::new();
    let mut i = 0;
    while i < title.len() {
        let Some(mut end) = unit_end(title, i) else {
            i += 1;
            continue;
        };
        let mut units = vec![(i, end)];
        while matches!(title.get(end), Some('の' | '、' | ' ')) {
            let Some(next) = unit_end(title, end + 1) else { break };
            units.push((end + 1, next));
            end = next;
        }
        out.push(units);
        i = end;
    }
    out
}

/// かぎかっこの中 (かっこは含まない)。
fn quoted_spans(title: &[char]) -> Vec<Span> {
    let mut out = Vec::new();
    let mut i = 0;
    while i < title.len() {
        if is_open_bracket(title[i]) {
            let start = i + 1;
            let end = (start..title.len()).find(|j| is_close_bracket(title[*j]));
            if let Some(end) = end.filter(|end| end - start >= 2) {
                out.push((start, end));
                i = end + 1;
                continue;
            }
        }
        i += 1;
    }
    out
}

/// 「ROSE〜禁じられた恋〜」のように副題の付いた曲名。
fn subtitled_spans(title: &[char]) -> Vec<Span> {
    let in_name = |c: char| !c.is_whitespace() && !is_tilde(c) && !"、。「」『』｢｣".contains(c);
    let in_subtitle = |c: char| !c.is_whitespace() && !is_tilde(c);
    let mut out = Vec::new();
    let mut i = 0;
    while i < title.len() {
        let name_end = (i..title.len()).find(|j| !in_name(title[*j])).unwrap_or(title.len());
        let subtitle = name_end + 1;
        let found = ((1..=12).contains(&(name_end - i)) && title.get(name_end).is_some_and(|c| is_tilde(*c)))
            .then(|| (subtitle..title.len()).find(|j| !in_subtitle(title[*j])))
            .flatten()
            .filter(|end| (1..=12).contains(&(end - subtitle)) && title[*end] == title[name_end]);
        match found {
            Some(end) => {
                out.push((i, end + 1));
                i = end + 1;
            }
            None => i += 1,
        }
    }
    out
}

/// 「BRAND NEW FIELD」のように空白でつながる英字の名前。途中で切ると別の名前になる。
fn english_name_spans(title: &[char]) -> Vec<Span> {
    let word_end = |start: usize| -> Option<usize> {
        title.get(start).filter(|c| c.is_ascii_alphabetic())?;
        let in_word = |c: char| c.is_ascii_alphabetic() || "'’!.&×-".contains(c);
        Some((start..title.len()).find(|j| !in_word(title[*j])).unwrap_or(title.len()))
    };
    let mut out = Vec::new();
    let mut i = 0;
    while i < title.len() {
        let Some(mut end) = word_end(i) else {
            i += 1;
            continue;
        };
        let first = end;
        while title.get(end) == Some(&' ') {
            let Some(next) = word_end(end + 1) else { break };
            end = next;
        }
        if end > first {
            out.push((i, end));
        }
        i = end;
    }
    out
}

/// `span` が `name` の途中で切れるか (丸ごと含むか、まったく重ならなければ切れない)。
fn cuts(span: Span, name: Span) -> bool {
    span.0 < name.1 && span.1 > name.0 && !(span.0 <= name.0 && span.1 >= name.1)
}

/// 前後の記号と、頭の「一番」「曲」を外す。
fn trimmed(title: &[char], (mut start, mut end): Span) -> Span {
    let is_edge = |c: char| "・.-、 ".contains(c);
    while start < end && is_edge(title[start]) {
        start += 1;
    }
    while start < end && is_edge(title[end - 1]) {
        end -= 1;
    }
    for prefix in ["一番", "曲"] {
        let n = prefix.chars().count();
        if end - start >= n + 2 && starts_with(&title[start..end], prefix) {
            return (start + n, end);
        }
    }
    (start, end)
}

fn is_stop(word: &[char]) -> bool {
    let word: String = word.iter().collect();
    STOP.split_whitespace().any(|s| s == word)
}

/// 漢字のあとに続いてよい字の並び (助詞など)。これ以外のひらがなが続く漢字は、動詞の途中で切れている。
fn follows_noun(rest: &[char]) -> bool {
    rest.first().is_some_and(|c| "がをにはのでとも、なやへ下だ".contains(*c))
        || ["から", "まで", "そう", "っぽ", "して", "した", "しそ", "する", "され", "さん", "させ", "ごっこ", "じゃ", "ほど", "たち", "向け"]
            .iter()
            .any(|p| starts_with(rest, p))
}

/// かたまり 1 つから、大きく見せる言葉の範囲を決める。
fn refine(title: &[char], span: Span) -> Option<Span> {
    let (mut start, mut end) = trimmed(title, span);
    if start == end {
        return None;
    }
    // 「踊り」「祭り」の送りがなは 1 字だけ足す。
    if is_kanji(title[end - 1]) && title.get(end).is_some_and(|c| "しりきみけちびぎえめれげい".contains(*c)) {
        let rest = &title[end + 1..];
        let ends = rest.is_empty()
            || rest.first().is_some_and(|c| "がをにはのでとも、し曲".contains(*c))
            || starts_with(rest, "そう");
        if ends {
            end += 1;
        }
    }
    if is_kanji(title[end - 1]) {
        let rest = &title[end..];
        // 「猫が似合う」の「似合」のように動詞の途中で切れるものは、その漢字を落とす。
        if rest.first().is_some_and(|c| is_hiragana(*c)) && !follows_noun(rest) {
            while end > start && is_kanji(title[end - 1]) {
                end -= 1;
            }
            if end > start && title[end - 1] == 'の' {
                end -= 1;
            }
            (start, end) = trimmed(title, (start, end));
            if end > start && title[end - 1] == 'の' {
                end -= 1;
            }
        }
    }
    // 「聞き直し」の「聞き直」のような、し の前で切れた複合動詞を落とす。
    if title.get(end) == Some(&'し') {
        let run = (start..end).rev().take_while(|j| is_kanji(title[*j])).count();
        if run > 0 && end - run >= start + 2 && is_inner_okurigana(title[end - run - 1]) && is_kanji(title[end - run - 2]) {
            end -= run + 2;
        }
    }
    let word = &title[start..end];
    let is_superlative = word.len() == 3 && starts_with(word, "一番") && is_kanji(word[2]);
    let is_polite_katakana = word.len() >= 2 && word[0] == 'お' && matches!(word[1], 'ァ'..='ヴ');
    (!word.is_empty() && !is_superlative && !is_polite_katakana).then_some((start, end))
}

fn word_candidates(title: &[char]) -> Vec<WordCandidate> {
    let mut quoted = quoted_spans(title);
    quoted.extend(subtitled_spans(title));
    let names = english_name_spans(title);

    let mut pieces: Vec<WordCandidate> = names.iter().map(|span| WordCandidate { span: *span, bonus: 0.0 }).collect();
    for units in joined_units(title) {
        let mut spans: Vec<(Span, f64)> = units.iter().map(|span| (*span, 0.0)).collect();
        // つながった言葉は、どれもありふれた言葉でなく 10 字以内なら 1 つにまとめる。
        for i in 0..units.len() {
            for j in i + 1..units.len() {
                let is_plain = |span: &Span| {
                    let (a, b) = trimmed(title, *span);
                    a == b || is_stop(&title[a..b])
                };
                let (start, end) = (units[i].0, units[j].1);
                if !units[i..=j].iter().any(is_plain) && end - start <= 10 && !"年月".contains(title[end - 1]) {
                    spans.push(((start, end), 0.5));
                }
            }
        }
        for (span, bonus) in spans {
            if let Some(span) = refine(title, span) {
                pieces.push(WordCandidate { span, bonus });
            }
        }
    }

    let mut out: Vec<WordCandidate> = quoted.iter().map(|span| WordCandidate { span: *span, bonus: WHOLE }).collect();
    for piece in pieces {
        if names.iter().any(|name| cuts(piece.span, *name)) {
            continue;
        }
        // かっこの中が長くて丸ごと使えないときは、かっこの外の言葉を選ぶ。外に無いときだけ中から選ぶ。
        let inside = quoted.iter().any(|q| cuts(piece.span, *q));
        out.push(WordCandidate { span: piece.span, bonus: piece.bonus + if inside { INSIDE_QUOTE } else { 0.0 } });
    }
    out
}

/// 見た目の幅。英数字は半分ほど。
fn width(word: &[char]) -> f64 {
    word.iter().map(|c| if c.is_ascii_alphanumeric() || ". !".contains(*c) { 0.58 } else { 1.0 }).sum()
}

struct CoreFinder {
    total: usize,
    /// 言葉 → それが出てくる題の数。
    seen: HashMap<Vec<char>, usize>,
}

impl CoreFinder {
    fn new(titles: &[Vec<char>]) -> Self {
        let mut seen: HashMap<Vec<char>, usize> = HashMap::new();
        for title in titles {
            let words: BTreeSet<&[char]> = word_candidates(title).iter().map(|c| &title[c.span.0..c.span.1]).collect();
            for word in words {
                *seen.entry(word.to_vec()).or_default() += 1;
            }
        }
        Self { total: titles.len().max(1), seen }
    }

    fn find(&self, title: &[char]) -> Core {
        let mut best: Option<(f64, Span)> = None;
        for WordCandidate { span, bonus } in word_candidates(title) {
            let word = &title[span.0..span.1];
            let stem = &word[..word.iter().rposition(|c| !is_hiragana(*c)).map_or(0, |i| i + 1)];
            if is_stop(word) || is_stop(stem) {
                continue;
            }
            let n = width(word);
            if n < 1.9 || n > if bonus == WHOLE { MAX_QUOTED_WIDTH } else { MAX_WIDTH } {
                continue;
            }
            let count = self.seen.get(word).copied().unwrap_or(0).max(1);
            let rarity = (self.total as f64 / count as f64).ln() * 0.5;
            let early = if span.0 <= 6 { 0.8 } else { 0.0 };
            let mut score = n.min(5.0) + early + rarity + bonus - (n - 8.0).max(0.0);
            // 「〜の時」は場面の説明で、聞いていることは後ろにある。
            let rest = &title[span.1..];
            let rest = if rest.first() == Some(&'の') { &rest[1..] } else { rest };
            if rest.first().is_some_and(|c| "時頃中際".contains(*c)) {
                score -= 2.5;
            }
            if best.is_none_or(|(top, _)| score > top + 0.01) {
                best = Some((score, span));
            }
        }
        match best {
            Some((_, span)) => Core { span, sure: true },
            None => Core { span: without_boilerplate(title), sure: false },
        }
    }
}

/// 「〜なアイドルは？」のような題の終わりを外した残り。
fn without_boilerplate(title: &[char]) -> Span {
    let is_boilerplate = |rest: &[char]| {
        ["の", "な", ""].iter().any(|a| {
            starts_with(rest, a) && {
                let rest = &rest[a.chars().count()..];
                ["アイドル", "楽曲", "曲", "ソング", "ユニット", "ペア", "2人", ""].iter().any(|b| {
                    starts_with(rest, b) && {
                        let rest = &rest[b.chars().count()..];
                        ["は誰ですか", "はなんですか", "は", "といえば", "と言えば", "って", ""].iter().any(|c| {
                            starts_with(rest, c) && rest[c.chars().count()..].iter().all(|c| "？?。…. ".contains(*c))
                        })
                    }
                })
            }
        })
    };
    let cut = (0..=title.len()).find(|i| is_boilerplate(&title[*i..])).unwrap_or(title.len());
    let mut end = if cut > 1 { cut } else { title.len() };
    let drop_no = |end: usize| if end > 1 && title[end - 1] == 'の' { end - 1 } else { end };
    end = drop_no(end);
    if width(&title[..end]) <= MAX_WIDTH {
        return (0, end);
    }
    // まだ長ければ、最初の助詞・読点まで。
    let is_break = |c: char| "、がはをにで".contains(c);
    match (0..end).find(|i| !is_break(title[*i])) {
        Some(start) => {
            let stop = (start..end).find(|i| is_break(title[*i])).unwrap_or(end);
            if stop - start > 1 && title[stop - 1] == 'の' { (start, stop - 1) } else { (start, stop) }
        }
        None => (0, end),
    }
}

/// 題を (前置き, 核, 続き) に分ける。核を囲むかぎかっこと、直後の句読点は核に付ける。
fn split_title(title: &[char], core: &Core) -> (Vec<char>, Vec<char>, Vec<char>) {
    let (mut start, mut end) = core.span;
    // かっこの片方だけが大きくならないように、両方が接しているときだけ付ける。
    let opened = start > 0 && is_open_bracket(title[start - 1]);
    let closed = title.get(end).is_some_and(|c| is_close_bracket(*c));
    if opened && closed {
        start -= 1;
        end += 1;
    }
    // 続きの頭が句読点にならないように。
    if title.get(end).is_some_and(|c| "、。！？!?".contains(*c)) {
        end += 1;
    }
    let trim = |chars: &[char]| -> Vec<char> {
        let start = chars.iter().position(|c| *c != ' ').unwrap_or(chars.len());
        let end = chars.iter().rposition(|c| *c != ' ').map_or(start, |i| i + 1);
        chars[start..end].to_vec()
    };
    (trim(&title[..start]), title[start..end].to_vec(), trim(&title[end..]))
}

#[cfg(test)]
mod tests {
    use super::*;

    /// 2026-12-23 12:00 JST。
    const NOON: i64 = 1_797_994_800_000;
    const HOUR: i64 = HOUR_MS;
    const DAY: i64 = DAY_MS;

    fn poll(id: &str, title: &str, ends_at_ms: i64) -> DailyPollInput {
        DailyPollInput {
            id: id.into(),
            title: title.into(),
            is_song: true,
            author: Some(id.into()),
            created_at_ms: NOON - 20 * DAY,
            ends_at_ms,
            votes: 0,
        }
    }

    fn keys(post: &DailyPollPost) -> Vec<&str> {
        post.sheets.iter().map(|s| s.key.as_str()).collect()
    }

    fn ids<'a>(post: &'a DailyPollPost, key: &str) -> Vec<&'a str> {
        let rows = post.sheets.iter().find(|s| s.key == key).map(|s| s.rows.as_slice()).unwrap_or_default();
        rows.iter().map(|r| r.id.as_str()).collect()
    }

    /// 毎朝の画像 (tools/daily_polls の Python) と同じ分け方になる。
    #[test]
    fn splits_titles_like_the_daily_images() {
        let fixture = include_str!("../../tests/fixtures/daily_poll_words.tsv");
        let lines: Vec<Vec<&str>> =
            fixture.lines().filter(|l| !l.starts_with('#')).map(|l| l.split('\t').collect()).collect();
        assert!(lines.len() > 200);
        let titles: Vec<Vec<char>> = lines.iter().map(|l| normalized_title(l[4])).collect();
        let finder = CoreFinder::new(&titles);
        let mut wrong = Vec::new();
        for (line, title) in lines.iter().zip(&titles) {
            let core = finder.find(title);
            let (before, word, after) = split_title(title, &core);
            let got = [before, word, after].map(|c| c.into_iter().collect::<String>());
            if got != [line[0], line[1], line[2]] || core.sure != (line[3] == "1") {
                wrong.push(format!("{}\n  期待 {:?}\n  実際 {got:?}", line[4], &line[..4]));
            }
        }
        assert!(wrong.is_empty(), "{}", wrong.join("\n"));
    }

    #[test]
    fn never_changes_the_title() {
        for title in ["？", "あ", "っすドル", "「", "」「", "A B", "〜〜〜", "お", "一番曲", "曲", "は？", "の", &"あ".repeat(80), "ケーキ\n入刀です！"] {
            let post = daily_poll_post(&[poll("a", title, NOON + HOUR)], &[], NOON);
            let row = &post.sheets[0].rows[0];
            let joined = format!("{}{}{}", row.before, row.word, row.after).replace(' ', "");
            assert_eq!(joined, title.split_whitespace().collect::<String>());
            assert!(!row.word.is_empty(), "{title}");
        }
    }

    #[test]
    fn today_is_until_four_in_the_morning_in_deadline_order() {
        let post = daily_poll_post(
            &[
                poll("now", "昼に終わる曲", NOON),
                poll("night", "夜に終わる曲", NOON + 11 * HOUR + 59 * 60_000),
                poll("midnight", "日付が変わるまでの曲", NOON + 12 * HOUR),
                poll("morning", "翌朝までの曲", NOON + 16 * HOUR),
                poll("next", "翌朝を過ぎる曲", NOON + 16 * HOUR + 1000),
                poll("soon", "すぐ終わる曲", NOON + 60_000),
            ],
            &[],
            NOON,
        );
        assert_eq!(ids(&post, "today"), ["soon", "night", "midnight", "morning"]);
        // 次の投稿の前に締め切るものは、本日締切に載る機会が無いのでここに出す。
        assert_eq!(ids(&post, "others"), ["next"]);
        let closing: Vec<_> = post.sheets[0].rows.iter().map(|r| r.closing.clone().unwrap()).collect();
        assert_eq!(closing, ["12:01", "23:59", "24:00", "4:00"]);
        assert_eq!(post.sheets[0].note.as_deref(), Some("明日の朝4時まで"));
        assert_eq!(post.sheets[0].date_label, "12.23");
        assert_eq!(post.taken_at_label, "12/23 12:00 の時点");
        assert!(post.sheets[1].rows[0].closing.is_none());
    }

    /// 全部が朝 4 時なら、行ごとの時刻は出さない。1 つでも違えば全部の行に出す。
    #[test]
    fn times_are_left_out_when_every_poll_closes_at_four() {
        let times = |hours: &[i64]| -> Vec<Option<String>> {
            let polls: Vec<_> =
                hours.iter().enumerate().map(|(i, h)| poll(&format!("p{i:02}"), "ドヤ顔", NOON + h * HOUR)).collect();
            let post = daily_poll_post(&polls, &[], NOON);
            assert!(post.sheets.iter().all(|s| s.note.as_deref() == Some("明日の朝4時まで")));
            post.sheets.iter().flat_map(|s| s.rows.iter().map(|r| r.closing.clone())).collect()
        };
        assert_eq!(times(&[16, 16]), [None, None]);
        assert_eq!(times(&[9, 16]), [Some("21:00".to_string()), Some("4:00".to_string())]);
        // 2 枚に分かれても、同じ日の画像はそろえる。
        assert!(times(&[16; 15]).iter().all(Option::is_none));
        let mut mixed = [16; 15];
        mixed[0] = 9;
        assert!(times(&mixed).iter().all(Option::is_some));
    }

    /// 夜中に開いたときは、その朝の 4 時まで。4 時を過ぎたら翌朝 4 時まで。
    #[test]
    fn today_after_midnight_ends_this_morning() {
        let polls = [
            poll("this", "今朝までの曲", NOON + 16 * HOUR),
            poll("tomorrow", "翌朝までの曲", NOON + 40 * HOUR),
        ];
        let night = daily_poll_post(&polls, &[], NOON + 14 * HOUR);
        assert_eq!(ids(&night, "today"), ["this"]);
        assert_eq!(night.sheets[0].note.as_deref(), Some("朝4時まで"));
        assert_eq!(night.sheets[0].date_label, "12.24");
        assert_eq!(picks(&night), ["今朝までの曲"]);
        let morning = daily_poll_post(&polls, &[], NOON + 16 * HOUR);
        assert_eq!(ids(&morning, "today"), ["tomorrow"]);
        assert_eq!(morning.sheets[0].note.as_deref(), Some("明日の朝4時まで"));
    }

    #[test]
    fn tomorrow_afternoon_waits_for_tomorrow() {
        let post = daily_poll_post(&[poll("a", "トンチキソングと言えば", NOON + 30 * HOUR)], &[], NOON);
        assert!(post.sheets.is_empty());
        assert!(picks(&post).is_empty());
        assert!(post.text.contains("お題です\n\n投票お願いします！"));
    }

    #[test]
    fn new_is_newest_first_with_a_limit_per_author() {
        let mut polls: Vec<_> = (0..5)
            .map(|i| DailyPollInput {
                author: Some("a".into()),
                created_at_ms: NOON - DAY + i * HOUR,
                ..poll(&format!("n{i}"), "あくタイプのアイドル", NOON + 10 * DAY)
            })
            .collect();
        polls.push(DailyPollInput { created_at_ms: NOON - 2 * DAY, ..poll("b", "こおりタイプ", NOON + 10 * DAY) });
        let post = daily_poll_post(&polls, &[], NOON);
        assert_eq!(ids(&post, "new"), ["n4", "n3", "n2", "b"]);
        // 外すと、同じ人の次のお題が入る。
        let post = daily_poll_post(&polls, &["n3".into()], NOON);
        assert_eq!(ids(&post, "new"), ["n4", "n2", "n1", "b"]);
    }

    #[test]
    fn removing_fills_the_gap_and_keeps_the_rest() {
        let polls: Vec<_> = (0..40).map(|i| poll(&format!("p{i}"), "トンチキソングと言えば", NOON + 20 * DAY)).collect();
        let before = daily_poll_post(&polls, &[], NOON);
        let shown = ids(&before, "others");
        assert_eq!(shown.len(), 12);
        let after = daily_poll_post(&polls, &[shown[3].to_string()], NOON);
        let next = ids(&after, "others");
        assert_eq!(next.len(), 12);
        assert_eq!(next[..3], shown[..3]);
        assert_eq!(next[3..11], shown[4..]);
        assert!(!next.contains(&shown[3]));
    }

    #[test]
    fn others_rotate_without_repeating_two_days_in_a_row() {
        let polls: Vec<_> = (0..100).map(|i| poll(&format!("p{i}"), "トンチキソングと言えば", NOON + 40 * DAY)).collect();
        let mut seen = HashSet::new();
        let mut previous: HashSet<String> = HashSet::new();
        for day in 0..ROTATION_DAYS {
            let post = daily_poll_post(&polls, &[], NOON + day * DAY);
            let shown: HashSet<String> = ids(&post, "others").into_iter().map(String::from).collect();
            assert_eq!(shown.len(), 12);
            assert!(shown.is_disjoint(&previous), "2 日続けて同じお題が出た");
            seen.extend(shown.iter().cloned());
            previous = shown;
        }
        assert!(seen.len() >= 95);
    }

    #[test]
    fn nothing_appears_twice_and_many_closing_polls_are_split() {
        let polls: Vec<_> = (0..200i64)
            .map(|i| DailyPollInput {
                created_at_ms: NOON - (i % 9) * DAY - HOUR,
                ..poll(&format!("p{i}"), "トンチキソングと言えば", NOON + (i % 9) * DAY + (i % 24) * HOUR / 2 + HOUR)
            })
            .collect();
        let post = daily_poll_post(&polls, &[], NOON);
        let all: Vec<_> = post.sheets.iter().flat_map(|s| s.rows.iter().map(|r| r.id.as_str())).collect();
        assert_eq!(all.len(), all.iter().collect::<HashSet<_>>().len());

        let closing: Vec<_> = (0..15).map(|i| poll(&format!("c{i}"), "ドヤ顔", NOON + HOUR)).collect();
        let post = daily_poll_post(&closing, &[], NOON);
        assert_eq!(keys(&post), ["today", "today2"]);
        assert_eq!((post.sheets[0].rows.len(), post.sheets[1].rows.len()), (8, 7));
        assert_eq!(keys(&daily_poll_post(&closing[..14], &[], NOON)), ["today"]);
    }

    fn picks(post: &DailyPollPost) -> Vec<&str> {
        post.text.lines().filter_map(|l| l.strip_prefix('・')).collect()
    }

    fn idol(p: DailyPollInput) -> DailyPollInput {
        DailyPollInput { is_song: false, ..p }
    }

    fn voted(votes: u32, p: DailyPollInput) -> DailyPollInput {
        DailyPollInput { votes, ..p }
    }

    #[test]
    fn text_names_three_polls_closing_tonight_first() {
        let post = daily_poll_post(
            &[
                voted(99, poll("a", "昼に締め切るお題の曲", NOON + 2 * HOUR)),
                voted(5, idol(poll("b", "こたつで寝ると叱ってくれるアイドル", NOON + 7 * HOUR))),
                voted(7, poll("c", "「三拍子」といえば思い浮かぶ曲は？", NOON + 12 * HOUR)),
                voted(6, poll("d", "トンチキソングと言えば", NOON + 6 * HOUR)),
            ],
            &[],
            NOON,
        );
        assert_eq!(
            post.text,
            "【開催中のお題一覧】\n\n12/23 時点の開催中お題です\n\n\
             ・「三拍子」といえば思い浮かぶ曲は？\n・トンチキソングと言えば\n・こたつで寝ると叱ってくれるアイドル\n\n\
             投票お願いします！\n\nhttps://idollivedb.fugaapp.site/polls/\n\n#アイドルライブDB"
        );
    }

    #[test]
    fn text_mixes_songs_and_idols_and_follows_removals() {
        let mut polls: Vec<_> = (0..4u32)
            .map(|i| voted(9 - i, poll(&format!("t{i}"), &format!("トンチキソング{i}と言えば"), NOON + 7 * HOUR)))
            .collect();
        polls.push(idol(DailyPollInput { created_at_ms: NOON - DAY, ..poll("n", "あくタイプのアイドル", NOON + 10 * DAY) }));
        let of = |removed: &[&str]| {
            let removed: Vec<String> = removed.iter().map(|r| r.to_string()).collect();
            picks(&daily_poll_post(&polls, &removed, NOON)).iter().map(|t| t.to_string()).collect::<Vec<_>>()
        };
        assert_eq!(of(&[]), ["トンチキソング0と言えば", "トンチキソング1と言えば", "あくタイプのアイドル"]);
        // 画像から外したお題は、文からも消える。
        assert_eq!(of(&["t0"]), ["トンチキソング1と言えば", "トンチキソング2と言えば", "あくタイプのアイドル"]);
        assert_eq!(of(&["n"]), ["トンチキソング0と言えば", "トンチキソング1と言えば", "トンチキソング2と言えば"]);
    }

    #[test]
    fn text_leaves_out_mentions_links_and_tags() {
        for bad in ["@someone が歌う曲", "#推し の曲", "example.com の曲", "HTTPS://a の曲"] {
            let post = daily_poll_post(
                &[poll("x", bad, NOON + 7 * HOUR), poll("y", "普通の曲", NOON + 6 * HOUR + 1)],
                &[],
                NOON,
            );
            assert_eq!(picks(&post), ["普通の曲"], "{bad}");
        }
    }

    #[test]
    fn text_stays_within_the_limit_of_x() {
        assert_eq!(x_length("あa！\nhttps://idollivedb.fugaapp.site/polls/\n"), 5 + 1 + 23 + 1);
        let polls: Vec<_> = (0..3)
            .map(|i| poll(&format!("l{i}"), &format!("{}{i}", "あ".repeat(60)), NOON + 7 * HOUR))
            .collect();
        let post = daily_poll_post(&polls, &[], NOON);
        assert_eq!(picks(&post).len(), 1);
        assert!(x_length(&post.text) <= POST_MAX_LENGTH);
    }
}
