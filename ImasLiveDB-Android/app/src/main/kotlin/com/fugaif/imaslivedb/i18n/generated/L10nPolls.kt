// 生成物: i18n/catalog/polls.json → python3 tools/i18n/i18n.py generate。手で直さない。
package com.fugaif.imaslivedb.i18n.generated

import com.fugaif.imaslivedb.R
import com.fugaif.imaslivedb.i18n.DisplayText

/** i18n/catalog/polls.json の文言。L10n.Polls から引く (iOS の L10n.Polls と同じ名前)。 */
object L10nPolls {
    /** カテゴリ — みんなの投票 */
    val category: DisplayText get() = DisplayText.Res(R.string.polls_category)
    /** 消せませんでした。時間をおいてもう一度試してください — みんなの投票 */
    val commentDeleteFailed: DisplayText get() = DisplayText.Res(R.string.polls_comment_delete_failed)
    /** ♥ を付けられませんでした。時間をおいてもう一度試してください — みんなの投票 */
    val commentLikeFailed: DisplayText get() = DisplayText.Res(R.string.polls_comment_like_failed)
    /** 通信できませんでした。電波のよい所でもう一度送ってください — みんなの投票 */
    val commentOffline: DisplayText get() = DisplayText.Res(R.string.polls_comment_offline)
    /** 通報できませんでした — みんなの投票 */
    val commentReportFailed: DisplayText get() = DisplayText.Res(R.string.polls_comment_report_failed)
    /** 通報できませんでした。時間をおいてもう一度試してください — みんなの投票 */
    val commentReportFailedRetry: DisplayText get() = DisplayText.Res(R.string.polls_comment_report_failed_retry)
    /** 送れませんでした — コメントを送れなかった */
    val commentSendFailed: DisplayText get() = DisplayText.Res(R.string.polls_comment_send_failed)
    /** 投票先 — コメントを書いた人の投票先の名前が引けないとき */
    val commentVotedFor: DisplayText get() = DisplayText.Res(R.string.polls_comment_voted_for)
    /** 候補を追加 — みんなの投票 */
    val createAddCandidate: DisplayText get() = DisplayText.Res(R.string.polls_create_add_candidate)
    /** 曲から足す — お題を作る画面 (披露の候補を公演で決める) */
    val createAddFromSong: DisplayText get() = DisplayText.Res(R.string.polls_create_add_from_song)
    /** 公演を足す — お題を作る画面 (披露の候補を公演で決める) */
    val createAddShow: DisplayText get() = DisplayText.Res(R.string.polls_create_add_show)
    /** 候補 {count}曲（{max}曲まで） — お題を作る画面 (披露の候補を公演で決める) — 引数: count (count), max (int) */
    fun createCandidateSongs(count: Int, max: Int): DisplayText = DisplayText.Plural(R.plurals.polls_create_candidate_songs, count, listOf(count, max))
    /** 投票候補 — みんなの投票 */
    val createCandidates: DisplayText get() = DisplayText.Res(R.string.polls_create_candidates)
    /** すべて外す — お題を作る画面 (披露の候補を公演で決める) */
    val createClearAll: DisplayText get() = DisplayText.Res(R.string.polls_create_clear_all)
    /** {count}日間 — 投票を受け付ける日数 — 引数: count (count) */
    fun createDays(count: Int): DisplayText = DisplayText.Plural(R.plurals.polls_create_days, count, listOf(count))
    /** 補足やルールがあれば — 説明の欄の薄い字 */
    val createDescriptionPromptForm: DisplayText get() = DisplayText.Res(R.string.polls_create_description_prompt_form)
    /** 作成に失敗しました。時間をおいて再試行してください。 — みんなの投票 */
    val createFailed: DisplayText get() = DisplayText.Res(R.string.polls_create_failed)
    /** 説明(任意) — お題を作る用紙の欄の名前 (括弧は半角) */
    val createFieldDescriptionForm: DisplayText get() = DisplayText.Res(R.string.polls_create_field_description_form)
    /** 主役(任意) — お題の主役を選ぶ欄の名前 (括弧は半角) */
    val createFieldSubjectForm: DisplayText get() = DisplayText.Res(R.string.polls_create_field_subject_form)
    /** タイトル — お題の題を入れる欄 */
    val createFieldTitle: DisplayText get() = DisplayText.Res(R.string.polls_create_field_title)
    /** 伏せると、締切まで票数と順位が誰にも見えません。 — みんなの投票 */
    val createHideRankNote: DisplayText get() = DisplayText.Res(R.string.polls_create_hide_rank_note)
    /** お題を作って、みんなに推しを投票してもらおう。期間中は誰でも{max}票まで投票できます。 — みんなの投票 — 引数: max (int) */
    fun createIntro(max: Int): DisplayText = DisplayText.Res(R.string.polls_create_intro, listOf(max))
    /** 本日のお題作成上限に達しました。明日また試してください。 — 1 日に作れるお題の数を超えたとき */
    val createLimit: DisplayText get() = DisplayText.Res(R.string.polls_create_limit)
    /** 候補は2件以上必要です。 — みんなの投票 */
    val createNeedTwo: DisplayText get() = DisplayText.Res(R.string.polls_create_need_two)
    /** 候補は{max}曲までです — お題を作る画面 (披露の候補を公演で決める) — 引数: max (int) */
    fun createOverLimit(max: Int): DisplayText = DisplayText.Res(R.string.polls_create_over_limit, listOf(max))
    /** 募集期間 — みんなの投票 */
    val createPeriod: DisplayText get() = DisplayText.Res(R.string.polls_create_period)
    /** 1つ選んでください — みんなの投票 */
    val createPickOne: DisplayText get() = DisplayText.Res(R.string.polls_create_pick_one)
    /** 1つ以上選択してください — みんなの投票 */
    val createPickSome: DisplayText get() = DisplayText.Res(R.string.polls_create_pick_some)
    /** {picked} / {total}曲が候補 — お題を作る画面 (披露の候補を公演で決める) — 引数: picked (int), total (int) */
    fun createPickedSongs(picked: Int, total: Int): DisplayText = DisplayText.Res(R.string.polls_create_picked_songs, listOf(picked, total))
    /** 順位 — 順位を伏せるかの欄の見出し */
    val createRank: DisplayText get() = DisplayText.Res(R.string.polls_create_rank)
    /** 候補から外す — みんなの投票 */
    val createRemoveCandidate: DisplayText get() = DisplayText.Res(R.string.polls_create_remove_candidate)
    /** 種類を選ぶと、ここに出ます — みんなの投票 */
    val createSampleKind: DisplayText get() = DisplayText.Res(R.string.polls_create_sample_kind)
    /** お題のタイトル — 見本に出す仮の題 */
    val createSampleTitle: DisplayText get() = DisplayText.Res(R.string.polls_create_sample_title)
    /** 全て — 候補の範囲 */
    val createScopeAll: DisplayText get() = DisplayText.Res(R.string.polls_create_scope_all)
    /** 全{target}から自由に投票できます。 — target は投票対象の種類の名前 (コアの語) — 引数: target (core) */
    fun createScopeAllNote(target: String): DisplayText = DisplayText.Res(R.string.polls_create_scope_all_note, listOf(target))
    /** 選んだブランドの{target}だけが候補になります。複数選択可。 — ブランドを選ぶ欄の上の説明。target は投票対象の種類の名前 (コアの語) — 引数: target (core) */
    fun createScopeBrandNoteForm(target: String): DisplayText = DisplayText.Res(R.string.polls_create_scope_brand_note_form, listOf(target))
    /** 候補指定 — 候補の範囲 */
    val createScopeManual: DisplayText get() = DisplayText.Res(R.string.polls_create_scope_manual)
    /** 公演を指定 — お題を作る画面 (披露の候補を公演で決める) */
    val createScopeShows: DisplayText get() = DisplayText.Res(R.string.polls_create_scope_shows)
    /** 「公演を指定」にしなければ、すべてのライブから投票できます。 — お題を作る画面 (披露の候補を公演で決める) */
    val createScopeShowsNote: DisplayText get() = DisplayText.Res(R.string.polls_create_scope_shows_note)
    /** すべて候補にする — お題を作る画面 (披露の候補を公演で決める) */
    val createSelectAll: DisplayText get() = DisplayText.Res(R.string.polls_create_select_all)
    /** {count}件選択中 — みんなの投票 — 引数: count (count) */
    fun createSelectedCount(count: Int): DisplayText = DisplayText.Plural(R.plurals.polls_create_selected_count, count, listOf(count))
    /** 「公演を足す」から選んでください — お題を作る画面 (披露の候補を公演で決める) */
    val createShowsEmpty: DisplayText get() = DisplayText.Res(R.string.polls_create_shows_empty)
    /** ライブを押すと、セトリから曲を外せます。 — お題を作る画面 (披露の候補を公演で決める) */
    val createShowsHint: DisplayText get() = DisplayText.Res(R.string.polls_create_shows_hint)
    /** 公演を選ぶ — お題を作る画面 (披露の候補を公演で決める) */
    val createShowsTitle: DisplayText get() = DisplayText.Res(R.string.polls_create_shows_title)
    /** 主役 — 主役を選ぶ画面の題 */
    val createSubject: DisplayText get() = DisplayText.Res(R.string.polls_create_subject)
    /** 選ばない — みんなの投票 */
    val createSubjectNone: DisplayText get() = DisplayText.Res(R.string.polls_create_subject_none)
    /** 主役を外す — みんなの投票 */
    val createSubjectRemove: DisplayText get() = DisplayText.Res(R.string.polls_create_subject_remove)
    /** 投票対象 — みんなの投票 */
    val createTarget: DisplayText get() = DisplayText.Res(R.string.polls_create_target)
    /** 何に投票してもらうか選んでください — みんなの投票 */
    val createTargetHint: DisplayText get() = DisplayText.Res(R.string.polls_create_target_hint)
    /** お題を投稿 — 画面の題 */
    val createTitle: DisplayText get() = DisplayText.Res(R.string.polls_create_title)
    /** 例: 夏に聴きたい曲は？ — みんなの投票 */
    val createTitlePrompt: DisplayText get() = DisplayText.Res(R.string.polls_create_title_prompt)
    /** このお題を削除 — みんなの投票 */
    val deleteA11y: DisplayText get() = DisplayText.Res(R.string.polls_delete_a11y)
    /** 削除 — みんなの投票 */
    val deleteAction: DisplayText get() = DisplayText.Res(R.string.polls_delete_action)
    /** このお題を削除しますか？ — みんなの投票 */
    val deleteConfirm: DisplayText get() = DisplayText.Res(R.string.polls_delete_confirm)
    /** 削除に失敗しました。時間をおいて再試行してください。 — みんなの投票 */
    val deleteFailed: DisplayText get() = DisplayText.Res(R.string.polls_delete_failed)
    /** ランキング・投票データも一緒に削除され、元に戻せません。 — みんなの投票 */
    val deleteMessage: DisplayText get() = DisplayText.Res(R.string.polls_delete_message)
    /** (削除済み) — 候補・お題の元のデータがもう無いときの名前 */
    val deleted: DisplayText get() = DisplayText.Res(R.string.polls_deleted)
    /** 候補 — みんなの投票 */
    val detailCandidates: DisplayText get() = DisplayText.Res(R.string.polls_detail_candidates)
    /** 締切 — みんなの投票 */
    val detailDeadline: DisplayText get() = DisplayText.Res(R.string.polls_detail_deadline)
    /** 最初の一票を入れましょう！ — みんなの投票 */
    val detailEmptyMessage: DisplayText get() = DisplayText.Res(R.string.polls_detail_empty_message)
    /** まだ票がありません — みんなの投票 */
    val detailEmptyTitle: DisplayText get() = DisplayText.Res(R.string.polls_detail_empty_title)
    /** 締切まで票数と順位は伏せてあります。 — みんなの投票 */
    val detailHiddenNote: DisplayText get() = DisplayText.Res(R.string.polls_detail_hidden_note)
    /** あなたの投票 {votes}/{max} — みんなの投票 — 引数: votes (int), max (int) */
    fun detailMyVotes(votes: Int, max: Int): DisplayText = DisplayText.Res(R.string.polls_detail_my_votes, listOf(votes, max))
    /** {rank} 位から — 表彰台の下の、続きの順位の見出し — 引数: rank (int) */
    fun detailRankFrom(rank: Int): DisplayText = DisplayText.Res(R.string.polls_detail_rank_from, listOf(rank))
    /** ランキング — みんなの投票 */
    val detailRanking: DisplayText get() = DisplayText.Res(R.string.polls_detail_ranking)
    /** 対象ブランド: {brands} — お題を限ったブランドの名前を並べる — 引数: brands (string) */
    fun detailScopeBrands(brands: String): DisplayText = DisplayText.Res(R.string.polls_detail_scope_brands, listOf(brands))
    /** 画像でシェア — みんなの投票 */
    val detailShareImage: DisplayText get() = DisplayText.Res(R.string.polls_detail_share_image)
    /** 投票にはログインが必要です — みんなの投票 */
    val detailSignIn: DisplayText get() = DisplayText.Res(R.string.polls_detail_sign_in)
    /** 主役 · {kind} — kind は主役の種類の名前 (コアの語) — 引数: kind (core) */
    fun detailSubject(kind: String): DisplayText = DisplayText.Res(R.string.polls_detail_subject, listOf(kind))
    /** ブランド別 — 結果の切り替え */
    val detailTabBrand: DisplayText get() = DisplayText.Res(R.string.polls_detail_tab_brand)
    /** 全体 — 結果の切り替え */
    val detailTabOverall: DisplayText get() = DisplayText.Res(R.string.polls_detail_tab_overall)
    /** 投票した人 — みんなの投票 */
    val detailVoters: DisplayText get() = DisplayText.Res(R.string.polls_detail_voters)
    /** {votes}票 ・ {candidates}件の候補 — お題の説明の下。総票数と候補の数 — 引数: votes (int), candidates (int) */
    fun detailVotesAndCandidates(votes: Int, candidates: Int): DisplayText = DisplayText.Res(R.string.polls_detail_votes_and_candidates, listOf(votes, candidates))
    /** できませんでした — 失敗を知らせる見出し */
    val errorFailed: DisplayText get() = DisplayText.Res(R.string.polls_error_failed)
    /** 通信エラー — みんなの投票 */
    val errorNetwork: DisplayText get() = DisplayText.Res(R.string.polls_error_network)
    /** 取消できませんでした — みんなの投票 */
    val errorUnvoteFailed: DisplayText get() = DisplayText.Res(R.string.polls_error_unvote_failed)
    /** 投票できませんでした — みんなの投票 */
    val errorVoteFailed: DisplayText get() = DisplayText.Res(R.string.polls_error_vote_failed)
    /** 締切まで順位を伏せる — お題の設定。詳細の札にも出る */
    val hideRank: DisplayText get() = DisplayText.Res(R.string.polls_hide_rank)
    /** 開催中のお題 — みんなの投票 */
    val listActive: DisplayText get() = DisplayText.Res(R.string.polls_list_active)
    /** すべてのカテゴリ — みんなの投票 */
    val listCategoryAll: DisplayText get() = DisplayText.Res(R.string.polls_list_category_all)
    /** お題を作成 — みんなの投票 */
    val listCreate: DisplayText get() = DisplayText.Res(R.string.polls_list_create)
    /** 右上の「＋」から新しいお題を投稿できます。 — みんなの投票 */
    val listEmptyActiveMessage: DisplayText get() = DisplayText.Res(R.string.polls_list_empty_active_message)
    /** 開催中のお題がありません — みんなの投票 */
    val listEmptyActiveTitle: DisplayText get() = DisplayText.Res(R.string.polls_list_empty_active_title)
    /** 終了したお題がありません — みんなの投票 */
    val listEmptyEndedTitle: DisplayText get() = DisplayText.Res(R.string.polls_list_empty_ended_title)
    /** 今日締め切るお題はありません — お題の一覧の「本日締切」。今日 (次の朝 4 時まで) のぶんが無いとき。下に明日以降のお題が続く */
    val listEmptyToday: DisplayText get() = DisplayText.Res(R.string.polls_list_empty_today)
    /** 終了したお題 — みんなの投票 */
    val listEnded: DisplayText get() = DisplayText.Res(R.string.polls_list_ended)
    /** すべて — 絞り込みのボタン。何も絞っていないとき */
    val listFilterAll: DisplayText get() = DisplayText.Res(R.string.polls_list_filter_all)
    /** 種類 — みんなの投票 */
    val listKind: DisplayText get() = DisplayText.Res(R.string.polls_list_kind)
    /** すべての種類 — みんなの投票 */
    val listKindAll: DisplayText get() = DisplayText.Res(R.string.polls_list_kind_all)
    /** 明日以降 — お題の一覧の「本日締切」の下に続く区画の見出し */
    val listLater: DisplayText get() = DisplayText.Res(R.string.polls_list_later)
    /** {count} 件 — みんなの投票 — 引数: count (count) */
    fun listMonthCount(count: Int): DisplayText = DisplayText.Plural(R.plurals.polls_list_month_count, count, listOf(count))
    /** {count} 件以上 — 終了したお題の月の件数。絞り込み中で、その月にまだ読んでいない続きがあるとき — 引数: count (count) */
    fun listMonthCountOrMore(count: Int): DisplayText = DisplayText.Plural(R.plurals.polls_list_month_count_or_more, count, listOf(count))
    /** 担当のお題 — 担当アイドルが主役のお題 */
    val listMyPick: DisplayText get() = DisplayText.Res(R.string.polls_list_my_pick)
    /** 投票・予想 — 投票とセトリ予想をまとめた画面の題 */
    val listScreenTitle: DisplayText get() = DisplayText.Res(R.string.polls_list_screen_title)
    /** 開催中 — みんなの投票 */
    val listTabActive: DisplayText get() = DisplayText.Res(R.string.polls_list_tab_active)
    /** 終了 — みんなの投票 */
    val listTabEnded: DisplayText get() = DisplayText.Res(R.string.polls_list_tab_ended)
    /** 計{n}票 — みんなの投票。Android は桁区切りを付けずに出す — 引数: n (int) */
    fun listTotalVotesPlain(n: Int): DisplayText = DisplayText.Res(R.string.polls_list_total_votes_plain, listOf(n))
    /** 1位 {name} — みんなの投票 — 引数: name (string) */
    fun listWinner(name: String): DisplayText = DisplayText.Res(R.string.polls_list_winner, listOf(name))
    /** 1位 {name} · {votes}票 — みんなの投票 — 引数: name (string), votes (int) */
    fun listWinnerVotes(name: String, votes: Int): DisplayText = DisplayText.Res(R.string.polls_list_winner_votes, listOf(name, votes))
    /** 結果のX投稿 — 運営だけに出る絞り込みの見出し。終了したお題の結果を公式の X に投稿したか */
    val listXPost: DisplayText get() = DisplayText.Res(R.string.polls_list_x_post)
    /** 投稿済み — 運営だけに出る絞り込み */
    val listXPostDone: DisplayText get() = DisplayText.Res(R.string.polls_list_x_post_done)
    /** まだ投稿していない — 運営だけに出る絞り込み */
    val listXPostNone: DisplayText get() = DisplayText.Res(R.string.polls_list_x_post_none)
    /** すべてのライブ — みんなの投票 */
    val liveAllEvents: DisplayText get() = DisplayText.Res(R.string.polls_live_all_events)
    /** すべての公演 — みんなの投票 */
    val liveAllShows: DisplayText get() = DisplayText.Res(R.string.polls_live_all_shows)
    /** 参加したライブ — みんなの投票 */
    val liveAttendedEvents: DisplayText get() = DisplayText.Res(R.string.polls_live_attended_events)
    /** 参加した公演 — みんなの投票 */
    val liveAttendedShows: DisplayText get() = DisplayText.Res(R.string.polls_live_attended_shows)
    /** 候補の公演 — みんなの投票 (披露をライブから選ぶ) */
    val liveCandidateShows: DisplayText get() = DisplayText.Res(R.string.polls_live_candidate_shows)
    /** ライブ — 画面の題 */
    val liveEvents: DisplayText get() = DisplayText.Res(R.string.polls_live_events)
    /** ライブから — みんなの投票 (披露をライブから選ぶ) */
    val liveFromLive: DisplayText get() = DisplayText.Res(R.string.polls_live_from_live)
    /** 曲から — みんなの投票 (披露をライブから選ぶ) */
    val liveFromSong: DisplayText get() = DisplayText.Res(R.string.polls_live_from_song)
    /** あなたの投票 — みんなの投票 (披露をライブから選ぶ) */
    val liveMyVotes: DisplayText get() = DisplayText.Res(R.string.polls_live_my_votes)
    /** 見つかりません — みんなの投票 */
    val liveNoResults: DisplayText get() = DisplayText.Res(R.string.polls_live_no_results)
    /** ライブから選ぶ — みんなの投票 (披露をライブから選ぶ) */
    val livePickFromLive: DisplayText get() = DisplayText.Res(R.string.polls_live_pick_from_live)
    /** ライブ名・会場で探す — みんなの投票 (披露をライブから選ぶ) */
    val livePickPrompt: DisplayText get() = DisplayText.Res(R.string.polls_live_pick_prompt)
    /** ライブを選ぶ — みんなの投票 (披露をライブから選ぶ) */
    val livePickTitle: DisplayText get() = DisplayText.Res(R.string.polls_live_pick_title)
    /** ライブ名・会場で検索 — みんなの投票 */
    val liveSearchEvents: DisplayText get() = DisplayText.Res(R.string.polls_live_search_events)
    /** 公演名・ライブ名・会場で検索 — みんなの投票 */
    val liveSearchShows: DisplayText get() = DisplayText.Res(R.string.polls_live_search_shows)
    /** {count}公演 — みんなの投票 (披露をライブから選ぶ) — 引数: count (count) */
    fun liveShowCount(count: Int): DisplayText = DisplayText.Plural(R.plurals.polls_live_show_count, count, listOf(count))
    /** 公演 — 画面の題 */
    val liveShows: DisplayText get() = DisplayText.Res(R.string.polls_live_shows)
    /** {count}曲 — みんなの投票 (披露をライブから選ぶ) — 引数: count (count) */
    fun liveSongCount(count: Int): DisplayText = DisplayText.Plural(R.plurals.polls_live_song_count, count, listOf(count))
    /** みんなの投票でお題に投票すると、ここに履歴が残ります — みんなの投票 */
    val myVotesEmptyMessage: DisplayText get() = DisplayText.Res(R.string.polls_my_votes_empty_message)
    /** まだ投票していません — みんなの投票 */
    val myVotesEmptyTitle: DisplayText get() = DisplayText.Res(R.string.polls_my_votes_empty_title)
    /** マイ投票 — みんなの投票 */
    val myVotesTitle: DisplayText get() = DisplayText.Res(R.string.polls_my_votes_title)
    /** ペア — 2 人組を選ぶ画面の題 */
    val pair: DisplayText get() = DisplayText.Res(R.string.polls_pair)
    /** まだ披露がありません — みんなの投票 */
    val performanceEmpty: DisplayText get() = DisplayText.Res(R.string.polls_performance_empty)
    /** {title} の披露 — みんなの投票 — 引数: title (string) */
    fun performanceSection(title: String): DisplayText = DisplayText.Res(R.string.polls_performance_section, listOf(title))
    /** 披露 — 曲がどの公演で歌われたかを選ぶ画面の題 */
    val performanceTitle: DisplayText get() = DisplayText.Res(R.string.polls_performance_title)
    /** 詳細検索 — 作詞・作曲・編曲者で探す欄を開くボタン */
    val pickAdvanced: DisplayText get() = DisplayText.Res(R.string.polls_pick_advanced)
    /** 作詞・作曲・編曲者 — 曲を作った人で探す欄の名前 */
    val pickCredits: DisplayText get() = DisplayText.Res(R.string.polls_pick_credits)
    /** 作詞・作曲・編曲者で検索 — 曲を作った人で探す欄の薄い字 */
    val pickCreditsPrompt: DisplayText get() = DisplayText.Res(R.string.polls_pick_credits_prompt)
    /** 出演者を選択 — 投票の候補のアイドルを選ぶ画面の題 */
    val pickIdols: DisplayText get() = DisplayText.Res(R.string.polls_pick_idols)
    /** 残り{remaining}件まで選べます (現在+{added}件) — 投票の候補を選ぶ画面の上の知らせ (ユニット) — 引数: remaining (int), added (int) */
    fun pickRemainingItems(remaining: Int, added: Int): DisplayText = DisplayText.Res(R.string.polls_pick_remaining_items, listOf(remaining, added))
    /** 残り{remaining}人まで選べます (現在+{added}人) — 投票の候補を選ぶ画面の上の知らせ (アイドル) — 引数: remaining (int), added (int) */
    fun pickRemainingPeople(remaining: Int, added: Int): DisplayText = DisplayText.Res(R.string.polls_pick_remaining_people, listOf(remaining, added))
    /** 残り{remaining}曲まで選べます (現在+{added}曲) — 投票の候補を選ぶ画面の上の知らせ (曲) — 引数: remaining (int), added (int) */
    fun pickRemainingSongs(remaining: Int, added: Int): DisplayText = DisplayText.Res(R.string.polls_pick_remaining_songs, listOf(remaining, added))
    /** 楽曲を選択 — 投票の候補の曲を選ぶ画面の題。後ろに選んだ数が付く */
    val pickSongs: DisplayText get() = DisplayText.Res(R.string.polls_pick_songs)
    /** シェア画像の生成に失敗しました — みんなの投票 */
    val resultShareFailedTitle: DisplayText get() = DisplayText.Res(R.string.polls_result_share_failed_title)
    /** {label} の画像 — みんなの投票 — 引数: label (core) */
    fun resultShareImageA11y(label: String): DisplayText = DisplayText.Res(R.string.polls_result_share_image_a11y, listOf(label))
    /** 画像を準備中… — みんなの投票 */
    val resultSharePreparing: DisplayText get() = DisplayText.Res(R.string.polls_result_share_preparing)
    /** ・ {name}に投票 — 結果の画像に載るコメントの、書いた人の投票先 — 引数: name (string) */
    fun resultShareVotedFor(name: String): DisplayText = DisplayText.Res(R.string.polls_result_share_voted_for, listOf(name))
    /** Xに投稿済みにする — 運営だけに出るチェック。結果のシェアの画面で、公式の X に投稿したら付ける */
    val resultShareXMark: DisplayText get() = DisplayText.Res(R.string.polls_result_share_x_mark)
    /** 投稿済みのチェックを変えられませんでした — 運営だけに出る。通信に失敗したとき */
    val resultShareXMarkFailed: DisplayText get() = DisplayText.Res(R.string.polls_result_share_x_mark_failed)
    /** Xに投稿済み — 運営だけに出るチェックが付いたとき。下に付けた日時が続く */
    val resultShareXMarked: DisplayText get() = DisplayText.Res(R.string.polls_result_share_x_marked)
    /** ブランド限定 — 候補の範囲・一覧の札 */
    val scopeBrand: DisplayText get() = DisplayText.Res(R.string.polls_scope_brand)
    /** ブランド限定×{count} — みんなの投票 — 引数: count (count) */
    fun scopeBrands(count: Int): DisplayText = DisplayText.Plural(R.plurals.polls_scope_brands, count, listOf(count))
    /** 指定候補{count}件 — みんなの投票 — 引数: count (count) */
    fun scopeManual(count: Int): DisplayText = DisplayText.Plural(R.plurals.polls_scope_manual, count, listOf(count))
    /** 選択中 — みんなの投票 */
    val selected: DisplayText get() = DisplayText.Res(R.string.polls_selected)
    /** シェア — みんなの投票 */
    val share: DisplayText get() = DisplayText.Res(R.string.polls_share)
    /** このお題をシェア — お題のカードのシェアのボタンの読み上げ */
    val shareThisA11y: DisplayText get() = DisplayText.Res(R.string.polls_share_this_a11y)
    /** Googleでログイン — ログインを促す札のボタン */
    val signInGoogle: DisplayText get() = DisplayText.Res(R.string.polls_sign_in_google)
    /** お題 — 見出しの右の「＋ お題」。お題を作る */
    val subjectActionCreate: DisplayText get() = DisplayText.Res(R.string.polls_subject_action_create)
    /** {count}件 — 見出しの横の件数 — 引数: count (count) */
    fun subjectCount(count: Int): DisplayText = DisplayText.Plural(R.plurals.polls_subject_count, count, listOf(count))
    /** 「＋ お題」から最初のお題を作れます。 — お題が無いときの説明。「＋ お題」は見出しの右のボタン */
    val subjectEmptyMessage: DisplayText get() = DisplayText.Res(R.string.polls_subject_empty_message)
    /** まだお題がありません — お題が 1 件も無いとき */
    val subjectEmptyTitle: DisplayText get() = DisplayText.Res(R.string.polls_subject_empty_title)
    /** お題を作るにはログインが必要です — 未ログインで「＋ お題」を押したときの案内 */
    val subjectSignIn: DisplayText get() = DisplayText.Res(R.string.polls_subject_sign_in)
    /** このお題 — アイドル・ユニット・曲・ライブの詳細の節の見出し。その対象についてのお題 (投票) が並ぶ */
    val subjectTitle: DisplayText get() = DisplayText.Res(R.string.polls_subject_title)
    /** 文字 — 入力欄の「N / 上限」の後に付ける単位 */
    val unitChars: DisplayText get() = DisplayText.Res(R.string.polls_unit_chars)
    /** 件 — 件数の数字のすぐ後ろに付く単位 */
    val unitItems: DisplayText get() = DisplayText.Res(R.string.polls_unit_items)
    /** 件以上 — 件数の数字のすぐ後ろ。まだ続きがあるとき */
    val unitItemsOrMore: DisplayText get() = DisplayText.Res(R.string.polls_unit_items_or_more)
    /** 人 — 人数の数字のすぐ後ろに付く単位 */
    val unitPeople: DisplayText get() = DisplayText.Res(R.string.polls_unit_people)
    /** 票 — 票数の数字のすぐ後ろに付く単位 */
    val unitVotes: DisplayText get() = DisplayText.Res(R.string.polls_unit_votes)
    /** 投票する — みんなの投票 */
    val voteAction: DisplayText get() = DisplayText.Res(R.string.polls_vote_action)
    /** 投票済み — みんなの投票 */
    val voteDone: DisplayText get() = DisplayText.Res(R.string.polls_vote_done)
    /** 投票 — ボタンの読み上げ・スワイプ・結果の板の見出し */
    val voteNoun: DisplayText get() = DisplayText.Res(R.string.polls_vote_noun)
    /** 投票を取消 — みんなの投票 */
    val voteUndo: DisplayText get() = DisplayText.Res(R.string.polls_vote_undo)
    /** 取消 — スワイプで自分の票を取り消す */
    val voteUndoShort: DisplayText get() = DisplayText.Res(R.string.polls_vote_undo_short)
    /** 投票をシェア — みんなの投票 */
    val voteShareTitle: DisplayText get() = DisplayText.Res(R.string.polls_vote_share_title)
    /** 年代 — みんなの投票 */
    val voterAge: DisplayText get() = DisplayText.Res(R.string.polls_voter_age)
    /** Pになった年 — P = プロデューサー (ファン) */
    val voterCareer: DisplayText get() = DisplayText.Res(R.string.polls_voter_career)
    /** アカウントに保存して、これからの投票すべてに添えます。設定のアカウントからいつでも変えられます。どれも答えなくても投票できます。締切のあとに「女性P の 1 位」「P歴 10 年以上の 1 位」のように分けた結果が出ます。10 人に満たない区分は出しません。 — みんなの投票 */
    val voterFooter: DisplayText get() = DisplayText.Res(R.string.polls_voter_footer)
    /** 性別 — みんなの投票 */
    val voterGender: DisplayText get() = DisplayText.Res(R.string.polls_voter_gender)
    /** あなたについて — みんなの投票 */
    val voterSection: DisplayText get() = DisplayText.Res(R.string.polls_voter_section)
    /** 担当ブランドを添える — みんなの投票 */
    val voterShareBrands: DisplayText get() = DisplayText.Res(R.string.polls_voter_share_brands)
    /** 設定の担当ブランドのメインを添えます — みんなの投票 */
    val voterShareBrandsNote: DisplayText get() = DisplayText.Res(R.string.polls_voter_share_brands_note)
    /** 投票に添える属性 — 性別・年代など。画面の題 */
    val voterTitle: DisplayText get() = DisplayText.Res(R.string.polls_voter_title)
    /** {votes}票 — みんなの投票 — 引数: votes (int) */
    fun votes(votes: Int): DisplayText = DisplayText.Res(R.string.polls_votes, listOf(votes))
}
