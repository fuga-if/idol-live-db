// 生成物: i18n/catalog/ledger.json → python3 tools/i18n/i18n.py generate。手で直さない。
package com.fugaif.imaslivedb.i18n.generated

import com.fugaif.imaslivedb.R
import com.fugaif.imaslivedb.i18n.DisplayText

/** i18n/catalog/ledger.json の文言。L10n.Ledger から引く (iOS の L10n.Ledger と同じ名前)。 */
object L10nLedger {
    /** 過去の参加からチケット代を取り込む — 家計簿の画面 */
    val backfillBanner: DisplayText get() = DisplayText.Res(R.string.ledger_backfill_banner)
    /** チケット代が未記録の公演が{count}件あります — 家計簿の画面 — 引数: count (count) */
    fun backfillBannerDetail(count: Int): DisplayText = DisplayText.Plural(R.plurals.ledger_backfill_banner_detail, count, listOf(count))
    /** 券種が複数ある公演は、選んだものだけ記録します。金額はあとから明細で直せます。 — 家計簿の画面 */
    val backfillFooter: DisplayText get() = DisplayText.Res(R.string.ledger_backfill_footer)
    /** 記録する — 家計簿の画面 */
    val backfillIncludeA11y: DisplayText get() = DisplayText.Res(R.string.ledger_backfill_include_a11y)
    /** 券種を選ぶ — 家計簿の画面 */
    val backfillPickTicket: DisplayText get() = DisplayText.Res(R.string.ledger_backfill_pick_ticket)
    /** 記録しない — 家計簿の画面 */
    val backfillSkip: DisplayText get() = DisplayText.Res(R.string.ledger_backfill_skip)
    /** チケット代を取り込む — 家計簿の画面 */
    val backfillTitle: DisplayText get() = DisplayText.Res(R.string.ledger_backfill_title)
    /** 削除 — 家計簿の画面 */
    val delete: DisplayText get() = DisplayText.Res(R.string.ledger_delete)
    /** 金額 — 家計簿の画面 */
    val editAmount: DisplayText get() = DisplayText.Res(R.string.ledger_edit_amount)
    /** 費目 — 支出の分類 */
    val editCategory: DisplayText get() = DisplayText.Res(R.string.ledger_edit_category)
    /** 日付 — 家計簿の画面 */
    val editDate: DisplayText get() = DisplayText.Res(R.string.ledger_edit_date)
    /** 金額を入れてください — 家計簿の画面 */
    val editErrorAmount: DisplayText get() = DisplayText.Res(R.string.ledger_edit_error_amount)
    /** 日付を選んでください — 家計簿の画面 */
    val editErrorDate: DisplayText get() = DisplayText.Res(R.string.ledger_edit_error_date)
    /** 桁が多すぎます (1 億円未満) — 家計簿の画面 */
    val editErrorTooLarge: DisplayText get() = DisplayText.Res(R.string.ledger_edit_error_too_large)
    /** 紐づけると「この遠征でいくら使ったか」が出ます。課金やグッズの通販は紐づけなくて構いません。 — 家計簿の画面 */
    val editLinkNote: DisplayText get() = DisplayText.Res(R.string.ledger_edit_link_note)
    /** メモ — 家計簿の画面 */
    val editMemo: DisplayText get() = DisplayText.Res(R.string.ledger_edit_memo)
    /** 公演 — 家計簿の画面 */
    val editShow: DisplayText get() = DisplayText.Res(R.string.ledger_edit_show)
    /** 支出を直す — 家計簿の画面 */
    val editTitle: DisplayText get() = DisplayText.Res(R.string.ledger_edit_title)
    /** 支出を足す — 家計簿の画面 */
    val editTitleNew: DisplayText get() = DisplayText.Res(R.string.ledger_edit_title_new)
    /** 右上の + から、チケット代や遠征費を足してください。アソビストアのグッズ代は「アソビストアの明細を入力」から購入履歴をまとめて取り込めます。 — 家計簿の画面 */
    val emptyMessage: DisplayText get() = DisplayText.Res(R.string.ledger_empty_message)
    /** まだ記録がありません — 家計簿の画面 */
    val emptyTitle: DisplayText get() = DisplayText.Res(R.string.ledger_empty_title)
    /** すべて — 家計簿の画面 */
    val filterAll: DisplayText get() = DisplayText.Res(R.string.ledger_filter_all)
    /** 公演あり — 公演に紐づけた支出だけ */
    val filterLinked: DisplayText get() = DisplayText.Res(R.string.ledger_filter_linked)
    /** 公演なし — 公演に紐づけていない支出だけ */
    val filterUnlinked: DisplayText get() = DisplayText.Res(R.string.ledger_filter_unlinked)
    /** {year}年 — 家計簿の画面 — 引数: year (string) */
    fun filterYear(year: String): DisplayText = DisplayText.Res(R.string.ledger_filter_year, listOf(year))
    /** 支出を入力 — 家計簿の画面 */
    val menuAdd: DisplayText get() = DisplayText.Res(R.string.ledger_menu_add)
    /** アソビストアの明細を入力 — アソビストア = 公式の通販サイト */
    val menuStore: DisplayText get() = DisplayText.Res(R.string.ledger_menu_store)
    /** 全期間 — 家計簿の画面 */
    val periodAll: DisplayText get() = DisplayText.Res(R.string.ledger_period_all)
    /** 月別 — 家計簿の画面 */
    val periodMonth: DisplayText get() = DisplayText.Res(R.string.ledger_period_month)
    /** 年別 — 家計簿の画面 */
    val periodYear: DisplayText get() = DisplayText.Res(R.string.ledger_period_year)
    /** 記録 — 家計簿の画面 */
    val record: DisplayText get() = DisplayText.Res(R.string.ledger_record)
    /** {count}件を記録 — 記録するボタン — 引数: count (count) */
    fun recordCount(count: Int): DisplayText = DisplayText.Plural(R.plurals.ledger_record_count, count, listOf(count))
    /** 参加した公演がありません。ライブに「参加」を付けると、ここに並びます。 — 支出を紐づける公演の一覧が空のとき */
    val showEmptyCombined: DisplayText get() = DisplayText.Res(R.string.ledger_show_empty_combined)
    /** 公演に紐づけない — 家計簿の画面 */
    val showNone: DisplayText get() = DisplayText.Res(R.string.ledger_show_none)
    /** 公演を選ぶ — 家計簿の画面 */
    val showPick: DisplayText get() = DisplayText.Res(R.string.ledger_show_pick)
    /** 公演を探す — 家計簿の画面 */
    val showSearch: DisplayText get() = DisplayText.Res(R.string.ledger_show_search)
    /** ポイント・値引き — 家計簿の画面 */
    val storeAdjustmentDiscount: DisplayText get() = DisplayText.Res(R.string.ledger_store_adjustment_discount)
    /** 送料・手数料 — 家計簿の画面 */
    val storeAdjustmentFee: DisplayText get() = DisplayText.Res(R.string.ledger_store_adjustment_fee)
    /** 一番多い費目に含めて記録します — 家計簿の画面 */
    val storeAdjustmentNote: DisplayText get() = DisplayText.Res(R.string.ledger_store_adjustment_note)
    /** その他の品目・送料など — 家計簿の画面 */
    val storeAdjustmentUnread: DisplayText get() = DisplayText.Res(R.string.ledger_store_adjustment_unread)
    /** この注文は記録済みです — 家計簿の画面 */
    val storeAlreadyRecorded: DisplayText get() = DisplayText.Res(R.string.ledger_store_already_recorded)
    /** 送料やポイントの値引きも含めて、実際に払った額で記録します。チケット代は公演の参加から記録するので、チケットは最初から外してあります。 — 家計簿の画面 */
    val storeAmountNote: DisplayText get() = DisplayText.Res(R.string.ledger_store_amount_note)
    /** 費目: {category} — 家計簿の画面 — 引数: category (core) */
    fun storeCategoryA11y(category: String): DisplayText = DisplayText.Res(R.string.ledger_store_category_a11y, listOf(category))
    /** {year}年{month}月{day}日 — 家計簿の画面。month は月の数か名前 (monthLabel) — 引数: year (string), month (string), day (int) */
    fun storeDate(year: String, month: String, day: Int): DisplayText = DisplayText.Res(R.string.ledger_store_date, listOf(year, month, day))
    /** 記録から外す — 家計簿の画面 */
    val storeExcludeA11y: DisplayText get() = DisplayText.Res(R.string.ledger_store_exclude_a11y)
    /** 取り込み方 — 家計簿の画面 */
    val storeGuide: DisplayText get() = DisplayText.Res(R.string.ledger_store_guide)
    /** 記録に含める — 家計簿の画面 */
    val storeIncludeA11y: DisplayText get() = DisplayText.Res(R.string.ledger_store_include_a11y)
    /** 「購入完了のご連絡」メールの本文を貼っても読めます。メールなら品名まで入ります。 — 購入完了のご連絡 はメールの件名 */
    val storeMailNote: DisplayText get() = DisplayText.Res(R.string.ledger_store_mail_note)
    /** 購入履歴を開く — 家計簿の画面 */
    val storeOpenHistory: DisplayText get() = DisplayText.Res(R.string.ledger_store_open_history)
    /** 注文番号 {number} — 家計簿の画面 — 引数: number (string) */
    fun storeOrderNumber(number: String): DisplayText = DisplayText.Res(R.string.ledger_store_order_number, listOf(number))
    /** 注文を読み取れませんでした。購入履歴は表の見出しの行から、メールは「【注文番号】」から「【お買上金額】」までが入るように貼ってください。 — 【…】はアソビストアのメールの文字 */
    val storeParseFailed: DisplayText get() = DisplayText.Res(R.string.ledger_store_parse_failed)
    /** 貼り付け — 家計簿の画面 */
    val storePaste: DisplayText get() = DisplayText.Res(R.string.ledger_store_paste)
    /** ペースト — クリップボードから貼るボタン。上の手順の「ペースト」がこのボタンを指す */
    val storePasteButton: DisplayText get() = DisplayText.Res(R.string.ledger_store_paste_button)
    /** または、ここに直接貼り付け — 家計簿の画面 */
    val storePastePrompt: DisplayText get() = DisplayText.Res(R.string.ledger_store_paste_prompt)
    /** {quantity}点 {amount} — 数量と小計 — 引数: quantity (int), amount (core) */
    fun storeQuantityAmount(quantity: Int, amount: String): DisplayText = DisplayText.Res(R.string.ledger_store_quantity_amount, listOf(quantity, amount))
    /** 点 — 商品の個数の単位 */
    val storeQuantityUnit: DisplayText get() = DisplayText.Res(R.string.ledger_store_quantity_unit)
    /** 記録する数 — 家計簿の画面 */
    val storeRecordQuantity: DisplayText get() = DisplayText.Res(R.string.ledger_store_record_quantity)
    /** 別の明細を貼り直す — 家計簿の画面 */
    val storeReset: DisplayText get() = DisplayText.Res(R.string.ledger_store_reset)
    /** 「購入履歴一覧」の表を、見出しから最後の行まで選んでコピーする — 購入履歴一覧 はアソビストアの画面の文字 */
    val storeStepCopy: DisplayText get() = DisplayText.Res(R.string.ledger_store_step_copy)
    /** アソビストアの購入履歴を開く — 家計簿の画面 */
    val storeStepOpen: DisplayText get() = DisplayText.Res(R.string.ledger_store_step_open)
    /** 下の「ペースト」を押す — ペースト は iOS の標準のボタン */
    val storeStepPaste: DisplayText get() = DisplayText.Res(R.string.ledger_store_step_paste)
    /** アソビストアの明細 — 家計簿の画面 */
    val storeTitle: DisplayText get() = DisplayText.Res(R.string.ledger_store_title)
    /** 記録する額 — 家計簿の画面 */
    val storeTotal: DisplayText get() = DisplayText.Res(R.string.ledger_store_total)
    /** 読み取れなかった品目があります。額は合計に含めています — 家計簿の画面 */
    val storeUnreadItems: DisplayText get() = DisplayText.Res(R.string.ledger_store_unread_items)
    /** {count}件 — 記録の件数 — 引数: count (count) */
    fun summaryCount(count: Int): DisplayText = DisplayText.Plural(R.plurals.ledger_summary_count, count, listOf(count))
    /** 1公演あたり — 家計簿の画面 */
    val summaryPerShow: DisplayText get() = DisplayText.Res(R.string.ledger_summary_per_show)
    /** 公演数 — 家計簿の画面 */
    val summaryShows: DisplayText get() = DisplayText.Res(R.string.ledger_summary_shows)
    /** 使った額 — 家計簿の画面 */
    val summaryTitle: DisplayText get() = DisplayText.Res(R.string.ledger_summary_title)
    /** 遠征費 — 家計簿の画面 */
    val summaryTravel: DisplayText get() = DisplayText.Res(R.string.ledger_summary_travel)
    /** 記録する金額 — 家計簿の画面 */
    val ticketAmount: DisplayText get() = DisplayText.Res(R.string.ledger_ticket_amount)
    /** {kind}で参加 — kind は 現地・配信 など — 引数: kind (core) */
    fun ticketAttendedAs(kind: String): DisplayText = DisplayText.Res(R.string.ledger_ticket_attended_as, listOf(kind))
    /** 推定 — チケット代の推定額の印 */
    val ticketEstimate: DisplayText get() = DisplayText.Res(R.string.ledger_ticket_estimate)
    /** 券種 — チケット代を記録する画面の見出し */
    val ticketKinds: DisplayText get() = DisplayText.Res(R.string.ledger_ticket_kinds)
    /** 手数料や先行の差額を含めたいときは、ここで直してください。 — 家計簿の画面 */
    val ticketNote: DisplayText get() = DisplayText.Res(R.string.ledger_ticket_note)
    /** この公演 — 公演の名前が引けないときの代わり */
    val ticketThisShow: DisplayText get() = DisplayText.Res(R.string.ledger_ticket_this_show)
    /** チケット代を記録 — 家計簿の画面 */
    val ticketTitle: DisplayText get() = DisplayText.Res(R.string.ledger_ticket_title)
    /** 収支 — 家計簿の画面の題 */
    val title: DisplayText get() = DisplayText.Res(R.string.ledger_title)
    /** 支出の削除 — 保存できなかったときの知らせに入る操作の名前 */
    val writeExpenseDelete: DisplayText get() = DisplayText.Res(R.string.ledger_write_expense_delete)
    /** 支出の保存 — 保存できなかったときの知らせに入る操作の名前 */
    val writeExpenseSave: DisplayText get() = DisplayText.Res(R.string.ledger_write_expense_save)
    /** 明細の取り込み — 保存できなかったときの知らせに入る操作の名前 */
    val writeStoreImport: DisplayText get() = DisplayText.Res(R.string.ledger_write_store_import)
    /** チケット代の記録 — 失敗の知らせに入る操作の名前 */
    val writeTicket: DisplayText get() = DisplayText.Res(R.string.ledger_write_ticket)
}
