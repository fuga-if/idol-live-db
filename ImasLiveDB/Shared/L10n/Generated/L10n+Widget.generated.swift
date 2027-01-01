// 生成物: i18n/catalog/widget.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/widget.json の文言 (表 Widget)
    enum Widget {
        /// あと{days}日 — 次のライブまでの残り — 引数: days (int)
        static func nextLiveDaysLeft(days: Int) -> LocalizedStringResource {
            LocalizedStringResource("widget.next_live.days_left", defaultValue: "あと\(String(days))日", table: "Widget", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 直近のライブまでのカウントダウンを表示します。 — ウィジェットの選択画面の説明
        static var nextLiveDescription: LocalizedStringResource {
            LocalizedStringResource("widget.next_live.description", defaultValue: "直近のライブまでのカウントダウンを表示します。", table: "Widget", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 次のライブ情報なし — 次のライブが無いとき
        static var nextLiveEmpty: LocalizedStringResource {
            LocalizedStringResource("widget.next_live.empty", defaultValue: "次のライブ情報なし", table: "Widget", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 次のライブ — 次のライブのウィジェットの名前と見出し
        static var nextLiveTitle: LocalizedStringResource {
            LocalizedStringResource("widget.next_live.title", defaultValue: "次のライブ", table: "Widget", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 今日！ — 次のライブまでの残り (当日)
        static var nextLiveToday: LocalizedStringResource {
            LocalizedStringResource("widget.next_live.today", defaultValue: "今日！", table: "Widget", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アプリで画像を追加 — 担当の画像のウィジェットに画像が無いとき
        static var oshiAddImage: LocalizedStringResource {
            LocalizedStringResource("widget.oshi.add_image", defaultValue: "アプリで画像を追加", table: "Widget", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当を選択 — 担当の画像のウィジェットで担当を選んでいないとき
        static var oshiChoose: LocalizedStringResource {
            LocalizedStringResource("widget.oshi.choose", defaultValue: "担当を選択", table: "Widget", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 選んだアイドルの画像を表示。タップでアプリを開きます。 — ウィジェットの選択画面の説明
        static var oshiLaunchDescription: LocalizedStringResource {
            LocalizedStringResource("widget.oshi.launch.description", defaultValue: "選んだアイドルの画像を表示。タップでアプリを開きます。", table: "Widget", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当の画像（タップでアプリ） — ウィジェットの名前
        static var oshiLaunchTitle: LocalizedStringResource {
            LocalizedStringResource("widget.oshi.launch.title", defaultValue: "担当の画像（タップでアプリ）", table: "Widget", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 選んだアイドルの画像を表示。タップで次の画像に切り替わります。 — ウィジェットの選択画面の説明
        static var oshiSwitchDescription: LocalizedStringResource {
            LocalizedStringResource("widget.oshi.switch.description", defaultValue: "選んだアイドルの画像を表示。タップで次の画像に切り替わります。", table: "Widget", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当の画像（タップで切替） — ウィジェットの名前
        static var oshiSwitchTitle: LocalizedStringResource {
            LocalizedStringResource("widget.oshi.switch.title", defaultValue: "担当の画像（タップで切替）", table: "Widget", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// チケット締切が近いイベントを最大3件表示します。 — ウィジェットの選択画面の説明
        static var ticketDescription: LocalizedStringResource {
            LocalizedStringResource("widget.ticket.description", defaultValue: "チケット締切が近いイベントを最大3件表示します。", table: "Widget", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 締切近いチケットなし — チケット締切のウィジェットに出すものが無いとき
        static var ticketEmpty: LocalizedStringResource {
            LocalizedStringResource("widget.ticket.empty", defaultValue: "締切近いチケットなし", table: "Widget", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// チケット締切 — チケット締切のウィジェットの名前と見出し
        static var ticketTitle: LocalizedStringResource {
            LocalizedStringResource("widget.ticket.title", defaultValue: "チケット締切", table: "Widget", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 日替わりで1曲をピックして表示します。 — ウィジェットの選択画面の説明
        static var todaySongDescription: LocalizedStringResource {
            LocalizedStringResource("widget.today_song.description", defaultValue: "日替わりで1曲をピックして表示します。", table: "Widget", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 今日の1曲を準備中 — まだ曲が決まっていないとき
        static var todaySongPreparing: LocalizedStringResource {
            LocalizedStringResource("widget.today_song.preparing", defaultValue: "今日の1曲を準備中", table: "Widget", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 今日の1曲 — 今日の1曲のウィジェットの名前と見出し
        static var todaySongTitle: LocalizedStringResource {
            LocalizedStringResource("widget.today_song.title", defaultValue: "今日の1曲", table: "Widget", locale: L10n.locale, bundle: L10n.bundle)
        }
    }
}
