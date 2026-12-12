//! Worker から記事の本文を確かめる口。規則は `imas-article` にだけある。
//!
//! wasm-bindgen を使わず、線形メモリに UTF-8 を置いて呼ぶ素の ABI にしてある
//! (Worker に JS のつなぎを持ち込まないため)。呼び方は `src/article_markdown.ts`。
//!
//! - `alloc(len) -> ptr` / `dealloc(ptr, len)`: 入力と出力の置き場
//! - `check(ptr, len) -> u64`: 本文を確かめ、結果の JSON を (ptr << 32 | len) で返す。
//!   成功: `{"ok":true,"markdown":"…","preview":"…"|null,"charCount":n}`
//!   失敗: `{"ok":false,"error":"…","line":n}`
//! - `check_note(ptr, len) -> u64`: ノート (Syntax::NOTE) の本文を確かめる。成功の JSON に
//!   差し込んだもの `"embeds":[{"kind":"…","id":"…"}]` が足される (記事と曲・公演などを結ぶ)。
//! - `render_note(ptr, len) -> u64`: 保存済みのノートの本文を HTML にする (表示の読みなので失敗しない)。
//!   `{"html":"…","refs":[{"kind":"…","id":"…"}]}`。曲名や URL は Worker が札 (docs の card) から埋める:
//!   アプリ内リンクは `href="/__ref/<種類>/<%エンコードした id>"`、差し込みは
//!   `<div data-note-embed="<種類>" data-id="…" data-from="…" data-to="…" data-size="…"></div>` で出す
//!   (data-size は曲の差し込みの大きさ。small / large、ふつうは空)。

use imas_article::{default_web_embed_html, escape_html, parse, parse_strict, Doc, Embed, HtmlRenderer, Syntax};

#[no_mangle]
pub extern "C" fn alloc(len: usize) -> *mut u8 {
    let mut buf = Vec::<u8>::with_capacity(len);
    let ptr = buf.as_mut_ptr();
    std::mem::forget(buf);
    ptr
}

/// # Safety
/// `alloc` (か `check` の戻り値) で得た ptr と len をそのまま渡すこと。
#[no_mangle]
pub unsafe extern "C" fn dealloc(ptr: *mut u8, len: usize) {
    drop(Vec::from_raw_parts(ptr, 0, len));
}

/// # Safety
/// ptr..ptr+len が `alloc` で得た領域の中にあること。
#[no_mangle]
pub unsafe extern "C" fn check(ptr: *const u8, len: usize) -> u64 {
    let input = std::slice::from_raw_parts(ptr, len);
    let out = check_json(&String::from_utf8_lossy(input)).into_bytes().into_boxed_slice();
    let out_len = out.len();
    let out_ptr = Box::into_raw(out) as *mut u8;
    ((out_ptr as u64) << 32) | out_len as u64
}

/// # Safety
/// ptr..ptr+len が `alloc` で得た領域の中にあること。
#[no_mangle]
pub unsafe extern "C" fn check_note(ptr: *const u8, len: usize) -> u64 {
    let input = std::slice::from_raw_parts(ptr, len);
    let out = check_note_json(&String::from_utf8_lossy(input)).into_bytes().into_boxed_slice();
    let out_len = out.len();
    let out_ptr = Box::into_raw(out) as *mut u8;
    ((out_ptr as u64) << 32) | out_len as u64
}

/// # Safety
/// ptr..ptr+len が `alloc` で得た領域の中にあること。
#[no_mangle]
pub unsafe extern "C" fn render_note(ptr: *const u8, len: usize) -> u64 {
    let input = std::slice::from_raw_parts(ptr, len);
    let out = render_note_json(&String::from_utf8_lossy(input)).into_bytes().into_boxed_slice();
    let out_len = out.len();
    let out_ptr = Box::into_raw(out) as *mut u8;
    ((out_ptr as u64) << 32) | out_len as u64
}

struct PlaceholderRenderer;

fn pct(id: &str) -> String {
    let mut out = String::new();
    for b in id.bytes() {
        if b.is_ascii_alphanumeric() || matches!(b, b'-' | b'_' | b'.') {
            out.push(b as char);
        } else {
            out.push_str(&format!("%{b:02X}"));
        }
    }
    out
}

impl HtmlRenderer for PlaceholderRenderer {
    fn link_href(&self, kind: &str, id: &str) -> Option<String> {
        Some(format!("/__ref/{kind}/{}", pct(id)))
    }
    fn embed_html(&self, e: &Embed) -> Option<String> {
        if e.kind == "web" {
            return default_web_embed_html(e);
        }
        let (from, to) = e.range.map_or((String::new(), String::new()), |(f, t)| (f.to_string(), t.to_string()));
        let size = e.size.map_or("", |s| s.word());
        Some(format!(
            "<div data-note-embed=\"{}\" data-id=\"{}\" data-from=\"{from}\" data-to=\"{to}\" data-size=\"{size}\"></div>",
            e.kind,
            escape_html(&e.id)
        ))
    }
}

/// ノートの本文を HTML にした結果の JSON。refs は札を引く相手 (差し込みとリンク。セトリは公演)。
pub fn render_note_json(src: &str) -> String {
    let doc = parse(src, Syntax::NOTE);
    let mut refs: Vec<(String, String)> = Vec::new();
    let mut add = |kind: &str, id: &str| {
        let kind = imas_article::embed_card_kind(kind);
        if !refs.iter().any(|(k, i)| k == kind && i == id) {
            refs.push((kind.to_string(), id.to_string()));
        }
    };
    for e in doc.embeds() {
        if e.kind != "web" {
            add(&e.kind, &e.id);
        }
    }
    for (k, i) in doc.links() {
        add(k, i);
    }
    let refs: Vec<String> =
        refs.iter().map(|(k, i)| format!("{{\"kind\":{},\"id\":{}}}", json_str(k), json_str(i))).collect();
    format!("{{\"html\":{},\"refs\":[{}]}}", json_str(&doc.to_html(&PlaceholderRenderer)), refs.join(","))
}

/// 本文を確かめた結果の JSON (ホストのテストからも呼ぶ)。
pub fn check_json(src: &str) -> String {
    match parse_strict(src, Syntax::GLOSSARY) {
        Ok(doc) => {
            // links はつながり (page_refs) に入れる行き先。書いた順・重なりなし。
            let links: Vec<String> = doc
                .links()
                .iter()
                .map(|(k, i)| format!("{{\"kind\":{},\"id\":{}}}", json_str(k), json_str(i)))
                .collect();
            format!("{{{},\"links\":[{}]}}", ok_fields(&doc), links.join(","))
        }
        Err(e) => error_json(e),
    }
}

/// ノートの本文を確かめた結果の JSON。
pub fn check_note_json(src: &str) -> String {
    match parse_strict(src, Syntax::NOTE) {
        Ok(doc) => {
            let embeds: Vec<String> = doc
                .embeds()
                .iter()
                .map(|e| format!("{{\"kind\":{},\"id\":{}}}", json_str(&e.kind), json_str(&e.id)))
                .collect();
            format!("{{{},\"embeds\":[{}]}}", ok_fields(&doc), embeds.join(","))
        }
        Err(e) => error_json(e),
    }
}

fn ok_fields(doc: &Doc) -> String {
    format!(
        "\"ok\":true,\"markdown\":{},\"preview\":{},\"charCount\":{}",
        json_str(&doc.to_markdown()),
        doc.preview().map_or("null".to_string(), |p| json_str(&p)),
        doc.char_count()
    )
}

fn error_json(e: imas_article::ArticleError) -> String {
    format!("{{\"ok\":false,\"error\":{},\"line\":{}}}", json_str(e.kind.message()), e.line)
}

fn json_str(s: &str) -> String {
    let mut out = String::with_capacity(s.len() + 2);
    out.push('"');
    for c in s.chars() {
        match c {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            '\n' => out.push_str("\\n"),
            c if (c as u32) < 0x20 => out.push_str(&format!("\\u{:04x}", c as u32)),
            c => out.push(c),
        }
    }
    out.push('"');
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn ok_and_error_json() {
        assert_eq!(
            check_json("## 見\n\n\"引用\"と\\\\"),
            "{\"ok\":true,\"markdown\":\"## 見\\n\\n\\\"引用\\\"と\\\\\\\\\\n\",\"preview\":\"\\\"引用\\\"と\\\\\",\"charCount\":7,\"links\":[]}"
        );
        assert_eq!(
            check_json("[UO](song_tag:uo)と[UO](song_tag:uo)・[曲](song:s1)"),
            "{\"ok\":true,\"markdown\":\"[UO](song_tag:uo)と[UO](song_tag:uo)・[曲](song:s1)\\n\",\"preview\":\"UOとUO・曲\",\"charCount\":7,\"links\":[{\"kind\":\"song_tag\",\"id\":\"uo\"},{\"kind\":\"song\",\"id\":\"s1\"}]}"
        );
        assert_eq!(check_json("![x](song:a)"), "{\"ok\":false,\"error\":\"images are not allowed\",\"line\":1}");
    }

    #[test]
    fn note_json_lists_embeds() {
        assert_eq!(
            check_note_json("**よい**\n\n::song[s1]\n::song[s1]"),
            "{\"ok\":true,\"markdown\":\"**よい**\\n\\n::song[s1]\\n\\n::song[s1]\\n\",\"preview\":\"よい\",\"charCount\":2,\"embeds\":[{\"kind\":\"song\",\"id\":\"s1\"}]}"
        );
        assert_eq!(check_json("**よい**"), "{\"ok\":true,\"markdown\":\"\\\\**よい\\\\**\\n\",\"preview\":\"**よい**\",\"charCount\":6,\"links\":[]}");
    }

    #[test]
    fn render_note_uses_placeholders() {
        assert_eq!(
            render_note_json("[曲](song:a b)\n\n::setlist[s1]{from=2 to=3}\n\n::web[https://example.com/]"),
            "{\"html\":\"<p><a href=\\\"/__ref/song/a%20b\\\">曲</a></p><div data-note-embed=\\\"setlist\\\" data-id=\\\"s1\\\" data-from=\\\"2\\\" data-to=\\\"3\\\" data-size=\\\"\\\"></div><a class=\\\"note-embed note-embed--web\\\" href=\\\"https://example.com/\\\" rel=\\\"nofollow noopener noreferrer ugc\\\" target=\\\"_blank\\\"><span class=\\\"note-embed__host\\\">example.com</span><span class=\\\"note-embed__url\\\">https://example.com/</span></a>\",\"refs\":[{\"kind\":\"show\",\"id\":\"s1\"},{\"kind\":\"song\",\"id\":\"a b\"}]}"
        );
    }
}
