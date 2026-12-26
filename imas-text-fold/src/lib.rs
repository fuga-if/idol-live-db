//! ImasLiveDB の検索照合で使う、文字の畳み込み規則の**唯一の実体**。
//!
//! `imas-core` (iOS / Android) と、ブラウザで動く wasm の両方がここを呼ぶ。
//! 畳み方が 1 箇所でも分かれると「iOS では当たって Android では当たらない」という形で、
//! そのまま使う人にとっての不具合になる。規則を変えるときは必ずここから変えること。
//!
//! 畳むもの:
//! - **大文字小文字**、**ひらがな↔カタカナ**、**単独の濁点・半濁点の合成**
//! - **全角英数記号 → 半角** (U+FF01〜FF5E)、**半角カナ → 全角**
//! - **空白と記号は無視する** (`GO MY WAY！！` と `GO MY WAY!!`、`IDOLM＠STER` と
//!   `idolm@ster`、`菊地 真` と `菊地真` を同じものとして当てる。記号の範囲は [`is_ignorable`])
//!
//! 畳まないもの: 濁点の有無そのもの (`ラブ` と `ラフ` は別の曲) と長音 `ー`
//! (`ハモニー` と `ハーモニー` は別)。
//!
//! **例外: 歌詞検索はこの規則を使っていない** (Q-06 で「変えない・記録だけする」と決めた)。
//! 歌詞本文はサーバ (D1) にしか無く、Worker の `normalizeForSearch`
//! (`imas-live-api/src/routes/lyrics.ts`) が別に畳む。向きが逆で、ここはカタカナ→ひらがな、
//! あちらはひらがな→カタカナ。あちらは全角英数→半角も畳み、濁点の合成はしない。
//! 転置索引 (body_norm と gram 表) がその向きで組まれているので、揃えるなら索引の
//! 全再構築とセットになる。検索語をこちらで畳んでからサーバへ渡さないこと
//! (あちらが畳み直すので当たりは変わらないが、二重に畳む前提が生まれる)。
//!
//! 依存は無い (std のみ)。`wasm32-unknown-unknown` にそのまま乗る前提なので、
//! ここに crate 依存を足さないこと。
//!
//! 緩めるときは [`fold_with_offsets`] (ハイライトの範囲) も同じ規則で動くことを確かめること。
//! 判定と表示で規則がズレると、索引が拾わなかった箇所に色が付いたり、
//! 一致しているのに説明が出なかったりする。

/// 索引側・検索語側の両方をこれに通す。
///
/// 原本 Swift の `String.lowercased()` と同じ「文脈を見ない」小文字化に、
/// かなの畳みと濁点の合成を重ねたもの (`imas-core` では `fold_lowercase` という名前だった)。
///
/// `str::to_lowercase` を使わないのは、Unicode SpecialCasing の Final_Sigma
/// 文脈規則を適用して語末の Σ (U+03A3) を ς に畳んでしまうから。原本 Swift は
/// 無条件写像のみで Σ→σ 固定なので、そのままだと "ΑΣ" が "ας" に畳まれて
/// 検索語 "σ" を外す等、旧アプリと当たり方が非対称になる (移植時の差分ファズで
/// 不一致は全て U+03A3 絡みのこの規則差だった)。`char::to_lowercase` は
/// 無条件の全小文字化写像 (U+0130 → "i\u{307}" の 1:N 展開含む) で Swift と一致する。
#[inline]
pub fn fold(text: &str) -> String {
    let mut out = String::with_capacity(text.len());
    // 直前の文字は変数で持つ。`out.chars().next_back()` で取り直すと 1 文字ごとに
    // 逆方向 UTF-8 デコードが走り、実測ではそこが支配的だった (3,154 曲の走査で 1.4ms 差)。
    let mut prev: Option<char> = None;
    for ch in text.chars().flat_map(fold_char) {
        match prev.and_then(|p| compose_voiced_mark(p, ch)) {
            Some(composed) => {
                out.pop();
                out.push(composed);
                prev = Some(composed);
            }
            None => {
                out.push(ch);
                prev = Some(ch);
            }
        }
    }
    out
}

/// 1 文字を畳んだ文字列 (0 文字以上)。`fold` と `fold_with_offsets` が同じ規則を通る唯一の口。
///
/// 順番に意味がある: 全角→半角と半角カナ→全角を先に済ませてから小文字化・かなの寄せを掛け、
/// 最後に無視する文字を落とす (全角の `！` は半角の `!` にしてから落とす)。
#[inline]
fn fold_char(ch: char) -> impl Iterator<Item = char> {
    widen(ch)
        .to_lowercase()
        .map(fold_kana)
        .filter(|c| !is_ignorable(*c))
}

/// 全角英数記号を半角に、半角カナを全角に寄せる (1 文字 → 1 文字)。
///
/// 半角カナの濁点 `ﾞ` / 半濁点 `ﾟ` は結合文字 (U+3099 / U+309A) にする。直前のかなとの
/// 合成は [`compose_voiced_mark`] が受け持つので、`ｶﾞ` は `が` に、`ｶ` 単独は `か` になる
/// (濁点の有無は区別したまま)。
#[inline]
fn widen(ch: char) -> char {
    match ch as u32 {
        // 全角 ASCII (！〜～)。並びが ASCII と平行なので差を引くだけ。
        0xFF01..=0xFF5E => char::from_u32(ch as u32 - 0xFEE0).unwrap_or(ch),
        0xFF61..=0xFF9F => HALFWIDTH_KANA[(ch as u32 - 0xFF61) as usize],
        _ => ch,
    }
}

/// U+FF61〜U+FF9F (半角の句読点・カナ) の全角。並びが JIS の順で Unicode の全角と平行していない
/// ので表で持つ。
const HALFWIDTH_KANA: [char; 63] = [
    '。', '「', '」', '、', '・', 'ヲ', 'ァ', 'ィ', 'ゥ', 'ェ', 'ォ', 'ャ', 'ュ', 'ョ', 'ッ', //
    'ー', 'ア', 'イ', 'ウ', 'エ', 'オ', 'カ', 'キ', 'ク', 'ケ', 'コ', 'サ', 'シ', 'ス', 'セ', 'ソ', //
    'タ', 'チ', 'ツ', 'テ', 'ト', 'ナ', 'ニ', 'ヌ', 'ネ', 'ノ', 'ハ', 'ヒ', 'フ', 'ヘ', 'ホ', //
    'マ', 'ミ', 'ム', 'メ', 'モ', 'ヤ', 'ユ', 'ヨ', 'ラ', 'リ', 'ル', 'レ', 'ロ', 'ワ', 'ン', //
    '\u{3099}', '\u{309A}',
];

/// 照合で無視する文字 (空白と記号)。
///
/// 曲名・ライブ名は記号の書き方が揺れる (`！！` と `!!`、`＠` と `@`、`☆` の有無、
/// `’` と `'`)。人は記号まで合わせて打たないので、両側から落として当てる。
///
/// 落とさないもの:
/// - 長音 `ー` (U+30FC) と波ダッシュ以外のかな記号。`ー` は表記の弁別に効く (`ハモニー` ≠ `ハーモニー`)
/// - 濁点の結合文字 (U+3099 / U+309A)。直前のかなと合成する
/// - `々` `〆` `〇` (U+3005〜U+3007)。文字として読む
#[inline]
pub fn is_ignorable(ch: char) -> bool {
    if ch.is_whitespace() || ch.is_ascii_punctuation() {
        return true;
    }
    matches!(ch as u32,
        // Latin-1 の記号 (¡ « » · ¿ ´ ¨ など。数字・序数標識・µ・分数は除く) と × ÷
        0xA1..=0xA9 | 0xAB..=0xB1 | 0xB4 | 0xB6..=0xB8 | 0xBB | 0xBF | 0xD7 | 0xF7
        // 一般句読点 (– — ‘ ’ “ ” … ‥ ※ ‼ ⁉ など)
        | 0x2010..=0x205E
        // 矢印 (↑↑ など)
        | 0x2190..=0x21FF
        // その他の記号・装飾記号 (☆ ★ ♡ ♥ ♪ ✨ ❤ など)
        | 0x2600..=0x27BF
        // 全角の句読点・括弧 (、。「」『』【】〜 など)。々〆〇 は除く
        | 0x3001..=0x3004 | 0x3008..=0x303F
        // 中黒 (・) と ゠
        | 0x30A0 | 0x30FB
        // 全角の括弧の残り (｟｠)
        | 0xFF5F..=0xFF60
    )
}

/// 単独の濁点・半濁点を直前のかなに合成する (か + ゛ → が)。合成できなければ None。
///
/// 濁点付きのかなには合成済み (NFC: が U+304C) と分解済み (NFD: か + U+3099) の
/// 2 つの表し方がある。バイト列で比べる以上、片方だけでは当たらない。
/// 実データにも 1 曲・1 ライブ紛れていて、**自分の名前で検索できない**状態だった。
/// データを直しても、アプリ内編集や貼り付けで再び入ってくるのでここで吸収する。
///
/// 表を持たずに済むのは、ひらがなが濁点の有無で連続して並んでいるため
/// (か U+304B → が U+304C → 半濁点は は行のみ +2)。`fold_kana` の後に呼ぶ前提。
#[inline]
fn compose_voiced_mark(base: char, mark: char) -> Option<char> {
    const DAKUTEN: char = '\u{3099}';
    const HANDAKUTEN: char = '\u{309A}';
    let voiced = |c: char| char::from_u32(c as u32 + 1);
    let semi = |c: char| char::from_u32(c as u32 + 2);
    match (base, mark) {
        // う゛ = ゔ だけ並びから外れる。
        ('\u{3046}', DAKUTEN) => Some('\u{3094}'),
        // か行 さ行 た行 は行 (清音は 2 つおき / は行は 3 つおきに並ぶ)。
        ('\u{304B}'..='\u{3062}', DAKUTEN) if (base as u32 - 0x304B).is_multiple_of(2) => voiced(base),
        ('\u{3064}'..='\u{3068}', DAKUTEN) if (base as u32 - 0x3064).is_multiple_of(2) => voiced(base),
        ('\u{306F}'..='\u{307B}', DAKUTEN) if (base as u32 - 0x306F).is_multiple_of(3) => voiced(base),
        ('\u{306F}'..='\u{307B}', HANDAKUTEN) if (base as u32 - 0x306F).is_multiple_of(3) => semi(base),
        _ => None,
    }
}

/// カタカナをひらがなへ畳む (1 文字 → 1 文字、UTF-8 では 3 バイト → 3 バイト)。
///
/// 範囲は U+30A1..=U+30F6 だけ。`ー` (U+30FC) と `・` (U+30FB) は対応するひらがなが
/// 無いうえ、`ー` は表記の一部として弁別に効くので触らない。
/// `ヷヸヹヺ` (U+30F7..=U+30FA) も対応が無いのでそのまま。
#[inline]
pub fn fold_kana(ch: char) -> char {
    if ('\u{30A1}'..='\u{30F6}').contains(&ch) {
        char::from_u32(ch as u32 - 0x60).unwrap_or(ch)
    } else {
        ch
    }
}

/// 畳んだバイト列と、その各バイトが元の文字列のどこから来たかの対応表。
///
/// ハイライトは**元の文字列**の範囲を必要とするが、照合は畳んだ列で行う。
/// 小文字化には 1 文字が 2 文字に開くもの (U+0130 → "i\u{307}") があるので、
/// 畳んだ位置をそのまま元の位置として使うとずれる。畳みながら対応を記録しておく。
#[inline]
pub fn fold_with_offsets(text: &str) -> (Vec<u8>, Vec<usize>, Vec<usize>) {
    let mut bytes = Vec::with_capacity(text.len());
    let mut starts = Vec::with_capacity(text.len());
    let mut ends = Vec::with_capacity(text.len());
    let mut buf = [0u8; 4];
    for (offset, ch) in text.char_indices() {
        let end = offset + ch.len_utf8();
        // 無視する文字は何も積まない (対応表にも載らない)。範囲は当たった両端の文字から
        // 取るので、間に挟まった記号 (`M@S` の `@`) はそのまま範囲に含まれる。
        for folded in fold_char(ch) {
            // 直前の文字と合成できるなら、積んだ 1 文字ぶんを差し替える。
            // 元の 2 文字ぶんを覆うので、始まりは前の文字のまま・終わりだけ伸ばす。
            if let Some(composed) = last_char(&bytes).and_then(|prev| compose_voiced_mark(prev, folded)) {
                let previous = prev_char_len(&bytes);
                let start = starts[bytes.len() - previous];
                bytes.truncate(bytes.len() - previous);
                starts.truncate(bytes.len());
                ends.truncate(bytes.len());
                for _ in composed.encode_utf8(&mut buf).bytes() {
                    starts.push(start);
                    ends.push(end);
                }
                bytes.extend_from_slice(composed.encode_utf8(&mut buf).as_bytes());
                continue;
            }
            for _ in folded.encode_utf8(&mut buf).bytes() {
                starts.push(offset);
                ends.push(end);
            }
            bytes.extend_from_slice(folded.encode_utf8(&mut buf).as_bytes());
        }
    }
    (bytes, starts, ends)
}

/// 積んだバイト列の末尾 1 文字 (合成できるか見るため)。
#[inline]
fn last_char(bytes: &[u8]) -> Option<char> {
    std::str::from_utf8(bytes).ok()?.chars().next_back()
}

/// 積んだバイト列の末尾 1 文字のバイト数。
#[inline]
fn prev_char_len(bytes: &[u8]) -> usize {
    last_char(bytes).map_or(0, char::len_utf8)
}

/// 素朴な部分列探索。
///
/// UTF-8 は先頭バイトと継続バイトの範囲が重ならないので、バイト列としての一致が
/// そのまま文字列としての一致になる (途中のバイトから始まる偽の一致が起きない)。
/// 検索語は数文字なので Boyer-Moore 等を持ち込む必要はない。
pub fn contains(haystack: &[u8], needle: &[u8]) -> bool {
    find(haystack, needle).is_some()
}

/// `contains` の位置を返す版。ハイライトの範囲を出すのに要る。
#[inline]
pub fn find(haystack: &[u8], needle: &[u8]) -> Option<usize> {
    // 空の検索語はここでは None (「絞り込まない」の判定は matches 側の責務)。
    let &first = needle.first()?;
    if haystack.len() < needle.len() {
        return None;
    }
    let last = haystack.len() - needle.len();
    // 先頭バイトで足切りしてから残りを比べる (原本 Swift 実装と同じ形)。
    (0..=last).find(|&i| haystack[i] == first && &haystack[i..i + needle.len()] == needle)
}


#[cfg(test)]
mod tests {
    use super::*;

    // これらは `imas-core` の `text_search_index` にも同じ規則のテストがある。
    // 二重に持っているのは、この crate だけを wasm 向けに触ったときにも
    // 規則が自力で守られるようにするため (`imas-core` を通さずに壊せてしまうと、
    // 「唯一の実体」という位置づけが崩れる)。

    // --- 大文字小文字 ---

    #[test]
    fn folds_final_sigma_unconditionally_like_swift() {
        // 語末 Σ も σ に畳む。`str::to_lowercase` は Final_Sigma 規則で ς にしてしまう。
        assert_eq!(fold("ΑΣ"), "ασ");
        assert_eq!(fold("ΣΣ"), "σσ");
        // 小文字 ς はどちらの写像でも不変 (ς で入力された曲名はそのまま当たる)。
        assert_eq!(fold("ς"), "ς");
    }

    #[test]
    fn expands_one_to_many_lowercase_mappings() {
        // U+0130 (İ) → "i" + U+0307 (結合ドット)。1:N 展開を潰さない。
        assert_eq!(fold("İ"), "i\u{307}");
        assert_eq!(fold("ẞ"), "ß");
        assert_eq!(fold("HARUKA"), "haruka");
    }

    // --- かな ---

    #[test]
    fn katakana_folds_to_hiragana() {
        assert_eq!(fold("オネガイ"), "おねがい");
        assert_eq!(fold_kana('ア'), 'あ');
        assert_eq!(fold_kana('ヶ'), 'ゖ'); // 範囲の端 (U+30F6)
        assert_eq!(fold_kana('ァ'), 'ぁ'); // 範囲の端 (U+30A1)
    }

    #[test]
    fn marks_without_a_hiragana_counterpart_are_left_alone() {
        // ー (U+30FC) は対応するひらがなが無く、表記の弁別に効く。
        assert_eq!(fold("ハーモニー"), "はーもにー");
        // ヷヸヹヺ (U+30F7..=U+30FA) も対応が無いのでそのまま。
        assert_eq!(fold("ヷ"), "ヷ");
    }

    // --- 濁点・半濁点の合成 ---

    #[test]
    fn decomposed_dakuten_composes_into_the_precomposed_form() {
        // NFD で入ってきた濁点を NFC 相当に畳む (実データに紛れていて、
        // 自分の名前で検索できない状態になっていた)。
        assert_eq!(fold("ムケ\u{3099}ンタ\u{3099}イ"), "むげんだい");
        assert_eq!(fold("ハ\u{309A}ステル"), "ぱすてる");
        assert_eq!(fold("う\u{3099}"), "ゔ"); // 並びから外れる 1 件
    }

    #[test]
    fn only_kana_that_take_a_dakuten_are_composed() {
        // あ に濁点は付かない。
        assert_eq!(fold("あ\u{3099}"), "あ\u{3099}");
        // か行に半濁点は無い。
        assert_eq!(fold("カ\u{309A}"), "か\u{309A}");
        // は行だけが半濁点を取る。
        assert_eq!(fold("は\u{309A}"), "ぱ");
    }

    #[test]
    fn folding_is_idempotent() {
        // 索引側と検索語側の両方をこれに通す以上、2 回通しても変わらないこと。
        for s in ["ΑΣ", "オネガイ", "ムケ\u{3099}ンタ\u{3099}イ", "İstanbul", "ハーモニー", "", "ＧＯ ＭＹ！", "ｶﾞｯ", "☆"] {
            assert_eq!(fold(&fold(s)), fold(s), "{s:?}");
        }
    }

    // --- 全角半角・空白・記号 ---

    #[test]
    fn fullwidth_ascii_folds_to_halfwidth() {
        assert_eq!(fold("ＧＯ　ＭＹ　ＷＡＹ"), "gomyway");
        assert_eq!(fold("１０ｔｈ"), "10th");
        assert_eq!(fold("ＩＤＯＬＭ＠ＳＴＥＲ"), fold("idolm@ster"));
    }

    #[test]
    fn halfwidth_kana_folds_to_fullwidth_keeping_dakuten() {
        assert_eq!(fold("ｱｲﾄﾞﾙ"), fold("アイドル"));
        assert_eq!(fold("ﾊﾟｽﾃﾙ"), "ぱすてる");
        // 濁点の有無は区別したまま。
        assert_ne!(fold("ﾗﾌﾞ"), fold("ラフ"));
        assert_eq!(fold("ﾗﾌﾞ"), fold("ラブ"));
        assert_eq!(fold("ﾊｰﾓﾆｰ"), fold("ハーモニー"));
    }

    #[test]
    fn spaces_and_symbols_are_ignored() {
        assert_eq!(fold("GO MY WAY！！"), fold("GO MY WAY!!"));
        assert_eq!(fold("GO MY WAY!!"), "gomyway");
        assert_eq!(fold("お願い!シンデレラ"), fold("お願い！シンデレラ"));
        assert_eq!(fold("菊地 真"), fold("菊地真"));
        assert_eq!(fold("☆★♡・!?！？＠@ ’”“"), "");
        assert_eq!(fold("ラ・ラ・ラ"), "ららら");
        assert_eq!(fold("自己肯定感爆上げ↑↑"), "自己肯定感爆上げ");
    }

    #[test]
    fn prolonged_sound_mark_and_dakuten_still_distinguish() {
        assert_ne!(fold("ハモニー"), fold("ハーモニー"));
        assert_ne!(fold("ラブ"), fold("ラフ"));
        // 々 は文字として読む。
        assert_eq!(fold("時々"), "時々");
    }

    // --- ハイライト用の対応表 ---

    /// 当たった範囲 (元の文字列のバイト位置)。`imas-core` の `match_range` と同じ取り方。
    fn range_of<'a>(text: &'a str, needle: &str) -> Option<&'a str> {
        let (bytes, starts, ends) = fold_with_offsets(text);
        let needle = fold(needle);
        let at = find(&bytes, needle.as_bytes())?;
        Some(&text[starts[at]..ends[at + needle.len() - 1]])
    }

    #[test]
    fn offsets_agree_with_fold() {
        for s in ["GO MY WAY！！", "ｱｲﾄﾞﾙ", "THE IDOLM＠STER", "菊地 真", "☆★", "か\u{3099}", "İ"] {
            let (bytes, starts, ends) = fold_with_offsets(s);
            assert_eq!(std::str::from_utf8(&bytes).unwrap(), fold(s), "{s:?}");
            assert_eq!(starts.len(), bytes.len());
            assert_eq!(ends.len(), bytes.len());
            for (&a, &b) in starts.iter().zip(&ends) {
                assert!(s.is_char_boundary(a) && s.is_char_boundary(b) && a < b, "{s:?}");
            }
        }
    }

    #[test]
    fn highlight_covers_the_original_text_across_ignored_characters() {
        assert_eq!(range_of("GO MY WAY！！", "go my way!!"), Some("GO MY WAY"));
        assert_eq!(range_of("GO MY WAY！！", "myway"), Some("MY WAY"));
        assert_eq!(range_of("THE IDOLM＠STER", "idolm@ster"), Some("IDOLM＠STER"));
        assert_eq!(range_of("THE IDOLM＠STER", "mster"), Some("M＠STER"));
        assert_eq!(range_of("如月千早 菊地 真", "菊地真"), Some("菊地 真"));
        assert_eq!(range_of("ｱｲﾄﾞﾙ", "どる"), Some("ﾄﾞﾙ"));
        assert_eq!(range_of("お願い！シンデレラ", "お願い!シンデレラ"), Some("お願い！シンデレラ"));
        // 端の記号は範囲に入れない (当たった文字の範囲だけ)。
        assert_eq!(range_of("「蒼い鳥」", "蒼い鳥"), Some("蒼い鳥"));
    }


    #[test]
    fn a_composed_match_covers_both_original_characters() {
        // 元は 2 文字 (か + 濁点)、畳むと 1 文字 (が)。範囲は 2 文字ぶんを覆う。
        let (bytes, starts, ends) = fold_with_offsets("か\u{3099}");
        assert_eq!(std::str::from_utf8(&bytes).unwrap(), "が");
        assert_eq!(starts[0], 0);
        assert_eq!(ends[0], "か\u{3099}".len());
    }

    #[test]
    fn offsets_survive_one_to_many_expansion() {
        // İ は 1 文字 → 2 文字に開く。どちらのバイトも元の 1 文字を指す。
        let (bytes, starts, ends) = fold_with_offsets("İ");
        assert_eq!(std::str::from_utf8(&bytes).unwrap(), "i\u{307}");
        assert!(starts.iter().all(|&s| s == 0));
        assert!(ends.iter().all(|&e| e == "İ".len()));
    }

    // --- 部分列探索 ---

    #[test]
    fn find_edge_cases() {
        assert_eq!(find(&[], &[1]), None);
        // 空の検索語はここでは None (「絞り込まない」の判定は呼び出し側の責務)。
        assert_eq!(find(&[1], &[]), None);
        assert_eq!(find(&[1, 2, 3], &[3]), Some(2));
        assert!(!contains(&[1, 2], &[1, 2, 3]));
    }

    #[test]
    fn a_byte_match_is_always_a_character_match() {
        // バイト列で比べてよい根拠。UTF-8 は先頭バイト (0x00-0x7F / 0xC0-0xFF) と
        // 継続バイト (0x80-0xBF) の範囲が重ならないので、当たった位置は必ず
        // 文字境界になる。ここが崩れると「文字の途中に色が付く」ことになる。
        let haystack = fold("春日未来とハーモニー");
        for needle in ["未来", "ハーモニー", "春", "と"] {
            let at = find(haystack.as_bytes(), fold(needle).as_bytes())
                .unwrap_or_else(|| panic!("{needle} が見つからない"));
            assert!(haystack.is_char_boundary(at), "{needle} が文字境界でない位置に当たった");
            assert!(haystack.is_char_boundary(at + fold(needle).len()));
        }
        // 継続バイトだけを検索語にしても、文字として当たらないものは当たらない。
        assert!(!contains(fold("未来").as_bytes(), fold("来未").as_bytes()));
    }
}
