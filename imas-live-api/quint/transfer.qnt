// -*- mode: Bluespec; -*-
// quint/transfer.qnt — 引き継ぎコード (移行前の routes/transfer.ts)。
//
// POST /transfer
//   コードを乱数で作って INSERT INTO transfer_codes (code, ...) する。主キーが重なれば
//   作り直し、5 回とも重なったら 500。ここではコードの種類を少なくして、重なりが起きるようにする。
//   作り直しは INSERT が失敗するだけで何も書かないので、1 歩にまとめる:
//     createOk   … 空いているコードを引けた (201)
//     createFail … 5 回とも埋まったコードを引いた (500)。埋まったコードが 1 つでもあれば起こりうる
// GET /transfer/:code
//   DELETE FROM transfer_codes WHERE code = ? RETURNING payload, created_at, expires_at
//   を 1 文で実行し、行が返って期限内なら 200 で payload を返す (期限切れでも行は消える)。
//
// 調べること:
//   - 1 つの発行で預けた payload は、多くても 1 回しか渡らない (ワンタイム)
//   - 渡る payload は、そのコードで預けたもの (ほかの人の payload が渡らない)
//   - 期限を過ぎたものは渡らない
//   - 201 を返したコードは、GET で取り出されるまで表に残る (別の発行で上書きされない)
//
// payload は「何番目の POST で預けたか」の番号で表す。時刻は 1 ずつ進む整数の時計で表す。
module transfer {
  const CODES: Set[str]
  const TTL: int
  const MAX_ISSUES: int
  /**
   * true は旧の実装 (DELETE ... RETURNING の 1 文)。false は、コメントにある直す前の形
   * (SELECT してから DELETE する 2 文) で、モデルが破れを見つけられるかを確かめるために使う。
   */
  const ATOMIC_FETCH: bool
  /** 同時に動く GET の枠 (ATOMIC_FETCH = false のときだけ使う)。 */
  const GETS: Set[str]

  type Row = { payload: int, expiresAt: int }

  /** transfer_codes。 */
  var rows: str -> Row
  var clock: int
  /** これまでの POST の数 (次の payload の番号)。 */
  var issued: int
  /** 201 を返したコードと payload と期限。 */
  var handedOut: Set[(str, int, int)]
  /** GET で表から消えた payload (200 でも期限切れの 404 でも)。 */
  var consumed: Set[int]
  /** GET が 200 で返した回数 (payload ごと)。 */
  var deliveries: int -> int
  /** GET が 200 で返した (コード, payload, そのときの時刻)。 */
  var delivered: Set[(str, int, int)]
  /** ATOMIC_FETCH = false のとき、SELECT を終えて DELETE を待つ GET (要求, コード, 読んだ行)。 */
  var reading: Set[(str, str, Row)]

  pure def without(m: str -> Row, k: str): str -> Row =
    m.keys().exclude(Set(k)).mapBy(x => m.get(x))

  // ---- 不変条件 ----

  val atMostOnce: bool = deliveries.keys().forall(p => deliveries.get(p) <= 1)

  val rightPayload: bool =
    delivered.forall(d => handedOut.exists(h => h._1 == d._1 and h._2 == d._2))

  /** 期限は expires_at の時刻ちょうどまで (旧の実装は expires_at < now で切れる)。 */
  val notExpired: bool =
    delivered.forall(d => handedOut.exists(h => h._2 == d._2 and d._3 <= h._3))

  val handedOutKept: bool =
    handedOut.forall(h =>
      consumed.contains(h._2) or (rows.keys().contains(h._1) and rows.get(h._1).payload == h._2))

  val inv: bool = atMostOnce and rightPayload and notExpired and handedOutKept

  // ---- 動き ----

  action init = all {
    rows' = Map(), clock' = 0, issued' = 0, handedOut' = Set(), consumed' = Set(),
    deliveries' = Map(), delivered' = Set(), reading' = Set(),
  }

  action tick = all {
    clock' = clock + 1,
    rows' = rows, issued' = issued, handedOut' = handedOut, consumed' = consumed,
    deliveries' = deliveries, delivered' = delivered, reading' = reading,
  }

  action createOk = {
    nondet c = CODES.oneOf()
    all {
      issued < MAX_ISSUES,
      not(rows.keys().contains(c)),
      rows' = rows.put(c, { payload: issued, expiresAt: clock + TTL }),
      handedOut' = handedOut.union(Set((c, issued, clock + TTL))),
      issued' = issued + 1,
      clock' = clock, consumed' = consumed, deliveries' = deliveries, delivered' = delivered,
      reading' = reading,
    }
  }

  action createFail = all {
    issued < MAX_ISSUES,
    rows.keys().size() > 0,
    issued' = issued + 1,
    rows' = rows, handedOut' = handedOut,
    clock' = clock, consumed' = consumed, deliveries' = deliveries, delivered' = delivered,
    reading' = reading,
  }

  pure def deliver(d: int -> int, p: int): int -> int =
    d.put(p, if (d.keys().contains(p)) d.get(p) + 1 else 1)

  action fetch = {
    nondet c = CODES.oneOf()
    all {
      ATOMIC_FETCH,
      rows.keys().contains(c),
      val row = rows.get(c)
      val ok = not(row.expiresAt < clock)
      all {
        rows' = without(rows, c),
        consumed' = consumed.union(Set(row.payload)),
        deliveries' = if (ok) deliver(deliveries, row.payload) else deliveries,
        delivered' = if (ok) delivered.union(Set((c, row.payload, clock))) else delivered,
      },
      clock' = clock, issued' = issued, handedOut' = handedOut, reading' = reading,
    }
  }

  // ATOMIC_FETCH = false: SELECT payload ... WHERE code = ? (読むだけ)
  action fetchSelect = {
    nondet c = CODES.oneOf()
    nondet r = GETS.oneOf()
    all {
      not(ATOMIC_FETCH),
      rows.keys().contains(c),
      reading.forall(g => g._1 != r),
      reading' = reading.union(Set((r, c, rows.get(c)))),
      rows' = rows, consumed' = consumed, deliveries' = deliveries, delivered' = delivered,
      clock' = clock, issued' = issued, handedOut' = handedOut,
    }
  }

  // ATOMIC_FETCH = false: DELETE ... WHERE code = ? のあと、読んだ行を返す
  action fetchDelete = {
    nondet g = reading.oneOf()
    val c = g._2
    val row = g._3
    val ok = not(row.expiresAt < clock)
    all {
      reading.contains(g),
      reading' = reading.exclude(Set(g)),
      rows' = without(rows, c),
      consumed' = consumed.union(Set(row.payload)),
      deliveries' = if (ok) deliver(deliveries, row.payload) else deliveries,
      delivered' = if (ok) delivered.union(Set((c, row.payload, clock))) else delivered,
      clock' = clock, issued' = issued, handedOut' = handedOut,
    }
  }

  /** 表に無いコードの GET (404)。何も変わらない。 */
  action fetchMissing = {
    nondet c = CODES.oneOf()
    all {
      not(rows.keys().contains(c)),
      rows' = rows, consumed' = consumed, deliveries' = deliveries, delivered' = delivered,
      clock' = clock, issued' = issued, handedOut' = handedOut, reading' = reading,
    }
  }

  action step = any { createOk, createFail, fetch, fetchSelect, fetchDelete, fetchMissing, tick }
}

module transferLegacy {
  import transfer(CODES = Set("A", "B"), TTL = 2, MAX_ISSUES = 4, ATOMIC_FETCH = true, GETS = Set("g1")).*
}

/** 確かめ用: SELECT → DELETE の 2 文にした場合 (ワンタイムが破れるはず)。 */
module transferSelectThenDelete {
  import transfer(CODES = Set("A", "B"), TTL = 2, MAX_ISSUES = 4, ATOMIC_FETCH = false, GETS = Set("g1", "g2")).*
}
