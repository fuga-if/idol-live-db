// cards.ts — 札 (曲・アイドル・ユニット・ライブ・公演の名前・色・Web の URL) をまとめて引く口。
//
//   GET /cards?keys=song:<id>,idol:<id>,…   (最大 100 件)
//
// 札の中身は公開データ API の D1 (MASTER_DB の docs、kind = card) で、ノートの差し込みと同じもの
// (imas-core の web_export/cards.rs が書く)。Web のお題のページ (docs/WEB-POLLS.md) が候補の名前を
// 引くのに使う。誰が読んでも同じなので公開キャッシュに置く。公演の札のセトリは重いので落とす。

import { communityDocs } from "./community_doc";
import { loadCards } from "../note_render";
import type { Route } from "../routing";
import type { RouteContext } from "./context";

export const CARD_KINDS = ["song", "idol", "unit", "event", "show"] as const;
export const MAX_CARD_KEYS = 100;

/** `keys` を `{kind, id}` に分ける。不正ならエラー文を返す。 */
export function parseCardKeys(raw: string | null): { kind: string; id: string }[] | string {
  const keys = (raw ?? "").split(",").filter((k) => k !== "");
  if (keys.length === 0) return "keys is required";
  if (keys.length > MAX_CARD_KEYS) return `keys must be ${MAX_CARD_KEYS} or fewer`;
  const out: { kind: string; id: string }[] = [];
  for (const k of keys) {
    const i = k.indexOf(":");
    const kind = i < 0 ? "" : k.slice(0, i);
    const id = i < 0 ? "" : k.slice(i + 1);
    if (!(CARD_KINDS as readonly string[]).includes(kind) || id === "" || id.length > 200) {
      return "keys must be 'kind:id' with kind song, idol, unit, event or show";
    }
    out.push({ kind, id });
  }
  return out;
}

export const cardsRoutes: readonly Route[] = [{ method: "GET", path: "/cards", handler: (ctx) => getCards(ctx), doc: communityDocs.cards }];

async function getCards(ctx: RouteContext): Promise<Response | null> {
  const { env, url, json, error } = ctx;
  const refs = parseCardKeys(url.searchParams.get("keys"));
  if (typeof refs === "string") return error(refs, 400);
  const found = await loadCards(env.MASTER_DB, refs);
  const cards: Record<string, unknown> = {};
  for (const [key, card] of found) {
    const { setlist: _setlist, ...rest } = card;
    cards[key] = rest;
  }
  return json({ cards }, 200, { "Cache-Control": "public, max-age=300" });
}
