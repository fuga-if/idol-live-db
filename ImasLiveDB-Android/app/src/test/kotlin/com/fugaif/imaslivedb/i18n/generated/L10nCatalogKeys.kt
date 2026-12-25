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
        get() = articles0() + common0() + i18n0() + idols0() + nav0() + polls0() + units0()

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

    private fun common0(): List<L10nCatalogSample> = listOf(
        L10nCatalogSample("common.action.back", "common_action_back", listOf("ja", "ko"), "", { L10n.Common.actionBack }, mapOf("ja" to "戻る", "ko" to "뒤로")),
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
        L10nCatalogSample("common.sign_in_prompt.message", "common_sign_in_prompt_message", listOf("ja", "ko"), "", { L10n.Common.signInPromptMessage }, mapOf("ja" to "投稿・投票にはログインが必要です", "ko" to "글을 올리거나 투표하려면 로그인해야 해요")),
        L10nCatalogSample("common.state.collapsed", "common_state_collapsed", listOf("ja", "ko"), "", { L10n.Common.stateCollapsed }, mapOf("ja" to "折りたたみ中", "ko" to "접힘")),
        L10nCatalogSample("common.state.expanded", "common_state_expanded", listOf("ja", "ko"), "", { L10n.Common.stateExpanded }, mapOf("ja" to "展開中", "ko" to "펼쳐짐")),
    )

    private fun i18n0(): List<L10nCatalogSample> = listOf(
        L10nCatalogSample("i18n.language_tag", "i18n_language_tag", listOf("ja", "ko"), "", { L10n.I18n.languageTag }, mapOf("ja" to "ja", "ko" to "ko")),
    )

    private fun idols0(): List<L10nCatalogSample> = listOf(
        L10nCatalogSample("idols.list.tab.idols", "idols_list_tab_idols", listOf("ja", "ko"), "", { L10n.Idols.listTabIdols }, mapOf("ja" to "アイドル", "ko" to "아이돌")),
        L10nCatalogSample("idols.list.tab.units", "idols_list_tab_units", listOf("ja", "ko"), "", { L10n.Idols.listTabUnits }, mapOf("ja" to "ユニット", "ko" to "유닛")),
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

    private fun polls0(): List<L10nCatalogSample> = listOf(
        L10nCatalogSample("polls.subject.action.create", "polls_subject_action_create", listOf("ja", "ko"), "", { L10n.Polls.subjectActionCreate }, mapOf("ja" to "お題", "ko" to "주제")),
        L10nCatalogSample("polls.subject.count", "polls_subject_count", listOf("ja", "ko"), "count=1", { L10n.Polls.subjectCount(count = 1) }, mapOf("ja" to "1件", "ko" to "1건")),
        L10nCatalogSample("polls.subject.count", "polls_subject_count", listOf("ja", "ko"), "count=3", { L10n.Polls.subjectCount(count = 3) }, mapOf("ja" to "3件", "ko" to "3건")),
        L10nCatalogSample("polls.subject.count", "polls_subject_count", listOf("ja", "ko"), "count=1234", { L10n.Polls.subjectCount(count = 1234) }, mapOf("ja" to "1,234件", "ko" to "1,234건")),
        L10nCatalogSample("polls.subject.empty.message", "polls_subject_empty_message", listOf("ja", "ko"), "", { L10n.Polls.subjectEmptyMessage }, mapOf("ja" to "「＋ お題」から最初のお題を作れます。", "ko" to "“+ 주제”에서 첫 주제를 만들 수 있어요.")),
        L10nCatalogSample("polls.subject.empty.title", "polls_subject_empty_title", listOf("ja", "ko"), "", { L10n.Polls.subjectEmptyTitle }, mapOf("ja" to "まだお題がありません", "ko" to "아직 주제가 없어요")),
        L10nCatalogSample("polls.subject.sign_in", "polls_subject_sign_in", listOf("ja", "ko"), "", { L10n.Polls.subjectSignIn }, mapOf("ja" to "お題を作るにはログインが必要です", "ko" to "주제를 만들려면 로그인해야 해요")),
        L10nCatalogSample("polls.subject.title", "polls_subject_title", listOf("ja", "ko"), "", { L10n.Polls.subjectTitle }, mapOf("ja" to "このお題", "ko" to "관련 주제")),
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
