// 生成物: i18n/catalog/search.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/search.json の文言 (表 Search)
    enum Search {
        /// チャットで聞く — 検索
        static var askChat: LocalizedStringResource {
            LocalizedStringResource("search.ask_chat", defaultValue: "チャットで聞く", table: "Search", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {tab}に {count} — 同じ語がほかのタブに何件あるかのチップ。tab はタブの名前 — 引数: tab (string), count (int)
        static func crossTabCount(tab: String, count: Int) -> LocalizedStringResource {
            LocalizedStringResource("search.cross_tab.count", defaultValue: "\(tab)に \(String(count))", table: "Search", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 別のタブ — ほかのタブで見つかった件数の見出し
        static var crossTabTitle: LocalizedStringResource {
            LocalizedStringResource("search.cross_tab.title", defaultValue: "別のタブ", table: "Search", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 文で探す — 「去年の合同ライブに出たアイドル」のような文で探す
        static var natural: LocalizedStringResource {
            LocalizedStringResource("search.natural", defaultValue: "文で探す", table: "Search", locale: L10n.locale, bundle: L10n.bundle)
        }
    }
}
