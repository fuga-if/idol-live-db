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
//! | `[[言葉]]` | 言葉のページへのリンク (`[言葉](term:言葉)` と同じ。まだ記事の無い言葉でもよい) |
//!
//! ノート (ブログ, [`Syntax::NOTE`]) ではさらに次が使える。用語辞典では文字のまま。
//!
//! | 書き方 | 意味 |
//! |---|---|
//! | `**文字**` | 太字 |
//! | `> 文` | 引用 (続く行は 1 つにまとまる) |
//! | `---` | 区切り線 |
//! | `::song[id]` / `::setlist[公演id]{from=19 to=21}` | 差し込み (種類は [`EMBED_KINDS`]。中身は表示側が DB から描く) |
//! | `::song[id]{size=small}` / `{size=large}` | 曲の差し込みの大きさ (情報量)。書かなければふつう |
//! | `::setlist[公演id]{from=2 to=2 hidden}` | 伏せたセトリの差し込み。本文には残すが、読む側には出さない (書き手が戻せるように) |
//! | `::web[https://…]` | 外のページ。X・Imgur の画像は画像で、ほかはリンクの札で描く (画像はこちらに置かない) |
//! | `# 大見出し` | 大見出し (`## ` は小見出しのまま) |
//! | `::: center` 〜 `:::` / `::: right` 〜 `:::` | 囲んだ見出しと段落を中央寄せ・右寄せ (見出しと段落だけ。入れ子は無い) |
//!
//! HTML・画像・外のサイトへのリンク・表は**解釈しない**。書き込みの確かめ ([`parse_strict`]) は、
//! 画像と、種類の分からないリンク (`https:` など) と、`#` (ノートは使える) / `###` の見出しを断る。表示の読み ([`parse`]) は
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
    /// 太字 (`**文字**`)。中にリンクは置けない。
    pub bold: bool,
    /// 引用 (`> 文`)。続く行は 1 つの引用にまとまる。
    pub quotes: bool,
    /// 区切り線 (`---`。`-` だけが 3 つ以上の行)。
    pub rules: bool,
    /// 差し込み (`::種類[id]`、セトリは `::setlist[公演id]{from=19 to=21}`)。1 行に 1 つ。
    /// 本文は id だけを持ち、曲名などの中身は表示する側が DB から描く。種類は [`EMBED_KINDS`]。
    pub embeds: bool,
    /// 大見出し (`# 大見出し`)。使えない組では `#` は断る (表示では文字のまま)。
    pub large_headings: bool,
    /// 寄せ (`::: center` / `::: right` 〜 `:::`)。囲めるのは見出しと段落だけ。
    pub aligns: bool,
}

impl Syntax {
    /// 用語辞典の記事。
    pub const GLOSSARY: Syntax =
        Syntax { lists: true, bold: false, quotes: false, rules: false, embeds: false, large_headings: false, aligns: false };
    /// ノート (ブログ)。
    pub const NOTE: Syntax =
        Syntax { lists: true, bold: true, quotes: true, rules: true, embeds: true, large_headings: true, aligns: true };
}

/// 差し込みの種類。`setlist` は公演の id を持ち、範囲 (曲順の何番から何番) を付けられる。
/// `web` は外のページ (`::web[https://…]`)。画像を直接出せる所 ([`IMAGE_HOSTS`]) は画像、ほかはリンクの札で描く。
/// 画像は外に上げたものを参照するか、ノートの画像置き場 ([`OWN_IMAGE_PREFIX`]) に上げたものを使う。
/// `lyrics` は曲の id と行の範囲 (歌詞の何行目から何行目、[`MAX_LYRIC_LINES`] 行まで) を必ず持つ。
/// 本文に歌詞の文字は持たない (読み手の画面が許諾済みの歌詞データから 1 曲ずつ取って描く)。
pub const EMBED_KINDS: [&str; 8] = ["song", "idol", "unit", "event", "show", "setlist", "lyrics", "web"];
/// 歌詞の差し込みで出せる行数の上限 (引用は短く)。
pub const MAX_LYRIC_LINES: u32 = 8;

/// 差し込みの札を引く相手の種類。セトリは公演、歌詞は曲。
pub fn embed_card_kind(kind: &str) -> &str {
    match kind {
        "setlist" => "show",
        "lyrics" => "song",
        k => k,
    }
}
/// 画像として直接出してよい所 (ほかのサイトから読み込んでも止められない所)。それ以外の `web` は札。
pub const IMAGE_HOSTS: [&str; 3] = ["pbs.twimg.com", "i.imgur.com", "imgur.com"];
/// ノートの画像置き場 (書き手がアプリから上げた画像。中身は API の R2)。この下の URL も画像で出す。
pub const OWN_IMAGE_PREFIX: &str = "https://idollivedb.fugaapp.site/notes/img/";
/// `web` の URL のバイト数の上限。
pub const MAX_WEB_URL_BYTES: usize = 500;
/// セトリの範囲で指せる曲順の上限。
pub const MAX_SETLIST_POSITION: u32 = 999;

/// リンク先の種類。記事の対象 (タグ 3 種・曲・アイドル・ユニット・イベント・言葉) に公演を足したもの。
/// `term` はタグになっていない言葉のページ。id は [`term_id`] でそろえた言葉そのもの。
pub const LINK_KINDS: [&str; 9] = ["song_tag", "idol_tag", "unit_tag", "song", "idol", "unit", "event", "show", "term"];

/// 言葉のページ (`term`) の言葉の文字数の上限。
pub const MAX_TERM_CHARS: usize = 40;

/// 言葉をページの id にそろえる。前後の空白を落とし、中の空白の並びを 1 つの空白にする。
/// 空・長すぎ・改行などの制御文字・`[` `]` を含むものは言葉にしない (None)。
/// 表記の揺れ (全角半角・かなの違い) は畳まない: 別の言葉として別のページになる。
pub fn term_id(word: &str) -> Option<String> {
    let id = word.split_whitespace().collect::<Vec<_>>().join(" ");
    let n = id.chars().count();
    if n == 0 || n > MAX_TERM_CHARS || id.chars().any(|c| c.is_control() || c == '[' || c == ']') {
        return None;
    }
    Some(id)
}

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
    /// 太字。
    Strong(String),
}

/// 差し込み。`range` はセトリの曲順の範囲 (両端を含む)。`size` は曲の差し込みの大きさ (None はふつう)。
/// `hidden` は書き手が伏せたもの (セトリだけ)。本文には残り、HTML には出さない。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Embed {
    pub kind: String,
    pub id: String,
    pub range: Option<(u32, u32)>,
    pub size: Option<SongSize>,
    pub hidden: bool,
}

/// 曲の差し込みの大きさ (見せる情報の量)。ふつう (曲名・歌った人・ジャケ・試聴) は書かない。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum SongSize {
    /// 曲名と歌った人の 1 行だけ。
    Small,
    /// 大きいジャケと、作詞・作曲などの添え書きまで。
    Large,
}

impl SongSize {
    pub fn word(self) -> &'static str {
        match self {
            SongSize::Small => "small",
            SongSize::Large => "large",
        }
    }

    /// `small` / `large` を読む (ほかの語は None。`normal` もふつうとして None)。
    pub fn from_word(w: &str) -> Option<SongSize> {
        match w {
            "small" => Some(SongSize::Small),
            "large" => Some(SongSize::Large),
            _ => None,
        }
    }
}

/// 寄せ。左寄せ (ふつう) は囲まない。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Align {
    Center,
    Right,
}

impl Align {
    /// `::: center` の `center`。
    pub fn word(self) -> &'static str {
        match self {
            Align::Center => "center",
            Align::Right => "right",
        }
    }

    pub fn from_word(w: &str) -> Option<Align> {
        match w {
            "center" => Some(Align::Center),
            "right" => Some(Align::Right),
            _ => None,
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Block {
    /// 小見出し (`## `)。
    Heading(String),
    /// 大見出し (`# `、ノートだけ)。
    LargeHeading(String),
    /// 寄せた見出し・段落のまとまり (中は `Heading` / `LargeHeading` / `Paragraph` だけ)。
    Aligned { align: Align, blocks: Vec<Block> },
    Paragraph(Vec<Inline>),
    List(Vec<Vec<Inline>>),
    /// 引用 (中の改行はそのまま改行)。
    Quote(Vec<Inline>),
    /// 区切り線。
    Rule,
    Embed(Embed),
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
    /// ノート (大見出しが使える組) の `###` 以下。
    NoteHeadingLevel,
    HeadingEmpty,
    HeadingTooLong,
    Image,
    LinkKind,
    LinkEmptyText,
    LinkIdInvalid,
    ControlCharacter,
    EmbedKind,
    EmbedInvalid,
    AlignInvalid,
}

impl ErrorKind {
    /// API の応答に載せる短い英語 (他の 400 と同じ書き方)。
    pub fn message(self) -> &'static str {
        match self {
            ErrorKind::Empty => "body is empty",
            ErrorKind::TooLong => "body is too long",
            ErrorKind::TooManyBlocks => "body has too many blocks",
            ErrorKind::HeadingLevel => "only ## headings are allowed",
            ErrorKind::NoteHeadingLevel => "only # and ## headings are allowed",
            ErrorKind::HeadingEmpty => "heading is empty",
            ErrorKind::HeadingTooLong => "heading is too long",
            ErrorKind::Image => "images are not allowed",
            ErrorKind::LinkKind => "only in-app links are allowed",
            ErrorKind::LinkEmptyText => "link text is empty",
            ErrorKind::LinkIdInvalid => "link id is invalid",
            ErrorKind::ControlCharacter => "body has control characters",
            ErrorKind::EmbedKind => "unknown embed kind",
            ErrorKind::EmbedInvalid => "embed is invalid",
            ErrorKind::AlignInvalid => "only headings and paragraphs can be aligned, in a closed ::: block",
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
        let mut quote: Vec<(usize, &str)> = Vec::new();
        // 開いている寄せ (寄せ, 中身の始まりの blocks の位置, 開いた行)。
        let mut fence: Option<(Align, usize, usize)> = None;

        for (i, raw) in src.split('\n').enumerate() {
            let line_no = i + 1;
            let line = raw.trim_end();
            let trimmed = line.trim_start();
            if let Some(word) = fence_line(trimmed).filter(|_| self.syntax.aligns) {
                self.flush_para(&mut para, &mut blocks);
                flush_list(&mut list, &mut blocks);
                self.flush_quote(&mut quote, &mut blocks);
                match (word, fence) {
                    ("", Some((align, start, open_line))) => {
                        self.close_fence(align, start, open_line, &mut blocks);
                        fence = None;
                    }
                    ("", None) => self.fail(line_no, ErrorKind::AlignInvalid),
                    (w, open) => match Align::from_word(w) {
                        Some(align) => {
                            // 入れ子は無い。閉じずに開いたら前のを閉じたことにする。
                            if let Some((a, start, open_line)) = open {
                                self.fail(line_no, ErrorKind::AlignInvalid);
                                self.close_fence(a, start, open_line, &mut blocks);
                            }
                            fence = Some((align, blocks.len(), line_no));
                        }
                        None => self.fail(line_no, ErrorKind::AlignInvalid),
                    },
                }
                continue;
            }
            if trimmed.is_empty() {
                self.flush_para(&mut para, &mut blocks);
                flush_list(&mut list, &mut blocks);
                self.flush_quote(&mut quote, &mut blocks);
                continue;
            }
            if let Some(body) = quote_body(trimmed).filter(|_| self.syntax.quotes) {
                self.flush_para(&mut para, &mut blocks);
                flush_list(&mut list, &mut blocks);
                quote.push((line_no, body));
                continue;
            }
            self.flush_quote(&mut quote, &mut blocks);
            if self.syntax.rules && is_rule(trimmed) {
                self.flush_para(&mut para, &mut blocks);
                flush_list(&mut list, &mut blocks);
                blocks.push(Block::Rule);
                continue;
            }
            if self.syntax.embeds && trimmed.starts_with("::") {
                match parse_embed(trimmed) {
                    Ok(embed) => {
                        self.flush_para(&mut para, &mut blocks);
                        flush_list(&mut list, &mut blocks);
                        blocks.push(Block::Embed(embed));
                        continue;
                    }
                    Err(kind) => self.fail(line_no, kind),
                }
            }
            if let Some(level) = heading_level(trimmed) {
                self.flush_para(&mut para, &mut blocks);
                flush_list(&mut list, &mut blocks);
                let large = level == 1 && self.syntax.large_headings;
                if level != 2 && !large {
                    let kind = if self.syntax.large_headings { ErrorKind::NoteHeadingLevel } else { ErrorKind::HeadingLevel };
                    self.fail(line_no, kind);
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
                blocks.push(if large { Block::LargeHeading(text) } else { Block::Heading(text) });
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
        self.flush_quote(&mut quote, &mut blocks);
        if let Some((align, start, open_line)) = fence {
            // 閉じ忘れ。表示では最後まで寄せる。
            self.fail(open_line, ErrorKind::AlignInvalid);
            self.close_fence(align, start, open_line, &mut blocks);
        }
        Doc { blocks }
    }

    /// `blocks[start..]` を寄せのまとまりにする。見出し・段落でないものは寄せずにそのまま置く
    /// (書き込みでは断る)。中身が空なら何も足さない。
    fn close_fence(&mut self, align: Align, start: usize, open_line: usize, blocks: &mut Vec<Block>) {
        let inner: Vec<Block> = blocks.drain(start..).collect();
        let mut run: Vec<Block> = Vec::new();
        for b in inner {
            if matches!(b, Block::Heading(_) | Block::LargeHeading(_) | Block::Paragraph(_)) {
                run.push(b);
            } else {
                self.fail(open_line, ErrorKind::AlignInvalid);
                if !run.is_empty() {
                    blocks.push(Block::Aligned { align, blocks: std::mem::take(&mut run) });
                }
                blocks.push(b);
            }
        }
        if !run.is_empty() {
            blocks.push(Block::Aligned { align, blocks: run });
        }
    }

    fn flush_quote(&mut self, quote: &mut Vec<(usize, &str)>, blocks: &mut Vec<Block>) {
        if quote.is_empty() {
            return;
        }
        let out = self.join_lines(quote.drain(..));
        if has_content(&out) {
            blocks.push(Block::Quote(out));
        }
    }

    /// 行をつないだ中身 (行の間は改行の文字)。
    fn join_lines<'a>(&mut self, lines: impl Iterator<Item = (usize, &'a str)>) -> Vec<Inline> {
        let mut out: Vec<Inline> = Vec::new();
        for (n, (line_no, line)) in lines.enumerate() {
            if n > 0 {
                push_text(&mut out, "\n");
            }
            for inline in self.inlines(line, line_no) {
                match inline {
                    Inline::Text(t) => push_text(&mut out, &t),
                    other => out.push(other),
                }
            }
        }
        out
    }

    fn flush_para(&mut self, para: &mut Vec<(usize, &str)>, blocks: &mut Vec<Block>) {
        if para.is_empty() {
            return;
        }
        let out = self.join_lines(para.drain(..));
        if has_content(&out) {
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
            if c == '*' && self.syntax.bold && chars.get(i + 1) == Some(&'*') {
                if let Some((inner, end)) = strong_at(&chars, i) {
                    if !text.is_empty() {
                        push_text(&mut out, &std::mem::take(&mut text));
                    }
                    out.push(Inline::Strong(inner));
                    i = end;
                    continue;
                }
            }
            if c == '[' && chars.get(i + 1) == Some(&'[') {
                if let Some((word, end)) = term_at(&chars, i) {
                    match term_id(&word) {
                        Some(id) => {
                            if !text.is_empty() {
                                push_text(&mut out, &std::mem::take(&mut text));
                            }
                            out.push(Inline::Link { text: id.clone(), kind: "term".into(), id });
                        }
                        None => {
                            // `[[]]` (空) は書き間違いではなく文字として読む。長すぎ・改行入りは断る。
                            if !word.trim().is_empty() {
                                self.fail(line_no, ErrorKind::LinkIdInvalid);
                            }
                            text.push_str("[[");
                            text.push_str(&word);
                            text.push_str("]]");
                        }
                    }
                    i = end;
                    continue;
                }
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

fn has_content(inlines: &[Inline]) -> bool {
    inlines.iter().any(|i| match i {
        Inline::Text(t) => !t.trim().is_empty(),
        _ => true,
    })
}

/// `> 文` / `>` の中身。
fn quote_body(line: &str) -> Option<&str> {
    let rest = line.strip_prefix('>')?;
    if rest.is_empty() {
        return Some("");
    }
    rest.strip_prefix(' ')
}

fn is_rule(line: &str) -> bool {
    line.len() >= 3 && line.chars().all(|c| c == '-')
}

/// `**` の位置から `**文字**` を読む。読めたら (文字, 次の位置)。中身は空でなく、改行を持たない。
fn strong_at(chars: &[char], start: usize) -> Option<(String, usize)> {
    let mut inner = String::new();
    let mut i = start + 2;
    while i + 1 < chars.len() {
        let c = chars[i];
        if c == '\\' && chars.get(i + 1).is_some_and(|&n| is_escapable(n)) {
            inner.push(chars[i + 1]);
            i += 2;
            continue;
        }
        if c == '*' && chars[i + 1] == '*' {
            if inner.trim().is_empty() {
                return None;
            }
            return Some((inner, i + 2));
        }
        inner.push(c);
        i += 1;
    }
    None
}

/// `::種類[id]` / `::setlist[id]{from=1 to=3}` を読む。
fn parse_embed(line: &str) -> Result<Embed, ErrorKind> {
    let rest = &line[2..];
    let open = rest.find('[').ok_or(ErrorKind::EmbedInvalid)?;
    let kind = &rest[..open];
    if !EMBED_KINDS.contains(&kind) {
        return Err(ErrorKind::EmbedKind);
    }
    let after = &rest[open + 1..];
    let close = after.find(']').ok_or(ErrorKind::EmbedInvalid)?;
    let id = percent_decode(&after[..close]).ok_or(ErrorKind::EmbedInvalid)?;
    let max = if kind == "web" { MAX_WEB_URL_BYTES } else { MAX_LINK_ID_BYTES };
    if id.is_empty() || id.len() > max || id.chars().any(|c| c.is_control() || (kind == "web" && c.is_whitespace())) {
        return Err(ErrorKind::EmbedInvalid);
    }
    if kind == "web" && web_host(&id).is_none() {
        return Err(ErrorKind::EmbedInvalid);
    }
    let tail = after[close + 1..].trim();
    if kind == "song" && !tail.is_empty() {
        let attrs = tail.strip_prefix('{').and_then(|t| t.strip_suffix('}')).ok_or(ErrorKind::EmbedInvalid)?;
        let size = match attrs.trim().split_once('=') {
            Some(("size", v)) => SongSize::from_word(v).ok_or(ErrorKind::EmbedInvalid)?,
            _ => return Err(ErrorKind::EmbedInvalid),
        };
        return Ok(Embed { kind: kind.to_string(), id, range: None, size: Some(size), hidden: false });
    }
    let mut hidden = false;
    let range = if tail.is_empty() {
        if kind == "lyrics" {
            return Err(ErrorKind::EmbedInvalid);
        }
        None
    } else {
        if kind != "setlist" && kind != "lyrics" {
            return Err(ErrorKind::EmbedInvalid);
        }
        let attrs = tail.strip_prefix('{').and_then(|t| t.strip_suffix('}')).ok_or(ErrorKind::EmbedInvalid)?;
        let (mut from, mut to) = (None, None);
        for part in attrs.split_whitespace() {
            if part == "hidden" && kind == "setlist" && !hidden {
                hidden = true;
                continue;
            }
            let (k, v) = part.split_once('=').ok_or(ErrorKind::EmbedInvalid)?;
            let n: u32 = v.parse().map_err(|_| ErrorKind::EmbedInvalid)?;
            match k {
                "from" if from.is_none() => from = Some(n),
                "to" if to.is_none() => to = Some(n),
                _ => return Err(ErrorKind::EmbedInvalid),
            }
        }
        match (from, to) {
            (Some(f), Some(t)) if kind == "lyrics" && f >= 1 && f <= t && t - f < MAX_LYRIC_LINES => Some((f, t)),
            (Some(f), Some(t)) if kind == "setlist" && f >= 1 && f <= t && t <= MAX_SETLIST_POSITION => Some((f, t)),
            (None, None) if hidden => None,
            _ => return Err(ErrorKind::EmbedInvalid),
        }
    };
    Ok(Embed { kind: kind.to_string(), id, range, size: None, hidden })
}

/// `https://` の URL の host (小文字)。https でない・host が無いなら None。
pub fn web_host(url: &str) -> Option<String> {
    let rest = url.strip_prefix("https://")?;
    let host = rest.split(['/', '?', '#']).next()?;
    if host.is_empty() || host.contains('@') || host.contains(':') {
        return None;
    }
    Some(host.to_ascii_lowercase())
}

impl Embed {
    /// `web` の差し込みを画像として出すか (host が [`IMAGE_HOSTS`] のどれか、またはノートの画像置き場)。
    pub fn is_web_image(&self) -> bool {
        self.kind == "web" && (self.is_own_image() || web_host(&self.id).is_some_and(|h| IMAGE_HOSTS.contains(&h.as_str())))
    }

    /// ノートの画像置き場 ([`OWN_IMAGE_PREFIX`]) に上げた画像か。名前は英小文字と数字、拡張子は 4 種だけ。
    pub fn is_own_image(&self) -> bool {
        self.kind == "web" && own_image_file(&self.id).is_some()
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
    matches!(c, '\\' | '[' | ']' | '(' | ')' | '#' | '-' | '!' | '*' | '>' | ':')
}

/// 寄せの囲みの行なら、`:::` の後ろの言葉 (閉じる行は空)。
fn fence_line(line: &str) -> Option<&str> {
    let rest = line.strip_prefix(":::")?;
    (rest.is_empty() || rest.starts_with(' ')).then(|| rest.trim())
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

/// `[[` の位置から `[[言葉]]` を読む。読めたら (言葉, 次の位置)。中に `[` があれば読まない。
fn term_at(chars: &[char], start: usize) -> Option<(String, usize)> {
    let mut word = String::new();
    let mut i = start + 2;
    loop {
        let c = *chars.get(i)?;
        if c == ']' {
            return (chars.get(i + 1) == Some(&']')).then_some((word, i + 2));
        }
        if c == '[' {
            return None;
        }
        word.push(c);
        i += 1;
    }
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
    // 言葉のページは、そろえた形の言葉だけを id にする (同じ言葉が 2 つのページに割れないように)。
    if kind == "term" && term_id(&id).as_deref() != Some(id.as_str()) {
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
            '%' | '(' | ')' | ' ' | '\\' | '[' | ']' | '{' | '}' => {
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
    let chars: Vec<char> = s.chars().collect();
    for (i, &c) in chars.iter().enumerate() {
        // `*` は `**` (太字の印) になりうるときだけ。1 つきりの `*` はそのまま。
        if matches!(c, '\\' | '[' | ']') || (c == '*' && chars.get(i + 1) == Some(&'*')) {
            out.push('\\');
        }
        out.push(c);
    }
}

/// 段落・項目の 1 行の頭が書き方に読まれないように `\` を足す。
fn escape_line_start(line: &str) -> String {
    let t = line.trim_start();
    let needs = heading_level(t).is_some()
        || t.starts_with("- ")
        || quote_body(t).is_some()
        || is_rule(t)
        || t.starts_with("::");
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
            Inline::Strong(t) => {
                out.push_str("**");
                // 太字の中の `*` はすべて `\*` にする (終わりの `**` と取り違えないように)。
                for c in t.chars() {
                    if matches!(c, '\\' | '[' | ']' | '*') {
                        out.push('\\');
                    }
                    out.push(c);
                }
                out.push_str("**");
            }
            // 言葉のページへのリンクで、見える文字が言葉そのものなら短い形で書き戻す。
            Inline::Link { text, kind, id } if kind == "term" && text == id => {
                out.push_str("[[");
                out.push_str(id);
                out.push_str("]]");
            }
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
            Inline::Text(t) | Inline::Strong(t) => t.as_str(),
            Inline::Link { text, .. } => text.as_str(),
        })
        .collect()
}

fn blocks_markdown(blocks: &[Block]) -> String {
    blocks
        .iter()
        .map(|b| match b {
            Block::Heading(t) => {
                let mut s = String::from("## ");
                escape_text(t, &mut s);
                s
            }
            Block::LargeHeading(t) => {
                let mut s = String::from("# ");
                escape_text(t, &mut s);
                s
            }
            Block::Aligned { align, blocks } => format!("::: {}\n{}\n:::", align.word(), blocks_markdown(blocks)),
            Block::Paragraph(inlines) => inlines_to_markdown(inlines),
            Block::List(items) => items
                .iter()
                .map(|it| format!("- {}", inlines_to_markdown(it).replace('\n', " ")))
                .collect::<Vec<_>>()
                .join("\n"),
            Block::Quote(inlines) => inlines_to_markdown(inlines)
                .split('\n')
                .map(|l| if l.is_empty() { ">".to_string() } else { format!("> {l}") })
                .collect::<Vec<_>>()
                .join("\n"),
            Block::Rule => "---".to_string(),
            Block::Embed(e) => {
                let mut s = format!("::{}[{}]", e.kind, percent_encode_id(&e.id));
                match (e.range, e.hidden) {
                    (Some((f, t)), true) => s.push_str(&format!("{{from={f} to={t} hidden}}")),
                    (Some((f, t)), false) => s.push_str(&format!("{{from={f} to={t}}}")),
                    (None, true) => s.push_str("{hidden}"),
                    (None, false) => {}
                }
                if let Some(size) = e.size {
                    s.push_str(&format!("{{size={}}}", size.word()));
                }
                s
            }
        })
        .collect::<Vec<_>>()
        .join("\n\n")
}

impl Doc {
    /// 決まった形の Markdown に書き戻す (保存する本文)。末尾は改行 1 つ。
    pub fn to_markdown(&self) -> String {
        let mut s = blocks_markdown(&self.blocks);
        s.push('\n');
        s
    }

    /// 寄せの中も含めて、上から順に並べた見出し・段落など (寄せのまとまりそのものは出さない)。
    pub fn flat_blocks(&self) -> Vec<&Block> {
        let mut out = Vec::new();
        for b in &self.blocks {
            match b {
                Block::Aligned { blocks, .. } => out.extend(blocks.iter()),
                b => out.push(b),
            }
        }
        out
    }

    /// 書式を抜いた文字 (小見出し・段落・項目を改行でつなぐ)。
    pub fn plain_text(&self) -> String {
        let mut lines = Vec::new();
        for b in self.flat_blocks() {
            match b {
                Block::Heading(t) | Block::LargeHeading(t) => lines.push(t.clone()),
                Block::Paragraph(inlines) => lines.push(inlines_plain(inlines)),
                Block::List(items) => lines.extend(items.iter().map(|it| inlines_plain(it))),
                Block::Quote(inlines) => lines.push(inlines_plain(inlines)),
                Block::Rule | Block::Embed(_) | Block::Aligned { .. } => {}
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
        self.flat_blocks()
            .into_iter()
            .map(|b| match b {
                Block::List(items) => items.len(),
                _ => 1,
            })
            .sum()
    }

    /// 差し込んだもの (書いた順、重なりは除く)。記事と曲・公演などを結ぶのに使う。
    pub fn embeds(&self) -> Vec<&Embed> {
        let mut out: Vec<&Embed> = Vec::new();
        for b in &self.blocks {
            if let Block::Embed(e) = b {
                if !out.iter().any(|o| o.kind == e.kind && o.id == e.id) {
                    out.push(e);
                }
            }
        }
        out
    }

    /// アプリ内リンクの行き先 (書いた順、重なりは除く)。種類と id。
    pub fn links(&self) -> Vec<(&str, &str)> {
        fn push<'a>(inlines: &'a [Inline], out: &mut Vec<(&'a str, &'a str)>) {
            for i in inlines {
                if let Inline::Link { kind, id, .. } = i {
                    if !out.iter().any(|(k, d)| k == kind && d == id) {
                        out.push((kind.as_str(), id.as_str()));
                    }
                }
            }
        }
        let mut out: Vec<(&str, &str)> = Vec::new();
        for b in self.flat_blocks() {
            match b {
                Block::Paragraph(i) | Block::Quote(i) => push(i, &mut out),
                Block::List(items) => items.iter().for_each(|i| push(i, &mut out)),
                _ => {}
            }
        }
        out
    }

    /// 一覧と記事の頭に出す文。最初の段落 (無ければ最初の項目) の頭 [`PREVIEW_CHARS`] 字。
    pub fn preview(&self) -> Option<String> {
        let flat = self.flat_blocks();
        let first = flat
            .iter()
            .find_map(|b| match b {
                Block::Paragraph(i) => Some(inlines_plain(i)),
                _ => None,
            })
            .or_else(|| {
                flat.iter().find_map(|b| match b {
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

/// HTML に描くときに、表示する側が決めること (URL の形と、差し込みの中身)。
pub trait HtmlRenderer {
    /// アプリ内リンクの行き先。None ならリンクにせず文字だけ出す。
    fn link_href(&self, kind: &str, id: &str) -> Option<String>;
    /// 差し込みの HTML (DB から描く)。None なら何も出さない (消えた曲など)。
    /// `web` は [`default_web_embed_html`] を使える。
    fn embed_html(&self, embed: &Embed) -> Option<String>;
}

/// HTML の文字として出すための置き換え。
pub fn escape_html(s: &str) -> String {
    let mut out = String::with_capacity(s.len());
    for c in s.chars() {
        match c {
            '&' => out.push_str("&amp;"),
            '<' => out.push_str("&lt;"),
            '>' => out.push_str("&gt;"),
            '"' => out.push_str("&quot;"),
            '\'' => out.push_str("&#39;"),
            c => out.push(c),
        }
    }
    out
}

/// ノートの画像置き場の URL なら、その名前 (`<id>.<ext>`)。
pub fn own_image_file(url: &str) -> Option<&str> {
    let file = url.strip_prefix(OWN_IMAGE_PREFIX)?;
    let (id, ext) = file.split_once('.')?;
    let ok_id = (8..=32).contains(&id.len()) && id.bytes().all(|b| b.is_ascii_lowercase() || b.is_ascii_digit());
    (ok_id && ["jpg", "png", "webp", "gif"].contains(&ext)).then_some(file)
}

/// `web` の差し込みの決まった描き方。画像を出せる所は `<img>` (読み手の情報を渡しすぎないよう
/// referrerpolicy を絞る)、ほかは host を見せるリンクの札。リンクは nofollow・別タブ。
pub fn default_web_embed_html(embed: &Embed) -> Option<String> {
    let host = web_host(&embed.id)?;
    let url = escape_html(&embed.id);
    if embed.is_own_image() {
        // 自前の画像は出どころを書かない (書き手が上げたもの)。大きい元画像へのリンクも付けない。
        return Some(format!(
            "<figure class=\"note-embed note-embed--image\"><img src=\"{url}\" alt=\"\" loading=\"lazy\" decoding=\"async\"></figure>"
        ));
    }
    if embed.is_web_image() {
        return Some(format!(
            "<figure class=\"note-embed note-embed--image\"><a href=\"{url}\" rel=\"nofollow noopener noreferrer\" target=\"_blank\"><img src=\"{url}\" alt=\"\" loading=\"lazy\" decoding=\"async\" referrerpolicy=\"no-referrer\"></a><figcaption>{}</figcaption></figure>",
            escape_html(&host)
        ));
    }
    Some(format!(
        "<a class=\"note-embed note-embed--web\" href=\"{url}\" rel=\"nofollow noopener noreferrer ugc\" target=\"_blank\"><span class=\"note-embed__host\">{}</span><span class=\"note-embed__url\">{url}</span></a>",
        escape_html(&host)
    ))
}

fn inlines_html(inlines: &[Inline], r: &dyn HtmlRenderer, out: &mut String) {
    for inline in inlines {
        match inline {
            Inline::Text(t) => out.push_str(&escape_html(t).replace('\n', "<br>")),
            Inline::Strong(t) => {
                out.push_str("<strong>");
                out.push_str(&escape_html(t));
                out.push_str("</strong>");
            }
            Inline::Link { text, kind, id } => match r.link_href(kind, id) {
                Some(href) => {
                    out.push_str(&format!("<a href=\"{}\">", escape_html(&href)));
                    out.push_str(&escape_html(text));
                    out.push_str("</a>");
                }
                None => out.push_str(&escape_html(text)),
            },
        }
    }
}

impl Doc {
    /// HTML に描く。文字はすべて置き換えるので、本文から HTML やスクリプトは入らない。
    /// 記事の題が `<h1>`。見出しの一番上の段が `<h2>` (Web の目次が拾う): 大見出しのある本文では
    /// 大見出しが `<h2 class="h-large">`、小見出しが 1 段下の `<h3>`。大見出しが無ければ小見出しが `<h2>`。
    /// 寄せは `<div class="align-center">` / `<div class="align-right">` で囲む (inline style は CSP で落ちる)。
    pub fn to_html(&self, r: &dyn HtmlRenderer) -> String {
        let has_large = self.flat_blocks().iter().any(|b| matches!(b, Block::LargeHeading(_)));
        let mut out = String::new();
        blocks_html(&self.blocks, r, has_large, &mut out);
        out
    }
}

fn blocks_html(blocks: &[Block], r: &dyn HtmlRenderer, has_large: bool, out: &mut String) {
    {
        for b in blocks {
            match b {
                Block::Heading(t) if has_large => out.push_str(&format!("<h3>{}</h3>", escape_html(t))),
                Block::Heading(t) => out.push_str(&format!("<h2>{}</h2>", escape_html(t))),
                Block::LargeHeading(t) => out.push_str(&format!("<h2 class=\"h-large\">{}</h2>", escape_html(t))),
                Block::Aligned { align, blocks } => {
                    out.push_str(&format!("<div class=\"align-{}\">", align.word()));
                    blocks_html(blocks, r, has_large, out);
                    out.push_str("</div>");
                }
                Block::Paragraph(inlines) => {
                    out.push_str("<p>");
                    inlines_html(inlines, r, out);
                    out.push_str("</p>");
                }
                Block::List(items) => {
                    out.push_str("<ul>");
                    for it in items {
                        out.push_str("<li>");
                        inlines_html(it, r, out);
                        out.push_str("</li>");
                    }
                    out.push_str("</ul>");
                }
                Block::Quote(inlines) => {
                    out.push_str("<blockquote><p>");
                    inlines_html(inlines, r, out);
                    out.push_str("</p></blockquote>");
                }
                Block::Rule => out.push_str("<hr>"),
                // 伏せた差し込みは読む側に出さない (本文に残すのは書き手が戻せるように)。
                Block::Embed(e) if e.hidden => {}
                Block::Embed(e) => {
                    if let Some(h) = r.embed_html(e) {
                        out.push_str(&h);
                    }
                }
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn parse_strict_g(src: &str) -> Result<Doc, ArticleError> {
        parse_strict(src, Syntax::GLOSSARY)
    }

    #[test]
    fn term_links() {
        let doc = parse_strict_g("[[ 幕間  の 曲 ]]と[あの言葉](term:幕間)、[[]]").unwrap();
        assert_eq!(
            doc.blocks,
            vec![Block::Paragraph(vec![
                link("幕間 の 曲", "term", "幕間 の 曲"),
                Inline::Text("と".into()),
                link("あの言葉", "term", "幕間"),
                Inline::Text("、[[]]".into()),
            ])]
        );
        assert_eq!(doc.to_markdown(), "[[幕間 の 曲]]と[あの言葉](term:幕間)、\\[\\[\\]\\]\n");
        assert_eq!(parse_strict_g(&doc.to_markdown()).unwrap(), doc);
        assert_eq!(parse_strict_g(&format!("[[{}]]", "あ".repeat(41))).unwrap_err().kind, ErrorKind::LinkIdInvalid);
        assert_eq!(parse_strict_g("[x](term:%20幕間)").unwrap_err().kind, ErrorKind::LinkIdInvalid);
        assert_eq!(term_id(" UO  曲 "), Some("UO 曲".into()));
        assert_eq!(term_id("a\nb").as_deref(), Some("a b"));
        assert_eq!(term_id("a\u{7}b"), None);
        assert_eq!(term_id("a]b"), None);
    }

    #[test]
    fn lists_off_reads_dash_as_text() {
        let doc = parse("- 項目", Syntax { lists: false, ..Syntax::GLOSSARY });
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

    fn parse_strict_n(src: &str) -> Result<Doc, ArticleError> {
        parse_strict(src, Syntax::NOTE)
    }

    #[test]
    fn note_reads_bold_quotes_rules_and_embeds() {
        let src = "とても**よかった**。\n\n> 引用の1行目\n> [曲](song:s1)の2行目\n\n---\n\n::setlist[show%201]{from=19 to=21}\n::idol[i9]\n";
        let doc = parse_strict_n(src).unwrap();
        assert_eq!(
            doc.blocks,
            vec![
                Block::Paragraph(vec![Inline::Text("とても".into()), Inline::Strong("よかった".into()), Inline::Text("。".into())]),
                Block::Quote(vec![Inline::Text("引用の1行目\n".into()), link("曲", "song", "s1"), Inline::Text("の2行目".into())]),
                Block::Rule,
                Block::Embed(Embed { kind: "setlist".into(), id: "show 1".into(), range: Some((19, 21)), size: None, hidden: false }),
                Block::Embed(Embed { kind: "idol".into(), id: "i9".into(), range: None, size: None, hidden: false }),
            ]
        );
        assert_eq!(doc.to_markdown(), src.replace("}\n::idol", "}\n\n::idol"));
        assert_eq!(parse_strict_n(&doc.to_markdown()).unwrap(), doc);
        assert_eq!(doc.embeds().len(), 2);
        assert_eq!(doc.char_count(), "とてもよかった。".chars().count() + "引用の1行目曲の2行目".chars().count());
    }

    #[test]
    fn note_large_headings_and_aligns_round_trip() {
        let src = "# LOVE-Party\n\n## MC\n\n::: center\n# 真ん中\n\n「ありがとう」\n:::\n\n::: right\n— 締めの挨拶より\n:::\n";
        let doc = parse_strict_n(src).unwrap();
        assert_eq!(
            doc.blocks,
            vec![
                Block::LargeHeading("LOVE-Party".into()),
                Block::Heading("MC".into()),
                Block::Aligned {
                    align: Align::Center,
                    blocks: vec![Block::LargeHeading("真ん中".into()), Block::Paragraph(vec![Inline::Text("「ありがとう」".into())])],
                },
                Block::Aligned { align: Align::Right, blocks: vec![Block::Paragraph(vec![Inline::Text("— 締めの挨拶より".into())])] },
            ]
        );
        assert_eq!(doc.to_markdown(), src);
        assert_eq!(doc.char_count(), "LOVE-PartyMC真ん中「ありがとう」— 締めの挨拶より".chars().count());
        assert_eq!(doc.block_count(), 5);
        assert_eq!(doc.preview().as_deref(), Some("「ありがとう」"));
        // 用語辞典では大見出しも寄せも使えない。
        assert_eq!(parse_strict_g("# 大").unwrap_err().kind, ErrorKind::HeadingLevel);
        assert_eq!(parse("::: center\n文\n:::", Syntax::GLOSSARY).blocks.len(), 1);
        // 段落の頭の `# ` `::: ` は書き戻しで守る。
        let doc = Doc { blocks: vec![Block::Paragraph(vec![Inline::Text("# 文\n::: center".into())])] };
        assert_eq!(parse_strict_n(&doc.to_markdown()).unwrap(), doc);
    }

    #[test]
    fn note_align_rejects_bad_fences() {
        assert_eq!(parse_strict_n("::: left\n文\n:::").unwrap_err().kind, ErrorKind::AlignInvalid);
        assert_eq!(parse_strict_n("::: center\n文").unwrap_err().kind, ErrorKind::AlignInvalid);
        assert_eq!(parse_strict_n("文\n\n:::").unwrap_err().kind, ErrorKind::AlignInvalid);
        assert_eq!(parse_strict_n("::: center\n- 項目\n:::").unwrap_err().kind, ErrorKind::AlignInvalid);
        // 表示の読みは失敗しない: 閉じ忘れは最後まで寄せ、寄せられないものは寄せずに置く。
        let doc = parse("::: right\n文\n\n- 項目\n\n後", Syntax::NOTE);
        assert_eq!(
            doc.blocks,
            vec![
                Block::Aligned { align: Align::Right, blocks: vec![Block::Paragraph(vec![Inline::Text("文".into())])] },
                Block::List(vec![vec![Inline::Text("項目".into())]]),
                Block::Aligned { align: Align::Right, blocks: vec![Block::Paragraph(vec![Inline::Text("後".into())])] },
            ]
        );
    }

    #[test]
    fn html_large_headings_shift_small_ones_and_aligns_use_classes() {
        struct R;
        impl HtmlRenderer for R {
            fn link_href(&self, _: &str, _: &str) -> Option<String> {
                None
            }
            fn embed_html(&self, _: &Embed) -> Option<String> {
                None
            }
        }
        let doc = parse("# 大\n\n## 小\n\n::: center\n真ん中\n:::", Syntax::NOTE);
        assert_eq!(doc.to_html(&R), "<h2 class=\"h-large\">大</h2><h3>小</h3><div class=\"align-center\"><p>真ん中</p></div>");
        assert_eq!(parse("## 小", Syntax::NOTE).to_html(&R), "<h2>小</h2>");
    }

    #[test]
    fn glossary_keeps_note_syntax_as_text() {
        let doc = parse_strict_g("**太字**\n> 引用\n---\n::song[a]").unwrap();
        assert_eq!(doc.blocks, vec![Block::Paragraph(vec![Inline::Text("**太字**\n> 引用\n---\n::song[a]".into())])]);
        // 書き戻した形を NOTE で読んでも同じ文字になる (行頭と ** は \ で守る)。
        let md = doc.to_markdown();
        assert_eq!(parse_strict_n(&md).unwrap().plain_text(), doc.plain_text());
        assert_eq!(parse_strict_g(&md).unwrap(), doc);
    }

    #[test]
    fn own_images_are_images_without_a_source_caption() {
        let ok = Embed { kind: "web".into(), id: "https://idollivedb.fugaapp.site/notes/img/abc123def456.jpg".into(), range: None, size: None, hidden: false };
        assert!(ok.is_own_image() && ok.is_web_image());
        assert_eq!(
            default_web_embed_html(&ok).unwrap(),
            "<figure class=\"note-embed note-embed--image\"><img src=\"https://idollivedb.fugaapp.site/notes/img/abc123def456.jpg\" alt=\"\" loading=\"lazy\" decoding=\"async\"></figure>"
        );
        for bad in [
            "https://idollivedb.fugaapp.site/notes/img/ABC123def456.jpg",
            "https://idollivedb.fugaapp.site/notes/img/abc123def456.svg",
            "https://idollivedb.fugaapp.site/notes/img/abc.jpg",
            "https://idollivedb.fugaapp.site/notes/img/abc123def456.jpg?x=1",
            "https://idollivedb.fugaapp.site/notes/abc123def456.jpg",
        ] {
            let e = Embed { kind: "web".into(), id: bad.into(), range: None, size: None, hidden: false };
            assert!(!e.is_own_image(), "{bad}");
            assert!(!e.is_web_image(), "{bad}");
        }
    }

    #[test]
    fn song_embed_size_round_trips() {
        let doc = parse("::song[s1]{size=small}\n\n::song[s2]{size=large}\n\n::song[s3]", Syntax::NOTE);
        let sizes: Vec<_> = doc.embeds().iter().map(|e| e.size).collect();
        assert_eq!(sizes, vec![Some(SongSize::Small), Some(SongSize::Large), None]);
        assert_eq!(doc.to_markdown(), "::song[s1]{size=small}\n\n::song[s2]{size=large}\n\n::song[s3]\n");
        // 曲のほか・知らない語・範囲との混ぜ書きは差し込みにしない。
        for bad in ["::song[s1]{size=huge}", "::song[s1]{from=1 to=2}", "::idol[i1]{size=small}", "::setlist[sh]{size=small}"] {
            assert!(parse(bad, Syntax::NOTE).embeds().is_empty(), "{bad}");
        }
    }

    #[test]
    fn hidden_setlist_embed_round_trips_and_is_not_rendered() {
        let src = "::setlist[sh]{from=2 to=2 hidden}\n\n::setlist[sh]{from=3 to=3}\n\n::setlist[sh]{hidden}\n";
        let doc = parse_strict_n(src).unwrap();
        let hidden: Vec<_> = doc.flat_blocks().iter().filter_map(|b| if let Block::Embed(e) = b { Some(e.hidden) } else { None }).collect();
        assert_eq!(hidden, vec![true, false, true]);
        assert_eq!(doc.to_markdown(), src);
        // 伏せたものは HTML に出さない (残りの 1 曲だけ)。
        assert_eq!(doc.to_html(&TestRenderer).matches("data-embed").count(), 1);
        // 伏せられるのはセトリだけ。重ね書きも断る。
        for bad in ["::song[s1]{hidden}", "::idol[i1]{hidden}", "::lyrics[s]{from=1 to=2 hidden}", "::setlist[sh]{from=1 to=1 hidden hidden}"] {
            assert_eq!(parse_strict_n(bad).unwrap_err().kind, ErrorKind::EmbedInvalid, "{bad}");
        }
    }

    #[test]
    fn lyrics_embed_needs_a_short_range() {
        let doc = parse_strict_n("::lyrics[ml_mirai]{from=3 to=5}").unwrap();
        assert_eq!(doc.embeds()[0].range, Some((3, 5)));
        assert_eq!(embed_card_kind("lyrics"), "song");
        assert_eq!(parse_strict_n("::lyrics[ml_mirai]").unwrap_err().kind, ErrorKind::EmbedInvalid);
        assert_eq!(parse_strict_n("::lyrics[ml_mirai]{from=1 to=9}").unwrap_err().kind, ErrorKind::EmbedInvalid);
        assert!(parse_strict_n("::lyrics[ml_mirai]{from=1 to=8}").is_ok());
    }

    #[test]
    fn note_rejects_bad_embeds() {
        assert_eq!(parse_strict_n("::photo[a]").unwrap_err().kind, ErrorKind::EmbedKind);
        assert_eq!(parse_strict_n("::song[]").unwrap_err().kind, ErrorKind::EmbedInvalid);
        assert_eq!(parse_strict_n("::song[a]{from=1 to=2}").unwrap_err().kind, ErrorKind::EmbedInvalid);
        assert_eq!(parse_strict_n("::setlist[a]{from=3 to=2}").unwrap_err().kind, ErrorKind::EmbedInvalid);
        assert_eq!(parse_strict_n("::setlist[a]{from=1}").unwrap_err().kind, ErrorKind::EmbedInvalid);
        // 表示の読みでは文字のまま。
        assert_eq!(parse("::photo[a]", Syntax::NOTE).blocks, vec![Block::Paragraph(vec![Inline::Text("::photo[a]".into())])]);
    }

    #[test]
    fn note_bold_edge_cases_round_trip() {
        for src in ["a**b", "a***b", "**x*y**", "** **", "**未完", "*ひとつ*"] {
            let doc = parse(src, Syntax::NOTE);
            assert_eq!(parse_strict_n(&doc.to_markdown()).unwrap(), doc, "{src}");
        }
        let doc = Doc { blocks: vec![Block::Paragraph(vec![Inline::Strong("a*".into()), Inline::Text("*".into())])] };
        assert_eq!(parse_strict_n(&doc.to_markdown()).unwrap(), doc);
    }

    #[test]
    fn web_embeds_need_https_and_pick_images_by_host() {
        let doc = parse_strict_n("::web[https://pbs.twimg.com/media/abc?format=jpg]\n\n::web[https://www.pixiv.net/artworks/1]").unwrap();
        let embeds = doc.embeds();
        assert!(embeds[0].is_web_image());
        assert!(!embeds[1].is_web_image());
        assert_eq!(parse_strict_n(&doc.to_markdown()).unwrap(), doc);
        assert_eq!(parse_strict_n("::web[http://example.com]").unwrap_err().kind, ErrorKind::EmbedInvalid);
        assert_eq!(parse_strict_n("::web[javascript:alert(1)]").unwrap_err().kind, ErrorKind::EmbedInvalid);
        assert_eq!(parse_strict_n("::web[https://u@evil.example]").unwrap_err().kind, ErrorKind::EmbedInvalid);
    }

    struct TestRenderer;
    impl HtmlRenderer for TestRenderer {
        fn link_href(&self, kind: &str, id: &str) -> Option<String> {
            (kind == "song").then(|| format!("/songs/{id}/"))
        }
        fn embed_html(&self, e: &Embed) -> Option<String> {
            if e.kind == "web" {
                default_web_embed_html(e)
            } else {
                Some(format!("<div data-embed=\"{}\"></div>", escape_html(&e.id)))
            }
        }
    }

    #[test]
    fn html_escapes_everything_and_renders_blocks() {
        let doc = parse("## <見出し>\n\n**太**と[曲](song:a\"b)と[人](idol:x)\n2行目<script>\n\n> 引用\n\n---\n\n::song[s1]\n\n::web[https://i.imgur.com/a.png]\n\n::web[https://example.com/?q=\"x\"]", Syntax::NOTE);
        let html = doc.to_html(&TestRenderer);
        assert_eq!(
            html,
            "<h2>&lt;見出し&gt;</h2><p><strong>太</strong>と<a href=\"/songs/a&quot;b/\">曲</a>と人<br>2行目&lt;script&gt;</p><blockquote><p>引用</p></blockquote><hr><div data-embed=\"s1\"></div>\
<figure class=\"note-embed note-embed--image\"><a href=\"https://i.imgur.com/a.png\" rel=\"nofollow noopener noreferrer\" target=\"_blank\"><img src=\"https://i.imgur.com/a.png\" alt=\"\" loading=\"lazy\" decoding=\"async\" referrerpolicy=\"no-referrer\"></a><figcaption>i.imgur.com</figcaption></figure>\
<a class=\"note-embed note-embed--web\" href=\"https://example.com/?q=&quot;x&quot;\" rel=\"nofollow noopener noreferrer ugc\" target=\"_blank\"><span class=\"note-embed__host\">example.com</span><span class=\"note-embed__url\">https://example.com/?q=&quot;x&quot;</span></a>"
        );
    }
}
