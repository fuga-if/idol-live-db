// poll_segments.ts — 締切後のお題を、投票者の属性 (性別・年代・P歴・担当ブランド) で区切って数える。
// docs/POLLS-V2.md §3.4。GET /polls/:id/segments と Discord の「担当別の 1 位」が共通で使う。
//
// 初回に poll_votes を GROUP BY して poll_segments に書き、poll_segments_done に印を付ける。
// 以後は読むだけ (締切後は票が動かない: 取消も締切後は 409)。
// poll_segments の entity_id = '' の行は「その区分の投票者数」。axis = '_all' は全体の投票者数
// (segment 'total' = 全投票者、'answered' = どれか 1 つでも答えた投票者)。

/** 投票者が 10 人に満たない区分は出さない (サーバで落とす)。 */
export const SEGMENT_MIN_VOTERS = 10;
/** 区分ごとに返す候補の数。 */
export const SEGMENT_TOP = 10;

export const GENDERS = ["male", "female"] as const;
export const AGES = ["10s", "20s", "30s", "40s", "50s+"] as const;
export const CAREERS = ["lt1", "1-3", "3-5", "5-10", "10+"] as const;

export interface SegmentEntry { entity_id: string; vote_count: number }
export interface SegmentView { segment: string; voters: number | null; hidden: boolean; entries: SegmentEntry[] }
export interface AxisView { axis: string; segments: SegmentView[] }
export interface SegmentsResponse { total_voters: number; answered_voters: number; axes: AxisView[] }

/** まだ集計していなければ集計して書く。 */
export async function ensurePollSegments(db: D1Database, pollId: string): Promise<void> {
  const done = await db.prepare("SELECT 1 FROM poll_segments_done WHERE poll_id = ?").bind(pollId).first();
  if (done) return;

  // 締切後に入った票 (voted_at > ends_at) は数えない。
  const from = "FROM poll_votes pv JOIN polls p ON p.id = pv.poll_id";
  const where = "pv.poll_id = ? AND pv.voted_at <= p.ends_at";
  const stmts: D1PreparedStatement[] = [];
  const columns: Array<[string, string]> = [
    ["gender", "voter_gender"], ["age", "voter_age"], ["career", "voter_career"],
  ];
  for (const [axis, col] of columns) {
    stmts.push(
      db.prepare(
        `INSERT OR IGNORE INTO poll_segments (poll_id, axis, segment, entity_id, count)
         SELECT pv.poll_id, ?, pv.${col}, pv.entity_id, COUNT(*) ${from}
          WHERE ${where} AND pv.${col} IS NOT NULL
          GROUP BY pv.${col}, pv.entity_id`
      ).bind(axis, pollId),
      db.prepare(
        `INSERT OR IGNORE INTO poll_segments (poll_id, axis, segment, entity_id, count)
         SELECT pv.poll_id, ?, pv.${col}, '', COUNT(DISTINCT pv.user_id) ${from}
          WHERE ${where} AND pv.${col} IS NOT NULL
          GROUP BY pv.${col}`
      ).bind(axis, pollId)
    );
  }
  // 担当ブランド: 1 票をそのブランドごとに数える (メインが複数なら各ブランドに 1 票)。
  stmts.push(
    db.prepare(
      `INSERT OR IGNORE INTO poll_segments (poll_id, axis, segment, entity_id, count)
       SELECT pv.poll_id, 'brand', j.value, pv.entity_id, COUNT(*)
         ${from}, json_each(pv.voter_brands) j
        WHERE ${where} AND pv.voter_brands IS NOT NULL
        GROUP BY j.value, pv.entity_id`
    ).bind(pollId),
    db.prepare(
      `INSERT OR IGNORE INTO poll_segments (poll_id, axis, segment, entity_id, count)
       SELECT pv.poll_id, 'brand', j.value, '', COUNT(DISTINCT pv.user_id)
         ${from}, json_each(pv.voter_brands) j
        WHERE ${where} AND pv.voter_brands IS NOT NULL
        GROUP BY j.value`
    ).bind(pollId),
    db.prepare(
      `INSERT OR IGNORE INTO poll_segments (poll_id, axis, segment, entity_id, count)
       SELECT ?, '_all', 'total', '', COUNT(DISTINCT pv.user_id) ${from} WHERE ${where}`
    ).bind(pollId, pollId),
    db.prepare(
      `INSERT OR IGNORE INTO poll_segments (poll_id, axis, segment, entity_id, count)
       SELECT ?, '_all', 'answered', '', COUNT(DISTINCT pv.user_id) ${from}
        WHERE ${where} AND (pv.voter_gender IS NOT NULL OR pv.voter_age IS NOT NULL
                            OR pv.voter_career IS NOT NULL OR pv.voter_brands IS NOT NULL)`
    ).bind(pollId, pollId),
    db.prepare("INSERT OR IGNORE INTO poll_segments_done (poll_id) VALUES (?)").bind(pollId)
  );
  await db.batch(stmts);
}

/** 集計 (無ければ作って) を応答の形で返す。 */
export async function readPollSegments(db: D1Database, pollId: string): Promise<SegmentsResponse> {
  await ensurePollSegments(db, pollId);
  const { results } = await db
    .prepare("SELECT axis, segment, entity_id, count FROM poll_segments WHERE poll_id = ?")
    .bind(pollId)
    .all<{ axis: string; segment: string; entity_id: string; count: number }>();

  let total = 0;
  let answered = 0;
  const voters = new Map<string, Map<string, number>>(); // axis -> segment -> 投票者数
  const votes = new Map<string, Map<string, SegmentEntry[]>>(); // axis -> segment -> 候補
  for (const r of results ?? []) {
    if (r.axis === "_all") {
      if (r.segment === "total") total = r.count;
      else if (r.segment === "answered") answered = r.count;
      continue;
    }
    if (r.entity_id === "") {
      if (!voters.has(r.axis)) voters.set(r.axis, new Map());
      voters.get(r.axis)!.set(r.segment, r.count);
    } else {
      if (!votes.has(r.axis)) votes.set(r.axis, new Map());
      const bySegment = votes.get(r.axis)!;
      if (!bySegment.has(r.segment)) bySegment.set(r.segment, []);
      bySegment.get(r.segment)!.push({ entity_id: r.entity_id, vote_count: r.count });
    }
  }

  const fixedOrder: Record<string, readonly string[]> = { gender: GENDERS, age: AGES, career: CAREERS };
  const axes: AxisView[] = [];
  for (const axis of ["gender", "age", "career", "brand"]) {
    const bySegment = voters.get(axis);
    if (!bySegment || bySegment.size === 0) continue;
    const order = fixedOrder[axis]
      ? fixedOrder[axis].filter((s) => bySegment.has(s))
      : [...bySegment.keys()].sort((a, b) => bySegment.get(b)! - bySegment.get(a)! || (a < b ? -1 : a > b ? 1 : 0));
    // 伏せた区分の人数が「その軸を答えていない人 + 伏せた区分の人数」の引き算で割れないように、
    // 合計が 10 人に満たないなら軸ごと出さない (brand は重なるので対象外)。
    if (axis !== "brand") {
      const answeredOnAxis = [...bySegment.values()].reduce((x, y) => x + y, 0);
      const hiddenSum = [...bySegment.values()].filter((n) => n < SEGMENT_MIN_VOTERS).reduce((x, y) => x + y, 0);
      if (hiddenSum > 0 && Math.max(0, total - answeredOnAxis) + hiddenSum < SEGMENT_MIN_VOTERS) continue;
    }
    const segments: SegmentView[] = order.map((segment) => {
      const n = bySegment.get(segment)!;
      const hidden = n < SEGMENT_MIN_VOTERS;
      const entries = hidden
        ? []
        : [...(votes.get(axis)?.get(segment) ?? [])]
            .sort((a, b) => b.vote_count - a.vote_count || (a.entity_id < b.entity_id ? -1 : 1))
            .slice(0, SEGMENT_TOP);
      return { segment, voters: hidden ? null : n, hidden, entries };
    });
    axes.push({ axis, segments });
  }
  return { total_voters: total, answered_voters: answered, axes };
}
