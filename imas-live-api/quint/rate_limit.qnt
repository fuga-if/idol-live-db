// -*- mode: Bluespec; -*-
// quint/rate_limit.qnt — 利用回数の枠 (移行前の rate_limit.ts)。
//
// 枠は 2 種類あり、数え方が違う。
//
// 1. 利用者ごとの日次の枠 (checkRateLimit)
//      INSERT INTO rate_limits ... ON CONFLICT DO UPDATE SET count = count + 1 RETURNING count
//    を 1 文で実行し、返った数が上限以下なら通す。数えるのと判定が 1 文なので、
//    同時に来ても、通る要求は上限の数までのはず (userGranted <= USER_LIMIT)。
//
// 2. IP ごとの分の枠 (dryCheckIpRateLimit → 処理 → commitIpRateLimit)
//      dry   … SELECT count FROM api_rate_limits WHERE ip = ? AND minute_bucket = ?  (上限未満なら通す)
//      work  … ルートの処理 (失敗したら commit しない)
//      commit… INSERT ... ON CONFLICT DO UPDATE SET count = count + 1
//    読むのと足すのが別の文なので、同時に来た要求は同じ数を読んで両方とも通りうる。
//    ここでは「通った要求の数が上限を超えるか」(ipGranted <= IP_LIMIT) を調べる。
//
// 時刻 (日付・分のバケット) は 1 つに固定する。バケットが変わると数は 0 から数え直すだけなので、
// 1 つのバケットの中で上の性質が成り立つかを見れば足りる。
module rate_limit {
  const REQS: Set[str]
  const USER_LIMIT: int
  const IP_LIMIT: int

  type Req = { stage: str }

  /** rate_limits.count (1 人・1 日・1 用途)。 */
  var userCount: int
  /** 日次の枠で通した要求の数。 */
  var userGranted: int
  /** api_rate_limits.count (1 つの IP・1 分)。 */
  var ipCount: int
  /** 分の枠の dry で通した要求の数 (処理まで進んだ数)。 */
  var ipGranted: int
  var reqs: str -> Req

  val userLimitHolds: bool = userGranted <= USER_LIMIT
  val ipLimitHolds: bool = ipGranted <= IP_LIMIT
  /** 要求がすべて終わっていれば、数えた数は通した数以上 (処理が失敗した分は数えない)。 */
  val ipCountAtRest: bool =
    REQS.forall(r => reqs.get(r).stage == "idle") implies ipCount <= ipGranted

  action init = all {
    userCount' = 0, userGranted' = 0, ipCount' = 0, ipGranted' = 0,
    reqs' = REQS.mapBy(_ => { stage: "idle" }),
  }

  action unchangedIp = all { ipCount' = ipCount, ipGranted' = ipGranted }
  action unchangedUser = all { userCount' = userCount, userGranted' = userGranted }

  // ---- 日次の枠: 1 文で数えて判定する ----
  action userCheck(r: str): bool = all {
    reqs.get(r).stage == "idle",
    userCount' = userCount + 1,
    userGranted' = if (userCount + 1 <= USER_LIMIT) userGranted + 1 else userGranted,
    reqs' = reqs, unchangedIp,
  }

  // ---- 分の枠: 読む → 処理 → 足す ----
  action ipDry(r: str): bool = all {
    reqs.get(r).stage == "idle",
    if (ipCount < IP_LIMIT) all { reqs' = reqs.set(r, { stage: "work" }), ipGranted' = ipGranted + 1 }
    else all { reqs' = reqs, ipGranted' = ipGranted },
    ipCount' = ipCount, unchangedUser,
  }

  action ipWorkOk(r: str): bool = all {
    reqs.get(r).stage == "work",
    reqs' = reqs.set(r, { stage: "commit" }),
    unchangedIp, unchangedUser,
  }

  /** ルートの処理が失敗した (400 など)。commit しない。 */
  action ipWorkFail(r: str): bool = all {
    reqs.get(r).stage == "work",
    reqs' = reqs.set(r, { stage: "idle" }),
    unchangedIp, unchangedUser,
  }

  action ipCommit(r: str): bool = all {
    reqs.get(r).stage == "commit",
    ipCount' = ipCount + 1,
    reqs' = reqs.set(r, { stage: "idle" }),
    ipGranted' = ipGranted, unchangedUser,
  }

  action step = {
    nondet r = REQS.oneOf()
    any { userCheck(r), ipDry(r), ipWorkOk(r), ipWorkFail(r), ipCommit(r) }
  }
}

module rateLimitLegacy {
  import rate_limit(REQS = Set("r1", "r2", "r3"), USER_LIMIT = 2, IP_LIMIT = 2).*
}
