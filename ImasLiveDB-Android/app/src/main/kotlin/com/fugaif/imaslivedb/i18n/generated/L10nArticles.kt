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
    /** 曲 — タグが付いた曲の数のすぐ後ろに付く単位 */
    val glossaryUnitSong: DisplayText get() = DisplayText.Res(R.string.articles_glossary_unit_song)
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
}
