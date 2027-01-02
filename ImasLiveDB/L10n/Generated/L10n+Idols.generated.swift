// 生成物: i18n/catalog/idols.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/idols.json の文言 (表 Idols)
    enum Idols {
        /// 両方 — アイドルの画面
        static var callsBoth: LocalizedStringResource {
            LocalizedStringResource("idols.calls.both", defaultValue: "両方", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 呼び方をコピー — アイドルの画面
        static var callsCopy: LocalizedStringResource {
            LocalizedStringResource("idols.calls.copy", defaultValue: "呼び方をコピー", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 呼び方はニコニコ大百科の呼称表・im@sparql (MIT License) などから。場面や時期で変わる呼び方は「／」で並べています。 — アイドルの画面
        static var callsCredit: LocalizedStringResource {
            LocalizedStringResource("idols.calls.credit", defaultValue: "呼び方はニコニコ大百科の呼称表・im@sparql (MIT License) などから。場面や時期で変わる呼び方は「／」で並べています。", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この向きの呼び方はまだ登録されていません。 — アイドルの画面
        static var callsEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("idols.calls.empty.message", defaultValue: "この向きの呼び方はまだ登録されていません。", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 呼び方がありません — アイドルの画面
        static var callsEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("idols.calls.empty.title", defaultValue: "呼び方がありません", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name}を呼ぶ — 向きの切り替え。相手がその人を呼ぶ — 引数: name (string)
        static func callsIncoming(name: String) -> LocalizedStringResource {
            LocalizedStringResource("idols.calls.incoming", defaultValue: "\(name)を呼ぶ", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 相手 → {name} — 列の題 — 引数: name (string)
        static func callsIncomingHeader(name: String) -> LocalizedStringResource {
            LocalizedStringResource("idols.calls.incoming_header", defaultValue: "相手 → \(name)", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name}を見る — アイドルの画面 — 引数: name (string)
        static func callsOpen(name: String) -> LocalizedStringResource {
            LocalizedStringResource("idols.calls.open", defaultValue: "\(name)を見る", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name}が呼ぶ — 向きの切り替え。その人が相手を呼ぶ — 引数: name (string)
        static func callsOutgoing(name: String) -> LocalizedStringResource {
            LocalizedStringResource("idols.calls.outgoing", defaultValue: "\(name)が呼ぶ", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name} → 相手 — 列の題 — 引数: name (string)
        static func callsOutgoingHeader(name: String) -> LocalizedStringResource {
            LocalizedStringResource("idols.calls.outgoing_header", defaultValue: "\(name) → 相手", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name}の呼び方 — アイドルの画面 — 引数: name (string)
        static func callsScreenTitle(name: String) -> LocalizedStringResource {
            LocalizedStringResource("idols.calls.screen_title", defaultValue: "\(name)の呼び方", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名前・読み・呼び方を変えてみてください。 — アイドルの画面
        static var callsSearchEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("idols.calls.search_empty.message", defaultValue: "名前・読み・呼び方を変えてみてください。", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 見つかりません — アイドルの画面
        static var callsSearchEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("idols.calls.search_empty.title", defaultValue: "見つかりません", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名前・呼び方で探す — アイドルの画面
        static var callsSearchPrompt: LocalizedStringResource {
            LocalizedStringResource("idols.calls.search_prompt", defaultValue: "名前・呼び方で探す", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全員 — 呼び方の一覧を開くボタン
        static var callsSeeAll: LocalizedStringResource {
            LocalizedStringResource("idols.calls.see_all", defaultValue: "全員", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 呼び方 — アイドルの画面
        static var callsTitle: LocalizedStringResource {
            LocalizedStringResource("idols.calls.title", defaultValue: "呼び方", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 回収済 — 現地で聴いた曲の札
        static var collected: LocalizedStringResource {
            LocalizedStringResource("idols.collected", defaultValue: "回収済", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// CV名をコピー — アイドルの画面
        static var copyCv: LocalizedStringResource {
            LocalizedStringResource("idols.copy.cv", defaultValue: "CV名をコピー", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// よみをコピー — アイドルの画面
        static var copyKana: LocalizedStringResource {
            LocalizedStringResource("idols.copy.kana", defaultValue: "よみをコピー", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドル名をコピー — アイドルの画面
        static var copyName: LocalizedStringResource {
            LocalizedStringResource("idols.copy.name", defaultValue: "アイドル名をコピー", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 別名 (カンマ区切り) — アイドルの画面
        static var editAliases: LocalizedStringResource {
            LocalizedStringResource("idols.edit.aliases", defaultValue: "別名 (カンマ区切り)", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 属性 (cute/cool/passion 等) — アイドルの画面
        static var editAttribute: LocalizedStringResource {
            LocalizedStringResource("idols.edit.attribute", defaultValue: "属性 (cute/cool/passion 等)", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 出身地 — アイドルの画面
        static var editBirthPlace: LocalizedStringResource {
            LocalizedStringResource("idols.edit.birth_place", defaultValue: "出身地", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 誕生日 (MM-DD) — アイドルの画面
        static var editBirthday: LocalizedStringResource {
            LocalizedStringResource("idols.edit.birthday", defaultValue: "誕生日 (MM-DD)", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 血液型 — アイドルの画面
        static var editBloodType: LocalizedStringResource {
            LocalizedStringResource("idols.edit.blood_type", defaultValue: "血液型", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 分類 — アイドルの画面
        static var editCategory: LocalizedStringResource {
            LocalizedStringResource("idols.edit.category", defaultValue: "分類", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// カラー (#hex) — アイドルの画面
        static var editColor: LocalizedStringResource {
            LocalizedStringResource("idols.edit.color", defaultValue: "カラー (#hex)", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 実装日 (YYYY-MM-DD) — ゲームに登場した日
        static var editDebutDate: LocalizedStringResource {
            LocalizedStringResource("idols.edit.debut_date", defaultValue: "実装日 (YYYY-MM-DD)", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// カナ — アイドルの画面
        static var editKana: LocalizedStringResource {
            LocalizedStringResource("idols.edit.kana", defaultValue: "カナ", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ローマ字 — アイドルの画面
        static var editRomaji: LocalizedStringResource {
            LocalizedStringResource("idols.edit.romaji", defaultValue: "ローマ字", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドル編集 — アイドルの画面
        static var editScreen: LocalizedStringResource {
            LocalizedStringResource("idols.edit.screen", defaultValue: "アイドル編集", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 追加 — ギャラリーの見出し右の、画像を選んで足すボタン
        static var galleryActionAdd: LocalizedStringResource {
            LocalizedStringResource("idols.gallery.action.add", defaultValue: "追加", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 削除 — ギャラリーの画像の長押しメニュー。画像を消す
        static var galleryActionDelete: LocalizedStringResource {
            LocalizedStringResource("idols.gallery.action.delete", defaultValue: "削除", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {label}にする — 汎用ギャラリー (GallerySectionView、今はユニット詳細) の長押しメニュー。label は呼称 (既定は gallery.primary_badge =「アイコン」) — 引数: label (string)
        static func galleryActionSetPrimaryLabel(label: String) -> LocalizedStringResource {
            LocalizedStringResource("idols.gallery.action.set_primary_label", defaultValue: "\(label)にする", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 画像を追加すると、先頭の1枚が{label}になります。 — 汎用ギャラリー (GallerySectionView) で画像が無いときの説明。label は呼称 (既定は「アイコン」) — 引数: label (string)
        static func galleryEmptyHintLabel(label: String) -> LocalizedStringResource {
            LocalizedStringResource("idols.gallery.empty_hint_label", defaultValue: "画像を追加すると、先頭の1枚が\(label)になります。", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 画像を追加すると、先頭の1枚が{label}になります。ホーム画面ウィジェットにも使えます。 — アイドルのギャラリーで画像が無いときの説明。label は呼称 (既定は「アイコン」) — 引数: label (string)
        static func galleryEmptyHintWidgetLabel(label: String) -> LocalizedStringResource {
            LocalizedStringResource("idols.gallery.empty_hint_widget_label", defaultValue: "画像を追加すると、先頭の1枚が\(label)になります。ホーム画面ウィジェットにも使えます。", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ギャラリー — 取り込んだ画像のギャラリーの節の見出し (右に枚数)
        static var galleryHeader: LocalizedStringResource {
            LocalizedStringResource("idols.gallery.header", defaultValue: "ギャラリー", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 長押しで{label}に設定・削除できます。 — 汎用ギャラリー (GallerySectionView) の下の操作の案内。label は呼称 (既定は「アイコン」) — 引数: label (string)
        static func galleryLongPressHintLabel(label: String) -> LocalizedStringResource {
            LocalizedStringResource("idols.gallery.long_press_hint_label", defaultValue: "長押しで\(label)に設定・削除できます。", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 長押しで{label}設定・ウィジェットのスライドショー対象を切り替えられます。 — アイドルのギャラリーの下の操作の案内 — 引数: label (string)
        static func galleryLongPressHintWidgetLabel(label: String) -> LocalizedStringResource {
            LocalizedStringResource("idols.gallery.long_press_hint_widget_label", defaultValue: "長押しで\(label)設定・ウィジェットのスライドショー対象を切り替えられます。", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイコン — ギャラリーの先頭の画像に付くバッジ (その画像がアイコンになる)。iOS の GallerySectionView では呼称 (entityLabel) の既定値にも使う
        static var galleryPrimaryBadge: LocalizedStringResource {
            LocalizedStringResource("idols.gallery.primary_badge", defaultValue: "アイコン", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// スライドショーに入れる — ギャラリーの画像の長押しメニュー。ウィジェットのスライドショーに出す
        static var gallerySlideshowAdd: LocalizedStringResource {
            LocalizedStringResource("idols.gallery.slideshow.add", defaultValue: "スライドショーに入れる", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// スライドショー対象外 — ギャラリーの画像の右下の印の読み上げ。ウィジェットのスライドショーに出さない画像
        static var gallerySlideshowExcludedA11y: LocalizedStringResource {
            LocalizedStringResource("idols.gallery.slideshow.excluded.a11y", defaultValue: "スライドショー対象外", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// スライドショーから外す — ギャラリーの画像の長押しメニュー。ウィジェットのスライドショーに出さない
        static var gallerySlideshowRemove: LocalizedStringResource {
            LocalizedStringResource("idols.gallery.slideshow.remove", defaultValue: "スライドショーから外す", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 出演履歴 — アイドルの画面
        static var history: LocalizedStringResource {
            LocalizedStringResource("idols.history", defaultValue: "出演履歴", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count} 件 — アイドルの画面 — 引数: count (count)
        static func historyCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("idols.history_count", defaultValue: "\(count) 件", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 該当するアイドルがいません — アイドルの画面
        static var listFilterEmpty: LocalizedStringResource {
            LocalizedStringResource("idols.list.filter_empty", defaultValue: "該当するアイドルがいません", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「{query}」に一致するアイドルがいません — アイドルの画面 — 引数: query (string)
        static func listSearchEmpty(query: String) -> LocalizedStringResource {
            LocalizedStringResource("idols.list.search_empty", defaultValue: "「\(query)」に一致するアイドルがいません", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドル名・CV名 — アイドルの画面
        static var listSearchPrompt: LocalizedStringResource {
            LocalizedStringResource("idols.list.search_prompt", defaultValue: "アイドル名・CV名", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {order}順 — order は「年齢」「身長」など — 引数: order (string)
        static func listSorted(order: String) -> LocalizedStringResource {
            LocalizedStringResource("idols.list.sorted", defaultValue: "\(order)順", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {order}順 ・ {count}人 — order は「年齢」「身長」など — 引数: order (string), count (count)
        static func listSortedCount(order: String, count: Int) -> LocalizedStringResource {
            LocalizedStringResource("idols.list.sorted_count", defaultValue: "\(order)順 ・ \(count)人", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドル — 一覧の上の切り替え (アイドル / ユニット)
        static var listTabIdols: LocalizedStringResource {
            LocalizedStringResource("idols.list.tab.idols", defaultValue: "アイドル", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ユニット — 一覧の上の切り替え (アイドル / ユニット)
        static var listTabUnits: LocalizedStringResource {
            LocalizedStringResource("idols.list.tab.units", defaultValue: "ユニット", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {target}で探す — アイドルの画面 — 引数: target (string)
        static func listTargetEmptyAction(target: String) -> LocalizedStringResource {
            LocalizedStringResource("idols.list.target_empty.action", defaultValue: "\(target)で探す", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「{query}」は{target}で {count} 人見つかります — アイドルの画面 — 引数: query (string), target (string), count (count)
        static func listTargetEmptyMessage(query: String, target: String, count: Int) -> LocalizedStringResource {
            LocalizedStringResource("idols.list.target_empty.message", defaultValue: "「\(query)」は\(target)で \(count) 人見つかります", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {target}には見つかりません — target は「アイドル名」か「CV名」 — 引数: target (string)
        static func listTargetEmptyTitle(target: String) -> LocalizedStringResource {
            LocalizedStringResource("idols.list.target_empty.title", defaultValue: "\(target)には見つかりません", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// このアイドルのライブ出演・歌唱記録はまだ登録されていません。 — アイドルの画面
        static var liveEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("idols.live_empty.message", defaultValue: "このアイドルのライブ出演・歌唱記録はまだ登録されていません。", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブ情報がありません — アイドルの画面
        static var liveEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("idols.live_empty.title", defaultValue: "ライブ情報がありません", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ほかの出演 — そのあとの出演の 4 つ目から先を開く行
        static var liveMoreUpcoming: LocalizedStringResource {
            LocalizedStringResource("idols.live_more_upcoming", defaultValue: "ほかの出演", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 出演したライブ — 終わったライブの見出し
        static var livePast: LocalizedStringResource {
            LocalizedStringResource("idols.live_past", defaultValue: "出演したライブ", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}公演 — 見出しの横の公演の数 — 引数: count (count)
        static func livePastShows(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("idols.live_past_shows", defaultValue: "\(count)公演", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブ歌唱曲 — アイドルの画面
        static var liveSongs: LocalizedStringResource {
            LocalizedStringResource("idols.live_songs", defaultValue: "ライブ歌唱曲", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブで歌った曲 — アイドルの画面のライブのタブの見出し
        static var liveSung: LocalizedStringResource {
            LocalizedStringResource("idols.live_sung", defaultValue: "ライブで歌った曲", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 未回収の曲はありません。 — 「未回収」で絞って 0 曲のとき
        static var liveUncollectedEmpty: LocalizedStringResource {
            LocalizedStringResource("idols.live_uncollected_empty", defaultValue: "未回収の曲はありません。", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 見た目 — アイドルの画面
        static var look: LocalizedStringResource {
            LocalizedStringResource("idols.look", defaultValue: "見た目", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {label}の髪型 — label は衣装や時期の名前 — 引数: label (string)
        static func lookHairstyle(label: String) -> LocalizedStringResource {
            LocalizedStringResource("idols.look_hairstyle", defaultValue: "\(label)の髪型", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 次の出演 — アイドルの画面
        static var nextShow: LocalizedStringResource {
            LocalizedStringResource("idols.next_show", defaultValue: "次の出演", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 写真を選ぶ — アイドルの画面
        static var pickPhotoA11y: LocalizedStringResource {
            LocalizedStringResource("idols.pick_photo.a11y", defaultValue: "写真を選ぶ", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// つけられたタグが似ているアイドル — アイドルの画面
        static var similarCaption: LocalizedStringResource {
            LocalizedStringResource("idols.similar.caption", defaultValue: "つけられたタグが似ているアイドル", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグが似ているアイドル — アイドルの画面
        static var similarTitle: LocalizedStringResource {
            LocalizedStringResource("idols.similar.title", defaultValue: "タグが似ているアイドル", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name} による「{title}」の披露記録はありません — アイドルの画面 — 引数: name (string), title (string)
        static func songHistoryEmptyMessage(name: String, title: String) -> LocalizedStringResource {
            LocalizedStringResource("idols.song_history.empty.message", defaultValue: "\(name) による「\(title)」の披露記録はありません", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 披露履歴がありません — アイドルの画面
        static var songHistoryEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("idols.song_history.empty.title", defaultValue: "披露履歴がありません", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 披露履歴 — アイドルの画面
        static var songHistoryTitle: LocalizedStringResource {
            LocalizedStringResource("idols.song_history.title", defaultValue: "披露履歴", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 原曲の情報はまだ登録されていません。 — アイドルの画面
        static var songsEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("idols.songs_empty.message", defaultValue: "原曲の情報はまだ登録されていません。", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 楽曲がありません — アイドルの画面
        static var songsEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("idols.songs_empty.title", defaultValue: "楽曲がありません", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 年齢 — アイドルの一覧の並び順。「{order}順」にも入る
        static var sortAge: LocalizedStringResource {
            LocalizedStringResource("idols.sort.age", defaultValue: "年齢", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 誕生日 — アイドルの一覧の並び順。「{order}順」にも入る
        static var sortBirthday: LocalizedStringResource {
            LocalizedStringResource("idols.sort.birthday", defaultValue: "誕生日", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// デビュー日 — アイドルの一覧の並び順。「{order}順」にも入る
        static var sortDebut: LocalizedStringResource {
            LocalizedStringResource("idols.sort.debut", defaultValue: "デビュー日", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 身長 — アイドルの一覧の並び順。「{order}順」にも入る
        static var sortHeight: LocalizedStringResource {
            LocalizedStringResource("idols.sort.height", defaultValue: "身長", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 五十音順 — アイドルの一覧の並び順。「{order}順」にも入る
        static var sortKana: LocalizedStringResource {
            LocalizedStringResource("idols.sort.kana", defaultValue: "五十音順", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公式順 — アイドルの一覧の並び順。「{order}順」にも入る
        static var sortOfficial: LocalizedStringResource {
            LocalizedStringResource("idols.sort.official", defaultValue: "公式順", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 体重 — アイドルの一覧の並び順。「{order}順」にも入る
        static var sortWeight: LocalizedStringResource {
            LocalizedStringResource("idols.sort.weight", defaultValue: "体重", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Pの呼び方 — アイドルの画面
        static var speechProducer: LocalizedStringResource {
            LocalizedStringResource("idols.speech.producer", defaultValue: "Pの呼び方", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 話し方 — アイドルの画面
        static var speechTitle: LocalizedStringResource {
            LocalizedStringResource("idols.speech.title", defaultValue: "話し方", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 出演 — 数の札
        static var statsAppearances: LocalizedStringResource {
            LocalizedStringResource("idols.stats.appearances", defaultValue: "出演", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌唱曲 — 数の札
        static var statsSongs: LocalizedStringResource {
            LocalizedStringResource("idols.stats.songs", defaultValue: "歌唱曲", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プロフィール — アイドルの画面
        static var tabProfile: LocalizedStringResource {
            LocalizedStringResource("idols.tab.profile", defaultValue: "プロフィール", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグを追加 — アイドルの画面
        static var tagsAdd: LocalizedStringResource {
            LocalizedStringResource("idols.tags.add", defaultValue: "タグを追加", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// このアイドルを一言で表すタグを付けてみませんか？ — アイドルの画面
        static var tagsEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("idols.tags.empty.message", defaultValue: "このアイドルを一言で表すタグを付けてみませんか？", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグはまだありません — アイドルの画面
        static var tagsEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("idols.tags.empty.title", defaultValue: "タグはまだありません", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグ詳細を見る — アイドルの画面
        static var tagsOpen: LocalizedStringResource {
            LocalizedStringResource("idols.tags.open", defaultValue: "タグ詳細を見る", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグを外す — アイドルの画面
        static var tagsRemove: LocalizedStringResource {
            LocalizedStringResource("idols.tags.remove", defaultValue: "タグを外す", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグ付け・投票にはログインが必要です — アイドルの画面
        static var tagsSignIn: LocalizedStringResource {
            LocalizedStringResource("idols.tags.sign_in", defaultValue: "タグ付け・投票にはログインが必要です", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// CV名 — 一覧の検索と表示で、アイドルの名前と声優の名前のどちらを使うか
        static var targetCv: LocalizedStringResource {
            LocalizedStringResource("idols.target.cv", defaultValue: "CV名", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドル名 — 一覧の検索と表示で、アイドルの名前と声優の名前のどちらを使うか
        static var targetName: LocalizedStringResource {
            LocalizedStringResource("idols.target.name", defaultValue: "アイドル名", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 所属ユニット — アイドルの画面
        static var units: LocalizedStringResource {
            LocalizedStringResource("idols.units", defaultValue: "所属ユニット", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲なしユニット — アイドルの画面
        static var unitsWithoutSongs: LocalizedStringResource {
            LocalizedStringResource("idols.units_without_songs", defaultValue: "曲なしユニット", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当の切り替え — 保存に失敗したときの「〇〇に失敗しました」に入る名前
        static var writeMyPick: LocalizedStringResource {
            LocalizedStringResource("idols.write.my_pick", defaultValue: "担当の切り替え", table: "Idols", locale: L10n.locale, bundle: L10n.bundle)
        }
    }
}
