//! 英字の名前をカナで打ったときに当てる (読みの表を持たない)。
//!
//! 英字の名前 (`REFRAC7IONS` `STARLIGHT MASTER`) を、人は「リフラクション」「スターライトマスター」
//! と打つ。名前ごとに読みを書く代わりに、英字とカナの両方を**子音の並び** (音の骨組み) に直して
//! 照らす。英語の綴りをカタカナにするときの決まった崩れ方 (`tion` → ション、語末や子音の前の
//! `r` は伸ばし棒、`l` と `r` は同じ、`m` と `n` は同じ、`th` はサ行…) だけを全部の語に共通の
//! 規則として持つ。
//!
//! - 続けて打った読み: 名前の語の頭から、骨組みが前から一致する (「リフラクション」→
//!   `PJ: REFRAC7IONS` の `REFRACTIONS`、「スターライトマスター」→ `STARLIGHT MASTER`)
//! - 略し方: 続く語の頭を少しずつつないだ形 (「スタマス」→ STARLIGHT MASTER、「シンマス」→
//!   CINDERELLA MASTER)。`for` `the` のような短い語は飛ばしてよい (「ソンプリ」→ Song for Prism)
//! - 頭文字: 英字の語が 2 つ以上なら頭文字の綴りも名前の綴りに足す (`LTP` `SSR` `MA2`)。
//!   こちらは文字の綴りなので、ほかの綴りと同じ照合にそのまま渡す ([`initials`])
//!
//! 骨組みは母音を落とすので緩い。だから当てるのは**カナだけで打った語**だけで、相手も名前の
//! 英字の語だけ (日本語の名前どうしは文字で照らせる)。何件に当たったら取るかは呼ぶ側が決める。
//!
//! 母音で始まる英字の語 (`EMBER` `ILLUMINATION`) は、カタカナでも母音で始まる (エンバー・
//! イルミネーション)。だからその語に当てる切れは、カナでも母音の字 (ア行・ヤ行・ワ) の直後から
//! 始まっていなければならない。これが無いと「ミリシタ」が「ミ + リシタ」で `EMBER LAST` の
//! 略し方に当たる。

use crate::domain::text_search_index::MatchTier;

/// 骨組みの 1 音。
type Sound = u8;

/// 続けて打った読みとして当てるのに要る音の数 (「りふら」= R F R)。
const MIN_RUN_SOUNDS: usize = 3;

/// 略し方では飛ばしてよい語 (英語の機能語)。
const SKIPPABLE: [&str; 9] = ["the", "of", "for", "a", "an", "and", "to", "in", "on"];

/// 名前の英字の語の骨組み。
#[derive(Debug, Clone, Default)]
pub struct PhoneticName {
    /// 英字の語ごと。日本語の語・数字の語は `None` (続けた読みの区切り)。
    words: Vec<Option<Word>>,
}

#[derive(Debug, Clone)]
struct Word {
    sounds: Vec<Sound>,
    skippable: bool,
    letters: usize,
    /// 母音の字で始まる語か (`ember` `illumination`)。
    vowel_head: bool,
}

/// 打った語の骨組み。カナだけの語でなければ `None` (当てない)。
#[derive(Debug, Clone)]
pub struct PhoneticNeedle(Option<NeedleSounds>);

#[derive(Debug, Clone)]
struct NeedleSounds {
    sounds: Vec<Sound>,
    /// 音ごとに、その音の前 (1 つ前の音との間) に母音の字があったか (「エン」の N は真、「ミ」の N は偽)。
    vowel_before: Vec<bool>,
}

impl PhoneticNeedle {
    /// 畳む前の打った語から。カナ (と長音) だけで、骨組みが [`MIN_RUN_SOUNDS`] 音以上のときだけ。
    pub fn new(text: &str) -> Self {
        let folded = imas_text_fold::fold(text);
        if folded.is_empty() || !folded.chars().all(is_kana) {
            return Self(None);
        }
        let mut sounds: Vec<Sound> = Vec::new();
        let mut vowel_before: Vec<bool> = Vec::new();
        let mut vowel = false;
        for c in folded.chars() {
            let s = kana_sounds(c);
            if s.is_empty() {
                vowel |= is_vowel_kana(c);
                continue;
            }
            for (k, x) in s.into_iter().enumerate() {
                sounds.push(x);
                vowel_before.push(k == 0 && vowel);
            }
            vowel = false;
        }
        Self((distinct_len(&sounds) >= MIN_RUN_SOUNDS).then_some(NeedleSounds { sounds, vowel_before }))
    }

    pub fn is_some(&self) -> bool {
        self.0.is_some()
    }
}

impl PhoneticName {
    pub fn new(name: &str) -> Self {
        let spelled = crate::domain::name_spellings::letter_spelling(name).unwrap_or_else(|| name.to_string());
        let words = split_words(&spelled)
            .into_iter()
            .map(|w| {
                let lower = w.to_ascii_lowercase();
                (w.chars().all(|c| c.is_ascii_alphabetic())).then(|| Word {
                    sounds: english_sounds(&lower),
                    skippable: SKIPPABLE.contains(&lower.as_str()),
                    letters: lower.len(),
                    vowel_head: lower.starts_with(['a', 'e', 'i', 'o', 'u']),
                })
            })
            .collect();
        Self { words }
    }

    /// 打った読みがこの名前に当たるか。名前の英字の語を全部読み切っていれば `Exact`
    /// (「スターライトマスター」→ `STARLIGHT MASTER`)、語の頭から当たれば `Prefix`。
    pub fn tier(&self, needle: &PhoneticNeedle) -> Option<MatchTier> {
        let nd = needle.0.as_ref()?;
        let n = nd.sounds.as_slice();
        let all_english = !self.words.is_empty() && self.words.iter().all(Option::is_some);
        if all_english {
            let joined: Vec<Sound> = self.words.iter().flatten().flat_map(|w| w.sounds.iter().copied()).collect();
            let head_ok = self.words.first().and_then(Option::as_ref).is_some_and(|w| starts_alike(w, nd, 0));
            if head_ok && matched_len(&joined, n) == Some(joined.len()) {
                return Some(MatchTier::Exact);
            }
        }
        self.starts()
            .any(|w| self.run_from(w, nd) || self.abbreviation_from(w, nd))
            .then_some(MatchTier::Prefix)
    }

    /// 照らし始めてよい語。名前の頭の語だけ (途中の語から照らすと、母音を落とした骨組みは
    /// 偶然の一致が多い:「アニメシリーズ」が `MONTHLY THEME SONG` に当たる)。頭が `PJ:` の
    /// ような 3 文字までの英字の語なら、次の語からも。
    fn starts(&self) -> impl Iterator<Item = usize> + '_ {
        let short_head = self.words.first().is_some_and(|w| w.as_ref().is_some_and(|w| w.letters <= 3));
        0..if short_head { 2.min(self.words.len()) } else { 1.min(self.words.len()) }
    }

    /// 語 `w` から続けて (語をまたいでよい) 骨組みが前から一致するか。
    fn run_from(&self, w: usize, nd: &NeedleSounds) -> bool {
        let needle = nd.sounds.as_slice();
        let mut joined: Vec<Sound> = Vec::new();
        for word in &self.words[w..] {
            match word {
                Some(word) => joined.extend(&word.sounds),
                None => break,
            }
        }
        match self.words[w].as_ref() {
            Some(x) if !joined.is_empty() && !x.sounds.is_empty() && starts_alike(x, nd, 0) => consumes_all(&joined, needle),
            _ => false,
        }
    }

    /// 語 `w` から、続く語の頭を 1 音以上ずつつないで打った形か (語は 2 つ以上)。
    fn abbreviation_from(&self, w: usize, nd: &NeedleSounds) -> bool {
        // (語の位置, 打った骨組みの位置, 使った語の数) を前から辿る。
        fn go(words: &[Option<Word>], w: usize, nd: &NeedleSounds, at: usize, used: usize) -> bool {
            let needle = nd.sounds.as_slice();
            if at == needle.len() {
                return used >= 2;
            }
            let Some(Some(word)) = words.get(w) else { return false };
            // 飛ばせる語は飛ばしてよい (頭で飛ばさない)。
            if word.skippable && used > 0 && go(words, w + 1, nd, at, used) {
                return true;
            }
            if word.sounds.is_empty() || !starts_alike(word, nd, at) {
                return false;
            }
            // この語の頭に、打った骨組みの at から何音か当てる (重なった音は 1 つと見る)。
            for take in 1..=needle.len() - at {
                if prefix_matches(&word.sounds, &needle[at..at + take])
                    && go(words, w + 1, nd, at + take, used + 1)
                {
                    return true;
                }
            }
            false
        }
        go(&self.words, w, nd, 0, 0)
    }
}

/// 打った骨組みの `at` から当てる切れが、語の頭と同じく母音で始まるか (母音で始まる語だけ見る)。
fn starts_alike(word: &Word, nd: &NeedleSounds, at: usize) -> bool {
    !word.vowel_head || nd.vowel_before.get(at).copied().unwrap_or(false)
}

/// `needle` を全部使い切って、`target` の頭と一致するか (同じ音が続くのは 1 つと見る)。
fn consumes_all(target: &[Sound], needle: &[Sound]) -> bool {
    prefix_matches(target, needle)
}

/// `needle` の全部が `target` の頭に当たるか。名前の側で同じ音が続くのは 1 つと見る
/// (「ミリオン」N R N と `million` N R R N)。打った側の続いた音は飛ばさない
/// (「シンマス」S N N S を `SUNSHINE` S N S N に当てない)。
fn prefix_matches(target: &[Sound], needle: &[Sound]) -> bool {
    matched_len(target, needle).is_some()
}

/// [`prefix_matches`] の当たった `target` の長さ (後ろに続く同じ音も読み切ったと見る)。
fn matched_len(target: &[Sound], needle: &[Sound]) -> Option<usize> {
    let (mut i, mut j) = (0, 0);
    while i < needle.len() {
        if j < target.len() && needle[i] == target[j] {
            i += 1;
            j += 1;
        } else if j > 0 && j < target.len() && target[j] == target[j - 1] {
            j += 1;
        } else {
            return None;
        }
    }
    while j > 0 && j < target.len() && target[j] == target[j - 1] {
        j += 1;
    }
    Some(j)
}

/// 続いた同じ音を 1 つと数えた長さ。
fn distinct_len(sounds: &[Sound]) -> usize {
    sounds.iter().enumerate().filter(|(i, s)| *i == 0 || sounds[i - 1] != **s).count()
}

/// 頭から続く英数字の語のうち英字の語が 2 つ以上あれば、その頭文字 (`LIVE THE@TER PERFORMANCE`
/// → `LTP`、`MASTER ARTIST 4 01 天海春香` → `MA401`)。数字だけの語はそのまま続ける。
pub fn initials(name: &str) -> Option<String> {
    let spelled = crate::domain::name_spellings::letter_spelling(name).unwrap_or_else(|| name.to_string());
    let words: Vec<&str> = split_words(&spelled).into_iter().take_while(|w| w.is_ascii()).collect();
    let alpha = words.iter().filter(|w| w.chars().all(|c| c.is_ascii_alphabetic())).count();
    if alpha < 2 {
        return None;
    }
    let mut out = String::new();
    for w in &words {
        if w.chars().all(|c| c.is_ascii_digit()) {
            out.push_str(w);
        } else if let Some(c) = w.chars().next().filter(char::is_ascii_alphabetic) {
            out.push(c.to_ascii_uppercase());
        }
    }
    Some(out)
}

/// 語に分ける (空白・記号で。`@` は文字に戻してあるので語の中)。
pub fn split_words(name: &str) -> Vec<&str> {
    name.split(|c: char| !(c.is_alphanumeric() || c == '\''))
        .map(|w| w.trim_matches('\''))
        .filter(|w| !w.is_empty())
        .collect()
}

/// 母音・半母音の字 (畳んだ後のひらがな。小書きの字は前の字の一部なので数えない)。
fn is_vowel_kana(c: char) -> bool {
    matches!(c, 'あ' | 'い' | 'う' | 'え' | 'お' | 'や' | 'ゆ' | 'よ' | 'わ' | 'を')
}

fn is_kana(c: char) -> bool {
    ('\u{3041}'..='\u{3096}').contains(&c) || ('\u{30A1}'..='\u{30FA}').contains(&c) || c == 'ー'
}

/// カナ 1 字の骨組み (母音・半母音・長音・促音は音を持たない)。
fn kana_sounds(c: char) -> Vec<Sound> {
    // カタカナはひらがなに寄せる。
    let h = if ('\u{30A1}'..='\u{30F6}').contains(&c) { char::from_u32(c as u32 - 0x60).unwrap_or(c) } else { c };
    let s: &[Sound] = match h {
        'か' | 'き' | 'く' | 'け' | 'こ' => b"K",
        'が' | 'ぎ' | 'ぐ' | 'げ' | 'ご' => b"G",
        'さ' | 'し' | 'す' | 'せ' | 'そ' | 'ざ' | 'じ' | 'ず' | 'ぜ' | 'ぞ' | 'ぢ' | 'づ' => b"S",
        'た' | 'ち' | 'て' | 'と' => b"T",
        'つ' => b"TS",
        'だ' | 'で' | 'ど' => b"D",
        'な' | 'に' | 'ぬ' | 'ね' | 'の' | 'ん' | 'ま' | 'み' | 'む' | 'め' | 'も' => b"N",
        'は' | 'ひ' | 'へ' | 'ほ' => b"H",
        'ふ' => b"F",
        'ば' | 'び' | 'ぶ' | 'べ' | 'ぼ' | 'ゔ' => b"B",
        'ぱ' | 'ぴ' | 'ぷ' | 'ぺ' | 'ぽ' => b"P",
        'ら' | 'り' | 'る' | 'れ' | 'ろ' => b"R",
        _ => b"",
    };
    s.to_vec()
}

fn is_vowel(c: u8) -> bool {
    matches!(c, b'a' | b'e' | b'i' | b'o' | b'u' | b'y')
}

/// 英字の語 (小文字) の骨組み。カタカナにするときの崩れ方に寄せる。
fn english_sounds(w: &str) -> Vec<Sound> {
    let b = w.as_bytes();
    let mut out = Vec::new();
    let mut i = 0;
    let at = |k: usize| b.get(k).copied();
    while i < b.len() {
        let rest = &b[i..];
        let next = at(i + 1);
        if rest.starts_with(b"tion") || rest.starts_with(b"sion") {
            out.extend(b"SN");
            i += 4;
            continue;
        }
        if rest.starts_with(b"ture") {
            out.push(b'T');
            i += 4;
            continue;
        }
        let two: Option<&[u8]> = match rest.get(..2) {
            Some(b"ph") => Some(b"F"),
            Some(b"th") | Some(b"sh") => Some(b"S"),
            Some(b"ch") => Some(b"T"),
            Some(b"ck") | Some(b"qu") => Some(b"K"),
            Some(b"gh") => Some(b""),
            Some(b"wh") => Some(b"H"),
            Some(b"kn") if i == 0 => Some(b"N"),
            _ => None,
        };
        if let Some(s) = two {
            out.extend(s);
            i += 2;
            continue;
        }
        let c = b[i];
        match c {
            b'a' | b'e' | b'i' | b'o' | b'u' | b'y' | b'w' => {}
            b'c' => out.push(if matches!(next, Some(b'e' | b'i' | b'y')) { b'S' } else { b'K' }),
            b'g' => out.push(if matches!(next, Some(b'e' | b'y')) { b'S' } else { b'G' }),
            b'x' => out.extend(b"KS"),
            b'q' | b'k' => out.push(b'K'),
            b'l' => out.push(b'R'),
            // 母音の前の r だけが音になる (語末・子音の前は伸ばし棒: MASTER → マスター)。
            b'r' => {
                if next.is_some_and(is_vowel) {
                    out.push(b'R');
                }
            }
            b'm' | b'n' => out.push(b'N'),
            b'v' | b'b' => out.push(b'B'),
            b'z' | b'j' | b's' => out.push(b'S'),
            b'p' => out.push(b'P'),
            b'f' => out.push(b'F'),
            b'h' => out.push(b'H'),
            b'd' => out.push(b'D'),
            b't' => out.push(b'T'),
            _ => {}
        }
        i += 1;
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    fn hits(name: &str, typed: &str) -> bool {
        PhoneticName::new(name).tier(&PhoneticNeedle::new(typed)).is_some()
    }

    #[test]
    fn katakana_reading_of_english_names() {
        for (name, typed) in [
            ("PJ: REFRAC7IONS", "リフラクションズ"),
            ("PJ: REFRAC7IONS", "リフラクション"),
            ("PJ: REFRAC7IONS", "りふら"),
            ("STARLIGHT MASTER", "スターライトマスター"),
            ("LIVE THE@TER HARMONY", "ライブシアターハーモニー"),
            ("CINDERELLA MASTER", "シンデレラマスター"),
            ("MILLION THE@TER GENERATION", "ミリオンシアタージェネレーション"),
            ("MILLION ANIMATION THE@TER", "ミリオンアニメ"),
            ("COLORFUL FE@THERS", "カラフルフェザーズ"),
            ("BRILLI@NT WING", "ブリリアントウイング"),
            ("EMBER LAST", "エンバーラスト"),
            ("ILLUMINATION STARS", "イルミネーションスターズ"),
            ("ALSTROEMERIA", "アルストロメリア"),
        ] {
            assert!(hits(name, typed), "{typed} → {name}");
        }
    }

    #[test]
    fn fan_abbreviations() {
        for (name, typed) in [
            ("STARLIGHT MASTER", "スタマス"),
            ("CINDERELLA MASTER", "シンマス"),
            ("Song for Prism", "ソンプリ"),
        ] {
            assert!(hits(name, typed), "{typed} → {name}");
        }
    }

    #[test]
    fn unrelated_names_and_non_kana_do_not_hit() {
        assert!(!hits("PJ: REFRAC7IONS", "リフレイン"));
        assert!(!hits("STARLIGHT MASTER", "シンデレラ"));
        // 名前の途中の語からは照らさない。
        assert!(!hits("P@SSION CHALLENGE MONTHLY THEME SONG", "アニメシリーズ"));
        assert!(!hits("LIVE THE@TER PERFORMANCE", "パフォーマンス"));
        // 短すぎる読み・英字の打鍵は骨組みで照らさない (文字の照合がある)。
        assert!(!hits("PJ: REFRAC7IONS", "りふ"));
        assert!(!hits("PJ: REFRAC7IONS", "refrac"));
        // 日本語の語は骨組みで照らさない。
        assert!(!hits("ガールズ・イン・ザ・フロンティア", "ガールズ"));
        // 母音で始まる語には、母音で始まらない切れを当てない (「ミ + リシタ」で EMBER LAST にしない)。
        assert!(!hits("EMBER LAST", "ミリシタ"));
    }

    #[test]
    fn initials_of_english_names() {
        assert_eq!(initials("LIVE THE@TER PERFORMANCE").as_deref(), Some("LTP"));
        assert_eq!(initials("SPECIAL SOLO RECORDS").as_deref(), Some("SSR"));
        assert_eq!(initials("MASTER ARTIST 2").as_deref(), Some("MA2"));
        assert_eq!(initials("CANVAS"), None);
        assert_eq!(initials("MASTER ARTIST 4 01 天海春香").as_deref(), Some("MA401"));
        assert_eq!(initials("蒼い鳥 MASTER ARTIST"), None);
    }
}
