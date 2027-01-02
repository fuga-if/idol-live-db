// 生成物: i18n/catalog/ledger.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/ledger.json の文言 (表 Ledger)
    enum Ledger {
        /// 過去の参加からチケット代を取り込む — 家計簿の画面
        static var backfillBanner: LocalizedStringResource {
            LocalizedStringResource("ledger.backfill.banner", defaultValue: "過去の参加からチケット代を取り込む", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// チケット代が未記録の公演が{count}件あります — 家計簿の画面 — 引数: count (count)
        static func backfillBannerDetail(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("ledger.backfill.banner_detail", defaultValue: "チケット代が未記録の公演が\(count)件あります", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 券種が複数ある公演は、選んだものだけ記録します。金額はあとから明細で直せます。 — 家計簿の画面
        static var backfillFooter: LocalizedStringResource {
            LocalizedStringResource("ledger.backfill.footer", defaultValue: "券種が複数ある公演は、選んだものだけ記録します。金額はあとから明細で直せます。", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 記録する — 家計簿の画面
        static var backfillIncludeA11y: LocalizedStringResource {
            LocalizedStringResource("ledger.backfill.include.a11y", defaultValue: "記録する", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 券種を選ぶ — 家計簿の画面
        static var backfillPickTicket: LocalizedStringResource {
            LocalizedStringResource("ledger.backfill.pick_ticket", defaultValue: "券種を選ぶ", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 記録しない — 家計簿の画面
        static var backfillSkip: LocalizedStringResource {
            LocalizedStringResource("ledger.backfill.skip", defaultValue: "記録しない", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// チケット代を取り込む — 家計簿の画面
        static var backfillTitle: LocalizedStringResource {
            LocalizedStringResource("ledger.backfill.title", defaultValue: "チケット代を取り込む", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 削除 — 家計簿の画面
        static var delete: LocalizedStringResource {
            LocalizedStringResource("ledger.delete", defaultValue: "削除", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 金額 — 家計簿の画面
        static var editAmount: LocalizedStringResource {
            LocalizedStringResource("ledger.edit.amount", defaultValue: "金額", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 費目 — 支出の分類
        static var editCategory: LocalizedStringResource {
            LocalizedStringResource("ledger.edit.category", defaultValue: "費目", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 日付 — 家計簿の画面
        static var editDate: LocalizedStringResource {
            LocalizedStringResource("ledger.edit.date", defaultValue: "日付", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 金額を入れてください — 家計簿の画面
        static var editErrorAmount: LocalizedStringResource {
            LocalizedStringResource("ledger.edit.error.amount", defaultValue: "金額を入れてください", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 日付を選んでください — 家計簿の画面
        static var editErrorDate: LocalizedStringResource {
            LocalizedStringResource("ledger.edit.error.date", defaultValue: "日付を選んでください", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 桁が多すぎます (1 億円未満) — 家計簿の画面
        static var editErrorTooLarge: LocalizedStringResource {
            LocalizedStringResource("ledger.edit.error.too_large", defaultValue: "桁が多すぎます (1 億円未満)", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 紐づけると「この遠征でいくら使ったか」が出ます。課金やグッズの通販は紐づけなくて構いません。 — 家計簿の画面
        static var editLinkNote: LocalizedStringResource {
            LocalizedStringResource("ledger.edit.link_note", defaultValue: "紐づけると「この遠征でいくら使ったか」が出ます。課金やグッズの通販は紐づけなくて構いません。", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// メモ — 家計簿の画面
        static var editMemo: LocalizedStringResource {
            LocalizedStringResource("ledger.edit.memo", defaultValue: "メモ", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演 — 家計簿の画面
        static var editShow: LocalizedStringResource {
            LocalizedStringResource("ledger.edit.show", defaultValue: "公演", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 支出を直す — 家計簿の画面
        static var editTitle: LocalizedStringResource {
            LocalizedStringResource("ledger.edit.title", defaultValue: "支出を直す", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 支出を足す — 家計簿の画面
        static var editTitleNew: LocalizedStringResource {
            LocalizedStringResource("ledger.edit.title_new", defaultValue: "支出を足す", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演との紐づけを外す — 家計簿の画面
        static var editUnlink: LocalizedStringResource {
            LocalizedStringResource("ledger.edit.unlink", defaultValue: "公演との紐づけを外す", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 右上の + から、チケット代や遠征費を足してください。アソビストアのグッズ代は「アソビストアの明細を入力」から購入履歴をまとめて取り込めます。 — 家計簿の画面
        static var emptyMessage: LocalizedStringResource {
            LocalizedStringResource("ledger.empty.message", defaultValue: "右上の + から、チケット代や遠征費を足してください。アソビストアのグッズ代は「アソビストアの明細を入力」から購入履歴をまとめて取り込めます。", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まだ記録がありません — 家計簿の画面
        static var emptyTitle: LocalizedStringResource {
            LocalizedStringResource("ledger.empty.title", defaultValue: "まだ記録がありません", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// すべて — 家計簿の画面
        static var filterAll: LocalizedStringResource {
            LocalizedStringResource("ledger.filter.all", defaultValue: "すべて", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演あり — 公演に紐づけた支出だけ
        static var filterLinked: LocalizedStringResource {
            LocalizedStringResource("ledger.filter.linked", defaultValue: "公演あり", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演なし — 公演に紐づけていない支出だけ
        static var filterUnlinked: LocalizedStringResource {
            LocalizedStringResource("ledger.filter.unlinked", defaultValue: "公演なし", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {year}年 — 家計簿の画面 — 引数: year (string)
        static func filterYear(year: String) -> LocalizedStringResource {
            LocalizedStringResource("ledger.filter.year", defaultValue: "\(year)年", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 支出を入力 — 家計簿の画面
        static var menuAdd: LocalizedStringResource {
            LocalizedStringResource("ledger.menu.add", defaultValue: "支出を入力", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アソビストアの明細を入力 — アソビストア = 公式の通販サイト
        static var menuStore: LocalizedStringResource {
            LocalizedStringResource("ledger.menu.store", defaultValue: "アソビストアの明細を入力", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全期間 — 家計簿の画面
        static var periodAll: LocalizedStringResource {
            LocalizedStringResource("ledger.period.all", defaultValue: "全期間", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 月別 — 家計簿の画面
        static var periodMonth: LocalizedStringResource {
            LocalizedStringResource("ledger.period.month", defaultValue: "月別", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 年別 — 家計簿の画面
        static var periodYear: LocalizedStringResource {
            LocalizedStringResource("ledger.period.year", defaultValue: "年別", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 記録 — 家計簿の画面
        static var record: LocalizedStringResource {
            LocalizedStringResource("ledger.record", defaultValue: "記録", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}件を記録 — 記録するボタン — 引数: count (count)
        static func recordCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("ledger.record_count", defaultValue: "\(count)件を記録", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブに「参加」を付けると、ここに並びます。 — 家計簿の画面
        static var showEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("ledger.show.empty.message", defaultValue: "ライブに「参加」を付けると、ここに並びます。", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 参加した公演がありません — 家計簿の画面
        static var showEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("ledger.show.empty.title", defaultValue: "参加した公演がありません", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 紐づけた公演 — 名前が引けないときの代わり
        static var showLinked: LocalizedStringResource {
            LocalizedStringResource("ledger.show.linked", defaultValue: "紐づけた公演", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演に紐づけない — 家計簿の画面
        static var showNone: LocalizedStringResource {
            LocalizedStringResource("ledger.show.none", defaultValue: "公演に紐づけない", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演を選ぶ — 家計簿の画面
        static var showPick: LocalizedStringResource {
            LocalizedStringResource("ledger.show.pick", defaultValue: "公演を選ぶ", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演を探す — 家計簿の画面
        static var showSearch: LocalizedStringResource {
            LocalizedStringResource("ledger.show.search", defaultValue: "公演を探す", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ポイント・値引き — 家計簿の画面
        static var storeAdjustmentDiscount: LocalizedStringResource {
            LocalizedStringResource("ledger.store.adjustment.discount", defaultValue: "ポイント・値引き", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 送料・手数料 — 家計簿の画面
        static var storeAdjustmentFee: LocalizedStringResource {
            LocalizedStringResource("ledger.store.adjustment.fee", defaultValue: "送料・手数料", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 一番多い費目に含めて記録します — 家計簿の画面
        static var storeAdjustmentNote: LocalizedStringResource {
            LocalizedStringResource("ledger.store.adjustment.note", defaultValue: "一番多い費目に含めて記録します", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// その他の品目・送料など — 家計簿の画面
        static var storeAdjustmentUnread: LocalizedStringResource {
            LocalizedStringResource("ledger.store.adjustment.unread", defaultValue: "その他の品目・送料など", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この注文は記録済みです — 家計簿の画面
        static var storeAlreadyRecorded: LocalizedStringResource {
            LocalizedStringResource("ledger.store.already_recorded", defaultValue: "この注文は記録済みです", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 送料やポイントの値引きも含めて、実際に払った額で記録します。チケット代は公演の参加から記録するので、チケットは最初から外してあります。 — 家計簿の画面
        static var storeAmountNote: LocalizedStringResource {
            LocalizedStringResource("ledger.store.amount_note", defaultValue: "送料やポイントの値引きも含めて、実際に払った額で記録します。チケット代は公演の参加から記録するので、チケットは最初から外してあります。", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 費目: {category} — 家計簿の画面 — 引数: category (core)
        static func storeCategoryA11y(category: String) -> LocalizedStringResource {
            LocalizedStringResource("ledger.store.category.a11y", defaultValue: "費目: \(category)", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {year}年{month}月{day}日 — 家計簿の画面。month は月の数か名前 (monthLabel) — 引数: year (string), month (string), day (int)
        static func storeDate(year: String, month: String, day: Int) -> LocalizedStringResource {
            LocalizedStringResource("ledger.store.date", defaultValue: "\(year)年\(month)月\(String(day))日", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 記録から外す — 家計簿の画面
        static var storeExcludeA11y: LocalizedStringResource {
            LocalizedStringResource("ledger.store.exclude.a11y", defaultValue: "記録から外す", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 取り込み方 — 家計簿の画面
        static var storeGuide: LocalizedStringResource {
            LocalizedStringResource("ledger.store.guide", defaultValue: "取り込み方", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 記録に含める — 家計簿の画面
        static var storeIncludeA11y: LocalizedStringResource {
            LocalizedStringResource("ledger.store.include.a11y", defaultValue: "記録に含める", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「購入完了のご連絡」メールの本文を貼っても読めます。メールなら品名まで入ります。 — 購入完了のご連絡 はメールの件名
        static var storeMailNote: LocalizedStringResource {
            LocalizedStringResource("ledger.store.mail_note", defaultValue: "「購入完了のご連絡」メールの本文を貼っても読めます。メールなら品名まで入ります。", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 購入履歴を開く — 家計簿の画面
        static var storeOpenHistory: LocalizedStringResource {
            LocalizedStringResource("ledger.store.open_history", defaultValue: "購入履歴を開く", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 注文番号 {number} — 家計簿の画面 — 引数: number (string)
        static func storeOrderNumber(number: String) -> LocalizedStringResource {
            LocalizedStringResource("ledger.store.order_number", defaultValue: "注文番号 \(number)", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 注文を読み取れませんでした。購入履歴は表の見出しの行から、メールは「【注文番号】」から「【お買上金額】」までが入るように貼ってください。 — 【…】はアソビストアのメールの文字
        static var storeParseFailed: LocalizedStringResource {
            LocalizedStringResource("ledger.store.parse_failed", defaultValue: "注文を読み取れませんでした。購入履歴は表の見出しの行から、メールは「【注文番号】」から「【お買上金額】」までが入るように貼ってください。", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 貼り付け — 家計簿の画面
        static var storePaste: LocalizedStringResource {
            LocalizedStringResource("ledger.store.paste", defaultValue: "貼り付け", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// または、ここに直接貼り付け — 家計簿の画面
        static var storePastePrompt: LocalizedStringResource {
            LocalizedStringResource("ledger.store.paste_prompt", defaultValue: "または、ここに直接貼り付け", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {quantity}点 {amount} — 数量と小計 — 引数: quantity (int), amount (core)
        static func storeQuantityAmount(quantity: Int, amount: String) -> LocalizedStringResource {
            LocalizedStringResource("ledger.store.quantity_amount", defaultValue: "\(String(quantity))点 \(amount)", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 点 — 商品の個数の単位
        static var storeQuantityUnit: LocalizedStringResource {
            LocalizedStringResource("ledger.store.quantity_unit", defaultValue: "点", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 記録する数 — 家計簿の画面
        static var storeRecordQuantity: LocalizedStringResource {
            LocalizedStringResource("ledger.store.record_quantity", defaultValue: "記録する数", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 別の明細を貼り直す — 家計簿の画面
        static var storeReset: LocalizedStringResource {
            LocalizedStringResource("ledger.store.reset", defaultValue: "別の明細を貼り直す", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「購入履歴一覧」の表を、見出しから最後の行まで選んでコピーする — 購入履歴一覧 はアソビストアの画面の文字
        static var storeStepCopy: LocalizedStringResource {
            LocalizedStringResource("ledger.store.step_copy", defaultValue: "「購入履歴一覧」の表を、見出しから最後の行まで選んでコピーする", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アソビストアの購入履歴を開く — 家計簿の画面
        static var storeStepOpen: LocalizedStringResource {
            LocalizedStringResource("ledger.store.step_open", defaultValue: "アソビストアの購入履歴を開く", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 下の「ペースト」を押す — ペースト は iOS の標準のボタン
        static var storeStepPaste: LocalizedStringResource {
            LocalizedStringResource("ledger.store.step_paste", defaultValue: "下の「ペースト」を押す", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アソビストアの明細 — 家計簿の画面
        static var storeTitle: LocalizedStringResource {
            LocalizedStringResource("ledger.store.title", defaultValue: "アソビストアの明細", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 記録する額 — 家計簿の画面
        static var storeTotal: LocalizedStringResource {
            LocalizedStringResource("ledger.store.total", defaultValue: "記録する額", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 読み取れなかった品目があります。額は合計に含めています — 家計簿の画面
        static var storeUnreadItems: LocalizedStringResource {
            LocalizedStringResource("ledger.store.unread_items", defaultValue: "読み取れなかった品目があります。額は合計に含めています", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}件 — 記録の件数 — 引数: count (count)
        static func summaryCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("ledger.summary.count", defaultValue: "\(count)件", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 1公演あたり — 家計簿の画面
        static var summaryPerShow: LocalizedStringResource {
            LocalizedStringResource("ledger.summary.per_show", defaultValue: "1公演あたり", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演数 — 家計簿の画面
        static var summaryShows: LocalizedStringResource {
            LocalizedStringResource("ledger.summary.shows", defaultValue: "公演数", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 使った額 — 家計簿の画面
        static var summaryTitle: LocalizedStringResource {
            LocalizedStringResource("ledger.summary.title", defaultValue: "使った額", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 遠征費 — 家計簿の画面
        static var summaryTravel: LocalizedStringResource {
            LocalizedStringResource("ledger.summary.travel", defaultValue: "遠征費", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 記録する金額 — 家計簿の画面
        static var ticketAmount: LocalizedStringResource {
            LocalizedStringResource("ledger.ticket.amount", defaultValue: "記録する金額", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {kind}で参加 — kind は 現地・配信 など — 引数: kind (core)
        static func ticketAttendedAs(kind: String) -> LocalizedStringResource {
            LocalizedStringResource("ledger.ticket.attended_as", defaultValue: "\(kind)で参加", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 推定 — チケット代の推定額の印
        static var ticketEstimate: LocalizedStringResource {
            LocalizedStringResource("ledger.ticket.estimate", defaultValue: "推定", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 手数料や先行の差額を含めたいときは、ここで直してください。 — 家計簿の画面
        static var ticketNote: LocalizedStringResource {
            LocalizedStringResource("ledger.ticket.note", defaultValue: "手数料や先行の差額を含めたいときは、ここで直してください。", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この公演 — 公演の名前が引けないときの代わり
        static var ticketThisShow: LocalizedStringResource {
            LocalizedStringResource("ledger.ticket.this_show", defaultValue: "この公演", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// チケット代を記録 — 家計簿の画面
        static var ticketTitle: LocalizedStringResource {
            LocalizedStringResource("ledger.ticket.title", defaultValue: "チケット代を記録", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 収支 — 家計簿の画面の題
        static var title: LocalizedStringResource {
            LocalizedStringResource("ledger.title", defaultValue: "収支", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 家計簿の削除 — 失敗の知らせに入る操作の名前
        static var writeDelete: LocalizedStringResource {
            LocalizedStringResource("ledger.write.delete", defaultValue: "家計簿の削除", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 家計簿の保存 — 失敗の知らせに入る操作の名前
        static var writeSave: LocalizedStringResource {
            LocalizedStringResource("ledger.write.save", defaultValue: "家計簿の保存", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// チケット代の記録 — 失敗の知らせに入る操作の名前
        static var writeTicket: LocalizedStringResource {
            LocalizedStringResource("ledger.write.ticket", defaultValue: "チケット代の記録", table: "Ledger", locale: L10n.locale, bundle: L10n.bundle)
        }
    }
}
