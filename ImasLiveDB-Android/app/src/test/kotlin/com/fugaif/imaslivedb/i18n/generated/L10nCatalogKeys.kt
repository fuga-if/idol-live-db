// 生成物: i18n/catalog/*.json → python3 tools/i18n/i18n.py generate。手で直さない。
package com.fugaif.imaslivedb.i18n.generated

import com.fugaif.imaslivedb.i18n.DisplayText

/**
 * カタログの 1 キー × 見本引数 1 組と、生成器が計算した言語ごとの期待値。
 * L10nCatalogJaTest / L10nCatalogKoTest が実行時の解決結果と比べる (書式・エスケープ・桁区切り・複数形)。
 */
class L10nCatalogSample(
    /** 完全キー (<名前空間>.<相対キー>) */
    val key: String,
    /** リソース名 (R.string / R.plurals) */
    val resourceName: String,
    /** 値を持つ言語 (基準言語と、訳のある言語) */
    val languagesWithValue: List<String>,
    /** 見本の引数 (失敗メッセージ用) */
    val args: String,
    /** 見本の引数で作った文言 */
    val make: () -> DisplayText,
    /** 言語 → 期待値 (訳の無い言語は基準言語へのフォールバック) */
    val expected: Map<String, String>,
) {
    /** 見本の引数で作った文言 (呼ぶたびに作る) */
    val text: DisplayText get() = make()

    override fun toString(): String = if (args.isEmpty()) key else "$key ($args)"
}

object L10nCatalogKeys {
    /** このカタログの言語 (基準言語が先頭) */
    val languages: List<String> = listOf("ja", "ko")

    /** 全キー × 見本 */
    val all: List<L10nCatalogSample>
        get() = appShell0() + articles0() + callGuide0() + common0() + community0() + components0() + design0() + errors0() + events0() + games0() + i18n0() + idols0() + mastery0() + models0() + mypage0() + nav0() + notes0() + polls0() + polls1() + songs0() + units0()

    private fun appShell0(): List<L10nCatalogSample> = listOf(
        L10nCatalogSample("app_shell.link_failed.title", "app_shell_link_failed_title", listOf("ja", "ko"), "", { L10n.AppShell.linkFailedTitle }, mapOf("ja" to "読み込みに失敗しました", "ko" to "불러오지 못했어요")),
    )

    private fun articles0(): List<L10nCatalogSample> = listOf(
        L10nCatalogSample("articles.body.action.edit", "articles_body_action_edit", listOf("ja", "ko"), "", { L10n.Articles.bodyActionEdit }, mapOf("ja" to "記事を編集", "ko" to "글 편집")),
        L10nCatalogSample("articles.body.action.history", "articles_body_action_history", listOf("ja", "ko"), "", { L10n.Articles.bodyActionHistory }, mapOf("ja" to "編集履歴", "ko" to "편집 기록")),
        L10nCatalogSample("articles.body.credit", "articles_body_credit", listOf("ja", "ko"), "revisions=2026, editors=2026", { L10n.Articles.bodyCredit(revisions = 2026, editors = 2026) }, mapOf("ja" to "2026 版・2026 人が書いています。他のサイトからの写しは載せません。", "ko" to "2026개 판 · 2026명이 썼어요. 다른 사이트의 글을 베껴 싣지 않아요.")),
        L10nCatalogSample("articles.empty.action", "articles_empty_action", listOf("ja", "ko"), "", { L10n.Articles.emptyAction }, mapOf("ja" to "最初に書く", "ko" to "첫 글 쓰기")),
        L10nCatalogSample("articles.empty.message", "articles_empty_message", listOf("ja", "ko"), "", { L10n.Articles.emptyMessage }, mapOf("ja" to "最初の一文を書いてみませんか。", "ko" to "첫 문장을 써 볼까요?")),
        L10nCatalogSample("articles.empty.sign_up_note", "articles_empty_sign_up_note", listOf("ja", "ko"), "", { L10n.Articles.emptySignUpNote }, mapOf("ja" to "書くにはユーザー登録が要ります。", "ko" to "글을 쓰려면 사용자 등록이 필요해요.")),
        L10nCatalogSample("articles.empty.title.event", "articles_empty_title_event", listOf("ja", "ko"), "", { L10n.Articles.emptyTitleEvent }, mapOf("ja" to "このライブの記事はまだありません", "ko" to "이 라이브의 글이 아직 없어요")),
        L10nCatalogSample("articles.empty.title.idol", "articles_empty_title_idol", listOf("ja", "ko"), "", { L10n.Articles.emptyTitleIdol }, mapOf("ja" to "このアイドルの記事はまだありません", "ko" to "이 아이돌의 글이 아직 없어요")),
        L10nCatalogSample("articles.empty.title.song", "articles_empty_title_song", listOf("ja", "ko"), "", { L10n.Articles.emptyTitleSong }, mapOf("ja" to "この曲の記事はまだありません", "ko" to "이 곡의 글이 아직 없어요")),
        L10nCatalogSample("articles.empty.title.tag", "articles_empty_title_tag", listOf("ja", "ko"), "", { L10n.Articles.emptyTitleTag }, mapOf("ja" to "このタグの記事はまだありません", "ko" to "이 태그의 글이 아직 없어요")),
        L10nCatalogSample("articles.empty.title.term", "articles_empty_title_term", listOf("ja", "ko"), "", { L10n.Articles.emptyTitleTerm }, mapOf("ja" to "この言葉の記事はまだありません", "ko" to "이 말의 글이 아직 없어요")),
        L10nCatalogSample("articles.empty.title.unit", "articles_empty_title_unit", listOf("ja", "ko"), "", { L10n.Articles.emptyTitleUnit }, mapOf("ja" to "このユニットの記事はまだありません", "ko" to "이 유닛의 글이 아직 없어요")),
        L10nCatalogSample("articles.glossary.unit_song", "articles_glossary_unit_song", listOf("ja", "ko"), "", { L10n.Articles.glossaryUnitSong }, mapOf("ja" to "曲", "ko" to "곡")),
        L10nCatalogSample("articles.links.linked_from", "articles_links_linked_from", listOf("ja", "ko"), "", { L10n.Articles.linksLinkedFrom }, mapOf("ja" to "ここにリンクしている記事", "ko" to "여기로 연결된 글")),
        L10nCatalogSample("articles.links.related", "articles_links_related", listOf("ja", "ko"), "", { L10n.Articles.linksRelated }, mapOf("ja" to "同じ言葉につながる記事", "ko" to "같은 말로 이어진 글")),
        L10nCatalogSample("articles.load_error.action", "articles_load_error_action", listOf("ja", "ko"), "", { L10n.Articles.loadErrorAction }, mapOf("ja" to "もう一度", "ko" to "다시 시도")),
        L10nCatalogSample("articles.load_error.title", "articles_load_error_title", listOf("ja", "ko"), "", { L10n.Articles.loadErrorTitle }, mapOf("ja" to "記事を読み込めませんでした", "ko" to "글을 불러오지 못했어요")),
        L10nCatalogSample("articles.reading.header", "articles_reading_header", listOf("ja", "ko"), "", { L10n.Articles.readingHeader }, mapOf("ja" to "読みもの", "ko" to "읽을거리")),
    )

    private fun callGuide0(): List<L10nCatalogSample> = listOf(
        L10nCatalogSample("call_guide.network_error", "call_guide_network_error", listOf("ja", "ko"), "", { L10n.CallGuide.networkError }, mapOf("ja" to "通信エラー", "ko" to "통신 오류")),
    )

    private fun common0(): List<L10nCatalogSample> = listOf(
        L10nCatalogSample("common.action.back", "common_action_back", listOf("ja", "ko"), "", { L10n.Common.actionBack }, mapOf("ja" to "戻る", "ko" to "뒤로")),
        L10nCatalogSample("common.action.cancel", "common_action_cancel", listOf("ja", "ko"), "", { L10n.Common.actionCancel }, mapOf("ja" to "キャンセル", "ko" to "취소")),
        L10nCatalogSample("common.action.collapse", "common_action_collapse", listOf("ja", "ko"), "", { L10n.Common.actionCollapse }, mapOf("ja" to "折りたたむ", "ko" to "접기")),
        L10nCatalogSample("common.action.expand", "common_action_expand", listOf("ja", "ko"), "", { L10n.Common.actionExpand }, mapOf("ja" to "展開", "ko" to "펼치기")),
        L10nCatalogSample("common.action.login", "common_action_login", listOf("ja", "ko"), "", { L10n.Common.actionLogin }, mapOf("ja" to "ログイン", "ko" to "로그인")),
        L10nCatalogSample("common.action.retry", "common_action_retry", listOf("ja", "ko"), "", { L10n.Common.actionRetry }, mapOf("ja" to "再試行", "ko" to "다시 시도")),
        L10nCatalogSample("common.call_matrix.first_person.a11y", "common_call_matrix_first_person_a11y", listOf("ja", "ko"), "from=かな カナ1, value=かな カナ2", { L10n.Common.callMatrixFirstPersonA11y(from = "かな カナ1", value = "かな カナ2") }, mapOf("ja" to "かな カナ1の一人称 かな カナ2", "ko" to "かな カナ1의 1인칭 かな カナ2")),
        L10nCatalogSample("common.call_matrix.legend.first_person", "common_call_matrix_legend_first_person", listOf("ja", "ko"), "", { L10n.Common.callMatrixLegendFirstPerson }, mapOf("ja" to "一人称", "ko" to "1인칭")),
        L10nCatalogSample("common.call_matrix.legend.selected", "common_call_matrix_legend_selected", listOf("ja", "ko"), "", { L10n.Common.callMatrixLegendSelected }, mapOf("ja" to "選んだ組", "ko" to "선택한 두 사람")),
        L10nCatalogSample("common.call_matrix.producer.a11y", "common_call_matrix_producer_a11y", listOf("ja", "ko"), "", { L10n.Common.callMatrixProducerA11y }, mapOf("ja" to "プロデューサー", "ko" to "프로듀서")),
        L10nCatalogSample("common.call_matrix.row.a11y", "common_call_matrix_row_a11y", listOf("ja", "ko"), "name=かな カナ1", { L10n.Common.callMatrixRowA11y(name = "かな カナ1") }, mapOf("ja" to "かな カナ1の行", "ko" to "かな カナ1 행")),
        L10nCatalogSample("common.call_matrix.to_member.a11y", "common_call_matrix_to_member_a11y", listOf("ja", "ko"), "from=かな カナ1, to=かな カナ2, value=かな カナ3", { L10n.Common.callMatrixToMemberA11y(from = "かな カナ1", to = "かな カナ2", value = "かな カナ3") }, mapOf("ja" to "かな カナ1からかな カナ2へ かな カナ3", "ko" to "かな カナ1, かな カナ2에게 かな カナ3")),
        L10nCatalogSample("common.call_matrix.to_producer.a11y", "common_call_matrix_to_producer_a11y", listOf("ja", "ko"), "from=かな カナ1, value=かな カナ2", { L10n.Common.callMatrixToProducerA11y(from = "かな カナ1", value = "かな カナ2") }, mapOf("ja" to "かな カナ1からプロデューサーへ かな カナ2", "ko" to "かな カナ1, 프로듀서에게 かな カナ2")),
        L10nCatalogSample("common.call_matrix.unregistered.a11y", "common_call_matrix_unregistered_a11y", listOf("ja", "ko"), "", { L10n.Common.callMatrixUnregisteredA11y }, mapOf("ja" to "未登録", "ko" to "미등록")),
        L10nCatalogSample("common.error.title", "common_error_title", listOf("ja", "ko"), "", { L10n.Common.errorTitle }, mapOf("ja" to "エラー", "ko" to "오류")),
        L10nCatalogSample("common.sign_in_prompt.message", "common_sign_in_prompt_message", listOf("ja", "ko"), "", { L10n.Common.signInPromptMessage }, mapOf("ja" to "投稿・投票にはログインが必要です", "ko" to "글을 올리거나 투표하려면 로그인해야 해요")),
        L10nCatalogSample("common.state.collapsed", "common_state_collapsed", listOf("ja", "ko"), "", { L10n.Common.stateCollapsed }, mapOf("ja" to "折りたたみ中", "ko" to "접힘")),
        L10nCatalogSample("common.state.expanded", "common_state_expanded", listOf("ja", "ko"), "", { L10n.Common.stateExpanded }, mapOf("ja" to "展開中", "ko" to "펼쳐짐")),
    )

    private fun community0(): List<L10nCatalogSample> = listOf(
        L10nCatalogSample("community.penlight.vote_failed", "community_penlight_vote_failed", listOf("ja", "ko"), "", { L10n.Community.penlightVoteFailed }, mapOf("ja" to "投票できませんでした", "ko" to "투표하지 못했어요")),
        L10nCatalogSample("community.picker.all", "community_picker_all", listOf("ja", "ko"), "", { L10n.Community.pickerAll }, mapOf("ja" to "全て", "ko" to "전체")),
        L10nCatalogSample("community.picker.no_results", "community_picker_no_results", listOf("ja", "ko"), "", { L10n.Community.pickerNoResults }, mapOf("ja" to "見つかりません", "ko" to "찾을 수 없어요")),
        L10nCatalogSample("community.picker.song_prompt", "community_picker_song_prompt", listOf("ja", "ko"), "", { L10n.Community.pickerSongPrompt }, mapOf("ja" to "曲名で検索", "ko" to "곡명으로 검색")),
    )

    private fun components0(): List<L10nCatalogSample> = listOf(
        L10nCatalogSample("components.attendance.clear", "components_attendance_clear", listOf("ja", "ko"), "", { L10n.Components.attendanceClear }, mapOf("ja" to "取消", "ko" to "취소")),
        L10nCatalogSample("components.filter.category", "components_filter_category", listOf("ja", "ko"), "", { L10n.Components.filterCategory }, mapOf("ja" to "カテゴリ", "ko" to "카테고리")),
        L10nCatalogSample("components.idol_picker.search_prompt", "components_idol_picker_search_prompt", listOf("ja", "ko"), "", { L10n.Components.idolPickerSearchPrompt }, mapOf("ja" to "アイドル名 / CV名で検索", "ko" to "아이돌 이름 / CV 이름으로 검색")),
        L10nCatalogSample("components.unit_picker.search_prompt", "components_unit_picker_search_prompt", listOf("ja", "ko"), "", { L10n.Components.unitPickerSearchPrompt }, mapOf("ja" to "ユニット名で検索", "ko" to "유닛 이름으로 검색")),
        L10nCatalogSample("components.unit_picker.title", "components_unit_picker_title", listOf("ja", "ko"), "", { L10n.Components.unitPickerTitle }, mapOf("ja" to "ユニットを選択", "ko" to "유닛 선택")),
    )

    private fun design0(): List<L10nCatalogSample> = listOf(
        L10nCatalogSample("design.note.down", "design_note_down", listOf("ja", "ko"), "", { L10n.Design.noteDown }, mapOf("ja" to "下へ", "ko" to "아래로")),
        L10nCatalogSample("design.note.up", "design_note_up", listOf("ja", "ko"), "", { L10n.Design.noteUp }, mapOf("ja" to "上へ", "ko" to "위로")),
        L10nCatalogSample("design.selected.a11y", "design_selected_a11y", listOf("ja", "ko"), "", { L10n.Design.selectedA11y }, mapOf("ja" to "選択中", "ko" to "선택됨")),
        L10nCatalogSample("design.unit.votes", "design_unit_votes", listOf("ja", "ko"), "", { L10n.Design.unitVotes }, mapOf("ja" to "票", "ko" to "표")),
    )

    private fun errors0(): List<L10nCatalogSample> = listOf(
        L10nCatalogSample("errors.api.rate_limited", "errors_api_rate_limited", listOf("ja", "ko"), "", { L10n.Errors.apiRateLimited }, mapOf("ja" to "1日の上限に達しました。明日また試してください", "ko" to "하루 한도에 도달했어요. 내일 다시 시도해 주세요")),
    )

    private fun events0(): List<L10nCatalogSample> = listOf(
        L10nCatalogSample("events.attendance.title", "events_attendance_title", listOf("ja", "ko"), "", { L10n.Events.attendanceTitle }, mapOf("ja" to "参加した公演", "ko" to "참가한 공연")),
        L10nCatalogSample("events.poll_image.empty", "events_poll_image_empty", listOf("ja", "ko"), "", { L10n.Events.pollImageEmpty }, mapOf("ja" to "開催中のお題がありません", "ko" to "진행 중인 주제가 없어요")),
        L10nCatalogSample("events.share.preparing", "events_share_preparing", listOf("ja", "ko"), "", { L10n.Events.sharePreparing }, mapOf("ja" to "画像を準備中…", "ko" to "이미지 준비 중…")),
        L10nCatalogSample("events.share.render_failed.title", "events_share_render_failed_title", listOf("ja", "ko"), "", { L10n.Events.shareRenderFailedTitle }, mapOf("ja" to "シェア画像の生成に失敗しました", "ko" to "공유 이미지를 만들지 못했어요")),
    )

    private fun games0(): List<L10nCatalogSample> = listOf(
        L10nCatalogSample("games.unit.shows", "games_unit_shows", listOf("ja", "ko"), "", { L10n.Games.unitShows }, mapOf("ja" to "公演", "ko" to "공연")),
    )

    private fun i18n0(): List<L10nCatalogSample> = listOf(
        L10nCatalogSample("i18n.language_tag", "i18n_language_tag", listOf("ja", "ko"), "", { L10n.I18n.languageTag }, mapOf("ja" to "ja", "ko" to "ko")),
    )

    private fun idols0(): List<L10nCatalogSample> = listOf(
        L10nCatalogSample("idols.list.tab.idols", "idols_list_tab_idols", listOf("ja", "ko"), "", { L10n.Idols.listTabIdols }, mapOf("ja" to "アイドル", "ko" to "아이돌")),
        L10nCatalogSample("idols.list.tab.units", "idols_list_tab_units", listOf("ja", "ko"), "", { L10n.Idols.listTabUnits }, mapOf("ja" to "ユニット", "ko" to "유닛")),
    )

    private fun mastery0(): List<L10nCatalogSample> = listOf(
        L10nCatalogSample("mastery.group.empty.title", "mastery_group_empty_title", listOf("ja", "ko"), "", { L10n.Mastery.groupEmptyTitle }, mapOf("ja" to "該当する曲がありません", "ko" to "해당하는 곡이 없어요")),
    )

    private fun models0(): List<L10nCatalogSample> = listOf(
        L10nCatalogSample("models.timeline_lane.live", "models_timeline_lane_live", listOf("ja", "ko"), "", { L10n.Models.timelineLaneLive }, mapOf("ja" to "ライブ", "ko" to "라이브")),
    )

    private fun mypage0(): List<L10nCatalogSample> = listOf(
        L10nCatalogSample("mypage.attended.title", "mypage_attended_title", listOf("ja", "ko"), "", { L10n.Mypage.attendedTitle }, mapOf("ja" to "参加したライブ", "ko" to "참가한 라이브")),
    )

    private fun nav0(): List<L10nCatalogSample> = listOf(
        L10nCatalogSample("nav.destination.call_guide", "nav_destination_call_guide", listOf("ja", "ko"), "", { L10n.Nav.destinationCallGuide }, mapOf("ja" to "コールガイド", "ko" to "콜 가이드")),
        L10nCatalogSample("nav.destination.chat", "nav_destination_chat", listOf("ja", "ko"), "", { L10n.Nav.destinationChat }, mapOf("ja" to "チャット", "ko" to "채팅")),
        L10nCatalogSample("nav.destination.community_activity", "nav_destination_community_activity", listOf("ja", "ko"), "", { L10n.Nav.destinationCommunityActivity }, mapOf("ja" to "みんなの動き", "ko" to "모두의 활동")),
        L10nCatalogSample("nav.destination.events", "nav_destination_events", listOf("ja", "ko"), "", { L10n.Nav.destinationEvents }, mapOf("ja" to "ライブ", "ko" to "라이브")),
        L10nCatalogSample("nav.destination.games", "nav_destination_games", listOf("ja", "ko"), "", { L10n.Nav.destinationGames }, mapOf("ja" to "クイズ・ゲーム", "ko" to "퀴즈·게임")),
        L10nCatalogSample("nav.destination.idols", "nav_destination_idols", listOf("ja", "ko"), "", { L10n.Nav.destinationIdols }, mapOf("ja" to "アイドル", "ko" to "아이돌")),
        L10nCatalogSample("nav.destination.polls", "nav_destination_polls", listOf("ja", "ko"), "", { L10n.Nav.destinationPolls }, mapOf("ja" to "みんなの投票", "ko" to "모두의 투표")),
        L10nCatalogSample("nav.destination.produce", "nav_destination_produce", listOf("ja", "ko"), "", { L10n.Nav.destinationProduce }, mapOf("ja" to "Pデスク", "ko" to "P 데스크")),
        L10nCatalogSample("nav.destination.schedule", "nav_destination_schedule", listOf("ja", "ko"), "", { L10n.Nav.destinationSchedule }, mapOf("ja" to "スケジュール", "ko" to "스케줄")),
        L10nCatalogSample("nav.destination.songs", "nav_destination_songs", listOf("ja", "ko"), "", { L10n.Nav.destinationSongs }, mapOf("ja" to "楽曲", "ko" to "곡")),
        L10nCatalogSample("nav.destination.stats", "nav_destination_stats", listOf("ja", "ko"), "", { L10n.Nav.destinationStats }, mapOf("ja" to "調べる", "ko" to "찾아보기")),
        L10nCatalogSample("nav.destination.tag_activity", "nav_destination_tag_activity", listOf("ja", "ko"), "", { L10n.Nav.destinationTagActivity }, mapOf("ja" to "タグの動き", "ko" to "태그 동향")),
        L10nCatalogSample("nav.destination.timeline", "nav_destination_timeline", listOf("ja", "ko"), "", { L10n.Nav.destinationTimeline }, mapOf("ja" to "年表", "ko" to "연표")),
        L10nCatalogSample("nav.unread.a11y", "nav_unread_a11y", listOf("ja", "ko"), "label=かな カナ1, count=2026", { L10n.Nav.unreadA11y(label = "かな カナ1", count = 2026) }, mapOf("ja" to "かな カナ1 (未読 2026 件)", "ko" to "かな カナ1 (안 읽음 2026건)")),
    )

    private fun notes0(): List<L10nCatalogSample> = listOf(
        L10nCatalogSample("notes.editor.kind", "notes_editor_kind", listOf("ja", "ko"), "", { L10n.Notes.editorKind }, mapOf("ja" to "種類", "ko" to "종류")),
    )

    private fun polls0(): List<L10nCatalogSample> = listOf(
        L10nCatalogSample("polls.comment.delete_failed", "polls_comment_delete_failed", listOf("ja", "ko"), "", { L10n.Polls.commentDeleteFailed }, mapOf("ja" to "消せませんでした。時間をおいてもう一度試してください", "ko" to "지우지 못했어요. 잠시 후 다시 시도해 주세요")),
        L10nCatalogSample("polls.comment.like_failed", "polls_comment_like_failed", listOf("ja", "ko"), "", { L10n.Polls.commentLikeFailed }, mapOf("ja" to "♥ を付けられませんでした。時間をおいてもう一度試してください", "ko" to "♥를 누르지 못했어요. 잠시 후 다시 시도해 주세요")),
        L10nCatalogSample("polls.comment.offline", "polls_comment_offline", listOf("ja", "ko"), "", { L10n.Polls.commentOffline }, mapOf("ja" to "通信できませんでした。電波のよい所でもう一度送ってください", "ko" to "연결하지 못했어요. 통신이 잘되는 곳에서 다시 보내 주세요")),
        L10nCatalogSample("polls.comment.report_failed", "polls_comment_report_failed", listOf("ja", "ko"), "", { L10n.Polls.commentReportFailed }, mapOf("ja" to "通報できませんでした", "ko" to "신고하지 못했어요")),
        L10nCatalogSample("polls.comment.report_failed_retry", "polls_comment_report_failed_retry", listOf("ja", "ko"), "", { L10n.Polls.commentReportFailedRetry }, mapOf("ja" to "通報できませんでした。時間をおいてもう一度試してください", "ko" to "신고하지 못했어요. 잠시 후 다시 시도해 주세요")),
        L10nCatalogSample("polls.comment.send_failed", "polls_comment_send_failed", listOf("ja", "ko"), "", { L10n.Polls.commentSendFailed }, mapOf("ja" to "送れませんでした", "ko" to "보내지 못했어요")),
        L10nCatalogSample("polls.comment.voted_for", "polls_comment_voted_for", listOf("ja", "ko"), "", { L10n.Polls.commentVotedFor }, mapOf("ja" to "投票先", "ko" to "투표한 후보")),
        L10nCatalogSample("polls.create.add_candidate", "polls_create_add_candidate", listOf("ja", "ko"), "", { L10n.Polls.createAddCandidate }, mapOf("ja" to "候補を追加", "ko" to "후보 추가")),
        L10nCatalogSample("polls.create.candidates", "polls_create_candidates", listOf("ja", "ko"), "", { L10n.Polls.createCandidates }, mapOf("ja" to "投票候補", "ko" to "투표 후보")),
        L10nCatalogSample("polls.create.days", "polls_create_days", listOf("ja", "ko"), "count=1", { L10n.Polls.createDays(count = 1) }, mapOf("ja" to "1日間", "ko" to "1일")),
        L10nCatalogSample("polls.create.days", "polls_create_days", listOf("ja", "ko"), "count=3", { L10n.Polls.createDays(count = 3) }, mapOf("ja" to "3日間", "ko" to "3일")),
        L10nCatalogSample("polls.create.days", "polls_create_days", listOf("ja", "ko"), "count=1234", { L10n.Polls.createDays(count = 1234) }, mapOf("ja" to "1,234日間", "ko" to "1,234일")),
        L10nCatalogSample("polls.create.failed", "polls_create_failed", listOf("ja", "ko"), "", { L10n.Polls.createFailed }, mapOf("ja" to "作成に失敗しました。時間をおいて再試行してください。", "ko" to "만들지 못했어요. 잠시 후 다시 시도해 주세요.")),
        L10nCatalogSample("polls.create.field_title", "polls_create_field_title", listOf("ja", "ko"), "", { L10n.Polls.createFieldTitle }, mapOf("ja" to "タイトル", "ko" to "제목")),
        L10nCatalogSample("polls.create.hide_rank_note", "polls_create_hide_rank_note", listOf("ja", "ko"), "", { L10n.Polls.createHideRankNote }, mapOf("ja" to "伏せると、締切まで票数と順位が誰にも見えません。", "ko" to "숨기면 마감 때까지 득표수와 순위가 아무에게도 보이지 않아요.")),
        L10nCatalogSample("polls.create.intro", "polls_create_intro", listOf("ja", "ko"), "max=2026", { L10n.Polls.createIntro(max = 2026) }, mapOf("ja" to "お題を作って、みんなに推しを投票してもらおう。期間中は誰でも2026票まで投票できます。", "ko" to "주제를 만들고 모두에게 최애를 투표받아 보세요. 기간 중에는 누구나 2026표까지 투표할 수 있어요.")),
        L10nCatalogSample("polls.create.need_two", "polls_create_need_two", listOf("ja", "ko"), "", { L10n.Polls.createNeedTwo }, mapOf("ja" to "候補は2件以上必要です。", "ko" to "후보는 2개 이상 필요해요.")),
        L10nCatalogSample("polls.create.period", "polls_create_period", listOf("ja", "ko"), "", { L10n.Polls.createPeriod }, mapOf("ja" to "募集期間", "ko" to "투표 기간")),
        L10nCatalogSample("polls.create.pick_one", "polls_create_pick_one", listOf("ja", "ko"), "", { L10n.Polls.createPickOne }, mapOf("ja" to "1つ選んでください", "ko" to "하나를 골라 주세요")),
        L10nCatalogSample("polls.create.pick_some", "polls_create_pick_some", listOf("ja", "ko"), "", { L10n.Polls.createPickSome }, mapOf("ja" to "1つ以上選択してください", "ko" to "하나 이상 골라 주세요")),
        L10nCatalogSample("polls.create.rank", "polls_create_rank", listOf("ja", "ko"), "", { L10n.Polls.createRank }, mapOf("ja" to "順位", "ko" to "순위")),
        L10nCatalogSample("polls.create.sample_kind", "polls_create_sample_kind", listOf("ja", "ko"), "", { L10n.Polls.createSampleKind }, mapOf("ja" to "種類を選ぶと、ここに出ます", "ko" to "종류를 고르면 여기에 표시돼요")),
        L10nCatalogSample("polls.create.sample_title", "polls_create_sample_title", listOf("ja", "ko"), "", { L10n.Polls.createSampleTitle }, mapOf("ja" to "お題のタイトル", "ko" to "주제 제목")),
        L10nCatalogSample("polls.create.scope_all_note", "polls_create_scope_all_note", listOf("ja", "ko"), "target=かな カナ1", { L10n.Polls.createScopeAllNote(target = "かな カナ1") }, mapOf("ja" to "全かな カナ1から自由に投票できます。", "ko" to "모든 かな カナ1에 자유롭게 투표할 수 있어요.")),
        L10nCatalogSample("polls.create.scope_manual", "polls_create_scope_manual", listOf("ja", "ko"), "", { L10n.Polls.createScopeManual }, mapOf("ja" to "候補指定", "ko" to "후보 지정")),
        L10nCatalogSample("polls.create.selected_count", "polls_create_selected_count", listOf("ja", "ko"), "count=1", { L10n.Polls.createSelectedCount(count = 1) }, mapOf("ja" to "1件選択中", "ko" to "1개 선택 중")),
        L10nCatalogSample("polls.create.selected_count", "polls_create_selected_count", listOf("ja", "ko"), "count=3", { L10n.Polls.createSelectedCount(count = 3) }, mapOf("ja" to "3件選択中", "ko" to "3개 선택 중")),
        L10nCatalogSample("polls.create.selected_count", "polls_create_selected_count", listOf("ja", "ko"), "count=1234", { L10n.Polls.createSelectedCount(count = 1234) }, mapOf("ja" to "1,234件選択中", "ko" to "1,234개 선택 중")),
        L10nCatalogSample("polls.create.subject", "polls_create_subject", listOf("ja", "ko"), "", { L10n.Polls.createSubject }, mapOf("ja" to "主役", "ko" to "주인공")),
        L10nCatalogSample("polls.create.subject_none", "polls_create_subject_none", listOf("ja", "ko"), "", { L10n.Polls.createSubjectNone }, mapOf("ja" to "選ばない", "ko" to "고르지 않음")),
        L10nCatalogSample("polls.create.subject_remove", "polls_create_subject_remove", listOf("ja", "ko"), "", { L10n.Polls.createSubjectRemove }, mapOf("ja" to "主役を外す", "ko" to "주인공 빼기")),
        L10nCatalogSample("polls.create.target", "polls_create_target", listOf("ja", "ko"), "", { L10n.Polls.createTarget }, mapOf("ja" to "投票対象", "ko" to "투표 대상")),
        L10nCatalogSample("polls.create.target_hint", "polls_create_target_hint", listOf("ja", "ko"), "", { L10n.Polls.createTargetHint }, mapOf("ja" to "何に投票してもらうか選んでください", "ko" to "무엇에 투표받을지 골라 주세요")),
        L10nCatalogSample("polls.create.title", "polls_create_title", listOf("ja", "ko"), "", { L10n.Polls.createTitle }, mapOf("ja" to "お題を投稿", "ko" to "주제 올리기")),
        L10nCatalogSample("polls.create.title_prompt", "polls_create_title_prompt", listOf("ja", "ko"), "", { L10n.Polls.createTitlePrompt }, mapOf("ja" to "例: 夏に聴きたい曲は？", "ko" to "예: 여름에 듣고 싶은 곡은?")),
        L10nCatalogSample("polls.delete.a11y", "polls_delete_a11y", listOf("ja", "ko"), "", { L10n.Polls.deleteA11y }, mapOf("ja" to "このお題を削除", "ko" to "이 주제 삭제")),
        L10nCatalogSample("polls.delete.confirm", "polls_delete_confirm", listOf("ja", "ko"), "", { L10n.Polls.deleteConfirm }, mapOf("ja" to "このお題を削除しますか？", "ko" to "이 주제를 삭제할까요?")),
        L10nCatalogSample("polls.delete.failed", "polls_delete_failed", listOf("ja", "ko"), "", { L10n.Polls.deleteFailed }, mapOf("ja" to "削除に失敗しました。時間をおいて再試行してください。", "ko" to "삭제하지 못했어요. 잠시 후 다시 시도해 주세요.")),
        L10nCatalogSample("polls.delete.message", "polls_delete_message", listOf("ja", "ko"), "", { L10n.Polls.deleteMessage }, mapOf("ja" to "ランキング・投票データも一緒に削除され、元に戻せません。", "ko" to "랭킹과 투표 데이터도 함께 삭제되고 되돌릴 수 없어요.")),
        L10nCatalogSample("polls.deleted", "polls_deleted", listOf("ja", "ko"), "", { L10n.Polls.deleted }, mapOf("ja" to "(削除済み)", "ko" to "(삭제됨)")),
        L10nCatalogSample("polls.detail.candidates", "polls_detail_candidates", listOf("ja", "ko"), "", { L10n.Polls.detailCandidates }, mapOf("ja" to "候補", "ko" to "후보")),
        L10nCatalogSample("polls.detail.deadline", "polls_detail_deadline", listOf("ja", "ko"), "", { L10n.Polls.detailDeadline }, mapOf("ja" to "締切", "ko" to "마감")),
        L10nCatalogSample("polls.detail.empty.message", "polls_detail_empty_message", listOf("ja", "ko"), "", { L10n.Polls.detailEmptyMessage }, mapOf("ja" to "最初の一票を入れましょう！", "ko" to "첫 표를 던져 보세요!")),
        L10nCatalogSample("polls.detail.empty.title", "polls_detail_empty_title", listOf("ja", "ko"), "", { L10n.Polls.detailEmptyTitle }, mapOf("ja" to "まだ票がありません", "ko" to "아직 표가 없어요")),
        L10nCatalogSample("polls.detail.hidden_note", "polls_detail_hidden_note", listOf("ja", "ko"), "", { L10n.Polls.detailHiddenNote }, mapOf("ja" to "締切まで票数と順位は伏せてあります。", "ko" to "마감 때까지 득표수와 순위는 숨겨져 있어요.")),
        L10nCatalogSample("polls.detail.my_votes", "polls_detail_my_votes", listOf("ja", "ko"), "votes=2026, max=2026", { L10n.Polls.detailMyVotes(votes = 2026, max = 2026) }, mapOf("ja" to "あなたの投票 2026/2026", "ko" to "내 투표 2026/2026")),
        L10nCatalogSample("polls.detail.rank_from", "polls_detail_rank_from", listOf("ja", "ko"), "rank=2026", { L10n.Polls.detailRankFrom(rank = 2026) }, mapOf("ja" to "2026 位から", "ko" to "2026위부터")),
        L10nCatalogSample("polls.detail.ranking", "polls_detail_ranking", listOf("ja", "ko"), "", { L10n.Polls.detailRanking }, mapOf("ja" to "ランキング", "ko" to "랭킹")),
        L10nCatalogSample("polls.detail.share_image", "polls_detail_share_image", listOf("ja", "ko"), "", { L10n.Polls.detailShareImage }, mapOf("ja" to "画像でシェア", "ko" to "이미지로 공유")),
        L10nCatalogSample("polls.detail.sign_in", "polls_detail_sign_in", listOf("ja", "ko"), "", { L10n.Polls.detailSignIn }, mapOf("ja" to "投票にはログインが必要です", "ko" to "투표하려면 로그인해야 해요")),
        L10nCatalogSample("polls.detail.subject", "polls_detail_subject", listOf("ja", "ko"), "kind=かな カナ1", { L10n.Polls.detailSubject(kind = "かな カナ1") }, mapOf("ja" to "主役 · かな カナ1", "ko" to "주인공 · かな カナ1")),
        L10nCatalogSample("polls.detail.tab_brand", "polls_detail_tab_brand", listOf("ja", "ko"), "", { L10n.Polls.detailTabBrand }, mapOf("ja" to "ブランド別", "ko" to "브랜드별")),
        L10nCatalogSample("polls.detail.tab_overall", "polls_detail_tab_overall", listOf("ja", "ko"), "", { L10n.Polls.detailTabOverall }, mapOf("ja" to "全体", "ko" to "전체")),
        L10nCatalogSample("polls.detail.voters", "polls_detail_voters", listOf("ja", "ko"), "", { L10n.Polls.detailVoters }, mapOf("ja" to "投票した人", "ko" to "투표한 사람")),
        L10nCatalogSample("polls.error.failed", "polls_error_failed", listOf("ja", "ko"), "", { L10n.Polls.errorFailed }, mapOf("ja" to "できませんでした", "ko" to "처리하지 못했어요")),
        L10nCatalogSample("polls.error.unvote_failed", "polls_error_unvote_failed", listOf("ja", "ko"), "", { L10n.Polls.errorUnvoteFailed }, mapOf("ja" to "取消できませんでした", "ko" to "취소하지 못했어요")),
        L10nCatalogSample("polls.hide_rank", "polls_hide_rank", listOf("ja", "ko"), "", { L10n.Polls.hideRank }, mapOf("ja" to "締切まで順位を伏せる", "ko" to "마감까지 순위 숨기기")),
        L10nCatalogSample("polls.list.active", "polls_list_active", listOf("ja", "ko"), "", { L10n.Polls.listActive }, mapOf("ja" to "開催中のお題", "ko" to "진행 중인 주제")),
        L10nCatalogSample("polls.list.category_all", "polls_list_category_all", listOf("ja", "ko"), "", { L10n.Polls.listCategoryAll }, mapOf("ja" to "すべてのカテゴリ", "ko" to "모든 카테고리")),
        L10nCatalogSample("polls.list.create", "polls_list_create", listOf("ja", "ko"), "", { L10n.Polls.listCreate }, mapOf("ja" to "お題を作成", "ko" to "주제 만들기")),
        L10nCatalogSample("polls.list.empty_active.message", "polls_list_empty_active_message", listOf("ja", "ko"), "", { L10n.Polls.listEmptyActiveMessage }, mapOf("ja" to "右上の「＋」から新しいお題を投稿できます。", "ko" to "오른쪽 위 “+”에서 새 주제를 게시할 수 있어요.")),
        L10nCatalogSample("polls.list.empty_ended.title", "polls_list_empty_ended_title", listOf("ja", "ko"), "", { L10n.Polls.listEmptyEndedTitle }, mapOf("ja" to "終了したお題がありません", "ko" to "종료된 주제가 없어요")),
        L10nCatalogSample("polls.list.ended", "polls_list_ended", listOf("ja", "ko"), "", { L10n.Polls.listEnded }, mapOf("ja" to "終了したお題", "ko" to "종료된 주제")),
        L10nCatalogSample("polls.list.kind_all", "polls_list_kind_all", listOf("ja", "ko"), "", { L10n.Polls.listKindAll }, mapOf("ja" to "すべての種類", "ko" to "모든 종류")),
        L10nCatalogSample("polls.list.my_pick", "polls_list_my_pick", listOf("ja", "ko"), "", { L10n.Polls.listMyPick }, mapOf("ja" to "担当のお題", "ko" to "담당 관련 주제")),
        L10nCatalogSample("polls.list.tab_active", "polls_list_tab_active", listOf("ja", "ko"), "", { L10n.Polls.listTabActive }, mapOf("ja" to "開催中", "ko" to "진행 중")),
        L10nCatalogSample("polls.list.total_votes", "polls_list_total_votes", listOf("ja", "ko"), "count=1", { L10n.Polls.listTotalVotes(count = 1) }, mapOf("ja" to "計1票", "ko" to "총 1표")),
        L10nCatalogSample("polls.list.total_votes", "polls_list_total_votes", listOf("ja", "ko"), "count=3", { L10n.Polls.listTotalVotes(count = 3) }, mapOf("ja" to "計3票", "ko" to "총 3표")),
        L10nCatalogSample("polls.list.total_votes", "polls_list_total_votes", listOf("ja", "ko"), "count=1234", { L10n.Polls.listTotalVotes(count = 1234) }, mapOf("ja" to "計1,234票", "ko" to "총 1,234표")),
        L10nCatalogSample("polls.list.winner_votes", "polls_list_winner_votes", listOf("ja", "ko"), "name=かな カナ1, votes=2026", { L10n.Polls.listWinnerVotes(name = "かな カナ1", votes = 2026) }, mapOf("ja" to "1位 かな カナ1 · 2026票", "ko" to "1위 かな カナ1 · 2026표")),
        L10nCatalogSample("polls.live.all_events", "polls_live_all_events", listOf("ja", "ko"), "", { L10n.Polls.liveAllEvents }, mapOf("ja" to "すべてのライブ", "ko" to "모든 라이브")),
        L10nCatalogSample("polls.live.all_shows", "polls_live_all_shows", listOf("ja", "ko"), "", { L10n.Polls.liveAllShows }, mapOf("ja" to "すべての公演", "ko" to "모든 공연")),
        L10nCatalogSample("polls.live.search_events", "polls_live_search_events", listOf("ja", "ko"), "", { L10n.Polls.liveSearchEvents }, mapOf("ja" to "ライブ名・会場で検索", "ko" to "라이브명·공연장으로 검색")),
        L10nCatalogSample("polls.live.search_shows", "polls_live_search_shows", listOf("ja", "ko"), "", { L10n.Polls.liveSearchShows }, mapOf("ja" to "公演名・ライブ名・会場で検索", "ko" to "공연명·라이브명·공연장으로 검색")),
        L10nCatalogSample("polls.my_votes.empty.message", "polls_my_votes_empty_message", listOf("ja", "ko"), "", { L10n.Polls.myVotesEmptyMessage }, mapOf("ja" to "みんなの投票でお題に投票すると、ここに履歴が残ります", "ko" to "모두의 투표에서 주제에 투표하면 여기에 기록이 남아요")),
        L10nCatalogSample("polls.my_votes.empty.title", "polls_my_votes_empty_title", listOf("ja", "ko"), "", { L10n.Polls.myVotesEmptyTitle }, mapOf("ja" to "まだ投票していません", "ko" to "아직 투표하지 않았어요")),
        L10nCatalogSample("polls.my_votes.title", "polls_my_votes_title", listOf("ja", "ko"), "", { L10n.Polls.myVotesTitle }, mapOf("ja" to "マイ投票", "ko" to "내 투표")),
        L10nCatalogSample("polls.pair", "polls_pair", listOf("ja", "ko"), "", { L10n.Polls.pair }, mapOf("ja" to "ペア", "ko" to "페어")),
        L10nCatalogSample("polls.performance.empty", "polls_performance_empty", listOf("ja", "ko"), "", { L10n.Polls.performanceEmpty }, mapOf("ja" to "まだ披露がありません", "ko" to "아직 공연 기록이 없어요")),
        L10nCatalogSample("polls.performance.section", "polls_performance_section", listOf("ja", "ko"), "title=かな カナ1", { L10n.Polls.performanceSection(title = "かな カナ1") }, mapOf("ja" to "かな カナ1 の披露", "ko" to "かな カナ1 공연 기록")),
        L10nCatalogSample("polls.result_share.image.a11y", "polls_result_share_image_a11y", listOf("ja", "ko"), "label=かな カナ1", { L10n.Polls.resultShareImageA11y(label = "かな カナ1") }, mapOf("ja" to "かな カナ1 の画像", "ko" to "かな カナ1 이미지")),
        L10nCatalogSample("polls.result_share.voted_for", "polls_result_share_voted_for", listOf("ja", "ko"), "name=かな カナ1", { L10n.Polls.resultShareVotedFor(name = "かな カナ1") }, mapOf("ja" to "・ かな カナ1に投票", "ko" to "· かな カナ1 투표")),
        L10nCatalogSample("polls.scope.brand", "polls_scope_brand", listOf("ja", "ko"), "", { L10n.Polls.scopeBrand }, mapOf("ja" to "ブランド限定", "ko" to "브랜드 한정")),
        L10nCatalogSample("polls.scope.brands", "polls_scope_brands", listOf("ja", "ko"), "count=1", { L10n.Polls.scopeBrands(count = 1) }, mapOf("ja" to "ブランド限定×1", "ko" to "브랜드 한정×1")),
        L10nCatalogSample("polls.scope.brands", "polls_scope_brands", listOf("ja", "ko"), "count=3", { L10n.Polls.scopeBrands(count = 3) }, mapOf("ja" to "ブランド限定×3", "ko" to "브랜드 한정×3")),
        L10nCatalogSample("polls.scope.brands", "polls_scope_brands", listOf("ja", "ko"), "count=1234", { L10n.Polls.scopeBrands(count = 1234) }, mapOf("ja" to "ブランド限定×1,234", "ko" to "브랜드 한정×1,234")),
        L10nCatalogSample("polls.scope.manual", "polls_scope_manual", listOf("ja", "ko"), "count=1", { L10n.Polls.scopeManual(count = 1) }, mapOf("ja" to "指定候補1件", "ko" to "지정 후보 1개")),
        L10nCatalogSample("polls.scope.manual", "polls_scope_manual", listOf("ja", "ko"), "count=3", { L10n.Polls.scopeManual(count = 3) }, mapOf("ja" to "指定候補3件", "ko" to "지정 후보 3개")),
        L10nCatalogSample("polls.scope.manual", "polls_scope_manual", listOf("ja", "ko"), "count=1234", { L10n.Polls.scopeManual(count = 1234) }, mapOf("ja" to "指定候補1,234件", "ko" to "지정 후보 1,234개")),
        L10nCatalogSample("polls.subject.action.create", "polls_subject_action_create", listOf("ja", "ko"), "", { L10n.Polls.subjectActionCreate }, mapOf("ja" to "お題", "ko" to "주제")),
        L10nCatalogSample("polls.subject.count", "polls_subject_count", listOf("ja", "ko"), "count=1", { L10n.Polls.subjectCount(count = 1) }, mapOf("ja" to "1件", "ko" to "1건")),
        L10nCatalogSample("polls.subject.count", "polls_subject_count", listOf("ja", "ko"), "count=3", { L10n.Polls.subjectCount(count = 3) }, mapOf("ja" to "3件", "ko" to "3건")),
        L10nCatalogSample("polls.subject.count", "polls_subject_count", listOf("ja", "ko"), "count=1234", { L10n.Polls.subjectCount(count = 1234) }, mapOf("ja" to "1,234件", "ko" to "1,234건")),
        L10nCatalogSample("polls.subject.empty.message", "polls_subject_empty_message", listOf("ja", "ko"), "", { L10n.Polls.subjectEmptyMessage }, mapOf("ja" to "「＋ お題」から最初のお題を作れます。", "ko" to "“+ 주제”에서 첫 주제를 만들 수 있어요.")),
        L10nCatalogSample("polls.subject.empty.title", "polls_subject_empty_title", listOf("ja", "ko"), "", { L10n.Polls.subjectEmptyTitle }, mapOf("ja" to "まだお題がありません", "ko" to "아직 주제가 없어요")),
        L10nCatalogSample("polls.subject.sign_in", "polls_subject_sign_in", listOf("ja", "ko"), "", { L10n.Polls.subjectSignIn }, mapOf("ja" to "お題を作るにはログインが必要です", "ko" to "주제를 만들려면 로그인해야 해요")),
        L10nCatalogSample("polls.subject.title", "polls_subject_title", listOf("ja", "ko"), "", { L10n.Polls.subjectTitle }, mapOf("ja" to "このお題", "ko" to "관련 주제")),
        L10nCatalogSample("polls.unit.items_or_more", "polls_unit_items_or_more", listOf("ja", "ko"), "", { L10n.Polls.unitItemsOrMore }, mapOf("ja" to "件以上", "ko" to "건 이상")),
        L10nCatalogSample("polls.vote.action", "polls_vote_action", listOf("ja", "ko"), "", { L10n.Polls.voteAction }, mapOf("ja" to "投票する", "ko" to "투표하기")),
        L10nCatalogSample("polls.vote.done", "polls_vote_done", listOf("ja", "ko"), "", { L10n.Polls.voteDone }, mapOf("ja" to "投票済み", "ko" to "투표함")),
    )

    private fun polls1(): List<L10nCatalogSample> = listOf(
        L10nCatalogSample("polls.vote.noun", "polls_vote_noun", listOf("ja", "ko"), "", { L10n.Polls.voteNoun }, mapOf("ja" to "投票", "ko" to "투표")),
        L10nCatalogSample("polls.vote.undo", "polls_vote_undo", listOf("ja", "ko"), "", { L10n.Polls.voteUndo }, mapOf("ja" to "投票を取消", "ko" to "투표 취소")),
        L10nCatalogSample("polls.vote_share.title", "polls_vote_share_title", listOf("ja", "ko"), "", { L10n.Polls.voteShareTitle }, mapOf("ja" to "投票をシェア", "ko" to "투표 공유")),
    )

    private fun songs0(): List<L10nCatalogSample> = listOf(
        L10nCatalogSample("songs.filter.by_tag", "songs_filter_by_tag", listOf("ja", "ko"), "", { L10n.Songs.filterByTag }, mapOf("ja" to "タグで絞り込み", "ko" to "태그로 필터")),
    )

    private fun units0(): List<L10nCatalogSample> = listOf(
        L10nCatalogSample("units.detail.calls.direction", "units_detail_calls_direction", listOf("ja", "ko"), "", { L10n.Units.detailCallsDirection }, mapOf("ja" to "行の人 → 列の人", "ko" to "왼쪽 사람 → 위쪽 사람")),
        L10nCatalogSample("units.detail.calls.header", "units_detail_calls_header", listOf("ja", "ko"), "", { L10n.Units.detailCallsHeader }, mapOf("ja" to "誰が誰をどう呼ぶか", "ko" to "누가 누구를 어떻게 부르는지")),
        L10nCatalogSample("units.detail.calls.source", "units_detail_calls_source", listOf("ja", "ko"), "", { L10n.Units.detailCallsSource }, mapOf("ja" to "呼び方はニコニコ大百科の呼称表・im@sparql (MIT License) などから。", "ko" to "호칭 출처: 니코니코 대백과의 호칭표, im@sparql (MIT License) 등")),
        L10nCatalogSample("units.detail.community.login_dialog", "units_detail_community_login_dialog", listOf("ja", "ko"), "", { L10n.Units.detailCommunityLoginDialog }, mapOf("ja" to "タグ付け・投票にはログインが必要です。", "ko" to "태그를 달거나 투표하려면 로그인해야 해요.")),
        L10nCatalogSample("units.detail.community.login_prompt", "units_detail_community_login_prompt", listOf("ja", "ko"), "", { L10n.Units.detailCommunityLoginPrompt }, mapOf("ja" to "タグ付け・投票にはログインが必要です", "ko" to "태그를 달거나 투표하려면 로그인해야 해요")),
        L10nCatalogSample("units.detail.copy.name", "units_detail_copy_name", listOf("ja", "ko"), "", { L10n.Units.detailCopyName }, mapOf("ja" to "ユニット名をコピー", "ko" to "유닛 이름 복사")),
        L10nCatalogSample("units.detail.copy.name_alt", "units_detail_copy_name_alt", listOf("ja", "ko"), "", { L10n.Units.detailCopyNameAlt }, mapOf("ja" to "別名をコピー", "ko" to "다른 이름 복사")),
        L10nCatalogSample("units.detail.load_error.message", "units_detail_load_error_message", listOf("ja", "ko"), "", { L10n.Units.detailLoadErrorMessage }, mapOf("ja" to "読み込みに失敗しました。通信状況を確認してもう一度お試しください。", "ko" to "불러오지 못했어요. 통신 상태를 확인하고 다시 시도해 주세요.")),
        L10nCatalogSample("units.detail.load_error.title", "units_detail_load_error_title", listOf("ja", "ko"), "", { L10n.Units.detailLoadErrorTitle }, mapOf("ja" to "読み込みに失敗しました", "ko" to "불러오지 못했어요")),
        L10nCatalogSample("units.detail.members.empty.title_android", "units_detail_members_empty_title_android", listOf("ja", "ko"), "", { L10n.Units.detailMembersEmptyTitleAndroid }, mapOf("ja" to "メンバー情報がありません", "ko" to "멤버 정보가 없어요")),
        L10nCatalogSample("units.detail.members.header", "units_detail_members_header", listOf("ja", "ko"), "", { L10n.Units.detailMembersHeader }, mapOf("ja" to "メンバー", "ko" to "멤버")),
        L10nCatalogSample("units.detail.not_found.message", "units_detail_not_found_message", listOf("ja", "ko"), "", { L10n.Units.detailNotFoundMessage }, mapOf("ja" to "ユニットが見つかりませんでした。", "ko" to "유닛을 찾지 못했어요.")),
        L10nCatalogSample("units.detail.personal_tags.action.remove", "units_detail_personal_tags_action_remove", listOf("ja", "ko"), "", { L10n.Units.detailPersonalTagsActionRemove }, mapOf("ja" to "マイタグを削除", "ko" to "마이 태그 삭제")),
        L10nCatalogSample("units.detail.personal_tags.add.a11y", "units_detail_personal_tags_add_a11y", listOf("ja", "ko"), "", { L10n.Units.detailPersonalTagsAddA11y }, mapOf("ja" to "マイタグを追加", "ko" to "마이 태그 추가")),
        L10nCatalogSample("units.detail.personal_tags.caption", "units_detail_personal_tags_caption", listOf("ja", "ko"), "", { L10n.Units.detailPersonalTagsCaption }, mapOf("ja" to "自分だけに表示されます (コミュニティには公開されません)", "ko" to "나에게만 보여요 (커뮤니티에는 공개되지 않아요)")),
        L10nCatalogSample("units.detail.personal_tags.empty", "units_detail_personal_tags_empty", listOf("ja", "ko"), "", { L10n.Units.detailPersonalTagsEmpty }, mapOf("ja" to "マイタグはまだありません", "ko" to "아직 마이 태그가 없어요")),
        L10nCatalogSample("units.detail.personal_tags.header", "units_detail_personal_tags_header", listOf("ja", "ko"), "", { L10n.Units.detailPersonalTagsHeader }, mapOf("ja" to "マイタグ", "ko" to "마이 태그")),
        L10nCatalogSample("units.detail.personal_tags.placeholder", "units_detail_personal_tags_placeholder", listOf("ja", "ko"), "", { L10n.Units.detailPersonalTagsPlaceholder }, mapOf("ja" to "マイタグを追加 (例: 聞いた)", "ko" to "마이 태그 추가 (예: 들었음)")),
        L10nCatalogSample("units.detail.personal_tags.remove_hint", "units_detail_personal_tags_remove_hint", listOf("ja", "ko"), "", { L10n.Units.detailPersonalTagsRemoveHint }, mapOf("ja" to "長押しで削除", "ko" to "길게 눌러 삭제")),
        L10nCatalogSample("units.detail.similar.header", "units_detail_similar_header", listOf("ja", "ko"), "", { L10n.Units.detailSimilarHeader }, mapOf("ja" to "タグが似ているユニット", "ko" to "태그가 비슷한 유닛")),
        L10nCatalogSample("units.detail.songs.empty.title", "units_detail_songs_empty_title", listOf("ja", "ko"), "", { L10n.Units.detailSongsEmptyTitle }, mapOf("ja" to "楽曲がありません", "ko" to "곡이 없어요")),
        L10nCatalogSample("units.detail.songs.header", "units_detail_songs_header", listOf("ja", "ko"), "", { L10n.Units.detailSongsHeader }, mapOf("ja" to "楽曲", "ko" to "곡")),
        L10nCatalogSample("units.detail.tab.calls", "units_detail_tab_calls", listOf("ja", "ko"), "", { L10n.Units.detailTabCalls }, mapOf("ja" to "呼称表", "ko" to "호칭표")),
        L10nCatalogSample("units.detail.tab.community", "units_detail_tab_community", listOf("ja", "ko"), "", { L10n.Units.detailTabCommunity }, mapOf("ja" to "コミュニティ", "ko" to "커뮤니티")),
        L10nCatalogSample("units.detail.tab.members", "units_detail_tab_members", listOf("ja", "ko"), "", { L10n.Units.detailTabMembers }, mapOf("ja" to "メンバー", "ko" to "멤버")),
        L10nCatalogSample("units.detail.tab.songs", "units_detail_tab_songs", listOf("ja", "ko"), "", { L10n.Units.detailTabSongs }, mapOf("ja" to "楽曲", "ko" to "곡")),
        L10nCatalogSample("units.detail.tags.action.add", "units_detail_tags_action_add", listOf("ja", "ko"), "", { L10n.Units.detailTagsActionAdd }, mapOf("ja" to "タグを追加", "ko" to "태그 추가")),
        L10nCatalogSample("units.detail.tags.empty.title", "units_detail_tags_empty_title", listOf("ja", "ko"), "", { L10n.Units.detailTagsEmptyTitle }, mapOf("ja" to "タグはまだありません", "ko" to "아직 태그가 없어요")),
        L10nCatalogSample("units.detail.tags.header", "units_detail_tags_header", listOf("ja", "ko"), "", { L10n.Units.detailTagsHeader }, mapOf("ja" to "タグ", "ko" to "태그")),
        L10nCatalogSample("units.list.empty.message", "units_list_empty_message", listOf("ja", "ko"), "", { L10n.Units.listEmptyMessage }, mapOf("ja" to "登録されているユニットがまだありません。", "ko" to "등록된 유닛이 아직 없어요.")),
        L10nCatalogSample("units.list.empty.title", "units_list_empty_title", listOf("ja", "ko"), "", { L10n.Units.listEmptyTitle }, mapOf("ja" to "ユニットがありません", "ko" to "유닛이 없어요")),
        L10nCatalogSample("units.list.filter_empty.message_android", "units_list_filter_empty_message_android", listOf("ja", "ko"), "query=かな カナ1", { L10n.Units.listFilterEmptyMessageAndroid(query = "かな カナ1") }, mapOf("ja" to "「かな カナ1」に一致するユニットはいません。", "ko" to "“かな カナ1”에 해당하는 유닛이 없어요.")),
        L10nCatalogSample("units.list.filter_empty.title_android", "units_list_filter_empty_title_android", listOf("ja", "ko"), "", { L10n.Units.listFilterEmptyTitleAndroid }, mapOf("ja" to "見つかりませんでした", "ko" to "찾지 못했어요")),
        L10nCatalogSample("units.list.name_filter.prompt", "units_list_name_filter_prompt", listOf("ja", "ko"), "", { L10n.Units.listNameFilterPrompt }, mapOf("ja" to "ユニット名で絞り込み", "ko" to "유닛 이름으로 찾기")),
        L10nCatalogSample("units.list.view_mode.grid.a11y", "units_list_view_mode_grid_a11y", listOf("ja", "ko"), "", { L10n.Units.listViewModeGridA11y }, mapOf("ja" to "グリッド表示", "ko" to "그리드로 보기")),
        L10nCatalogSample("units.list.view_mode.list.a11y", "units_list_view_mode_list_a11y", listOf("ja", "ko"), "", { L10n.Units.listViewModeListA11y }, mapOf("ja" to "リスト表示", "ko" to "목록으로 보기")),
    )
}
