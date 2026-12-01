//! 記事 (用語辞典) の本文の読み方の**唯一の実体**。
//!
//! 本文は Markdown を絞ったもので持つ。誰でも書ける場所なので、使える書き方は次の 4 つだけ。
//!
//! | 書き方 | 意味 |
//! |---|---|
//! | `## 小見出し` | 小見出し (1 段だけ) |
//! | 空行で区切った行のまとまり | 段落 (中の改行はそのまま改行) |
//! | `- 項目` | 箇条書き |
//! | `[文字](song_tag:uo)` | アプリの中へのリンク (種類は [`LINK_KINDS`]) |
//!
//! HTML・画像・外のサイトへのリンク・表・太字は**解釈しない**。書き込みの確かめ ([`parse_strict`]) は、
//! 画像と、種類の分からないリンク (`https:` など) と、`#` / `###` の見出しを断る。表示の読み ([`parse`]) は
//! 決して失敗せず、分からないものは文字のまま出す (紛れ込んでも文字として見えるだけで、何も動かない)。
//!
//! `\` の後ろの `\ [ ] ( ) # - !` は文字そのもの。[`Doc::to_markdown`] は読んだものを決まった形で
//! 書き戻す (保存する本文はこの形にそろえる。版どうしの違いが書き方の揺れで増えないように)。
//!
//! 依存は無い (std のみ)。`wasm32-unknown-unknown` にそのまま乗る前提なので、crate 依存を足さないこと。

/// 使える書き方の組。記事の種類ごとに決める (用語辞典は [`Syntax::GLOSSARY`])。
///
/// 今の読み方が扱うのは小見出し・段落・箇条書き・アプリ内リンクだけで、これはどの組でも使える。
/// 太字・引用・区切り線・埋め込みのような書き方を足すときは、ここに項目を足し、
/// 用語辞典の組では切ったままにする (使えない組では文字のまま読む)。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Syntax {
    /// 箇条書き (`- 項目`)。
    pub lists: bool,
}

impl Syntax {
    /// 用語辞典の記事。
    pub const GLOSSARY: Syntax = Syntax { lists: true };
}

/// リンク先の種類。記事の対象 (タグ 3 種・曲・アイドル・ユニット・イベント) に公演を足したもの。
pub const LINK_KINDS: [&str; 8] = ["song_tag", "idol_tag", "unit_tag", "song", "idol", "unit", "event", "show"];

/// 本文の文字数 (改行を除く文字) の上限。
pub const MAX_CHARS: usize = 20_000;
/// 段落・小見出し・箇条書きの項目を合わせた数の上限。
pub const MAX_BLOCKS: usize = 300;
/// 小見出しの文字数の上限。
pub const MAX_HEADING_CHARS: usize = 60;
/// リンク先の id のバイト数の上限 (API の不透明キーと同じ)。
pub const MAX_LINK_ID_BYTES: usize = 200;
/// 一覧と記事の頭に出す文の文字数。
pub const PREVIEW_CHARS: usize = 80;

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Inline {
    Text(String),
    Link { text: String, kind: String, id: String },
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Block {
    Heading(String),
    Paragraph(Vec<Inline>),
    List(Vec<Vec<Inline>>),
}

#[derive(Debug, Clone, PartialEq, Eq, Default)]
pub struct Doc {
    pub blocks: Vec<Block>,
}

/// 書き込みで断る理由。`line` は 1 始まり (0 は本文全体)。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ArticleError {
    pub line: usize,
    pub kind: ErrorKind,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ErrorKind {
    Empty,
    TooLong,
    TooManyBlocks,
    HeadingLevel,
    HeadingEmpty,
    HeadingTooLong,
    Image,
    LinkKind,
    LinkEmptyText,
    LinkIdInvalid,
    ControlCharacter,
}

impl ErrorKind {
    /// API の応答に載せる短い英語 (他の 400 と同じ書き方)。
    pub fn message(self) -> &'static str {
        match self {
            ErrorKind::Empty => "body is empty",
            ErrorKind::TooLong => "body is too long",
            ErrorKind::TooManyBlocks => "body has too many blocks",
            ErrorKind::HeadingLevel => "only ## headings are allowed",
            ErrorKind::HeadingEmpty => "heading is empty",
            ErrorKind::HeadingTooLong => "heading is too long",
            ErrorKind::Image => "images are not allowed",
            ErrorKind::LinkKind => "only in-app links are allowed",
            ErrorKind::LinkEmptyText => "link text is empty",
            ErrorKind::LinkIdInvalid => "link id is invalid",
            ErrorKind::ControlCharacter => "body has control characters",
        }
    }
}

/// 表示用の読み。決して失敗しない (断る書き方は文字のまま、空の要素は落とす)。
pub fn parse(src: &str, syntax: Syntax) -> Doc {
    Parser { strict: false, error: None, syntax }.doc(src)
}

/// 書き込み用の読み。断る書き方があれば最初の 1 つを返す。
pub fn parse_strict(src: &str, syntax: Syntax) -> Result<Doc, ArticleError> {
    let mut p = Parser { strict: true, error: None, syntax };
    if let Some(line) = src.lines().position(|l| l.chars().any(|c| c.is_control() && c != '\t' && c != '\r')) {
        return Err(ArticleError { line: line + 1, kind: ErrorKind::ControlCharacter });
    }
    let doc = p.doc(src);
    if let Some(e) = p.error {
        return Err(e);
    }
    if doc.blocks.is_empty() {
        return Err(ArticleError { line: 0, kind: ErrorKind::Empty });
    }
    if doc.block_count() > MAX_BLOCKS {
        return Err(ArticleError { line: 0, kind: ErrorKind::TooManyBlocks });
    }
    if doc.char_count() > MAX_CHARS {
        return Err(ArticleError { line: 0, kind: ErrorKind::TooLong });
    }
    Ok(doc)
}

struct Parser {
    strict: bool,
    error: Option<ArticleError>,
    syntax: Syntax,
}

impl Parser {
    fn fail(&mut self, line: usize, kind: ErrorKind) {
        if self.strict && self.error.is_none() {
            self.error = Some(ArticleError { line, kind });
        }
    }

    fn doc(&mut self, src: &str) -> Doc {
        let src = src.replace("\r\n", "\n").replace('\r', "\n").replace('\t', " ");
        let mut blocks = Vec::new();
        let mut para: Vec<(usize, &str)> = Vec::new();
        let mut list: Vec<Vec<Inline>> = Vec::new();

        for (i, raw) in src.split('\n').enumerate() {
            let line_no = i + 1;
            let line = raw.trim_end();
            let trimmed = line.trim_start();
            if trimmed.is_empty() {
                self.flush_para(&mut para, &mut blocks);
                flush_list(&mut list, &mut blocks);
                continue;
            }
            if let Some(level) = heading_level(trimmed) {
                self.flush_para(&mut para, &mut blocks);
                flush_list(&mut list, &mut blocks);
                if level != 2 {
                    self.fail(line_no, ErrorKind::HeadingLevel);
                    if !self.strict {
                        para.push((line_no, trimmed));
                    }
                    continue;
                }
                let text = unescape_plain(trimmed[level..].trim());
                if text.is_empty() {
                    self.fail(line_no, ErrorKind::HeadingEmpty);
                    continue;
                }
                if text.chars().count() > MAX_HEADING_CHARS {
                    self.fail(line_no, ErrorKind::HeadingTooLong);
                }
                blocks.push(Block::Heading(text));
                continue;
            }
            if let Some(item) = trimmed.strip_prefix("- ").filter(|_| self.syntax.lists) {
                self.flush_para(&mut para, &mut blocks);
                let inlines = self.inlines(item.trim(), line_no);
                if !inlines.is_empty() {
                    list.push(inlines);
                }
                continue;
            }
            flush_list(&mut list, &mut blocks);
            para.push((line_no, trimmed));
        }
        self.flush_para(&mut para, &mut blocks);
        flush_list(&mut list, &mut blocks);
        Doc { blocks }
    }

    fn flush_para(&mut self, para: &mut Vec<(usize, &str)>, blocks: &mut Vec<Block>) {
        if para.is_empty() {
            return;
        }
        let mut out: Vec<Inline> = Vec::new();
        for (n, (line_no, line)) in para.drain(..).enumerate() {
            if n > 0 {
                push_text(&mut out, "\n");
            }
            let inlines = self.inlines(line, line_no);
            for inline in inlines {
                match inline {
                    Inline::Text(t) => push_text(&mut out, &t),
                    link => out.push(link),
                }
            }
        }
        if out.iter().any(|i| match i {
            Inline::Text(t) => !t.trim().is_empty(),
            Inline::Link { .. } => true,
        }) {
            blocks.push(Block::Paragraph(out));
        }
    }

    /// 1 行の中身。`[文字](種類:id)` だけをリンクにし、他は文字。
    fn inlines(&mut self, line: &str, line_no: usize) -> Vec<Inline> {
        let chars: Vec<char> = line.chars().collect();
        let mut out: Vec<Inline> = Vec::new();
        let mut text = String::new();
        let mut i = 0;
        // 直前に `\` で文字にした位置 (`\![x](..)` を画像と読まないため)。
        let mut escaped_at = None;
        while i < chars.len() {
            let c = chars[i];
            if c == '\\' && i + 1 < chars.len() && is_escapable(chars[i + 1]) {
                text.push(chars[i + 1]);
                escaped_at = Some(i + 1);
                i += 2;
                continue;
            }
            if c == '[' {
                if let Some((label, target, end)) = link_at(&chars, i) {
                    let is_image = i > 0 && chars[i - 1] == '!' && escaped_at != Some(i - 1);
                    if is_image {
                        self.fail(line_no, ErrorKind::Image);
                    }
                    match parse_target(&target) {
                        Ok((kind, id)) if !label.trim().is_empty() => {
                            if !text.is_empty() {
                                push_text(&mut out, &std::mem::take(&mut text));
                            }
                            out.push(Inline::Link { text: label, kind, id });
                        }
                        Ok(_) => {
                            self.fail(line_no, ErrorKind::LinkEmptyText);
                        }
                        Err(kind) => {
                            self.fail(line_no, kind);
                            text.push_str(&label);
                        }
                    }
                    i = end;
                    continue;
                }
            }
            text.push(c);
            i += 1;
        }
        if !text.is_empty() {
            push_text(&mut out, &text);
        }
        out
    }
}

fn flush_list(list: &mut Vec<Vec<Inline>>, blocks: &mut Vec<Block>) {
    if !list.is_empty() {
        blocks.push(Block::List(std::mem::take(list)));
    }
}

fn push_text(out: &mut Vec<Inline>, s: &str) {
    if let Some(Inline::Text(last)) = out.last_mut() {
        last.push_str(s);
    } else {
        out.push(Inline::Text(s.to_string()));
    }
}

fn is_escapable(c: char) -> bool {
    matches!(c, '\\' | '[' | ']' | '(' | ')' | '#' | '-' | '!')
}

/// 行頭の `#` の数 (後ろに空白か行末が続くときだけ。`#タグ` は見出しではない)。
fn heading_level(line: &str) -> Option<usize> {
    let n = line.chars().take_while(|&c| c == '#').count();
    if n == 0 {
        return None;
    }
    match line[n..].chars().next() {
        None | Some(' ') => Some(n),
        _ => None,
    }
}

fn unescape_plain(s: &str) -> String {
    let chars: Vec<char> = s.chars().collect();
    let mut out = String::new();
    let mut i = 0;
    while i < chars.len() {
        if chars[i] == '\\' && i + 1 < chars.len() && is_escapable(chars[i + 1]) {
            out.push(chars[i + 1]);
            i += 2;
        } else {
            out.push(chars[i]);
            i += 1;
        }
    }
    out
}

/// `[` の位置から `[文字](先)` を読む。読めたら (文字, 先, 次の位置)。
fn link_at(chars: &[char], start: usize) -> Option<(String, String, usize)> {
    let mut label = String::new();
    let mut i = start + 1;
    loop {
        let c = *chars.get(i)?;
        if c == '\\' && chars.get(i + 1).is_some_and(|&n| is_escapable(n)) {
            label.push(chars[i + 1]);
            i += 2;
            continue;
        }
        if c == '[' {
            return None;
        }
        if c == ']' {
            break;
        }
        label.push(c);
        i += 1;
    }
    if chars.get(i + 1) != Some(&'(') {
        return None;
    }
    let mut target = String::new();
    let mut j = i + 2;
    loop {
        let c = *chars.get(j)?;
        if c == ')' {
            break;
        }
        if c == '(' {
            return None;
        }
        target.push(c);
        j += 1;
    }
    Some((label, target, j + 1))
}

/// `種類:id` を読む。id は `%XX` を戻す (`)` や空白を含む id のため)。
fn parse_target(target: &str) -> Result<(String, String), ErrorKind> {
    let (kind, raw_id) = target.trim().split_once(':').ok_or(ErrorKind::LinkKind)?;
    if !LINK_KINDS.contains(&kind) {
        return Err(ErrorKind::LinkKind);
    }
    let id = percent_decode(raw_id).ok_or(ErrorKind::LinkIdInvalid)?;
    if id.is_empty() || id.len() > MAX_LINK_ID_BYTES || id.chars().any(char::is_control) {
        return Err(ErrorKind::LinkIdInvalid);
    }
    Ok((kind.to_string(), id))
}

fn percent_decode(s: &str) -> Option<String> {
    let bytes = s.as_bytes();
    let mut out = Vec::with_capacity(bytes.len());
    let mut i = 0;
    while i < bytes.len() {
        if bytes[i] == b'%' {
            let hex = s.get(i + 1..i + 3)?;
            out.push(u8::from_str_radix(hex, 16).ok()?);
            i += 3;
        } else {
            out.push(bytes[i]);
            i += 1;
        }
    }
    String::from_utf8(out).ok()
}

fn percent_encode_id(id: &str) -> String {
    let mut out = String::new();
    for c in id.chars() {
        match c {
            '%' | '(' | ')' | ' ' | '\\' | '[' | ']' => {
                let mut buf = [0u8; 4];
                for b in c.encode_utf8(&mut buf).bytes() {
                    out.push_str(&format!("%{b:02X}"));
                }
            }
            _ => out.push(c),
        }
    }
    out
}

fn escape_text(s: &str, out: &mut String) {
    for c in s.chars() {
        if matches!(c, '\\' | '[' | ']') {
            out.push('\\');
        }
        out.push(c);
    }
}

/// 段落・項目の 1 行の頭が書き方に読まれないように `\` を足す。
fn escape_line_start(line: &str) -> String {
    let needs = heading_level(line.trim_start()).is_some() || line.trim_start().starts_with("- ");
    if needs {
        format!("\\{}", line.trim_start())
    } else {
        line.to_string()
    }
}

fn inlines_to_markdown(inlines: &[Inline]) -> String {
    let mut out = String::new();
    for inline in inlines {
        match inline {
            Inline::Text(t) => escape_text(t, &mut out),
            Inline::Link { text, kind, id } => {
                out.push('[');
                escape_text(text, &mut out);
                out.push_str("](");
                out.push_str(kind);
                out.push(':');
                out.push_str(&percent_encode_id(id));
                out.push(')');
            }
        }
    }
    out.split('\n').map(escape_line_start).collect::<Vec<_>>().join("\n")
}

fn inlines_plain(inlines: &[Inline]) -> String {
    inlines
        .iter()
        .map(|i| match i {
            Inline::Text(t) => t.as_str(),
            Inline::Link { text, .. } => text.as_str(),
        })
        .collect()
}

impl Doc {
    /// 決まった形の Markdown に書き戻す (保存する本文)。末尾は改行 1 つ。
    pub fn to_markdown(&self) -> String {
        let parts: Vec<String> = self
            .blocks
            .iter()
            .map(|b| match b {
                Block::Heading(t) => {
                    let mut s = String::from("## ");
                    escape_text(t, &mut s);
                    s
                }
                Block::Paragraph(inlines) => inlines_to_markdown(inlines),
                Block::List(items) => items
                    .iter()
                    .map(|it| format!("- {}", inlines_to_markdown(it).replace('\n', " ")))
                    .collect::<Vec<_>>()
                    .join("\n"),
            })
            .collect();
        let mut s = parts.join("\n\n");
        s.push('\n');
        s
    }

    /// 書式を抜いた文字 (小見出し・段落・項目を改行でつなぐ)。
    pub fn plain_text(&self) -> String {
        let mut lines = Vec::new();
        for b in &self.blocks {
            match b {
                Block::Heading(t) => lines.push(t.clone()),
                Block::Paragraph(inlines) => lines.push(inlines_plain(inlines)),
                Block::List(items) => lines.extend(items.iter().map(|it| inlines_plain(it))),
            }
        }
        lines.join("\n")
    }

    /// 文字数 (改行を除く)。上限と、版ごとの増減に使う。
    pub fn char_count(&self) -> usize {
        self.plain_text().chars().filter(|&c| c != '\n').count()
    }

    /// 小見出しと箇条書きの項目と段落を数えた数。
    pub fn block_count(&self) -> usize {
        self.blocks
            .iter()
            .map(|b| match b {
                Block::List(items) => items.len(),
                _ => 1,
            })
            .sum()
    }

    /// 一覧と記事の頭に出す文。最初の段落 (無ければ最初の項目) の頭 [`PREVIEW_CHARS`] 字。
    pub fn preview(&self) -> Option<String> {
        let first = self
            .blocks
            .iter()
            .find_map(|b| match b {
                Block::Paragraph(i) => Some(inlines_plain(i)),
                _ => None,
            })
            .or_else(|| {
                self.blocks.iter().find_map(|b| match b {
                    Block::List(items) => items.first().map(|i| inlines_plain(i)),
                    _ => None,
                })
            })?;
        let text = first.split_whitespace().collect::<Vec<_>>().join(" ");
        let chars: Vec<char> = text.chars().collect();
        Some(if chars.len() > PREVIEW_CHARS {
            format!("{}…", chars[..PREVIEW_CHARS].iter().collect::<String>())
        } else {
            text
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn parse_strict_g(src: &str) -> Result<Doc, ArticleError> {
        parse_strict(src, Syntax::GLOSSARY)
    }

    #[test]
    fn lists_off_reads_dash_as_text() {
        let doc = parse("- 項目", Syntax { lists: false });
        assert_eq!(doc.blocks, vec![Block::Paragraph(vec![Inline::Text("- 項目".into())])]);
    }

    fn link(text: &str, kind: &str, id: &str) -> Inline {
        Inline::Link { text: text.into(), kind: kind.into(), id: id.into() }
    }

    #[test]
    fn reads_headings_paragraphs_lists_and_links() {
        let doc = parse_strict_g("## 概要\nUO は[コール曲](song_tag:call)と同じく\n習わし。\n\n- [ペンラ芸](song_tag:penlight)\n- タオル曲\n").unwrap();
        assert_eq!(
            doc.blocks,
            vec![
                Block::Heading("概要".into()),
                Block::Paragraph(vec![
                    Inline::Text("UO は".into()),
                    link("コール曲", "song_tag", "call"),
                    Inline::Text("と同じく\n習わし。".into()),
                ]),
                Block::List(vec![vec![link("ペンラ芸", "song_tag", "penlight")], vec![Inline::Text("タオル曲".into())]]),
            ]
        );
    }

    #[test]
    fn hash_without_space_is_text() {
        let doc = parse_strict_g("#ユニット名募集中 のタグ").unwrap();
        assert_eq!(doc.blocks, vec![Block::Paragraph(vec![Inline::Text("#ユニット名募集中 のタグ".into())])]);
    }

    #[test]
    fn strict_rejects_images_external_links_and_other_heading_levels() {
        assert_eq!(parse_strict_g("a\n![x](song:a)").unwrap_err(), ArticleError { line: 2, kind: ErrorKind::Image });
        assert_eq!(parse_strict_g("[x](https://example.com)").unwrap_err().kind, ErrorKind::LinkKind);
        assert_eq!(parse_strict_g("# 大見出し").unwrap_err().kind, ErrorKind::HeadingLevel);
        assert_eq!(parse_strict_g("### 小").unwrap_err().kind, ErrorKind::HeadingLevel);
        assert_eq!(parse_strict_g("[](song:a)").unwrap_err().kind, ErrorKind::LinkEmptyText);
        assert_eq!(parse_strict_g("  \n\n").unwrap_err().kind, ErrorKind::Empty);
        assert_eq!(parse_strict_g("a\u{0}b").unwrap_err().kind, ErrorKind::ControlCharacter);
        assert_eq!(parse_strict_g(&format!("## {}", "あ".repeat(61))).unwrap_err().kind, ErrorKind::HeadingTooLong);
        assert_eq!(parse_strict_g(&"あ".repeat(MAX_CHARS + 1)).unwrap_err().kind, ErrorKind::TooLong);
    }

    #[test]
    fn lenient_parse_keeps_unknown_syntax_as_text() {
        let doc = parse("[外](https://evil.example)と<script>x</script>\n# 見出し", Syntax::GLOSSARY);
        assert_eq!(
            doc.blocks,
            vec![
                Block::Paragraph(vec![Inline::Text("外と<script>x</script>".into())]),
                Block::Paragraph(vec![Inline::Text("# 見出し".into())]),
            ]
        );
    }

    #[test]
    fn escapes_round_trip() {
        let src = "\\## 見出しではない\n\\- 項目ではない [括弧\\]](song:a%29b) \\[ \\\\\n";
        let doc = parse_strict_g(src).unwrap();
        assert_eq!(
            doc.blocks,
            vec![Block::Paragraph(vec![
                Inline::Text("## 見出しではない\n- 項目ではない ".into()),
                link("括弧]", "song", "a)b"),
                Inline::Text(" [ \\".into()),
            ])]
        );
        assert_eq!(doc.to_markdown(), src);
        assert_eq!(parse_strict_g(&doc.to_markdown()).unwrap(), doc);
    }

    #[test]
    fn canonical_form_collapses_blank_lines_and_trailing_spaces() {
        let doc = parse_strict_g("\r\n## 見出し  \r\n\r\n\r\n段落  \n").unwrap();
        assert_eq!(doc.to_markdown(), "## 見出し\n\n段落\n");
    }

    #[test]
    fn preview_and_counts() {
        let doc = parse_strict_g(&format!("## 見出し\n\n{}\n\n- 項目", "あ".repeat(100))).unwrap();
        assert_eq!(doc.preview().unwrap(), format!("{}…", "あ".repeat(80)));
        assert_eq!(doc.char_count(), 3 + 100 + 2);
        assert_eq!(doc.block_count(), 3);
        assert_eq!(parse_strict_g("- だけ").unwrap().preview().as_deref(), Some("だけ"));
    }
}
