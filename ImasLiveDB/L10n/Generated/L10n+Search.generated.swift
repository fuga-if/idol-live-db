// 生成物: i18n/catalog/search.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/search.json の文言 (表 Search)
    enum Search {
        /// {tab}に {count} — 同じ語がほかのタブに何件あるかのチップ。tab はタブの名前 — 引数: tab (string), count (int)
        static func crossTabCount(tab: String, count: Int) -> LocalizedStringResource {
            LocalizedStringResource("search.cross_tab.count", defaultValue: "\(tab)に \(String(count))", table: "Search", bundle: L10n.bundle)
        }
    }
}
