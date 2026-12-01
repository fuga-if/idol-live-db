// fanart_image.ts — ファンアートの JPEG を確かめ、撮影場所などのメタデータを落とす。
//
// Worker では画像を描き直せないので、受け付けるのはアプリが作り直した JPEG だけにする
// (アプリは長辺 2048px と 640px の 2 枚を作って送る)。ここでやるのは次の 3 つ。
//   1. JPEG として読めること (SOI から SOS まで区切りが正しく並ぶ)
//   2. 縦横の px を SOF から読む (申告を信じない)
//   3. APP1 (Exif・XMP)・APP13 (IPTC)・COM などのメタデータの区切りを丸ごと落とす。
//      色の情報 (APP0 JFIF・APP2 ICC・APP14 Adobe) は残す。
// ⚠️ アプリ側でも作り直しで落としているが、古い版や別のクライアントから位置情報が入っても
//    外に出さないための二重の守り。

export type JpegInfo = { width: number; height: number; bytes: Uint8Array };

const KEEP_APP = new Set([0xe0, 0xe2, 0xee]);

/** JPEG を読んで縦横を返し、メタデータを落とした中身を作る。JPEG でなければ null。 */
export function sanitizeJpeg(input: Uint8Array): JpegInfo | null {
  if (input.length < 4 || input[0] !== 0xff || input[1] !== 0xd8) return null;
  const parts: Uint8Array[] = [input.subarray(0, 2)];
  let width = 0;
  let height = 0;
  let i = 2;
  while (i < input.length) {
    if (input[i] !== 0xff) return null;
    // 区切りの前の詰め物 (0xFF の連続) を飛ばす。
    while (i < input.length && input[i] === 0xff) i++;
    if (i >= input.length) return null;
    const marker = input[i];
    const start = i - 1;
    i++;
    // 長さを持たない区切り。
    if (marker === 0xd8 || (marker >= 0xd0 && marker <= 0xd7) || marker === 0x01) {
      parts.push(input.subarray(start, i));
      continue;
    }
    if (marker === 0xd9) return null; // 画像の前に終わった
    if (i + 2 > input.length) return null;
    const len = (input[i] << 8) | input[i + 1];
    if (len < 2 || i + len > input.length) return null;
    const end = i + len;
    // SOF0〜SOF15 (DHT=C4・JPG=C8・DAC=CC を除く) に縦横がある。
    if (marker >= 0xc0 && marker <= 0xcf && marker !== 0xc4 && marker !== 0xc8 && marker !== 0xcc) {
      if (len < 7) return null;
      height = (input[i + 3] << 8) | input[i + 4];
      width = (input[i + 5] << 8) | input[i + 6];
    }
    const isMeta = (marker >= 0xe0 && marker <= 0xef && !KEEP_APP.has(marker)) || marker === 0xfe;
    if (!isMeta) parts.push(input.subarray(start, end));
    i = end;
    if (marker === 0xda) {
      // SOS のあとは画像のデータ。終わり (FFD9) まで丸ごと残す。
      const rest = input.subarray(i);
      if (rest.length < 2 || rest[rest.length - 2] !== 0xff || rest[rest.length - 1] !== 0xd9) {
        // 末尾のゴミを許さない (別のファイルを後ろに付けて持ち込ませない)。
        const eoi = lastEoi(rest);
        if (eoi < 0) return null;
        parts.push(rest.subarray(0, eoi + 2));
      } else {
        parts.push(rest);
      }
      if (!width || !height) return null;
      return { width, height, bytes: concat(parts) };
    }
  }
  return null;
}

function lastEoi(b: Uint8Array): number {
  for (let k = b.length - 2; k >= 0; k--) if (b[k] === 0xff && b[k + 1] === 0xd9) return k;
  return -1;
}

function concat(parts: Uint8Array[]): Uint8Array {
  const total = parts.reduce((n, p) => n + p.length, 0);
  const out = new Uint8Array(total);
  let o = 0;
  for (const p of parts) {
    out.set(p, o);
    o += p.length;
  }
  return out;
}

/** 64bit の見た目のハッシュ (16 桁の 16 進) どうしの違うビットの数。 */
export function hammingHex(a: string, b: string): number {
  let d = 0;
  for (let k = 0; k < 16; k += 4) {
    let x = parseInt(a.slice(k, k + 4), 16) ^ parseInt(b.slice(k, k + 4), 16);
    while (x) {
      d += x & 1;
      x >>= 1;
    }
  }
  return d;
}
