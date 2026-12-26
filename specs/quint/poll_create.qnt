// お題を作るページ (web/src/lib/poll-create.ts) の入力の動きと、サーバの検証
// (imas-live-api/src/routes/polls.ts の POST /polls、validation.ts の validateScopeIdsAgainstTable) を写したもの。
//
// 確かめること: 島が「送れる」とした下書き (blocker が null) は、サーバの検証をすべて通る
// (= 利用者が押せる送信が 400 で弾かれない)。
//
// 写し方:
//   - 種類・カテゴリ・ブランドは、`/poll-pick/create.json` (コアの表) と同じ組を小さくしたもの。
//   - 指定候補はピッカー (poll-pick.ts) が、いま選んでいる種類の索引から選んだ id だけを足す。
//     ペアの id はコアの poll_pair_key で並びをそろえたもの、披露は show|song。
//   - タイトルは入力のたびにコアの clamp_input で上限に切られるので、長すぎる状態は作れない。
//     状態は「空」「空白だけ」「中身あり」の 3 つ (input_is_acceptable はサーバと同じ trim)。
module poll_create {
  pure val TARGETS = Set("song", "idol", "pair", "performance")
  pure def idolLike(t: str): bool = Set("idol", "unit", "pair").contains(t)
  // コアの poll_category_options の組 (小さくしたもの)。
  pure def categories(t: str): Set[str] = if (idolLike(t)) Set("looks", "idol_other") else Set("favorite", "song_other")
  // サーバの pollCategoriesFor (値の組はコアと同じ表)。
  pure def serverCategories(t: str): Set[str] = if (idolLike(t)) Set("looks", "idol_other") else Set("favorite", "song_other")

  // 作る画面に並ぶブランド (コアの poll_scope_brand_selectable で「その他」を除いたもの)。
  pure val FORM_BRANDS = Set("ml", "sc", "cg")
  // サーバの brands 表 (migration 0019 で残した行)。作る画面と同じ id がそろっている前提。
  pure val SERVER_BRANDS = Set("ml", "sc", "cg", "other")

  // ピッカーが出す候補 id (種類ごと)。
  pure def pool(t: str): Set[str] =
    if (t == "pair") Set("i1|i2", "i1|i3", "i2|i3")
    else if (t == "performance") Set("sh1|s1", "sh2|s1", "sh1|s2")
    else if (t == "idol") Set("i1", "i2", "i3")
    else Set("s1", "s2", "s3")
  // 指定候補の上限 (サーバの maxLen 500 を小さくしたもの。島は manualMax を create.json から読む)。
  pure val MANUAL_MAX = 3

  // サーバの checkEntityShape。
  pure def shapeOk(t: str, id: str): bool =
    if (t == "pair") Set("i1|i2", "i1|i3", "i2|i3").contains(id)          // a < b で並んだ 2 人
    else if (t == "performance") Set("sh1|s1", "sh2|s1", "sh1|s2").contains(id)
    else true

  type Title = Empty | Blank | Filled
  type Draft = {
    target: str,
    category: str,      // "" = 未選択
    title: Title,
    scope: str,         // all / brand / manual
    brands: Set[str],
    manual: List[str],  // 選んだ順
  }

  var d: Draft
  var exhausted: bool

  action init = all {
    d' = { target: "song", category: "", title: Empty, scope: "all", brands: Set(), manual: [] },
    exhausted' = false,
  }

  pure def has(l: List[str], x: str): bool = l.indices().exists(i => l[i] == x)

  // ---- 島の操作 (poll-create.ts の Creator.wire) ----

  // 種類を替える: switchTarget (指定候補は捨て、カテゴリは新しい組に無ければ外す)。
  action setTarget = nondet t = TARGETS.oneOf() all {
    d' = { ...d, target: t, category: if (categories(t).contains(d.category)) d.category else "", manual: [] },
    exhausted' = exhausted,
  }
  // カテゴリの選択肢は、いまの種類の組だけが並ぶ (renderCategories)。
  action setCategory = nondet c = categories(d.target).oneOf() all { d' = { ...d, category: c }, exhausted' = exhausted }
  action setTitle = nondet t = Set(Empty, Blank, Filled).oneOf() all { d' = { ...d, title: t }, exhausted' = exhausted }
  action setScope = nondet s = Set("all", "brand", "manual").oneOf() all { d' = { ...d, scope: s }, exhausted' = exhausted }
  // ブランドの札は scope = brand のときだけ出る (renderScope)。
  action toggleBrand = all {
    d.scope == "brand",
    nondet b = FORM_BRANDS.oneOf()
    all {
      d' = { ...d, brands: if (d.brands.contains(b)) d.brands.exclude(Set(b)) else d.brands.union(Set(b)) },
      exhausted' = exhausted,
    },
  }
  // ピッカーは scope = manual のときだけ、いまの種類で組まれる。追加済み・上限では押せない (PickHost.has / remaining)。
  action addManual = all {
    d.scope == "manual",
    d.manual.length() < MANUAL_MAX,
    nondet id = pool(d.target).oneOf()
    all {
      not(has(d.manual, id)),
      d' = { ...d, manual: d.manual.append(id) },
      exhausted' = exhausted,
    },
  }
  action removeManual = all {
    d.manual.length() > 0,
    nondet i = d.manual.indices().oneOf()
    all {
      // 「外す」はその id の行を消す (候補の id は重ならないので 1 行だけ)。
      d' = { ...d, manual: d.manual.select(x => x != d.manual[i]) },
      exhausted' = exhausted,
    },
  }
  // 作成枠を使い切る (別の端末で作った、など)。
  action useUpQuota = all { d' = d, exhausted' = true }

  action step = any { setTarget, setCategory, setTitle, setScope, toggleBrand, addManual, removeManual, useUpQuota }

  // ---- 島の blocker と、サーバの検証 ----

  def clientAllows(x: Draft, ex: bool): bool = and {
    not(ex),
    x.title == Filled,
    x.category != "",
    x.scope != "brand" or x.brands.size() > 0,
    x.scope != "manual" or x.manual.length() >= 2,
  }

  // requestBody(d) を受けたサーバ。scope_brand_ids / scope_entity_ids は scope のときだけ送られる。
  def serverAccepts(x: Draft): bool = and {
    x.title == Filled,                                                 // title.trim() が空でない (上限は clamp 済み)
    x.category == "" or serverCategories(x.target).contains(x.category),
    x.scope != "brand" or and {
      x.brands.size() >= 1, x.brands.size() <= 16,
      x.brands.forall(b => SERVER_BRANDS.contains(b)),
    },
    x.scope != "manual" or and {
      x.manual.length() >= 2, x.manual.length() <= MANUAL_MAX,
      x.manual.indices().forall(i => x.manual.indices().forall(j => i == j or x.manual[i] != x.manual[j])),
      x.manual.indices().forall(i => shapeOk(x.target, x.manual[i])),
    },
  }

  // 島が送れるとした下書きは、サーバが受ける。
  val submittableIsAccepted = clientAllows(d, exhausted) implies serverAccepts(d)
  // 指定候補はいつもいまの種類のもの (種類を替えたら捨てているか)。
  val manualMatchesTarget = d.manual.indices().forall(i => pool(d.target).contains(d.manual[i]))
  // カテゴリはいつもいまの種類の組のもの (種類を替えたときに外しているか)。
  val categoryMatchesTarget = d.category == "" or categories(d.target).contains(d.category)
}
