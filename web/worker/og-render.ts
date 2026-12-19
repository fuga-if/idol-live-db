// og-render.ts — og.ts の SVG を PNG にする (resvg の wasm)。
// 書体 (Zen Kaku Gothic New、SIL OFL 1.1) とアプリのマークは静的アセットから読み、isolate ごとに 1 度だけ持つ。

import { initWasm, Resvg } from "@resvg/resvg-wasm";
// wrangler は .wasm の import を WebAssembly.Module として束ねる。
import resvgWasm from "@resvg/resvg-wasm/index_bg.wasm";
import { OG_FONT, ogSvg } from "./og";
import type { NoteItem } from "./render";

const FONTS = ["/fonts/og/ZenKakuGothicNew-Bold.ttf", "/fonts/og/ZenKakuGothicNew-Black.ttf"];
const LOGO = "/logo-mark.png";

let ready: Promise<{ fonts: Uint8Array[]; logo: string | undefined }> | null = null;

function load(assets: Fetcher, origin: string): Promise<{ fonts: Uint8Array[]; logo: string | undefined }> {
  ready ??= (async () => {
    const [, fonts, logo] = await Promise.all([
      initWasm(resvgWasm),
      Promise.all(
        FONTS.map(async (p) => {
          const res = await assets.fetch(new Request(`${origin}${p}`));
          if (!res.ok) throw new Error(`font ${p}: ${res.status}`);
          return new Uint8Array(await res.arrayBuffer());
        })
      ),
      assets.fetch(new Request(`${origin}${LOGO}`)).then(async (res) => (res.ok ? `data:image/png;base64,${base64(new Uint8Array(await res.arrayBuffer()))}` : undefined)),
    ]);
    return { fonts, logo };
  })().catch((e) => {
    ready = null; // 次のリクエストで読み直す
    throw e;
  });
  return ready;
}

function base64(bytes: Uint8Array): string {
  let s = "";
  for (let i = 0; i < bytes.length; i += 0x8000) s += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
  return btoa(s);
}

export async function renderOg(n: NoteItem, assets: Fetcher, origin: string): Promise<Uint8Array> {
  const { fonts, logo } = await load(assets, origin);
  const resvg = new Resvg(ogSvg(n, logo), { font: { fontBuffers: fonts, defaultFontFamily: OG_FONT, loadSystemFonts: false } });
  try {
    const img = resvg.render();
    const png = img.asPng();
    img.free();
    return png;
  } finally {
    resvg.free();
  }
}
