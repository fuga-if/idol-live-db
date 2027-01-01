// 生成物: i18n/catalog/articles.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/articles.json の文言 (表 Articles)
    enum Articles {
        /// 記事を編集 — 記事の下のボタン
        static var bodyActionEdit: LocalizedStringResource {
            LocalizedStringResource("articles.body.action.edit", defaultValue: "記事を編集", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 編集履歴 — 記事の下のボタン
        static var bodyActionHistory: LocalizedStringResource {
            LocalizedStringResource("articles.body.action.history", defaultValue: "編集履歴", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {revisions} 版・{editors} 人が書いています。他のサイトからの写しは載せません。 — 記事の下の注意。版の数と書いた人の数 — 引数: revisions (int), editors (int)
        static func bodyCredit(revisions: Int, editors: Int) -> LocalizedStringResource {
            LocalizedStringResource("articles.body.credit", defaultValue: "\(String(revisions)) 版・\(String(editors)) 人が書いています。他のサイトからの写しは載せません。", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 本文 — 段落の種類を変えるボタン
        static var editorBody: LocalizedStringResource {
            LocalizedStringResource("articles.editor.body", defaultValue: "本文", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// あなたの文は下書きに残っています。今の版を読み込み直すと、書いた文は消えます。 — 記事の画面
        static var editorConflictMessage: LocalizedStringResource {
            LocalizedStringResource("articles.editor.conflict.message", defaultValue: "あなたの文は下書きに残っています。今の版を読み込み直すと、書いた文は消えます。", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 自分の文で上書きする — 記事の画面
        static var editorConflictOverwrite: LocalizedStringResource {
            LocalizedStringResource("articles.editor.conflict.overwrite", defaultValue: "自分の文で上書きする", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 今の版を読み込み直す — 記事の画面
        static var editorConflictReload: LocalizedStringResource {
            LocalizedStringResource("articles.editor.conflict.reload", defaultValue: "今の版を読み込み直す", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ほかの人の書き換えと重なりました。もう一度開き直してください。 — 記事の画面
        static var editorConflictReopen: LocalizedStringResource {
            LocalizedStringResource("articles.editor.conflict.reopen", defaultValue: "ほかの人の書き換えと重なりました。もう一度開き直してください。", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 先にほかの人が書き換えていました — 記事の画面
        static var editorConflictTitle: LocalizedStringResource {
            LocalizedStringResource("articles.editor.conflict.title", defaultValue: "先にほかの人が書き換えていました", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 通信できませんでした。電波のよいところでもう一度試してください。 — 記事の画面
        static var editorFailedOffline: LocalizedStringResource {
            LocalizedStringResource("articles.editor.failed.offline", defaultValue: "通信できませんでした。電波のよいところでもう一度試してください。", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公開できませんでした。もう一度試してください。 — 記事の画面
        static var editorFailedRetry: LocalizedStringResource {
            LocalizedStringResource("articles.editor.failed.retry", defaultValue: "公開できませんでした。もう一度試してください。", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公開できませんでした — 記事の画面
        static var editorFailedTitle: LocalizedStringResource {
            LocalizedStringResource("articles.editor.failed.title", defaultValue: "公開できませんでした", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 小見出し — 段落の種類を変えるボタン
        static var editorHeading: LocalizedStringResource {
            LocalizedStringResource("articles.editor.heading", defaultValue: "小見出し", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// リンク — 記事の画面
        static var editorLink: LocalizedStringResource {
            LocalizedStringResource("articles.editor.link", defaultValue: "リンク", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 箇条書き — 段落の種類を変えるボタン
        static var editorList: LocalizedStringResource {
            LocalizedStringResource("articles.editor.list", defaultValue: "箇条書き", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公開中 — 公開の処理をしている間
        static var editorPublishing: LocalizedStringResource {
            LocalizedStringResource("articles.editor.publishing", defaultValue: "公開中", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 書きかけの下書きから続けています。 — 記事の画面
        static var editorResumed: LocalizedStringResource {
            LocalizedStringResource("articles.editor.resumed", defaultValue: "書きかけの下書きから続けています。", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 他のサイト（百科事典・Wiki・ブログ）からの写しと、歌詞の引用は書けません。編集はあなたの名前で履歴に残ります。 — 記事の画面
        static var editorRule: LocalizedStringResource {
            LocalizedStringResource("articles.editor.rule", defaultValue: "他のサイト（百科事典・Wiki・ブログ）からの写しと、歌詞の引用は書けません。編集はあなたの名前で履歴に残ります。", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 変えたところ（任意） — 編集の要約を書く欄
        static var editorSummary: LocalizedStringResource {
            LocalizedStringResource("articles.editor.summary", defaultValue: "変えたところ（任意）", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 例: 由来を書き足した — 記事の画面
        static var editorSummaryPrompt: LocalizedStringResource {
            LocalizedStringResource("articles.editor.summary_prompt", defaultValue: "例: 由来を書き足した", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「{name}」の記事 — 画面の題。name は曲・アイドル・タグなどの名前 — 引数: name (string)
        static func editorTitle(name: String) -> LocalizedStringResource {
            LocalizedStringResource("articles.editor.title", defaultValue: "「\(name)」の記事", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// リンクを外す — 記事の画面
        static var editorUnlink: LocalizedStringResource {
            LocalizedStringResource("articles.editor.unlink", defaultValue: "リンクを外す", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 最初に書く — 記事が無いときのボタン。編集の画面を開く
        static var emptyAction: LocalizedStringResource {
            LocalizedStringResource("articles.empty.action", defaultValue: "最初に書く", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 最初の一文を書いてみませんか。 — 記事が無いときの誘い
        static var emptyMessage: LocalizedStringResource {
            LocalizedStringResource("articles.empty.message", defaultValue: "最初の一文を書いてみませんか。", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 書くにはユーザー登録が要ります。 — 記事が無いときのカードの下の注意
        static var emptySignUpNote: LocalizedStringResource {
            LocalizedStringResource("articles.empty.sign_up_note", defaultValue: "書くにはユーザー登録が要ります。", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// このライブの記事はまだありません — 記事が無いときの見出し。imas-core の article_empty_title と同じ文言にする (テストが見る)
        static var emptyTitleEvent: LocalizedStringResource {
            LocalizedStringResource("articles.empty.title.event", defaultValue: "このライブの記事はまだありません", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// このアイドルの記事はまだありません — 記事が無いときの見出し。imas-core の article_empty_title と同じ文言にする (テストが見る)
        static var emptyTitleIdol: LocalizedStringResource {
            LocalizedStringResource("articles.empty.title.idol", defaultValue: "このアイドルの記事はまだありません", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この曲の記事はまだありません — 記事が無いときの見出し。imas-core の article_empty_title と同じ文言にする (テストが見る)
        static var emptyTitleSong: LocalizedStringResource {
            LocalizedStringResource("articles.empty.title.song", defaultValue: "この曲の記事はまだありません", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// このタグの記事はまだありません — 記事が無いときの見出し。imas-core の article_empty_title と同じ文言にする (テストが見る)
        static var emptyTitleTag: LocalizedStringResource {
            LocalizedStringResource("articles.empty.title.tag", defaultValue: "このタグの記事はまだありません", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この言葉の記事はまだありません — 記事が無いときの見出し。imas-core の article_empty_title と同じ文言にする (テストが見る)
        static var emptyTitleTerm: LocalizedStringResource {
            LocalizedStringResource("articles.empty.title.term", defaultValue: "この言葉の記事はまだありません", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// このユニットの記事はまだありません — 記事が無いときの見出し。imas-core の article_empty_title と同じ文言にする (テストが見る)
        static var emptyTitleUnit: LocalizedStringResource {
            LocalizedStringResource("articles.empty.title.unit", defaultValue: "このユニットの記事はまだありません", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {total} 語・記事あり {written} 語 — 言葉・タグの数と、そのうち記事があるもの — 引数: total (int), written (int)
        static func glossaryCount(total: Int, written: Int) -> LocalizedStringResource {
            LocalizedStringResource("articles.glossary.count", defaultValue: "\(String(total)) 語・記事あり \(String(written)) 語", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まだありません — 記事の画面
        static var glossaryEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("articles.glossary.empty.title", defaultValue: "まだありません", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 記事の中で [[言葉]] と書くと、ここに並びます。 — 記事の画面
        static var glossaryEmptyTermMessage: LocalizedStringResource {
            LocalizedStringResource("articles.glossary.empty_term.message", defaultValue: "記事の中で [[言葉]] と書くと、ここに並びます。", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まだ言葉のページはありません — 記事の画面
        static var glossaryEmptyTermTitle: LocalizedStringResource {
            LocalizedStringResource("articles.glossary.empty_term.title", defaultValue: "まだ言葉のページはありません", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 読み込めませんでした — 記事の画面
        static var glossaryLoadFailed: LocalizedStringResource {
            LocalizedStringResource("articles.glossary.load_failed", defaultValue: "読み込めませんでした", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドル — 切り替え
        static var glossaryTabIdol: LocalizedStringResource {
            LocalizedStringResource("articles.glossary.tab_idol", defaultValue: "アイドル", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲 — 切り替え (曲 / アイドル / ユニット / 言葉)
        static var glossaryTabSong: LocalizedStringResource {
            LocalizedStringResource("articles.glossary.tab_song", defaultValue: "曲", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 言葉 — 切り替え
        static var glossaryTabTerm: LocalizedStringResource {
            LocalizedStringResource("articles.glossary.tab_term", defaultValue: "言葉", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ユニット — 切り替え
        static var glossaryTabUnit: LocalizedStringResource {
            LocalizedStringResource("articles.glossary.tab_unit", defaultValue: "ユニット", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 用語辞典 — 画面の題・開くボタンの読み上げ
        static var glossaryTitle: LocalizedStringResource {
            LocalizedStringResource("articles.glossary.title", defaultValue: "用語辞典", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 人 — タグが付いたアイドルの数のすぐ後ろに付く単位
        static var glossaryUnitIdol: LocalizedStringResource {
            LocalizedStringResource("articles.glossary.unit_idol", defaultValue: "人", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲 — タグが付いた曲の数のすぐ後ろに付く単位
        static var glossaryUnitSong: LocalizedStringResource {
            LocalizedStringResource("articles.glossary.unit_song", defaultValue: "曲", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 組 — タグが付いたユニットの数のすぐ後ろに付く単位
        static var glossaryUnitUnit: LocalizedStringResource {
            LocalizedStringResource("articles.glossary.unit_unit", defaultValue: "組", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まだ版がありません — 記事の画面
        static var historyEmpty: LocalizedStringResource {
            LocalizedStringResource("articles.history.empty", defaultValue: "まだ版がありません", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 運営が伏せた版 — 記事の画面
        static var historyHidden: LocalizedStringResource {
            LocalizedStringResource("articles.history.hidden", defaultValue: "運営が伏せた版", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 履歴を読み込めませんでした — 記事の画面
        static var historyLoadFailed: LocalizedStringResource {
            LocalizedStringResource("articles.history.load_failed", defaultValue: "履歴を読み込めませんでした", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// もっと古い版 — 記事の画面
        static var historyOlder: LocalizedStringResource {
            LocalizedStringResource("articles.history.older", defaultValue: "もっと古い版", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 版 {id} に戻した — id は版の番号 — 引数: id (int)
        static func historyReverted(id: Int) -> LocalizedStringResource {
            LocalizedStringResource("articles.history.reverted", defaultValue: "版 \(String(id)) に戻した", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 版 — 記事の版 (リビジョン) の一覧の見出し
        static var historySection: LocalizedStringResource {
            LocalizedStringResource("articles.history.section", defaultValue: "版", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 編集履歴 — 記事の画面
        static var historyTitle: LocalizedStringResource {
            LocalizedStringResource("articles.history.title", defaultValue: "編集履歴", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドルのタグ — 記事の画面
        static var linkIdolTags: LocalizedStringResource {
            LocalizedStringResource("articles.link.idol_tags", defaultValue: "アイドルのタグ", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 言葉やタグを探す — 記事の画面
        static var linkSearch: LocalizedStringResource {
            LocalizedStringResource("articles.link.search", defaultValue: "言葉やタグを探す", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲のタグ — 記事の画面
        static var linkSongTags: LocalizedStringResource {
            LocalizedStringResource("articles.link.song_tags", defaultValue: "曲のタグ", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まだ記事が無くてもリンクできます — 記事の画面
        static var linkTermNote: LocalizedStringResource {
            LocalizedStringResource("articles.link.term_note", defaultValue: "まだ記事が無くてもリンクできます", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「{term}」のページ — 記事の画面 — 引数: term (string)
        static func linkTermRow(term: String) -> LocalizedStringResource {
            LocalizedStringResource("articles.link.term_row", defaultValue: "「\(term)」のページ", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 言葉のページ — 見出し
        static var linkTermSection: LocalizedStringResource {
            LocalizedStringResource("articles.link.term_section", defaultValue: "言葉のページ", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// リンク先を選ぶ — 記事の画面
        static var linkTitle: LocalizedStringResource {
            LocalizedStringResource("articles.link.title", defaultValue: "リンク先を選ぶ", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ユニットのタグ — 記事の画面
        static var linkUnitTags: LocalizedStringResource {
            LocalizedStringResource("articles.link.unit_tags", defaultValue: "ユニットのタグ", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ここにリンクしている記事 — 記事の下の節
        static var linksLinkedFrom: LocalizedStringResource {
            LocalizedStringResource("articles.links.linked_from", defaultValue: "ここにリンクしている記事", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 同じ言葉につながる記事 — 記事の下の節
        static var linksRelated: LocalizedStringResource {
            LocalizedStringResource("articles.links.related", defaultValue: "同じ言葉につながる記事", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// もう一度 — 読み込みに失敗したときのボタン
        static var loadErrorAction: LocalizedStringResource {
            LocalizedStringResource("articles.load_error.action", defaultValue: "もう一度", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 記事を読み込めませんでした — 記事の読み込みに失敗したとき
        static var loadErrorTitle: LocalizedStringResource {
            LocalizedStringResource("articles.load_error.title", defaultValue: "記事を読み込めませんでした", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 読みもの — 曲・アイドル・ユニット・ライブの詳細の節の見出し。その対象の記事 (みんなで書く) が入る
        static var readingHeader: LocalizedStringResource {
            LocalizedStringResource("articles.reading.header", defaultValue: "読みもの", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この版の本文 — 切り替え
        static var revisionBody: LocalizedStringResource {
            LocalizedStringResource("articles.revision.body", defaultValue: "この版の本文", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 前の版との違い — 切り替え
        static var revisionDiff: LocalizedStringResource {
            LocalizedStringResource("articles.revision.diff", defaultValue: "前の版との違い", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ほかの人が先に書き換えました。履歴を開き直してください。 — 記事の画面
        static var revisionFailedConflict: LocalizedStringResource {
            LocalizedStringResource("articles.revision.failed.conflict", defaultValue: "ほかの人が先に書き換えました。履歴を開き直してください。", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 戻せませんでした。もう一度試してください。 — 記事の画面
        static var revisionFailedRetry: LocalizedStringResource {
            LocalizedStringResource("articles.revision.failed.retry", defaultValue: "戻せませんでした。もう一度試してください。", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 戻せませんでした — 記事の画面
        static var revisionFailedTitle: LocalizedStringResource {
            LocalizedStringResource("articles.revision.failed.title", defaultValue: "戻せませんでした", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この版に戻す — 記事の画面
        static var revisionRevert: LocalizedStringResource {
            LocalizedStringResource("articles.revision.revert", defaultValue: "この版に戻す", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この版の本文を、新しい版として積みます。今までの版は履歴に残ります。 — 記事の画面
        static var revisionRevertNote: LocalizedStringResource {
            LocalizedStringResource("articles.revision.revert_note", defaultValue: "この版の本文を、新しい版として積みます。今までの版は履歴に残ります。", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 戻しています — 記事の画面
        static var revisionReverting: LocalizedStringResource {
            LocalizedStringResource("articles.revision.reverting", defaultValue: "戻しています", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {editor} の版 — editor は書いた人の名前 — 引数: editor (core)
        static func revisionTitle(editor: String) -> LocalizedStringResource {
            LocalizedStringResource("articles.revision.title", defaultValue: "\(editor) の版", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 記事 — タグ詳細の切り替え (記事 / 付いた曲)
        static var tab: LocalizedStringResource {
            LocalizedStringResource("articles.tab", defaultValue: "記事", table: "Articles", locale: L10n.locale, bundle: L10n.bundle)
        }
    }
}
