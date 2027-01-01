// og-render.ts — og.ts (ノート) と poll-og.ts (お題) の SVG を PNG にする (resvg の wasm)。
// 書体 (ノートは Zen Kaku Gothic New、お題は LINE Seed JP。どちらも SIL OFL 1.1) とアプリのマークは
// 静的アセットから読み、isolate ごとに 1 度だけ持つ (書体はそれぞれ使うときに初めて読む)。

import { initWasm, Resvg } from "@resvg/resvg-wasm";
// wrangler は .wasm の import を WebAssembly.Module として束ねる。
import resvgWasm from "@resvg/resvg-wasm/index_bg.wasm";
import { OG_FONT, ogSvg } from "./og";
import { POLL_FONT, pollCardSvg, pollPostSvg, type PollShare } from "./poll-og";
import type { NoteItem } from "./render";

const NOTE_FONTS = ["/fonts/og/ZenKakuGothicNew-Bold.ttf", "/fonts/og/ZenKakuGothicNew-Black.ttf"];
const POLL_FONTS = ["/fonts/og/LINESeedJP-Regular.ttf", "/fonts/og/LINESeedJP-Bold.ttf", "/fonts/og/LINESeedJP-ExtraBold.ttf"];
const LOGO = "/logo-mark.png";

type Loaded = { fonts: Uint8Array[]; logo: string | undefined };
const ready = new Map<string, Promise<Loaded>>();

function load(assets: Fetcher, origin: string, paths: string[]): Promise<Loaded> {
  const key = paths.join(",");
  let p = ready.get(key);
  if (!p) {
    p = (async () => {
      const [, fonts, logo] = await Promise.all([
        wasm(),
        Promise.all(
          paths.map(async (path) => {
            const res = await assets.fetch(new Request(`${origin}${path}`));
            if (!res.ok) throw new Error(`font ${path}: ${res.status}`);
            return new Uint8Array(await res.arrayBuffer());
          })
        ),
        assets.fetch(new Request(`${origin}${LOGO}`)).then(async (res) => (res.ok ? `data:image/png;base64,${base64(new Uint8Array(await res.arrayBuffer()))}` : undefined)),
      ]);
      return { fonts, logo };
    })().catch((e) => {
      ready.delete(key); // 次のリクエストで読み直す
      throw e;
    });
    ready.set(key, p);
  }
  return p;
}

let wasmReady: Promise<void> | null = null;
function wasm(): Promise<void> {
  wasmReady ??= initWasm(resvgWasm).catch((e) => {
    wasmReady = null;
    throw e;
  });
  return wasmReady;
}

function base64(bytes: Uint8Array): string {
  let s = "";
  for (let i = 0; i < bytes.length; i += 0x8000) s += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
  return btoa(s);
}

export async function renderOg(n: NoteItem, assets: Fetcher, origin: string): Promise<Uint8Array> {
  const { fonts, logo } = await load(assets, origin, NOTE_FONTS);
  return toPng(ogSvg(n, logo), fonts, OG_FONT);
}

/** お題の共有画像 (poll-og.ts) を PNG にする。kind = card はリンクのカード、post は投稿に付ける縦長。 */
export async function renderPollImage(p: PollShare, kind: "card" | "post", assets: Fetcher, origin: string): Promise<Uint8Array> {
  const { fonts, logo } = await load(assets, origin, POLL_FONTS);
  return toPng(kind === "card" ? pollCardSvg(p) : pollPostSvg(p, logo).svg, fonts, POLL_FONT);
}

function toPng(svg: string, fonts: Uint8Array[], family: string): Uint8Array {
  const resvg = new Resvg(svg, { font: { fontBuffers: fonts, defaultFontFamily: family, loadSystemFonts: false } });
  try {
    const img = resvg.render();
    const png = img.asPng();
    img.free();
    return png;
  } finally {
    resvg.free();
  }
}
