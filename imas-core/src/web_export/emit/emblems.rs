//! ユニットの判子画像 (Discord の #投票結果 のサムネ専用。docs/POLLS-V2.md §6)。
//!
//! メンバー色の縦縞の円を 96×96 の PNG (8 bit のパレット + 透過) で書く。色の並びは
//! コアの `unit_stripe_colors` (メンバーの並び順・色の無い人は飛ばす・8 本まで)。
//! ページからは参照しない。外部の crate を足さないため、PNG は無圧縮の deflate で組む
//! (1 枚 9KB ほど)。縁は 3 段の透過で軽くなめらかにする。

use crate::domain::poll_v2::unit_stripe_colors;
use crate::domain::unit_queries::unit_member_idol_ids;
use crate::web_export::emit::context::Ctx;
use crate::web_export::writer::Writer;
use crate::web_export::Result;

const SIZE: usize = 96;
/// 縁のなめらかさ (1 画素を SS×SS に割って円の内側の割合を数える)。
const SS: usize = 4;
/// 縁の透過の段 (内側の割合をこの段に丸める)。
const ALPHA_STEPS: [u8; 3] = [85, 170, 255];

/// 書いた枚数を返す。
pub fn write_unit_emblems(ctx: &Ctx, w: &mut Writer) -> Result<usize> {
    let mut written = 0;
    for unit in &ctx.snap.units {
        let colors: Vec<Option<String>> = unit_member_idol_ids(ctx.snap, &unit.id)
            .iter()
            .map(|id| ctx.snap.idol(id).and_then(|i| i.color.clone()))
            .collect();
        let stripes: Vec<[u8; 3]> = unit_stripe_colors(&colors).iter().filter_map(|c| parse_hex(c)).collect();
        if stripes.is_empty() {
            continue;
        }
        w.write_bytes(&format!("emblems/units/{}.png", unit.id), &stripe_png(&stripes))?;
        written += 1;
    }
    Ok(written)
}

fn parse_hex(s: &str) -> Option<[u8; 3]> {
    let h = s.trim().trim_start_matches('#');
    if h.len() != 6 || !h.is_ascii() {
        return None;
    }
    let v = u32::from_str_radix(h, 16).ok()?;
    Some([(v >> 16) as u8, (v >> 8) as u8, v as u8])
}

/// 縦縞の円の PNG。
pub fn stripe_png(stripes: &[[u8; 3]]) -> Vec<u8> {
    // パレット: 0 = 透明、以降は (縞 i, 透過の段 a) → 1 + i * 3 + a。
    let mut palette = vec![[0u8; 3]];
    let mut alpha = vec![0u8];
    for c in stripes {
        for a in ALPHA_STEPS {
            palette.push(*c);
            alpha.push(a);
        }
    }

    let r = SIZE as f64 / 2.0;
    let mut raw = Vec::with_capacity(SIZE * (SIZE + 1));
    for y in 0..SIZE {
        raw.push(0); // フィルタなし
        for x in 0..SIZE {
            let mut inside = 0;
            for sy in 0..SS {
                for sx in 0..SS {
                    let px = x as f64 + (sx as f64 + 0.5) / SS as f64 - r;
                    let py = y as f64 + (sy as f64 + 0.5) / SS as f64 - r;
                    if px * px + py * py <= r * r {
                        inside += 1;
                    }
                }
            }
            let cover = inside as f64 / (SS * SS) as f64;
            let step = if cover <= 0.0 {
                None
            } else if cover < 0.4 {
                Some(0)
            } else if cover < 0.8 {
                Some(1)
            } else {
                Some(2)
            };
            let idx = match step {
                None => 0u8,
                Some(a) => {
                    let stripe = (x * stripes.len() / SIZE).min(stripes.len() - 1);
                    (1 + stripe * ALPHA_STEPS.len() + a) as u8
                }
            };
            raw.push(idx);
        }
    }

    let mut png = Vec::new();
    png.extend_from_slice(&[0x89, b'P', b'N', b'G', 0x0D, 0x0A, 0x1A, 0x0A]);
    let mut ihdr = Vec::new();
    ihdr.extend_from_slice(&(SIZE as u32).to_be_bytes());
    ihdr.extend_from_slice(&(SIZE as u32).to_be_bytes());
    ihdr.extend_from_slice(&[8, 3, 0, 0, 0]); // 8 bit・パレット
    chunk(&mut png, b"IHDR", &ihdr);
    chunk(&mut png, b"PLTE", &palette.concat());
    chunk(&mut png, b"tRNS", &alpha);
    chunk(&mut png, b"IDAT", &zlib_stored(&raw));
    chunk(&mut png, b"IEND", &[]);
    png
}

fn chunk(out: &mut Vec<u8>, kind: &[u8; 4], data: &[u8]) {
    out.extend_from_slice(&(data.len() as u32).to_be_bytes());
    let start = out.len();
    out.extend_from_slice(kind);
    out.extend_from_slice(data);
    let crc = crc32(&out[start..]);
    out.extend_from_slice(&crc.to_be_bytes());
}

/// 無圧縮の deflate ブロックを zlib で包む。
fn zlib_stored(data: &[u8]) -> Vec<u8> {
    let mut out = vec![0x78, 0x01];
    let chunks: Vec<&[u8]> = data.chunks(65_535).collect();
    for (i, c) in chunks.iter().enumerate() {
        out.push(u8::from(i + 1 == chunks.len()));
        let len = c.len() as u16;
        out.extend_from_slice(&len.to_le_bytes());
        out.extend_from_slice(&(!len).to_le_bytes());
        out.extend_from_slice(c);
    }
    if chunks.is_empty() {
        out.extend_from_slice(&[1, 0, 0, 0xFF, 0xFF]);
    }
    out.extend_from_slice(&adler32(data).to_be_bytes());
    out
}

fn crc32(data: &[u8]) -> u32 {
    let mut crc = 0xFFFF_FFFFu32;
    for &b in data {
        crc ^= b as u32;
        for _ in 0..8 {
            crc = if crc & 1 != 0 { 0xEDB8_8320 ^ (crc >> 1) } else { crc >> 1 };
        }
    }
    !crc
}

fn adler32(data: &[u8]) -> u32 {
    let (mut a, mut b) = (1u32, 0u32);
    for &d in data {
        a = (a + d as u32) % 65_521;
        b = (b + a) % 65_521;
    }
    (b << 16) | a
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn crc_and_adler_match_known_values() {
        assert_eq!(crc32(b"IEND"), 0xAE42_6082);
        assert_eq!(adler32(b"Wikipedia"), 0x11E6_0398);
    }

    #[test]
    fn png_has_signature_and_expected_size() {
        let png = stripe_png(&[[0xEA, 0x4A, 0x5B], [0x4F, 0xA0, 0xCE]]);
        assert_eq!(&png[..8], &[0x89, b'P', b'N', b'G', 0x0D, 0x0A, 0x1A, 0x0A]);
        assert_eq!(&png[12..16], b"IHDR");
        assert!(png.len() < 12_000);
        assert_eq!(&png[png.len() - 8..png.len() - 4], b"IEND");
    }

    #[test]
    fn hex_parse() {
        assert_eq!(parse_hex("#EA4A5B"), Some([0xEA, 0x4A, 0x5B]));
        assert_eq!(parse_hex("nope"), None);
    }
}
