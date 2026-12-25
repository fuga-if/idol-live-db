// 生成物: i18n/catalog/articles.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/articles.json の文言 (表 Articles)
    enum Articles {
        /// 記事を編集 — 記事の下のボタン
        static var bodyActionEdit: LocalizedStringResource {
            LocalizedStringResource("articles.body.action.edit", defaultValue: "記事を編集", table: "Articles", bundle: L10n.bundle)
        }
        /// 編集履歴 — 記事の下のボタン
        static var bodyActionHistory: LocalizedStringResource {
            LocalizedStringResource("articles.body.action.history", defaultValue: "編集履歴", table: "Articles", bundle: L10n.bundle)
        }
        /// {revisions} 版・{editors} 人が書いています。他のサイトからの写しは載せません。 — 記事の下の注意。版の数と書いた人の数 — 引数: revisions (int), editors (int)
        static func bodyCredit(revisions: Int, editors: Int) -> LocalizedStringResource {
            LocalizedStringResource("articles.body.credit", defaultValue: "\(String(revisions)) 版・\(String(editors)) 人が書いています。他のサイトからの写しは載せません。", table: "Articles", bundle: L10n.bundle)
        }
        /// 最初に書く — 記事が無いときのボタン。編集の画面を開く
        static var emptyAction: LocalizedStringResource {
            LocalizedStringResource("articles.empty.action", defaultValue: "最初に書く", table: "Articles", bundle: L10n.bundle)
        }
        /// 最初の一文を書いてみませんか。 — 記事が無いときの誘い
        static var emptyMessage: LocalizedStringResource {
            LocalizedStringResource("articles.empty.message", defaultValue: "最初の一文を書いてみませんか。", table: "Articles", bundle: L10n.bundle)
        }
        /// 書くにはユーザー登録が要ります。 — 記事が無いときのカードの下の注意
        static var emptySignUpNote: LocalizedStringResource {
            LocalizedStringResource("articles.empty.sign_up_note", defaultValue: "書くにはユーザー登録が要ります。", table: "Articles", bundle: L10n.bundle)
        }
        /// このライブの記事はまだありません — 記事が無いときの見出し。imas-core の article_empty_title と同じ文言にする (テストが見る)
        static var emptyTitleEvent: LocalizedStringResource {
            LocalizedStringResource("articles.empty.title.event", defaultValue: "このライブの記事はまだありません", table: "Articles", bundle: L10n.bundle)
        }
        /// このアイドルの記事はまだありません — 記事が無いときの見出し。imas-core の article_empty_title と同じ文言にする (テストが見る)
        static var emptyTitleIdol: LocalizedStringResource {
            LocalizedStringResource("articles.empty.title.idol", defaultValue: "このアイドルの記事はまだありません", table: "Articles", bundle: L10n.bundle)
        }
        /// この曲の記事はまだありません — 記事が無いときの見出し。imas-core の article_empty_title と同じ文言にする (テストが見る)
        static var emptyTitleSong: LocalizedStringResource {
            LocalizedStringResource("articles.empty.title.song", defaultValue: "この曲の記事はまだありません", table: "Articles", bundle: L10n.bundle)
        }
        /// このタグの記事はまだありません — 記事が無いときの見出し。imas-core の article_empty_title と同じ文言にする (テストが見る)
        static var emptyTitleTag: LocalizedStringResource {
            LocalizedStringResource("articles.empty.title.tag", defaultValue: "このタグの記事はまだありません", table: "Articles", bundle: L10n.bundle)
        }
        /// この言葉の記事はまだありません — 記事が無いときの見出し。imas-core の article_empty_title と同じ文言にする (テストが見る)
        static var emptyTitleTerm: LocalizedStringResource {
            LocalizedStringResource("articles.empty.title.term", defaultValue: "この言葉の記事はまだありません", table: "Articles", bundle: L10n.bundle)
        }
        /// このユニットの記事はまだありません — 記事が無いときの見出し。imas-core の article_empty_title と同じ文言にする (テストが見る)
        static var emptyTitleUnit: LocalizedStringResource {
            LocalizedStringResource("articles.empty.title.unit", defaultValue: "このユニットの記事はまだありません", table: "Articles", bundle: L10n.bundle)
        }
        /// ここにリンクしている記事 — 記事の下の節
        static var linksLinkedFrom: LocalizedStringResource {
            LocalizedStringResource("articles.links.linked_from", defaultValue: "ここにリンクしている記事", table: "Articles", bundle: L10n.bundle)
        }
        /// 同じ言葉につながる記事 — 記事の下の節
        static var linksRelated: LocalizedStringResource {
            LocalizedStringResource("articles.links.related", defaultValue: "同じ言葉につながる記事", table: "Articles", bundle: L10n.bundle)
        }
        /// もう一度 — 読み込みに失敗したときのボタン
        static var loadErrorAction: LocalizedStringResource {
            LocalizedStringResource("articles.load_error.action", defaultValue: "もう一度", table: "Articles", bundle: L10n.bundle)
        }
        /// 記事を読み込めませんでした — 記事の読み込みに失敗したとき
        static var loadErrorTitle: LocalizedStringResource {
            LocalizedStringResource("articles.load_error.title", defaultValue: "記事を読み込めませんでした", table: "Articles", bundle: L10n.bundle)
        }
        /// 読みもの — 曲・アイドル・ユニット・ライブの詳細の節の見出し。その対象の記事 (みんなで書く) が入る
        static var readingHeader: LocalizedStringResource {
            LocalizedStringResource("articles.reading.header", defaultValue: "読みもの", table: "Articles", bundle: L10n.bundle)
        }
    }
}
