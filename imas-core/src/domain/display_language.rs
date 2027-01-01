//! コアが作る文言 (種別の名前・相対時刻・案内文など) を、アプリが表示している言語で返す。
//!
//! 原文は今までどおりコードに日本語で書き、画面に出す直前に [`tr`] / [`trf`] を通す。訳の表は
//! `i18n/core/<言語>.tsv` (検査は `tools/i18n/core_strings.py`、一覧は生成物の `display_language_tables.rs`)。表に無い文言と、訳の表が無い
//! 言語では日本語のまま返すので、Web とこれまでの呼び出しの結果は変わらない。
//!
//! ⚠️ 保存・送信・比較・検索に使う文字列は通さない (言語を変えると結び付きが切れる)。

use super::display_language_tables::LANGUAGES;
use std::collections::HashMap;
use std::fmt::Display;
use std::sync::atomic::{AtomicU8, Ordering};
use std::sync::OnceLock;

/// 1 つの言語の訳の表と、その言語の性質 (`tools/i18n/languages.py`)。
#[cfg_attr(target_family = "wasm", allow(dead_code))] // wasm には表を入れないので、作る所が無い
pub(super) struct LanguageFiles {
    pub tag: &'static str,
    /// 人の名前を 名・姓 の順で書く。
    pub given_first: bool,
    /// 人の名前を詰めて書く (表には姓と名の間に空白がある)。
    pub joined_names: bool,
    /// 日付の月を数でなく名前で書く。
    pub month_names: bool,
    /// 読点と全角の括弧をそのまま使う。
    pub cjk_punctuation: bool,
    pub core: &'static str,
    pub names: NameFiles,
}

/// 名前の訳の表 (`i18n/names/<言語>/<種類>.tsv`)。
#[cfg_attr(target_family = "wasm", allow(dead_code))] // wasm には表を入れないので、作る所が無い
pub(super) struct NameFiles {
    pub idol: &'static str,
    pub cast: &'static str,
    pub brand: &'static str,
    pub unit: &'static str,
    pub song: &'static str,
    pub event: &'static str,
    pub show: &'static str,
    pub venue: &'static str,
    pub place: &'static str,
    pub creator: &'static str,
    pub costume: &'static str,
    pub ticket: &'static str,
    pub call: &'static str,
    pub profile: &'static str,
}

/// 表示言語。0 は日本語 (原文)、ほかは [`LANGUAGES`] の位置 + 1。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct DisplayLanguage(u8);

impl DisplayLanguage {
    pub const JAPANESE: Self = Self(0);

    /// 言語タグで選ぶ。後ろに地域などが付いていてもよい (`ko-KR` も `ko`)。訳の表が無い言語は日本語。
    pub fn from_tag(tag: &str) -> Self {
        let matches = |own: &str| {
            tag.strip_prefix(own).is_some_and(|rest| rest.is_empty() || rest.starts_with(['-', '_']))
        };
        LANGUAGES.iter().position(|l| matches(l.tag)).map_or(Self::JAPANESE, |i| Self(i as u8 + 1))
    }

    /// 訳の表の位置。日本語なら `None`。
    pub(super) fn index(self) -> Option<usize> {
        (self.0 as usize).checked_sub(1)
    }

    pub(super) fn files(self) -> Option<&'static LanguageFiles> {
        LANGUAGES.get(self.index()?)
    }
}

/// アプリの表示言語。起動時に 1 回だけ決まり、途中では変わらない (OS で言語を変えるとアプリが起動し直す)。
static CURRENT: AtomicU8 = AtomicU8::new(0);

pub fn set_current(language: DisplayLanguage) {
    CURRENT.store(language.0, Ordering::Relaxed);
}

pub fn current() -> DisplayLanguage {
    #[cfg(test)]
    if let Some(language) = tests::OVERRIDE.with(|o| o.get()) {
        return language;
    }
    DisplayLanguage(CURRENT.load(Ordering::Relaxed))
}

pub(super) type Table = HashMap<&'static str, &'static str>;

/// 表示言語の、コアの文言の表。使う言語の表だけを、最初に使うときに読む。
fn table(language: DisplayLanguage) -> Option<&'static Table> {
    static TABLES: [OnceLock<Table>; LANGUAGES.len()] = [const { OnceLock::new() }; LANGUAGES.len()];
    let files = language.files()?;
    Some(TABLES[language.index()?].get_or_init(|| parse(files.core)))
}

/// 1 行目は見出し。列は 原文・訳・(以降は使わない)。
pub(super) fn parse(tsv: &'static str) -> Table {
    tsv.lines()
        .skip(1)
        .filter_map(|line| {
            let mut cells = line.split('\t');
            let (from, to) = (cells.next()?, cells.next()?);
            (!from.is_empty() && !to.is_empty()).then_some((from, to))
        })
        .collect()
}

/// 決まった文言を表示言語で返す。
pub fn tr(ja: &'static str) -> &'static str {
    table(current()).and_then(|t| t.get(ja).copied()).unwrap_or(ja)
}

/// `{名前}` の穴に値を入れる文言。`trf("{n}分前", &[("n", &minutes)])`。
///
/// 値の中に `{…}` があっても、もう一度は置き換えない。訳の側の穴には形を指定できる ([`fill`])。
pub fn trf(ja: &'static str, args: &[(&str, &dyn Display)]) -> String {
    let mut out = String::new();
    let mut rest = tr(ja);
    while let Some(open) = rest.find('{') {
        let Some(close) = rest[open..].find('}').map(|i| open + i) else { break };
        out.push_str(&rest[..open]);
        let (name, form) = match rest[open + 1..close].split_once(':') {
            Some((name, form)) => (name, Some(form)),
            None => (&rest[open + 1..close], None),
        };
        match args.iter().find(|(key, _)| *key == name) {
            Some((_, value)) => out.push_str(&fill(&value.to_string(), form)),
            None => out.push_str(&rest[open..=close]),
        }
        rest = &rest[close + 1..];
    }
    out.push_str(rest);
    out
}

/// 穴に入れる値を、訳が指定した形にする。
///
/// - `{n:song|songs}`: 数そのものではなく、数に合う語。1 なら前、ほかは後ろ (`{n} {n:song|songs}` → `12 songs`)。
/// - `{m:month}`: 月の数を英語の短い名前に (`12` → `Dec`)。
fn fill(value: &str, form: Option<&str>) -> String {
    match form {
        None => value.to_string(),
        Some("month") => month_name(value).to_string(),
        Some(words) => {
            let (one, other) = words.split_once('|').unwrap_or((words, words));
            let word = if value == "1" { one } else { other };
            word.to_string()
        }
    }
}

/// アプリのカタログの `{month}` に入れる月。月を名前で書く言語では `Dec`、ほかは数のまま `12`。
pub fn month_label(month: i32) -> String {
    month_label_in(current().files(), month)
}

fn month_label_in(files: Option<&LanguageFiles>, month: i32) -> String {
    let number = month.to_string();
    if files.is_some_and(|f| f.month_names) { month_name(&number).to_string() } else { number }
}

fn month_name(month: &str) -> &str {
    const NAMES: [&str; 12] = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
    let index = month.parse::<usize>().ok().and_then(|m| m.checked_sub(1));
    index.and_then(|i| NAMES.get(i).copied()).unwrap_or(month)
}

#[cfg(test)]
pub(crate) mod tests {
    use super::*;
    use std::cell::Cell;

    thread_local! {
        pub(super) static OVERRIDE: Cell<Option<DisplayLanguage>> = const { Cell::new(None) };
    }

    /// このスレッドの中だけ、韓国語で表示しているものとして試す。
    pub(crate) fn in_korean<T>(body: impl FnOnce() -> T) -> T {
        OVERRIDE.with(|o| o.set(Some(DisplayLanguage::from_tag("ko"))));
        let result = body();
        OVERRIDE.with(|o| o.set(None));
        result
    }

    #[test]
    fn japanese_is_returned_as_written() {
        assert_eq!(tr("たった今"), "たった今");
        assert_eq!(trf("{n}分前", &[("n", &3)]), "3分前");
    }

    #[test]
    fn korean_comes_from_the_table_and_falls_back() {
        in_korean(|| {
            assert_eq!(tr("たった今"), "방금");
            assert_eq!(trf("{n}分前", &[("n", &3)]), "3분 전");
            assert_eq!(tr("表に無い文言"), "表に無い文言");
        });
    }

    #[test]
    fn values_are_not_expanded_again() {
        assert_eq!(trf("{a}と{b}", &[("a", &"{b}"), ("b", &"x")]), "{b}とx");
    }

    #[test]
    fn holes_can_ask_for_a_word_that_fits_the_number_or_a_month_name() {
        assert_eq!(fill("1", Some("song|songs")), "song");
        assert_eq!(fill("0", Some("song|songs")), "songs");
        assert_eq!(fill("1,234", Some("song|songs")), "songs");
        assert_eq!(fill("12", Some("month")), "Dec");
        assert_eq!(fill("13", Some("month")), "13");
        assert_eq!(fill("3", None), "3");
        let english = LANGUAGES.iter().any(|l| l.tag == "en");
        OVERRIDE.with(|o| o.set(Some(DisplayLanguage::from_tag("en"))));
        let (one, many) = (trf("{n}曲", &[("n", &1)]), trf("{n}曲", &[("n", &12)]));
        let date = trf("{y}年{m}月{d}日({w})", &[("y", &2026), ("m", &12), ("d", &31), ("w", &"Thu")]);
        OVERRIDE.with(|o| o.set(None));
        // en がビルドに入っていない間は、日本語のまま出る。
        let expected = if english { ["1 song", "12 songs", "Thu, Dec 31, 2026"] } else { ["1曲", "12曲", "2026年12月31日(Thu)"] };
        assert_eq!([one.as_str(), many.as_str(), date.as_str()], expected);
    }

    #[test]
    fn month_label_follows_the_language() {
        assert_eq!(month_label(12), "12");
        in_korean(|| assert_eq!(month_label(12), "12"));
        for files in &LANGUAGES {
            let expected = if files.tag == "en" { "Dec" } else { "12" };
            assert_eq!(month_label_in(Some(files), 12), expected, "{}", files.tag);
        }
    }

    #[test]
    fn language_tag_uses_the_first_part() {
        assert_eq!(DisplayLanguage::from_tag("ko-KR").files().unwrap().tag, "ko");
        for japanese in ["ja", "", "kok", "xx"] {
            assert_eq!(DisplayLanguage::from_tag(japanese), DisplayLanguage::JAPANESE);
        }
    }

    #[test]
    fn every_language_has_its_own_table() {
        for files in &LANGUAGES {
            let language = DisplayLanguage::from_tag(files.tag);
            assert_eq!(language.files().unwrap().tag, files.tag);
            assert!(!table(language).unwrap().is_empty(), "{}", files.tag);
        }
    }
}
