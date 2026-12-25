//! コアが作る文言 (種別の名前・相対時刻・案内文など) を、アプリが表示している言語で返す。
//!
//! 原文は今までどおりコードに日本語で書き、画面に出す直前に [`tr`] / [`trf`] を通す。訳の表は
//! `i18n/core/<言語>.tsv` (検査は `tools/i18n/core_strings.py`)。表に無い文言と、訳の表が無い
//! 言語では日本語のまま返すので、Web とこれまでの呼び出しの結果は変わらない。
//!
//! ⚠️ 保存・送信・比較・検索に使う文字列は通さない (言語を変えると結び付きが切れる)。

use std::collections::HashMap;
use std::fmt::Display;
use std::sync::atomic::{AtomicU8, Ordering};
use std::sync::OnceLock;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum DisplayLanguage {
    Japanese,
    Korean,
}

impl DisplayLanguage {
    /// 言語タグの先頭だけで選ぶ (`ko-KR` も `ko`)。知らない言語は日本語。
    pub fn from_tag(tag: &str) -> Self {
        match tag.split(['-', '_']).next() {
            Some("ko") => Self::Korean,
            _ => Self::Japanese,
        }
    }
}

/// アプリの表示言語。起動時に 1 回だけ決まり、途中では変わらない (OS で言語を変えるとアプリが起動し直す)。
static CURRENT: AtomicU8 = AtomicU8::new(0);

pub fn set_current(language: DisplayLanguage) {
    CURRENT.store((language == DisplayLanguage::Korean) as u8, Ordering::Relaxed);
}

pub fn current() -> DisplayLanguage {
    #[cfg(test)]
    if let Some(language) = tests::OVERRIDE.with(|o| o.get()) {
        return language;
    }
    match CURRENT.load(Ordering::Relaxed) {
        1 => DisplayLanguage::Korean,
        _ => DisplayLanguage::Japanese,
    }
}

type Table = HashMap<&'static str, &'static str>;

fn korean() -> &'static Table {
    static TABLE: OnceLock<Table> = OnceLock::new();
    TABLE.get_or_init(|| parse(include_str!("../../../i18n/core/ko.tsv")))
}

/// 1 行目は見出し。列は 原文・訳・メモ。
fn parse(tsv: &'static str) -> Table {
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
    match current() {
        DisplayLanguage::Japanese => ja,
        DisplayLanguage::Korean => korean().get(ja).copied().unwrap_or(ja),
    }
}

/// `{名前}` の穴に値を入れる文言。`trf("{n}分前", &[("n", &minutes)])`。
///
/// 値の中に `{…}` があっても、もう一度は置き換えない。
pub fn trf(ja: &'static str, args: &[(&str, &dyn Display)]) -> String {
    let mut out = String::new();
    let mut rest = tr(ja);
    while let Some(open) = rest.find('{') {
        let Some(close) = rest[open..].find('}').map(|i| open + i) else { break };
        out.push_str(&rest[..open]);
        match args.iter().find(|(name, _)| *name == &rest[open + 1..close]) {
            Some((_, value)) => out.push_str(&value.to_string()),
            None => out.push_str(&rest[open..=close]),
        }
        rest = &rest[close + 1..];
    }
    out.push_str(rest);
    out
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
        OVERRIDE.with(|o| o.set(Some(DisplayLanguage::Korean)));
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
    fn language_tag_uses_the_first_part() {
        assert_eq!(DisplayLanguage::from_tag("ko-KR"), DisplayLanguage::Korean);
        assert_eq!(DisplayLanguage::from_tag("ja"), DisplayLanguage::Japanese);
        assert_eq!(DisplayLanguage::from_tag(""), DisplayLanguage::Japanese);
    }
}
