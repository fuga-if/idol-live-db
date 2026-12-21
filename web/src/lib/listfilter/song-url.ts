/**
 * 楽曲の検索の状態と URL の往復 (DOM に触らない純粋関数)。
 *
 * **ここに条件の解釈は無い。** 条件そのもの (`SongSearchQuery`) を読むのも、旧い形を読み替えるのも
 * コア (`SongSearchQuery::from_json`) の仕事で、ここは文字列を運ぶだけ。
 *
 * URL の鍵:
 * - `q` — 検索欄の文
 * - `x` — 外した札 (文から拾ったもの) の鍵。1 つにつき 1 回 (`x=a&x=b`)
 * - `f` — 絞り込みシートの条件のうち、土台 (`queryBase`) から変えた所だけの JSON
 * - `sort` / `dir` — 並べ替え (今までと同じ)
 *
 * 旧い URL の鍵 (`title` / `idolIds` / `cdSeries` … = `queryBase` の鍵) もそのまま読む。
 * 値の形 (配列はカンマ区切り・真偽値は `true`) は土台の値の形に合わせる (旧い島が書いていた形)。
 * `title` は検索欄の文に入れる (曲名で探していた人の語は、文としてもそのまま曲名で探される)。
 */

export const SEARCH_PARAMS = ["q", "x", "f"] as const;

/** 土台と違うかを比べない鍵 (並べ替えは `sort` / `dir` で別に持つ)。 */
const NOT_IN_PATCH = new Set(["sort"]);

export interface SongSearchUrl {
  text: string;
  dismissed: string[];
  /** シートの条件のうち土台から変えた所 (新しい形)。 */
  patch: Record<string, unknown>;
  /** 旧い鍵で来た条件 (旧い形。土台に重ねてコアに読み替えさせる)。無ければ `null`。 */
  legacy: Record<string, unknown> | null;
  sort: string | null;
  ascending: boolean | null;
}

/** URL のクエリを読む。`legacyBase` は旧い形の土台 (`queryBase`)、`fixed` はページが決めている軸。 */
export function readSongSearchUrl(
  search: string,
  legacyBase: Record<string, unknown>,
  fixed: ReadonlySet<string>,
): SongSearchUrl {
  const p = new URLSearchParams(search);
  let patch: Record<string, unknown> = {};
  const f = p.get("f");
  if (f) {
    try {
      const parsed: unknown = JSON.parse(f);
      if (parsed && typeof parsed === "object" && !Array.isArray(parsed)) patch = parsed as Record<string, unknown>;
    } catch {
      // 壊れた `f` は無かったことにする (一覧は読める)。
    }
  }
  let text = p.get("q") ?? "";
  let legacy: Record<string, unknown> | null = null;
  for (const [key, base] of Object.entries(legacyBase)) {
    if (fixed.has(key) || key === "sort" || key === "ascending") continue;
    const raw = p.get(key);
    if (!raw) continue;
    if (key === "title") {
      if (!text) text = raw;
      continue;
    }
    legacy ??= {};
    legacy[key] = Array.isArray(base) ? raw.split(",").filter(Boolean) : typeof base === "boolean" ? raw === "true" : raw;
  }
  const dir = p.get("dir");
  return {
    text,
    dismissed: p.getAll("x").filter(Boolean),
    patch,
    legacy,
    sort: p.get("sort") || null,
    ascending: dir === "asc" ? true : dir === "desc" ? false : null,
  };
}

/** シートの条件のうち、土台と違う鍵だけ (どちらも新しい形)。 */
export function sheetPatch(sheet: Record<string, unknown>, base: Record<string, unknown>): Record<string, unknown> {
  const out: Record<string, unknown> = {};
  for (const [key, value] of Object.entries(sheet)) {
    if (NOT_IN_PATCH.has(key)) continue;
    if (JSON.stringify(value) !== JSON.stringify(base[key])) out[key] = value;
  }
  return out;
}

/** 状態を URL のクエリ文字列 (`?` 無し) にする。 */
export function writeSongSearchUrl(s: {
  text: string;
  dismissed: readonly string[];
  patch: Record<string, unknown>;
  sort: string | null;
  ascending: boolean | null;
}): string {
  const q = new URLSearchParams();
  if (s.text.trim()) q.set("q", s.text);
  for (const key of s.dismissed) q.append("x", key);
  if (Object.keys(s.patch).length > 0) q.set("f", JSON.stringify(s.patch));
  if (s.sort) q.set("sort", s.sort);
  if (s.ascending !== null) q.set("dir", s.ascending ? "asc" : "desc");
  return q.toString();
}
