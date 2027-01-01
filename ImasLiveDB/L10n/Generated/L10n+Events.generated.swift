// 生成物: i18n/catalog/events.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/events.json の文言 (表 Events)
    enum Events {
        /// 全公演に現地参加 — 全公演にまとめて現地参加を付ける行
        static var attendanceAllLive: LocalizedStringResource {
            LocalizedStringResource("events.attendance.all_live", defaultValue: "全公演に現地参加", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演ごとに参加形態を選べます。現地と配信のように複数付けられます（配信・ライブビューイングは開催があった公演のみ）。回収率には現地参加だけが数えられます。 — 参加の記録のシートの説明
        static var attendanceFooter: LocalizedStringResource {
            LocalizedStringResource("events.attendance.footer", defaultValue: "公演ごとに参加形態を選べます。現地と配信のように複数付けられます（配信・ライブビューイングは開催があった公演のみ）。回収率には現地参加だけが数えられます。", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演ごとに選ぶ — 見出し
        static var attendancePerShow: LocalizedStringResource {
            LocalizedStringResource("events.attendance.per_show", defaultValue: "公演ごとに選ぶ", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 参加した公演 — シートの題
        static var attendanceTitle: LocalizedStringResource {
            LocalizedStringResource("events.attendance.title", defaultValue: "参加した公演", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}名 — 人数 — 引数: count (count)
        static func castCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.cast.count", defaultValue: "\(count)名", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全員集合！ — ブランドの全員が出演したとき
        static var castFull: LocalizedStringResource {
            LocalizedStringResource("events.cast.full", defaultValue: "全員集合！", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ゲスト — 出演者の役割
        static var castGuest: LocalizedStringResource {
            LocalizedStringResource("events.cast.guest", defaultValue: "ゲスト", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 主演 — 出演者の役割
        static var castLead: LocalizedStringResource {
            LocalizedStringResource("events.cast.lead", defaultValue: "主演", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {present}/{all} 名 — 出演した人数/ブランドの人数 — 引数: present (int), all (int)
        static func castRatio(present: Int, all: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.cast.ratio", defaultValue: "\(String(present))/\(String(all)) 名", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全 {present}/{all} 名 — 出演した人数/ブランドの人数 — 引数: present (int), all (int)
        static func castRatioTotal(present: Int, all: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.cast.ratio_total", defaultValue: "全 \(String(present))/\(String(all)) 名", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 披露ユニット — 出演したユニットの見出し
        static var castUnits: LocalizedStringResource {
            LocalizedStringResource("events.cast.units", defaultValue: "披露ユニット", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count} 着 — 衣装の数 — 引数: count (count)
        static func costumeCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.costume.count", defaultValue: "\(count) 着", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 衣装 — 見出し
        static var costumeHeader: LocalizedStringResource {
            LocalizedStringResource("events.costume.header", defaultValue: "衣装", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 個別衣装 — 1 人だけの衣装をまとめた行
        static var costumeIndividual: LocalizedStringResource {
            LocalizedStringResource("events.costume.individual", defaultValue: "個別衣装", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count} 公演で着用 — 衣装を着た公演の数 — 引数: count (count)
        static func costumeShowCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.costume.show_count", defaultValue: "\(count) 公演で着用", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}件 — 件数 — 引数: count (count)
        static func count(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.count", defaultValue: "\(count)件", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名前は、入れた人がマイページで「公演ページに名前を載せる」を選んだときだけ出ます。 — 公演ページの、セトリを入れた人の節
        static var creditFooter: LocalizedStringResource {
            LocalizedStringResource("events.credit.footer", defaultValue: "名前は、入れた人がマイページで「公演ページに名前を載せる」を選んだときだけ出ます。", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {names} ほか {count} 人 — 名前を載せる人と、載せない人の数 — 引数: names (string), count (count)
        static func creditNamesAnd(names: String, count: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.credit.names_and", defaultValue: "\(names) ほか \(count) 人", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞入力 — 公演ページの、セトリを入れた人の節
        static var creditRoleLyrics: LocalizedStringResource {
            LocalizedStringResource("events.credit.role_lyrics", defaultValue: "歌詞入力", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌唱者 — 公演ページの、セトリを入れた人の節
        static var creditRolePerformers: LocalizedStringResource {
            LocalizedStringResource("events.credit.role_performers", defaultValue: "歌唱者", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セトリ入力 — 公演ページの、セトリを入れた人の節
        static var creditRoleSetlist: LocalizedStringResource {
            LocalizedStringResource("events.credit.role_setlist", defaultValue: "セトリ入力", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// このセトリを入れた人 — 見出し
        static var creditTitle: LocalizedStringResource {
            LocalizedStringResource("events.credit.title", defaultValue: "このセトリを入れた人", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count} 人 — 名前を載せない人だけのとき — 引数: count (count)
        static func creditUnnamed(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.credit.unnamed", defaultValue: "\(count) 人", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 日付は YYYY-MM-DD 形式で入力してください — 保存できない理由
        static var editBadDate: LocalizedStringResource {
            LocalizedStringResource("events.edit.bad_date", defaultValue: "日付は YYYY-MM-DD 形式で入力してください", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 基本情報 — 編集画面の見出し
        static var editBasic: LocalizedStringResource {
            LocalizedStringResource("events.edit.basic", defaultValue: "基本情報", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 削除する — 確かめのボタン
        static var editDelete: LocalizedStringResource {
            LocalizedStringResource("events.edit.delete", defaultValue: "削除する", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 削除失敗: {reason} — reason は OS のエラー文 — 引数: reason (string)
        static func editDeleteFailed(reason: String) -> LocalizedStringResource {
            LocalizedStringResource("events.edit.delete_failed", defaultValue: "削除失敗: \(reason)", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// イベント追加 — 画面の題
        static var editEventCreate: LocalizedStringResource {
            LocalizedStringResource("events.edit.event_create", defaultValue: "イベント追加", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// イベント名 — 入力欄
        static var editEventName: LocalizedStringResource {
            LocalizedStringResource("events.edit.event_name", defaultValue: "イベント名", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// イベント編集 — 画面の題
        static var editEventUpdate: LocalizedStringResource {
            LocalizedStringResource("events.edit.event_update", defaultValue: "イベント編集", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 合同ブランド (カンマ区切り) — 入力欄
        static var editJointBrands: LocalizedStringResource {
            LocalizedStringResource("events.edit.joint_brands", defaultValue: "合同ブランド (カンマ区切り)", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 変更しない ({kind}) — kind はサーバの種別の値 — 引数: kind (string)
        static func editKeepKind(kind: String) -> LocalizedStringResource {
            LocalizedStringResource("events.edit.keep_kind", defaultValue: "変更しない (\(kind))", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 種別 — 入力欄
        static var editKind: LocalizedStringResource {
            LocalizedStringResource("events.edit.kind", defaultValue: "種別", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// イベント名を入力してください — 保存できない理由
        static var editNeedEventName: LocalizedStringResource {
            LocalizedStringResource("events.edit.need_event_name", defaultValue: "イベント名を入力してください", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演名と日付は必須です — 保存できない理由
        static var editNeedShowFields: LocalizedStringResource {
            LocalizedStringResource("events.edit.need_show_fields", defaultValue: "公演名と日付は必須です", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 保存に失敗しました (ID 未確定) — 保存の失敗
        static var editNoId: LocalizedStringResource {
            LocalizedStringResource("events.edit.no_id", defaultValue: "保存に失敗しました (ID 未確定)", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 補足 — 入力欄
        static var editNote: LocalizedStringResource {
            LocalizedStringResource("events.edit.note", defaultValue: "補足", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 出演形態 — 入力欄
        static var editPerformerType: LocalizedStringResource {
            LocalizedStringResource("events.edit.performer_type", defaultValue: "出演形態", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演追加 — 画面の題
        static var editShowCreate: LocalizedStringResource {
            LocalizedStringResource("events.edit.show_create", defaultValue: "公演追加", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 日付 (YYYY-MM-DD) — 入力欄
        static var editShowDate: LocalizedStringResource {
            LocalizedStringResource("events.edit.show_date", defaultValue: "日付 (YYYY-MM-DD)", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演名 — 入力欄
        static var editShowName: LocalizedStringResource {
            LocalizedStringResource("events.edit.show_name", defaultValue: "公演名", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演編集 — 画面の題
        static var editShowUpdate: LocalizedStringResource {
            LocalizedStringResource("events.edit.show_update", defaultValue: "公演編集", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 並び順 — 並べる順番の数字
        static var editSortOrder: LocalizedStringResource {
            LocalizedStringResource("events.edit.sort_order", defaultValue: "並び順", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 開演時刻 (HH:mm) — 入力欄
        static var editStartTime: LocalizedStringResource {
            LocalizedStringResource("events.edit.start_time", defaultValue: "開演時刻 (HH:mm)", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// チケット — 見出し
        static var editTicket: LocalizedStringResource {
            LocalizedStringResource("events.edit.ticket", defaultValue: "チケット", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 案内 URL (イベント全体) — 入力欄
        static var editTicketUrl: LocalizedStringResource {
            LocalizedStringResource("events.edit.ticket_url", defaultValue: "案内 URL (イベント全体)", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 未指定 — 選んでいないとき
        static var editUnset: LocalizedStringResource {
            LocalizedStringResource("events.edit.unset", defaultValue: "未指定", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 会場所在地 — 入力欄
        static var editVenueCity: LocalizedStringResource {
            LocalizedStringResource("events.edit.venue_city", defaultValue: "会場所在地", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 会場の形態 — 入力欄
        static var editVenueMode: LocalizedStringResource {
            LocalizedStringResource("events.edit.venue_mode", defaultValue: "会場の形態", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 参加済み — 絞り込みの札
        static var filterAttended: LocalizedStringResource {
            LocalizedStringResource("events.filter.attended", defaultValue: "参加済み", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// フィルタを解除 — 絞り込みを全部外すボタン
        static var filterClear: LocalizedStringResource {
            LocalizedStringResource("events.filter.clear", defaultValue: "フィルタを解除", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 除外: {kind} — 絞り込みの札。kind は種類の名前 — 引数: kind (string)
        static func filterExcluded(kind: String) -> LocalizedStringResource {
            LocalizedStringResource("events.filter.excluded", defaultValue: "除外: \(kind)", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// お気に入り — 絞り込みの札
        static var filterFavorite: LocalizedStringResource {
            LocalizedStringResource("events.filter.favorite", defaultValue: "お気に入り", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// メモあり — 絞り込みの札
        static var filterHasNote: LocalizedStringResource {
            LocalizedStringResource("events.filter.has_note", defaultValue: "メモあり", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 未参加 — 絞り込みの札
        static var filterNotAttended: LocalizedStringResource {
            LocalizedStringResource("events.filter.not_attended", defaultValue: "未参加", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// このセトリの「{title}」で折った本数です。この端末の中だけに残ります。 — サイリウムの本数を直すシートの説明 — 引数: title (string)
        static func glowstickFooter(title: String) -> LocalizedStringResource {
            LocalizedStringResource("events.glowstick.footer", defaultValue: "このセトリの「\(title)」で折った本数です。この端末の中だけに残ります。", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 本 — サイリウムの本数の単位 (数字の横)
        static var glowstickUnit: LocalizedStringResource {
            LocalizedStringResource("events.glowstick.unit", defaultValue: "本", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ブランド — 項目名
        static var infoBrand: LocalizedStringResource {
            LocalizedStringResource("events.info.brand", defaultValue: "ブランド", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// キャパ — 項目名
        static var infoCapacity: LocalizedStringResource {
            LocalizedStringResource("events.info.capacity", defaultValue: "キャパ", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}人 — 会場に入る人数 (桁区切り済み) — 引数: count (string)
        static func infoCapacityValue(count: String) -> LocalizedStringResource {
            LocalizedStringResource("events.info.capacity_value", defaultValue: "\(count)人", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// キャスト — 数の札
        static var infoCast: LocalizedStringResource {
            LocalizedStringResource("events.info.cast", defaultValue: "キャスト", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 日付 — 項目名
        static var infoDate: LocalizedStringResource {
            LocalizedStringResource("events.info.date", defaultValue: "日付", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 当落発表 {date} — date は日時 — 引数: date (string)
        static func infoLotteryResult(date: String) -> LocalizedStringResource {
            LocalizedStringResource("events.info.lottery_result", defaultValue: "当落発表 \(date)", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公式チケットページを開く — 公演ページの公演情報
        static var infoOpenOfficialTicket: LocalizedStringResource {
            LocalizedStringResource("events.info.open_official_ticket", defaultValue: "公式チケットページを開く", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 申込ページを開く — 公演ページの公演情報
        static var infoOpenSale: LocalizedStringResource {
            LocalizedStringResource("events.info.open_sale", defaultValue: "申込ページを開く", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// このライブの円盤を持っている — 印を付ける行
        static var infoOwnsDisc: LocalizedStringResource {
            LocalizedStringResource("events.info.owns_disc", defaultValue: "このライブの円盤を持っている", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 推定含む — 価格の注記
        static var infoPriceEstimated: LocalizedStringResource {
            LocalizedStringResource("events.info.price_estimated", defaultValue: "推定含む", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 申込を記録 — 公演ページの公演情報
        static var infoRecordAdd: LocalizedStringResource {
            LocalizedStringResource("events.info.record_add", defaultValue: "申込を記録", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 記録を変える — 公演ページの公演情報
        static var infoRecordChange: LocalizedStringResource {
            LocalizedStringResource("events.info.record_change", defaultValue: "記録を変える", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 記録を外す — 公演ページの公演情報
        static var infoRecordRemove: LocalizedStringResource {
            LocalizedStringResource("events.info.record_remove", defaultValue: "記録を外す", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 対象: {shows} — 受付の対象の公演 — 引数: shows (string)
        static func infoSaleTarget(shows: String) -> LocalizedStringResource {
            LocalizedStringResource("events.info.sale_target", defaultValue: "対象: \(shows)", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// チケット受付 — 見出し
        static var infoSales: LocalizedStringResource {
            LocalizedStringResource("events.info.sales", defaultValue: "チケット受付", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 受付を追加 — 公演ページの公演情報
        static var infoSalesAdd: LocalizedStringResource {
            LocalizedStringResource("events.info.sales_add", defaultValue: "受付を追加", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// チケット受付は未登録です — 公演ページの公演情報
        static var infoSalesEmpty: LocalizedStringResource {
            LocalizedStringResource("events.info.sales_empty", defaultValue: "チケット受付は未登録です", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 配信 — 項目名
        static var infoStream: LocalizedStringResource {
            LocalizedStringResource("events.info.stream", defaultValue: "配信", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name} (推定) — name は券の名前 — 引数: name (string)
        static func infoTicketEstimated(name: String) -> LocalizedStringResource {
            LocalizedStringResource("events.info.ticket_estimated", defaultValue: "\(name) (推定)", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲（延べ） — 数の札
        static var infoTotalSongs: LocalizedStringResource {
            LocalizedStringResource("events.info.total_songs", defaultValue: "曲（延べ）", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ユニーク曲 — 数の札。重なりを除いた曲数
        static var infoUniqueSongs: LocalizedStringResource {
            LocalizedStringResource("events.info.unique_songs", defaultValue: "ユニーク曲", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 会場 — 項目名
        static var infoVenue: LocalizedStringResource {
            LocalizedStringResource("events.info.venue", defaultValue: "会場", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 年度 — 項目名
        static var infoYear: LocalizedStringResource {
            LocalizedStringResource("events.info.year", defaultValue: "年度", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {year}年 — 公演ページの公演情報 — 引数: year (string)
        static func infoYearValue(year: String) -> LocalizedStringResource {
            LocalizedStringResource("events.info.year_value", defaultValue: "\(year)年", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// イベントを追加 — 追加のボタン
        static var listAdd: LocalizedStringResource {
            LocalizedStringResource("events.list.add", defaultValue: "イベントを追加", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// すべて — 開催済みの切り替え
        static var listAll: LocalizedStringResource {
            LocalizedStringResource("events.list.all", defaultValue: "すべて", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 畳む — 広げた一覧を戻す行
        static var listCollapse: LocalizedStringResource {
            LocalizedStringResource("events.list.collapse", defaultValue: "畳む", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 日 — 次の参加予定までの日数の単位。数字は隣に大きく出る
        static var listDaysUnit: LocalizedStringResource {
            LocalizedStringResource("events.list.days_unit", defaultValue: "日", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 日 — 次の参加予定まで 1 日のときの単位
        static var listDaysUnitOne: LocalizedStringResource {
            LocalizedStringResource("events.list.days_unit.one", defaultValue: "日", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// フィルタ条件に合うライブが見つかりませんでした。 — ライブの一覧
        static var listFilterEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("events.list.filter_empty.message", defaultValue: "フィルタ条件に合うライブが見つかりませんでした。", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ほかのアーカイブ — 隠れているアーカイブを広げる行
        static var listMoreArchives: LocalizedStringResource {
            LocalizedStringResource("events.list.more_archives", defaultValue: "ほかのアーカイブ", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ほかの受付 — 隠れている受付を広げる行
        static var listMoreSales: LocalizedStringResource {
            LocalizedStringResource("events.list.more_sales", defaultValue: "ほかの受付", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 次の参加予定 — ライブ一覧の頭の行
        static var listNextPlanned: LocalizedStringResource {
            LocalizedStringResource("events.list.next_planned", defaultValue: "次の参加予定", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 受付中のチケット — 見出し
        static var listOpenSales: LocalizedStringResource {
            LocalizedStringResource("events.list.open_sales", defaultValue: "受付中のチケット", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 開催済み — ライブの一覧の切り替え
        static var listPast: LocalizedStringResource {
            LocalizedStringResource("events.list.past", defaultValue: "開催済み", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 開催済みのライブはまだ登録されていません。 — ライブの一覧
        static var listPastEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("events.list.past_empty.message", defaultValue: "開催済みのライブはまだ登録されていません。", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 開催済みのライブがありません — ライブの一覧
        static var listPastEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("events.list.past_empty.title", defaultValue: "開催済みのライブがありません", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {date}\n当落発表 — 受付の行の右。1 行目が日付 — 引数: date (core)
        static func listResultDue(date: String) -> LocalizedStringResource {
            LocalizedStringResource("events.list.result_due", defaultValue: "\(date)\n当落発表", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 絞り込みを解除 — 打った語を消すボタン
        static var listSearchEmptyAction: LocalizedStringResource {
            LocalizedStringResource("events.list.search_empty.action", defaultValue: "絞り込みを解除", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「{query}」に一致するライブがありません — query は打った語 — 引数: query (string)
        static func listSearchEmptyMessage(query: String) -> LocalizedStringResource {
            LocalizedStringResource("events.list.search_empty.message", defaultValue: "「\(query)」に一致するライブがありません", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 絞り込み結果がありません — 検索で 1 件も残らなかったとき
        static var listSearchEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("events.list.search_empty.title", defaultValue: "絞り込み結果がありません", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブ名・会場 — 検索欄の薄い文字
        static var listSearchPrompt: LocalizedStringResource {
            LocalizedStringResource("events.list.search_prompt", defaultValue: "ライブ名・会場", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 見た公演 — 開催済みの切り替え
        static var listSeen: LocalizedStringResource {
            LocalizedStringResource("events.list.seen", defaultValue: "見た公演", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 本日開催 — ライブ一覧のタブ。公演のある日だけ出る
        static var listToday: LocalizedStringResource {
            LocalizedStringResource("events.list.today", defaultValue: "本日開催", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 見つかりませんでした — 本日開催のタブを絞った結果が 0 件
        static var listTodayEmpty: LocalizedStringResource {
            LocalizedStringResource("events.list.today_empty", defaultValue: "見つかりませんでした", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 今後の予定 — ライブの一覧の切り替え
        static var listUpcoming: LocalizedStringResource {
            LocalizedStringResource("events.list.upcoming", defaultValue: "今後の予定", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 現在、登録されている今後のライブはありません。「開催済み」タブもご確認ください。 — ライブの一覧
        static var listUpcomingEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("events.list.upcoming_empty.message", defaultValue: "現在、登録されている今後のライブはありません。「開催済み」タブもご確認ください。", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 今後の予定はありません — ライブの一覧
        static var listUpcomingEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("events.list.upcoming_empty.title", defaultValue: "今後の予定はありません", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 反映する — 確かめのボタン
        static var liveMemoApply: LocalizedStringResource {
            LocalizedStringResource("events.live_memo.apply", defaultValue: "反映する", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {show} のセトリとして {songs} 曲を書き込みます。 — 確かめの説明 — 引数: show (string), songs (int)
        static func liveMemoApplyConfirmMessage(show: String, songs: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.live_memo.apply_confirm.message", defaultValue: "\(show) のセトリとして \(String(songs)) 曲を書き込みます。", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {show} のセトリとして {songs} 曲を書き込みます。歌った人が空の曲が {missing} 曲あります (あとから直せます)。 — 確かめの説明 (歌った人が空の曲があるとき) — 引数: show (string), songs (int), missing (int)
        static func liveMemoApplyConfirmMessageMissing(show: String, songs: Int, missing: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.live_memo.apply_confirm.message_missing", defaultValue: "\(show) のセトリとして \(String(songs)) 曲を書き込みます。歌った人が空の曲が \(String(missing)) 曲あります (あとから直せます)。", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 本番のセトリに反映しますか？ — 確かめの題
        static var liveMemoApplyConfirmTitle: LocalizedStringResource {
            LocalizedStringResource("events.live_memo.apply_confirm.title", defaultValue: "本番のセトリに反映しますか？", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 反映できませんでした — 失敗の題
        static var liveMemoApplyFailed: LocalizedStringResource {
            LocalizedStringResource("events.live_memo.apply_failed", defaultValue: "反映できませんでした", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 反映しています… — 送っている間の表示
        static var liveMemoApplying: LocalizedStringResource {
            LocalizedStringResource("events.live_memo.applying", defaultValue: "反映しています…", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 保存できません — 失敗の題
        static var liveMemoCannotSave: LocalizedStringResource {
            LocalizedStringResource("events.live_memo.cannot_save", defaultValue: "保存できません", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 下書きを作れませんでした: {reason} — reason は OS のエラー文 — 引数: reason (string)
        static func liveMemoDraftFailed(reason: String) -> LocalizedStringResource {
            LocalizedStringResource("events.live_memo.draft_failed", defaultValue: "下書きを作れませんでした: \(reason)", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この公演にはもうセトリがあります。セトリ編集から直してください。 — ライブと公演の画面
        static var liveMemoExists: LocalizedStringResource {
            LocalizedStringResource("events.live_memo.exists", defaultValue: "この公演にはもうセトリがあります。セトリ編集から直してください。", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 運営のアカウントでログインしてください。 — ライブと公演の画面
        static var liveMemoNeedAdmin: LocalizedStringResource {
            LocalizedStringResource("events.live_memo.need_admin", defaultValue: "運営のアカウントでログインしてください。", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲がありません。 — ライブと公演の画面
        static var liveMemoNoSongs: LocalizedStringResource {
            LocalizedStringResource("events.live_memo.no_songs", defaultValue: "曲がありません。", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// なし — 歌った人が 0 人
        static var liveMemoNone: LocalizedStringResource {
            LocalizedStringResource("events.live_memo.none", defaultValue: "なし", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 元の歌唱メンバー — 歌った人を選び直していないとき
        static var liveMemoOriginalSingers: LocalizedStringResource {
            LocalizedStringResource("events.live_memo.original_singers", defaultValue: "元の歌唱メンバー", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 運営の権限が無いため、修正リクエストとして送りました。 — ライブと公演の画面
        static var liveMemoRequested: LocalizedStringResource {
            LocalizedStringResource("events.live_memo.requested", defaultValue: "運営の権限が無いため、修正リクエストとして送りました。", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 端末に保存できませんでした。空き容量を確かめてください。 — ライブと公演の画面
        static var liveMemoSaveFailed: LocalizedStringResource {
            LocalizedStringResource("events.live_memo.save_failed", defaultValue: "端末に保存できませんでした。空き容量を確かめてください。", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌った人 — 歌った人の欄
        static var liveMemoSingers: LocalizedStringResource {
            LocalizedStringResource("events.live_memo.singers", defaultValue: "歌った人", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// やめる — 確かめのボタン
        static var liveMemoStop: LocalizedStringResource {
            LocalizedStringResource("events.live_memo.stop", defaultValue: "やめる", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {number} 曲目の曲が分かりません。メモで選び直してください。 — ライブと公演の画面 — 引数: number (int)
        static func liveMemoUnknownSong(number: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.live_memo.unknown_song", defaultValue: "\(String(number)) 曲目の曲が分かりません。メモで選び直してください。", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演を追加 — 公演ページの右上のメニュー
        static var menuAddShow: LocalizedStringResource {
            LocalizedStringResource("events.menu.add_show", defaultValue: "公演を追加", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Apple Musicプレイリストに追加 — 公演ページの右上のメニュー
        static var menuAppleMusic: LocalizedStringResource {
            LocalizedStringResource("events.menu.apple_music", defaultValue: "Apple Musicプレイリストに追加", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブ名をコピー — 公演ページの右上のメニュー
        static var menuCopyName: LocalizedStringResource {
            LocalizedStringResource("events.menu.copy_name", defaultValue: "ライブ名をコピー", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 表示 — メニューの区分。セトリの見せ方
        static var menuDisplay: LocalizedStringResource {
            LocalizedStringResource("events.menu.display", defaultValue: "表示", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブを編集 — 公演ページの右上のメニュー
        static var menuEditEvent: LocalizedStringResource {
            LocalizedStringResource("events.menu.edit_event", defaultValue: "ライブを編集", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セトリを編集 — 公演ページの右上のメニュー
        static var menuEditSetlist: LocalizedStringResource {
            LocalizedStringResource("events.menu.edit_setlist", defaultValue: "セトリを編集", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演を編集 — 公演ページの右上のメニュー
        static var menuEditShow: LocalizedStringResource {
            LocalizedStringResource("events.menu.edit_show", defaultValue: "公演を編集", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブの編集履歴 — 公演ページの右上のメニュー
        static var menuEventHistory: LocalizedStringResource {
            LocalizedStringResource("events.menu.event_history", defaultValue: "ライブの編集履歴", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この公演の披露で投票を作る — 公演ページの右上のメニュー
        static var menuMakePoll: LocalizedStringResource {
            LocalizedStringResource("events.menu.make_poll", defaultValue: "この公演の披露で投票を作る", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公式ページを開く — 公演ページの右上のメニュー
        static var menuOpenOfficial: LocalizedStringResource {
            LocalizedStringResource("events.menu.open_official", defaultValue: "公式ページを開く", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全曲プレビュー再生 — 公演ページの右上のメニュー
        static var menuPlayPreviews: LocalizedStringResource {
            LocalizedStringResource("events.menu.play_previews", defaultValue: "全曲プレビュー再生", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セトリの編集履歴 — 公演ページの右上のメニュー
        static var menuSetlistHistory: LocalizedStringResource {
            LocalizedStringResource("events.menu.setlist_history", defaultValue: "セトリの編集履歴", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セトリ画像 — 公演ページの右上のメニュー
        static var menuSetlistImage: LocalizedStringResource {
            LocalizedStringResource("events.menu.setlist_image", defaultValue: "セトリ画像", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// リンクをシェア — 公演ページの右上のメニュー
        static var menuShareLink: LocalizedStringResource {
            LocalizedStringResource("events.menu.share_link", defaultValue: "リンクをシェア", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この公演をシェア — 公演ページの右上のメニュー
        static var menuShareShow: LocalizedStringResource {
            LocalizedStringResource("events.menu.share_show", defaultValue: "この公演をシェア", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Spotifyプレイリストに追加 — 公演ページの右上のメニュー
        static var menuSpotify: LocalizedStringResource {
            LocalizedStringResource("events.menu.spotify", defaultValue: "Spotifyプレイリストに追加", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 再生停止 — 公演ページの右上のメニュー
        static var menuStop: LocalizedStringResource {
            LocalizedStringResource("events.menu.stop", defaultValue: "再生停止", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セトリを追加 — 公演ページで、まだ登録が無いとき
        static var pageAddSetlist: LocalizedStringResource {
            LocalizedStringResource("events.page.add_setlist", defaultValue: "セトリを追加", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セトリは公演後に登録されます — 公演ページで、まだ登録が無いとき
        static var pageBeforeShowMessage: LocalizedStringResource {
            LocalizedStringResource("events.page.before_show.message", defaultValue: "セトリは公演後に登録されます", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演前です — 公演ページで、まだ登録が無いとき
        static var pageBeforeShowTitle: LocalizedStringResource {
            LocalizedStringResource("events.page.before_show.title", defaultValue: "公演前です", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セトリ・出演者が登録されると表示されます — 公演ページで、まだ登録が無いとき
        static var pageNoCastMessage: LocalizedStringResource {
            LocalizedStringResource("events.page.no_cast.message", defaultValue: "セトリ・出演者が登録されると表示されます", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 出演情報がありません — 公演ページで、まだ登録が無いとき
        static var pageNoCastTitle: LocalizedStringResource {
            LocalizedStringResource("events.page.no_cast.title", defaultValue: "出演情報がありません", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// このライブのセトリはまだ登録されていません。ログインして編集に参加できます — 公演ページで、まだ登録が無いとき
        static var pageNoSetlistMessage: LocalizedStringResource {
            LocalizedStringResource("events.page.no_setlist.message", defaultValue: "このライブのセトリはまだ登録されていません。ログインして編集に参加できます", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セトリ未登録 — 公演ページで、まだ登録が無いとき
        static var pageNoSetlistTitle: LocalizedStringResource {
            LocalizedStringResource("events.page.no_setlist.title", defaultValue: "セトリ未登録", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「追加」から公演を登録できます — 公演ページで、まだ登録が無いとき
        static var pageNoShowMessage: LocalizedStringResource {
            LocalizedStringResource("events.page.no_show.message", defaultValue: "「追加」から公演を登録できます", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演がまだありません — 公演ページで、まだ登録が無いとき
        static var pageNoShowTitle: LocalizedStringResource {
            LocalizedStringResource("events.page.no_show.title", defaultValue: "公演がまだありません", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「{name}」プレイリストを作成しました（{count}曲） — セトリから作るプレイリストの知らせ — 引数: name (string), count (count)
        static func playlistCreated(name: String, count: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.playlist.created", defaultValue: "「\(name)」プレイリストを作成しました（\(count)曲）", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プレイリスト作成中… — セトリから作るプレイリストの知らせ
        static var playlistCreating: LocalizedStringResource {
            LocalizedStringResource("events.playlist.creating", defaultValue: "プレイリスト作成中…", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドルライブDB から作成 — 作ったプレイリストの説明に入る
        static var playlistDescription: LocalizedStringResource {
            LocalizedStringResource("events.playlist.description", defaultValue: "アイドルライブDB から作成", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プレイリスト作成に失敗しました: {reason} — reason は OS のエラー文 — 引数: reason (string)
        static func playlistFailed(reason: String) -> LocalizedStringResource {
            LocalizedStringResource("events.playlist.failed", defaultValue: "プレイリスト作成に失敗しました: \(reason)", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Apple Musicのサブスクリプションが必要です — セトリから作るプレイリストの知らせ
        static var playlistNeedSubscription: LocalizedStringResource {
            LocalizedStringResource("events.playlist.need_subscription", defaultValue: "Apple Musicのサブスクリプションが必要です", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Apple Music IDが登録されている曲がありません — セトリから作るプレイリストの知らせ
        static var playlistNoSongs: LocalizedStringResource {
            LocalizedStringResource("events.playlist.no_songs", defaultValue: "Apple Music IDが登録されている曲がありません", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プレイリスト作成中… {done}/{all} — セトリから作るプレイリストの知らせ — 引数: done (int), all (int)
        static func playlistProgress(done: Int, all: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.playlist.progress", defaultValue: "プレイリスト作成中… \(String(done))/\(String(all))", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プレイリスト — 知らせの見出し
        static var playlistTitle: LocalizedStringResource {
            LocalizedStringResource("events.playlist.title", defaultValue: "プレイリスト", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コピー — ボタン
        static var pollImageCopy: LocalizedStringResource {
            LocalizedStringResource("events.poll_image.copy", defaultValue: "コピー", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 開催中のお題がありません — シェアする画像の画面
        static var pollImageEmpty: LocalizedStringResource {
            LocalizedStringResource("events.poll_image.empty", defaultValue: "開催中のお題がありません", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 読み込みに失敗しました — シェアする画像の画面
        static var pollImageLoadFailed: LocalizedStringResource {
            LocalizedStringResource("events.poll_image.load_failed", defaultValue: "読み込みに失敗しました", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 投稿の文 — 見出し
        static var pollImagePostText: LocalizedStringResource {
            LocalizedStringResource("events.poll_image.post_text", defaultValue: "投稿の文", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 外す — ボタン
        static var pollImageRemove: LocalizedStringResource {
            LocalizedStringResource("events.poll_image.remove", defaultValue: "外す", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {title}を外す — 読み上げ — 引数: title (string)
        static func pollImageRemoveA11y(title: String) -> LocalizedStringResource {
            LocalizedStringResource("events.poll_image.remove.a11y", defaultValue: "\(title)を外す", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// もう一度 — ボタン
        static var pollImageRetry: LocalizedStringResource {
            LocalizedStringResource("events.poll_image.retry", defaultValue: "もう一度", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {title}を選ぶ — 読み上げ — 引数: title (string)
        static func pollImageSelectA11y(title: String) -> LocalizedStringResource {
            LocalizedStringResource("events.poll_image.select.a11y", defaultValue: "\(title)を選ぶ", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 載せるお題 — 見出し
        static var pollImageSubjects: LocalizedStringResource {
            LocalizedStringResource("events.poll_image.subjects", defaultValue: "載せるお題", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// お題の画像 — 画面の題 (運営だけ)
        static var pollImageTitle: LocalizedStringResource {
            LocalizedStringResource("events.poll_image.title", defaultValue: "お題の画像", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 予想を追加 — ボタン
        static var predictionAdd: LocalizedStringResource {
            LocalizedStringResource("events.prediction.add", defaultValue: "予想を追加", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}曲の追加に失敗しました — 投票の失敗 — 引数: count (count)
        static func predictionAddFailed(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.prediction.add_failed", defaultValue: "\(count)曲の追加に失敗しました", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「予想を追加」から、来そうな曲に投票しよう — 空の画面の説明。「予想を追加」は events.prediction.add
        static var predictionEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("events.prediction.empty.message", defaultValue: "「予想を追加」から、来そうな曲に投票しよう", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まだ予想がありません — 空の画面の題
        static var predictionEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("events.prediction.empty.title", defaultValue: "まだ予想がありません", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 残り{left}/{max} — 残りの票/上限 — 引数: left (int), max (int)
        static func predictionLeft(left: Int, max: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.prediction.left", defaultValue: "残り\(String(left))/\(String(max))", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 機械予測 — 見出し
        static var predictionMachine: LocalizedStringResource {
            LocalizedStringResource("events.prediction.machine", defaultValue: "機械予測", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 過去のセトリから推定 — 機械予測の説明
        static var predictionMachineNote: LocalizedStringResource {
            LocalizedStringResource("events.prediction.machine_note", defaultValue: "過去のセトリから推定", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Appleプレイリスト作成 — メニュー
        static var predictionMakePlaylist: LocalizedStringResource {
            LocalizedStringResource("events.prediction.make_playlist", defaultValue: "Appleプレイリスト作成", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 操作 — ⋯ ボタンの読み上げ
        static var predictionMenuA11y: LocalizedStringResource {
            LocalizedStringResource("events.prediction.menu.a11y", defaultValue: "操作", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// マイ予想 — 画面の題
        static var predictionMine: LocalizedStringResource {
            LocalizedStringResource("events.prediction.mine", defaultValue: "マイ予想", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 未来公演のセトリ予想で投票すると、ここに表示されます — 空の画面の説明
        static var predictionMineEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("events.prediction.mine_empty.message", defaultValue: "未来公演のセトリ予想で投票すると、ここに表示されます", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まだ予想していません — 空の画面の題
        static var predictionMineEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("events.prediction.mine_empty.title", defaultValue: "まだ予想していません", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 出演キャスト情報がありません — 歌唱メンバー予想の候補が無い
        static var predictionNoCast: LocalizedStringResource {
            LocalizedStringResource("events.prediction.no_cast", defaultValue: "出演キャスト情報がありません", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// オリメン — オリジナルメンバー (その曲を元々歌った人) の略
        static var predictionOriginalMembers: LocalizedStringResource {
            LocalizedStringResource("events.prediction.original_members", defaultValue: "オリメン", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ほかの出演者 — 見出し
        static var predictionOtherCast: LocalizedStringResource {
            LocalizedStringResource("events.prediction.other_cast", defaultValue: "ほかの出演者", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 1公演{max}票までなので、{count}曲は投票できませんでした — 票の上限を超えた — 引数: max (int), count (count)
        static func predictionOverLimit(max: Int, count: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.prediction.over_limit", defaultValue: "1公演\(String(max))票までなので、\(count)曲は投票できませんでした", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌唱メンバー予想 — 開くボタン
        static var predictionPerformers: LocalizedStringResource {
            LocalizedStringResource("events.prediction.performers", defaultValue: "歌唱メンバー予想", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「{show} 予想セトリ」プレイリストを作成しました（{count}曲） — 作り終えたとき — 引数: show (string), count (count)
        static func predictionPlaylistCreated(show: String, count: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.prediction.playlist_created", defaultValue: "「\(show) 予想セトリ」プレイリストを作成しました（\(count)曲）", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プレイリスト作成中 — 作っている間の表示
        static var predictionPlaylistCreating: LocalizedStringResource {
            LocalizedStringResource("events.prediction.playlist_creating", defaultValue: "プレイリスト作成中", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドルライブDB 予想セトリから作成 — Apple Music に作るプレイリストの説明
        static var predictionPlaylistDescription: LocalizedStringResource {
            LocalizedStringResource("events.prediction.playlist_description", defaultValue: "アイドルライブDB 予想セトリから作成", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {show} 予想セトリ — Apple Music に作るプレイリストの名前 — 引数: show (string)
        static func predictionPlaylistName(show: String) -> LocalizedStringResource {
            LocalizedStringResource("events.prediction.playlist_name", defaultValue: "\(show) 予想セトリ", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プレイリスト作成中 {done}/{all} — 作っている間の表示 — 引数: done (int), all (int)
        static func predictionPlaylistProgress(done: Int, all: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.prediction.playlist_progress", defaultValue: "プレイリスト作成中 \(String(done))/\(String(all))", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 上位曲をプレビュー再生 — メニュー
        static var predictionPreviewTop: LocalizedStringResource {
            LocalizedStringResource("events.prediction.preview_top", defaultValue: "上位曲をプレビュー再生", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 理由 — 機械予測の根拠の見出し
        static var predictionReason: LocalizedStringResource {
            LocalizedStringResource("events.prediction.reason", defaultValue: "理由", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 予想をシェア — ボタン
        static var predictionShare: LocalizedStringResource {
            LocalizedStringResource("events.prediction.share", defaultValue: "予想をシェア", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 自分のセトリ予想をシェア — 読み上げ
        static var predictionShareA11y: LocalizedStringResource {
            LocalizedStringResource("events.prediction.share.a11y", defaultValue: "自分のセトリ予想をシェア", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Apple Sign In すると、投票した予想がここにまとまります — 空の画面の説明
        static var predictionSignInMessage: LocalizedStringResource {
            LocalizedStringResource("events.prediction.sign_in.message", defaultValue: "Apple Sign In すると、投票した予想がここにまとまります", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ログインが必要です — 空の画面の題
        static var predictionSignInTitle: LocalizedStringResource {
            LocalizedStringResource("events.prediction.sign_in.title", defaultValue: "ログインが必要です", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セトリ予想の投票にはログインが必要です — ログインの案内
        static var predictionSignInPrompt: LocalizedStringResource {
            LocalizedStringResource("events.prediction.sign_in_prompt", defaultValue: "セトリ予想の投票にはログインが必要です", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セトリ予想 — 見出し
        static var predictionTitle: LocalizedStringResource {
            LocalizedStringResource("events.prediction.title", defaultValue: "セトリ予想", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name} の予想を取り消す (現在{count}票) — 読み上げ — 引数: name (string), count (count)
        static func predictionUnvoteA11y(name: String, count: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.prediction.unvote.a11y", defaultValue: "\(name) の予想を取り消す (現在\(count)票)", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name} を予想 (現在{count}票) — 読み上げ — 引数: name (string), count (count)
        static func predictionVoteA11y(name: String, count: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.prediction.vote.a11y", defaultValue: "\(name) を予想 (現在\(count)票)", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}票 — 票数 — 引数: count (count)
        static func predictionVotes(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.prediction.votes", defaultValue: "\(count)票", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 誰が歌う？ 押して予想 — 歌唱メンバー予想の見出し
        static var predictionWhoSings: LocalizedStringResource {
            LocalizedStringResource("events.prediction.who_sings", defaultValue: "誰が歌う？ 押して予想", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// あなたの予想 {voted}/{max} — 自分が入れた票の数/上限 — 引数: voted (int), max (int)
        static func predictionYours(voted: Int, max: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.prediction.yours", defaultValue: "あなたの予想 \(String(voted))/\(String(max))", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {title} を所有に追加 — 読み上げ。title は円盤の題 — 引数: title (string)
        static func releasesAddA11y(title: String) -> LocalizedStringResource {
            LocalizedStringResource("events.releases.add.a11y", defaultValue: "\(title) を所有に追加", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 購入ページ — 映像円盤の節
        static var releasesBuy: LocalizedStringResource {
            LocalizedStringResource("events.releases.buy", defaultValue: "購入ページ", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 持っている円盤に印を付けられます。 — 映像円盤の節
        static var releasesFooter: LocalizedStringResource {
            LocalizedStringResource("events.releases.footer", defaultValue: "持っている円盤に印を付けられます。", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 映像円盤 — Blu-ray・DVD の見出し
        static var releasesHeader: LocalizedStringResource {
            LocalizedStringResource("events.releases.header", defaultValue: "映像円盤", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 未所有 — 映像円盤の節
        static var releasesNotOwned: LocalizedStringResource {
            LocalizedStringResource("events.releases.not_owned", defaultValue: "未所有", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 所有 — 映像円盤の節
        static var releasesOwned: LocalizedStringResource {
            LocalizedStringResource("events.releases.owned", defaultValue: "所有", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {owned}/{all} 所有 — 持っている円盤の数/全部 — 引数: owned (int), all (int)
        static func releasesOwnedRatio(owned: Int, all: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.releases.owned_ratio", defaultValue: "\(String(owned))/\(String(all)) 所有", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {title} を所有から外す — 読み上げ。title は円盤の題 — 引数: title (string)
        static func releasesRemoveA11y(title: String) -> LocalizedStringResource {
            LocalizedStringResource("events.releases.remove.a11y", defaultValue: "\(title) を所有から外す", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 直す — 公演ページの参戦レポ
        static var reportEdit: LocalizedStringResource {
            LocalizedStringResource("events.report.edit", defaultValue: "直す", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 自分の参戦レポ — 見出し
        static var reportMine: LocalizedStringResource {
            LocalizedStringResource("events.report.mine", defaultValue: "自分の参戦レポ", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 開けませんでした — 公演ページの参戦レポ
        static var reportOpenFailed: LocalizedStringResource {
            LocalizedStringResource("events.report.open_failed", defaultValue: "開けませんでした", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// みんなの参戦レポ — 見出し・画面の題
        static var reportOthers: LocalizedStringResource {
            LocalizedStringResource("events.report.others", defaultValue: "みんなの参戦レポ", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// すべて見る — 公演ページの参戦レポ
        static var reportShowAll: LocalizedStringResource {
            LocalizedStringResource("events.report.show_all", defaultValue: "すべて見る", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 参戦レポを書く — 公演ページの参戦レポ
        static var reportWrite: LocalizedStringResource {
            LocalizedStringResource("events.report.write", defaultValue: "参戦レポを書く", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 未選択 = 全公演が対象 — 対象公演の説明
        static var saleEditAllShows: LocalizedStringResource {
            LocalizedStringResource("events.sale_edit.all_shows", defaultValue: "未選択 = 全公演が対象", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 日程 — 見出し
        static var saleEditDates: LocalizedStringResource {
            LocalizedStringResource("events.sale_edit.dates", defaultValue: "日程", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// YYYY-MM-DD、または時刻つき YYYY-MM-DD HH:MM。1 つも入力が無いと保存できません。 — 日程の説明
        static var saleEditDatesFooter: LocalizedStringResource {
            LocalizedStringResource("events.sale_edit.dates_footer", defaultValue: "YYYY-MM-DD、または時刻つき YYYY-MM-DD HH:MM。1 つも入力が無いと保存できません。", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この受付を削除 — ボタン
        static var saleEditDelete: LocalizedStringResource {
            LocalizedStringResource("events.sale_edit.delete", defaultValue: "この受付を削除", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「{name}」を削除します。この操作は取り消せません。 — 確かめの説明 — 引数: name (string)
        static func saleEditDeleteConfirmMessage(name: String) -> LocalizedStringResource {
            LocalizedStringResource("events.sale_edit.delete_confirm.message", defaultValue: "「\(name)」を削除します。この操作は取り消せません。", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この受付を削除しますか? — 確かめの題
        static var saleEditDeleteConfirmTitle: LocalizedStringResource {
            LocalizedStringResource("events.sale_edit.delete_confirm.title", defaultValue: "この受付を削除しますか?", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 申込締切 — 入力欄
        static var saleEditEnds: LocalizedStringResource {
            LocalizedStringResource("events.sale_edit.ends", defaultValue: "申込締切", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// リンク・補足 — 見出し
        static var saleEditLinks: LocalizedStringResource {
            LocalizedStringResource("events.sale_edit.links", defaultValue: "リンク・補足", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 受付名 (例: 最速先行抽選) — 入力欄
        static var saleEditName: LocalizedStringResource {
            LocalizedStringResource("events.sale_edit.name", defaultValue: "受付名 (例: 最速先行抽選)", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演が未登録です — ライブと公演の画面
        static var saleEditNoShows: LocalizedStringResource {
            LocalizedStringResource("events.sale_edit.no_shows", defaultValue: "公演が未登録です", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 当落発表 — 入力欄
        static var saleEditResult: LocalizedStringResource {
            LocalizedStringResource("events.sale_edit.result", defaultValue: "当落発表", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count} 公演を選択中 — 対象公演の説明 — 引数: count (count)
        static func saleEditSelectedShows(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.sale_edit.selected_shows", defaultValue: "\(count) 公演を選択中", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 対象公演 — 見出し
        static var saleEditShows: LocalizedStringResource {
            LocalizedStringResource("events.sale_edit.shows", defaultValue: "対象公演", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 出典 URL (必須) — 入力欄
        static var saleEditSourceUrl: LocalizedStringResource {
            LocalizedStringResource("events.sale_edit.source_url", defaultValue: "出典 URL (必須)", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 受付開始 — 入力欄
        static var saleEditStarts: LocalizedStringResource {
            LocalizedStringResource("events.sale_edit.starts", defaultValue: "受付開始", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 受付を編集 — 画面の題
        static var saleEditUpdate: LocalizedStringResource {
            LocalizedStringResource("events.sale_edit.update", defaultValue: "受付を編集", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 申込 URL — 入力欄
        static var saleEditUrl: LocalizedStringResource {
            LocalizedStringResource("events.sale_edit.url", defaultValue: "申込 URL", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全員 — セトリの行の札。出演者の全員が歌った曲
        static var setlistAllCast: LocalizedStringResource {
            LocalizedStringResource("events.setlist.all_cast", defaultValue: "全員", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ダブルアンコール — セトリの区切り
        static var setlistDoubleEncore: LocalizedStringResource {
            LocalizedStringResource("events.setlist.double_encore", defaultValue: "ダブルアンコール", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アンコール — セトリの区切り
        static var setlistEncore: LocalizedStringResource {
            LocalizedStringResource("events.setlist.encore", defaultValue: "アンコール", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 折ったサイリウムの本数 — セトリの行
        static var setlistGlowsticks: LocalizedStringResource {
            LocalizedStringResource("events.setlist.glowsticks", defaultValue: "折ったサイリウムの本数", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 本編 — アンコールの前の部
        static var setlistMainSection: LocalizedStringResource {
            LocalizedStringResource("events.setlist.main_section", defaultValue: "本編", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 感想カードを作る — セトリの行
        static var setlistMakeCard: LocalizedStringResource {
            LocalizedStringResource("events.setlist.make_card", defaultValue: "感想カードを作る", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 一覧 — セトリの見せ方の切り替え
        static var setlistViewList: LocalizedStringResource {
            LocalizedStringResource("events.setlist.view_list", defaultValue: "一覧", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌唱表 — セトリの見せ方の切り替え。誰がどの曲を歌ったかの表
        static var setlistViewMatrix: LocalizedStringResource {
            LocalizedStringResource("events.setlist.view_matrix", defaultValue: "歌唱表", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲を追加 — 行を足すボタン
        static var setlistEditAddSong: LocalizedStringResource {
            LocalizedStringResource("events.setlist_edit.add_song", defaultValue: "曲を追加", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この公演のセトリ {count} 件をすべて削除します。 この操作は取り消せません。 — 確かめの説明 — 引数: count (count)
        static func setlistEditClearMessage(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.setlist_edit.clear.message", defaultValue: "この公演のセトリ \(count) 件をすべて削除します。 この操作は取り消せません。", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セトリを全削除しますか? — 確かめの題
        static var setlistEditClearTitle: LocalizedStringResource {
            LocalizedStringResource("events.setlist_edit.clear.title", defaultValue: "セトリを全削除しますか?", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セトリ読み込み失敗: {reason} — reason は OS のエラー文 — 引数: reason (string)
        static func setlistEditLoadFailed(reason: String) -> LocalizedStringResource {
            LocalizedStringResource("events.setlist_edit.load_failed", defaultValue: "セトリ読み込み失敗: \(reason)", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// (出演者なし — タップで追加) — 出演者をまだ選んでいない行
        static var setlistEditNoPerformers: LocalizedStringResource {
            LocalizedStringResource("events.setlist_edit.no_performers", defaultValue: "(出演者なし — タップで追加)", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 出演者 — 選ぶ画面の題
        static var setlistEditPerformers: LocalizedStringResource {
            LocalizedStringResource("events.setlist_edit.performers", defaultValue: "出演者", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// (曲を選択) — 曲をまだ選んでいない行
        static var setlistEditPickSong: LocalizedStringResource {
            LocalizedStringResource("events.setlist_edit.pick_song", defaultValue: "(曲を選択)", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {line} 行目: 曲が未選択 — 保存できない理由 — 引数: line (int)
        static func setlistEditSongMissing(line: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.setlist_edit.song_missing", defaultValue: "\(String(line)) 行目: 曲が未選択", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セトリ編集 — 画面の題
        static var setlistEditTitle: LocalizedStringResource {
            LocalizedStringResource("events.setlist_edit.title", defaultValue: "セトリ編集", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// シェアする — ボタン
        static var shareAction: LocalizedStringResource {
            LocalizedStringResource("events.share.action", defaultValue: "シェアする", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 読み取るとアプリの名刺入れに入ります。アプリが無ければ Web で開きます。 — 紙の P名刺の裏、QR の横に刷る案内
        static var shareCardPrintNote: LocalizedStringResource {
            LocalizedStringResource("events.share.card_print_note", defaultValue: "読み取るとアプリの名刺入れに入ります。アプリが無ければ Web で開きます。", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 楽曲回収率 — 回収率カードの札
        static var shareCollectionBadge: LocalizedStringResource {
            LocalizedStringResource("events.share.collection.badge", defaultValue: "楽曲回収率", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブで聴けた曲 — 回収率カードの見出し
        static var shareCollectionHeading: LocalizedStringResource {
            LocalizedStringResource("events.share.collection.heading", defaultValue: "ライブで聴けた曲", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {collected}/{all}曲 — 回収率カードの担当の行 — 引数: collected (int), all (int)
        static func shareCollectionIdol(collected: Int, all: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.share.collection.idol", defaultValue: "\(String(collected))/\(String(all))曲", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 回収率をシェア — シートの題
        static var shareCollectionTitle: LocalizedStringResource {
            LocalizedStringResource("events.share.collection.title", defaultValue: "回収率をシェア", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {collected} / {all} 曲を回収 — 回収率カード — 引数: collected (int), all (int)
        static func shareCollectionTotal(collected: Int, all: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.share.collection.total", defaultValue: "\(String(collected)) / \(String(all)) 曲を回収", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セトリの感想 — 感想カードの見出し
        static var shareCommentEyebrow: LocalizedStringResource {
            LocalizedStringResource("events.share.comment.eyebrow", defaultValue: "セトリの感想", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この曲の感想 — 入力欄の見出し
        static var shareCommentHeading: LocalizedStringResource {
            LocalizedStringResource("events.share.comment.heading", defaultValue: "この曲の感想", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 最高だった！ 泣いた…など — 入力欄の例
        static var shareCommentPlaceholder: LocalizedStringResource {
            LocalizedStringResource("events.share.comment.placeholder", defaultValue: "最高だった！ 泣いた…など", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ここに感想が入ります — 感想を書く前のカードの見本
        static var shareCommentSample: LocalizedStringResource {
            LocalizedStringResource("events.share.comment.sample", defaultValue: "ここに感想が入ります", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// その他でシェア — メニュー
        static var shareOther: LocalizedStringResource {
            LocalizedStringResource("events.share.other", defaultValue: "その他でシェア", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 写真への保存が許可されていません。設定アプリの「写真」から許可してください。 — シェアする画像の画面
        static var sharePhotosDenied: LocalizedStringResource {
            LocalizedStringResource("events.share.photos_denied", defaultValue: "写真への保存が許可されていません。設定アプリの「写真」から許可してください。", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// X にポスト — メニュー
        static var sharePostToX: LocalizedStringResource {
            LocalizedStringResource("events.share.post_to_x", defaultValue: "X にポスト", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 画像を準備中… — ボタン
        static var sharePreparing: LocalizedStringResource {
            LocalizedStringResource("events.share.preparing", defaultValue: "画像を準備中…", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// P歴 — P名刺の画像の欄の名前。幅が狭い
        static var shareProfileCareer: LocalizedStringResource {
            LocalizedStringResource("events.share.profile.career", defaultValue: "P歴", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 連絡先 — P名刺の画像の欄の名前。幅が狭い
        static var shareProfileContact: LocalizedStringResource {
            LocalizedStringResource("events.share.profile.contact", defaultValue: "連絡先", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 月 — P名刺の画像の表の頭
        static var shareProfileMonth: LocalizedStringResource {
            LocalizedStringResource("events.share.profile.month", defaultValue: "月", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 氏名 — P名刺の画像 (履歴書の様式) の欄の名前。幅が狭い
        static var shareProfileName: LocalizedStringResource {
            LocalizedStringResource("events.share.profile.name", defaultValue: "氏名", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 写真をはる位置 — 証明写真の枠の中
        static var shareProfilePhoto: LocalizedStringResource {
            LocalizedStringResource("events.share.profile.photo", defaultValue: "写真をはる位置", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 縦 36〜40mm\n横 24〜30mm — 証明写真の枠の中
        static var shareProfilePhotoSize: LocalizedStringResource {
            LocalizedStringResource("events.share.profile.photo_size", defaultValue: "縦 36〜40mm\n横 24〜30mm", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 年 — P名刺の画像の表の頭
        static var shareProfileYear: LocalizedStringResource {
            LocalizedStringResource("events.share.profile.year", defaultValue: "年", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 縦長 — 画像の形
        static var shareRatioPortrait: LocalizedStringResource {
            LocalizedStringResource("events.share.ratio.portrait", defaultValue: "縦長", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 正方形 — 画像の形
        static var shareRatioSquare: LocalizedStringResource {
            LocalizedStringResource("events.share.ratio.square", defaultValue: "正方形", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ストーリーズ — 画像の形
        static var shareRatioStory: LocalizedStringResource {
            LocalizedStringResource("events.share.ratio.story", defaultValue: "ストーリーズ", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// もう一度試すか、アプリを再起動してください。 — シェアする画像の画面
        static var shareRenderFailedMessage: LocalizedStringResource {
            LocalizedStringResource("events.share.render_failed.message", defaultValue: "もう一度試すか、アプリを再起動してください。", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// シェア画像の生成に失敗しました — 失敗の題
        static var shareRenderFailedTitle: LocalizedStringResource {
            LocalizedStringResource("events.share.render_failed.title", defaultValue: "シェア画像の生成に失敗しました", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 保存できませんでした。もう一度試してください。 — シェアする画像の画面
        static var shareSaveFailed: LocalizedStringResource {
            LocalizedStringResource("events.share.save_failed", defaultValue: "保存できませんでした。もう一度試してください。", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 画像を保存 — ボタン
        static var shareSaveImage: LocalizedStringResource {
            LocalizedStringResource("events.share.save_image", defaultValue: "画像を保存", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 写真に保存しました — シェアする画像の画面
        static var shareSaved: LocalizedStringResource {
            LocalizedStringResource("events.share.saved", defaultValue: "写真に保存しました", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 背景 — 画像の背景を選ぶ行
        static var shareSetlistBackground: LocalizedStringResource {
            LocalizedStringResource("events.share.setlist.background", defaultValue: "背景", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 黒 — 画像の背景
        static var shareSetlistDark: LocalizedStringResource {
            LocalizedStringResource("events.share.setlist.dark", defaultValue: "黒", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 白 — 画像の背景
        static var shareSetlistLight: LocalizedStringResource {
            LocalizedStringResource("events.share.setlist.light", defaultValue: "白", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 画像の中身を読み込めませんでした。少し待ってから開き直してください。 — シェアする画像の画面
        static var shareSetlistLoadFailed: LocalizedStringResource {
            LocalizedStringResource("events.share.setlist.load_failed", defaultValue: "画像の中身を読み込めませんでした。少し待ってから開き直してください。", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌唱メンバー — 画像の種類
        static var shareSetlistMatrix: LocalizedStringResource {
            LocalizedStringResource("events.share.setlist.matrix", defaultValue: "歌唱メンバー", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名前 — 名前の出し方を選ぶ行
        static var shareSetlistName: LocalizedStringResource {
            LocalizedStringResource("events.share.setlist.name", defaultValue: "名前", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 画像を作れませんでした。もう一度開き直してください。 — シェアする画像の画面
        static var shareSetlistRenderFailed: LocalizedStringResource {
            LocalizedStringResource("events.share.setlist.render_failed", defaultValue: "画像を作れませんでした。もう一度開き直してください。", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セットリスト — 画像の種類
        static var shareSetlistWide: LocalizedStringResource {
            LocalizedStringResource("events.share.setlist.wide", defaultValue: "セットリスト", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグを追加しました！ — カードの見出し
        static var shareTagAdded: LocalizedStringResource {
            LocalizedStringResource("events.share.tag.added", defaultValue: "タグを追加しました！", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグを付けました！ — タグを付け終えた画面
        static var shareTagDone: LocalizedStringResource {
            LocalizedStringResource("events.share.tag.done", defaultValue: "タグを付けました！", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// せっかくなのでカードでシェアしませんか？ — シェアする画像の画面
        static var shareTagPrompt: LocalizedStringResource {
            LocalizedStringResource("events.share.tag.prompt", defaultValue: "せっかくなのでカードでシェアしませんか？", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}公演 — 公演の数 — 引数: count (count)
        static func showCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.show_count", defaultValue: "\(count)公演", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 見終わったら — 本日開催の見出し
        static var todayAfter: LocalizedStringResource {
            LocalizedStringResource("events.today.after", defaultValue: "見終わったら", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 出演 — 本日開催の見出し
        static var todayCast: LocalizedStringResource {
            LocalizedStringResource("events.today.cast", defaultValue: "出演", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 地図で開く — 会場の行の副題
        static var todayMap: LocalizedStringResource {
            LocalizedStringResource("events.today.map", defaultValue: "地図で開く", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 地図アプリで開きます — 会場の行の読み上げの補足
        static var todayMapA11y: LocalizedStringResource {
            LocalizedStringResource("events.today.map.a11y", defaultValue: "地図アプリで開きます", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演の画面で見る — 本日開催のセトリの下
        static var todayOpenShow: LocalizedStringResource {
            LocalizedStringResource("events.today.open_show", defaultValue: "公演の画面で見る", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// みんなの予想も見られます — セトリを予想する、の行の副題
        static var todayPredictDetail: LocalizedStringResource {
            LocalizedStringResource("events.today.predict_detail", defaultValue: "みんなの予想も見られます", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 見ていない — どこで見ましたか、の選択肢
        static var todayRecordNone: LocalizedStringResource {
            LocalizedStringResource("events.today.record.none", defaultValue: "見ていない", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 配信・LV — どこで見ましたか、の選択肢。LV はライブビューイング
        static var todayRecordRemote: LocalizedStringResource {
            LocalizedStringResource("events.today.record.remote", defaultValue: "配信・LV", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 会場 — どこで見ましたか、の選択肢
        static var todayRecordVenue: LocalizedStringResource {
            LocalizedStringResource("events.today.record.venue", defaultValue: "会場", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 参加レポを書く — 本日開催の行
        static var todayReport: LocalizedStringResource {
            LocalizedStringResource("events.today.report", defaultValue: "参加レポを書く", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 席と、折ったサイリウムも残せます — 参加レポを書く、の行の副題
        static var todayReportDetail: LocalizedStringResource {
            LocalizedStringResource("events.today.report_detail", defaultValue: "席と、折ったサイリウムも残せます", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲名を見る — 参加予定なので隠している曲名を出すボタン
        static var todayReveal: LocalizedStringResource {
            LocalizedStringResource("events.today.reveal", defaultValue: "曲名を見る", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 参加の記録 — 保存に失敗したときの「〇〇に失敗しました」に入る名前
        static var writeAttendance: LocalizedStringResource {
            LocalizedStringResource("events.write.attendance", defaultValue: "参加の記録", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// お気に入りの記録 — 同上
        static var writeFavorite: LocalizedStringResource {
            LocalizedStringResource("events.write.favorite", defaultValue: "お気に入りの記録", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 所有の記録 — 同上
        static var writeOwned: LocalizedStringResource {
            LocalizedStringResource("events.write.owned", defaultValue: "所有の記録", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 円盤の記録 — 同上
        static var writeOwnedDisc: LocalizedStringResource {
            LocalizedStringResource("events.write.owned_disc", defaultValue: "円盤の記録", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 座席の記録 — 同上
        static var writeSeat: LocalizedStringResource {
            LocalizedStringResource("events.write.seat", defaultValue: "座席の記録", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 見た記録 — 同上。会場や配信で見た記録
        static var writeSeen: LocalizedStringResource {
            LocalizedStringResource("events.write.seen", defaultValue: "見た記録", table: "Events", locale: L10n.locale, bundle: L10n.bundle)
        }
    }
}
