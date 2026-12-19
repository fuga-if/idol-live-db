#!/usr/bin/env node
// test/parity/prepare.mjs — 比べる相手 (旧の実装) の src を .parity-legacy/src に写す (npm run test:parity の前段)。
//
//   node test/parity/prepare.mjs [ref]
//
// ref を省くと、PARITY_BASE、無ければ HEAD と upstream/develop (無ければ origin/develop) の分かれ目を使う。
// 写すのは imas-live-api/src だけ。wasm (src/generated) は今の作業ツリーのものを写す
// (wasm/ と migrations/ は Hono 移行で変えていない)。

import { execFileSync, execSync } from "node:child_process";
import fs from "node:fs";
import path from "node:path";

const root = path.resolve(import.meta.dirname, "../..");
const git = (...args) => execFileSync("git", args, { cwd: root, encoding: "utf8" }).trim();

function base() {
  if (process.argv[2]) return process.argv[2];
  if (process.env.PARITY_BASE) return process.env.PARITY_BASE;
  for (const remote of ["upstream/develop", "origin/develop"]) {
    try {
      return git("merge-base", "HEAD", remote);
    } catch {
      // 次の候補へ
    }
  }
  throw new Error("比べる相手が決まらない。node test/parity/prepare.mjs <ref> で渡す");
}

const sha = git("rev-parse", "--verify", `${base()}^{commit}`);
const out = path.join(root, ".parity-legacy");
fs.rmSync(out, { recursive: true, force: true });
fs.mkdirSync(out, { recursive: true });
execSync(`git archive ${sha} src | tar -x -C ${JSON.stringify(out)}`, { cwd: root, stdio: ["ignore", "inherit", "inherit"] });
const generated = path.join(root, "src/generated");
if (!fs.existsSync(generated)) throw new Error("src/generated が無い。先に npm run wasm を流す");
fs.cpSync(generated, path.join(out, "src/generated"), { recursive: true });
fs.writeFileSync(path.join(out, "BASE"), `${sha}\n`);
console.log(`parity: 旧の実装 = ${git("log", "-1", "--format=%h %s", sha)}`);
