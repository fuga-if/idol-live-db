// 生成物: i18n/catalog/components.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/components.json の文言 (表 Components)
    enum Components {
        /// 全て — 絞らない
        static var all: LocalizedStringResource {
            LocalizedStringResource("components.all", defaultValue: "全て", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 参加を登録 — スワイプのボタン
        static var attendanceAdd: LocalizedStringResource {
            LocalizedStringResource("components.attendance.add", defaultValue: "参加を登録", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {kind}で参加 — kind は参加の形 (現地・配信など)。読み上げ — 引数: kind (string)
        static func attendanceAddKindA11y(kind: String) -> LocalizedStringResource {
            LocalizedStringResource("components.attendance.add_kind.a11y", defaultValue: "\(kind)で参加", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 取消 — 参加の記録を消すスワイプのボタン
        static var attendanceClear: LocalizedStringResource {
            LocalizedStringResource("components.attendance.clear", defaultValue: "取消", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 参加した公演を編集 — 読み上げ
        static var attendanceEditShowsA11y: LocalizedStringResource {
            LocalizedStringResource("components.attendance.edit_shows.a11y", defaultValue: "参加した公演を編集", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 参加した公演を選ぶ — 読み上げ
        static var attendancePickShowsA11y: LocalizedStringResource {
            LocalizedStringResource("components.attendance.pick_shows.a11y", defaultValue: "参加した公演を選ぶ", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {kind}を外す — kind は参加の形 (現地・配信など)。読み上げ — 引数: kind (string)
        static func attendanceRemoveA11y(kind: String) -> LocalizedStringResource {
            LocalizedStringResource("components.attendance.remove.a11y", defaultValue: "\(kind)を外す", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// カラー: {name} — name は色の名前。読み上げ — 引数: name (string)
        static func colorA11y(name: String) -> LocalizedStringResource {
            LocalizedStringResource("components.color.a11y", defaultValue: "カラー: \(name)", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コピー — 長押しメニュー
        static var copy: LocalizedStringResource {
            LocalizedStringResource("components.copy", defaultValue: "コピー", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 円盤を持っている印を付ける — 読み上げ
        static var discNotOwnedA11y: LocalizedStringResource {
            LocalizedStringResource("components.disc.not_owned.a11y", defaultValue: "円盤を持っている印を付ける", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 円盤を持っている。押すと外す — 読み上げ
        static var discOwnedA11y: LocalizedStringResource {
            LocalizedStringResource("components.disc.owned.a11y", defaultValue: "円盤を持っている。押すと外す", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 円盤 — ライブの Blu-ray / DVD を持っている印。幅が狭い
        static var discTitle: LocalizedStringResource {
            LocalizedStringResource("components.disc.title", defaultValue: "円盤", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 運営の確認後に反映されます。ご協力ありがとうございます！ — 共通の部品
        static var editRequestMessage: LocalizedStringResource {
            LocalizedStringResource("components.edit_request.message", defaultValue: "運営の確認後に反映されます。ご協力ありがとうございます！", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 修正リクエストを送信しました — 共通の部品
        static var editRequestTitle: LocalizedStringResource {
            LocalizedStringResource("components.edit_request.title", defaultValue: "修正リクエストを送信しました", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 参加状態 — 共通の部品
        static var filterAttendance: LocalizedStringResource {
            LocalizedStringResource("components.filter.attendance", defaultValue: "参加状態", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 属性 — アイドルの属性 (キュートなど)
        static var filterAttribute: LocalizedStringResource {
            LocalizedStringResource("components.filter.attribute", defaultValue: "属性", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// カテゴリ — タグの分類
        static var filterCategory: LocalizedStringResource {
            LocalizedStringResource("components.filter.category", defaultValue: "カテゴリ", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 表示設定 — 共通の部品
        static var filterDisplay: LocalizedStringResource {
            LocalizedStringResource("components.filter.display", defaultValue: "表示設定", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// メモがあるイベントのみ — 共通の部品
        static var filterEventNoteOnly: LocalizedStringResource {
            LocalizedStringResource("components.filter.event_note_only", defaultValue: "メモがあるイベントのみ", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// メモがあるアイドルのみ — 共通の部品
        static var filterIdolNoteOnly: LocalizedStringResource {
            LocalizedStringResource("components.filter.idol_note_only", defaultValue: "メモがあるアイドルのみ", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {kind} 除外 — kind はライブの種別。読み上げ — 引数: kind (string)
        static func filterKindExcludedA11y(kind: String) -> LocalizedStringResource {
            LocalizedStringResource("components.filter.kind_excluded.a11y", defaultValue: "\(kind) 除外", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {kind} 表示 — kind はライブの種別。読み上げ — 引数: kind (string)
        static func filterKindShownA11y(kind: String) -> LocalizedStringResource {
            LocalizedStringResource("components.filter.kind_shown.a11y", defaultValue: "\(kind) 表示", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全て表示中 — 共通の部品
        static var filterKindsAll: LocalizedStringResource {
            LocalizedStringResource("components.filter.kinds_all", defaultValue: "全て表示中", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 複数選択可能 — 共通の部品
        static var filterMulti: LocalizedStringResource {
            LocalizedStringResource("components.filter.multi", defaultValue: "複数選択可能", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当のみ — 共通の部品
        static var filterMyPickOnly: LocalizedStringResource {
            LocalizedStringResource("components.filter.my_pick_only", defaultValue: "担当のみ", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ブランドの区切りを外して通しで並べます — 共通の部品
        static var filterNoBrandGroups: LocalizedStringResource {
            LocalizedStringResource("components.filter.no_brand_groups", defaultValue: "ブランドの区切りを外して通しで並べます", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// CV名を併記 — 共通の部品
        static var filterShowCv: LocalizedStringResource {
            LocalizedStringResource("components.filter.show_cv", defaultValue: "CV名を併記", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セトリ情報がないイベントも表示 — 共通の部品
        static var filterShowEmpty: LocalizedStringResource {
            LocalizedStringResource("components.filter.show_empty", defaultValue: "セトリ情報がないイベントも表示", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// その会場で公演があったライブに絞ります — 共通の部品
        static var filterVenueFooter: LocalizedStringResource {
            LocalizedStringResource("components.filter.venue_footer", defaultValue: "その会場で公演があったライブに絞ります", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブが見つかりません — 共通の部品
        static var filteredNoEvents: LocalizedStringResource {
            LocalizedStringResource("components.filtered.no_events", defaultValue: "ライブが見つかりません", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドルが見つかりません — 共通の部品
        static var filteredNoIdols: LocalizedStringResource {
            LocalizedStringResource("components.filtered.no_idols", defaultValue: "アイドルが見つかりません", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演が見つかりません — 共通の部品
        static var filteredNoShows: LocalizedStringResource {
            LocalizedStringResource("components.filtered.no_shows", defaultValue: "公演が見つかりません", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 楽曲が見つかりません — 共通の部品
        static var filteredNoSongs: LocalizedStringResource {
            LocalizedStringResource("components.filtered.no_songs", defaultValue: "楽曲が見つかりません", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {venue}での公演 — 画面の題 — 引数: venue (string)
        static func filteredShowsAt(venue: String) -> LocalizedStringResource {
            LocalizedStringResource("components.filtered.shows_at", defaultValue: "\(venue)での公演", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイテムが見つかりません — 共通の部品
        static var gridEmpty: LocalizedStringResource {
            LocalizedStringResource("components.grid.empty", defaultValue: "アイテムが見つかりません", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 運営 — 編集した人が運営
        static var historyByAdmin: LocalizedStringResource {
            LocalizedStringResource("components.history.by_admin", defaultValue: "運営", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 新規追加されました — 共通の部品
        static var historyCreated: LocalizedStringResource {
            LocalizedStringResource("components.history.created", defaultValue: "新規追加されました", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 削除されました — 共通の部品
        static var historyDeleted: LocalizedStringResource {
            LocalizedStringResource("components.history.deleted", defaultValue: "削除されました", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// このデータがまだ一度も編集されていないか、編集が反映待ちです。 — 共通の部品
        static var historyEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("components.history.empty.message", defaultValue: "このデータがまだ一度も編集されていないか、編集が反映待ちです。", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 編集履歴はありません — 共通の部品
        static var historyEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("components.history.empty.title", defaultValue: "編集履歴はありません", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ジャケット画像 — 編集履歴の項目の名前
        static var historyFieldArtwork: LocalizedStringResource {
            LocalizedStringResource("components.history.field.artwork", defaultValue: "ジャケット画像", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ブロック — セトリの区切り
        static var historyFieldBlock: LocalizedStringResource {
            LocalizedStringResource("components.history.field.block", defaultValue: "ブロック", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// キャスト — 声優
        static var historyFieldCast: LocalizedStringResource {
            LocalizedStringResource("components.history.field.cast", defaultValue: "キャスト", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 都市 — 編集履歴の項目の名前
        static var historyFieldCity: LocalizedStringResource {
            LocalizedStringResource("components.history.field.city", defaultValue: "都市", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// イメージカラー — 編集履歴の項目の名前
        static var historyFieldColor: LocalizedStringResource {
            LocalizedStringResource("components.history.field.color", defaultValue: "イメージカラー", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演ラベル — DAY1 など
        static var historyFieldDayLabel: LocalizedStringResource {
            LocalizedStringResource("components.history.field.day_label", defaultValue: "公演ラベル", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 削除フラグ — 編集履歴の項目の名前
        static var historyFieldDeleted: LocalizedStringResource {
            LocalizedStringResource("components.history.field.deleted", defaultValue: "削除フラグ", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アンコール — 編集履歴の項目の名前
        static var historyFieldEncore: LocalizedStringResource {
            LocalizedStringResource("components.history.field.encore", defaultValue: "アンコール", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 終了日 — 編集履歴の項目の名前
        static var historyFieldEndDate: LocalizedStringResource {
            LocalizedStringResource("components.history.field.end_date", defaultValue: "終了日", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 読み (かな) — 編集履歴の項目の名前
        static var historyFieldKana: LocalizedStringResource {
            LocalizedStringResource("components.history.field.kana", defaultValue: "読み (かな)", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名称 — 編集履歴の項目の名前
        static var historyFieldName: LocalizedStringResource {
            LocalizedStringResource("components.history.field.name", defaultValue: "名称", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公式URL — 編集履歴の項目の名前
        static var historyFieldOfficialUrl: LocalizedStringResource {
            LocalizedStringResource("components.history.field.official_url", defaultValue: "公式URL", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 開場 — 開場の時刻
        static var historyFieldOpenTime: LocalizedStringResource {
            LocalizedStringResource("components.history.field.open_time", defaultValue: "開場", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 順番 — セトリの何曲目か
        static var historyFieldPosition: LocalizedStringResource {
            LocalizedStringResource("components.history.field.position", defaultValue: "順番", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セトリ項目 — 編集履歴の項目の名前
        static var historyFieldSetlistItem: LocalizedStringResource {
            LocalizedStringResource("components.history.field.setlist_item", defaultValue: "セトリ項目", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演日 — 編集履歴の項目の名前
        static var historyFieldShowDate: LocalizedStringResource {
            LocalizedStringResource("components.history.field.show_date", defaultValue: "公演日", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 並び順 — 編集履歴の項目の名前
        static var historyFieldSortOrder: LocalizedStringResource {
            LocalizedStringResource("components.history.field.sort_order", defaultValue: "並び順", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 開始日 — 編集履歴の項目の名前
        static var historyFieldStartDate: LocalizedStringResource {
            LocalizedStringResource("components.history.field.start_date", defaultValue: "開始日", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 開演 — 開演の時刻
        static var historyFieldStartTime: LocalizedStringResource {
            LocalizedStringResource("components.history.field.start_time", defaultValue: "開演", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 更新日時 — 編集履歴の項目の名前
        static var historyFieldUpdatedAt: LocalizedStringResource {
            LocalizedStringResource("components.history.field.updated_at", defaultValue: "更新日時", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 読み込み中... — 共通の部品
        static var historyLoading: LocalizedStringResource {
            LocalizedStringResource("components.history.loading", defaultValue: "読み込み中...", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// (なし) — 変わる前・後の値が無い
        static var historyNoValue: LocalizedStringResource {
            LocalizedStringResource("components.history.no_value", defaultValue: "(なし)", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 差戻し済み — 取り消された編集の札
        static var historyReverted: LocalizedStringResource {
            LocalizedStringResource("components.history.reverted", defaultValue: "差戻し済み", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 巻き戻し — 前の内容に戻した編集
        static var historyRollback: LocalizedStringResource {
            LocalizedStringResource("components.history.rollback", defaultValue: "巻き戻し", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セットリスト全体が更新されました — 共通の部品
        static var historySetlistUpdated: LocalizedStringResource {
            LocalizedStringResource("components.history.setlist_updated", defaultValue: "セットリスト全体が更新されました", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 編集履歴 — 共通の部品
        static var historyTitle: LocalizedStringResource {
            LocalizedStringResource("components.history.title", defaultValue: "編集履歴", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 内容が更新されました — 共通の部品
        static var historyUpdated: LocalizedStringResource {
            LocalizedStringResource("components.history.updated", defaultValue: "内容が更新されました", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ユニットから追加 — ユニットのメンバーをまとめて選ぶ
        static var idolPickerAddFromUnit: LocalizedStringResource {
            LocalizedStringResource("components.idol_picker.add_from_unit", defaultValue: "ユニットから追加", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// このブランドに該当するアイドルがいません — 共通の部品
        static var idolPickerEmptyBrand: LocalizedStringResource {
            LocalizedStringResource("components.idol_picker.empty_brand", defaultValue: "このブランドに該当するアイドルがいません", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドル名 / CV名で検索 — 検索欄の薄い文字
        static var idolPickerSearchPrompt: LocalizedStringResource {
            LocalizedStringResource("components.idol_picker.search_prompt", defaultValue: "アイドル名 / CV名で検索", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 変更履歴が残り、間違えてもいつでも戻せます — 共通の部品
        static var loginToEditHistory: LocalizedStringResource {
            LocalizedStringResource("components.login_to_edit.history", defaultValue: "変更履歴が残り、間違えてもいつでも戻せます", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 編集は承認待ちなし。すぐ全員に反映されます — 共通の部品
        static var loginToEditInstant: LocalizedStringResource {
            LocalizedStringResource("components.login_to_edit.instant", defaultValue: "編集は承認待ちなし。すぐ全員に反映されます", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブ・公演・セトリ・楽曲の情報は、ログインしたユーザーみんなで編集できます。誤りの修正や新しいライブの追加に、ぜひ協力してください。 — 共通の部品
        static var loginToEditMessage: LocalizedStringResource {
            LocalizedStringResource("components.login_to_edit.message", defaultValue: "ライブ・公演・セトリ・楽曲の情報は、ログインしたユーザーみんなで編集できます。誤りの修正や新しいライブの追加に、ぜひ協力してください。", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ログインして編集に参加 — 共通の部品
        static var loginToEditTitle: LocalizedStringResource {
            LocalizedStringResource("components.login_to_edit.title", defaultValue: "ログインして編集に参加", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 閲覧はログイン不要。編集する時だけログインします — 共通の部品
        static var loginToEditViewFree: LocalizedStringResource {
            LocalizedStringResource("components.login_to_edit.view_free", defaultValue: "閲覧はログイン不要。編集する時だけログインします", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 習熟度 {level} — level は段の名前。読み上げ — 引数: level (string)
        static func masteryLevelA11y(level: String) -> LocalizedStringResource {
            LocalizedStringResource("components.mastery.level.a11y", defaultValue: "習熟度 \(level)", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 未設定 — 習熟度を付けていない状態に戻すボタン
        static var masteryUnset: LocalizedStringResource {
            LocalizedStringResource("components.mastery.unset", defaultValue: "未設定", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// その他の操作 — 「…」のメニューの読み上げ
        static var moreActions: LocalizedStringResource {
            LocalizedStringResource("components.more_actions", defaultValue: "その他の操作", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// メモ — 見出し・ボタン
        static var note: LocalizedStringResource {
            LocalizedStringResource("components.note", defaultValue: "メモ", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 出演者 {count}名 — 顔が並んだ所の読み上げ — 引数: count (count)
        static func performersA11y(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("components.performers.a11y", defaultValue: "出演者 \(count)名", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 決定 — 選んだものを決めるボタン
        static var pickerCommit: LocalizedStringResource {
            LocalizedStringResource("components.picker.commit", defaultValue: "決定", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 完了 — 入力を終えるボタン
        static var pickerDone: LocalizedStringResource {
            LocalizedStringResource("components.picker.done", defaultValue: "完了", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 見つかりません — 検索で 1 件も当たらない
        static var pickerEmpty: LocalizedStringResource {
            LocalizedStringResource("components.picker.empty", defaultValue: "見つかりません", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「{query}」に一致する項目がありません — 共通の部品 — 引数: query (string)
        static func pickerNoMatch(query: String) -> LocalizedStringResource {
            LocalizedStringResource("components.picker.no_match", defaultValue: "「\(query)」に一致する項目がありません", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 選択なし — 絞り込みを外す行
        static var pickerNone: LocalizedStringResource {
            LocalizedStringResource("components.picker.none", defaultValue: "選択なし", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {title}を検索 — title は選ぶものの名前。検索欄の薄い文字 — 引数: title (string)
        static func pickerSearchPrompt(title: String) -> LocalizedStringResource {
            LocalizedStringResource("components.picker.search_prompt", defaultValue: "\(title)を検索", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 座席を記録 — 読み上げ
        static var seatAddA11y: LocalizedStringResource {
            LocalizedStringResource("components.seat.add.a11y", defaultValue: "座席を記録", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 例: アリーナ A6 12列 34番 — 共通の部品
        static var seatExample: LocalizedStringResource {
            LocalizedStringResource("components.seat.example", defaultValue: "例: アリーナ A6 12列 34番", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ブロック・列・番号など、自由に記録できます。 — 共通の部品
        static var seatFooter: LocalizedStringResource {
            LocalizedStringResource("components.seat.footer", defaultValue: "ブロック・列・番号など、自由に記録できます。", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 座席 — 自分の座席の記録
        static var seatTitle: LocalizedStringResource {
            LocalizedStringResource("components.seat.title", defaultValue: "座席", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 座席: {seat} — 読み上げ — 引数: seat (string)
        static func seatValueA11y(seat: String) -> LocalizedStringResource {
            LocalizedStringResource("components.seat.value.a11y", defaultValue: "座席: \(seat)", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Spotify で鳴らせませんでした — 共通の部品
        static var spotifyFailed: LocalizedStringResource {
            LocalizedStringResource("components.spotify.failed", defaultValue: "Spotify で鳴らせませんでした", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Spotify を開く — 共通の部品
        static var spotifyOpen: LocalizedStringResource {
            LocalizedStringResource("components.spotify.open", defaultValue: "Spotify を開く", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 件 — 数の後ろに付く単位
        static var unitItems: LocalizedStringResource {
            LocalizedStringResource("components.unit.items", defaultValue: "件", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 人 — 数の後ろに付く単位
        static var unitPeople: LocalizedStringResource {
            LocalizedStringResource("components.unit.people", defaultValue: "人", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ユニット名で検索 — 検索欄の薄い文字
        static var unitPickerSearchPrompt: LocalizedStringResource {
            LocalizedStringResource("components.unit_picker.search_prompt", defaultValue: "ユニット名で検索", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ユニットを選択 — 共通の部品
        static var unitPickerTitle: LocalizedStringResource {
            LocalizedStringResource("components.unit_picker.title", defaultValue: "ユニットを選択", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 旧: {name} — 会場の前の名前 — 引数: name (string)
        static func venuePickerFormer(name: String) -> LocalizedStringResource {
            LocalizedStringResource("components.venue_picker.former", defaultValue: "旧: \(name)", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「{query}」に一致する会場がありません — 共通の部品 — 引数: query (string)
        static func venuePickerNoMatch(query: String) -> LocalizedStringResource {
            LocalizedStringResource("components.venue_picker.no_match", defaultValue: "「\(query)」に一致する会場がありません", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 会場名・旧名・地域で検索 — 検索欄の薄い文字
        static var venuePickerSearchPrompt: LocalizedStringResource {
            LocalizedStringResource("components.venue_picker.search_prompt", defaultValue: "会場名・旧名・地域で検索", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 小窓を閉じる — 読み上げ
        static var videoCloseA11y: LocalizedStringResource {
            LocalizedStringResource("components.video.close.a11y", defaultValue: "小窓を閉じる", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// YouTube で開く — 共通の部品
        static var videoOpenYoutube: LocalizedStringResource {
            LocalizedStringResource("components.video.open_youtube", defaultValue: "YouTube で開く", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 大きさを切り替える — 小窓の大きさ。読み上げ
        static var videoResizeA11y: LocalizedStringResource {
            LocalizedStringResource("components.video.resize.a11y", defaultValue: "大きさを切り替える", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 参考動画 — 見出し・題の無い動画の名前
        static var videoTitle: LocalizedStringResource {
            LocalizedStringResource("components.video.title", defaultValue: "参考動画", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 視聴した公演を編集 — あとから映像で見た公演。読み上げ
        static var watchedEditShowsA11y: LocalizedStringResource {
            LocalizedStringResource("components.watched.edit_shows.a11y", defaultValue: "視聴した公演を編集", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 視聴した公演を選ぶ — あとから映像で見た公演。読み上げ
        static var watchedPickShowsA11y: LocalizedStringResource {
            LocalizedStringResource("components.watched.pick_shows.a11y", defaultValue: "視聴した公演を選ぶ", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 習熟度の記録 — 保存できなかった操作の名前
        static var writeMastery: LocalizedStringResource {
            LocalizedStringResource("components.write.mastery", defaultValue: "習熟度の記録", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// メモの保存 — 保存できなかった操作の名前
        static var writeNote: LocalizedStringResource {
            LocalizedStringResource("components.write.note", defaultValue: "メモの保存", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 座席の保存 — 保存できなかった操作の名前
        static var writeSeat: LocalizedStringResource {
            LocalizedStringResource("components.write.seat", defaultValue: "座席の保存", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {kind}の切り替え — kind は印の名前 (お気に入り・担当など)。保存できなかった操作の名前 — 引数: kind (string)
        static func writeToggle(kind: String) -> LocalizedStringResource {
            LocalizedStringResource("components.write.toggle", defaultValue: "\(kind)の切り替え", table: "Components", locale: L10n.locale, bundle: L10n.bundle)
        }
    }
}
