// 生成物: i18n/catalog/polls.json → python3 tools/i18n/i18n.py generate。手で直さない。
package com.fugaif.imaslivedb.i18n.generated

import com.fugaif.imaslivedb.R
import com.fugaif.imaslivedb.i18n.DisplayText

/** i18n/catalog/polls.json の文言。L10n.Polls から引く (iOS の L10n.Polls と同じ名前)。 */
object L10nPolls {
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
}
