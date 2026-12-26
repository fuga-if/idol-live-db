// お題の 1 日の作成枠 (imas-live-api/src/rate_limit.ts の checkRateLimit と、routes/polls.ts の POST /polls)。
//
// checkRateLimit は「INSERT ... ON CONFLICT DO UPDATE SET count = count + 1 RETURNING count」1 文で
// 数えて判定する (1 段)。そのあと入力の検証をし、通ればお題を INSERT する (もう 1 段)。
// 同じ人の作成が同時に何本来ても、作れるお題は 1 日 LIMIT 件までかを見る。
// 弾かれた送信 (429・入力の 400) も枠を使うのは意図どおり (rate_limit.ts のコメント、アプリと Web の作成画面の案内)。
module poll_quota {
  pure val LIMIT = 5
  pure val MAX_REQS = 9

  type Req = { stage: int, valid: bool }

  var used: int          // rate_limits.count (今日の分)
  var created: int       // 今日作られたお題
  var reqs: int -> Req
  var nextId: int

  pure def drop(m: int -> Req, k: int): int -> Req = m.keys().exclude(Set(k)).mapBy(x => m.get(x))

  action init = all { used' = 0, created' = 0, reqs' = Map(), nextId' = 0 }

  action send = all {
    nextId < MAX_REQS,
    nondet valid = Set(true, false).oneOf()
    reqs' = reqs.put(nextId, { stage: 0, valid: valid }),
    nextId' = nextId + 1,
    used' = used,
    created' = created,
  }

  action advance = all {
    reqs.keys().size() > 0,
    nondet id = reqs.keys().oneOf()
    val r = reqs.get(id)
    if (r.stage == 0)
      // checkRateLimit: +1 してから、増えた値が上限以内か。
      if (used + 1 <= LIMIT) all { used' = used + 1, reqs' = reqs.set(id, { ...r, stage: 1 }), created' = created, nextId' = nextId }
      else all { used' = used + 1, reqs' = drop(reqs, id), created' = created, nextId' = nextId }   // 429
    else
      // 入力の検証 → INSERT INTO polls
      all { created' = if (r.valid) created + 1 else created, reqs' = drop(reqs, id), used' = used, nextId' = nextId },
  }

  action step = any { send, advance }

  val createdWithinLimit = created <= LIMIT
  // 作られたお題の数は、枠を使った数を超えない。
  val createdWithinUsed = created <= used
}
