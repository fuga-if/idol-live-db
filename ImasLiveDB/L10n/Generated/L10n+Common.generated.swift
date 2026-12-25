// 生成物: i18n/catalog/common.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/common.json の文言 (表 Common)
    enum Common {
        /// キャンセル — やめるボタン
        static var actionCancel: LocalizedStringResource {
            LocalizedStringResource("common.action.cancel", defaultValue: "キャンセル", table: "Common", bundle: L10n.bundle)
        }
        /// 閉じる — 閉じるボタン
        static var actionClose: LocalizedStringResource {
            LocalizedStringResource("common.action.close", defaultValue: "閉じる", table: "Common", bundle: L10n.bundle)
        }
        /// ログイン — ログインの案内のボタン
        static var actionLogin: LocalizedStringResource {
            LocalizedStringResource("common.action.login", defaultValue: "ログイン", table: "Common", bundle: L10n.bundle)
        }
        /// 設定を開く — 端末の設定アプリを開くボタン
        static var actionOpenSettings: LocalizedStringResource {
            LocalizedStringResource("common.action.open_settings", defaultValue: "設定を開く", table: "Common", bundle: L10n.bundle)
        }
        /// 再試行 — 読み込み失敗などの空状態に出す再試行ボタン
        static var actionRetry: LocalizedStringResource {
            LocalizedStringResource("common.action.retry", defaultValue: "再試行", table: "Common", bundle: L10n.bundle)
        }
        /// {from}の一人称 {value} — 呼称表のマスの読み上げ — 引数: from (string), value (string)
        static func callMatrixFirstPersonA11y(from: String, value: String) -> LocalizedStringResource {
            LocalizedStringResource("common.call_matrix.first_person.a11y", defaultValue: "\(from)の一人称 \(value)", table: "Common", bundle: L10n.bundle)
        }
        /// 一人称 — 呼称表の凡例。黒いマスは自分の呼び方
        static var callMatrixLegendFirstPerson: LocalizedStringResource {
            LocalizedStringResource("common.call_matrix.legend.first_person", defaultValue: "一人称", table: "Common", bundle: L10n.bundle)
        }
        /// 選んだ組 — 呼称表の凡例。枠のマスは選んでいる 2 人
        static var callMatrixLegendSelected: LocalizedStringResource {
            LocalizedStringResource("common.call_matrix.legend.selected", defaultValue: "選んだ組", table: "Common", bundle: L10n.bundle)
        }
        /// プロデューサー — 呼称表の P の列の読み上げ
        static var callMatrixProducerA11y: LocalizedStringResource {
            LocalizedStringResource("common.call_matrix.producer.a11y", defaultValue: "プロデューサー", table: "Common", bundle: L10n.bundle)
        }
        /// {name}の行 — 呼称表の行の読み上げ — 引数: name (string)
        static func callMatrixRowA11y(name: String) -> LocalizedStringResource {
            LocalizedStringResource("common.call_matrix.row.a11y", defaultValue: "\(name)の行", table: "Common", bundle: L10n.bundle)
        }
        /// {from}から{to}へ {value} — 呼称表のマスの読み上げ — 引数: from (string), to (string), value (string)
        static func callMatrixToMemberA11y(from: String, to: String, value: String) -> LocalizedStringResource {
            LocalizedStringResource("common.call_matrix.to_member.a11y", defaultValue: "\(from)から\(to)へ \(value)", table: "Common", bundle: L10n.bundle)
        }
        /// {from}からプロデューサーへ {value} — 呼称表のマスの読み上げ — 引数: from (string), value (string)
        static func callMatrixToProducerA11y(from: String, value: String) -> LocalizedStringResource {
            LocalizedStringResource("common.call_matrix.to_producer.a11y", defaultValue: "\(from)からプロデューサーへ \(value)", table: "Common", bundle: L10n.bundle)
        }
        /// 未登録 — 呼び方が登録されていないマスの読み上げ
        static var callMatrixUnregisteredA11y: LocalizedStringResource {
            LocalizedStringResource("common.call_matrix.unregistered.a11y", defaultValue: "未登録", table: "Common", bundle: L10n.bundle)
        }
        /// エラー — 失敗を知らせる見出し
        static var errorTitle: LocalizedStringResource {
            LocalizedStringResource("common.error.title", defaultValue: "エラー", table: "Common", bundle: L10n.bundle)
        }
        /// 投稿・投票にはログインが必要です — ログインの案内の既定の文
        static var signInPromptMessage: LocalizedStringResource {
            LocalizedStringResource("common.sign_in_prompt.message", defaultValue: "投稿・投票にはログインが必要です", table: "Common", bundle: L10n.bundle)
        }
    }
}
