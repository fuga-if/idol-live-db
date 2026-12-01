// 用語辞典の最初の記事 (AI が書いた版) を、確かめてから API に入れる形にする。
//
//   node tools/article_seed/build.mjs            確かめて tools/article_seed/out/<種類>.json を書く
//
// 確かめること:
//   - 本文が imas-article (Syntax::GLOSSARY) で読めること (Worker と同じ wasm を使う)
//   - 対象のタグと、本文のリンク先のタグが本番にあって消されていないこと
//   - 有効なタグのうち、記事の無いものが無いこと (skip.txt に挙げたものを除く)
// 入れるのは POST /admin/articles/seed (モデレーター。記事の無い対象だけ。50 件ずつ)。
import { readFileSync, writeFileSync, mkdirSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.join(here, "..", "..");
const wasmPath = path.join(root, "imas-live-api", "src", "generated", "imas_article.wasm");
const { exports: w } = new WebAssembly.Instance(new WebAssembly.Module(readFileSync(wasmPath)), {});

function check(src) {
  const input = new TextEncoder().encode(src);
  const ptr = w.alloc(input.length);
  new Uint8Array(w.memory.buffer, ptr, input.length).set(input);
  const packed = w.check(ptr, input.length);
  w.dealloc(ptr, input.length);
  const outPtr = Number(packed >> 32n);
  const outLen = Number(packed & 0xffffffffn);
  const json = new TextDecoder().decode(new Uint8Array(w.memory.buffer, outPtr, outLen));
  w.dealloc(outPtr, outLen);
  return JSON.parse(json);
}

// 語彙 (有効なものだけ)。本番の D1 から取ったもの (out/prod_<表>.json) を正にする。
// db/community.sql のスナップショットは本番より大幅に少ないことがあるので使わない (2026-12-01 に 173 対 531)。
//   取り方: npx wrangler d1 execute imas-live-db --remote --json \
//             --command "SELECT id, name FROM <表> WHERE status != 'removed' ORDER BY id;" > out/prod_<表>.json
const TABLE = { song_tag: "tags", idol_tag: "idol_tag_master", unit_tag: "unit_tag_master" };
const vocab = {};
for (const [type, table] of Object.entries(TABLE)) {
  const raw = readFileSync(path.join(here, "out", `prod_${table}.json`), "utf8");
  vocab[type] = new Map(JSON.parse(raw.slice(raw.indexOf("[")))[0].results.map((r) => [r.id, r.name]));
}
// わざと書いていないタグ (打ち間違いに見える・意味が確かめられない)。記事が無くてもよい。
const SKIP = new Set(
  readFileSync(path.join(here, "skip.txt"), "utf8").split("\n").map((l) => l.replace(/#.*/, "").trim()).filter(Boolean)
);

const problems = [];
mkdirSync(path.join(here, "out"), { recursive: true });
for (const type of Object.keys(TABLE)) {
  const text = readFileSync(path.join(here, `${type}.md`), "utf8");
  const parts = text.split(/^<!-- (\w+):(\S+) (.+?) -->$/m);
  const items = [];
  for (let i = 1; i < parts.length; i += 4) {
    const [kind, id, name, body] = parts.slice(i, i + 4);
    const where = `${kind}:${id} (${name})`;
    if (kind !== type) problems.push(`${where}: ${type}.md に別の種類が混ざっている`);
    if (!vocab[type].has(id)) problems.push(`${where}: タグが無い`);
    else if (vocab[type].get(id) !== name) problems.push(`${where}: 名前が違う (${vocab[type].get(id)})`);
    const markdown = body.replace(/<!--[\s\S]*?-->/g, "").trim();
    const checked = check(markdown);
    if (!checked.ok) {
      problems.push(`${where}: ${checked.error} (line ${checked.line})`);
      continue;
    }
    for (const l of checked.links) {
      if (TABLE[l.kind] && !vocab[l.kind].has(l.id)) problems.push(`${where}: リンク先 ${l.kind}:${l.id} が無い`);
    }
    items.push({ targetId: id, markdown: checked.markdown, preview: checked.preview, charCount: checked.charCount, links: checked.links });
  }
  const written = new Set(items.map((x) => x.targetId));
  for (const [id, name] of vocab[type]) {
    if (!written.has(id) && !SKIP.has(`${type}:${id}`)) problems.push(`${type}:${id} (${name}): 記事が無い`);
  }
  writeFileSync(path.join(here, "out", `${type}.json`), JSON.stringify({ targetType: type, items }, null, 2) + "\n");
  console.log(`${type}: ${items.length} 本`);
}
if (problems.length) {
  console.error(problems.join("\n"));
  process.exit(1);
}
