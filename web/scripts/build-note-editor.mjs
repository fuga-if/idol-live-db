// ブログの書く面 (ImasLiveDB/Resources/ArticleEditor/note_editor.html) を作る。
//
//   型紙 web/note-editor/template.html の /*BUNDLE*/ に、web/note-editor/src/main.ts (ProseMirror) を
//   esbuild で 1 つにまとめて埋め込む。iOS は同梱、Web は notes-editor.html.ts が ?raw で読む (1 ファイルのまま)。
//
//   node scripts/build-note-editor.mjs          書き出す
//   node scripts/build-note-editor.mjs --check  書き出したものが今のソースと同じか確かめる (違えば exit 1)
import { build } from "esbuild";
import { readFileSync, writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import path from "node:path";

const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(here, "..");
const OUT = path.resolve(root, "../ImasLiveDB/Resources/ArticleEditor/note_editor.html");

export async function renderNoteEditor() {
  const result = await build({
    entryPoints: [path.join(root, "note-editor/src/main.ts")],
    bundle: true,
    write: false,
    format: "iife",
    minify: true,
    legalComments: "none",
    target: ["safari15", "chrome100"],
    charset: "utf8",
  });
  // 埋め込んだ中で </script> が終わりと読まれないように。
  const js = result.outputFiles[0].text.replace(/<\/script/gi, "<\\/script").trim();
  const template = readFileSync(path.join(root, "note-editor/template.html"), "utf8");
  return template.replace("/*BUNDLE*/", () => js);
}

if (process.argv[1] && fileURLToPath(import.meta.url) === path.resolve(process.argv[1])) {
  const html = await renderNoteEditor();
  if (process.argv.includes("--check")) {
    if (readFileSync(OUT, "utf8") !== html) {
      console.error("note_editor.html が web/note-editor のソースと合っていません。cd web && npm run note-editor で作り直してください。");
      process.exit(1);
    }
    console.log("note_editor.html はソースと同じです");
  } else {
    writeFileSync(OUT, html);
    console.log(`書き出しました: ${path.relative(process.cwd(), OUT)} (${(html.length / 1024).toFixed(0)} KB)`);
  }
}
