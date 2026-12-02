import type { APIRoute } from "astro";
import { page, routes } from "../lib/data";

/**
 * ノートの本文のリンク (`[文字](song_tag:id)` / `[[言葉]]`) の行き先表。
 *
 * ノートは Worker がその場で組むが、タグと言葉のページがあるかどうかは日次ビルドで決まる
 * (付いた曲の無いタグ・記事の無い言葉はページが無い)。そこでビルドのときに
 * 「`<種類>:<id>` → ページの道」を 1 枚に書き出し、Worker が ASSETS から読む。
 * 表に無いリンクは文字だけにする (記事の Rust 側と同じ決め方)。
 */
export const GET: APIRoute = () => {
  const out: Record<string, string> = {};
  for (const r of routes().routes) {
    if (r.kind === "tag" && r.key) out[`song_tag:${r.key}`] = r.path;
    if (r.kind === "word") out[`term:${page<{ title: string }>(r.data).title}`] = r.path;
  }
  return new Response(JSON.stringify(out), { headers: { "Content-Type": "application/json; charset=utf-8" } });
};
