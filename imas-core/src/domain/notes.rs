//! ブログ (ユーザーのブログ) を書く側の規則。
//!
//! 本文は imas-article の `Syntax::NOTE` の Markdown (読み方はあちらにだけある)。ここは
//!
//! - 種類の名前と説明 ([`note_kinds`])。Web の `KIND_LABEL` と同じ言葉。
//! - 見たまま編集 (WebView) と Markdown の行き来 ([`note_editor_json`] / [`note_markdown_from_editor_json`])。
//!   用語辞典の編集 (`articles.rs`) に、太字・引用・区切り線・差し込みを足した形。
//! - 公開の前の確かめと、サーバに断られたときの言い方。
//! - 公開したブログの URL。
//!
//! 通信の形 (パス・JSON) は `imas-live-api/src/routes/notes.ts` が契約。

use std::collections::HashMap;

use serde::{Deserialize, Serialize};

use imas_article::{Align, Block, Embed, Inline, SongSize, Syntax};

use crate::domain::display_language::{tr, trf};

/// 題の文字数の上限 (サーバの `MAX_TITLE_CHARS` と同じ)。
pub const NOTE_MAX_TITLE_CHARS: u32 = 80;

// ---------------------------------------------------------------------------
// 種類
// ---------------------------------------------------------------------------

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct NoteKindOption {
    /// API の値 (`report` / `oshi` / `songs` / `ranking` / `free`)。
    pub wire: String,
    /// 「参戦レポ」。
    pub label: String,
    /// 選ぶときに添える 1 行。
    pub hint: String,
    /// 公演から始める種類か (参戦レポ)。
    pub starts_from_show: bool,
}

const KINDS: [(&str, &str, &str); 5] = [
    ("report", "参戦レポ", "行ったライブのこと。参加した公演から始められます"),
    ("oshi", "推し語り", "担当や好きなアイドルのこと"),
    ("songs", "曲の話", "好きな曲、聴きどころ、思い出"),
    ("ranking", "ランキング", "自分だけの順位をつけて語る"),
    ("free", "自由に", "決まりなしで書く"),
];

/// 書く種類 (選ぶ順)。
pub fn note_kinds() -> Vec<NoteKindOption> {
    KINDS
        .iter()
        .map(|(w, l, h)| NoteKindOption {
            wire: (*w).into(),
            label: tr(l).into(),
            hint: tr(h).into(),
            starts_from_show: *w == "report",
        })
        .collect()
}

/// 種類の名前。知らない値は「自由に」。
pub fn note_kind_label(wire: &str) -> String {
    KINDS.iter().find(|(w, ..)| *w == wire).map_or(tr("自由に"), |(_, l, _)| tr(l)).to_string()
}

// ---------------------------------------------------------------------------
// 見たまま編集とのやりとり
// ---------------------------------------------------------------------------
//
//   {"blocks":[{"t":"h","text":"MC"}, {"t":"h","text":"DAY1","big":true,"align":"center"},
//              {"t":"p","runs":[{"text":"とても"},{"text":"よかった","b":true},{"text":"曲","kind":"song","id":"s1"}]},
//              {"t":"ul","items":[[{"text":"項目"}]]},
//              {"t":"q","runs":[{"text":"引用"}]},
//              {"t":"hr"},
//              {"t":"embed","kind":"setlist","id":"show_1","from":19,"to":21,"caption":"…","image":false}]}
//
// `caption` と `image` と `song` は見せるためだけのもので、Markdown に戻すときは読まない。
// `big` は大見出し、`align` は見出しと段落の寄せ (`center` / `right`、左寄せは書かない)。

#[derive(Serialize, Deserialize, Default)]
struct Run {
    text: String,
    #[serde(default, skip_serializing_if = "std::ops::Not::not")]
    b: bool,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    kind: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    id: Option<String>,
}

#[derive(Serialize, Deserialize)]
#[serde(tag = "t")]
enum EditorBlock {
    #[serde(rename = "h")]
    Heading {
        text: String,
        /// 大見出し。
        #[serde(default, skip_serializing_if = "std::ops::Not::not")]
        big: bool,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        align: Option<String>,
    },
    #[serde(rename = "p")]
    Paragraph {
        runs: Vec<Run>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        align: Option<String>,
    },
    #[serde(rename = "ul")]
    List { items: Vec<Vec<Run>> },
    #[serde(rename = "q")]
    Quote { runs: Vec<Run> },
    #[serde(rename = "hr")]
    Rule,
    #[serde(rename = "embed")]
    Embed {
        kind: String,
        id: String,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        from: Option<u32>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        to: Option<u32>,
        /// 曲の差し込みの大きさ (`small` / `large`。無ければふつう)。本文に残る。
        #[serde(default, skip_serializing_if = "Option::is_none")]
        size: Option<String>,
        /// 書き手が伏せた (セトリだけ)。本文に残り、読む側には出さない。
        #[serde(default, skip_serializing_if = "std::ops::Not::not")]
        hidden: bool,
        #[serde(default, skip_serializing_if = "String::is_empty")]
        caption: String,
        #[serde(default, skip_serializing_if = "std::ops::Not::not")]
        image: bool,
        /// 書く画面で差し込みの下に小さく添える一行 (上げた画像の決まりなど。Markdown に戻すときは読まない)。
        #[serde(default, skip_serializing_if = "String::is_empty")]
        hint: String,
        /// 歌詞の差し込みを書く画面で見せる行 (アプリの中だけ。Markdown に戻すときは読まない)。
        #[serde(default, skip_serializing_if = "Vec::is_empty")]
        lines: Vec<String>,
        /// 曲の差し込みと、セトリの 1 曲だけの差し込みを、曲のカードで見せる中身 (アプリの中だけ)。
        #[serde(default, skip_serializing_if = "Option::is_none")]
        song: Option<SongCard>,
        /// 何曲目から何曲目までのセトリを、曲の行を並べて見せる中身 (アプリの中だけ。1 曲だけなら `song`)。
        #[serde(default, skip_serializing_if = "Vec::is_empty")]
        songs: Vec<SongCard>,
    },
}

/// 1 曲のカードの中身。
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Eq)]
struct SongCard {
    /// 曲順 (M12 の 12)。セトリの 1 曲だけ。曲の差し込みには無い。
    #[serde(default, skip_serializing_if = "Option::is_none")]
    no: Option<u32>,
    title: String,
    /// 歌った人・名義の 1 行。
    sub: String,
    /// ジャケの画像 (https だけ)。無ければ色の面に曲名。
    #[serde(default, skip_serializing_if = "Option::is_none")]
    art: Option<String>,
    /// 大きいカードの添え書き (作詞・作曲)。曲の差し込みだけ。
    #[serde(default, skip_serializing_if = "String::is_empty")]
    detail: String,
    /// Apple Music の曲 id (数字だけ)。あれば試聴できる。
    #[serde(default, skip_serializing_if = "Option::is_none")]
    am: Option<String>,
}

#[derive(Serialize, Deserialize)]
struct EditorDoc {
    blocks: Vec<EditorBlock>,
}

/// 本文に出てくる差し込み 1 つ (名前を引くため)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct NoteEmbedRef {
    pub kind: String,
    pub id: String,
}

/// 差し込みの名前 (曲名・公演名など。呼ぶ側が DB で引いたもの)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct NoteEmbedName {
    pub kind: String,
    pub id: String,
    pub name: String,
}

/// 本文の差し込み (`web` を除く。重なりは 1 つに)。編集画面に渡す前に名前を引く。
pub fn note_embeds(markdown: &str) -> Vec<NoteEmbedRef> {
    let doc = imas_article::parse(markdown, Syntax::NOTE);
    let mut out: Vec<NoteEmbedRef> = Vec::new();
    for e in doc.embeds() {
        if e.kind == "web" || out.iter().any(|r| r.kind == e.kind && r.id == e.id) {
            continue;
        }
        out.push(NoteEmbedRef { kind: e.kind.clone(), id: e.id.clone() });
    }
    out
}

/// 差し込みを編集画面で見せる 1 行 (「曲 · 自分REST@RT」「セトリ · 〇〇 DAY1 · 19〜21 曲目」)。
pub fn note_embed_caption(kind: &str, name: &str, from: Option<u32>, to: Option<u32>) -> String {
    let head = match kind {
        "song" => tr("曲"),
        "idol" => tr("アイドル"),
        "unit" => tr("ユニット"),
        "event" => tr("ライブ"),
        "show" => tr("公演"),
        "setlist" => tr("セトリ"),
        "lyrics" => tr("歌詞"),
        "web" => tr("リンク"),
        _ => tr("差し込み"),
    };
    let mut s = format!("{head} · {name}");
    if let (Some(f), Some(t)) = (from, to) {
        if kind == "lyrics" {
            if f == t {
                s.push_str(&trf(" · {n} 行目", &[("n", &f)]));
            } else {
                s.push_str(&trf(" · {from}〜{to} 行目", &[("from", &f), ("to", &t)]));
            }
        } else if f == t {
            s.push_str(&trf(" · {n} 曲目", &[("n", &f)]));
        } else {
            s.push_str(&trf(" · {from}〜{to} 曲目", &[("from", &f), ("to", &t)]));
        }
    }
    s
}

// ---------------------------------------------------------------------------
// 歌詞の引用 (`::lyrics[曲id]{from to}`)
// ---------------------------------------------------------------------------
//
// 行の番号は歌詞の「本文の行 (`kind == lyric`)」だけを 1 から数えたもの (Web の note-lyrics.ts と同じ)。
// 本文に歌詞の文字は持たない。書く画面で見せる行はアプリの中 (許諾内) だけ。

/// 歌詞の引用で選べる行数の上限。
pub const NOTE_LYRIC_MAX_LINES: u32 = imas_article::MAX_LYRIC_LINES;

/// 歌詞 API の 1 行 (選ぶ画面に要るところだけ)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct NoteLyricSourceLine {
    /// `lyric` / `marker` / `blank`。
    pub kind: String,
    pub text: String,
}

/// 引用で選べる行 (本文の行だけ、番号順)。振り仮名の記号は外して読める字にする。
pub fn note_lyric_quote_lines(lines: &[NoteLyricSourceLine]) -> Vec<String> {
    lines
        .iter()
        .filter(|l| l.kind == "lyric")
        .map(|l| {
            crate::domain::lyric_display::lyric_line_display(&l.text, &[], &[], &[], &[])
                .runs
                .into_iter()
                .map(|r| r.text)
                .collect::<String>()
        })
        .collect()
}

/// 選んでいる範囲 (1 から数えた行の番号、両端を含む)。
#[derive(uniffi::Record, Clone, Copy, Debug, PartialEq, Eq)]
pub struct NoteLyricRange {
    pub from: u32,
    pub to: u32,
}

/// 行を押したときの選び方。続いた行だけを [`NOTE_LYRIC_MAX_LINES`] 行まで選べる。
///
/// - 何も選んでいなければ、その行だけ。
/// - 範囲の端を押すと、その行を外す (1 行だけのときは選び直し = 何も選ばない)。
/// - 範囲の外を押すと、そこまで広げる。上限を超えるなら、押した行から上限の数だけ (押した側へ寄せる)。
/// - 範囲の中 (端以外) を押すと、その行だけから選び直す。
pub fn note_lyric_select(current: Option<NoteLyricRange>, tapped: u32) -> Option<NoteLyricRange> {
    let max = NOTE_LYRIC_MAX_LINES;
    let Some(r) = current else { return Some(NoteLyricRange { from: tapped, to: tapped }) };
    if tapped == r.from && tapped == r.to {
        return None;
    }
    if tapped == r.from {
        return Some(NoteLyricRange { from: r.from + 1, to: r.to });
    }
    if tapped == r.to {
        return Some(NoteLyricRange { from: r.from, to: r.to - 1 });
    }
    if tapped < r.from {
        let to = r.to.min(tapped + max - 1);
        return Some(NoteLyricRange { from: tapped, to });
    }
    if tapped > r.to {
        let from = r.from.max(tapped + 1 - max.min(tapped));
        return Some(NoteLyricRange { from, to: tapped });
    }
    Some(NoteLyricRange { from: tapped, to: tapped })
}

/// 歌詞の差し込みを書く画面に入れる JSON。`lines` は選んだ行 (書く画面で見せるだけ)。
pub fn note_lyrics_block_json(song_id: &str, range: NoteLyricRange, song_title: &str, lines: &[String]) -> String {
    let e = Embed { kind: "lyrics".into(), id: song_id.into(), range: Some((range.from, range.to)), size: None, hidden: false };
    let names = HashMap::from([(("lyrics".to_string(), song_id.to_string()), song_title.to_string())]);
    let mut block = embed_block(&e, &names);
    if let EditorBlock::Embed { lines: l, .. } = &mut block {
        *l = lines.to_vec();
    }
    serde_json::to_string(&block).unwrap_or_default()
}

// ---------------------------------------------------------------------------
// 画像を上げる (`POST /notes/images`)
// ---------------------------------------------------------------------------

/// 上げる前に縮める長辺 (px)。
pub const NOTE_IMAGE_MAX_EDGE: u32 = 2048;
/// 縮めた JPEG の品質。
pub const NOTE_IMAGE_JPEG_QUALITY: f64 = 0.85;
/// 上げた画像の差し込みの下に添える一行。
pub const NOTE_IMAGE_GUIDELINE: &str = "権利者のガイドラインや利用規約に従った画像だけを上げてください";

/// 画像の差し込みで使う決まった言葉。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct NoteImageTexts {
    /// 差し込みのメニューの「画像」。
    pub menu_label: String,
    /// 上げている間の一行。
    pub uploading: String,
    /// 失敗したときの見出し。
    pub failed_title: String,
    /// 差し込みの下に添える一行。
    pub guideline: String,
    /// URL で差し込むときの案内。
    pub web_prompt_hint: String,
}

pub fn note_image_texts() -> NoteImageTexts {
    NoteImageTexts {
        menu_label: tr("画像").into(),
        uploading: tr("画像を上げています").into(),
        failed_title: tr("画像を上げられませんでした").into(),
        guideline: tr(NOTE_IMAGE_GUIDELINE).into(),
        web_prompt_hint: tr("ページの URL を貼ると、リンクの札になります。X と Imgur の画像の URL は画像で出ます。自分の写真は「画像」から上げてください。").into(),
    }
}

/// 画像を上げるのが断られたときの 1 行 (`status` 0 は届かなかった)。
pub fn note_image_rejection_message(status: u16, response_json: &str) -> String {
    match status {
        0 => tr("通信できませんでした。電波のよいところでもう一度試してください。").into(),
        401 => tr("画像を上げるにはサインインが要ります。").into(),
        403 => tr("このアカウントでは画像を上げられません。").into(),
        413 => tr("画像が大きすぎます（5 MB まで）。").into(),
        415 => tr("上げられるのは JPEG・PNG・WebP・GIF の画像だけです。").into(),
        429 if response_json.contains("too many images") => {
            tr("上げられる画像の数の上限（1000 枚）に達しました。使っていない画像は 30 日で消えます。").into()
        }
        429 => tr("続けて上げすぎています。少し時間をおいて、もう一度試してください。").into(),
        400 => tr("画像を読めませんでした。別の画像で試してください。").into(),
        503 => tr("いまは画像を上げられません。時間をおいて試してください。").into(),
        _ => tr("画像を上げられませんでした。もう一度試してください。").into(),
    }
}

fn embed_block(e: &Embed, names: &HashMap<(String, String), String>) -> EditorBlock {
    let (from, to) = e.range.map_or((None, None), |(f, t)| (Some(f), Some(t)));
    let name = if e.kind == "web" {
        imas_article::web_host(&e.id).unwrap_or_else(|| e.id.clone())
    } else {
        names.get(&(e.kind.clone(), e.id.clone())).cloned().unwrap_or_else(|| tr("（見つからない項目）").into())
    };
    EditorBlock::Embed {
        kind: e.kind.clone(),
        id: e.id.clone(),
        from,
        to,
        size: e.size.map(|s| s.word().to_string()),
        hidden: e.hidden,
        // 上げた画像は「画像」、X・Imgur の画像は「画像 · 置き場」、ほかの web は「リンク · ホスト」。
        caption: if e.is_own_image() {
            tr("画像").into()
        } else if e.is_web_image() {
            trf("画像 · {name}", &[("name", &name)])
        } else {
            note_embed_caption(&e.kind, &name, from, to)
        },
        image: e.is_web_image(),
        hint: if e.is_own_image() { tr(NOTE_IMAGE_GUIDELINE).into() } else { String::new() },
        lines: Vec::new(),
        song: None,
        songs: Vec::new(),
    }
}

fn runs_of(inlines: &[Inline]) -> Vec<Run> {
    inlines
        .iter()
        .map(|i| match i {
            Inline::Text(t) => Run { text: t.clone(), ..Run::default() },
            Inline::Strong(t) => Run { text: t.clone(), b: true, ..Run::default() },
            Inline::Link { text, kind, id } => Run { text: text.clone(), kind: Some(kind.clone()), id: Some(id.clone()), b: false },
        })
        .collect()
}

/// 本文を編集画面に渡す JSON にする。`names` は [`note_embeds`] の名前を引いたもの。
/// `songs` は本文に出てくる公演のセトリ (1 曲だけの差し込みを曲のカードで見せるため。無ければ札で見せる)。
/// `cards` は本文に出てくる曲の差し込みの中身 ([`note_embedded_song_ids`] の曲。無ければ札で見せる)。
pub fn note_editor_json(markdown: &str, names: &[NoteEmbedName], songs: &[NoteSetlistSong], cards: &[NoteSong]) -> String {
    let names: HashMap<(String, String), String> =
        names.iter().map(|n| ((n.kind.clone(), n.id.clone()), n.name.clone())).collect();
    let doc = imas_article::parse(markdown, Syntax::NOTE);
    let mut blocks = Vec::new();
    for b in &doc.blocks {
        match b {
            Block::Aligned { align, blocks: inner } => {
                blocks.extend(inner.iter().map(|b| editor_block(b, &names, songs, cards, Some(align.word().to_string()))));
            }
            b => blocks.push(editor_block(b, &names, songs, cards, None)),
        }
    }
    serde_json::to_string(&EditorDoc { blocks }).unwrap_or_else(|_| r#"{"blocks":[]}"#.into())
}

fn editor_block(
    b: &Block,
    names: &HashMap<(String, String), String>,
    songs: &[NoteSetlistSong],
    cards: &[NoteSong],
    align: Option<String>,
) -> EditorBlock {
    match b {
        Block::Heading(t) => EditorBlock::Heading { text: t.clone(), big: false, align },
        Block::LargeHeading(t) => EditorBlock::Heading { text: t.clone(), big: true, align },
        Block::Paragraph(i) => EditorBlock::Paragraph { runs: runs_of(i), align },
        Block::List(items) => EditorBlock::List { items: items.iter().map(|i| runs_of(i)).collect() },
        Block::Quote(i) => EditorBlock::Quote { runs: runs_of(i) },
        Block::Rule => EditorBlock::Rule,
        Block::Embed(e) => {
            let mut block = embed_block(e, names);
            if let EditorBlock::Embed { song, songs: rows, .. } = &mut block {
                match (e.kind.as_str(), e.range) {
                    ("setlist", Some((f, t))) => fill_setlist_cards(song, rows, songs, &e.id, f, t),
                    ("song", _) => *song = cards.iter().find(|c| c.song_id == e.id).map(single_song_card),
                    _ => {}
                }
            }
            block
        }
        // 寄せの中に寄せは無い (読み方が作らない)。
        Block::Aligned { .. } => EditorBlock::Rule,
    }
}

/// セトリの差し込みの見せる中身。1 曲だけなら曲のカード、何曲かなら曲の行を並べる。
/// セトリが読めなかった (`songs` に無い) ときは札のまま。
fn fill_setlist_cards(song: &mut Option<SongCard>, rows: &mut Vec<SongCard>, songs: &[NoteSetlistSong], show_id: &str, from: u32, to: u32) {
    let mut found: Vec<&NoteSetlistSong> =
        songs.iter().filter(|s| s.show_id == show_id && (from..=to).contains(&s.position)).collect();
    found.sort_by_key(|s| s.position);
    found.dedup_by_key(|s| s.position);
    if from == to {
        *song = found.first().map(|s| song_card(s));
    } else {
        *rows = found.into_iter().map(song_card).collect();
    }
}

fn song_card(s: &NoteSetlistSong) -> SongCard {
    SongCard {
        no: Some(s.position),
        title: s.title.clone(),
        sub: s.sub.clone(),
        art: note_artwork_url(s.artwork_url.as_deref()),
        detail: String::new(),
        am: note_apple_music_id(s.apple_music_id.as_deref()),
    }
}

fn single_song_card(s: &NoteSong) -> SongCard {
    SongCard {
        no: None,
        title: s.title.clone(),
        sub: s.sub.clone(),
        art: note_artwork_url(s.artwork_url.as_deref()),
        detail: s.detail.clone(),
        am: note_apple_music_id(s.apple_music_id.as_deref()),
    }
}

/// 曲を 1 つ差し込むときに編集画面へ渡す JSON (ブロック 1 つ)。セトリの 1 曲と同じ曲のカードで見せる (曲順は無し)。
pub fn note_song_block_json(song: &NoteSong) -> String {
    let e = Embed { kind: "song".into(), id: song.song_id.clone(), range: None, size: None, hidden: false };
    let names = HashMap::from([(("song".to_string(), song.song_id.clone()), song.title.clone())]);
    let mut block = embed_block(&e, &names);
    if let EditorBlock::Embed { song: card, .. } = &mut block {
        *card = Some(single_song_card(song));
    }
    serde_json::to_string(&block).unwrap_or_default()
}

/// 本文に出てくる曲の差し込みの曲 id (重なりは 1 つに)。読み込む前に曲のカードの中身を引く。
pub fn note_embedded_song_ids(markdown: &str) -> Vec<String> {
    note_embeds(markdown).into_iter().filter(|e| e.kind == "song").map(|e| e.id).collect()
}

/// 曲のカードに載せるジャケ。https の URL だけ通す (書く面の img に入る)。
fn note_artwork_url(url: Option<&str>) -> Option<String> {
    url.filter(|u| u.starts_with("https://") && u.len() <= 2048).map(str::to_string)
}

/// 試聴に使う Apple Music の曲 id。数字だけ通す (埋め込みプレイヤーの URL に入る)。
fn note_apple_music_id(id: Option<&str>) -> Option<String> {
    id.filter(|i| !i.is_empty() && i.len() <= 20 && i.bytes().all(|b| b.is_ascii_digit())).map(str::to_string)
}

fn align_of(word: Option<&str>) -> Option<Align> {
    word.and_then(Align::from_word)
}

/// 見出し・段落を、寄せごとにまとめて置く (続いた同じ寄せは 1 つの囲みに)。
fn push_aligned(blocks: &mut Vec<Block>, align: Option<Align>, block: Block) {
    match align {
        None => blocks.push(block),
        Some(a) => match blocks.last_mut() {
            Some(Block::Aligned { align: last, blocks: inner }) if *last == a => inner.push(block),
            _ => blocks.push(Block::Aligned { align: a, blocks: vec![block] }),
        },
    }
}

/// 差し込みを 1 つ足すときに編集画面へ渡す JSON (ブロック 1 つ)。`name` は表示名 (web は URL のままでよい)。
pub fn note_embed_block_json(kind: &str, id: &str, from: Option<u32>, to: Option<u32>, name: &str) -> String {
    let range = match (from, to) {
        (Some(f), Some(t)) if f >= 1 && f <= t => Some((f, t)),
        _ => None,
    };
    let e = Embed { kind: kind.into(), id: id.into(), range, size: None, hidden: false };
    let names = HashMap::from([((kind.to_string(), id.to_string()), name.to_string())]);
    serde_json::to_string(&embed_block(&e, &names)).unwrap_or_default()
}

fn inlines_of(runs: Vec<Run>) -> Vec<Inline> {
    let mut out: Vec<Inline> = Vec::new();
    for r in runs {
        if r.text.is_empty() {
            continue;
        }
        match (r.kind, r.id) {
            (Some(kind), Some(id)) if !r.text.trim().is_empty() => out.push(Inline::Link { text: r.text, kind, id }),
            // 太字は改行をまたげない (`**` は 1 行の中)。改行で割って、空白だけの所は地の文にする。
            _ if r.b => {
                for (n, line) in r.text.split('\n').enumerate() {
                    if n > 0 {
                        push_text(&mut out, "\n");
                    }
                    if line.trim().is_empty() {
                        push_text(&mut out, line);
                    } else {
                        match out.last_mut() {
                            Some(Inline::Strong(t)) => t.push_str(line),
                            _ => out.push(Inline::Strong(line.to_string())),
                        }
                    }
                }
            }
            _ => push_text(&mut out, &r.text),
        }
    }
    out
}

fn push_text(out: &mut Vec<Inline>, text: &str) {
    if text.is_empty() {
        return;
    }
    match out.last_mut() {
        Some(Inline::Text(t)) => t.push_str(text),
        _ => out.push(Inline::Text(text.to_string())),
    }
}

fn has_text(inlines: &[Inline]) -> bool {
    inlines.iter().any(|i| match i {
        Inline::Text(t) | Inline::Strong(t) => !t.trim().is_empty(),
        Inline::Link { .. } => true,
    })
}

/// 編集画面の JSON を、保存する Markdown にする (空の段落・空の項目は落とす)。読めない JSON は空文字。
pub fn note_markdown_from_editor_json(json: &str) -> String {
    let Ok(doc) = serde_json::from_str::<EditorDoc>(json) else { return String::new() };
    let mut blocks: Vec<Block> = Vec::new();
    for b in doc.blocks {
        match b {
            EditorBlock::Heading { text, big, align } => {
                let t = text.split_whitespace().collect::<Vec<_>>().join(" ");
                if !t.is_empty() {
                    let h = if big { Block::LargeHeading(t) } else { Block::Heading(t) };
                    push_aligned(&mut blocks, align_of(align.as_deref()), h);
                }
            }
            EditorBlock::Paragraph { runs, align } => {
                let i = inlines_of(runs);
                if has_text(&i) {
                    push_aligned(&mut blocks, align_of(align.as_deref()), Block::Paragraph(i));
                }
            }
            EditorBlock::Quote { runs } => {
                let i = inlines_of(runs);
                if has_text(&i) {
                    blocks.push(Block::Quote(i));
                }
            }
            EditorBlock::List { items } => {
                let items: Vec<_> = items.into_iter().map(inlines_of).filter(|i| has_text(i)).collect();
                if !items.is_empty() {
                    blocks.push(Block::List(items));
                }
            }
            EditorBlock::Rule => {
                // 頭と、続けて置いた区切り線は落とす。
                if !blocks.is_empty() && !matches!(blocks.last(), Some(Block::Rule)) {
                    blocks.push(Block::Rule);
                }
            }
            EditorBlock::Embed { kind, id, from, to, size, hidden, .. } => {
                let range = match (from, to) {
                    (Some(f), Some(t)) if f >= 1 && f <= t => Some((f, t)),
                    _ => None,
                };
                // 大きさは曲の差し込みだけ。知らない語はふつうに。
                let size = if kind == "song" { size.as_deref().and_then(SongSize::from_word) } else { None };
                // 伏せられるのはセトリだけ。
                let hidden = hidden && kind == "setlist";
                if !id.is_empty() {
                    blocks.push(Block::Embed(Embed { kind, id, range, size, hidden }));
                }
            }
        }
    }
    while matches!(blocks.last(), Some(Block::Rule)) {
        blocks.pop();
    }
    if blocks.is_empty() {
        return String::new();
    }
    // 書き戻した形をもう一度読み直してそろえる (段落の頭の `## ` などの扱いを読み方と一致させる)。
    let md = imas_article::Doc { blocks }.to_markdown();
    imas_article::parse(&md, Syntax::NOTE).to_markdown()
}

/// 本文の文字数 (書式と改行を除く)。書いている最中に小さく出す。
pub fn note_char_count(markdown: &str) -> u32 {
    imas_article::parse(markdown, Syntax::NOTE).char_count() as u32
}

// ---------------------------------------------------------------------------
// 外の画像・ページ
// ---------------------------------------------------------------------------

/// 差し込む外のページの URL を確かめる。使えるなら前後の空白を落とした URL、だめなら理由 (Err)。
pub fn note_web_url(input: &str) -> Result<String, String> {
    let url = input.trim();
    if url.is_empty() {
        return Err(tr("URL を入れてください。").into());
    }
    if imas_article::web_host(url).is_none() {
        return Err(tr("https:// で始まる URL を入れてください。").into());
    }
    match imas_article::parse_strict(&format!("::web[{url}]"), Syntax::NOTE) {
        Ok(doc) if matches!(doc.blocks.as_slice(), [Block::Embed(_)]) => Ok(url.to_string()),
        _ => Err(tr("この URL は差し込めません。").into()),
    }
}

/// 外のページの差し込みが画像として出るか (X・Imgur)。
pub fn note_web_url_is_image(url: &str) -> bool {
    Embed { kind: "web".into(), id: url.trim().into(), range: None, size: None, hidden: false }.is_web_image()
}

// ---------------------------------------------------------------------------
// 公開の前の確かめ・断られたとき
// ---------------------------------------------------------------------------

fn error_ja(reason: &str) -> &'static str {
    match reason {
        "title is required" => tr("題を入れてください。"),
        "title must be 80 characters or less" => tr("題は 80 字までです。"),
        "title has control characters" | "body has control characters" => tr("使えない文字が入っています。"),
        "markdown is required" | "body is empty" => tr("本文が空です。"),
        "body is too long" => tr("本文が長すぎます（2 万字まで）。"),
        "body has too many blocks" => tr("段落や見出しが多すぎます。"),
        "only ## headings are allowed" | "only # and ## headings are allowed" => tr("見出しは大見出しと小見出しの 2 段だけ使えます。"),
        "only headings and paragraphs can be aligned, in a closed ::: block" => tr("寄せられるのは見出しと段落だけです。"),
        "heading is empty" => tr("空の見出しがあります。"),
        "heading is too long" => tr("見出しが長すぎます（60 字まで）。"),
        "images are not allowed" => tr("画像は差し込みの「画像」から上げてください。"),
        "only in-app links are allowed" => tr("リンクはアプリの中のページにだけ張れます。外のページは差し込みで入れてください。"),
        "link text is empty" => tr("文字の無いリンクがあります。"),
        "link id is invalid" => tr("リンク先が読めないリンクがあります。"),
        "unknown embed kind" | "embed is invalid" => tr("読めない差し込みがあります。"),
        "kind is invalid" => tr("種類を選んでください。"),
        "showId is invalid" | "showIds is invalid" => tr("公演が読めません。選び直してください。"),
        "too many shows" => tr("公演は 8 つまで選べます。"),
        "you can keep 30 drafts" => tr("下書きは 30 本までです。使わない下書きを消してください。"),
        // 同じ下書きをアプリと Web で開いていて、もう一方が先に書き換えていた (書く画面は別の下書きに残してから出す)。
        "draft was changed on another device" => tr("この下書きは別の端末で書き換えられていました。こちらで書いた分は新しい下書きに残しました。"),
        _ => tr("公開できませんでした。もう一度試してください。"),
    }
}

fn with_line(msg: &str, line: Option<usize>) -> String {
    match line {
        Some(l) if l > 0 => trf("{msg}（{n} 行目あたり）", &[("msg", &msg), ("n", &l)]),
        _ => msg.to_string(),
    }
}

/// 公開の前に手元で確かめる。問題が無ければ None、あれば出す 1 行。
pub fn note_publish_problem(title: &str, markdown: &str) -> Option<String> {
    let t = title.split_whitespace().collect::<Vec<_>>().join(" ");
    if t.is_empty() {
        return Some(error_ja("title is required").into());
    }
    if t.chars().count() > NOTE_MAX_TITLE_CHARS as usize {
        return Some(error_ja("title must be 80 characters or less").into());
    }
    match imas_article::parse_strict(markdown, Syntax::NOTE) {
        Ok(_) => None,
        Err(e) => Some(with_line(error_ja(e.kind.message()), Some(e.line))),
    }
}

/// 公開・書き直し・下書きの保存が断られたときの 1 行。`status` 0 は届かなかった。
pub fn note_rejection_message(status: u16, response_json: &str) -> String {
    match status {
        0 => return tr("通信できませんでした。電波のよいところでもう一度試してください。").into(),
        401 => return tr("書くにはサインインが要ります。").into(),
        403 => return tr("このアカウントでは書けません。").into(),
        404 => return tr("このブログは見つかりませんでした。").into(),
        _ => {}
    }
    #[derive(Deserialize)]
    struct E {
        error: serde_json::Value,
    }
    let raw = serde_json::from_str::<E>(response_json)
        .ok()
        .and_then(|e| match e.error {
            serde_json::Value::String(s) => Some(s),
            serde_json::Value::Object(o) => o.get("message").and_then(|m| m.as_str()).map(str::to_string),
            _ => None,
        })
        .unwrap_or_default();
    if status == 429 {
        return if raw.contains("a day") {
            tr("公開できるのは 1 日 5 本までです。下書きに残して、明日公開してください。").into()
        } else {
            tr("少し時間をおいて、もう一度試してください。").into()
        };
    }
    let (reason, line) = match raw.rsplit_once(" (line ") {
        Some((r, rest)) => (r.to_string(), rest.trim_end_matches(')').parse::<usize>().ok()),
        None => (raw.clone(), None),
    };
    with_line(error_ja(&reason), line)
}

/// 公開したブログの Web の URL。
pub fn note_web_url_for(id: &str) -> String {
    format!("{}/notes/{}/", crate::domain::share_text::WEB_ORIGIN, id)
}

// ---------------------------------------------------------------------------
// セトリの曲を 1 曲ずつ差し込む (`::setlist[公演id]{from=n to=n}` を曲の数だけ)
// ---------------------------------------------------------------------------
//
// 感想を曲の間に挟めるように、選んだ曲を 1 曲 1 つの差し込みにする。間に何も書かなければ
// 読む側 (Web・書く画面) で続いた曲がつながった 1 つの表に見える。

/// セトリの 1 行 (選ぶ画面と、書く画面の曲のカードに使う)。Web の書く画面とは JSON (camelCase) でやりとりする。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct NoteSetlistSong {
    pub show_id: String,
    /// 曲順 (M12 の 12)。**歌った行だけを 1 から数えた番号** で、`::setlist{from to}` の範囲と、
    /// 読む側 (API の `note_render.ts` が使う web_export の `card.setlist[].no`) と同じ数え方。
    /// DB の `setlist_items.position` (DJ・音源の行も数え、1 から始まるとも限らない) ではない。
    pub position: u32,
    /// セクション (「LOVE-Party」など)。無ければ空。
    pub section: String,
    pub title: String,
    /// 歌った人・名義の 1 行 ([`note_setlist_song_sub`] で作る)。
    pub sub: String,
    /// ジャケの画像。無ければ None。
    #[serde(default)]
    pub artwork_url: Option<String>,
    /// Apple Music の曲 id (試聴に使う)。無ければ None。
    #[serde(default)]
    pub apple_music_id: Option<String>,
}

/// 曲の差し込みを曲のカードで見せる中身。Web の書く画面とは JSON (camelCase) でやりとりする。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct NoteSong {
    pub song_id: String,
    pub title: String,
    /// 歌った人の 1 行 ([`note_song_sub`] で作る。読む側の曲の札の `singer` と同じ)。無ければ空。
    #[serde(default)]
    pub sub: String,
    #[serde(default)]
    pub artwork_url: Option<String>,
    #[serde(default)]
    pub apple_music_id: Option<String>,
    /// 大きいカードの添え書き ([`note_song_detail`] で作る。読む側の曲の札の `detail` と同じ)。無ければ空。
    #[serde(default)]
    pub detail: String,
}

/// 大きい曲のカードの添え書き (「作詞 A ／ 作曲 B」。同じ人なら「作詞・作曲 A」)。どちらも無ければ空。
/// 読む側の曲の札 (web_export の `cards.rs`) もこれで作る。
pub fn note_song_detail(lyricist: Option<&str>, composer: Option<&str>) -> String {
    let clean = |v: Option<&str>| v.map(str::trim).filter(|v| !v.is_empty()).map(crate::domain::name_translations::display_credits);
    match (clean(lyricist), clean(composer)) {
        (Some(l), Some(c)) if l == c => trf("作詞・作曲 {l}", &[("l", &l)]),
        (Some(l), Some(c)) => trf("作詞 {l} ／ 作曲 {c}", &[("l", &l), ("c", &c)]),
        (Some(l), None) => trf("作詞 {l}", &[("l", &l)]),
        (None, Some(c)) => trf("作曲 {c}", &[("c", &c)]),
        (None, None) => String::new(),
    }
}

/// 曲のカードの歌った人の 1 行。読む側の曲の札 (web_export の `cards.rs` の `singer`) と同じく、
/// 表示用の名義 → ユニット名の順。どちらも無ければ空。
pub fn note_song_sub(singer_label: Option<&str>, unit_name: Option<&str>) -> String {
    [singer_label, unit_name]
        .into_iter()
        .flatten()
        .map(str::trim)
        .find(|s| !s.is_empty())
        .unwrap_or_default()
        .to_string()
}

/// 曲の差し込みを曲のカードの形にする (見つからない曲は飛ばす)。
pub fn note_songs(snap: &crate::domain::snapshot::Snapshot, song_ids: &[String]) -> Vec<NoteSong> {
    song_ids
        .iter()
        .filter_map(|id| snap.song(id))
        .map(|song| NoteSong {
            song_id: song.id.clone(),
            title: song.title.clone(),
            sub: note_song_sub(song.singer_label.as_deref(), song.unit_name.as_deref()),
            artwork_url: song.artwork_url.clone(),
            apple_music_id: song.apple_music_id.clone(),
            detail: note_song_detail(song.lyricist.as_deref(), song.composer.as_deref()),
        })
        .collect()
}

/// 選ぶ画面の 1 まとまり (セクションの見出し + 曲)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq, Serialize)]
pub struct NoteSetlistPickSection {
    /// セクションの名前。セクションの無い公演は空 (見出しを出さない)。
    pub title: String,
    pub songs: Vec<NoteSetlistSong>,
}

/// 名前を並べる上限 (超えたら「ほか N 人」)。
const SONG_SUB_NAMES: usize = 3;

/// 曲のカードの 2 行目。名義 (ユニット名) があればそれ、無ければ歌った人を 3 人まで並べ、
/// 多ければ「A・B ほか N 人」。誰も分からなければ空。
pub fn note_setlist_song_sub(unit_name: Option<&str>, performers: &[String]) -> String {
    if let Some(u) = unit_name.map(str::trim).filter(|u| !u.is_empty()) {
        return u.to_string();
    }
    if performers.len() <= SONG_SUB_NAMES {
        return performers.join(tr("・"));
    }
    trf("{names} ほか {n} 人", &[("names", &performers[..2].join(tr("・"))), ("n", &(performers.len() - 2))])
}

/// 公演のセトリを、選ぶ画面と曲のカードの形にする。歌った行だけを披露順に 1 から数える
/// (DJ・音源再生の行は選べない・数えない。web_export の `cards.rs` と同じ数え方)。
pub fn note_setlist_songs(snap: &crate::domain::snapshot::Snapshot, show_id: &str) -> Vec<NoteSetlistSong> {
    let Some(&show) = snap.show_index_by_id.get(show_id) else { return Vec::new() };
    snap.sung_items_by_show(show)
        .enumerate()
        .map(|(n, ii)| {
            let item = &snap.setlist_items[ii as usize];
            let names: Vec<String> =
                snap.performers_by_item[ii as usize].iter().map(|&i| snap.idols[i as usize].name.clone()).collect();
            let song = &snap.songs[item.song as usize];
            NoteSetlistSong {
                show_id: show_id.to_string(),
                position: n as u32 + 1,
                section: item.section.clone().unwrap_or_default(),
                title: song.title.clone(),
                sub: note_setlist_song_sub(item.unit_name.as_deref(), &names),
                artwork_url: song.artwork_url.clone(),
                apple_music_id: song.apple_music_id.clone(),
            }
        })
        .collect()
}

/// 選ぶ画面の並び。曲順に並べ、続いた同じセクションを 1 つのまとまりにする。
pub fn note_setlist_pick_sections(songs: &[NoteSetlistSong]) -> Vec<NoteSetlistPickSection> {
    let mut sorted = songs.to_vec();
    sorted.sort_by_key(|s| s.position);
    let mut out: Vec<NoteSetlistPickSection> = Vec::new();
    for s in sorted {
        match out.last_mut() {
            Some(sec) if sec.title == s.section => sec.songs.push(s),
            _ => out.push(NoteSetlistPickSection { title: s.section.clone(), songs: vec![s] }),
        }
    }
    out
}

/// 選んだ曲を書く画面に入れる JSON (差し込みのブロックの配列。曲順に、1 曲 1 つ)。
/// `show_name` は札の名前 (曲のカードで見せるので、ふつうは見えない)。
pub fn note_setlist_song_blocks_json(songs: &[NoteSetlistSong], positions: &[u32], show_name: &str) -> String {
    let mut picked: Vec<&NoteSetlistSong> = songs.iter().filter(|s| positions.contains(&s.position)).collect();
    picked.sort_by_key(|s| s.position);
    picked.dedup_by_key(|s| s.position);
    let blocks: Vec<EditorBlock> = picked
        .into_iter()
        .map(|s| {
            let e = Embed { kind: "setlist".into(), id: s.show_id.clone(), range: Some((s.position, s.position)), size: None, hidden: false };
            let names = HashMap::from([(("setlist".to_string(), s.show_id.clone()), show_name.to_string())]);
            let mut block = embed_block(&e, &names);
            if let EditorBlock::Embed { song, .. } = &mut block {
                *song = Some(song_card(s));
            }
            block
        })
        .collect();
    serde_json::to_string(&blocks).unwrap_or_else(|_| "[]".into())
}

/// セトリの差し込みの範囲 (何曲目から何曲目。両端を含む)。
#[derive(uniffi::Record, Clone, Copy, Debug, PartialEq, Eq)]
pub struct NoteSetlistRange {
    pub from: u32,
    pub to: u32,
}

/// 書く画面で、セトリの差し込みの始め (`end` が false) か終わり (true) を `value` 曲目に替える。
/// 範囲は 1〜`count` 曲目に収め、始めが終わりを越えたら、もう一方の端も同じ曲に寄せる
/// (3〜5 曲目の始めを 7 曲目にすると 7〜7 曲目)。
pub fn note_setlist_range_pick(current: NoteSetlistRange, end: bool, value: u32, count: u32) -> NoteSetlistRange {
    let count = count.max(1);
    let v = value.clamp(1, count);
    let (from, to) = (current.from.clamp(1, count), current.to.clamp(1, count));
    if end {
        NoteSetlistRange { from: from.min(v), to: v }
    } else {
        NoteSetlistRange { from: v, to: to.max(v) }
    }
}

/// 範囲を替えたセトリの差し込みを書く画面に戻す JSON (ブロック 1 つ)。伏せた印は持ち越す。
/// 1 曲だけなら曲のカード、何曲かなら曲の行を並べて見せる。
pub fn note_setlist_range_block_json(songs: &[NoteSetlistSong], show_id: &str, range: NoteSetlistRange, hidden: bool, show_name: &str) -> String {
    let from = range.from.max(1);
    let to = range.to.max(from);
    let e = Embed { kind: "setlist".into(), id: show_id.into(), range: Some((from, to)), size: None, hidden };
    let names = HashMap::from([(("setlist".to_string(), show_id.to_string()), show_name.to_string())]);
    let mut block = embed_block(&e, &names);
    if let EditorBlock::Embed { song, songs: rows, .. } = &mut block {
        fill_setlist_cards(song, rows, songs, show_id, from, to);
    }
    serde_json::to_string(&block).unwrap_or_default()
}

/// 本文に出てくる、セトリの差し込みの公演 (曲のカード・曲の行を見せるためにセトリを読む公演)。
pub fn note_setlist_song_shows(markdown: &str) -> Vec<String> {
    let doc = imas_article::parse(markdown, Syntax::NOTE);
    let mut out: Vec<String> = Vec::new();
    for b in doc.flat_blocks() {
        if let Block::Embed(e) = b {
            if e.kind == "setlist" && e.range.is_some() && !out.contains(&e.id) {
                out.push(e.id.clone());
            }
        }
    }
    out
}

// ---------------------------------------------------------------------------
// 参戦レポの公演 (同じライブの DAY1・DAY2 をまとめて 1 本に書ける)
// ---------------------------------------------------------------------------

/// 1 本の参戦レポに付けられる公演の数 (API の `MAX_NOTE_SHOWS` と同じ)。
pub const NOTE_MAX_SHOWS: u32 = 8;

/// 参戦レポの公演の候補 1 つ (参加を付けた公演など)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct NoteShowCandidate {
    pub id: String,
    pub event_id: String,
    pub event_name: String,
    pub show_name: String,
    /// `yyyy-MM-dd`。
    pub date: String,
}

/// 公演を選ぶ一覧の 1 行。押すとこの公演 (ぜんぶ) のレポになる。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct NoteShowChoice {
    /// 付ける公演 (古い順)。
    pub show_ids: Vec<String>,
    /// 行の題 (「ライブ名 DAY1・DAY2」)。
    pub label: String,
    /// まとめた行に添える 1 行 (「2 公演をまとめて」)。1 公演の行は None。
    pub hint: Option<String>,
}

/// 参戦レポ・セトリの差し込みに選べる公演か。開催日を過ぎていて (`date <= today`、どちらも
/// `yyyy-MM-dd`)、歌った行のあるセトリが入っている公演だけ。開催前やセトリ未登録の公演は
/// レポに付けても読む側に何も出ないので、選ぶ一覧から外す。
pub fn note_show_reportable(date: &str, today: &str, sung_count: u32) -> bool {
    sung_count > 0 && !date.is_empty() && date <= today
}

/// `show_ids` のうち参戦レポに選べる公演だけ (来た順のまま)。日付と歌った行の数はスナップショットから引く。
pub fn note_reportable_show_ids(snap: &crate::domain::snapshot::Snapshot, show_ids: &[String], today: &str) -> Vec<String> {
    show_ids
        .iter()
        .filter(|id| {
            let Some(&i) = snap.show_index_by_id.get(id.as_str()) else { return false };
            note_show_reportable(&snap.shows[i as usize].date, today, snap.sung_items_by_show(i).count() as u32)
        })
        .cloned()
        .collect()
}

/// 古い順 (日付が同じなら来た順のまま)。
fn oldest_first(shows: &[&NoteShowCandidate]) -> Vec<NoteShowCandidate> {
    let mut v: Vec<NoteShowCandidate> = shows.iter().map(|c| (*c).clone()).collect();
    v.sort_by(|a, b| a.date.cmp(&b.date));
    v
}

/// ライブごとに分ける (ライブは最初に出てきた順、中の公演は来た順)。
fn by_event(candidates: &[NoteShowCandidate]) -> Vec<Vec<&NoteShowCandidate>> {
    let mut groups: Vec<Vec<&NoteShowCandidate>> = Vec::new();
    for c in candidates {
        match groups.iter_mut().find(|g| g[0].event_id == c.event_id) {
            Some(g) => g.push(c),
            None => groups.push(vec![c]),
        }
    }
    groups
}

fn group_label(shows: &[NoteShowCandidate]) -> String {
    let named: Vec<(&str, &str)> = shows.iter().map(|c| (c.show_name.as_str(), c.date.as_str())).collect();
    crate::domain::show_naming::shows_group_title(&shows[0].event_name, &named)
}

/// 公演を選ぶ一覧の 1 ライブ分 (見出し + 行)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct NoteShowSection {
    /// 見出し (ライブ名)。
    pub title: String,
    pub rows: Vec<NoteShowRow>,
}

/// 見出しの下の 1 行。押すと `choice` の公演 (ぜんぶ) を選んだことになる。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct NoteShowRow {
    /// 行の題 (見出しのライブ名は繰り返さない。「DAY1」「参加した 2 公演をまとめて」)。
    pub title: String,
    /// 添える 1 行 (日付「11/22 (土)」、まとめた行は「DAY1・DAY2」)。
    pub detail: Option<String>,
    /// 選んだときに渡すもの (呼び名はライブ名入りの正式なもの)。
    pub choice: NoteShowChoice,
}

/// 公演を選ぶ一覧 (`candidates` は並べたい順。ふつうは新しい順)。
///
/// ライブごとに見出しを 1 つ立て、その下に公演を**古い順** (DAY1 → DAY2) に並べる。
/// 行にはライブ名を繰り返さず、見分け (DAY1 / 昼公演) と日付だけを出す — 長いライブ名が
/// 行ごとに繰り返されて途中で切れ、どれが同じライブか読めなくなるのを避ける。
/// `groups` で同じライブに 2 公演以上 ([`NOTE_MAX_SHOWS`] まで) 参加していれば、先頭に
/// 「参加した N 公演をまとめて」の行を置く。
/// `query` が空でなければ、ライブ名か行の題・日付に当たる行だけ残す (ライブ名に当たればそのライブは全部)。
pub fn note_show_sections(candidates: &[NoteShowCandidate], groups: bool, query: &str) -> Vec<NoteShowSection> {
    let needle = crate::domain::text_search_index::FoldedNeedle::new(query.trim());
    let mut out = Vec::new();
    for g in by_event(candidates) {
        let shows = oldest_first(&g);
        let title = shows[0].event_name.clone();
        let mut rows = Vec::new();
        if groups && shows.len() >= 2 && shows.len() <= NOTE_MAX_SHOWS as usize {
            let full = group_label(&shows);
            let days = full.strip_prefix(&title).map(str::trim).filter(|d| !d.is_empty()).map(str::to_string);
            rows.push(NoteShowRow {
                title: trf("参加した {n} 公演をまとめて", &[("n", &shows.len())]),
                detail: days,
                choice: NoteShowChoice {
                    show_ids: shows.iter().map(|c| c.id.clone()).collect(),
                    label: full,
                    hint: Some(trf("{n} 公演をまとめて", &[("n", &shows.len())])),
                },
            });
        }
        for c in &shows {
            let identity = crate::domain::show_naming::show_identity(&c.event_name, &c.show_name, &c.date);
            let label = identity.title();
            let date = crate::domain::date_display::short_with_weekday(&c.date);
            let (row_title, detail) = if identity.short.is_name() {
                (identity.short.into_text(), Some(date).filter(|d| !d.is_empty()))
            } else {
                (identity.short.into_text(), None)
            };
            rows.push(NoteShowRow {
                title: row_title,
                detail,
                choice: NoteShowChoice { show_ids: vec![c.id.clone()], label, hint: None },
            });
        }
        if !needle.is_empty() && !needle.matches(&title) {
            rows.retain(|r| needle.matches(&r.title) || needle.matches_opt(r.detail.as_deref()) || needle.matches(&r.choice.label));
        }
        if !rows.is_empty() {
            out.push(NoteShowSection { title, rows });
        }
    }
    out
}

/// 選んだ公演の呼び名 (書く画面の上・下書き)。同じライブは 1 つにまとめ、ライブが違えば「 / 」で繋ぐ。
pub fn note_shows_label(selected: &[NoteShowCandidate]) -> String {
    by_event(selected)
        .into_iter()
        .map(|g| group_label(&oldest_first(&g)))
        .collect::<Vec<_>>()
        .join(" / ")
}

/// 付ける公演の並び (古い順・重なりなし・上限まで)。送る前と読み込んだときに通す。
pub fn note_show_ids_ordered(selected: &[NoteShowCandidate]) -> Vec<String> {
    let refs: Vec<&NoteShowCandidate> = selected.iter().collect();
    let mut seen = std::collections::HashSet::new();
    oldest_first(&refs)
        .into_iter()
        .filter(|c| seen.insert(c.id.clone()))
        .take(NOTE_MAX_SHOWS as usize)
        .map(|c| c.id)
        .collect()
}

// ---------------------------------------------------------------------------
// 取り下げ・通報 (読む側)
// ---------------------------------------------------------------------------

/// この人数の通報で自動で伏せる (API の `AUTO_HIDE_REPORTS` と同じ)。
pub const NOTE_AUTO_HIDE_REPORTS: u32 = 3;

/// 通報の理由。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct NoteReportReason {
    /// API の値 (`spam` / `abuse` / `rights` / `lyrics` / `privacy` / `other`、`REPORT_REASONS` と同じ)。
    pub wire: String,
    pub label: String,
}

/// 通報の理由 (選ぶ順)。
pub fn note_report_reasons() -> Vec<NoteReportReason> {
    [
        ("spam", "スパム・宣伝"),
        ("abuse", "嫌がらせ・誹謗中傷"),
        ("rights", "権利侵害 (画像・文章の無断転載など)"),
        ("lyrics", "歌詞の転載"),
        ("privacy", "個人情報"),
        ("other", "その他"),
    ]
    .into_iter()
    .map(|(wire, label)| NoteReportReason { wire: wire.into(), label: tr(label).into() })
    .collect()
}

/// 消す・通報するで画面に出す決まった言葉。iOS と Android で同じ言葉にするため 1 か所に置く。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct NoteModerationTexts {
    /// 自分のブログの行の「ブログを消す」。
    pub delete_action: String,
    /// 消す前の確かめ。
    pub delete_confirm: String,
    /// 確かめの「消す」。
    pub delete_button: String,
    /// 消せなかったときの見出し。
    pub delete_failed_title: String,
    /// みんなの行の「通報する」。
    pub report_action: String,
    /// 通報シートの題。
    pub report_title: String,
    /// 理由の上の一行。
    pub report_lead: String,
    /// 詳細の欄の見出しと置き文字。
    pub report_detail_label: String,
    pub report_detail_placeholder: String,
    /// 通報シートの「通報する」。
    pub report_button: String,
    /// 通報シートの下の一行。
    pub report_rule: String,
    /// 通報済みのブログを開いたとき。
    pub already_reported: String,
    /// 送れたとき。
    pub reported: String,
    /// 送れなかったときの見出し。
    pub report_failed_title: String,
}

pub fn note_moderation_texts() -> NoteModerationTexts {
    NoteModerationTexts {
        delete_action: tr("ブログを消す").into(),
        delete_confirm: tr("このブログを消しますか。ページも見られなくなります。").into(),
        delete_button: tr("消す").into(),
        delete_failed_title: tr("消せませんでした").into(),
        report_action: tr("通報する").into(),
        report_title: tr("ブログを通報する").into(),
        report_lead: tr("どこが問題か選んでください").into(),
        report_detail_label: tr("詳しく (任意)").into(),
        report_detail_placeholder: tr("どの部分か、なにが問題かなど").into(),
        report_button: tr("通報する").into(),
        report_rule: trf(
            "{n}人から通報されたブログは自動で伏せ、運営が確認します。通報した人の名前は、書いた人に伝わりません。", &[("n", &NOTE_AUTO_HIDE_REPORTS)],
        ),
        already_reported: tr("このブログはもう通報しています。").into(),
        reported: tr("通報しました").into(),
        report_failed_title: tr("通報できませんでした").into(),
    }
}

/// 詳細の長さの上限 (サーバは 500 字で切る)。
pub const NOTE_REPORT_DETAIL_MAX_CHARS: usize = 500;

/// `POST /notes/:id/report` の本文。詳細は前後の空白を落とし、空なら付けない。
pub fn note_report_body_json(reason: &str, detail: &str) -> String {
    let d: String = detail.trim().chars().take(NOTE_REPORT_DETAIL_MAX_CHARS).collect();
    let mut body = serde_json::json!({ "reason": reason });
    if !d.is_empty() {
        body["detail"] = serde_json::Value::String(d);
    }
    body.to_string()
}

/// 消す・通報するが断られたときの 1 行 (`status` 0 は届かなかった)。
pub fn note_moderation_rejection_message(status: u16, response_json: &str) -> String {
    match status {
        0 => return tr("通信できませんでした。電波のよいところでもう一度試してください。").into(),
        401 => return tr("ログインが要ります。").into(),
        403 => return tr("このアカウントではできません。").into(),
        404 => return tr("このブログは見つかりませんでした。もう消えているかもしれません。").into(),
        429 => return tr("少し時間をおいて、もう一度試してください。").into(),
        _ => {}
    }
    if response_json.contains("cannot report your own note") {
        return tr("自分のブログは通報できません。").into();
    }
    if response_json.contains("reason is invalid") {
        return tr("理由を選んでください。").into();
    }
    tr("うまくいきませんでした。もう一度試してください。").into()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reportable_needs_past_date_and_sung_setlist() {
        assert!(note_show_reportable("2026-12-01", "2026-12-13", 20));
        assert!(note_show_reportable("2026-12-13", "2026-12-13", 1));
        assert!(!note_show_reportable("2026-12-14", "2026-12-13", 20), "開催前");
        assert!(!note_show_reportable("2026-12-01", "2026-12-13", 0), "セトリ未登録");
        assert!(!note_show_reportable("", "2026-12-13", 5), "日付なし");
    }

    fn cand(id: &str, event: &str, show: &str, date: &str) -> NoteShowCandidate {
        NoteShowCandidate { id: id.into(), event_id: event.into(), event_name: format!("LIVE {event}"), show_name: show.into(), date: date.into() }
    }

    fn song(pos: u32, section: &str, title: &str) -> NoteSetlistSong {
        NoteSetlistSong {
            show_id: "sh1".into(),
            position: pos,
            section: section.into(),
            title: title.into(),
            sub: format!("人{pos}"),
            artwork_url: None,
            apple_music_id: None,
        }
    }

    #[test]
    fn large_headings_and_aligns_round_trip_through_the_editor() {
        let md = "# LOVE-Party\n\n## MC\n\n::: center\n# 真ん中\n\n「ありがとう」\n:::\n\n::: right\n— 挨拶より\n:::\n";
        let json = note_editor_json(md, &[], &[], &[]);
        assert!(json.contains(r#"{"t":"h","text":"LOVE-Party","big":true}"#), "{json}");
        assert!(json.contains(r#"{"t":"h","text":"真ん中","big":true,"align":"center"}"#), "{json}");
        assert!(json.contains(r#""align":"right""#), "{json}");
        assert_eq!(note_markdown_from_editor_json(&json), md);
        // 左寄せ・知らない寄せは囲まない。続いた同じ寄せは 1 つの囲みに。
        let j = r#"{"blocks":[{"t":"p","runs":[{"text":"a"}],"align":"left"},{"t":"p","runs":[{"text":"b"}],"align":"center"},{"t":"h","text":"c","align":"center"},{"t":"p","runs":[{"text":"d"}],"align":"right"}]}"#;
        assert_eq!(note_markdown_from_editor_json(j), "a\n\n::: center\nb\n\n## c\n:::\n\n::: right\nd\n:::\n");
    }

    #[test]
    fn single_song_setlist_embeds_show_as_song_cards() {
        let songs = vec![song(12, "LOVE-Party", "Palette"), song(14, "LOVE-Party", "もしも")];
        let json = note_setlist_song_blocks_json(&songs, &[14, 12, 12, 99], "LIVE DAY1");
        let blocks: Vec<serde_json::Value> = serde_json::from_str(&json).unwrap();
        assert_eq!(blocks.len(), 2);
        assert_eq!(blocks[0]["from"], 12);
        assert_eq!(blocks[0]["to"], 12);
        assert_eq!(blocks[0]["song"]["title"], "Palette");
        assert_eq!(blocks[1]["song"]["no"], 14);
        // 書く画面に入れて戻すと、1 曲ずつの差し込みになる (カードの中身は持たない)。
        let doc = format!(r#"{{"blocks":[{},{{"t":"p","runs":[{{"text":"感想"}}]}},{}]}}"#, blocks[0], blocks[1]);
        let md = note_markdown_from_editor_json(&doc);
        assert_eq!(md, "::setlist[sh1]{from=12 to=12}\n\n感想\n\n::setlist[sh1]{from=14 to=14}\n");
        assert_eq!(note_setlist_song_shows(&md), vec!["sh1"]);
        // 読み込むと曲のカードに戻る。何曲かのセトリは曲の行を並べる (セトリに無い曲順は飛ばす)。
        let back = note_editor_json(&(md + "\n::setlist[sh1]{from=11 to=14}\n"), &[], &songs, &[]);
        assert!(back.contains(r#""song":{"no":12,"title":"Palette","sub":"人12"}"#), "{back}");
        assert_eq!(back.matches(r#""song""#).count(), 2);
        assert!(back.contains(r#""songs":[{"no":12,"#), "{back}");
        assert_eq!(note_setlist_song_shows("::setlist[a]{from=1 to=3}\n\n::setlist[b]\n"), vec!["a"]);
    }

    #[test]
    fn song_card_carries_artwork_and_preview_id_only_when_safe() {
        let mut ok = song(1, "", "Palette");
        ok.artwork_url = Some("https://is1.mzstatic.com/a.jpg".into());
        ok.apple_music_id = Some("1234567890".into());
        let mut bad = song(2, "", "もしも");
        bad.artwork_url = Some("javascript:alert(1)".into());
        bad.apple_music_id = Some("12a".into());
        let json = note_setlist_song_blocks_json(&[ok, bad], &[1, 2], "LIVE");
        let blocks: Vec<serde_json::Value> = serde_json::from_str(&json).unwrap();
        assert_eq!(blocks[0]["song"]["art"], "https://is1.mzstatic.com/a.jpg");
        assert_eq!(blocks[0]["song"]["am"], "1234567890");
        assert!(blocks[1]["song"].get("art").is_none());
        assert!(blocks[1]["song"].get("am").is_none());
    }

    #[test]
    fn single_song_embed_shows_as_song_card_without_number() {
        let card = NoteSong {
            song_id: "s1".into(),
            title: "THE IDOLM@STER".into(),
            sub: "765PRO ALLSTARS".into(),
            artwork_url: Some("https://is1.mzstatic.com/a.jpg".into()),
            apple_music_id: Some("1234567890".into()),
            detail: "作詞・作曲 中川浩二".into(),
        };
        let j = note_song_block_json(&card);
        let block: serde_json::Value = serde_json::from_str(&j).unwrap();
        assert_eq!(block["kind"], "song");
        assert_eq!(block["id"], "s1");
        assert!(block["song"].get("no").is_none(), "{j}");
        assert_eq!(block["song"]["title"], "THE IDOLM@STER");
        assert_eq!(block["song"]["sub"], "765PRO ALLSTARS");
        assert_eq!(block["song"]["art"], "https://is1.mzstatic.com/a.jpg");
        assert_eq!(block["song"]["am"], "1234567890");
        // 書く画面に入れて戻すと曲の差し込みだけ (カードの中身は持たない)。読み込むと曲のカードに戻る。
        let md = note_markdown_from_editor_json(&format!(r#"{{"blocks":[{j}]}}"#));
        assert_eq!(md, "::song[s1]\n");
        assert_eq!(note_embedded_song_ids(&(md.clone() + "\n::song[s1]\n\n::idol[i1]\n")), vec!["s1"]);
        let back = note_editor_json(&md, &[], &[], &[card]);
        assert!(back.contains(r#""song":{"title":"THE IDOLM@STER","sub":"765PRO ALLSTARS""#), "{back}");
        // 中身の引けない曲は札のまま。
        assert!(!note_editor_json(&md, &[], &[], &[]).contains(r#""song":{"#));
    }

    #[test]
    fn song_size_round_trips_through_editor() {
        let back = note_editor_json("::song[s1]{size=large}\n\n::song[s2]", &[], &[], &[]);
        assert!(back.contains(r#""kind":"song","id":"s1","size":"large""#), "{back}");
        let j = r#"{"blocks":[{"t":"embed","kind":"song","id":"s1","size":"small"},{"t":"embed","kind":"song","id":"s2","size":"huge"},{"t":"embed","kind":"idol","id":"i1","size":"small"}]}"#;
        assert_eq!(note_markdown_from_editor_json(j), "::song[s1]{size=small}\n\n::song[s2]\n\n::idol[i1]\n");
    }

    #[test]
    fn hidden_setlist_song_round_trips_through_editor() {
        let back = note_editor_json("::setlist[sh]{from=2 to=2 hidden}\n\n::setlist[sh]{from=3 to=3}", &[], &[], &[]);
        assert!(back.contains(r#""from":2,"to":2,"hidden":true"#), "{back}");
        assert!(!back.contains(r#""from":3,"to":3,"hidden""#), "{back}");
        // 伏せられるのはセトリだけ (ほかの差し込みの hidden は落とす)。
        let j = r#"{"blocks":[{"t":"embed","kind":"setlist","id":"sh","from":2,"to":2,"hidden":true},{"t":"embed","kind":"song","id":"s1","hidden":true}]}"#;
        assert_eq!(note_markdown_from_editor_json(j), "::setlist[sh]{from=2 to=2 hidden}\n\n::song[s1]\n");
    }

    #[test]
    fn song_detail_names_lyricist_and_composer() {
        assert_eq!(note_song_detail(Some("A"), Some("B")), "作詞 A ／ 作曲 B");
        assert_eq!(note_song_detail(Some("A"), Some("A")), "作詞・作曲 A");
        assert_eq!(note_song_detail(None, Some(" B ")), "作曲 B");
        assert_eq!(note_song_detail(Some(""), None), "");
    }

    #[test]
    fn song_sub_matches_reading_card_singer() {
        assert_eq!(note_song_sub(Some("765PRO ALLSTARS"), Some("ユニット")), "765PRO ALLSTARS");
        assert_eq!(note_song_sub(Some("  "), Some("ユニット")), "ユニット");
        assert_eq!(note_song_sub(None, None), "");
        let snap = crate::test_support::bundle_snapshot();
        let id = snap.songs[0].id.clone();
        let got = note_songs(&snap, &[id.clone(), "no_such_song".into()]);
        assert_eq!(got.len(), 1);
        assert_eq!(got[0].song_id, id);
    }

    #[test]
    fn setlist_songs_count_only_sung_rows_from_one() {
        let snap = crate::test_support::bundle_snapshot();
        // DJ・音源の行を含む公演 (DB の position と歌った曲の番号がずれる公演)。
        let show = (0..snap.shows.len() as u32)
            .find(|&s| {
                let items = &snap.setlist_items_by_show[s as usize];
                items.iter().any(|&i| !snap.setlist_items[i as usize].is_sung())
                    && items.iter().filter(|&&i| snap.setlist_items[i as usize].is_sung()).count() >= 3
            })
            .expect("音源の行を含む公演がある");
        let id = snap.shows[show as usize].id.clone();
        let songs = note_setlist_songs(&snap, &id);
        let sung: Vec<u32> = snap.sung_items_by_show(show).collect();
        assert_eq!(songs.len(), sung.len());
        assert_eq!(songs.iter().map(|s| s.position).collect::<Vec<_>>(), (1..=sung.len() as u32).collect::<Vec<_>>());
        assert_eq!(songs[0].title, snap.songs[snap.setlist_items[sung[0] as usize].song as usize].title);
        assert!(note_setlist_songs(&snap, "no-such-show").is_empty());
    }

    #[test]
    fn setlist_pick_sections_and_song_sub() {
        let songs = vec![song(3, "B", "c"), song(1, "A", "a"), song(2, "A", "b"), song(4, "", "d")];
        let secs = note_setlist_pick_sections(&songs);
        assert_eq!(secs.iter().map(|s| (s.title.as_str(), s.songs.len())).collect::<Vec<_>>(), vec![("A", 2), ("B", 1), ("", 1)]);
        let names: Vec<String> = ["あ", "い", "う", "え"].iter().map(|s| s.to_string()).collect();
        assert_eq!(note_setlist_song_sub(Some("ユニット"), &names), "ユニット");
        assert_eq!(note_setlist_song_sub(Some(" "), &names[..3]), "あ・い・う");
        assert_eq!(note_setlist_song_sub(None, &names), "あ・い ほか 2 人");
        assert_eq!(note_setlist_song_sub(None, &[]), "");
    }

    #[test]
    fn show_sections_one_heading_per_event_days_in_order() {
        // 新しい順 (参加を付けた公演の並び)。
        let c = vec![
            cand("b2", "B", "DAY2", "2026-05-03"),
            cand("b1", "B", "DAY1", "2026-05-02"),
            cand("a1", "A", "LIVE A", "2026-04-01"),
        ];
        let s = note_show_sections(&c, true, "");
        assert_eq!(s.iter().map(|x| x.title.as_str()).collect::<Vec<_>>(), vec!["LIVE B", "LIVE A"]);
        let b: Vec<(&str, Option<&str>, Vec<&str>)> = s[0]
            .rows
            .iter()
            .map(|r| (r.title.as_str(), r.detail.as_deref(), r.choice.show_ids.iter().map(String::as_str).collect()))
            .collect();
        assert_eq!(
            b,
            vec![
                ("参加した 2 公演をまとめて", Some("DAY1・DAY2"), vec!["b1", "b2"]),
                ("DAY1", Some("5/2 (土)"), vec!["b1"]),
                ("DAY2", Some("5/3 (日)"), vec!["b2"]),
            ]
        );
        // 選んだときの呼び名はライブ名入り。
        assert_eq!(s[0].rows[0].choice.label, "LIVE B DAY1・DAY2");
        assert_eq!(s[0].rows[2].choice.label, "LIVE B DAY2");
        // 見分けの無い 1 公演のライブは日付が題 (同じ日付を 2 度出さない)。
        assert_eq!(s[1].rows.len(), 1);
        assert_eq!(s[1].rows[0].title, "4/1 (水)");
        assert_eq!(s[1].rows[0].detail, None);
        assert_eq!(s[1].rows[0].choice.label, "LIVE A");
        // セトリの差し込み (1 公演だけ選ぶ) はまとめ行を置かない。
        assert_eq!(note_show_sections(&c, false, "")[0].rows.len(), 2);
    }

    #[test]
    fn show_sections_filter_by_query() {
        let c = vec![
            cand("b2", "B", "DAY2", "2026-05-03"),
            cand("b1", "B", "DAY1", "2026-05-02"),
            cand("a1", "A", "LIVE A", "2026-04-01"),
        ];
        // ライブ名に当たればそのライブは全部。
        let s = note_show_sections(&c, true, "live b");
        assert_eq!(s.len(), 1);
        assert_eq!(s[0].rows.len(), 3);
        // 行の題に当たればその行だけ (まとめ行の DAY1・DAY2 も当たる)。
        let s = note_show_sections(&c, true, "day2");
        assert_eq!(s.len(), 1);
        assert_eq!(s[0].rows.iter().map(|r| r.title.as_str()).collect::<Vec<_>>(), vec!["参加した 2 公演をまとめて", "DAY2"]);
        assert!(note_show_sections(&c, true, "zzz").is_empty());
    }

    #[test]
    fn show_sections_skip_grouping_long_tours() {
        let c: Vec<_> = (1..=9).map(|i| cand(&format!("t{i}"), "T", &format!("DAY{i}"), &format!("2026-06-{i:02}"))).collect();
        assert!(note_show_sections(&c, true, "")[0].rows.iter().all(|r| r.choice.show_ids.len() == 1));
    }

    #[test]
    fn shows_label_and_order() {
        let sel = vec![cand("b2", "B", "DAY2", "2026-05-03"), cand("b1", "B", "DAY1", "2026-05-02")];
        assert_eq!(note_shows_label(&sel), "LIVE B DAY1・DAY2");
        assert_eq!(note_show_ids_ordered(&sel), vec!["b1", "b2"]);
        let two_events = vec![cand("a1", "A", "LIVE A", "2026-04-01"), cand("b1", "B", "DAY1", "2026-05-02")];
        assert_eq!(note_shows_label(&two_events), "LIVE A / LIVE B DAY1");
        assert_eq!(note_shows_label(&[]), "");
        let dup = vec![cand("b1", "B", "DAY1", "2026-05-02"), cand("b1", "B", "DAY1", "2026-05-02")];
        assert_eq!(note_show_ids_ordered(&dup), vec!["b1"]);
    }

    #[test]
    fn own_image_block_carries_the_guideline() {
        let j = note_embed_block_json("web", "https://idollivedb.fugaapp.site/notes/img/abc12345.jpg", None, None, "");
        assert!(j.contains(NOTE_IMAGE_GUIDELINE) && j.contains(r#""image":true"#), "{j}");
        assert!(j.contains(r#""caption":"画像""#), "{j}");
        let j = note_embed_block_json("web", "https://i.imgur.com/a.png", None, None, "");
        assert!(!j.contains("hint"), "{j}");
        let md = note_markdown_from_editor_json(&format!(r#"{{"blocks":[{}]}}"#,
            note_embed_block_json("web", "https://idollivedb.fugaapp.site/notes/img/abc12345.jpg", None, None, "")));
        assert_eq!(md, "::web[https://idollivedb.fugaapp.site/notes/img/abc12345.jpg]\n");
    }

    #[test]
    fn image_rejections() {
        assert!(note_image_rejection_message(413, "").contains("5 MB"));
        assert!(note_image_rejection_message(415, "").contains("JPEG"));
        assert!(note_image_rejection_message(429, r#"{"error":"too many images"}"#).contains("1000"));
        assert!(note_image_rejection_message(429, "").contains("時間をおいて"));
    }

    #[test]
    fn lyric_quote_lines_count_lyrics_only_and_strip_ruby() {
        let src = |k: &str, t: &str| NoteLyricSourceLine { kind: k.into(), text: t.into() };
        let lines = note_lyric_quote_lines(&[src("marker", "イントロ"), src("lyric", "輝く｜未来《みらい》へ"), src("blank", ""), src("lyric", "二行目")]);
        assert_eq!(lines, vec!["輝く未来へ".to_string(), "二行目".to_string()]);
    }

    #[test]
    fn lyric_select_keeps_a_short_contiguous_range() {
        let r = |f, t| Some(NoteLyricRange { from: f, to: t });
        assert_eq!(note_lyric_select(None, 3), r(3, 3));
        assert_eq!(note_lyric_select(r(3, 3), 3), None);
        assert_eq!(note_lyric_select(r(3, 3), 5), r(3, 5));
        assert_eq!(note_lyric_select(r(3, 5), 1), r(1, 5));
        assert_eq!(note_lyric_select(r(3, 5), 3), r(4, 5));
        assert_eq!(note_lyric_select(r(3, 5), 5), r(3, 4));
        assert_eq!(note_lyric_select(r(3, 6), 4), r(4, 4));
        assert_eq!(note_lyric_select(r(1, 2), 20), r(13, 20));
        assert_eq!(note_lyric_select(r(18, 20), 2), r(2, 9));
    }

    #[test]
    fn lyrics_block_round_trips_without_the_lines() {
        let j = note_lyrics_block_json("s1", NoteLyricRange { from: 3, to: 5 }, "曲名", &["あ".into(), "い".into(), "う".into()]);
        assert!(j.contains(r#""caption":"歌詞 · 曲名 · 3〜5 行目""#), "{j}");
        assert!(j.contains(r#""lines":["あ","い","う"]"#), "{j}");
        let md = note_markdown_from_editor_json(&format!(r#"{{"blocks":[{j}]}}"#));
        assert_eq!(md, "::lyrics[s1]{from=3 to=5}\n");
        assert!(note_publish_problem("題", &md).is_none());
    }

    #[test]
    fn report_reasons_match_api() {
        let w: Vec<_> = note_report_reasons().into_iter().map(|r| r.wire).collect();
        assert_eq!(w, ["spam", "abuse", "rights", "lyrics", "privacy", "other"]);
    }

    #[test]
    fn report_body_drops_empty_detail_and_caps_length() {
        assert_eq!(note_report_body_json("spam", "  "), r#"{"reason":"spam"}"#);
        let v: serde_json::Value = serde_json::from_str(&note_report_body_json("other", " あ ")).unwrap();
        assert_eq!(v["detail"], "あ");
        let long = "x".repeat(600);
        let v: serde_json::Value = serde_json::from_str(&note_report_body_json("other", &long)).unwrap();
        assert_eq!(v["detail"].as_str().unwrap().chars().count(), NOTE_REPORT_DETAIL_MAX_CHARS);
    }

    #[test]
    fn moderation_rejection_reads_own_note() {
        assert_eq!(
            note_moderation_rejection_message(400, r#"{"error":"cannot report your own note"}"#),
            "自分のブログは通報できません。"
        );
        assert!(note_moderation_rejection_message(0, "").starts_with("通信"));
    }

    fn name(kind: &str, id: &str, name: &str) -> NoteEmbedName {
        NoteEmbedName { kind: kind.into(), id: id.into(), name: name.into() }
    }

    #[test]
    fn kinds_match_web_labels() {
        let k = note_kinds();
        assert_eq!(k.iter().map(|o| o.wire.as_str()).collect::<Vec<_>>(), ["report", "oshi", "songs", "ranking", "free"]);
        assert!(k[0].starts_from_show && !k[1].starts_from_show);
        assert_eq!(note_kind_label("songs"), "曲の話");
        assert_eq!(note_kind_label("??"), "自由に");
    }

    #[test]
    fn editor_round_trip_keeps_note_syntax() {
        let md = "## MC\n\nとても**よかった**し[自分REST@RT](song:s1)も\n2 行目\n\n- 項目\n\n> 引用の文\n> 続き\n\n---\n\n::setlist[show_1]{from=19 to=21}\n\n::web[https://i.imgur.com/a.png]\n";
        let json = note_editor_json(md, &[name("setlist", "show_1", "〇〇 DAY1")], &[], &[]);
        assert!(json.contains(r#""caption":"セトリ · 〇〇 DAY1 · 19〜21 曲目""#), "{json}");
        assert!(json.contains(r#""image":true"#));
        assert_eq!(note_markdown_from_editor_json(&json), md);
    }

    #[test]
    fn bold_across_lines_and_stray_rules_are_tidied() {
        let json = r#"{"blocks":[{"t":"hr"},{"t":"p","runs":[{"text":"a"},{"text":"太\n字","b":true}]},{"t":"hr"},{"t":"hr"},{"t":"p","runs":[{"text":"  "}]},{"t":"hr"}]}"#;
        assert_eq!(note_markdown_from_editor_json(json), "a**太**\n**字**\n");
    }

    #[test]
    fn embeds_list_skips_web_and_dupes() {
        let md = "::song[s1]\n\n::song[s1]\n\n::web[https://x.com/a]\n\n::setlist[sh]";
        assert_eq!(note_embeds(md), vec![
            NoteEmbedRef { kind: "song".into(), id: "s1".into() },
            NoteEmbedRef { kind: "setlist".into(), id: "sh".into() },
        ]);
    }

    #[test]
    fn embed_block_for_insert() {
        let j = note_embed_block_json("song", "s1", None, None, "曲名");
        assert_eq!(j, r#"{"t":"embed","kind":"song","id":"s1","caption":"曲 · 曲名"}"#);
        let j = note_embed_block_json("setlist", "sh", Some(3), Some(3), "公演");
        assert!(j.contains("3 曲目"));
    }

    #[test]
    fn web_url_check() {
        assert_eq!(note_web_url(" https://i.imgur.com/a.png "), Ok("https://i.imgur.com/a.png".into()));
        assert!(note_web_url("http://example.com").is_err());
        assert!(note_web_url("").is_err());
        assert!(note_web_url_is_image("https://pbs.twimg.com/media/x.jpg"));
        assert!(!note_web_url_is_image("https://example.com/x.jpg"));
    }

    #[test]
    fn publish_problems() {
        assert_eq!(note_publish_problem(" ", "本文").as_deref(), Some("題を入れてください。"));
        assert_eq!(note_publish_problem("題", "").as_deref(), Some("本文が空です。"));
        assert_eq!(note_publish_problem("題", "# 大見出し"), None);
        assert_eq!(
            note_publish_problem("題", "### 小さすぎ").as_deref(),
            Some("見出しは大見出しと小見出しの 2 段だけ使えます。（1 行目あたり）")
        );
        assert_eq!(note_publish_problem("題", "::: center\n- 項目\n:::").as_deref(), Some("寄せられるのは見出しと段落だけです。（1 行目あたり）"));
        assert_eq!(note_publish_problem("題", "本文"), None);
    }

    #[test]
    fn rejection_messages() {
        assert_eq!(note_rejection_message(400, r#"{"error":"heading is empty (line 3)"}"#), "空の見出しがあります。（3 行目あたり）");
        assert!(note_rejection_message(429, r#"{"error":"you can publish 5 notes a day"}"#).contains("1 日 5 本"));
        assert!(note_rejection_message(409, r#"{"error":"draft was changed on another device","conflict":true}"#).contains("新しい下書きに残しました"));
        assert!(note_rejection_message(0, "").contains("通信"));
        assert_eq!(note_web_url_for("abc"), "https://idollivedb.fugaapp.site/notes/abc/");
    }

    #[test]
    fn setlist_range_pick_keeps_order_and_bounds() {
        let r = |from, to| NoteSetlistRange { from, to };
        assert_eq!(note_setlist_range_pick(r(3, 5), false, 4, 20), r(4, 5));
        assert_eq!(note_setlist_range_pick(r(3, 5), false, 7, 20), r(7, 7));
        assert_eq!(note_setlist_range_pick(r(3, 5), true, 9, 20), r(3, 9));
        assert_eq!(note_setlist_range_pick(r(3, 5), true, 2, 20), r(2, 2));
        assert_eq!(note_setlist_range_pick(r(3, 5), true, 99, 20), r(3, 20));
        assert_eq!(note_setlist_range_pick(r(3, 5), false, 0, 20), r(1, 5));
    }

    #[test]
    fn setlist_range_block_switches_between_card_and_rows() {
        let songs = vec![song(1, "", "A"), song(2, "", "B"), song(3, "", "C")];
        let one: serde_json::Value =
            serde_json::from_str(&note_setlist_range_block_json(&songs, "sh1", NoteSetlistRange { from: 2, to: 2 }, true, "DAY1")).unwrap();
        assert_eq!(one["song"]["title"], "B");
        assert_eq!(one["hidden"], true);
        assert!(one.get("songs").is_none());
        let many: serde_json::Value =
            serde_json::from_str(&note_setlist_range_block_json(&songs, "sh1", NoteSetlistRange { from: 1, to: 3 }, false, "DAY1")).unwrap();
        assert!(many.get("song").is_none());
        assert_eq!(many["songs"].as_array().unwrap().len(), 3);
        assert_eq!(many["caption"], "セトリ · DAY1 · 1〜3 曲目");
        let doc = format!(r#"{{"blocks":[{many}]}}"#);
        assert_eq!(note_markdown_from_editor_json(&doc), "::setlist[sh1]{from=1 to=3}\n");
    }
}
