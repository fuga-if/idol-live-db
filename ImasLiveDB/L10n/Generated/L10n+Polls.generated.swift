// 生成物: i18n/catalog/polls.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/polls.json の文言 (表 Polls)
    enum Polls {
        /// お題 — 見出しの右の「＋ お題」。お題を作る
        static var subjectActionCreate: LocalizedStringResource {
            LocalizedStringResource("polls.subject.action.create", defaultValue: "お題", table: "Polls", bundle: L10n.bundle)
        }
        /// {count}件 — 見出しの横の件数 — 引数: count (count)
        static func subjectCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("polls.subject.count", defaultValue: "\(count)件", table: "Polls", bundle: L10n.bundle)
        }
        /// 「＋ お題」から最初のお題を作れます。 — お題が無いときの説明。「＋ お題」は見出しの右のボタン
        static var subjectEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("polls.subject.empty.message", defaultValue: "「＋ お題」から最初のお題を作れます。", table: "Polls", bundle: L10n.bundle)
        }
        /// まだお題がありません — お題が 1 件も無いとき
        static var subjectEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("polls.subject.empty.title", defaultValue: "まだお題がありません", table: "Polls", bundle: L10n.bundle)
        }
        /// このお題 — アイドル・ユニット・曲・ライブの詳細の節の見出し。その対象についてのお題 (投票) が並ぶ
        static var subjectTitle: LocalizedStringResource {
            LocalizedStringResource("polls.subject.title", defaultValue: "このお題", table: "Polls", bundle: L10n.bundle)
        }
    }
}
