// -*- mode: Bluespec; -*-
// quint/setlist_predictions.qnt — セトリ予想の投票と取消 (移行前の routes/setlist_predictions.ts)。
//
// 1 公演ぶんだけを扱う。D1 の 1 文と 1 つの batch はそれぞれ原子的に動くが、
// 1 つの要求の中の文と文のあいだには、ほかの要求の文が割り込める。そこで要求を
// 「文を 1 つ実行するごとに 1 歩進む手続き」として書き、どの順に割り込んでも
// 下の不変条件が保たれるかを調べる。
//
// 実装の文との対応 (POST /shows/:showId/predictions):
//   post_read  … SELECT song_id FROM setlist_prediction_votes WHERE show_id = ? AND user_id = ?
//                 (投票済みなら SELECT vote_count して 200、VOTE_LIMIT 以上なら 409 で終わる)
//   post_batch … batch [ INSERT INTO setlist_prediction_votes ...,
//                        INSERT INTO setlist_predictions ... ON CONFLICT DO UPDATE SET vote_count = vote_count + 1 ]
//                 票の主キーが重なれば batch ごと巻き戻る (500)。
// DELETE /shows/:showId/predictions/:songId:
//   delete_read    … SELECT 1 FROM setlist_prediction_votes WHERE ... (無ければ not_voted で終わる)
//   delete_batch   … batch [ DELETE FROM setlist_prediction_votes WHERE ...,
//                            UPDATE setlist_predictions SET vote_count = MAX(0, vote_count - 1) ... RETURNING vote_count ]
//   delete_cleanup … 返った数が 0 以下なら DELETE FROM setlist_predictions WHERE ... AND vote_count <= 0
//
// 出演者予想 (POST /shows/:showId/songs/:songId/performers) も同じ形で、違いは
//   - 上限が 1 曲 8 人 (VOTE_LIMIT = 8。曲の代わりにアイドルを数える)
//   - 投票済みかを見る文と、票数を数える文が別 (SPLIT_READ = true)
// だけなので、定数を変えてこのモジュールで調べる。
//
// 認証・BAN・日次の枠 (rate_limits)・upsertUser は別の表しか触らないので、ここでは省く
// (日次の枠は rate_limit.qnt)。
//
// 直し方は 2 つの定数で切り替える (どちらも false が旧の実装)。
//   FIX_DECREMENT … 取り消しの batch の UPDATE に AND changes() > 0 を足し、票が実際に消えたときだけ
//                   減らす (お題の投票の取り消し routes/polls.ts と同じ形)。新しい実装はこれを入れた。
//   FIX_LIMIT     … 票の INSERT を INSERT ... SELECT ... WHERE (SELECT COUNT(*) ...) < VOTE_LIMIT にして、
//                   数えるのと入れるのを 1 文にする。D1 の読み取りが増えるので入れていない (比べるための案)。
module setlist_predictions {
  const USERS: Set[str]
  const SONGS: Set[str]
  /** 同時に動く要求の枠。1 つの枠は、要求を 1 つ終えると次の要求を始める。 */
  const REQS: Set[str]
  const VOTE_LIMIT: int
  const SPLIT_READ: bool
  const FIX_DECREMENT: bool
  const FIX_LIMIT: bool

  type Req = {
    stage: str,
    user: str,
    song: str,
    /** post_read で読んだ、この要求の利用者の票 (曲の集合)。 */
    mine: Set[str],
    /** delete_batch の RETURNING vote_count (行が無ければ 0)。 */
    newCount: int,
  }

  /** setlist_prediction_votes の行 (曲, 利用者)。 */
  var votes: Set[(str, str)]
  /** setlist_predictions の行。鍵が無いのは行が無いこと。 */
  var counts: str -> int
  var reqs: str -> Req
  /** 応答の status (最後に終えた要求のもの)。反例を読むため。 */
  var lastStatus: int

  val IDLE: Req = { stage: "idle", user: "", song: "", mine: Set(), newCount: 0 }

  pure def votersOf(vs: Set[(str, str)], s: str): Set[str] =
    vs.filter(v => v._1 == s).map(v => v._2)

  pure def songsOf(vs: Set[(str, str)], u: str): Set[str] =
    vs.filter(v => v._2 == u).map(v => v._1)

  pure def without(m: str -> int, k: str): str -> int =
    m.keys().exclude(Set(k)).mapBy(x => m.get(x))

  // ---- 不変条件 ----

  /** 集計の行の数は票の行の数と同じ。票があれば集計の行もある。 */
  val countMatchesVotes: bool = SONGS.forall(s => {
    val n = votersOf(votes, s).size()
    if (counts.keys().contains(s)) counts.get(s) == n else n == 0
  })

  /** 1 人が 1 公演に入れる票は VOTE_LIMIT まで。 */
  val voteLimit: bool = USERS.forall(u => songsOf(votes, u).size() <= VOTE_LIMIT)

  /** 要求がすべて終わっていれば、0 票の集計の行は残っていない。 */
  val noZeroRowAtRest: bool =
    REQS.forall(r => reqs.get(r).stage == "idle") implies counts.keys().forall(s => counts.get(s) > 0)

  val inv: bool = countMatchesVotes and voteLimit and noZeroRowAtRest

  // ---- 動き ----

  action init = all {
    votes' = Set(),
    counts' = Map(),
    reqs' = REQS.mapBy(_ => IDLE),
    lastStatus' = 0,
  }

  action finish(r: str, status: int): bool = all {
    reqs' = reqs.set(r, IDLE),
    lastStatus' = status,
  }

  action startPost(r: str, u: str, s: str): bool = all {
    reqs.get(r).stage == "idle",
    reqs' = reqs.set(r, { ...IDLE, stage: "post_read", user: u, song: s }),
    votes' = votes, counts' = counts, lastStatus' = lastStatus,
  }

  action startDelete(r: str, u: str, s: str): bool = all {
    reqs.get(r).stage == "idle",
    reqs' = reqs.set(r, { ...IDLE, stage: "delete_read", user: u, song: s }),
    votes' = votes, counts' = counts, lastStatus' = lastStatus,
  }

  // 投票済みか・何票使ったかを読む。SPLIT_READ のときは、投票済みかだけをここで見る。
  action postRead(r: str): bool = {
    val q = reqs.get(r)
    val mine = songsOf(votes, q.user)
    all {
      q.stage == "post_read",
      votes' = votes, counts' = counts,
      if (mine.contains(q.song)) finish(r, 200)
      else if (SPLIT_READ) all { reqs' = reqs.set(r, { ...q, stage: "post_count" }), lastStatus' = lastStatus }
      else if (not(FIX_LIMIT) and mine.size() >= VOTE_LIMIT) finish(r, 409)
      else all { reqs' = reqs.set(r, { ...q, stage: "post_batch", mine: mine }), lastStatus' = lastStatus },
    }
  }

  // SPLIT_READ のときだけ通る。SELECT COUNT(*) ... WHERE user_id = ? (出演者予想の 8 人の上限)。
  action postCount(r: str): bool = {
    val q = reqs.get(r)
    val mine = songsOf(votes, q.user)
    all {
      q.stage == "post_count",
      votes' = votes, counts' = counts,
      if (not(FIX_LIMIT) and mine.size() >= VOTE_LIMIT) finish(r, 422)
      else all { reqs' = reqs.set(r, { ...q, stage: "post_batch", mine: mine }), lastStatus' = lastStatus },
    }
  }

  action postBatch(r: str): bool = {
    val q = reqs.get(r)
    val mineNow = songsOf(votes, q.user)
    all {
      q.stage == "post_batch",
      if (votes.contains((q.song, q.user))) all {
        // 票の主キーが重なった。batch は 1 トランザクションなので両方とも入らない。
        votes' = votes, counts' = counts, finish(r, 500),
      } else if (FIX_LIMIT and mineNow.size() >= VOTE_LIMIT) all {
        // 直した案: 数えるのと入れるのが 1 文なので、上限を超えるなら 1 行も入らない。
        votes' = votes, counts' = counts, finish(r, 409),
      } else {
        val votes2 = votes.union(Set((q.song, q.user)))
        val n = if (counts.keys().contains(q.song)) counts.get(q.song) + 1 else 1
        all { votes' = votes2, counts' = counts.put(q.song, n), finish(r, 201) }
      },
    }
  }

  action deleteRead(r: str): bool = {
    val q = reqs.get(r)
    all {
      q.stage == "delete_read",
      votes' = votes, counts' = counts,
      if (votes.contains((q.song, q.user))) all { reqs' = reqs.set(r, { ...q, stage: "delete_batch" }), lastStatus' = lastStatus }
      else finish(r, 200),
    }
  }

  action deleteBatch(r: str): bool = {
    val q = reqs.get(r)
    val votes2 = votes.exclude(Set((q.song, q.user)))
    val hasRow = counts.keys().contains(q.song)
    val n =
      if (not(hasRow)) 0
      // 直した案: 票が消えなければ (changes() = 0) UPDATE は 1 行も動かさず、RETURNING も空 (0 として扱う)
      else if (FIX_DECREMENT and not(votes.contains((q.song, q.user)))) 0
      else if (counts.get(q.song) - 1 > 0) counts.get(q.song) - 1
      else 0
    val moved = hasRow and not(FIX_DECREMENT and not(votes.contains((q.song, q.user))))
    all {
      q.stage == "delete_batch",
      votes' = votes2,
      counts' = if (moved) counts.put(q.song, n) else counts,
      if (n <= 0) all { reqs' = reqs.set(r, { ...q, stage: "delete_cleanup", newCount: n }), lastStatus' = lastStatus }
      else finish(r, 200),
    }
  }

  action deleteCleanup(r: str): bool = {
    val q = reqs.get(r)
    all {
      q.stage == "delete_cleanup",
      votes' = votes,
      counts' = if (counts.keys().contains(q.song) and counts.get(q.song) <= 0) without(counts, q.song) else counts,
      finish(r, 200),
    }
  }

  action step = {
    nondet r = REQS.oneOf()
    nondet u = USERS.oneOf()
    nondet s = SONGS.oneOf()
    any {
      startPost(r, u, s),
      startDelete(r, u, s),
      postRead(r),
      postCount(r),
      postBatch(r),
      deleteRead(r),
      deleteBatch(r),
      deleteCleanup(r),
    }
  }
}

// ---- 調べる組み合わせ ----

/** 予想セトリ (1 公演 3 票)。旧・新・両方直した案。 */
module predictionsLegacy {
  import setlist_predictions(USERS = Set("u1", "u2"), SONGS = Set("s1", "s2", "s3", "s4"), REQS = Set("r1", "r2"),
    VOTE_LIMIT = 3, SPLIT_READ = false, FIX_DECREMENT = false, FIX_LIMIT = false).*
}
module predictionsNew {
  import setlist_predictions(USERS = Set("u1", "u2"), SONGS = Set("s1", "s2", "s3", "s4"), REQS = Set("r1", "r2"),
    VOTE_LIMIT = 3, SPLIT_READ = false, FIX_DECREMENT = true, FIX_LIMIT = false).*
}
module predictionsFixed {
  import setlist_predictions(USERS = Set("u1", "u2"), SONGS = Set("s1", "s2", "s3", "s4"), REQS = Set("r1", "r2"),
    VOTE_LIMIT = 3, SPLIT_READ = false, FIX_DECREMENT = true, FIX_LIMIT = true).*
}

/** 出演者予想 (1 曲 8 人。投票済みかと人数を別の文で読む)。曲をアイドルに読み替え、上限は 2 人に縮める。 */
module performersLegacy {
  import setlist_predictions(USERS = Set("u1", "u2"), SONGS = Set("i1", "i2", "i3"), REQS = Set("r1", "r2"),
    VOTE_LIMIT = 2, SPLIT_READ = true, FIX_DECREMENT = false, FIX_LIMIT = false).*
}
module performersNew {
  import setlist_predictions(USERS = Set("u1", "u2"), SONGS = Set("i1", "i2", "i3"), REQS = Set("r1", "r2"),
    VOTE_LIMIT = 2, SPLIT_READ = true, FIX_DECREMENT = true, FIX_LIMIT = false).*
}
module performersFixed {
  import setlist_predictions(USERS = Set("u1", "u2"), SONGS = Set("i1", "i2", "i3"), REQS = Set("r1", "r2"),
    VOTE_LIMIT = 2, SPLIT_READ = true, FIX_DECREMENT = true, FIX_LIMIT = true).*
}

// ---- Apalache (quint verify) で全部の順を調べる小さい組み合わせ ----
// 上限を 1 票にして、上限の競合が短い手順で出るようにする。

module predictionsSmallLegacy {
  import setlist_predictions(USERS = Set("u1", "u2"), SONGS = Set("s1", "s2"), REQS = Set("r1", "r2"),
    VOTE_LIMIT = 1, SPLIT_READ = false, FIX_DECREMENT = false, FIX_LIMIT = false).*
}
module predictionsSmallNew {
  import setlist_predictions(USERS = Set("u1", "u2"), SONGS = Set("s1", "s2"), REQS = Set("r1", "r2"),
    VOTE_LIMIT = 1, SPLIT_READ = false, FIX_DECREMENT = true, FIX_LIMIT = false).*
}
