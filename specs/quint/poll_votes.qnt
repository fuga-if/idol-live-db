// お題の投票と取り消し (imas-live-api/src/routes/polls.ts の POST /polls/:id/votes と
// DELETE /polls/:id/votes/:entityId) を、D1 への問い合わせ 1 本 = 1 段の粒度で写したもの。
//
// Worker は 1 本の要求の途中で await するたびにほかの要求に譲るので、問い合わせのあいだに
// 別の要求の問い合わせが挟まる。`env.DB.batch([...])` は 1 トランザクションなので 1 段にまとめる。
//
// 押し手 (タブ) は Web のお題のページの島 (web/src/lib/poll-vote.ts の PollState) と同じ条件でしか押さない:
//   - 1 つのタブは応答が返るまで次を押さない (busy)
//   - 入れていない候補の「投票」は、残りの票 (limit - used) が 0 より大きいときだけ
//   - used と mine は直前の応答 (my_vote_count) か、ページを開き直したときのサーバの値
// 同じ人がタブを 2 つ (またはアプリと Web) で開いている場合を TABS に入れてある。
//
// お題は 1 件、締切前、candidate_scope = all とする (締切・候補の範囲の検査は先に返るだけで、競合に関わらない)。
module poll_votes {
  pure val LIMIT = 3
  pure val ENTITIES = Set("e1", "e2", "e3", "e4")
  // タブ → 利用者。A と B は同じ人 (u1) の 2 つのタブ、C は別の人。
  pure val TAB_USER = Map("A" -> "u1", "B" -> "u1", "C" -> "u2")
  pure val TABS = TAB_USER.keys()
  pure val USERS = Set("u1", "u2")

  type Kind = Vote | Unvote
  // 要求ごとの局所変数。stage は次に打つ問い合わせ。
  type Req = { tab: str, kind: Kind, entity: str, stage: int, myCount: int, newCount: int }
  type Tab = { mine: Set[str], used: int, busy: bool }

  // poll_votes の行 (利用者, 候補)
  var votes: Set[(str, str)]
  // poll_entries の行 (候補 → vote_count)。行が無い候補は持たない。
  var entries: str -> int
  // 飛んでいる要求
  var reqs: int -> Req
  var nextId: int
  var tabs: str -> Tab

  pure def getOr(m: str -> int, k: str, d: int): int = if (m.keys().contains(k)) m.get(k) else d
  pure def without(m: str -> int, k: str): str -> int = m.keys().exclude(Set(k)).mapBy(x => m.get(x))
  pure def dropReq(m: int -> Req, k: int): int -> Req = m.keys().exclude(Set(k)).mapBy(x => m.get(x))

  def countOf(u: str): int = votes.filter(v => v._1 == u).size()
  def votersOf(e: str): int = votes.filter(v => v._2 == e).size()

  action init = all {
    votes' = Set(),
    entries' = Map(),
    reqs' = Map(),
    nextId' = 0,
    tabs' = TABS.mapBy(_ => { mine: Set(), used: 0, busy: false }),
  }

  // ---- タブ: 押す (poll-vote.ts の buttonState と toggle と同じ条件) ----

  action press(t: str, e: str): bool = {
    val tab = tabs.get(t)
    val voted = tab.mine.contains(e)
    all {
      not(tab.busy),
      voted or tab.used < LIMIT,
      reqs' = reqs.put(nextId, { tab: t, kind: if (voted) Unvote else Vote, entity: e, stage: 0, myCount: 0, newCount: 0 }),
      nextId' = nextId + 1,
      tabs' = tabs.set(t, { ...tab, busy: true }),
      votes' = votes,
      entries' = entries,
    }
  }

  // ページを開き直す (自分の票をサーバから読み直す)。
  action reload(t: str): bool = {
    val u = TAB_USER.get(t)
    all {
      not(tabs.get(t).busy),
      tabs' = tabs.set(t, { mine: votes.filter(v => v._1 == u).map(v => v._2), used: countOf(u), busy: false }),
      votes' = votes,
      entries' = entries,
      reqs' = reqs,
      nextId' = nextId,
    }
  }

  // 応答を受けたタブ (poll-vote.ts: mine を足し引きし、used = my_vote_count)。ok = false は 409 などの失敗。
  pure def answered(tab: Tab, kind: Kind, e: str, ok: bool, my: int): Tab =
    if (not(ok)) { ...tab, busy: false }
    else if (kind == Vote) { mine: tab.mine.union(Set(e)), used: my, busy: false }
    else { mine: tab.mine.exclude(Set(e)), used: my, busy: false }

  // ---- サーバ: 要求を 1 段進める ----

  action finish(id: int, r: Req, ok: bool, my: int, votes2: Set[(str, str)], entries2: str -> int): bool = all {
    reqs' = dropReq(reqs, id),
    tabs' = tabs.set(r.tab, answered(tabs.get(r.tab), r.kind, r.entity, ok, my)),
    votes' = votes2,
    entries' = entries2,
    nextId' = nextId,
  }

  action proceed(id: int, r: Req): bool = all {
    reqs' = reqs.set(id, r),
    tabs' = tabs,
    votes' = votes,
    entries' = entries,
    nextId' = nextId,
  }

  action advance(id: int): bool = {
    val r = reqs.get(id)
    val u = TAB_USER.get(r.tab)
    val e = r.entity
    if (r.kind == Vote) {
      if (r.stage == 0) {
        // SELECT COUNT(*) FROM poll_votes WHERE poll_id = ? AND user_id = ?  → 3 以上なら 409 "vote limit"
        val c = countOf(u)
        if (c >= LIMIT) finish(id, r, false, 0, votes, entries) else proceed(id, { ...r, stage: 1, myCount: c })
      } else if (r.stage == 1) {
        // SELECT 1 FROM poll_votes WHERE ... (二重投票なら 200 で my_vote_count = 読んだ数)
        if (votes.contains((u, e))) finish(id, r, true, r.myCount, votes, entries) else proceed(id, { ...r, stage: 2 })
      } else {
        // batch: INSERT OR IGNORE INTO poll_votes; poll_entries は changes() > 0 のときだけ +1
        if (votes.contains((u, e)))
          finish(id, r, true, r.myCount + 1, votes, entries)
        else
          finish(id, r, true, r.myCount + 1, votes.union(Set((u, e))), entries.put(e, getOr(entries, e, 0) + 1))
      }
    } else {
      if (r.stage == 0) {
        // SELECT ... (SELECT 1 FROM poll_votes ...) AS voted  → 入れていなければ 200 (my_vote_count は数え直し)
        if (not(votes.contains((u, e)))) finish(id, r, true, countOf(u), votes, entries) else proceed(id, { ...r, stage: 1 })
      } else if (r.stage == 1) {
        // SELECT vote_count FROM poll_entries → newCount = (vote_count ?? 1) - 1
        proceed(id, { ...r, stage: 2, newCount: getOr(entries, e, 1) - 1 })
      } else {
        // batch: DELETE FROM poll_votes; 集計は changes() > 0 のときだけ
        //   newCount <= 0: DELETE FROM poll_entries WHERE ... AND vote_count <= 1
        //   それ以外     : UPDATE poll_entries SET vote_count = MAX(0, vote_count - 1)
        //   SELECT COUNT(*) (my_vote_count)
        val deleted = votes.contains((u, e))
        val votes2 = votes.exclude(Set((u, e)))
        val entries2 =
          if (not(deleted) or not(entries.keys().contains(e))) entries
          else if (r.newCount <= 0) (if (entries.get(e) <= 1) without(entries, e) else entries)
          else entries.set(e, if (entries.get(e) - 1 > 0) entries.get(e) - 1 else 0)
        finish(id, r, true, votes2.filter(v => v._1 == u).size(), votes2, entries2)
      }
    }
  }

  // ---- 直した形 (routes/polls.ts、2026-12-19): 上限と集計を batch (1 トランザクション) の中で決める ----
  //   投票: 先に数えて 409 を返す早道は残し、batch の INSERT にも
  //         「WHERE (SELECT COUNT(*) FROM poll_votes WHERE poll_id = ? AND user_id = ?) < 3」を付ける。
  //         集計の +1 は今までどおり changes() > 0 のときだけ。my_vote_count は batch の中で数える。
  //   取消: 事前に集計を読まない。batch で票を消し、changes() > 0 かつ 2 票以上なら集計を -1、
  //         その候補の票がもう無ければ集計の行を消す (最後の票で 2 回書かない)。
  action advanceFixed(id: int): bool = {
    val r = reqs.get(id)
    val u = TAB_USER.get(r.tab)
    val e = r.entity
    if (r.kind == Vote) {
      if (r.stage == 0) {
        val c = countOf(u)
        if (c >= LIMIT) finish(id, r, false, 0, votes, entries) else proceed(id, { ...r, stage: 1, myCount: c })
      } else if (r.stage == 1) {
        if (votes.contains((u, e))) finish(id, r, true, r.myCount, votes, entries) else proceed(id, { ...r, stage: 2 })
      } else {
        val now = countOf(u)
        if (votes.contains((u, e))) finish(id, r, true, now, votes, entries)
        else if (now >= LIMIT) finish(id, r, false, 0, votes, entries)       // 409 vote limit
        else finish(id, r, true, now + 1, votes.union(Set((u, e))), entries.put(e, getOr(entries, e, 0) + 1))
      }
    } else {
      if (r.stage == 0) {
        if (not(votes.contains((u, e)))) finish(id, r, true, countOf(u), votes, entries) else proceed(id, { ...r, stage: 2 })
      } else {
        // batch: DELETE 票
        //   → changes() > 0 かつ vote_count > 1 なら vote_count - 1
        //   → その候補の票がもう無ければ (NOT EXISTS) 集計の行を消す
        val deleted = votes.contains((u, e))
        val votes2 = votes.exclude(Set((u, e)))
        val dec = if (deleted and entries.keys().contains(e) and entries.get(e) > 1) entries.set(e, entries.get(e) - 1) else entries
        val entries2 = if (dec.keys().contains(e) and votes2.filter(v => v._2 == e).size() == 0) without(dec, e) else dec
        finish(id, r, true, votes2.filter(v => v._1 == u).size(), votes2, entries2)
      }
    }
  }

  action stepFixed = any {
    nondet t = TABS.oneOf()
    nondet e = ENTITIES.oneOf()
    all { nextId < MAX_REQS, press(t, e) },
    nondet t = TABS.oneOf()
    reload(t),
    all {
      reqs.keys().size() > 0,
      nondet id = reqs.keys().oneOf()
      advanceFixed(id),
    },
  }

  // 要求の数を絞る (状態が無限に増えないように)。
  pure val MAX_REQS = 8

  action step = any {
    nondet t = TABS.oneOf()
    nondet e = ENTITIES.oneOf()
    all { nextId < MAX_REQS, press(t, e) },
    nondet t = TABS.oneOf()
    reload(t),
    all {
      reqs.keys().size() > 0,
      nondet id = reqs.keys().oneOf()
      advance(id),
    },
  }

  // 同じ人はタブ 1 つだけ (A と C)。島の busy が 1 タブの中の連打を防いでいるかを見る。
  action stepOneTab = any {
    nondet t = Set("A", "C").oneOf()
    nondet e = ENTITIES.oneOf()
    all { nextId < MAX_REQS, press(t, e) },
    nondet t = Set("A", "C").oneOf()
    reload(t),
    all {
      reqs.keys().size() > 0,
      nondet id = reqs.keys().oneOf()
      advance(id),
    },
  }

  // ---- 確かめること ----

  // 1 人 1 お題 3 票まで (rate_limit.ts の VOTE_LIMIT、コアの VOTE_LIMIT_PER_TARGET)。
  val voteLimit = USERS.forall(u => countOf(u) <= LIMIT)
  // poll_entries.vote_count は poll_votes の行数と同じ (一覧・順位・属性別の結果の元)。
  val tallyMatches = ENTITIES.forall(e => getOr(entries, e, 0) == votersOf(e))
  // 票の無い候補の行は残らない (残ると「0 票の候補」が一覧に出る)。
  val noEmptyRows = entries.keys().forall(e => entries.get(e) > 0)
  // タブの残り票の表示が負にならない (meLine は max(0, …) で丸めるが、used 自体の上限)。
  val tabUsedWithinLimit = TABS.forall(t => tabs.get(t).used <= LIMIT)
  val allProperties = voteLimit and tallyMatches and noEmptyRows and tabUsedWithinLimit

  // ---- 違反の最短の手順 (quint test で決まった順に打つ) ----
  // advance(id) を順に打つ。要求の id は押した順に 0, 1, 2, …

  // 1. 別の人の投票と取り消しが重なると、集計が実際の票より多いまま残る。
  //    u1 が e1 に 1 票 → u1 の取り消しが集計を 1 と読む (newCount = 0) → u2 の投票が集計を 2 にする
  //    → u1 の取り消しは「vote_count <= 1 の行を消す」なので何も消えず、集計 2・実際の票 1。
  run tallyDriftsTest =
    init
      .then(press("A", "e1")).then(advance(0)).then(advance(0)).then(advance(0))
      .then(press("A", "e1"))            // 取り消し (id 1)
      .then(advance(1)).then(advance(1))  // 票がある・集計を 1 と読む
      .then(press("C", "e1"))            // u2 の投票 (id 2)
      .then(advance(2)).then(advance(2)).then(advance(2))
      .then(advance(1))                   // u1 の取り消しの batch
      .then(all {
        assert(votersOf("e1") == 1),
        assert(entries.get("e1") == 2),
        assert(not(tallyMatches)),
        votes' = votes, entries' = entries, reqs' = reqs, nextId' = nextId, tabs' = tabs,
      })

  // 2. 別の人の取り消しが 2 つ重なると、0 票の候補の行が残る。
  run emptyRowRemainsTest =
    init
      .then(press("A", "e1")).then(advance(0)).then(advance(0)).then(advance(0))
      .then(press("C", "e1")).then(advance(1)).then(advance(1)).then(advance(1))
      .then(press("A", "e1")).then(press("C", "e1"))     // 2 人とも取り消す (id 2, 3)
      .then(advance(2)).then(advance(3)).then(advance(2)).then(advance(3)) // どちらも集計を 2 と読む (newCount = 1)
      .then(advance(2)).then(advance(3))                 // どちらも UPDATE で -1
      .then(all {
        assert(votes.size() == 0),
        assert(entries.get("e1") == 0),
        assert(not(noEmptyRows)),
        votes' = votes, entries' = entries, reqs' = reqs, nextId' = nextId, tabs' = tabs,
      })

  // 3. 同じ人が 2 つのタブで、残り 1 票のときに別々の候補を同時に押すと 4 票入る。
  run overLimitWithTwoTabsTest =
    init
      .then(press("A", "e1")).then(advance(0)).then(advance(0)).then(advance(0))
      .then(press("A", "e2")).then(advance(1)).then(advance(1)).then(advance(1))
      .then(reload("B"))                                  // B も「あと 1 票」
      .then(press("A", "e3")).then(press("B", "e4"))      // id 2, 3
      .then(advance(2)).then(advance(3))                  // どちらも自分の票を 2 と読む
      .then(advance(2)).then(advance(3)).then(advance(2)).then(advance(3))
      .then(all {
        assert(countOf("u1") == 4),
        assert(not(voteLimit)),
        votes' = votes, entries' = entries, reqs' = reqs, nextId' = nextId, tabs' = tabs,
      })
}
