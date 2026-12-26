//! 名前の別の綴り (検索で名前を引き当てるときに足す綴り)。
//!
//! アイマスの名前は英字の中に記号や数字を文字の代わりに書く (`M@STER` `THE@TER`
//! `REFRAC7IONS`)。人は `master` `theater` `refractions` と打つし、カタカナで
//! 「リフラクションズ」とも打つ。畳み込み (`imas-text-fold`) は記号を落とすだけなので
//! (`M@STER` → `mster`)、そのままでは当たらない。
//!
//! ここは**綴りを足すだけ**で、照合の規則は書かない。足した綴りは索引 (`TextSearchIndex`) と
//! 名前の当たり方の強さ (`FoldedNeedle::tier`) にそのまま渡す。
//!
//! - [`letter_spelling`]: 英字の間の `@` と数字を文字に戻した綴り (`REFRAC7IONS` → `REFRACTIONS`)
//! - 頭文字 (`LTP`): [`crate::domain::phonetic::initials`]
//!
//! カナの読み・略し方は綴りを足さず、[`crate::domain::phonetic`] が音の骨組みで当てる
//! (名前ごとの読みの表は持たない)。

/// 英字の間に挟まった `@` と数字を、形の似た文字に戻した綴り。変わらなければ `None`。
///
/// 両隣が英字のときだけ戻す (`765PRO` `SideM 10th` `SPARKLE2` は数字のまま)。
pub fn letter_spelling(name: &str) -> Option<String> {
    let chars: Vec<char> = name.chars().collect();
    let mut changed = false;
    let out: String = chars
        .iter()
        .enumerate()
        .map(|(i, &c)| {
            let between = i > 0
                && i + 1 < chars.len()
                && chars[i - 1].is_ascii_alphabetic()
                && chars[i + 1].is_ascii_alphabetic();
            let letter = match c {
                '@' | '＠' => Some('A'),
                '0' => Some('O'),
                '1' => Some('I'),
                '3' => Some('E'),
                '4' => Some('A'),
                '5' => Some('S'),
                '7' => Some('T'),
                _ => None,
            };
            match letter {
                Some(l) if between => {
                    changed = true;
                    // 前の文字が小文字なら小文字で (`St@rry` → `Starry`)。
                    if chars[i - 1].is_ascii_lowercase() { l.to_ascii_lowercase() } else { l }
                }
                _ => c,
            }
        })
        .collect();
    changed.then_some(out)
}

/// シリーズ名として当てる綴り全部 (名前そのもの + 文字に戻した綴り + 頭文字)。
///
/// カナの読み・略し方 (「リフラクション」「スタマス」) は綴りでは持たず、
/// [`crate::domain::phonetic`] が音の骨組みで当てる。
pub fn series_spellings(series: &str) -> Vec<String> {
    let mut out = vec![series.to_string()];
    out.extend(letter_spelling(series));
    out.extend(crate::domain::phonetic::initials(series));
    out
}

/// CD 名として当てる綴り全部 (名前そのもの + 文字に戻した綴り + 作品名を落とした名前の頭文字)。
pub fn cd_spellings(cd: &str, _series: Option<&str>) -> Vec<String> {
    let mut out = vec![cd.to_string()];
    out.extend(letter_spelling(cd));
    let short = crate::domain::cd_series_picker::cd_display_name(cd);
    out.extend(crate::domain::phonetic::initials(&short));
    out
}

/// 2 つ目以降の語から始まる名前 (`PJ: REFRAC7IONS` → `REFRAC7IONS` `REFRACTIONS`)。
/// 名前の途中の語から打っても「語の頭から打った」と見るため (照らす綴りには足さない。
/// 足すと「idolm@ster」が `THE IDOLM@STER` とちょうど同じになってしまう)。
pub fn word_starts(name: &str) -> Vec<String> {
    let mut out = Vec::new();
    for spelled in std::iter::once(name.to_string()).chain(letter_spelling(name)) {
        for w in crate::domain::phonetic::split_words(&spelled).iter().skip(1) {
            let at = w.as_ptr() as usize - spelled.as_ptr() as usize;
            out.push(spelled[at..].to_string());
        }
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn letters_written_as_symbols_or_digits() {
        assert_eq!(letter_spelling("PJ: REFRAC7IONS").as_deref(), Some("PJ: REFRACTIONS"));
        assert_eq!(letter_spelling("M@STER SPARKLE").as_deref(), Some("MASTER SPARKLE"));
        assert_eq!(letter_spelling("LIVE THE@TER").as_deref(), Some("LIVE THEATER"));
        assert_eq!(letter_spelling("315 St@rry").as_deref(), Some("315 Starry"));
        // 数字そのもの (両隣が英字でない) は戻さない。
        assert_eq!(letter_spelling("765PRO ALLSTARS"), None);
        assert_eq!(letter_spelling("SideM 10th"), None);
        assert_eq!(letter_spelling("M@STER SPARKLE2").as_deref(), Some("MASTER SPARKLE2"));
        assert_eq!(letter_spelling("蒼い鳥"), None);
    }

}
