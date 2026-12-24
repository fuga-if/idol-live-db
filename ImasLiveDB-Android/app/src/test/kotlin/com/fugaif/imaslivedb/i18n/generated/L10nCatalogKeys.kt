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
        get() = common0() + i18n0() + units0()

    private fun common0(): List<L10nCatalogSample> = listOf(
        L10nCatalogSample("common.action.back", "common_action_back", listOf("ja", "ko"), "", { L10n.Common.actionBack }, mapOf("ja" to "戻る", "ko" to "뒤로")),
        L10nCatalogSample("common.action.collapse", "common_action_collapse", listOf("ja", "ko"), "", { L10n.Common.actionCollapse }, mapOf("ja" to "折りたたむ", "ko" to "접기")),
        L10nCatalogSample("common.action.expand", "common_action_expand", listOf("ja", "ko"), "", { L10n.Common.actionExpand }, mapOf("ja" to "展開", "ko" to "펼치기")),
        L10nCatalogSample("common.action.retry", "common_action_retry", listOf("ja", "ko"), "", { L10n.Common.actionRetry }, mapOf("ja" to "再試行", "ko" to "다시 시도")),
        L10nCatalogSample("common.state.collapsed", "common_state_collapsed", listOf("ja", "ko"), "", { L10n.Common.stateCollapsed }, mapOf("ja" to "折りたたみ中", "ko" to "접힘")),
        L10nCatalogSample("common.state.expanded", "common_state_expanded", listOf("ja", "ko"), "", { L10n.Common.stateExpanded }, mapOf("ja" to "展開中", "ko" to "펼쳐짐")),
    )

    private fun i18n0(): List<L10nCatalogSample> = listOf(
        L10nCatalogSample("i18n.language_tag", "i18n_language_tag", listOf("ja", "ko"), "", { L10n.I18n.languageTag }, mapOf("ja" to "ja", "ko" to "ko")),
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
    )
}
