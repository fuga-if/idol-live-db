//! 結果のシェア画像 (1 色の地のポスター) の色と、名前・題を折る所。
//!
//! 大きさと位置は各 OS が字の幅を測って決める。ここが決めるのは OS で差が出てはいけないもの:
//! 1 位の色から作る地・添え字・絵の無い枠の色と、どこで折ってよいか。

use crate::domain::color_engine::{first_valid_hex, hex_to_rgb, hsl_to_rgb, rel_lum, rgb_to_hsl, ThemeRgb, NEUTRAL_SEED};
use crate::domain::color_match::Rgb;

/// ポスターの色。字は白で固定。
#[derive(uniffi::Record, Clone, Copy, Debug, PartialEq)]
pub struct SharePosterColors {
    /// 地。1 位の色を、白い字が読める暗さまで落としたもの。
    pub ground: ThemeRgb,
    /// 票・順位・見出しの添え字。
    pub sub: ThemeRgb,
    /// 絵の無い候補の枠。
    pub tile: ThemeRgb,
}

/// 2 つに折る所の候補。`penalty` が小さいほど、ことばの切れ目として自然。
#[derive(uniffi::Record, Clone, Debug, PartialEq)]
pub struct SharePosterBreak {
    pub head: String,
    pub tail: String,
    pub penalty: f64,
}

/// 字の並びの、折ってよい所。
#[derive(uniffi::Record, Clone, Debug, PartialEq)]
pub struct SharePosterText {
    /// 2 行にするときの分け方。
    pub breaks: Vec<SharePosterBreak>,
    /// 3 行以上に折るときのかたまり (かたまりの中では折らない)。つなげると元の字に戻る。
    pub pieces: Vec<String>,
}

/// 地の明るさ (WCAG の相対輝度) の上限。白い字とのコントラストが 13 ほどになる。
const GROUND_LUM: f64 = 0.03;

pub fn share_poster_colors(seed: Option<&str>) -> SharePosterColors {
    let rgb = hex_to_rgb(first_valid_hex(&[seed]).unwrap_or(NEUTRAL_SEED));
    let ground = ground(rgb);
    SharePosterColors {
        ground: theme(ground),
        sub: theme(mix(lifted(rgb), 255.0, 0.66)),
        tile: theme(mix(ground, 255.0, 0.2)),
    }
}

/// 色みと鮮やかさを残したまま、暗くする。白・灰に近い色は灰のまま。
fn ground(rgb: Rgb) -> Rgb {
    let hsl = rgb_to_hsl(rgb);
    let spread = [rgb.r, rgb.g, rgb.b].iter().fold(0.0_f64, |m, v| m.max(*v))
        - [rgb.r, rgb.g, rgb.b].iter().fold(255.0_f64, |m, v| m.min(*v));
    let s = if hsl.s < 0.15 || spread < 15.0 { hsl.s.min(0.08) } else { (hsl.s * 0.75).clamp(0.42, 0.62) };
    let mut l = 0.4;
    while rel_lum(hsl_to_rgb(hsl.h, s, l)) > GROUND_LUM && l > 0.03 {
        l -= 0.004;
    }
    hsl_to_rgb(hsl.h, s, l)
}

/// 暗い色を、添え字の素になる明るさまで持ち上げる。
fn lifted(rgb: Rgb) -> Rgb {
    let mut c = rgb;
    for _ in 0..60 {
        if rel_lum(c) >= 0.16 {
            break;
        }
        let up = |v: f64| (v * 1.08 + 2.0).min(255.0);
        c = mix(Rgb { r: up(c.r), g: up(c.g), b: up(c.b) }, 255.0, 0.03);
    }
    c
}

fn mix(c: Rgb, to: f64, t: f64) -> Rgb {
    let m = |v: f64| v + (to - v) * t;
    Rgb { r: m(c.r), g: m(c.g), b: m(c.b) }
}

fn theme(c: Rgb) -> ThemeRgb {
    ThemeRgb { r: c.r / 255.0, g: c.g / 255.0, b: c.b / 255.0 }
}

#[derive(Clone, Copy, PartialEq)]
enum Kind {
    Hiragana,
    Katakana,
    Latin,
    /// 空白と記号。
    Mark,
    /// 漢字・ハングルなど。
    Other,
}

fn kind(c: char) -> Kind {
    match c {
        'ぁ'..='ん' => Kind::Hiragana,
        'ァ'..='ヶ' | 'ー' => Kind::Katakana,
        // 「M@STERPIECE」「Vol.2」は 1 語。
        c if c.is_ascii_alphanumeric() || "@'’&.".contains(c) => Kind::Latin,
        c if c.is_whitespace() || "・、。／/!！?？「」（）〜~".contains(c) => Kind::Mark,
        _ => Kind::Other,
    }
}

/// 行の頭に置かない字。
fn stays_with_previous(c: char) -> bool {
    "ー」』）)】、。，．・！？!?…〜ぁぃぅぇぉっゃゅょゎァィゥェォッャュョヮヵヶ々".contains(c)
        // 結合文字・異体字セレクタは前の字の一部。
        || matches!(c, '\u{0300}'..='\u{036F}' | '\u{3099}' | '\u{309A}' | '\u{200D}' | '\u{FE00}'..='\u{FE0F}')
}

/// 行の終わりに置かない字。
fn stays_with_next(c: char) -> bool {
    "「『（(【".contains(c)
}

pub fn share_poster_text(text: &str) -> SharePosterText {
    SharePosterText { breaks: breaks(text), pieces: pieces(text) }
}

fn breaks(text: &str) -> Vec<SharePosterBreak> {
    let chars: Vec<(usize, char)> = text.char_indices().collect();
    let mut out = Vec::new();
    for pair in chars.windows(2) {
        let ((_, a), (at, b)) = (pair[0], pair[1]);
        let (ka, kb) = (kind(a), kind(b));
        if (ka == Kind::Latin && kb == Kind::Latin) || stays_with_previous(b) || stays_with_next(a) {
            continue;
        }
        let (head, tail) = (text[..at].trim(), text[at..].trim());
        if head.is_empty() || tail.is_empty() {
            continue;
        }
        let penalty = if ka == Kind::Mark || kb == Kind::Mark || stays_with_next(b) {
            0.0
        } else if ka == Kind::Hiragana && kb != Kind::Hiragana {
            0.05
        } else if ka != kb && kb != Kind::Hiragana {
            0.1
        } else if ka == Kind::Katakana && kb == Kind::Katakana {
            // 「ハッピー / ミルフィーユ」のように、長音のあとは語の切れ目のことが多い。短い切れ端は作らない。
            let is_katakana = |c: &char| kind(*c) == Kind::Katakana;
            let before = head.chars().rev().take_while(is_katakana).count();
            let after = tail.chars().take_while(is_katakana).count();
            if a == 'ー' && before >= 3 && after >= 3 { 0.2 } else { 0.9 }
        } else {
            0.5
        };
        out.push(SharePosterBreak { head: head.to_string(), tail: tail.to_string(), penalty });
    }
    out
}

/// ひとかたまりにする漢字の続きの長さ。これより長い続き (中国語の題など) は 1 字ずつ折れるようにする。
const KANJI_RUN: usize = 5;

/// 英数の語・カタカナの続き・短い漢字の続きはひとかたまり、ほかは 1 字ずつ。行頭に置けない字は前に付ける。
fn pieces(text: &str) -> Vec<String> {
    let chars: Vec<char> = text.chars().collect();
    let is_word = |c: char| c.is_ascii_alphanumeric() || "@'’!.&".contains(c);
    let is_kana = |c: char| kind(c) == Kind::Katakana;
    let mut out: Vec<String> = Vec::new();
    let mut i = 0;
    while i < chars.len() {
        let start = i;
        let c = chars[i];
        let run = |from: usize, f: &dyn Fn(char) -> bool| chars[from..].iter().take_while(|c| f(**c)).count();
        if c.is_ascii_uppercase() && chars.get(i + 1).is_some_and(|n| is_kana(*n)) {
            // 「Kアリーナ」
            i += 1 + run(i + 1, &is_kana);
        } else if is_word(c) {
            i += run(i, &is_word);
        } else if c == '-' && run(i + 1, &|c| c != '-' && c != ' ') > 0
            && chars.get(i + 1 + run(i + 1, &|c| c != '-' && c != ' ')) == Some(&'-')
        {
            // 「-標-」
            i += 2 + run(i + 1, &|c| c != '-' && c != ' ');
        } else if is_kana(c) {
            i += run(i, &is_kana);
        } else {
            let is_kanji = |c: char| kind(c) == Kind::Other && !stays_with_next(c) && !stays_with_previous(c);
            let kanji = run(i, &is_kanji);
            // 長い続きの途中からは、まとめ直さない。
            let is_head = i == 0 || !is_kanji(chars[i - 1]);
            i += if is_head && (2..=KANJI_RUN).contains(&kanji) { kanji } else { 1 };
        }
        if chars.get(i) == Some(&' ') {
            i += 1;
        }
        let piece: String = chars[start..i].iter().collect();
        match out.last_mut() {
            Some(last)
                if !last.ends_with(' ')
                    && (stays_with_previous(c) || last.chars().last().is_some_and(stays_with_next)) =>
            {
                last.push_str(&piece)
            }
            _ => out.push(piece),
        }
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    fn rgb(c: ThemeRgb) -> Rgb {
        Rgb { r: c.r * 255.0, g: c.g * 255.0, b: c.b * 255.0 }
    }

    #[test]
    fn white_text_reads_on_every_ground() {
        for hex in ["#274079", "#47D7AC", "#FA7EB4", "#FFF98E", "#FBFAFA", "#000000", "#E22B30", "#F8AC5E"] {
            let c = share_poster_colors(Some(hex));
            let lum = rel_lum(rgb(c.ground));
            assert!(lum <= GROUND_LUM + 1e-9, "{hex}: {lum}");
            // 添え字も小さい字の基準 (4.5) を超える。
            let sub = (rel_lum(rgb(c.sub)) + 0.05) / (lum + 0.05);
            assert!(sub > 4.5, "{hex}: {sub}");
        }
        assert_eq!(share_poster_colors(None), share_poster_colors(Some("")));
    }

    #[test]
    fn ground_keeps_the_hue_and_grays_stay_gray() {
        let pink = rgb_to_hsl(rgb(share_poster_colors(Some("#FA7EB4")).ground));
        let seed = rgb_to_hsl(hex_to_rgb("#FA7EB4"));
        assert!((pink.h - seed.h).abs() < 1.0 && pink.s > 0.4);
        assert!(rgb_to_hsl(rgb(share_poster_colors(Some("#FBFAFA")).ground)).s <= 0.081);
    }

    fn best(text: &str) -> (String, String) {
        let b = share_poster_text(text).breaks;
        let b = b.iter().min_by(|a, b| a.penalty.total_cmp(&b.penalty)).unwrap();
        (b.head.clone(), b.tail.clone())
    }

    #[test]
    fn breaks_between_words_and_never_inside_latin() {
        assert_eq!(best("いつだって僕らは"), ("いつだって".into(), "僕らは".into()));
        assert_eq!(best("エミリー スチュアート").0, "エミリー");
        assert!(share_poster_text("ANNIVERSARY").breaks.is_empty() && share_poster_text("M@STERPIECE").breaks.is_empty());
        assert!(share_poster_text("グッドサイン(馬場このみ Ver.)").breaks.iter().any(|b| b.head == "グッドサイン" && b.penalty == 0.0));
        assert_eq!(best("ハッピーミルフィーユ").0, "ハッピー");
        assert!(share_poster_text("メタモルフォーゼ").breaks.iter().all(|b| b.penalty == 0.9));
        // 長音・小さいかな・閉じかっこで行を始めない。
        for b in share_poster_text("メタモルフォーゼ（仮）ッ").breaks {
            assert!(!"ォー）ッ".contains(b.tail.chars().next().unwrap()), "{b:?}");
        }
        assert!(share_poster_text("花").breaks.is_empty() && share_poster_text("").breaks.is_empty());
    }

    #[test]
    fn pieces_keep_words_whole_and_join_back() {
        for text in [
            "学園アイドルマスター LIVE TOUR -標- Kアリーナ横浜公演 FINAL",
            "THE IDOLM@STER CINDERELLA GIRLS 10th ANNIVERSARY",
            "「BRAND NEW FIELD」を、もう一度！？",
            "- -- ー ★♥︎",
            "",
        ] {
            assert_eq!(share_poster_text(text).pieces.concat(), text);
        }
        let p = share_poster_text("LIVE TOUR -標- Kアリーナ横浜公演").pieces;
        assert_eq!(p, ["LIVE ", "TOUR ", "-標- ", "Kアリーナ", "横浜公演"]);
        assert_eq!(share_poster_text("「春」だ。").pieces, ["「春」", "だ。"]);
        // 長い漢字の続きは途中で折れる。
        assert_eq!(share_poster_text("虛擬線下演唱會").pieces.len(), 7);
    }
}
