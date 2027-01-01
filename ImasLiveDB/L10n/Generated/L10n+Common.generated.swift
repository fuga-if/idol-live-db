// 生成物: i18n/catalog/common.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/common.json の文言 (表 Common)
    enum Common {
        /// 適用 — 絞り込みを当てるボタン
        static var actionApply: LocalizedStringResource {
            LocalizedStringResource("common.action.apply", defaultValue: "適用", table: "Common", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// キャンセル — やめるボタン
        static var actionCancel: LocalizedStringResource {
            LocalizedStringResource("common.action.cancel", defaultValue: "キャンセル", table: "Common", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 閉じる — 閉じるボタン
        static var actionClose: LocalizedStringResource {
            LocalizedStringResource("common.action.close", defaultValue: "閉じる", table: "Common", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 編集 — 編集のボタン
        static var actionEdit: LocalizedStringResource {
            LocalizedStringResource("common.action.edit", defaultValue: "編集", table: "Common", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ログイン — ログインの案内のボタン
        static var actionLogin: LocalizedStringResource {
            LocalizedStringResource("common.action.login", defaultValue: "ログイン", table: "Common", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 設定を開く — 端末の設定アプリを開くボタン
        static var actionOpenSettings: LocalizedStringResource {
            LocalizedStringResource("common.action.open_settings", defaultValue: "設定を開く", table: "Common", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 再試行 — 読み込み失敗などの空状態に出す再試行ボタン
        static var actionRetry: LocalizedStringResource {
            LocalizedStringResource("common.action.retry", defaultValue: "再試行", table: "Common", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 選択 — 選ぶボタン
        static var actionSelect: LocalizedStringResource {
            LocalizedStringResource("common.action.select", defaultValue: "選択", table: "Common", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {from}の一人称 {value} — 呼称表のマスの読み上げ — 引数: from (string), value (string)
        static func callMatrixFirstPersonA11y(from: String, value: String) -> LocalizedStringResource {
            LocalizedStringResource("common.call_matrix.first_person.a11y", defaultValue: "\(from)の一人称 \(value)", table: "Common", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 一人称 — 呼称表の凡例。黒いマスは自分の呼び方
        static var callMatrixLegendFirstPerson: LocalizedStringResource {
            LocalizedStringResource("common.call_matrix.legend.first_person", defaultValue: "一人称", table: "Common", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 選んだ組 — 呼称表の凡例。枠のマスは選んでいる 2 人
        static var callMatrixLegendSelected: LocalizedStringResource {
            LocalizedStringResource("common.call_matrix.legend.selected", defaultValue: "選んだ組", table: "Common", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プロデューサー — 呼称表の P の列の読み上げ
        static var callMatrixProducerA11y: LocalizedStringResource {
            LocalizedStringResource("common.call_matrix.producer.a11y", defaultValue: "プロデューサー", table: "Common", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name}の行 — 呼称表の行の読み上げ — 引数: name (string)
        static func callMatrixRowA11y(name: String) -> LocalizedStringResource {
            LocalizedStringResource("common.call_matrix.row.a11y", defaultValue: "\(name)の行", table: "Common", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {from}から{to}へ {value} — 呼称表のマスの読み上げ — 引数: from (string), to (string), value (string)
        static func callMatrixToMemberA11y(from: String, to: String, value: String) -> LocalizedStringResource {
            LocalizedStringResource("common.call_matrix.to_member.a11y", defaultValue: "\(from)から\(to)へ \(value)", table: "Common", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {from}からプロデューサーへ {value} — 呼称表のマスの読み上げ — 引数: from (string), value (string)
        static func callMatrixToProducerA11y(from: String, value: String) -> LocalizedStringResource {
            LocalizedStringResource("common.call_matrix.to_producer.a11y", defaultValue: "\(from)からプロデューサーへ \(value)", table: "Common", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 未登録 — 呼び方が登録されていないマスの読み上げ
        static var callMatrixUnregisteredA11y: LocalizedStringResource {
            LocalizedStringResource("common.call_matrix.unregistered.a11y", defaultValue: "未登録", table: "Common", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 保存できませんでした: {reason} — reason は OS のエラー文 — 引数: reason (string)
        static func errorSaveFailed(reason: String) -> LocalizedStringResource {
            LocalizedStringResource("common.error.save_failed", defaultValue: "保存できませんでした: \(reason)", table: "Common", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 保存失敗: {reason} — reason は OS のエラー文 — 引数: reason (string)
        static func errorSaveFailedShort(reason: String) -> LocalizedStringResource {
            LocalizedStringResource("common.error.save_failed_short", defaultValue: "保存失敗: \(reason)", table: "Common", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 送信できませんでした — 失敗の見出し
        static var errorSendFailed: LocalizedStringResource {
            LocalizedStringResource("common.error.send_failed", defaultValue: "送信できませんでした", table: "Common", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 送信に失敗しました: {reason} — reason は OS のエラー文 — 引数: reason (string)
        static func errorSendFailedReason(reason: String) -> LocalizedStringResource {
            LocalizedStringResource("common.error.send_failed_reason", defaultValue: "送信に失敗しました: \(reason)", table: "Common", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 認証の有効期限が切れています。再度サインインしてください。 — 送れなかった理由
        static var errorSessionExpired: LocalizedStringResource {
            LocalizedStringResource("common.error.session_expired", defaultValue: "認証の有効期限が切れています。再度サインインしてください。", table: "Common", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// エラー — 失敗を知らせる見出し
        static var errorTitle: LocalizedStringResource {
            LocalizedStringResource("common.error.title", defaultValue: "エラー", table: "Common", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 投稿が多すぎます。しばらく待ってからお試しください。 — 送れなかった理由
        static var errorTooManyPosts: LocalizedStringResource {
            LocalizedStringResource("common.error.too_many_posts", defaultValue: "投稿が多すぎます。しばらく待ってからお試しください。", table: "Common", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 時間をおいてもう一度お試しください。({reason}) — reason は OS のエラー文 — 引数: reason (string)
        static func errorTryLater(reason: String) -> LocalizedStringResource {
            LocalizedStringResource("common.error.try_later", defaultValue: "時間をおいてもう一度お試しください。(\(reason))", table: "Common", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// フィルタ条件を変更するか、フィルタを解除してください。 — 絞り込みで 1 件も残らなかったとき
        static var filterEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("common.filter_empty.message", defaultValue: "フィルタ条件を変更するか、フィルタを解除してください。", table: "Common", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当 — 自分の担当アイドル
        static var myPick: LocalizedStringResource {
            LocalizedStringResource("common.my_pick", defaultValue: "担当", table: "Common", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 任意 — 入力しなくてもよい欄
        static var optional: LocalizedStringResource {
            LocalizedStringResource("common.optional", defaultValue: "任意", table: "Common", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 投稿・投票にはログインが必要です — ログインの案内の既定の文
        static var signInPromptMessage: LocalizedStringResource {
            LocalizedStringResource("common.sign_in_prompt.message", defaultValue: "投稿・投票にはログインが必要です", table: "Common", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 保存中 — 保存している間の表示
        static var statusSaving: LocalizedStringResource {
            LocalizedStringResource("common.status.saving", defaultValue: "保存中", table: "Common", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 送信中 — 送っている間の表示
        static var statusSending: LocalizedStringResource {
            LocalizedStringResource("common.status.sending", defaultValue: "送信中", table: "Common", locale: L10n.locale, bundle: L10n.bundle)
        }
    }
}
