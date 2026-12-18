// routes/steps.ts — ルート表で guarded() に渡す前段の確認。
//
// 移す前はハンドラの先頭で id のデコードと引数の確かめをしていた。その数行を、ここの確認の
// 列としてルート表に書く。文言・ステータス (400 bad_request)・順は移す前と同じ。

import { DEFAULT_LIMIT, MAX_LIMIT, type ListKind } from "../queries";
import { fail } from "../responders";
import type { RawParams, Step } from "../routing";

export const ID_MAX = 200;
const BRAND_RE = /^[a-z0-9_]{1,32}$/;

const bad = (message: string) => fail(400, "bad_request", message);

/**
 * パスの値 `:name` を percent-decode して、同じ名前で渡す。
 * 壊れた符号化は 400、空と ID_MAX 文字を超えるものも 400。
 */
export function pathId<const K extends string>(name: K): Step<Record<K, string>> {
  return Object.assign(
    (_ctx: unknown, params: RawParams) => {
      let id: string;
      try {
        id = decodeURIComponent(params[name]);
      } catch {
        return bad("id の percent-encoding が壊れています");
      }
      if (id.length === 0 || id.length > ID_MAX) return bad("id が不正です");
      return { [name]: id } as Record<K, string>;
    },
    { doc: { pathParam: name } }
  );
}

export interface ListQuery {
  q?: string;
  brand?: string;
  /** アイドルの持ち歌で絞る (songs のみ) */
  idol?: string;
  limit: number;
  cursor: number;
}

/** 一覧の引数。知らない引数・範囲の外・q と idol の併用は 400。空の値は無いものとして扱う。 */
export function listQuery(kind: ListKind): Step<{ query: ListQuery }> {
  return (ctx) => {
    const p = ctx.url.searchParams;
    const allowed = new Set(["q", "brand", "limit", "cursor", ...(kind === "song" ? ["idol"] : [])]);
    for (const k of p.keys()) {
      if (!allowed.has(k)) return bad(`知らない引数: ${k} (使えるのは ${[...allowed].join(" / ")})`);
    }
    const num = (name: string, def: number, min: number, max: number): number | string => {
      const raw = p.get(name);
      if (raw === null || raw === "") return def;
      if (!/^\d{1,9}$/.test(raw)) return `${name} は整数です`;
      const n = Number(raw);
      return n < min || n > max ? `${name} は ${min}〜${max} です` : n;
    };
    const limit = num("limit", DEFAULT_LIMIT, 1, MAX_LIMIT);
    if (typeof limit === "string") return bad(limit);
    const cursor = num("cursor", 0, 0, 999_999_999);
    if (typeof cursor === "string") return bad(cursor);
    const brand = p.get("brand") || undefined;
    if (brand !== undefined && !BRAND_RE.test(brand)) return bad("brand が不正です");
    const idol = p.get("idol") || undefined;
    if (idol !== undefined && idol.length > ID_MAX) return bad("idol が不正です");
    const q = p.get("q") || undefined;
    if (q !== undefined && q.length > 64) return bad("q は 64 文字までです");
    if (q !== undefined && idol !== undefined) return bad("q と idol は同時に使えません");
    return { query: { q, brand, idol, limit, cursor } };
  };
}
