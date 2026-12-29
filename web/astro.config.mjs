// @ts-check
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { defineConfig } from "astro/config";
import sitemap from "@astrojs/sitemap";
import { assetVersion, dataRoot } from "./scripts/data-root.mjs";
import { buildHeaders } from "./scripts/headers.mjs";

/**
 * sitemap のための routes.json の索引。
 *
 * ここで作るのは「decode 済みパス → routes.json の正規パス」の対応表 1 つだけで、
 * URL の組み立て規則も index / noindex の判断も持たない (どちらも Rust が決めている)。
 *
 * なぜ引き当てが要るか:
 *  - Astro が sitemap に出す `loc` は `@` を percent-encode せず生で書く。
 *    `share_text.rs` に「SNS が `@` で URL を切ってしまい 404 になった」実害の記録があり、
 *    配信物に 2 通りの綴りを出したくない。**正は routes.json の `path`** なので、
 *    `serialize` でそこに引き当てて書き戻す。
 *  - noindex の判定も同じ対応表を使う (綴りの揺れで取りこぼす余地を無くす)。
 *
 * ※ web/data が無い状態 (npm run check だけ回すとき) でも config が壊れないようにする。
 */
function routeIndex() {
  const empty = { canonical: /** @type {Map<string, string>} */ (new Map()), noindex: new Set() };
  const file = path.join(dataRoot(), "routes.json");
  if (!fs.existsSync(file)) return empty;
  try {
    const routes = JSON.parse(fs.readFileSync(file, "utf8"));
    const canonical = new Map();
    for (const r of routes.routes ?? []) canonical.set(decodePath(r.path), r.path);
    const noindex = new Set();
    for (const p of routes.noindexPaths ?? []) noindex.add(decodePath(p));
    return { canonical, noindex };
  } catch {
    return empty;
  }
}

/** 綴りの揺れを吸収するための鍵。decode できない綴りはそのまま鍵にする。 */
function decodePath(/** @type {string} */ p) {
  try {
    return decodeURIComponent(p);
  } catch {
    return p;
  }
}

/** @type {ReturnType<typeof routeIndex> | null} */
let routesCache = null;
/**
 * sitemap を実際に書き出すときまで routes.json を読まない。
 * config はページを 1 枚も作らないコマンド (astro check / astro info) でも読まれ、
 * そこで data/ を要求すると「型検査したいだけなのに export が要る」になる。
 */
const routes = () => (routesCache ??= routeIndex());

/**
 * Rust が出した配信物 (検索索引と themes.css) を `dist/` へ写す。
 *
 * `web/data/` は public/ の外に置いてある (詳細ページ 7,600 個を dist に出さないため) ので、
 * 配信が要るファイルだけをここで運ぶ。検索索引は `dist/search/` に置く
 * (`/search/` の index.html と同じディレクトリに同居できる)。
 */
function copyGeneratedAssets() {
  return {
    name: "imas:copy-generated-assets",
    hooks: {
      /** dev サーバでも themes.css を配る (無いと全ページが neutral 色で見え、確認にならない)。
       *  @param {{ server: import("vite").ViteDevServer }} ctx */
      "astro:server:setup": ({ server }) => {
        server.middlewares.use("/themes.css", (_req, res) => {
          const themes = path.join(dataRoot(), "themes.css");
          if (!fs.existsSync(themes)) {
            res.statusCode = 404;
            res.end();
            return;
          }
          res.setHeader("Content-Type", "text/css; charset=utf-8");
          res.end(fs.readFileSync(themes));
        });
      },
      /** @param {{ dir: URL, logger: { info: (m: string) => void, warn: (m: string) => void } }} ctx */
      "astro:build:done": ({ dir, logger }) => {
        const root = dataRoot();

        // テーマ (エンティティ色の CSS 変数)。無いと全ページが neutral 表示になる。
        const themes = path.join(root, "themes.css");
        if (fs.existsSync(themes)) {
          fs.copyFileSync(themes, new URL("themes.css", dir));
          logger.info(`themes.css を配置しました (${fs.statSync(themes).size} B)`);
        } else {
          logger.warn(`${themes} がありません (色が neutral のままになります)`);
        }

        // ユニットの判子画像 (Discord の #投票結果 のサムネ専用。docs/POLLS-V2.md §6)。
        const emblems = path.join(root, "emblems", "units");
        if (fs.existsSync(emblems)) {
          const edest = new URL("emblems/units/", dir);
          fs.mkdirSync(edest, { recursive: true });
          let e = 0;
          for (const name of fs.readdirSync(emblems)) {
            if (!name.endsWith(".png")) continue;
            fs.copyFileSync(path.join(emblems, name), path.join(fileURLToPath(edest), name));
            e += 1;
          }
          logger.info(`判子画像 ${e} ファイルを dist/emblems/units/ に配置しました`);
        }

        // お題の候補ピッカーの索引 (docs/WEB-POLLS.md)。お題のページの島が、ピッカーを開いたときに読む。
        // `/polls/*` は Worker が先に受けるので、`/poll-pick/` に置く。
        const pick = path.join(root, "poll-pick");
        if (fs.existsSync(pick)) {
          const pdest = new URL("poll-pick/", dir);
          fs.mkdirSync(pdest, { recursive: true });
          let k = 0;
          for (const name of fs.readdirSync(pick)) {
            if (!name.endsWith(".json")) continue;
            fs.copyFileSync(path.join(pick, name), new URL(name, pdest));
            k += 1;
          }
          logger.info(`候補ピッカーの索引 ${k} ファイルを dist/poll-pick/ に配置しました`);
        } else {
          logger.warn(`${pick} がありません (お題のページでほかの候補を選べません)`);
        }

        // 検索索引。
        const src = path.join(root, "search");
        if (!fs.existsSync(src)) {
          logger.warn(`検索索引が見つかりません: ${src} (/search/ は結果を出せません)`);
          return;
        }
        const dest = new URL("search/", dir);
        fs.mkdirSync(dest, { recursive: true });
        let n = 0;
        for (const name of fs.readdirSync(src)) {
          if (!name.endsWith(".json")) continue;
          fs.copyFileSync(path.join(src, name), new URL(name, dest));
          n += 1;
        }
        logger.info(`検索索引 ${n} ファイルを dist/search/ に配置しました`);

        // 生テーブル。ブラウザ (wasm) が snapshot_build::build で Snapshot を
        // 組み直すための素材。**派生 (索引) は配らない。**
        // 絞り込みを開いた人だけが取りに行くので、一覧 HTML の重さは増えない。
        const tables = path.join(root, "snapshot", "tables.json");
        if (fs.existsSync(tables)) {
          const sdest = new URL("snapshot/", dir);
          fs.mkdirSync(sdest, { recursive: true });
          fs.copyFileSync(tables, new URL("tables.json", sdest));
          const mb = (fs.statSync(tables).size / 1048576).toFixed(1);
          logger.info(`生テーブルを dist/snapshot/ に配置しました (${mb} MB)`);
        } else {
          logger.warn(`${tables} がありません (一覧の絞り込みが動きません)`);
        }

        // P名刺 (`/p/`) の台帳。id → 名前・色・URL を引くためだけの小さな JSON で、
        // 名刺の中身 (# の後ろ) はここに無い。island がブラウザから直接 fetch する。
        const catalog = path.join(root, "p", "catalog.json");
        if (fs.existsSync(catalog)) {
          const cdest = new URL("p/", dir);
          fs.mkdirSync(cdest, { recursive: true });
          fs.copyFileSync(catalog, new URL("catalog.json", cdest));
          logger.info(`p/catalog.json を配置しました (${fs.statSync(catalog).size} B)`);
        } else {
          logger.warn(`${catalog} がありません (/p/ が名刺を描けません)`);
        }
      },
    },
  };
}

/**
 * 配信ヘッダ (`dist/_headers`: CSP など) をビルドのたびに組む。
 *
 * ブラウザが自分以外のどこと通信してよいか (CSP の connect-src) は Rust が `meta.json` の
 * `connectOrigins` で決める (歌詞を出す間だけ歌詞 API が入る)。手書きの _headers だと、
 * 歌詞を開け閉めするたびに人が CSP を直す必要があった。書式は scripts/headers.mjs。
 */
function writeHeaders() {
  return {
    name: "imas:write-headers",
    hooks: {
      /** @param {{ dir: URL, logger: { info: (m: string) => void } }} ctx */
      "astro:build:done": ({ dir, logger }) => {
        const meta = JSON.parse(fs.readFileSync(path.join(dataRoot(), "meta.json"), "utf8"));
        fs.writeFileSync(new URL("_headers", dir), buildHeaders(meta));
        logger.info(`_headers を組みました (connect-src の外部: ${meta.connectOrigins.length} 件)`);
      },
    },
  };
}

export default defineConfig({
  site: "https://idollivedb.fugaapp.site",
  output: "static",
  trailingSlash: "always",
  // CSP (scripts/headers.mjs が組む _headers) が `style-src 'self'` = unsafe-inline 無しなので、
  // CSS は必ず外部ファイルにする ("auto" だと小さい CSS が <style> に入って全ページで死ぬ)。
  build: { format: "directory", inlineStylesheets: "never" },
  compressHTML: true,
  integrations: [
    copyGeneratedAssets(),
    writeHeaders(),
    sitemap({
      // お題の一覧は Worker がその場で組む (Astro は焼かない) ので、ここで足す。
      customPages: ["https://idollivedb.fugaapp.site/polls/"],
      filter: (page) =>
        !page.includes("/404") &&
        // ノートの枠 (web の Worker が中身を差し込む土台)。直接は開かない。
        !page.includes("/notes-shell/") &&
        !page.includes("/notes-write-shell/") &&
        !page.includes("/polls-shell/") &&
        // 自分の回収率と、シェアされた未回収の一覧の枠 (人ごとのページ)。
        !page.includes("/collection") &&
        !routes().noindex.has(decodePath(new URL(page).pathname)),
      // `loc` を routes.json の綴りに揃える (Astro は `@` を生で出すため)。
      serialize: (item) => {
        const url = new URL(item.url);
        const canonical = routes().canonical.get(decodePath(url.pathname));
        if (canonical) item.url = new URL(canonical, url.origin).href;
        return item;
      },
    }),
  ],
  vite: {
    build: { assetsInlineLimit: 0 },
    // 生テーブルの URL に付ける版 (src/lib/listfilter/query.ts が読む)。
    define: { __SNAPSHOT_TABLES_V__: JSON.stringify(assetVersion("snapshot/tables.json")) },
  },
});
