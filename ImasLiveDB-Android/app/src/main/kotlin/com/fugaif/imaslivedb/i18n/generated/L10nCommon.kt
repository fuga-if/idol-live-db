// 生成物: i18n/catalog/common.json → python3 tools/i18n/i18n.py generate。手で直さない。
package com.fugaif.imaslivedb.i18n.generated

import com.fugaif.imaslivedb.R
import com.fugaif.imaslivedb.i18n.DisplayText

/** i18n/catalog/common.json の文言。L10n.Common から引く (iOS の L10n.Common と同じ名前)。 */
object L10nCommon {
    /** 戻る — 画面左上の戻るボタンの読み上げ (contentDescription)。iOS は OS が出すので Android だけ */
    val actionBack: DisplayText get() = DisplayText.Res(R.string.common_action_back)
    /** 折りたたむ — 開いている節を閉じるボタンの読み上げ */
    val actionCollapse: DisplayText get() = DisplayText.Res(R.string.common_action_collapse)
    /** 展開 — 閉じている節を開くボタンの読み上げ */
    val actionExpand: DisplayText get() = DisplayText.Res(R.string.common_action_expand)
    /** 再試行 — 読み込み失敗などの空状態に出す再試行ボタン */
    val actionRetry: DisplayText get() = DisplayText.Res(R.string.common_action_retry)
    /** 折りたたみ中 — 閉じている節の状態の読み上げ */
    val stateCollapsed: DisplayText get() = DisplayText.Res(R.string.common_state_collapsed)
    /** 展開中 — 開いている節の状態の読み上げ */
    val stateExpanded: DisplayText get() = DisplayText.Res(R.string.common_state_expanded)
}
