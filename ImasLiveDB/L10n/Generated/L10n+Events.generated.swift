// 生成物: i18n/catalog/events.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/events.json の文言 (表 Events)
    enum Events {
        /// 全公演に現地参加 — 全公演にまとめて現地参加を付ける行
        static var attendanceAllLive: LocalizedStringResource {
            LocalizedStringResource("events.attendance.all_live", defaultValue: "全公演に現地参加", table: "Events", bundle: L10n.bundle)
        }
        /// 公演ごとに参加形態を選べます。現地と配信のように複数付けられます（配信・ライブビューイングは開催があった公演のみ）。回収率には現地参加だけが数えられます。 — 参加の記録のシートの説明
        static var attendanceFooter: LocalizedStringResource {
            LocalizedStringResource("events.attendance.footer", defaultValue: "公演ごとに参加形態を選べます。現地と配信のように複数付けられます（配信・ライブビューイングは開催があった公演のみ）。回収率には現地参加だけが数えられます。", table: "Events", bundle: L10n.bundle)
        }
        /// 公演ごとに選ぶ — 見出し
        static var attendancePerShow: LocalizedStringResource {
            LocalizedStringResource("events.attendance.per_show", defaultValue: "公演ごとに選ぶ", table: "Events", bundle: L10n.bundle)
        }
        /// 参加した公演 — シートの題
        static var attendanceTitle: LocalizedStringResource {
            LocalizedStringResource("events.attendance.title", defaultValue: "参加した公演", table: "Events", bundle: L10n.bundle)
        }
        /// {count}名 — 人数 — 引数: count (count)
        static func castCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.cast.count", defaultValue: "\(count)名", table: "Events", bundle: L10n.bundle)
        }
        /// 全員集合！ — ブランドの全員が出演したとき
        static var castFull: LocalizedStringResource {
            LocalizedStringResource("events.cast.full", defaultValue: "全員集合！", table: "Events", bundle: L10n.bundle)
        }
        /// ゲスト — 出演者の役割
        static var castGuest: LocalizedStringResource {
            LocalizedStringResource("events.cast.guest", defaultValue: "ゲスト", table: "Events", bundle: L10n.bundle)
        }
        /// 主演 — 出演者の役割
        static var castLead: LocalizedStringResource {
            LocalizedStringResource("events.cast.lead", defaultValue: "主演", table: "Events", bundle: L10n.bundle)
        }
        /// {present}/{all} 名 — 出演した人数/ブランドの人数 — 引数: present (int), all (int)
        static func castRatio(present: Int, all: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.cast.ratio", defaultValue: "\(String(present))/\(String(all)) 名", table: "Events", bundle: L10n.bundle)
        }
        /// 全 {present}/{all} 名 — 出演した人数/ブランドの人数 — 引数: present (int), all (int)
        static func castRatioTotal(present: Int, all: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.cast.ratio_total", defaultValue: "全 \(String(present))/\(String(all)) 名", table: "Events", bundle: L10n.bundle)
        }
        /// 披露ユニット — 出演したユニットの見出し
        static var castUnits: LocalizedStringResource {
            LocalizedStringResource("events.cast.units", defaultValue: "披露ユニット", table: "Events", bundle: L10n.bundle)
        }
        /// {count} 着 — 衣装の数 — 引数: count (count)
        static func costumeCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.costume.count", defaultValue: "\(count) 着", table: "Events", bundle: L10n.bundle)
        }
        /// 衣装 — 見出し
        static var costumeHeader: LocalizedStringResource {
            LocalizedStringResource("events.costume.header", defaultValue: "衣装", table: "Events", bundle: L10n.bundle)
        }
        /// 個別衣装 — 1 人だけの衣装をまとめた行
        static var costumeIndividual: LocalizedStringResource {
            LocalizedStringResource("events.costume.individual", defaultValue: "個別衣装", table: "Events", bundle: L10n.bundle)
        }
        /// {count} 公演で着用 — 衣装を着た公演の数 — 引数: count (count)
        static func costumeShowCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.costume.show_count", defaultValue: "\(count) 公演で着用", table: "Events", bundle: L10n.bundle)
        }
        /// {count}件 — 件数 — 引数: count (count)
        static func count(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.count", defaultValue: "\(count)件", table: "Events", bundle: L10n.bundle)
        }
        /// 名前は、入れた人がマイページで「公演ページに名前を載せる」を選んだときだけ出ます。 — 公演ページの、セトリを入れた人の節
        static var creditFooter: LocalizedStringResource {
            LocalizedStringResource("events.credit.footer", defaultValue: "名前は、入れた人がマイページで「公演ページに名前を載せる」を選んだときだけ出ます。", table: "Events", bundle: L10n.bundle)
        }
        /// {names} ほか {count} 人 — 名前を載せる人と、載せない人の数 — 引数: names (string), count (count)
        static func creditNamesAnd(names: String, count: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.credit.names_and", defaultValue: "\(names) ほか \(count) 人", table: "Events", bundle: L10n.bundle)
        }
        /// 歌詞入力 — 公演ページの、セトリを入れた人の節
        static var creditRoleLyrics: LocalizedStringResource {
            LocalizedStringResource("events.credit.role_lyrics", defaultValue: "歌詞入力", table: "Events", bundle: L10n.bundle)
        }
        /// 歌唱者 — 公演ページの、セトリを入れた人の節
        static var creditRolePerformers: LocalizedStringResource {
            LocalizedStringResource("events.credit.role_performers", defaultValue: "歌唱者", table: "Events", bundle: L10n.bundle)
        }
        /// セトリ入力 — 公演ページの、セトリを入れた人の節
        static var creditRoleSetlist: LocalizedStringResource {
            LocalizedStringResource("events.credit.role_setlist", defaultValue: "セトリ入力", table: "Events", bundle: L10n.bundle)
        }
        /// このセトリを入れた人 — 見出し
        static var creditTitle: LocalizedStringResource {
            LocalizedStringResource("events.credit.title", defaultValue: "このセトリを入れた人", table: "Events", bundle: L10n.bundle)
        }
        /// {count} 人 — 名前を載せない人だけのとき — 引数: count (count)
        static func creditUnnamed(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.credit.unnamed", defaultValue: "\(count) 人", table: "Events", bundle: L10n.bundle)
        }
        /// 参加済み — 絞り込みの札
        static var filterAttended: LocalizedStringResource {
            LocalizedStringResource("events.filter.attended", defaultValue: "参加済み", table: "Events", bundle: L10n.bundle)
        }
        /// フィルタを解除 — 絞り込みを全部外すボタン
        static var filterClear: LocalizedStringResource {
            LocalizedStringResource("events.filter.clear", defaultValue: "フィルタを解除", table: "Events", bundle: L10n.bundle)
        }
        /// 除外: {kind} — 絞り込みの札。kind は種類の名前 — 引数: kind (string)
        static func filterExcluded(kind: String) -> LocalizedStringResource {
            LocalizedStringResource("events.filter.excluded", defaultValue: "除外: \(kind)", table: "Events", bundle: L10n.bundle)
        }
        /// お気に入り — 絞り込みの札
        static var filterFavorite: LocalizedStringResource {
            LocalizedStringResource("events.filter.favorite", defaultValue: "お気に入り", table: "Events", bundle: L10n.bundle)
        }
        /// メモあり — 絞り込みの札
        static var filterHasNote: LocalizedStringResource {
            LocalizedStringResource("events.filter.has_note", defaultValue: "メモあり", table: "Events", bundle: L10n.bundle)
        }
        /// 未参加 — 絞り込みの札
        static var filterNotAttended: LocalizedStringResource {
            LocalizedStringResource("events.filter.not_attended", defaultValue: "未参加", table: "Events", bundle: L10n.bundle)
        }
        /// ブランド — 項目名
        static var infoBrand: LocalizedStringResource {
            LocalizedStringResource("events.info.brand", defaultValue: "ブランド", table: "Events", bundle: L10n.bundle)
        }
        /// キャパ — 項目名
        static var infoCapacity: LocalizedStringResource {
            LocalizedStringResource("events.info.capacity", defaultValue: "キャパ", table: "Events", bundle: L10n.bundle)
        }
        /// {count}人 — 会場に入る人数 (桁区切り済み) — 引数: count (string)
        static func infoCapacityValue(count: String) -> LocalizedStringResource {
            LocalizedStringResource("events.info.capacity_value", defaultValue: "\(count)人", table: "Events", bundle: L10n.bundle)
        }
        /// キャスト — 数の札
        static var infoCast: LocalizedStringResource {
            LocalizedStringResource("events.info.cast", defaultValue: "キャスト", table: "Events", bundle: L10n.bundle)
        }
        /// 日付 — 項目名
        static var infoDate: LocalizedStringResource {
            LocalizedStringResource("events.info.date", defaultValue: "日付", table: "Events", bundle: L10n.bundle)
        }
        /// 当落発表 {date} — date は日時 — 引数: date (string)
        static func infoLotteryResult(date: String) -> LocalizedStringResource {
            LocalizedStringResource("events.info.lottery_result", defaultValue: "当落発表 \(date)", table: "Events", bundle: L10n.bundle)
        }
        /// 公式チケットページを開く — 公演ページの公演情報
        static var infoOpenOfficialTicket: LocalizedStringResource {
            LocalizedStringResource("events.info.open_official_ticket", defaultValue: "公式チケットページを開く", table: "Events", bundle: L10n.bundle)
        }
        /// 申込ページを開く — 公演ページの公演情報
        static var infoOpenSale: LocalizedStringResource {
            LocalizedStringResource("events.info.open_sale", defaultValue: "申込ページを開く", table: "Events", bundle: L10n.bundle)
        }
        /// このライブの円盤を持っている — 印を付ける行
        static var infoOwnsDisc: LocalizedStringResource {
            LocalizedStringResource("events.info.owns_disc", defaultValue: "このライブの円盤を持っている", table: "Events", bundle: L10n.bundle)
        }
        /// 推定含む — 価格の注記
        static var infoPriceEstimated: LocalizedStringResource {
            LocalizedStringResource("events.info.price_estimated", defaultValue: "推定含む", table: "Events", bundle: L10n.bundle)
        }
        /// 申込を記録 — 公演ページの公演情報
        static var infoRecordAdd: LocalizedStringResource {
            LocalizedStringResource("events.info.record_add", defaultValue: "申込を記録", table: "Events", bundle: L10n.bundle)
        }
        /// 記録を変える — 公演ページの公演情報
        static var infoRecordChange: LocalizedStringResource {
            LocalizedStringResource("events.info.record_change", defaultValue: "記録を変える", table: "Events", bundle: L10n.bundle)
        }
        /// 記録を外す — 公演ページの公演情報
        static var infoRecordRemove: LocalizedStringResource {
            LocalizedStringResource("events.info.record_remove", defaultValue: "記録を外す", table: "Events", bundle: L10n.bundle)
        }
        /// 対象: {shows} — 受付の対象の公演 — 引数: shows (string)
        static func infoSaleTarget(shows: String) -> LocalizedStringResource {
            LocalizedStringResource("events.info.sale_target", defaultValue: "対象: \(shows)", table: "Events", bundle: L10n.bundle)
        }
        /// チケット受付 — 見出し
        static var infoSales: LocalizedStringResource {
            LocalizedStringResource("events.info.sales", defaultValue: "チケット受付", table: "Events", bundle: L10n.bundle)
        }
        /// 受付を追加 — 公演ページの公演情報
        static var infoSalesAdd: LocalizedStringResource {
            LocalizedStringResource("events.info.sales_add", defaultValue: "受付を追加", table: "Events", bundle: L10n.bundle)
        }
        /// チケット受付は未登録です — 公演ページの公演情報
        static var infoSalesEmpty: LocalizedStringResource {
            LocalizedStringResource("events.info.sales_empty", defaultValue: "チケット受付は未登録です", table: "Events", bundle: L10n.bundle)
        }
        /// 配信 — 項目名
        static var infoStream: LocalizedStringResource {
            LocalizedStringResource("events.info.stream", defaultValue: "配信", table: "Events", bundle: L10n.bundle)
        }
        /// {name} (推定) — name は券の名前 — 引数: name (string)
        static func infoTicketEstimated(name: String) -> LocalizedStringResource {
            LocalizedStringResource("events.info.ticket_estimated", defaultValue: "\(name) (推定)", table: "Events", bundle: L10n.bundle)
        }
        /// 曲（延べ） — 数の札
        static var infoTotalSongs: LocalizedStringResource {
            LocalizedStringResource("events.info.total_songs", defaultValue: "曲（延べ）", table: "Events", bundle: L10n.bundle)
        }
        /// ユニーク曲 — 数の札。重なりを除いた曲数
        static var infoUniqueSongs: LocalizedStringResource {
            LocalizedStringResource("events.info.unique_songs", defaultValue: "ユニーク曲", table: "Events", bundle: L10n.bundle)
        }
        /// 会場 — 項目名
        static var infoVenue: LocalizedStringResource {
            LocalizedStringResource("events.info.venue", defaultValue: "会場", table: "Events", bundle: L10n.bundle)
        }
        /// 年度 — 項目名
        static var infoYear: LocalizedStringResource {
            LocalizedStringResource("events.info.year", defaultValue: "年度", table: "Events", bundle: L10n.bundle)
        }
        /// {year}年 — 公演ページの公演情報 — 引数: year (string)
        static func infoYearValue(year: String) -> LocalizedStringResource {
            LocalizedStringResource("events.info.year_value", defaultValue: "\(year)年", table: "Events", bundle: L10n.bundle)
        }
        /// イベントを追加 — 追加のボタン
        static var listAdd: LocalizedStringResource {
            LocalizedStringResource("events.list.add", defaultValue: "イベントを追加", table: "Events", bundle: L10n.bundle)
        }
        /// 畳む — 広げた一覧を戻す行
        static var listCollapse: LocalizedStringResource {
            LocalizedStringResource("events.list.collapse", defaultValue: "畳む", table: "Events", bundle: L10n.bundle)
        }
        /// フィルタ条件に合うライブが見つかりませんでした。 — ライブの一覧
        static var listFilterEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("events.list.filter_empty.message", defaultValue: "フィルタ条件に合うライブが見つかりませんでした。", table: "Events", bundle: L10n.bundle)
        }
        /// ほかのアーカイブ — 隠れているアーカイブを広げる行
        static var listMoreArchives: LocalizedStringResource {
            LocalizedStringResource("events.list.more_archives", defaultValue: "ほかのアーカイブ", table: "Events", bundle: L10n.bundle)
        }
        /// ほかの受付 — 隠れている受付を広げる行
        static var listMoreSales: LocalizedStringResource {
            LocalizedStringResource("events.list.more_sales", defaultValue: "ほかの受付", table: "Events", bundle: L10n.bundle)
        }
        /// 受付中のチケット — 見出し
        static var listOpenSales: LocalizedStringResource {
            LocalizedStringResource("events.list.open_sales", defaultValue: "受付中のチケット", table: "Events", bundle: L10n.bundle)
        }
        /// 開催済み — ライブの一覧の切り替え
        static var listPast: LocalizedStringResource {
            LocalizedStringResource("events.list.past", defaultValue: "開催済み", table: "Events", bundle: L10n.bundle)
        }
        /// 開催済みのライブはまだ登録されていません。 — ライブの一覧
        static var listPastEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("events.list.past_empty.message", defaultValue: "開催済みのライブはまだ登録されていません。", table: "Events", bundle: L10n.bundle)
        }
        /// 開催済みのライブがありません — ライブの一覧
        static var listPastEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("events.list.past_empty.title", defaultValue: "開催済みのライブがありません", table: "Events", bundle: L10n.bundle)
        }
        /// 絞り込みを解除 — 打った語を消すボタン
        static var listSearchEmptyAction: LocalizedStringResource {
            LocalizedStringResource("events.list.search_empty.action", defaultValue: "絞り込みを解除", table: "Events", bundle: L10n.bundle)
        }
        /// 「{query}」に一致するライブがありません — query は打った語 — 引数: query (string)
        static func listSearchEmptyMessage(query: String) -> LocalizedStringResource {
            LocalizedStringResource("events.list.search_empty.message", defaultValue: "「\(query)」に一致するライブがありません", table: "Events", bundle: L10n.bundle)
        }
        /// 絞り込み結果がありません — 検索で 1 件も残らなかったとき
        static var listSearchEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("events.list.search_empty.title", defaultValue: "絞り込み結果がありません", table: "Events", bundle: L10n.bundle)
        }
        /// ライブ名・会場 — 検索欄の薄い文字
        static var listSearchPrompt: LocalizedStringResource {
            LocalizedStringResource("events.list.search_prompt", defaultValue: "ライブ名・会場", table: "Events", bundle: L10n.bundle)
        }
        /// 今後の予定 — ライブの一覧の切り替え
        static var listUpcoming: LocalizedStringResource {
            LocalizedStringResource("events.list.upcoming", defaultValue: "今後の予定", table: "Events", bundle: L10n.bundle)
        }
        /// 現在、登録されている今後のライブはありません。「開催済み」タブもご確認ください。 — ライブの一覧
        static var listUpcomingEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("events.list.upcoming_empty.message", defaultValue: "現在、登録されている今後のライブはありません。「開催済み」タブもご確認ください。", table: "Events", bundle: L10n.bundle)
        }
        /// 今後の予定はありません — ライブの一覧
        static var listUpcomingEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("events.list.upcoming_empty.title", defaultValue: "今後の予定はありません", table: "Events", bundle: L10n.bundle)
        }
        /// 公演を追加 — 公演ページの右上のメニュー
        static var menuAddShow: LocalizedStringResource {
            LocalizedStringResource("events.menu.add_show", defaultValue: "公演を追加", table: "Events", bundle: L10n.bundle)
        }
        /// Apple Musicプレイリストに追加 — 公演ページの右上のメニュー
        static var menuAppleMusic: LocalizedStringResource {
            LocalizedStringResource("events.menu.apple_music", defaultValue: "Apple Musicプレイリストに追加", table: "Events", bundle: L10n.bundle)
        }
        /// ライブ名をコピー — 公演ページの右上のメニュー
        static var menuCopyName: LocalizedStringResource {
            LocalizedStringResource("events.menu.copy_name", defaultValue: "ライブ名をコピー", table: "Events", bundle: L10n.bundle)
        }
        /// 表示 — メニューの区分。セトリの見せ方
        static var menuDisplay: LocalizedStringResource {
            LocalizedStringResource("events.menu.display", defaultValue: "表示", table: "Events", bundle: L10n.bundle)
        }
        /// ライブを編集 — 公演ページの右上のメニュー
        static var menuEditEvent: LocalizedStringResource {
            LocalizedStringResource("events.menu.edit_event", defaultValue: "ライブを編集", table: "Events", bundle: L10n.bundle)
        }
        /// セトリを編集 — 公演ページの右上のメニュー
        static var menuEditSetlist: LocalizedStringResource {
            LocalizedStringResource("events.menu.edit_setlist", defaultValue: "セトリを編集", table: "Events", bundle: L10n.bundle)
        }
        /// 公演を編集 — 公演ページの右上のメニュー
        static var menuEditShow: LocalizedStringResource {
            LocalizedStringResource("events.menu.edit_show", defaultValue: "公演を編集", table: "Events", bundle: L10n.bundle)
        }
        /// ライブの編集履歴 — 公演ページの右上のメニュー
        static var menuEventHistory: LocalizedStringResource {
            LocalizedStringResource("events.menu.event_history", defaultValue: "ライブの編集履歴", table: "Events", bundle: L10n.bundle)
        }
        /// この公演の披露で投票を作る — 公演ページの右上のメニュー
        static var menuMakePoll: LocalizedStringResource {
            LocalizedStringResource("events.menu.make_poll", defaultValue: "この公演の披露で投票を作る", table: "Events", bundle: L10n.bundle)
        }
        /// 公式ページを開く — 公演ページの右上のメニュー
        static var menuOpenOfficial: LocalizedStringResource {
            LocalizedStringResource("events.menu.open_official", defaultValue: "公式ページを開く", table: "Events", bundle: L10n.bundle)
        }
        /// 全曲プレビュー再生 — 公演ページの右上のメニュー
        static var menuPlayPreviews: LocalizedStringResource {
            LocalizedStringResource("events.menu.play_previews", defaultValue: "全曲プレビュー再生", table: "Events", bundle: L10n.bundle)
        }
        /// セトリの編集履歴 — 公演ページの右上のメニュー
        static var menuSetlistHistory: LocalizedStringResource {
            LocalizedStringResource("events.menu.setlist_history", defaultValue: "セトリの編集履歴", table: "Events", bundle: L10n.bundle)
        }
        /// セトリ画像 — 公演ページの右上のメニュー
        static var menuSetlistImage: LocalizedStringResource {
            LocalizedStringResource("events.menu.setlist_image", defaultValue: "セトリ画像", table: "Events", bundle: L10n.bundle)
        }
        /// リンクをシェア — 公演ページの右上のメニュー
        static var menuShareLink: LocalizedStringResource {
            LocalizedStringResource("events.menu.share_link", defaultValue: "リンクをシェア", table: "Events", bundle: L10n.bundle)
        }
        /// この公演をシェア — 公演ページの右上のメニュー
        static var menuShareShow: LocalizedStringResource {
            LocalizedStringResource("events.menu.share_show", defaultValue: "この公演をシェア", table: "Events", bundle: L10n.bundle)
        }
        /// Spotifyプレイリストに追加 — 公演ページの右上のメニュー
        static var menuSpotify: LocalizedStringResource {
            LocalizedStringResource("events.menu.spotify", defaultValue: "Spotifyプレイリストに追加", table: "Events", bundle: L10n.bundle)
        }
        /// 再生停止 — 公演ページの右上のメニュー
        static var menuStop: LocalizedStringResource {
            LocalizedStringResource("events.menu.stop", defaultValue: "再生停止", table: "Events", bundle: L10n.bundle)
        }
        /// セトリを追加 — 公演ページで、まだ登録が無いとき
        static var pageAddSetlist: LocalizedStringResource {
            LocalizedStringResource("events.page.add_setlist", defaultValue: "セトリを追加", table: "Events", bundle: L10n.bundle)
        }
        /// セトリは公演後に登録されます — 公演ページで、まだ登録が無いとき
        static var pageBeforeShowMessage: LocalizedStringResource {
            LocalizedStringResource("events.page.before_show.message", defaultValue: "セトリは公演後に登録されます", table: "Events", bundle: L10n.bundle)
        }
        /// 公演前です — 公演ページで、まだ登録が無いとき
        static var pageBeforeShowTitle: LocalizedStringResource {
            LocalizedStringResource("events.page.before_show.title", defaultValue: "公演前です", table: "Events", bundle: L10n.bundle)
        }
        /// セトリ・出演者が登録されると表示されます — 公演ページで、まだ登録が無いとき
        static var pageNoCastMessage: LocalizedStringResource {
            LocalizedStringResource("events.page.no_cast.message", defaultValue: "セトリ・出演者が登録されると表示されます", table: "Events", bundle: L10n.bundle)
        }
        /// 出演情報がありません — 公演ページで、まだ登録が無いとき
        static var pageNoCastTitle: LocalizedStringResource {
            LocalizedStringResource("events.page.no_cast.title", defaultValue: "出演情報がありません", table: "Events", bundle: L10n.bundle)
        }
        /// このライブのセトリはまだ登録されていません。ログインして編集に参加できます — 公演ページで、まだ登録が無いとき
        static var pageNoSetlistMessage: LocalizedStringResource {
            LocalizedStringResource("events.page.no_setlist.message", defaultValue: "このライブのセトリはまだ登録されていません。ログインして編集に参加できます", table: "Events", bundle: L10n.bundle)
        }
        /// セトリ未登録 — 公演ページで、まだ登録が無いとき
        static var pageNoSetlistTitle: LocalizedStringResource {
            LocalizedStringResource("events.page.no_setlist.title", defaultValue: "セトリ未登録", table: "Events", bundle: L10n.bundle)
        }
        /// 「追加」から公演を登録できます — 公演ページで、まだ登録が無いとき
        static var pageNoShowMessage: LocalizedStringResource {
            LocalizedStringResource("events.page.no_show.message", defaultValue: "「追加」から公演を登録できます", table: "Events", bundle: L10n.bundle)
        }
        /// 公演がまだありません — 公演ページで、まだ登録が無いとき
        static var pageNoShowTitle: LocalizedStringResource {
            LocalizedStringResource("events.page.no_show.title", defaultValue: "公演がまだありません", table: "Events", bundle: L10n.bundle)
        }
        /// 「{name}」プレイリストを作成しました（{count}曲） — セトリから作るプレイリストの知らせ — 引数: name (string), count (count)
        static func playlistCreated(name: String, count: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.playlist.created", defaultValue: "「\(name)」プレイリストを作成しました（\(count)曲）", table: "Events", bundle: L10n.bundle)
        }
        /// プレイリスト作成中… — セトリから作るプレイリストの知らせ
        static var playlistCreating: LocalizedStringResource {
            LocalizedStringResource("events.playlist.creating", defaultValue: "プレイリスト作成中…", table: "Events", bundle: L10n.bundle)
        }
        /// アイドルライブDB から作成 — 作ったプレイリストの説明に入る
        static var playlistDescription: LocalizedStringResource {
            LocalizedStringResource("events.playlist.description", defaultValue: "アイドルライブDB から作成", table: "Events", bundle: L10n.bundle)
        }
        /// プレイリスト作成に失敗しました: {reason} — reason は OS のエラー文 — 引数: reason (string)
        static func playlistFailed(reason: String) -> LocalizedStringResource {
            LocalizedStringResource("events.playlist.failed", defaultValue: "プレイリスト作成に失敗しました: \(reason)", table: "Events", bundle: L10n.bundle)
        }
        /// Apple Musicのサブスクリプションが必要です — セトリから作るプレイリストの知らせ
        static var playlistNeedSubscription: LocalizedStringResource {
            LocalizedStringResource("events.playlist.need_subscription", defaultValue: "Apple Musicのサブスクリプションが必要です", table: "Events", bundle: L10n.bundle)
        }
        /// Apple Music IDが登録されている曲がありません — セトリから作るプレイリストの知らせ
        static var playlistNoSongs: LocalizedStringResource {
            LocalizedStringResource("events.playlist.no_songs", defaultValue: "Apple Music IDが登録されている曲がありません", table: "Events", bundle: L10n.bundle)
        }
        /// プレイリスト作成中… {done}/{all} — セトリから作るプレイリストの知らせ — 引数: done (int), all (int)
        static func playlistProgress(done: Int, all: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.playlist.progress", defaultValue: "プレイリスト作成中… \(String(done))/\(String(all))", table: "Events", bundle: L10n.bundle)
        }
        /// プレイリスト — 知らせの見出し
        static var playlistTitle: LocalizedStringResource {
            LocalizedStringResource("events.playlist.title", defaultValue: "プレイリスト", table: "Events", bundle: L10n.bundle)
        }
        /// {title} を所有に追加 — 読み上げ。title は円盤の題 — 引数: title (string)
        static func releasesAddA11y(title: String) -> LocalizedStringResource {
            LocalizedStringResource("events.releases.add.a11y", defaultValue: "\(title) を所有に追加", table: "Events", bundle: L10n.bundle)
        }
        /// 購入ページ — 映像円盤の節
        static var releasesBuy: LocalizedStringResource {
            LocalizedStringResource("events.releases.buy", defaultValue: "購入ページ", table: "Events", bundle: L10n.bundle)
        }
        /// 持っている円盤に印を付けられます。 — 映像円盤の節
        static var releasesFooter: LocalizedStringResource {
            LocalizedStringResource("events.releases.footer", defaultValue: "持っている円盤に印を付けられます。", table: "Events", bundle: L10n.bundle)
        }
        /// 映像円盤 — Blu-ray・DVD の見出し
        static var releasesHeader: LocalizedStringResource {
            LocalizedStringResource("events.releases.header", defaultValue: "映像円盤", table: "Events", bundle: L10n.bundle)
        }
        /// 未所有 — 映像円盤の節
        static var releasesNotOwned: LocalizedStringResource {
            LocalizedStringResource("events.releases.not_owned", defaultValue: "未所有", table: "Events", bundle: L10n.bundle)
        }
        /// 所有 — 映像円盤の節
        static var releasesOwned: LocalizedStringResource {
            LocalizedStringResource("events.releases.owned", defaultValue: "所有", table: "Events", bundle: L10n.bundle)
        }
        /// {owned}/{all} 所有 — 持っている円盤の数/全部 — 引数: owned (int), all (int)
        static func releasesOwnedRatio(owned: Int, all: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.releases.owned_ratio", defaultValue: "\(String(owned))/\(String(all)) 所有", table: "Events", bundle: L10n.bundle)
        }
        /// {title} を所有から外す — 読み上げ。title は円盤の題 — 引数: title (string)
        static func releasesRemoveA11y(title: String) -> LocalizedStringResource {
            LocalizedStringResource("events.releases.remove.a11y", defaultValue: "\(title) を所有から外す", table: "Events", bundle: L10n.bundle)
        }
        /// 直す — 公演ページの参戦レポ
        static var reportEdit: LocalizedStringResource {
            LocalizedStringResource("events.report.edit", defaultValue: "直す", table: "Events", bundle: L10n.bundle)
        }
        /// 自分の参戦レポ — 見出し
        static var reportMine: LocalizedStringResource {
            LocalizedStringResource("events.report.mine", defaultValue: "自分の参戦レポ", table: "Events", bundle: L10n.bundle)
        }
        /// 開けませんでした — 公演ページの参戦レポ
        static var reportOpenFailed: LocalizedStringResource {
            LocalizedStringResource("events.report.open_failed", defaultValue: "開けませんでした", table: "Events", bundle: L10n.bundle)
        }
        /// みんなの参戦レポ — 見出し・画面の題
        static var reportOthers: LocalizedStringResource {
            LocalizedStringResource("events.report.others", defaultValue: "みんなの参戦レポ", table: "Events", bundle: L10n.bundle)
        }
        /// すべて見る — 公演ページの参戦レポ
        static var reportShowAll: LocalizedStringResource {
            LocalizedStringResource("events.report.show_all", defaultValue: "すべて見る", table: "Events", bundle: L10n.bundle)
        }
        /// 参戦レポを書く — 公演ページの参戦レポ
        static var reportWrite: LocalizedStringResource {
            LocalizedStringResource("events.report.write", defaultValue: "参戦レポを書く", table: "Events", bundle: L10n.bundle)
        }
        /// 全員 — セトリの行の札。出演者の全員が歌った曲
        static var setlistAllCast: LocalizedStringResource {
            LocalizedStringResource("events.setlist.all_cast", defaultValue: "全員", table: "Events", bundle: L10n.bundle)
        }
        /// 折ったサイリウムの本数 — セトリの行
        static var setlistGlowsticks: LocalizedStringResource {
            LocalizedStringResource("events.setlist.glowsticks", defaultValue: "折ったサイリウムの本数", table: "Events", bundle: L10n.bundle)
        }
        /// 本編 — アンコールの前の部
        static var setlistMainSection: LocalizedStringResource {
            LocalizedStringResource("events.setlist.main_section", defaultValue: "本編", table: "Events", bundle: L10n.bundle)
        }
        /// 感想カードを作る — セトリの行
        static var setlistMakeCard: LocalizedStringResource {
            LocalizedStringResource("events.setlist.make_card", defaultValue: "感想カードを作る", table: "Events", bundle: L10n.bundle)
        }
        /// 一覧 — セトリの見せ方の切り替え
        static var setlistViewList: LocalizedStringResource {
            LocalizedStringResource("events.setlist.view_list", defaultValue: "一覧", table: "Events", bundle: L10n.bundle)
        }
        /// 歌唱表 — セトリの見せ方の切り替え。誰がどの曲を歌ったかの表
        static var setlistViewMatrix: LocalizedStringResource {
            LocalizedStringResource("events.setlist.view_matrix", defaultValue: "歌唱表", table: "Events", bundle: L10n.bundle)
        }
        /// {count}公演 — 公演の数 — 引数: count (count)
        static func showCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("events.show_count", defaultValue: "\(count)公演", table: "Events", bundle: L10n.bundle)
        }
        /// 参加の記録 — 保存に失敗したときの「〇〇に失敗しました」に入る名前
        static var writeAttendance: LocalizedStringResource {
            LocalizedStringResource("events.write.attendance", defaultValue: "参加の記録", table: "Events", bundle: L10n.bundle)
        }
        /// お気に入りの記録 — 同上
        static var writeFavorite: LocalizedStringResource {
            LocalizedStringResource("events.write.favorite", defaultValue: "お気に入りの記録", table: "Events", bundle: L10n.bundle)
        }
        /// 所有の記録 — 同上
        static var writeOwned: LocalizedStringResource {
            LocalizedStringResource("events.write.owned", defaultValue: "所有の記録", table: "Events", bundle: L10n.bundle)
        }
        /// 円盤の記録 — 同上
        static var writeOwnedDisc: LocalizedStringResource {
            LocalizedStringResource("events.write.owned_disc", defaultValue: "円盤の記録", table: "Events", bundle: L10n.bundle)
        }
        /// 座席の記録 — 同上
        static var writeSeat: LocalizedStringResource {
            LocalizedStringResource("events.write.seat", defaultValue: "座席の記録", table: "Events", bundle: L10n.bundle)
        }
        /// 見た記録 — 同上。会場や配信で見た記録
        static var writeSeen: LocalizedStringResource {
            LocalizedStringResource("events.write.seen", defaultValue: "見た記録", table: "Events", bundle: L10n.bundle)
        }
    }
}
