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

use imas_article::{parse_strict, Doc, Syntax};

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

/// 本文を確かめた結果の JSON (ホストのテストからも呼ぶ)。
pub fn check_json(src: &str) -> String {
    match parse_strict(src, Syntax::GLOSSARY) {
        Ok(doc) => format!("{{{}}}", ok_fields(&doc)),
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
            "{\"ok\":true,\"markdown\":\"## 見\\n\\n\\\"引用\\\"と\\\\\\\\\\n\",\"preview\":\"\\\"引用\\\"と\\\\\",\"charCount\":7}"
        );
        assert_eq!(check_json("![x](song:a)"), "{\"ok\":false,\"error\":\"images are not allowed\",\"line\":1}");
    }

    #[test]
    fn note_json_lists_embeds() {
        assert_eq!(
            check_note_json("**よい**\n\n::song[s1]\n::song[s1]"),
            "{\"ok\":true,\"markdown\":\"**よい**\\n\\n::song[s1]\\n\\n::song[s1]\\n\",\"preview\":\"よい\",\"charCount\":2,\"embeds\":[{\"kind\":\"song\",\"id\":\"s1\"}]}"
        );
        assert_eq!(check_json("**よい**"), "{\"ok\":true,\"markdown\":\"\\\\**よい\\\\**\\n\",\"preview\":\"**よい**\",\"charCount\":6}");
    }
}
