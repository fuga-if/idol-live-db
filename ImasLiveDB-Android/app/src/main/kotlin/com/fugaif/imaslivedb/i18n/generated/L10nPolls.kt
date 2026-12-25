// 生成物: i18n/catalog/polls.json → python3 tools/i18n/i18n.py generate。手で直さない。
package com.fugaif.imaslivedb.i18n.generated

import com.fugaif.imaslivedb.R
import com.fugaif.imaslivedb.i18n.DisplayText

/** i18n/catalog/polls.json の文言。L10n.Polls から引く (iOS の L10n.Polls と同じ名前)。 */
object L10nPolls {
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
    /** 投票候補 — みんなの投票 */
    val createCandidates: DisplayText get() = DisplayText.Res(R.string.polls_create_candidates)
    /** {count}日間 — 投票を受け付ける日数 — 引数: count (count) */
    fun createDays(count: Int): DisplayText = DisplayText.Plural(R.plurals.polls_create_days, count, listOf(count))
    /** 作成に失敗しました。時間をおいて再試行してください。 — みんなの投票 */
    val createFailed: DisplayText get() = DisplayText.Res(R.string.polls_create_failed)
    /** タイトル — お題の題を入れる欄 */
    val createFieldTitle: DisplayText get() = DisplayText.Res(R.string.polls_create_field_title)
    /** 伏せると、締切まで票数と順位が誰にも見えません。 — みんなの投票 */
    val createHideRankNote: DisplayText get() = DisplayText.Res(R.string.polls_create_hide_rank_note)
    /** お題を作って、みんなに推しを投票してもらおう。期間中は誰でも{max}票まで投票できます。 — みんなの投票 — 引数: max (int) */
    fun createIntro(max: Int): DisplayText = DisplayText.Res(R.string.polls_create_intro, listOf(max))
    /** 候補は2件以上必要です。 — みんなの投票 */
    val createNeedTwo: DisplayText get() = DisplayText.Res(R.string.polls_create_need_two)
    /** 募集期間 — みんなの投票 */
    val createPeriod: DisplayText get() = DisplayText.Res(R.string.polls_create_period)
    /** 1つ選んでください — みんなの投票 */
    val createPickOne: DisplayText get() = DisplayText.Res(R.string.polls_create_pick_one)
    /** 1つ以上選択してください — みんなの投票 */
    val createPickSome: DisplayText get() = DisplayText.Res(R.string.polls_create_pick_some)
    /** 順位 — 順位を伏せるかの欄の見出し */
    val createRank: DisplayText get() = DisplayText.Res(R.string.polls_create_rank)
    /** 種類を選ぶと、ここに出ます — みんなの投票 */
    val createSampleKind: DisplayText get() = DisplayText.Res(R.string.polls_create_sample_kind)
    /** お題のタイトル — 見本に出す仮の題 */
    val createSampleTitle: DisplayText get() = DisplayText.Res(R.string.polls_create_sample_title)
    /** 全{target}から自由に投票できます。 — target は投票対象の種類の名前 (コアの語) — 引数: target (core) */
    fun createScopeAllNote(target: String): DisplayText = DisplayText.Res(R.string.polls_create_scope_all_note, listOf(target))
    /** 候補指定 — 候補の範囲 */
    val createScopeManual: DisplayText get() = DisplayText.Res(R.string.polls_create_scope_manual)
    /** {count}件選択中 — みんなの投票 — 引数: count (count) */
    fun createSelectedCount(count: Int): DisplayText = DisplayText.Plural(R.plurals.polls_create_selected_count, count, listOf(count))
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
    /** できませんでした — 失敗を知らせる見出し */
    val errorFailed: DisplayText get() = DisplayText.Res(R.string.polls_error_failed)
    /** 取消できませんでした — みんなの投票 */
    val errorUnvoteFailed: DisplayText get() = DisplayText.Res(R.string.polls_error_unvote_failed)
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
    /** 終了したお題がありません — みんなの投票 */
    val listEmptyEndedTitle: DisplayText get() = DisplayText.Res(R.string.polls_list_empty_ended_title)
    /** 終了したお題 — みんなの投票 */
    val listEnded: DisplayText get() = DisplayText.Res(R.string.polls_list_ended)
    /** すべての種類 — みんなの投票 */
    val listKindAll: DisplayText get() = DisplayText.Res(R.string.polls_list_kind_all)
    /** 担当のお題 — 担当アイドルが主役のお題 */
    val listMyPick: DisplayText get() = DisplayText.Res(R.string.polls_list_my_pick)
    /** 開催中 — みんなの投票 */
    val listTabActive: DisplayText get() = DisplayText.Res(R.string.polls_list_tab_active)
    /** 計{count}票 — みんなの投票 — 引数: count (count) */
    fun listTotalVotes(count: Int): DisplayText = DisplayText.Plural(R.plurals.polls_list_total_votes, count, listOf(count))
    /** 1位 {name} · {votes}票 — みんなの投票 — 引数: name (string), votes (int) */
    fun listWinnerVotes(name: String, votes: Int): DisplayText = DisplayText.Res(R.string.polls_list_winner_votes, listOf(name, votes))
    /** すべてのライブ — みんなの投票 */
    val liveAllEvents: DisplayText get() = DisplayText.Res(R.string.polls_live_all_events)
    /** すべての公演 — みんなの投票 */
    val liveAllShows: DisplayText get() = DisplayText.Res(R.string.polls_live_all_shows)
    /** ライブ名・会場で検索 — みんなの投票 */
    val liveSearchEvents: DisplayText get() = DisplayText.Res(R.string.polls_live_search_events)
    /** 公演名・ライブ名・会場で検索 — みんなの投票 */
    val liveSearchShows: DisplayText get() = DisplayText.Res(R.string.polls_live_search_shows)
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
    /** {label} の画像 — みんなの投票 — 引数: label (core) */
    fun resultShareImageA11y(label: String): DisplayText = DisplayText.Res(R.string.polls_result_share_image_a11y, listOf(label))
    /** ・ {name}に投票 — 結果の画像に載るコメントの、書いた人の投票先 — 引数: name (string) */
    fun resultShareVotedFor(name: String): DisplayText = DisplayText.Res(R.string.polls_result_share_voted_for, listOf(name))
    /** ブランド限定 — 候補の範囲・一覧の札 */
    val scopeBrand: DisplayText get() = DisplayText.Res(R.string.polls_scope_brand)
    /** ブランド限定×{count} — みんなの投票 — 引数: count (count) */
    fun scopeBrands(count: Int): DisplayText = DisplayText.Plural(R.plurals.polls_scope_brands, count, listOf(count))
    /** 指定候補{count}件 — みんなの投票 — 引数: count (count) */
    fun scopeManual(count: Int): DisplayText = DisplayText.Plural(R.plurals.polls_scope_manual, count, listOf(count))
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
    /** 件以上 — 件数の数字のすぐ後ろ。まだ続きがあるとき */
    val unitItemsOrMore: DisplayText get() = DisplayText.Res(R.string.polls_unit_items_or_more)
    /** 投票する — みんなの投票 */
    val voteAction: DisplayText get() = DisplayText.Res(R.string.polls_vote_action)
    /** 投票済み — みんなの投票 */
    val voteDone: DisplayText get() = DisplayText.Res(R.string.polls_vote_done)
    /** 投票 — ボタンの読み上げ・スワイプ・結果の板の見出し */
    val voteNoun: DisplayText get() = DisplayText.Res(R.string.polls_vote_noun)
    /** 投票を取消 — みんなの投票 */
    val voteUndo: DisplayText get() = DisplayText.Res(R.string.polls_vote_undo)
    /** 投票をシェア — みんなの投票 */
    val voteShareTitle: DisplayText get() = DisplayText.Res(R.string.polls_vote_share_title)
}
