/**
 * `web/data/**.json` を読む **唯一の入口**。
 *
 * ここに join / filter / sort / 「今日」の判定 / 色の決定を **1 行も書かない** (INV-1)。
 * それらはすべて imas-core (Rust) が済ませて JSON に落としてあり、Astro は
 * 「読んで HTML の要素に置く」だけをする。
 *
 * データ根と schemaVersion は `scripts/data-root.mjs` が正
 * (prebuild の門番・vitest・パリティ検査も同じものを見る)。
 */
import fs from "node:fs";
import path from "node:path";
import { SCHEMA_VERSION, dataRoot } from "../../scripts/data-root.mjs";
import type { SiteMeta } from "./schema/SiteMeta";
import type { RoutesFile } from "./schema/RoutesFile";
import type { RouteKind } from "./schema/RouteKind";

export { SCHEMA_VERSION, dataRoot };

const ROOT = dataRoot();

/**
 * データ根の下から JSON を 1 個読む。
 * schemaVersion を持つファイルは必ず突き合わせ、ずれていたらビルドを落とす
 * (古い web/data のまま新しいテンプレートで組み上がるのを防ぐ)。
 */
export function readJson<T>(rel: string): T {
  const file = path.join(ROOT, rel);
  let text: string;
  try {
    // 存在確認を別に投げず、読んで ENOENT を捕まえる。7,600 ページ分の
    // stat を省ける上に、read と exists の間で消えた場合の取りこぼしも無い。
    text = fs.readFileSync(file, "utf8");
  } catch (err) {
    if ((err as NodeJS.ErrnoException).code === "ENOENT") {
      throw new Error(
        `データが見つかりません: ${file}\n` +
          "先に `npm run export` (実データ) を回すか、IMAS_WEB_DATA=./data-fixture を指定してください。",
      );
    }
    throw err;
  }
  const value = JSON.parse(text) as T & { schemaVersion?: number };
  if (value.schemaVersion !== undefined && value.schemaVersion !== SCHEMA_VERSION) {
    throw new Error(
      `schemaVersion が一致しません: ${file} (${value.schemaVersion} != ${SCHEMA_VERSION})`,
    );
  }
  return value;
}

/* --------------------------------------------------------------------------
 * サイト全体で 1 回だけ読むもの。
 * 詳細ページ (約 7,600 個) は都度読む = ビルド中の常駐メモリを一定に保つ。
 * ----------------------------------------------------------------------- */

let metaCache: SiteMeta | null = null;
/** `meta.json` — 件数・「今日」(JST)・アプリと外部サイトへのリンク。 */
export const meta = (): SiteMeta => (metaCache ??= readJson<SiteMeta>("meta.json"));

let routesCache: RoutesFile | null = null;
/** `routes.json` — 全ルート。`getStaticPaths` はこれを返すだけにする。 */
export const routes = (): RoutesFile => (routesCache ??= readJson<RoutesFile>("routes.json"));

let idByData: Map<string, string> | null = null;
/**
 * 詳細ページの DB 上の id (`RouteEntry.id`)。URL には使わず、ノートの逆引き
 * (NoteRefs.astro の `song:<id>` など) にだけ使う。
 */
export function routeId(dataPath: string): string | null {
  idByData ??= new Map(routes().routes.flatMap((r) => (r.id ? [[r.data, r.id] as [string, string]] : [])));
  return idByData.get(dataPath) ?? null;
}

/**
 * ページ 1 枚ぶんの JSON。`RouteEntry.data` に入っている相対パスをそのまま渡す
 * (ファイル名の組み立て規則を TS 側に持たないため)。
 */
export const page = <T>(dataPath: string): T => readJson<T>(dataPath);

/**
 * `getStaticPaths` の定型。ルート種別と params 名を渡すと
 * `{ params, props: { data } }` の配列になる。
 *
 * `RouteEntry.key` が params に渡す値 (`id` は DB 上の id であって URL の材料にしない)。
 * ここでの絞り込みは「このルートファイルが担当する行を拾う」配線であって、
 * 表示規則ではない (何を出すか / どう並べるかは Rust が routes.json を作る時点で決めている)。
 */
export function pathsFor(
  kind: RouteKind,
  paramName: string,
): { params: Record<string, string>; props: { data: string } }[] {
  return routes().routes.flatMap((r) =>
    r.kind === kind && r.key !== null
      ? [{ params: { [paramName]: r.key }, props: { data: r.data } }]
      : [],
  );
}

/**
 * パラメータを取らない単独ページ (トップ / 一覧のトップ など) の JSON パス。
 * 見つからなければビルドを落とす (ページだけ空で出る事故を防ぐ)。
 */
export function routeData(kind: RouteKind, urlPath: string): string {
  const hit = routes().routes.find((r) => r.kind === kind && r.path === urlPath);
  if (!hit) {
    throw new Error(`routes.json に ${kind} の ${urlPath} がありません`);
  }
  return hit.data;
}

/**
 * 出すかどうかを Rust が決める単独ページ (お題 / コールガイド / タグの一覧) の
 * `getStaticPaths`。行があれば 1 件、無ければ `[]` (= ページを作らない)。
 *
 * 集計が空・写しが無いとき、Rust はルートごと出さない。そこで `routeData` のように
 * 投げると、1 枚のために 7,600 ページのビルドが丸ごと落ちる。
 * `[...slug].astro` から呼び、`slug: undefined` でそのディレクトリの index にする。
 * URL はファイルの置き場所が決めるので、Rust の path と食い違っていたら落とす。
 */
export function optionalPage(
  kind: RouteKind,
  urlPath: string,
): { params: { slug: undefined }; props: { data: string } }[] {
  const hits = routes().routes.filter((r) => r.kind === kind);
  const moved = hits.find((r) => r.path !== urlPath);
  if (moved) {
    throw new Error(`routes.json の ${kind} が ${moved.path} を指しています (ページは ${urlPath})`);
  }
  return hits.map((r) => ({ params: { slug: undefined }, props: { data: r.data } }));
}
