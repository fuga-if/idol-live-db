// 生成物: i18n/catalog/common.json → python3 tools/i18n/i18n.py generate。手で直さない。
package com.fugaif.imaslivedb.i18n.generated

import com.fugaif.imaslivedb.R
import com.fugaif.imaslivedb.i18n.DisplayText

/** i18n/catalog/common.json の文言。L10n.Common から引く (iOS の L10n.Common と同じ名前)。 */
object L10nCommon {
    /** 戻る — 画面左上の戻るボタンの読み上げ (contentDescription)。iOS は OS が出すので Android だけ */
    val actionBack: DisplayText get() = DisplayText.Res(R.string.common_action_back)
    /** キャンセル — やめるボタン */
    val actionCancel: DisplayText get() = DisplayText.Res(R.string.common_action_cancel)
    /** 折りたたむ — 開いている節を閉じるボタンの読み上げ */
    val actionCollapse: DisplayText get() = DisplayText.Res(R.string.common_action_collapse)
    /** 展開 — 閉じている節を開くボタンの読み上げ */
    val actionExpand: DisplayText get() = DisplayText.Res(R.string.common_action_expand)
    /** ログイン — ログインの案内のボタン */
    val actionLogin: DisplayText get() = DisplayText.Res(R.string.common_action_login)
    /** 再試行 — 読み込み失敗などの空状態に出す再試行ボタン */
    val actionRetry: DisplayText get() = DisplayText.Res(R.string.common_action_retry)
    /** {from}の一人称 {value} — 呼称表のマスの読み上げ — 引数: from (string), value (string) */
    fun callMatrixFirstPersonA11y(from: String, value: String): DisplayText = DisplayText.Res(R.string.common_call_matrix_first_person_a11y, listOf(from, value))
    /** 一人称 — 呼称表の凡例。黒いマスは自分の呼び方 */
    val callMatrixLegendFirstPerson: DisplayText get() = DisplayText.Res(R.string.common_call_matrix_legend_first_person)
    /** 選んだ組 — 呼称表の凡例。枠のマスは選んでいる 2 人 */
    val callMatrixLegendSelected: DisplayText get() = DisplayText.Res(R.string.common_call_matrix_legend_selected)
    /** プロデューサー — 呼称表の P の列の読み上げ */
    val callMatrixProducerA11y: DisplayText get() = DisplayText.Res(R.string.common_call_matrix_producer_a11y)
    /** {name}の行 — 呼称表の行の読み上げ — 引数: name (string) */
    fun callMatrixRowA11y(name: String): DisplayText = DisplayText.Res(R.string.common_call_matrix_row_a11y, listOf(name))
    /** {from}から{to}へ {value} — 呼称表のマスの読み上げ — 引数: from (string), to (string), value (string) */
    fun callMatrixToMemberA11y(from: String, to: String, value: String): DisplayText = DisplayText.Res(R.string.common_call_matrix_to_member_a11y, listOf(from, to, value))
    /** {from}からプロデューサーへ {value} — 呼称表のマスの読み上げ — 引数: from (string), value (string) */
    fun callMatrixToProducerA11y(from: String, value: String): DisplayText = DisplayText.Res(R.string.common_call_matrix_to_producer_a11y, listOf(from, value))
    /** 未登録 — 呼び方が登録されていないマスの読み上げ */
    val callMatrixUnregisteredA11y: DisplayText get() = DisplayText.Res(R.string.common_call_matrix_unregistered_a11y)
    /** エラー — 失敗を知らせる見出し */
    val errorTitle: DisplayText get() = DisplayText.Res(R.string.common_error_title)
    /** 投稿・投票にはログインが必要です — ログインの案内の既定の文 */
    val signInPromptMessage: DisplayText get() = DisplayText.Res(R.string.common_sign_in_prompt_message)
    /** 折りたたみ中 — 閉じている節の状態の読み上げ */
    val stateCollapsed: DisplayText get() = DisplayText.Res(R.string.common_state_collapsed)
    /** 展開中 — 開いている節の状態の読み上げ */
    val stateExpanded: DisplayText get() = DisplayText.Res(R.string.common_state_expanded)
}
