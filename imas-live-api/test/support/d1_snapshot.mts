// test/support/d1_snapshot.mts — migrations を当てた直後の D1 を、作り直すための文の列にする (vitest.config.mts が呼ぶ)。
//
// テストは各テストの前に D1 を空にして作り直す (apply_migrations.ts)。migrations (67 本・約 900 文) を
// 毎回 D1 に当てると 1 テスト 200〜300 ms かかり、全体の時間の大半を占めていた。そこで設定を読む時に
// 1 回だけ Node の SQLite (node:sqlite) に当て、できた表・索引・トリガーの定義 (sqlite_master) と
// 初期データ (brands など) を文の列にする。各テストはこの列を 1 回の batch で D1 に流す。
//
// applyD1Migrations と同じく、当てた migration の記録 (d1_migrations) も作る。
// 外部キーは D1 と同じく有効にしたまま当てる (node:sqlite の既定)。

import { DatabaseSync } from "node:sqlite";

interface Migration {
  name: string;
  queries: string[];
}

const quote = (name: string) => `"${name.replace(/"/g, '""')}"`;

function literal(value: unknown): string {
  if (value === null || value === undefined) return "NULL";
  if (typeof value === "number" || typeof value === "bigint") return String(value);
  if (value instanceof Uint8Array) return `X'${Buffer.from(value).toString("hex")}'`;
  return `'${String(value).replace(/'/g, "''")}'`;
}

export function d1Snapshot(migrations: readonly Migration[]): string[] {
  const db = new DatabaseSync(":memory:");
  // applyD1Migrations が作る記録の表と同じ定義。
  db.exec(`CREATE TABLE IF NOT EXISTS "d1_migrations" (
		id         INTEGER PRIMARY KEY AUTOINCREMENT,
		name       TEXT UNIQUE,
		applied_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP NOT NULL
	);`);
  for (const m of migrations) {
    for (const q of m.queries) db.exec(q);
    db.prepare(`INSERT INTO "d1_migrations" (name) VALUES (?)`).run(m.name);
  }

  const objects = db
    .prepare(
      `SELECT type, name, sql FROM sqlite_master
       WHERE sql IS NOT NULL AND name NOT LIKE 'sqlite_%' AND name NOT LIKE '_cf_%'`
    )
    .all() as Array<{ type: string; name: string; sql: string }>;
  const of = (type: string) => objects.filter((o) => o.type === type);
  const tables = of("table");
  const inserts: string[] = [];
  for (const t of [...tables.map((x) => x.name), "sqlite_sequence"]) {
    for (const row of db.prepare(`SELECT * FROM ${quote(t)}`).all() as Array<Record<string, unknown>>) {
      const cols = Object.keys(row);
      inserts.push(`INSERT INTO ${quote(t)} (${cols.map(quote).join(", ")}) VALUES (${cols.map((c) => literal(row[c])).join(", ")})`);
    }
  }
  db.close();
  // 前のテストファイルの表が残っていても作り直せるように、先に消す (--no-isolate では
  // 同じランタイムで次のファイルが走り、reset() の後にも表が残ることがある)。
  // 索引とトリガーは表と一緒に消える。外部キーは batch の終わりにまとめて確かめる。
  const drops = [
    "PRAGMA defer_foreign_keys = true",
    ...of("view").map((o) => `DROP VIEW IF EXISTS ${quote(o.name)}`),
    ...tables.map((o) => `DROP TABLE IF EXISTS ${quote(o.name)}`).reverse(),
  ];
  // 初期データはトリガーを作る前に入れる (入れた時点の状態をそのまま戻すので、トリガーを二重に走らせない)。
  return drops.concat([...tables, ...of("index"), ...of("view")].map((o) => o.sql), inserts, of("trigger").map((o) => o.sql));
}
