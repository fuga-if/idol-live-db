// 生成物: i18n/catalog/articles.json → python3 tools/i18n/i18n.py generate。手で直さない。
package com.fugaif.imaslivedb.i18n.generated

import com.fugaif.imaslivedb.R
import com.fugaif.imaslivedb.i18n.DisplayText

/** i18n/catalog/articles.json の文言。L10n.Articles から引く (iOS の L10n.Articles と同じ名前)。 */
object L10nArticles {
    /** 記事を編集 — 記事の下のボタン */
    val bodyActionEdit: DisplayText get() = DisplayText.Res(R.string.articles_body_action_edit)
    /** 編集履歴 — 記事の下のボタン */
    val bodyActionHistory: DisplayText get() = DisplayText.Res(R.string.articles_body_action_history)
    /** {revisions} 版・{editors} 人が書いています。他のサイトからの写しは載せません。 — 記事の下の注意。版の数と書いた人の数 — 引数: revisions (int), editors (int) */
    fun bodyCredit(revisions: Int, editors: Int): DisplayText = DisplayText.Res(R.string.articles_body_credit, listOf(revisions, editors))
    /** 本文 — 段落の種類を変えるボタン */
    val editorBody: DisplayText get() = DisplayText.Res(R.string.articles_editor_body)
    /** あなたの文は下書きに残っています。今の版を読み込み直すと、書いた文は消えます。 — 記事の画面 */
    val editorConflictMessage: DisplayText get() = DisplayText.Res(R.string.articles_editor_conflict_message)
    /** 自分の文で上書きする — 記事の画面 */
    val editorConflictOverwrite: DisplayText get() = DisplayText.Res(R.string.articles_editor_conflict_overwrite)
    /** 今の版を読み込み直す — 記事の画面 */
    val editorConflictReload: DisplayText get() = DisplayText.Res(R.string.articles_editor_conflict_reload)
    /** ほかの人の書き換えと重なりました。もう一度開き直してください。 — 記事の画面 */
    val editorConflictReopen: DisplayText get() = DisplayText.Res(R.string.articles_editor_conflict_reopen)
    /** 先にほかの人が書き換えていました — 記事の画面 */
    val editorConflictTitle: DisplayText get() = DisplayText.Res(R.string.articles_editor_conflict_title)
    /** 通信できませんでした。電波のよいところでもう一度試してください。 — 記事の画面 */
    val editorFailedOffline: DisplayText get() = DisplayText.Res(R.string.articles_editor_failed_offline)
    /** 公開できませんでした。もう一度試してください。 — 記事の画面 */
    val editorFailedRetry: DisplayText get() = DisplayText.Res(R.string.articles_editor_failed_retry)
    /** 公開できませんでした — 記事の画面 */
    val editorFailedTitle: DisplayText get() = DisplayText.Res(R.string.articles_editor_failed_title)
    /** 小見出し — 段落の種類を変えるボタン */
    val editorHeading: DisplayText get() = DisplayText.Res(R.string.articles_editor_heading)
    /** リンク — 記事の画面 */
    val editorLink: DisplayText get() = DisplayText.Res(R.string.articles_editor_link)
    /** 箇条書き — 段落の種類を変えるボタン */
    val editorList: DisplayText get() = DisplayText.Res(R.string.articles_editor_list)
    /** 公開中 — 公開の処理をしている間 */
    val editorPublishing: DisplayText get() = DisplayText.Res(R.string.articles_editor_publishing)
    /** 書きかけの下書きから続けています。 — 記事の画面 */
    val editorResumed: DisplayText get() = DisplayText.Res(R.string.articles_editor_resumed)
    /** 他のサイト（百科事典・Wiki・ブログ）からの写しと、歌詞の引用は書けません。編集はあなたの名前で履歴に残ります。 — 記事の画面 */
    val editorRule: DisplayText get() = DisplayText.Res(R.string.articles_editor_rule)
    /** 変えたところ（任意） — 編集の要約を書く欄 */
    val editorSummary: DisplayText get() = DisplayText.Res(R.string.articles_editor_summary)
    /** 例: 由来を書き足した — 記事の画面 */
    val editorSummaryPrompt: DisplayText get() = DisplayText.Res(R.string.articles_editor_summary_prompt)
    /** 「{name}」の記事 — 画面の題。name は曲・アイドル・タグなどの名前 — 引数: name (string) */
    fun editorTitle(name: String): DisplayText = DisplayText.Res(R.string.articles_editor_title, listOf(name))
    /** リンクを外す — 記事の画面 */
    val editorUnlink: DisplayText get() = DisplayText.Res(R.string.articles_editor_unlink)
    /** 最初に書く — 記事が無いときのボタン。編集の画面を開く */
    val emptyAction: DisplayText get() = DisplayText.Res(R.string.articles_empty_action)
    /** 最初の一文を書いてみませんか。 — 記事が無いときの誘い */
    val emptyMessage: DisplayText get() = DisplayText.Res(R.string.articles_empty_message)
    /** 書くにはユーザー登録が要ります。 — 記事が無いときのカードの下の注意 */
    val emptySignUpNote: DisplayText get() = DisplayText.Res(R.string.articles_empty_sign_up_note)
    /** このライブの記事はまだありません — 記事が無いときの見出し。imas-core の article_empty_title と同じ文言にする (テストが見る) */
    val emptyTitleEvent: DisplayText get() = DisplayText.Res(R.string.articles_empty_title_event)
    /** このアイドルの記事はまだありません — 記事が無いときの見出し。imas-core の article_empty_title と同じ文言にする (テストが見る) */
    val emptyTitleIdol: DisplayText get() = DisplayText.Res(R.string.articles_empty_title_idol)
    /** この曲の記事はまだありません — 記事が無いときの見出し。imas-core の article_empty_title と同じ文言にする (テストが見る) */
    val emptyTitleSong: DisplayText get() = DisplayText.Res(R.string.articles_empty_title_song)
    /** このタグの記事はまだありません — 記事が無いときの見出し。imas-core の article_empty_title と同じ文言にする (テストが見る) */
    val emptyTitleTag: DisplayText get() = DisplayText.Res(R.string.articles_empty_title_tag)
    /** この言葉の記事はまだありません — 記事が無いときの見出し。imas-core の article_empty_title と同じ文言にする (テストが見る) */
    val emptyTitleTerm: DisplayText get() = DisplayText.Res(R.string.articles_empty_title_term)
    /** このユニットの記事はまだありません — 記事が無いときの見出し。imas-core の article_empty_title と同じ文言にする (テストが見る) */
    val emptyTitleUnit: DisplayText get() = DisplayText.Res(R.string.articles_empty_title_unit)
    /** {total} 語・記事あり {written} 語 — 言葉・タグの数と、そのうち記事があるもの — 引数: total (int), written (int) */
    fun glossaryCount(total: Int, written: Int): DisplayText = DisplayText.Res(R.string.articles_glossary_count, listOf(total, written))
    /** まだありません — 記事の画面 */
    val glossaryEmptyTitle: DisplayText get() = DisplayText.Res(R.string.articles_glossary_empty_title)
    /** 記事の中で [[言葉]] と書くと、ここに並びます。 — 記事の画面 */
    val glossaryEmptyTermMessage: DisplayText get() = DisplayText.Res(R.string.articles_glossary_empty_term_message)
    /** まだ言葉のページはありません — 記事の画面 */
    val glossaryEmptyTermTitle: DisplayText get() = DisplayText.Res(R.string.articles_glossary_empty_term_title)
    /** 読み込めませんでした — 記事の画面 */
    val glossaryLoadFailed: DisplayText get() = DisplayText.Res(R.string.articles_glossary_load_failed)
    /** アイドル — 切り替え */
    val glossaryTabIdol: DisplayText get() = DisplayText.Res(R.string.articles_glossary_tab_idol)
    /** 曲 — 切り替え (曲 / アイドル / ユニット / 言葉) */
    val glossaryTabSong: DisplayText get() = DisplayText.Res(R.string.articles_glossary_tab_song)
    /** 言葉 — 切り替え */
    val glossaryTabTerm: DisplayText get() = DisplayText.Res(R.string.articles_glossary_tab_term)
    /** ユニット — 切り替え */
    val glossaryTabUnit: DisplayText get() = DisplayText.Res(R.string.articles_glossary_tab_unit)
    /** 用語辞典 — 画面の題・開くボタンの読み上げ */
    val glossaryTitle: DisplayText get() = DisplayText.Res(R.string.articles_glossary_title)
    /** 人 — タグが付いたアイドルの数のすぐ後ろに付く単位 */
    val glossaryUnitIdol: DisplayText get() = DisplayText.Res(R.string.articles_glossary_unit_idol)
    /** 曲 — タグが付いた曲の数のすぐ後ろに付く単位 */
    val glossaryUnitSong: DisplayText get() = DisplayText.Res(R.string.articles_glossary_unit_song)
    /** 組 — タグが付いたユニットの数のすぐ後ろに付く単位 */
    val glossaryUnitUnit: DisplayText get() = DisplayText.Res(R.string.articles_glossary_unit_unit)
    /** まだ版がありません — 記事の画面 */
    val historyEmpty: DisplayText get() = DisplayText.Res(R.string.articles_history_empty)
    /** 運営が伏せた版 — 記事の画面 */
    val historyHidden: DisplayText get() = DisplayText.Res(R.string.articles_history_hidden)
    /** 履歴を読み込めませんでした — 記事の画面 */
    val historyLoadFailed: DisplayText get() = DisplayText.Res(R.string.articles_history_load_failed)
    /** もっと古い版 — 記事の画面 */
    val historyOlder: DisplayText get() = DisplayText.Res(R.string.articles_history_older)
    /** 版 {id} に戻した — id は版の番号 — 引数: id (int) */
    fun historyReverted(id: Int): DisplayText = DisplayText.Res(R.string.articles_history_reverted, listOf(id))
    /** 版 — 記事の版 (リビジョン) の一覧の見出し */
    val historySection: DisplayText get() = DisplayText.Res(R.string.articles_history_section)
    /** アイドルのタグ — 記事の画面 */
    val linkIdolTags: DisplayText get() = DisplayText.Res(R.string.articles_link_idol_tags)
    /** 言葉やタグを探す — 記事の画面 */
    val linkSearch: DisplayText get() = DisplayText.Res(R.string.articles_link_search)
    /** 曲のタグ — 記事の画面 */
    val linkSongTags: DisplayText get() = DisplayText.Res(R.string.articles_link_song_tags)
    /** まだ記事が無くてもリンクできます — 記事の画面 */
    val linkTermNote: DisplayText get() = DisplayText.Res(R.string.articles_link_term_note)
    /** 「{term}」のページ — 記事の画面 — 引数: term (string) */
    fun linkTermRow(term: String): DisplayText = DisplayText.Res(R.string.articles_link_term_row, listOf(term))
    /** 言葉のページ — 見出し */
    val linkTermSection: DisplayText get() = DisplayText.Res(R.string.articles_link_term_section)
    /** リンク先を選ぶ — 記事の画面 */
    val linkTitle: DisplayText get() = DisplayText.Res(R.string.articles_link_title)
    /** ユニットのタグ — 記事の画面 */
    val linkUnitTags: DisplayText get() = DisplayText.Res(R.string.articles_link_unit_tags)
    /** ここにリンクしている記事 — 記事の下の節 */
    val linksLinkedFrom: DisplayText get() = DisplayText.Res(R.string.articles_links_linked_from)
    /** 同じ言葉につながる記事 — 記事の下の節 */
    val linksRelated: DisplayText get() = DisplayText.Res(R.string.articles_links_related)
    /** もう一度 — 読み込みに失敗したときのボタン */
    val loadErrorAction: DisplayText get() = DisplayText.Res(R.string.articles_load_error_action)
    /** 記事を読み込めませんでした — 記事の読み込みに失敗したとき */
    val loadErrorTitle: DisplayText get() = DisplayText.Res(R.string.articles_load_error_title)
    /** 読みもの — 曲・アイドル・ユニット・ライブの詳細の節の見出し。その対象の記事 (みんなで書く) が入る */
    val readingHeader: DisplayText get() = DisplayText.Res(R.string.articles_reading_header)
    /** この版の本文 — 切り替え */
    val revisionBody: DisplayText get() = DisplayText.Res(R.string.articles_revision_body)
    /** 前の版との違い — 切り替え */
    val revisionDiff: DisplayText get() = DisplayText.Res(R.string.articles_revision_diff)
    /** ほかの人が先に書き換えました。履歴を開き直してください。 — 記事の画面 */
    val revisionFailedConflict: DisplayText get() = DisplayText.Res(R.string.articles_revision_failed_conflict)
    /** 戻せませんでした。もう一度試してください。 — 記事の画面 */
    val revisionFailedRetry: DisplayText get() = DisplayText.Res(R.string.articles_revision_failed_retry)
    /** 戻せませんでした — 記事の画面 */
    val revisionFailedTitle: DisplayText get() = DisplayText.Res(R.string.articles_revision_failed_title)
    /** この版に戻す — 記事の画面 */
    val revisionRevert: DisplayText get() = DisplayText.Res(R.string.articles_revision_revert)
    /** この版の本文を、新しい版として積みます。今までの版は履歴に残ります。 — 記事の画面 */
    val revisionRevertNote: DisplayText get() = DisplayText.Res(R.string.articles_revision_revert_note)
    /** 戻しています — 記事の画面 */
    val revisionReverting: DisplayText get() = DisplayText.Res(R.string.articles_revision_reverting)
    /** {editor} の版 — editor は書いた人の名前 — 引数: editor (core) */
    fun revisionTitle(editor: String): DisplayText = DisplayText.Res(R.string.articles_revision_title, listOf(editor))
    /** 記事 — タグ詳細の切り替え (記事 / 付いた曲) */
    val tab: DisplayText get() = DisplayText.Res(R.string.articles_tab)
}
