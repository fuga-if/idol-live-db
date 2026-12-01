// 記事の本文の確かめ (imas-article) を wasm にして src/generated/ に置く。
// `npm test` / `npm run typecheck` / `npm run deploy` の前に自動で走る (package.json の pre*)。
// 出力は生成物なので commit しない (.gitignore)。規則は imas-article にだけある。
import { execFileSync } from "node:child_process";
import { copyFileSync, mkdirSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const crate = path.join(here, "imas-article-wasm");
execFileSync("cargo", ["build", "--release", "--target", "wasm32-unknown-unknown", "--manifest-path", path.join(crate, "Cargo.toml")], {
  stdio: "inherit",
});
const targetDir = process.env.CARGO_TARGET_DIR ?? path.join(crate, "target");
const out = path.join(here, "..", "src", "generated");
mkdirSync(out, { recursive: true });
copyFileSync(path.join(targetDir, "wasm32-unknown-unknown", "release", "imas_article_wasm.wasm"), path.join(out, "imas_article.wasm"));
