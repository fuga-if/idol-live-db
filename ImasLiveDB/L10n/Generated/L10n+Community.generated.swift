// 生成物: i18n/catalog/community.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/community.json の文言 (表 Community)
    enum Community {
        /// 誰かがデータを編集すると、ここに新着順で表示されます。 — みんなの編集・データを選ぶ画面
        static var editsEmptyAll: LocalizedStringResource {
            LocalizedStringResource("community.edits.empty.all", defaultValue: "誰かがデータを編集すると、ここに新着順で表示されます。", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブ・楽曲・セトリを編集すると、ここに履歴が残ります。 — みんなの編集・データを選ぶ画面
        static var editsEmptyMine: LocalizedStringResource {
            LocalizedStringResource("community.edits.empty.mine", defaultValue: "ライブ・楽曲・セトリを編集すると、ここに履歴が残ります。", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まだ編集がありません — みんなの編集・データを選ぶ画面
        static var editsEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("community.edits.empty.title", defaultValue: "まだ編集がありません", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Good を付ける — 読み上げ
        static var editsGoodAdd: LocalizedStringResource {
            LocalizedStringResource("community.edits.good_add", defaultValue: "Good を付ける", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Good を取り消す — 読み上げ
        static var editsGoodRemove: LocalizedStringResource {
            LocalizedStringResource("community.edits.good_remove", defaultValue: "Good を取り消す", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 変更履歴 — みんなの編集・データを選ぶ画面
        static var editsHistory: LocalizedStringResource {
            LocalizedStringResource("community.edits.history", defaultValue: "変更履歴", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 読み込みに失敗しました: {reason} — reason は OS のエラー文 — 引数: reason (string)
        static func editsLoadFailed(reason: String) -> LocalizedStringResource {
            LocalizedStringResource("community.edits.load_failed", defaultValue: "読み込みに失敗しました: \(reason)", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 読み込み中... — みんなの編集・データを選ぶ画面
        static var editsLoading: LocalizedStringResource {
            LocalizedStringResource("community.edits.loading", defaultValue: "読み込み中...", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 最近の編集 — 画面の題
        static var editsTitle: LocalizedStringResource {
            LocalizedStringResource("community.edits.title", defaultValue: "最近の編集", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 自分の編集 — 画面の題
        static var editsTitleMine: LocalizedStringResource {
            LocalizedStringResource("community.edits.title_mine", defaultValue: "自分の編集", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 操作が多すぎます。しばらく待ってからお試しください。 — みんなの編集・データを選ぶ画面
        static var editsTooMany: LocalizedStringResource {
            LocalizedStringResource("community.edits.too_many", defaultValue: "操作が多すぎます。しばらく待ってからお試しください。", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// あなたの編集 — 自分が編集した記録の札
        static var editsYours: LocalizedStringResource {
            LocalizedStringResource("community.edits.yours", defaultValue: "あなたの編集", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 不明なエラーが発生しました — みんなの編集・データを選ぶ画面
        static var errorUnknown: LocalizedStringResource {
            LocalizedStringResource("community.error.unknown", defaultValue: "不明なエラーが発生しました", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 追加 — 編集の内容の札
        static var opCreate: LocalizedStringResource {
            LocalizedStringResource("community.op.create", defaultValue: "追加", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 削除 — 編集の内容の札
        static var opDelete: LocalizedStringResource {
            LocalizedStringResource("community.op.delete", defaultValue: "削除", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 差戻し — 編集の内容の札
        static var opRevert: LocalizedStringResource {
            LocalizedStringResource("community.op.revert", defaultValue: "差戻し", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セトリ更新 — 編集の内容の札
        static var opSnapshot: LocalizedStringResource {
            LocalizedStringResource("community.op.snapshot", defaultValue: "セトリ更新", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 更新 — 編集の内容の札
        static var opUpdate: LocalizedStringResource {
            LocalizedStringResource("community.op.update", defaultValue: "更新", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 色: {name} — みんなの編集・データを選ぶ画面 — 引数: name (string)
        static func penlightColorA11y(name: String) -> LocalizedStringResource {
            LocalizedStringResource("community.penlight.color.a11y", defaultValue: "色: \(name)", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ペンライトの色を選んで投票してください。複数選択できます。 — みんなの編集・データを選ぶ画面
        static var penlightIntro: LocalizedStringResource {
            LocalizedStringResource("community.penlight.intro", defaultValue: "ペンライトの色を選んで投票してください。複数選択できます。", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 通信状況を確認して再度お試しください — みんなの編集・データを選ぶ画面
        static var penlightLoadErrorMessage: LocalizedStringResource {
            LocalizedStringResource("community.penlight.load_error.message", defaultValue: "通信状況を確認して再度お試しください", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// カラーを取得できません — みんなの編集・データを選ぶ画面
        static var penlightLoadErrorTitle: LocalizedStringResource {
            LocalizedStringResource("community.penlight.load_error.title", defaultValue: "カラーを取得できません", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// カラーを取得できませんでした — みんなの編集・データを選ぶ画面
        static var penlightLoadFailed: LocalizedStringResource {
            LocalizedStringResource("community.penlight.load_failed", defaultValue: "カラーを取得できませんでした", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 読み込み中… — みんなの編集・データを選ぶ画面
        static var penlightLoading: LocalizedStringResource {
            LocalizedStringResource("community.penlight.loading", defaultValue: "読み込み中…", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// カラーを選択 — みんなの編集・データを選ぶ画面
        static var penlightPick: LocalizedStringResource {
            LocalizedStringResource("community.penlight.pick", defaultValue: "カラーを選択", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 選択中のセット — みんなの編集・データを選ぶ画面
        static var penlightSelected: LocalizedStringResource {
            LocalizedStringResource("community.penlight.selected", defaultValue: "選択中のセット", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ペンライトカラーを投票 — みんなの編集・データを選ぶ画面
        static var penlightTitle: LocalizedStringResource {
            LocalizedStringResource("community.penlight.title", defaultValue: "ペンライトカラーを投票", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 投票できませんでした — みんなの編集・データを選ぶ画面
        static var penlightVoteFailed: LocalizedStringResource {
            LocalizedStringResource("community.penlight.vote_failed", defaultValue: "投票できませんでした", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 追加 — 選んだ曲を足すボタンの読み上げ
        static var pickerAdd: LocalizedStringResource {
            LocalizedStringResource("community.picker.add", defaultValue: "追加", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 追加 ({count}件) — 選んだ曲を足すボタンの読み上げ — 引数: count (count)
        static func pickerAddCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("community.picker.add_count", defaultValue: "追加 (\(count)件)", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全て — 曲タイプを絞らない
        static var pickerAll: LocalizedStringResource {
            LocalizedStringResource("community.picker.all", defaultValue: "全て", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 出演者のオリ曲のみ — みんなの編集・データを選ぶ画面
        static var pickerCastOriginal: LocalizedStringResource {
            LocalizedStringResource("community.picker.cast_original", defaultValue: "出演者のオリ曲のみ", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 作詞 / 作曲 / 編曲者 — みんなの編集・データを選ぶ画面
        static var pickerCredits: LocalizedStringResource {
            LocalizedStringResource("community.picker.credits", defaultValue: "作詞 / 作曲 / 編曲者", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 完了 — みんなの編集・データを選ぶ画面
        static var pickerDone: LocalizedStringResource {
            LocalizedStringResource("community.picker.done", defaultValue: "完了", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// イベント名で検索 — みんなの編集・データを選ぶ画面
        static var pickerEventPrompt: LocalizedStringResource {
            LocalizedStringResource("community.picker.event_prompt", defaultValue: "イベント名で検索", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// イベントを選択 — みんなの編集・データを選ぶ画面
        static var pickerEventTitle: LocalizedStringResource {
            LocalizedStringResource("community.picker.event_title", defaultValue: "イベントを選択", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// フィルター — ボタンの読み上げ
        static var pickerFilter: LocalizedStringResource {
            LocalizedStringResource("community.picker.filter", defaultValue: "フィルター", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// フィルター / 並び順 — 画面の題
        static var pickerFilterTitle: LocalizedStringResource {
            LocalizedStringResource("community.picker.filter_title", defaultValue: "フィルター / 並び順", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブ履歴のみの曲を隠す — みんなの編集・データを選ぶ画面
        static var pickerHideLiveOnly: LocalizedStringResource {
            LocalizedStringResource("community.picker.hide_live_only", defaultValue: "ライブ履歴のみの曲を隠す", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドル — 絞り込みの見出し・選ぶ画面の題
        static var pickerIdol: LocalizedStringResource {
            LocalizedStringResource("community.picker.idol", defaultValue: "アイドル", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「ライブ履歴のみ」は、セトリ追加で生まれただけでカタログ情報が無い曲 (カバー・歌枠等) を隠します。 — みんなの編集・データを選ぶ画面
        static var pickerLiveOnlyFooter: LocalizedStringResource {
            LocalizedStringResource("community.picker.live_only_footer", defaultValue: "「ライブ履歴のみ」は、セトリ追加で生まれただけでカタログ情報が無い曲 (カバー・歌枠等) を隠します。", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「{query}」に一致するイベントがありません — みんなの編集・データを選ぶ画面 — 引数: query (string)
        static func pickerNoEvent(query: String) -> LocalizedStringResource {
            LocalizedStringResource("community.picker.no_event", defaultValue: "「\(query)」に一致するイベントがありません", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 見つかりません — みんなの編集・データを選ぶ画面
        static var pickerNoResults: LocalizedStringResource {
            LocalizedStringResource("community.picker.no_results", defaultValue: "見つかりません", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「{query}」に一致する公演がありません — みんなの編集・データを選ぶ画面 — 引数: query (string)
        static func pickerNoShow(query: String) -> LocalizedStringResource {
            LocalizedStringResource("community.picker.no_show", defaultValue: "「\(query)」に一致する公演がありません", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「{query}」に一致する楽曲がありません — みんなの編集・データを選ぶ画面 — 引数: query (string)
        static func pickerNoSong(query: String) -> LocalizedStringResource {
            LocalizedStringResource("community.picker.no_song", defaultValue: "「\(query)」に一致する楽曲がありません", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 右上のフィルターか曲名で絞り込めます — みんなの編集・データを選ぶ画面
        static var pickerNoSongHint: LocalizedStringResource {
            LocalizedStringResource("community.picker.no_song_hint", defaultValue: "右上のフィルターか曲名で絞り込めます", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 選択なし — みんなの編集・データを選ぶ画面
        static var pickerNone: LocalizedStringResource {
            LocalizedStringResource("community.picker.none", defaultValue: "選択なし", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// リミックスを含める — みんなの編集・データを選ぶ画面
        static var pickerRemixes: LocalizedStringResource {
            LocalizedStringResource("community.picker.remixes", defaultValue: "リミックスを含める", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// リセット — みんなの編集・データを選ぶ画面
        static var pickerReset: LocalizedStringResource {
            LocalizedStringResource("community.picker.reset", defaultValue: "リセット", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {n}曲 — 検索で見つかった曲の数 — 引数: n (int)
        static func pickerResults(n: Int) -> LocalizedStringResource {
            LocalizedStringResource("community.picker.results", defaultValue: "\(String(n))曲", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {n}曲 ・ {selected}曲選択中 — みんなの編集・データを選ぶ画面 — 引数: n (int), selected (int)
        static func pickerResultsSelected(n: Int, selected: Int) -> LocalizedStringResource {
            LocalizedStringResource("community.picker.results_selected", defaultValue: "\(String(n))曲 ・ \(String(selected))曲選択中", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// イベントを検索 — みんなの編集・データを選ぶ画面
        static var pickerSearchEvent: LocalizedStringResource {
            LocalizedStringResource("community.picker.search_event", defaultValue: "イベントを検索", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// イベント名を入力して検索してください — みんなの編集・データを選ぶ画面
        static var pickerSearchEventHint: LocalizedStringResource {
            LocalizedStringResource("community.picker.search_event_hint", defaultValue: "イベント名を入力して検索してください", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演を検索 — みんなの編集・データを選ぶ画面
        static var pickerSearchShow: LocalizedStringResource {
            LocalizedStringResource("community.picker.search_show", defaultValue: "公演を検索", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演名またはイベント名を入力して検索してください — みんなの編集・データを選ぶ画面
        static var pickerSearchShowHint: LocalizedStringResource {
            LocalizedStringResource("community.picker.search_show_hint", defaultValue: "公演名またはイベント名を入力して検索してください", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演名・イベント名で検索 — みんなの編集・データを選ぶ画面
        static var pickerShowPrompt: LocalizedStringResource {
            LocalizedStringResource("community.picker.show_prompt", defaultValue: "公演名・イベント名で検索", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演を選択 — みんなの編集・データを選ぶ画面
        static var pickerShowTitle: LocalizedStringResource {
            LocalizedStringResource("community.picker.show_title", defaultValue: "公演を選択", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲名で検索 — みんなの編集・データを選ぶ画面
        static var pickerSongPrompt: LocalizedStringResource {
            LocalizedStringResource("community.picker.song_prompt", defaultValue: "曲名で検索", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグ絞り込みの取得に失敗しました。電波状況をご確認ください。 — みんなの編集・データを選ぶ画面
        static var pickerTagFailed: LocalizedStringResource {
            LocalizedStringResource("community.picker.tag_failed", defaultValue: "タグ絞り込みの取得に失敗しました。電波状況をご確認ください。", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグ絞り込みの取得に失敗しました (表示中の結果には未反映です) — みんなの編集・データを選ぶ画面
        static var pickerTagFailedPartial: LocalizedStringResource {
            LocalizedStringResource("community.picker.tag_failed_partial", defaultValue: "タグ絞り込みの取得に失敗しました (表示中の結果には未反映です)", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 複数選択時は全てのタグを含む曲だけに絞り込みます。 — みんなの編集・データを選ぶ画面
        static var pickerTagsFooter: LocalizedStringResource {
            LocalizedStringResource("community.picker.tags_footer", defaultValue: "複数選択時は全てのタグを含む曲だけに絞り込みます。", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブ・イベント — 編集したデータの種類
        static var recordEvent: LocalizedStringResource {
            LocalizedStringResource("community.record.event", defaultValue: "ライブ・イベント", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドル — 編集したデータの種類
        static var recordIdol: LocalizedStringResource {
            LocalizedStringResource("community.record.idol", defaultValue: "アイドル", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セットリスト — 編集したデータの種類
        static var recordSetlist: LocalizedStringResource {
            LocalizedStringResource("community.record.setlist", defaultValue: "セットリスト", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セトリ出演者 — 編集したデータの種類
        static var recordSetlistPerformer: LocalizedStringResource {
            LocalizedStringResource("community.record.setlist_performer", defaultValue: "セトリ出演者", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演 — 編集したデータの種類
        static var recordShow: LocalizedStringResource {
            LocalizedStringResource("community.record.show", defaultValue: "公演", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 出演キャスト — 編集したデータの種類
        static var recordShowCast: LocalizedStringResource {
            LocalizedStringResource("community.record.show_cast", defaultValue: "出演キャスト", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 楽曲 — 編集したデータの種類
        static var recordSong: LocalizedStringResource {
            LocalizedStringResource("community.record.song", defaultValue: "楽曲", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 楽曲アーティスト — 編集したデータの種類
        static var recordSongArtist: LocalizedStringResource {
            LocalizedStringResource("community.record.song_artist", defaultValue: "楽曲アーティスト", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コーレス (終了) — 編集したデータの種類。もう受け付けていない
        static var recordSongCall: LocalizedStringResource {
            LocalizedStringResource("community.record.song_call", defaultValue: "コーレス (終了)", table: "Community", locale: L10n.locale, bundle: L10n.bundle)
        }
    }
}
