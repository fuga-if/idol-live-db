// 生成物: i18n/catalog/tags.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/tags.json の文言 (表 Tags)
    enum Tags {
        /// 「{name}」タグが付きました — タグの画面 — 引数: name (string)
        static func activityAttached(name: String) -> LocalizedStringResource {
            LocalizedStringResource("tags.activity.attached", defaultValue: "「\(name)」タグが付きました", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグを付けると、ここに反映されます。 — タグの画面
        static var activityEmptyAny: LocalizedStringResource {
            LocalizedStringResource("tags.activity.empty.any", defaultValue: "タグを付けると、ここに反映されます。", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドルにタグを付けると、ここに反映されます。 — タグの画面
        static var activityEmptyIdol: LocalizedStringResource {
            LocalizedStringResource("tags.activity.empty.idol", defaultValue: "アイドルにタグを付けると、ここに反映されます。", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲にタグを付けると、ここに反映されます。 — タグの画面
        static var activityEmptySong: LocalizedStringResource {
            LocalizedStringResource("tags.activity.empty.song", defaultValue: "曲にタグを付けると、ここに反映されます。", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まだ動きがありません — タグの画面
        static var activityEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("tags.activity.empty.title", defaultValue: "まだ動きがありません", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドルを読み込み中 — タグの画面
        static var activityLoadingIdol: LocalizedStringResource {
            LocalizedStringResource("tags.activity.loading_idol", defaultValue: "アイドルを読み込み中", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲を読み込み中 — タグの画面
        static var activityLoadingSong: LocalizedStringResource {
            LocalizedStringResource("tags.activity.loading_song", defaultValue: "曲を読み込み中", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 最近つけられたタグ — タグの画面
        static var activityRecent: LocalizedStringResource {
            LocalizedStringResource("tags.activity.recent", defaultValue: "最近つけられたタグ", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 直近{count}件 — タグの画面 — 引数: count (count)
        static func activityRecentCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("tags.activity.recent_count", defaultValue: "直近\(count)件", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}件 — タグの画面 — 引数: count (count)
        static func activityRiseCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("tags.activity.rise_count", defaultValue: "\(count)件", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「{name}」 — タグが急増中の行。name はタグの名前 — 引数: name (string)
        static func activityRiseName(name: String) -> LocalizedStringResource {
            LocalizedStringResource("tags.activity.rise_name", defaultValue: "「\(name)」", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグが急増中 — タグの画面
        static var activityRising: LocalizedStringResource {
            LocalizedStringResource("tags.activity.rising", defaultValue: "タグが急増中", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドル — 切り替え (曲 / アイドル)
        static var activityTabIdol: LocalizedStringResource {
            LocalizedStringResource("tags.activity.tab_idol", defaultValue: "アイドル", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲 — 切り替え (曲 / アイドル)
        static var activityTabSong: LocalizedStringResource {
            LocalizedStringResource("tags.activity.tab_song", defaultValue: "曲", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 累計{count} — タグの画面 — 引数: count (count)
        static func activityTotalCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("tags.activity.total_count", defaultValue: "累計\(count)", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 伸びてるタグ — タグの画面
        static var activityTrending: LocalizedStringResource {
            LocalizedStringResource("tags.activity.trending", defaultValue: "伸びてるタグ", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 外せなかったものがあります — タグの画面
        static var attachDetachFailed: LocalizedStringResource {
            LocalizedStringResource("tags.attach.detach_failed", defaultValue: "外せなかったものがあります", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグを付けられませんでした — タグの画面
        static var attachFailed: LocalizedStringResource {
            LocalizedStringResource("tags.attach.failed", defaultValue: "タグを付けられませんでした", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグを付ける — タグを付ける相手を選ぶ画面の題
        static var attachTitle: LocalizedStringResource {
            LocalizedStringResource("tags.attach.title", defaultValue: "タグを付ける", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 元に戻す — タグの画面
        static var attachUndo: LocalizedStringResource {
            LocalizedStringResource("tags.attach.undo", defaultValue: "元に戻す", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タップで追加 — タグの札の読み上げ
        static var chipAddHint: LocalizedStringResource {
            LocalizedStringResource("tags.chip.add_hint", defaultValue: "タップで追加", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 追加済み — タグの札の読み上げ
        static var chipAdded: LocalizedStringResource {
            LocalizedStringResource("tags.chip.added", defaultValue: "追加済み", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 選択中 — タグの札の読み上げ
        static var chipSelected: LocalizedStringResource {
            LocalizedStringResource("tags.chip.selected", defaultValue: "選択中", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 作成に失敗しました — タグの画面
        static var createFailed: LocalizedStringResource {
            LocalizedStringResource("tags.create.failed", defaultValue: "作成に失敗しました", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 作成に失敗しました: {reason} — reason は OS のエラー文 — 引数: reason (string)
        static func createFailedReason(reason: String) -> LocalizedStringResource {
            LocalizedStringResource("tags.create.failed_reason", defaultValue: "作成に失敗しました: \(reason)", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 1日10件まで作成できます。明日試してください — タグの画面
        static var createLimit: LocalizedStringResource {
            LocalizedStringResource("tags.create.limit", defaultValue: "1日10件まで作成できます。明日試してください", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 新規タグ作成 — タグの画面
        static var createTitle: LocalizedStringResource {
            LocalizedStringResource("tags.create.title", defaultValue: "新規タグ作成", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドルに付ける — このタグをアイドルに付けるボタンの読み上げ
        static var detailAttachIdol: LocalizedStringResource {
            LocalizedStringResource("tags.detail.attach_idol", defaultValue: "アイドルに付ける", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲に付ける — このタグを曲に付けるボタンの読み上げ
        static var detailAttachSong: LocalizedStringResource {
            LocalizedStringResource("tags.detail.attach_song", defaultValue: "曲に付ける", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ユニットに付ける — このタグをユニットに付けるボタンの読み上げ
        static var detailAttachUnit: LocalizedStringResource {
            LocalizedStringResource("tags.detail.attach_unit", defaultValue: "ユニットに付ける", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグの説明を編集 — タグの画面
        static var detailEdit: LocalizedStringResource {
            LocalizedStringResource("tags.detail.edit", defaultValue: "タグの説明を編集", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まだこのタグが付いたアイドルはいません — タグの画面
        static var detailEmptyIdols: LocalizedStringResource {
            LocalizedStringResource("tags.detail.empty_idols", defaultValue: "まだこのタグが付いたアイドルはいません", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まだこのタグが付いた曲はありません — タグの画面
        static var detailEmptySongs: LocalizedStringResource {
            LocalizedStringResource("tags.detail.empty_songs", defaultValue: "まだこのタグが付いた曲はありません", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まだこのタグが付いたユニットはいません — タグの画面
        static var detailEmptyUnits: LocalizedStringResource {
            LocalizedStringResource("tags.detail.empty_units", defaultValue: "まだこのタグが付いたユニットはいません", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドルを探して付ける — タグの画面
        static var detailFindIdol: LocalizedStringResource {
            LocalizedStringResource("tags.detail.find_idol", defaultValue: "アイドルを探して付ける", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲を探して付ける — タグの画面
        static var detailFindSong: LocalizedStringResource {
            LocalizedStringResource("tags.detail.find_song", defaultValue: "曲を探して付ける", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ユニットを探して付ける — タグの画面
        static var detailFindUnit: LocalizedStringResource {
            LocalizedStringResource("tags.detail.find_unit", defaultValue: "ユニットを探して付ける", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグの説明の編集履歴 — タグの画面
        static var detailHistory: LocalizedStringResource {
            LocalizedStringResource("tags.detail.history", defaultValue: "タグの説明の編集履歴", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「{tag}」なアイドルランキング（{count}人） — タグの画面 — 引数: tag (string), count (count)
        static func detailRankingIdols(tag: String, count: Int) -> LocalizedStringResource {
            LocalizedStringResource("tags.detail.ranking_idols", defaultValue: "「\(tag)」なアイドルランキング（\(count)人）", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「{tag}」な曲ランキング（{n}曲） — タグの画面 — 引数: tag (string), n (int)
        static func detailRankingSongs(tag: String, n: Int) -> LocalizedStringResource {
            LocalizedStringResource("tags.detail.ranking_songs", defaultValue: "「\(tag)」な曲ランキング（\(String(n))曲）", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「{tag}」なユニットランキング（{count}組） — タグの画面 — 引数: tag (string), count (count)
        static func detailRankingUnits(tag: String, count: Int) -> LocalizedStringResource {
            LocalizedStringResource("tags.detail.ranking_units", defaultValue: "「\(tag)」なユニットランキング（\(count)組）", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 不適切なタグを通報 — タグの画面
        static var detailReport: LocalizedStringResource {
            LocalizedStringResource("tags.detail.report", defaultValue: "不適切なタグを通報", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 付いたアイドル {n} — タグ詳細の切り替え (記事 / 付いたアイドル) — 引数: n (int)
        static func detailTabIdols(n: Int) -> LocalizedStringResource {
            LocalizedStringResource("tags.detail.tab_idols", defaultValue: "付いたアイドル \(String(n))", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 付いた曲 {n} — タグ詳細の切り替え (記事 / 付いた曲) — 引数: n (int)
        static func detailTabSongs(n: Int) -> LocalizedStringResource {
            LocalizedStringResource("tags.detail.tab_songs", defaultValue: "付いた曲 \(String(n))", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 付いたユニット {n} — タグ詳細の切り替え (記事 / 付いたユニット) — 引数: n (int)
        static func detailTabUnits(n: Int) -> LocalizedStringResource {
            LocalizedStringResource("tags.detail.tab_units", defaultValue: "付いたユニット \(String(n))", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 保存に失敗しました — タグの画面
        static var editFailed: LocalizedStringResource {
            LocalizedStringResource("tags.edit.failed", defaultValue: "保存に失敗しました", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「{name}」を編集 — タグの画面 — 引数: name (string)
        static func editTitle(name: String) -> LocalizedStringResource {
            LocalizedStringResource("tags.edit.title", defaultValue: "「\(name)」を編集", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグがありません — タグの画面
        static var filterEmpty: LocalizedStringResource {
            LocalizedStringResource("tags.filter.empty", defaultValue: "タグがありません", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 人気タグランキング — タグの画面
        static var filterPopular: LocalizedStringResource {
            LocalizedStringResource("tags.filter.popular", defaultValue: "人気タグランキング", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 検索結果 — タグの画面
        static var filterResults: LocalizedStringResource {
            LocalizedStringResource("tags.filter.results", defaultValue: "検索結果", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグ名で検索 — タグの画面
        static var filterSearch: LocalizedStringResource {
            LocalizedStringResource("tags.filter.search", defaultValue: "タグ名で検索", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 選択中 ({count}) — すべてを含む曲に絞り込み — タグの画面 — 引数: count (count)
        static func filterSelected(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("tags.filter.selected", defaultValue: "選択中 (\(count)) — すべてを含む曲に絞り込み", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {n}曲 — そのタグが付いた曲の数 — 引数: n (int)
        static func filterUses(n: Int) -> LocalizedStringResource {
            LocalizedStringResource("tags.filter.uses", defaultValue: "\(String(n))曲", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// カテゴリ（任意） — タグの画面
        static var formCategory: LocalizedStringResource {
            LocalizedStringResource("tags.form.category", defaultValue: "カテゴリ（任意）", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 色（任意） — タグの画面
        static var formColor: LocalizedStringResource {
            LocalizedStringResource("tags.form.color", defaultValue: "色（任意）", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 説明文（任意） — タグの画面
        static var formDescription: LocalizedStringResource {
            LocalizedStringResource("tags.form.description", defaultValue: "説明文（任意）", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// どんな時に使うタグか（任意） — タグの画面
        static var formDescriptionPrompt: LocalizedStringResource {
            LocalizedStringResource("tags.form.description_prompt", defaultValue: "どんな時に使うタグか（任意）", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// どんな時に使うタグか — タグの画面
        static var formDescriptionPromptEdit: LocalizedStringResource {
            LocalizedStringResource("tags.form.description_prompt_edit", defaultValue: "どんな時に使うタグか", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグ名 — タグの画面
        static var formName: LocalizedStringResource {
            LocalizedStringResource("tags.form.name", defaultValue: "タグ名", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 例: エモい — タグの画面
        static var formNamePrompt: LocalizedStringResource {
            LocalizedStringResource("tags.form.name_prompt", defaultValue: "例: エモい", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 説明を編集 — 履歴の 1 行の題
        static var historyEdited: LocalizedStringResource {
            LocalizedStringResource("tags.history.edited", defaultValue: "説明を編集", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 編集履歴はありません — タグの画面
        static var historyEmpty: LocalizedStringResource {
            LocalizedStringResource("tags.history.empty", defaultValue: "編集履歴はありません", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// （説明なし） — タグの画面
        static var historyNoDescription: LocalizedStringResource {
            LocalizedStringResource("tags.history.no_description", defaultValue: "（説明なし）", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 編集履歴 — タグの画面
        static var historyTitle: LocalizedStringResource {
            LocalizedStringResource("tags.history.title", defaultValue: "編集履歴", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全て — タグのカテゴリの絞り込み
        static var listCategoryAll: LocalizedStringResource {
            LocalizedStringResource("tags.list.category_all", defaultValue: "全て", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// フリー — タグのカテゴリ
        static var listCategoryFree: LocalizedStringResource {
            LocalizedStringResource("tags.list.category_free", defaultValue: "フリー", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ムード — タグのカテゴリ
        static var listCategoryMood: LocalizedStringResource {
            LocalizedStringResource("tags.list.category_mood", defaultValue: "ムード", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// シーン — タグのカテゴリ (どんな場面で聴くか)
        static var listCategoryScene: LocalizedStringResource {
            LocalizedStringResource("tags.list.category_scene", defaultValue: "シーン", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 特別 — タグのカテゴリ
        static var listCategorySpecial: LocalizedStringResource {
            LocalizedStringResource("tags.list.category_special", defaultValue: "特別", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグを作成 — タグの画面
        static var listCreate: LocalizedStringResource {
            LocalizedStringResource("tags.list.create", defaultValue: "タグを作成", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグはまだありません — タグの画面
        static var listEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("tags.list.empty.title", defaultValue: "タグはまだありません", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// カテゴリ別 — 見せ方の切り替え
        static var listLayoutCategory: LocalizedStringResource {
            LocalizedStringResource("tags.list.layout_category", defaultValue: "カテゴリ別", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 一覧 — 見せ方の切り替え
        static var listLayoutFlat: LocalizedStringResource {
            LocalizedStringResource("tags.list.layout_flat", defaultValue: "一覧", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグ名で絞り込み — タグの画面
        static var listNameFilter: LocalizedStringResource {
            LocalizedStringResource("tags.list.name_filter", defaultValue: "タグ名で絞り込み", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「{query}」に一致するタグがありません — タグの画面 — 引数: query (string)
        static func listNoMatchMessage(query: String) -> LocalizedStringResource {
            LocalizedStringResource("tags.list.no_match.message", defaultValue: "「\(query)」に一致するタグがありません", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 絞り込み結果がありません — タグの画面
        static var listNoMatchTitle: LocalizedStringResource {
            LocalizedStringResource("tags.list.no_match.title", defaultValue: "絞り込み結果がありません", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグ: {name} — タグの画面 — 引数: name (string)
        static func listRowA11y(name: String) -> LocalizedStringResource {
            LocalizedStringResource("tags.list.row.a11y", defaultValue: "タグ: \(name)", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 並び順 — タグの画面
        static var listSort: LocalizedStringResource {
            LocalizedStringResource("tags.list.sort", defaultValue: "並び順", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名前 — 並び順
        static var listSortName: LocalizedStringResource {
            LocalizedStringResource("tags.list.sort_name", defaultValue: "名前", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 人気 — 並び順
        static var listSortPopular: LocalizedStringResource {
            LocalizedStringResource("tags.list.sort_popular", defaultValue: "人気", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 新着 — 並び順
        static var listSortRecent: LocalizedStringResource {
            LocalizedStringResource("tags.list.sort_recent", defaultValue: "新着", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグ — タグの画面
        static var listTitle: LocalizedStringResource {
            LocalizedStringResource("tags.list.title", defaultValue: "タグ", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}曲 — そのタグが付いた曲の数 — 引数: count (count)
        static func listUses(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("tags.list.uses", defaultValue: "\(count)曲", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 候補 — 検索に合ったタグ
        static var pickerCandidates: LocalizedStringResource {
            LocalizedStringResource("tags.picker.candidates", defaultValue: "候補", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 色やカテゴリを付けて新規作成 — タグの画面
        static var pickerCreateFull: LocalizedStringResource {
            LocalizedStringResource("tags.picker.create_full", defaultValue: "色やカテゴリを付けて新規作成", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「{name}」を作成 — 検索した言葉で新しいタグを作る — 引数: name (string)
        static func pickerCreateNamed(name: String) -> LocalizedStringResource {
            LocalizedStringResource("tags.picker.create_named", defaultValue: "「\(name)」を作成", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグの追加に失敗しました — タグの画面
        static var pickerFailed: LocalizedStringResource {
            LocalizedStringResource("tags.picker.failed", defaultValue: "タグの追加に失敗しました", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグが見つかりません — タグの画面
        static var pickerNoResults: LocalizedStringResource {
            LocalizedStringResource("tags.picker.no_results", defaultValue: "タグが見つかりません", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// よく使われるタグ — タグの画面
        static var pickerPopular: LocalizedStringResource {
            LocalizedStringResource("tags.picker.popular", defaultValue: "よく使われるタグ", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグを検索 / 新規作成 — タグの画面
        static var pickerSearch: LocalizedStringResource {
            LocalizedStringResource("tags.picker.search", defaultValue: "タグを検索 / 新規作成", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この曲 — 曲名が引けないときの代わり
        static var pickerThisSong: LocalizedStringResource {
            LocalizedStringResource("tags.picker.this_song", defaultValue: "この曲", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグを追加 — タグの画面
        static var pickerTitle: LocalizedStringResource {
            LocalizedStringResource("tags.picker.title", defaultValue: "タグを追加", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 通報する — タグの画面
        static var reportAction: LocalizedStringResource {
            LocalizedStringResource("tags.report.action", defaultValue: "通報する", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ご報告ありがとうございます。内容を確認します。 — タグの画面
        static var reportDoneMessage: LocalizedStringResource {
            LocalizedStringResource("tags.report.done.message", defaultValue: "ご報告ありがとうございます。内容を確認します。", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 通報しました — タグの画面
        static var reportDoneTitle: LocalizedStringResource {
            LocalizedStringResource("tags.report.done.title", defaultValue: "通報しました", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 本日通報上限です。明日また試してください。 — タグの画面
        static var reportErrorLimit: LocalizedStringResource {
            LocalizedStringResource("tags.report.error.limit", defaultValue: "本日通報上限です。明日また試してください。", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 通報エラー — タグの画面
        static var reportErrorTitle: LocalizedStringResource {
            LocalizedStringResource("tags.report.error.title", defaultValue: "通報エラー", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 通報できませんでした。もう一度お試しください。 — タグの画面
        static var reportErrorUnknown: LocalizedStringResource {
            LocalizedStringResource("tags.report.error.unknown", defaultValue: "通報できませんでした。もう一度お試しください。", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 不適切なコンテンツとして通報します — タグの画面
        static var reportMessage: LocalizedStringResource {
            LocalizedStringResource("tags.report.message", defaultValue: "不適切なコンテンツとして通報します", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグを通報 — タグの画面
        static var reportTitle: LocalizedStringResource {
            LocalizedStringResource("tags.report.title", defaultValue: "タグを通報", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 票 — 票数の数字のすぐ後ろに付く単位
        static var unitVotes: LocalizedStringResource {
            LocalizedStringResource("tags.unit.votes", defaultValue: "票", table: "Tags", locale: L10n.locale, bundle: L10n.bundle)
        }
    }
}
