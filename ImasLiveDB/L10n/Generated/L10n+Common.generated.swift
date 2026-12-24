// 生成物: i18n/catalog/common.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/common.json の文言 (表 Common)
    enum Common {
        /// 再試行 — 読み込み失敗などの空状態に出す再試行ボタン
        static var actionRetry: LocalizedStringResource {
            LocalizedStringResource("common.action.retry", defaultValue: "再試行", table: "Common", bundle: L10n.bundle)
        }
    }
}
