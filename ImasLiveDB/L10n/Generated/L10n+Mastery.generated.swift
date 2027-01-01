// 生成物: i18n/catalog/mastery.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/mastery.json の文言 (表 Mastery)
    enum Mastery {
        /// CDシリーズ — 習熟度の画面
        static var axisCdSeries: LocalizedStringResource {
            LocalizedStringResource("mastery.axis.cd_series", defaultValue: "CDシリーズ", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 年代 — 曲のリリース年代
        static var axisEra: LocalizedStringResource {
            LocalizedStringResource("mastery.axis.era", defaultValue: "年代", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ユニット — 習熟度の画面
        static var axisUnit: LocalizedStringResource {
            LocalizedStringResource("mastery.axis.unit", defaultValue: "ユニット", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}枚 — CD の枚数 — 引数: count (count)
        static func discCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("mastery.disc_count", defaultValue: "\(count)枚", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 絞り込みを緩めてください。 — 習熟度の画面
        static var emptyMessage: LocalizedStringResource {
            LocalizedStringResource("mastery.empty.message", defaultValue: "絞り込みを緩めてください。", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 該当するグループがありません — 習熟度の画面
        static var emptyTitle: LocalizedStringResource {
            LocalizedStringResource("mastery.empty.title", defaultValue: "該当するグループがありません", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// フィルタ — 習熟度の画面
        static var filterA11y: LocalizedStringResource {
            LocalizedStringResource("mastery.filter.a11y", defaultValue: "フィルタ", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全て — ブランドで絞らない
        static var filterAllBrands: LocalizedStringResource {
            LocalizedStringResource("mastery.filter.all_brands", defaultValue: "全て", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まとめて変える — 習熟度の画面
        static var groupBulkA11y: LocalizedStringResource {
            LocalizedStringResource("mastery.group.bulk.a11y", defaultValue: "まとめて変える", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この {count} 曲すべて — メニューの見出し — 引数: count (count)
        static func groupBulkAll(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("mastery.group.bulk_all", defaultValue: "この \(count) 曲すべて", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 未設定に戻す — 習熟度の画面
        static var groupBulkClear: LocalizedStringResource {
            LocalizedStringResource("mastery.group.bulk_clear", defaultValue: "未設定に戻す", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 未設定の {count} 曲だけ — メニューの見出し — 引数: count (count)
        static func groupBulkUnset(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("mastery.group.bulk_unset", defaultValue: "未設定の \(count) 曲だけ", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 段階の絞り込みを外してください。 — 習熟度の画面
        static var groupEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("mastery.group.empty.message", defaultValue: "段階の絞り込みを外してください。", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 該当する曲がありません — 習熟度の画面
        static var groupEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("mastery.group.empty.title", defaultValue: "該当する曲がありません", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 押すと 1 段上がります。行を左スワイプすると段を選べます — 習熟度の画面
        static var groupRowHintA11y: LocalizedStringResource {
            LocalizedStringResource("mastery.group.row_hint.a11y", defaultValue: "押すと 1 段上がります。行を左スワイプすると段を選べます", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {shown} / {count}曲 — 絞り込み中の曲数 / 全部の曲数 — 引数: shown (int), count (count)
        static func groupShownCount(shown: Int, count: Int) -> LocalizedStringResource {
            LocalizedStringResource("mastery.group.shown_count", defaultValue: "\(String(shown)) / \(count)曲", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 収録曲 — 習熟度の画面
        static var groupSongs: LocalizedStringResource {
            LocalizedStringResource("mastery.group.songs", defaultValue: "収録曲", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// このグループの習熟度 — 習熟度の画面
        static var groupSummary: LocalizedStringResource {
            LocalizedStringResource("mastery.group.summary", defaultValue: "このグループの習熟度", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}曲を「{level}」に — まとめて変えたあとの知らせ — 引数: count (count), level (string)
        static func groupUndoLabel(count: Int, level: String) -> LocalizedStringResource {
            LocalizedStringResource("mastery.group.undo_label", defaultValue: "\(count)曲を「\(level)」に", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// グループ別 — 習熟度の画面
        static var groups: LocalizedStringResource {
            LocalizedStringResource("mastery.groups", defaultValue: "グループ別", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count} 件 — グループの数 — 引数: count (count)
        static func groupsCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("mastery.groups_count", defaultValue: "\(count) 件", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 現地で聴いた — 習熟度の画面
        static var heardA11y: LocalizedStringResource {
            LocalizedStringResource("mastery.heard.a11y", defaultValue: "現地で聴いた", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 聴いた {count} — 現地で聴いた曲の数 — 引数: count (int)
        static func heardCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("mastery.heard_count", defaultValue: "聴いた \(String(count))", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 聴いたのに未設定 {count} — 現地で聴いたのに段階を付けていない曲の数 — 引数: count (int)
        static func heardUnsetCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("mastery.heard_unset_count", defaultValue: "聴いたのに未設定 \(String(count))", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {level} {count} 曲 — level はいちばん上の段の名前 (利用者が決める) — 引数: level (string), count (count)
        static func levelCount(level: String, count: Int) -> LocalizedStringResource {
            LocalizedStringResource("mastery.level_count", defaultValue: "\(level) \(count) 曲", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {axis}名で絞り込み — axis は CDシリーズ・ユニット・年代 — 引数: axis (string)
        static func nameFilter(axis: String) -> LocalizedStringResource {
            LocalizedStringResource("mastery.name_filter", defaultValue: "\(axis)名で絞り込み", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// / {count}曲 — 左に付けた曲数が大きく出る — 引数: count (count)
        static func ofTotal(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("mastery.of_total", defaultValue: "/ \(count)曲", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 進み具合 — 習熟度の画面
        static var progress: LocalizedStringResource {
            LocalizedStringResource("mastery.progress", defaultValue: "進み具合", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// すべて — 進み具合で絞らない
        static var progressAll: LocalizedStringResource {
            LocalizedStringResource("mastery.progress.all", defaultValue: "すべて", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 完了 — 習熟度の画面
        static var progressComplete: LocalizedStringResource {
            LocalizedStringResource("mastery.progress.complete", defaultValue: "完了", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 未設定あり — 習熟度の画面
        static var progressHasUnset: LocalizedStringResource {
            LocalizedStringResource("mastery.progress.has_unset", defaultValue: "未設定あり", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 聴いたのに未設定 — 習熟度の画面
        static var progressHeardUnset: LocalizedStringResource {
            LocalizedStringResource("mastery.progress.heard_unset", defaultValue: "聴いたのに未設定", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 手つかず — 習熟度の画面
        static var progressUntouched: LocalizedStringResource {
            LocalizedStringResource("mastery.progress.untouched", defaultValue: "手つかず", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 段を追加 — 習熟度の画面
        static var scaleAdd: LocalizedStringResource {
            LocalizedStringResource("mastery.scale.add", defaultValue: "段を追加", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この段階にする — 習熟度の画面
        static var scaleApply: LocalizedStringResource {
            LocalizedStringResource("mastery.scale.apply", defaultValue: "この段階にする", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 右の数字はいまその段にある曲数。削除できるのは最上段だけです。 — 習熟度の画面
        static var scaleFooter: LocalizedStringResource {
            LocalizedStringResource("mastery.scale.footer", defaultValue: "右の数字はいまその段にある曲数。削除できるのは最上段だけです。", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 空の段と同じ名前の段は置けません。 — 習熟度の画面
        static var scaleInvalid: LocalizedStringResource {
            LocalizedStringResource("mastery.scale.invalid", defaultValue: "空の段と同じ名前の段は置けません。", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 段の名前 — 習熟度の画面
        static var scaleNamePrompt: LocalizedStringResource {
            LocalizedStringResource("mastery.scale.name_prompt", defaultValue: "段の名前", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 下から順に積み上がる — 習熟度の画面
        static var scaleOrder: LocalizedStringResource {
            LocalizedStringResource("mastery.scale.order", defaultValue: "下から順に積み上がる", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プリセット — 習熟度の画面
        static var scalePreset: LocalizedStringResource {
            LocalizedStringResource("mastery.scale.preset", defaultValue: "プリセット", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// どのラベルも 4 文字以内にしておくと、一覧のスワイプで切れずに出ます。 — 習熟度の画面
        static var scalePresetFooter: LocalizedStringResource {
            LocalizedStringResource("mastery.scale.preset_footer", defaultValue: "どのラベルも 4 文字以内にしておくと、一覧のスワイプで切れずに出ます。", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 最上段を削除 — 習熟度の画面
        static var scaleRemoveTopA11y: LocalizedStringResource {
            LocalizedStringResource("mastery.scale.remove_top.a11y", defaultValue: "最上段を削除", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 元に戻す — 習熟度の画面
        static var scaleRevert: LocalizedStringResource {
            LocalizedStringResource("mastery.scale.revert", defaultValue: "元に戻す", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count} 曲が「{level}」に移ります。記録は消えません。 — 段を減らすときの注意 — 引数: count (count), level (string)
        static func scaleShrinkWarning(count: Int, level: String) -> LocalizedStringResource {
            LocalizedStringResource("mastery.scale.shrink_warning", defaultValue: "\(count) 曲が「\(level)」に移ります。記録は消えません。", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 習熟度の段階 — 習熟度の画面
        static var scaleTitle: LocalizedStringResource {
            LocalizedStringResource("mastery.scale.title", defaultValue: "習熟度の段階", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 最上段 — 段の名前が引けないときの代わり
        static var scaleTop: LocalizedStringResource {
            LocalizedStringResource("mastery.scale.top", defaultValue: "最上段", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 段階を付けた曲 — 習熟度の画面
        static var setSongs: LocalizedStringResource {
            LocalizedStringResource("mastery.set_songs", defaultValue: "段階を付けた曲", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}曲 — 習熟度の画面 — 引数: count (count)
        static func songCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("mastery.song_count", defaultValue: "\(count)曲", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 並び — 習熟度の画面
        static var sort: LocalizedStringResource {
            LocalizedStringResource("mastery.sort", defaultValue: "並び", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名前順 — 習熟度の画面
        static var sortName: LocalizedStringResource {
            LocalizedStringResource("mastery.sort.name", defaultValue: "名前順", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 進み具合が低い順 — 習熟度の画面
        static var sortProgressAsc: LocalizedStringResource {
            LocalizedStringResource("mastery.sort.progress_asc", defaultValue: "進み具合が低い順", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 進み具合が高い順 — 習熟度の画面
        static var sortProgressDesc: LocalizedStringResource {
            LocalizedStringResource("mastery.sort.progress_desc", defaultValue: "進み具合が高い順", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲数順 — 習熟度の画面
        static var sortSongCount: LocalizedStringResource {
            LocalizedStringResource("mastery.sort.song_count", defaultValue: "曲数順", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// あなたの習熟度 — 習熟度の画面
        static var summary: LocalizedStringResource {
            LocalizedStringResource("mastery.summary", defaultValue: "あなたの習熟度", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 習熟度 — 習熟度の画面
        static var title: LocalizedStringResource {
            LocalizedStringResource("mastery.title", defaultValue: "習熟度", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 習熟度のまとめての記録 — 失敗の知らせに入る操作の名前
        static var writeBulk: LocalizedStringResource {
            LocalizedStringResource("mastery.write.bulk", defaultValue: "習熟度のまとめての記録", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 習熟度の段階の保存 — 失敗の知らせに入る操作の名前
        static var writeScale: LocalizedStringResource {
            LocalizedStringResource("mastery.write.scale", defaultValue: "習熟度の段階の保存", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 習熟度の記録 — 失敗の知らせに入る操作の名前
        static var writeSet: LocalizedStringResource {
            LocalizedStringResource("mastery.write.set", defaultValue: "習熟度の記録", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 習熟度の取り消し — 失敗の知らせに入る操作の名前
        static var writeUndo: LocalizedStringResource {
            LocalizedStringResource("mastery.write.undo", defaultValue: "習熟度の取り消し", table: "Mastery", locale: L10n.locale, bundle: L10n.bundle)
        }
    }
}
