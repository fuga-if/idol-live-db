// 生成物: i18n/catalog/songs.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/songs.json の文言 (表 Songs)
    enum Songs {
        /// 曲を追加 — 楽曲の画面
        static var add: LocalizedStringResource {
            LocalizedStringResource("songs.add", defaultValue: "曲を追加", table: "Songs", bundle: L10n.bundle)
        }
        /// 編曲 — 楽曲の画面
        static var arranger: LocalizedStringResource {
            LocalizedStringResource("songs.arranger", defaultValue: "編曲", table: "Songs", bundle: L10n.bundle)
        }
        /// {rate}% / {total}回 — 楽曲の画面 — 引数: rate (int), total (int)
        static func collectRate(rate: Int, total: Int) -> LocalizedStringResource {
            LocalizedStringResource("songs.collect_rate", defaultValue: "\(String(rate))% / \(String(total))回", table: "Songs", bundle: L10n.bundle)
        }
        /// 作曲 — 楽曲の画面
        static var composer: LocalizedStringResource {
            LocalizedStringResource("songs.composer", defaultValue: "作曲", table: "Songs", bundle: L10n.bundle)
        }
        /// {count}曲 — 楽曲の画面 — 引数: count (count)
        static func count(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("songs.count", defaultValue: "\(count)曲", table: "Songs", bundle: L10n.bundle)
        }
        /// {label}は YYYY-MM-DD 形式で入力してください — label は項目の名前 — 引数: label (string)
        static func editBadDate(label: String) -> LocalizedStringResource {
            LocalizedStringResource("songs.edit.bad_date", defaultValue: "\(label)は YYYY-MM-DD 形式で入力してください", table: "Songs", bundle: L10n.bundle)
        }
        /// 再生時間は秒数 (整数) で入力してください — 楽曲の画面
        static var editBadDuration: LocalizedStringResource {
            LocalizedStringResource("songs.edit.bad_duration", defaultValue: "再生時間は秒数 (整数) で入力してください", table: "Songs", bundle: L10n.bundle)
        }
        /// 基本情報 — 楽曲の画面
        static var editBasic: LocalizedStringResource {
            LocalizedStringResource("songs.edit.basic", defaultValue: "基本情報", table: "Songs", bundle: L10n.bundle)
        }
        /// CD 発売日 — 楽曲の画面
        static var editCdDate: LocalizedStringResource {
            LocalizedStringResource("songs.edit.cd_date", defaultValue: "CD 発売日", table: "Songs", bundle: L10n.bundle)
        }
        /// CD / その他 — 楽曲の画面
        static var editCdOther: LocalizedStringResource {
            LocalizedStringResource("songs.edit.cd_other", defaultValue: "CD / その他", table: "Songs", bundle: L10n.bundle)
        }
        /// Apple Music 関連を全て空にする — 楽曲の画面
        static var editClearApple: LocalizedStringResource {
            LocalizedStringResource("songs.edit.clear_apple", defaultValue: "Apple Music 関連を全て空にする", table: "Songs", bundle: L10n.bundle)
        }
        /// 誤紐付けで他の曲が再生されるときに使う。サブスク未配信の曲はクリアすべき。 — 楽曲の画面
        static var editClearAppleFooter: LocalizedStringResource {
            LocalizedStringResource("songs.edit.clear_apple_footer", defaultValue: "誤紐付けで他の曲が再生されるときに使う。サブスク未配信の曲はクリアすべき。", table: "Songs", bundle: L10n.bundle)
        }
        /// 制作情報 — 楽曲の画面
        static var editCredits: LocalizedStringResource {
            LocalizedStringResource("songs.edit.credits", defaultValue: "制作情報", table: "Songs", bundle: L10n.bundle)
        }
        /// 再生時間 (秒) — 楽曲の画面
        static var editDuration: LocalizedStringResource {
            LocalizedStringResource("songs.edit.duration", defaultValue: "再生時間 (秒)", table: "Songs", bundle: L10n.bundle)
        }
        /// 初出 — 楽曲の画面
        static var editFirstAppearance: LocalizedStringResource {
            LocalizedStringResource("songs.edit.first_appearance", defaultValue: "初出", table: "Songs", bundle: L10n.bundle)
        }
        /// 例: TVアニメ第14話 新OP — 楽曲の画面
        static var editFirstAppearanceExample: LocalizedStringResource {
            LocalizedStringResource("songs.edit.first_appearance_example", defaultValue: "例: TVアニメ第14話 新OP", table: "Songs", bundle: L10n.bundle)
        }
        /// 初出の補足 — 楽曲の画面
        static var editFirstAppearanceNote: LocalizedStringResource {
            LocalizedStringResource("songs.edit.first_appearance_note", defaultValue: "初出の補足", table: "Songs", bundle: L10n.bundle)
        }
        /// 歌詞 URL — 楽曲の画面
        static var editLyricsUrl: LocalizedStringResource {
            LocalizedStringResource("songs.edit.lyrics_url", defaultValue: "歌詞 URL", table: "Songs", bundle: L10n.bundle)
        }
        /// Apple Music ID を設定する場合は artwork URL も必須です (一覧のジャケ写表示に使います) — 楽曲の画面
        static var editNeedArtwork: LocalizedStringResource {
            LocalizedStringResource("songs.edit.need_artwork", defaultValue: "Apple Music ID を設定する場合は artwork URL も必須です (一覧のジャケ写表示に使います)", table: "Songs", bundle: L10n.bundle)
        }
        /// 歌唱アイドルを 1 名以上選択してください — 楽曲の画面
        static var editNeedSinger: LocalizedStringResource {
            LocalizedStringResource("songs.edit.need_singer", defaultValue: "歌唱アイドルを 1 名以上選択してください", table: "Songs", bundle: L10n.bundle)
        }
        /// タイトルを入力してください — 楽曲の画面
        static var editNeedTitle: LocalizedStringResource {
            LocalizedStringResource("songs.edit.need_title", defaultValue: "タイトルを入力してください", table: "Songs", bundle: L10n.bundle)
        }
        /// 曲編集 — 楽曲の画面
        static var editScreen: LocalizedStringResource {
            LocalizedStringResource("songs.edit.screen", defaultValue: "曲編集", table: "Songs", bundle: L10n.bundle)
        }
        /// 例: 春香・千早 — 楽曲の画面
        static var editSingerExample: LocalizedStringResource {
            LocalizedStringResource("songs.edit.singer_example", defaultValue: "例: 春香・千早", table: "Songs", bundle: L10n.bundle)
        }
        /// 歌唱表記 — 楽曲の画面
        static var editSingerLabel: LocalizedStringResource {
            LocalizedStringResource("songs.edit.singer_label", defaultValue: "歌唱表記", table: "Songs", bundle: L10n.bundle)
        }
        /// 歌唱アイドル — 楽曲の画面
        static var editSingers: LocalizedStringResource {
            LocalizedStringResource("songs.edit.singers", defaultValue: "歌唱アイドル", table: "Songs", bundle: L10n.bundle)
        }
        /// 一覧でアイコンを出すために必要です。ソロ曲なら 1 名、ユニット曲なら全員を選んでください。 — 楽曲の画面
        static var editSingersFooter: LocalizedStringResource {
            LocalizedStringResource("songs.edit.singers_footer", defaultValue: "一覧でアイコンを出すために必要です。ソロ曲なら 1 名、ユニット曲なら全員を選んでください。", table: "Songs", bundle: L10n.bundle)
        }
        /// 配信開始日 — 楽曲の画面
        static var editStreamingDate: LocalizedStringResource {
            LocalizedStringResource("songs.edit.streaming_date", defaultValue: "配信開始日", table: "Songs", bundle: L10n.bundle)
        }
        /// タイトル — 楽曲の画面
        static var editTitle: LocalizedStringResource {
            LocalizedStringResource("songs.edit.title", defaultValue: "タイトル", table: "Songs", bundle: L10n.bundle)
        }
        /// タイトル (カナ) — 楽曲の画面
        static var editTitleKana: LocalizedStringResource {
            LocalizedStringResource("songs.edit.title_kana", defaultValue: "タイトル (カナ)", table: "Songs", bundle: L10n.bundle)
        }
        /// 種別 — 楽曲の画面
        static var editType: LocalizedStringResource {
            LocalizedStringResource("songs.edit.type", defaultValue: "種別", table: "Songs", bundle: L10n.bundle)
        }
        /// ユニット名 — 楽曲の画面
        static var editUnitName: LocalizedStringResource {
            LocalizedStringResource("songs.edit.unit_name", defaultValue: "ユニット名", table: "Songs", bundle: L10n.bundle)
        }
        /// 未指定 — 楽曲の画面
        static var editUnset: LocalizedStringResource {
            LocalizedStringResource("songs.edit.unset", defaultValue: "未指定", table: "Songs", bundle: L10n.bundle)
        }
        /// アルバム — 楽曲の画面
        static var filterAlbums: LocalizedStringResource {
            LocalizedStringResource("songs.filter.albums", defaultValue: "アルバム", table: "Songs", bundle: L10n.bundle)
        }
        /// すべて — 絞らない
        static var filterAll: LocalizedStringResource {
            LocalizedStringResource("songs.filter.all", defaultValue: "すべて", table: "Songs", bundle: L10n.bundle)
        }
        /// すべてのライブ — 楽曲の画面
        static var filterAllLives: LocalizedStringResource {
            LocalizedStringResource("songs.filter.all_lives", defaultValue: "すべてのライブ", table: "Songs", bundle: L10n.bundle)
        }
        /// {name} ほか — 2 つ以上選んでいるとき — 引数: name (string)
        static func filterAndMore(name: String) -> LocalizedStringResource {
            LocalizedStringResource("songs.filter.and_more", defaultValue: "\(name) ほか", table: "Songs", bundle: L10n.bundle)
        }
        /// 昇順 — 楽曲の画面
        static var filterAscending: LocalizedStringResource {
            LocalizedStringResource("songs.filter.ascending", defaultValue: "昇順", table: "Songs", bundle: L10n.bundle)
        }
        /// 配信中 — 楽曲の画面
        static var filterAvailable: LocalizedStringResource {
            LocalizedStringResource("songs.filter.available", defaultValue: "配信中", table: "Songs", bundle: L10n.bundle)
        }
        /// CDシリーズで絞る — 画面の題
        static var filterByCd: LocalizedStringResource {
            LocalizedStringResource("songs.filter.by_cd", defaultValue: "CDシリーズで絞る", table: "Songs", bundle: L10n.bundle)
        }
        /// ライブで絞る — 画面の題
        static var filterByLive: LocalizedStringResource {
            LocalizedStringResource("songs.filter.by_live", defaultValue: "ライブで絞る", table: "Songs", bundle: L10n.bundle)
        }
        /// 名前で選ぶ — 楽曲の画面
        static var filterByName: LocalizedStringResource {
            LocalizedStringResource("songs.filter.by_name", defaultValue: "名前で選ぶ", table: "Songs", bundle: L10n.bundle)
        }
        /// タグで絞り込み — 楽曲の画面
        static var filterByTag: LocalizedStringResource {
            LocalizedStringResource("songs.filter.by_tag", defaultValue: "タグで絞り込み", table: "Songs", bundle: L10n.bundle)
        }
        /// コールガイドがある曲のみ — 楽曲の画面
        static var filterCallOnly: LocalizedStringResource {
            LocalizedStringResource("songs.filter.call_only", defaultValue: "コールガイドがある曲のみ", table: "Songs", bundle: L10n.bundle)
        }
        /// CD名・シリーズ名 — 検索欄の薄い文字
        static var filterCdPrompt: LocalizedStringResource {
            LocalizedStringResource("songs.filter.cd_prompt", defaultValue: "CD名・シリーズ名", table: "Songs", bundle: L10n.bundle)
        }
        /// CDシリーズ — 楽曲の画面
        static var filterCdSeries: LocalizedStringResource {
            LocalizedStringResource("songs.filter.cd_series", defaultValue: "CDシリーズ", table: "Songs", bundle: L10n.bundle)
        }
        /// 現地回収済 — 現地で聴いた曲
        static var filterCollected: LocalizedStringResource {
            LocalizedStringResource("songs.filter.collected", defaultValue: "現地回収済", table: "Songs", bundle: L10n.bundle)
        }
        /// 読みや別名でも探せます — 楽曲の画面
        static var filterCreatorFooter: LocalizedStringResource {
            LocalizedStringResource("songs.filter.creator_footer", defaultValue: "読みや別名でも探せます", table: "Songs", bundle: L10n.bundle)
        }
        /// 作詞・作曲・編曲 — 楽曲の画面
        static var filterCreators: LocalizedStringResource {
            LocalizedStringResource("songs.filter.creators", defaultValue: "作詞・作曲・編曲", table: "Songs", bundle: L10n.bundle)
        }
        /// 降順 — 楽曲の画面
        static var filterDescending: LocalizedStringResource {
            LocalizedStringResource("songs.filter.descending", defaultValue: "降順", table: "Songs", bundle: L10n.bundle)
        }
        /// 方向 — 楽曲の画面
        static var filterDirection: LocalizedStringResource {
            LocalizedStringResource("songs.filter.direction", defaultValue: "方向", table: "Songs", bundle: L10n.bundle)
        }
        /// あり — 「歌詞 あり」のような札の種類
        static var filterExists: LocalizedStringResource {
            LocalizedStringResource("songs.filter.exists", defaultValue: "あり", table: "Songs", bundle: L10n.bundle)
        }
        /// お気に入りのみ — 楽曲の画面
        static var filterFavoriteOnly: LocalizedStringResource {
            LocalizedStringResource("songs.filter.favorite_only", defaultValue: "お気に入りのみ", table: "Songs", bundle: L10n.bundle)
        }
        /// ライブ限定曲を隠す — 楽曲の画面
        static var filterHideLiveOnly: LocalizedStringResource {
            LocalizedStringResource("songs.filter.hide_live_only", defaultValue: "ライブ限定曲を隠す", table: "Songs", bundle: L10n.bundle)
        }
        /// セトリにしか無い曲(カバー等)を一覧から隠します。既定 ON — 楽曲の画面
        static var filterHideLiveOnlyNote: LocalizedStringResource {
            LocalizedStringResource("songs.filter.hide_live_only_note", defaultValue: "セトリにしか無い曲(カバー等)を一覧から隠します。既定 ON", table: "Songs", bundle: L10n.bundle)
        }
        /// KAMISABI収録 — 楽曲の画面
        static var filterKamisabi: LocalizedStringResource {
            LocalizedStringResource("songs.filter.kamisabi", defaultValue: "KAMISABI収録", table: "Songs", bundle: L10n.bundle)
        }
        /// 音楽カードゲーム「KAMISABI」にカードが収録されている曲だけを表示します。 — 楽曲の画面
        static var filterKamisabiFooter: LocalizedStringResource {
            LocalizedStringResource("songs.filter.kamisabi_footer", defaultValue: "音楽カードゲーム「KAMISABI」にカードが収録されている曲だけを表示します。", table: "Songs", bundle: L10n.bundle)
        }
        /// KAMISABI収録曲のみ — 楽曲の画面
        static var filterKamisabiOnly: LocalizedStringResource {
            LocalizedStringResource("songs.filter.kamisabi_only", defaultValue: "KAMISABI収録曲のみ", table: "Songs", bundle: L10n.bundle)
        }
        /// 表示形式 — 楽曲の画面
        static var filterListMode: LocalizedStringResource {
            LocalizedStringResource("songs.filter.list_mode", defaultValue: "表示形式", table: "Songs", bundle: L10n.bundle)
        }
        /// ライブ名・会場・年 — 検索欄の薄い文字
        static var filterLivePrompt: LocalizedStringResource {
            LocalizedStringResource("songs.filter.live_prompt", defaultValue: "ライブ名・会場・年", table: "Songs", bundle: L10n.bundle)
        }
        /// 歌詞が登録されている曲や、歌詞の行にコール・手拍子、再生に合わせて追いかけるための時刻、誰が歌うかが書き込まれている曲だけを表示します (通信が必要)。 — 楽曲の画面
        static var filterLyricsFooter: LocalizedStringResource {
            LocalizedStringResource("songs.filter.lyrics_footer", defaultValue: "歌詞が登録されている曲や、歌詞の行にコール・手拍子、再生に合わせて追いかけるための時刻、誰が歌うかが書き込まれている曲だけを表示します (通信が必要)。", table: "Songs", bundle: L10n.bundle)
        }
        /// 歌詞がある曲のみ — 楽曲の画面
        static var filterLyricsOnly: LocalizedStringResource {
            LocalizedStringResource("songs.filter.lyrics_only", defaultValue: "歌詞がある曲のみ", table: "Songs", bundle: L10n.bundle)
        }
        /// マイマーク — 自分で付けた印 (担当・お気に入り・メモ)
        static var filterMyMarks: LocalizedStringResource {
            LocalizedStringResource("songs.filter.my_marks", defaultValue: "マイマーク", table: "Songs", bundle: L10n.bundle)
        }
        /// チェック ON で AND 条件絞り込み — 楽曲の画面
        static var filterMyMarksFooter: LocalizedStringResource {
            LocalizedStringResource("songs.filter.my_marks_footer", defaultValue: "チェック ON で AND 条件絞り込み", table: "Songs", bundle: L10n.bundle)
        }
        /// 担当アイドルの曲のみ — 楽曲の画面
        static var filterMyPickOnly: LocalizedStringResource {
            LocalizedStringResource("songs.filter.my_pick_only", defaultValue: "担当アイドルの曲のみ", table: "Songs", bundle: L10n.bundle)
        }
        /// 名前 — 楽曲の画面
        static var filterName: LocalizedStringResource {
            LocalizedStringResource("songs.filter.name", defaultValue: "名前", table: "Songs", bundle: L10n.bundle)
        }
        /// 名前を入力 — 楽曲の画面
        static var filterNamePrompt: LocalizedStringResource {
            LocalizedStringResource("songs.filter.name_prompt", defaultValue: "名前を入力", table: "Songs", bundle: L10n.bundle)
        }
        /// なし — 絞らない
        static var filterNone: LocalizedStringResource {
            LocalizedStringResource("songs.filter.none", defaultValue: "なし", table: "Songs", bundle: L10n.bundle)
        }
        /// メモがある曲のみ — 楽曲の画面
        static var filterNoteOnly: LocalizedStringResource {
            LocalizedStringResource("songs.filter.note_only", defaultValue: "メモがある曲のみ", table: "Songs", bundle: L10n.bundle)
        }
        /// パート分け — 楽曲の画面
        static var filterParts: LocalizedStringResource {
            LocalizedStringResource("songs.filter.parts", defaultValue: "パート分け", table: "Songs", bundle: L10n.bundle)
        }
        /// パート分けがある曲のみ — 楽曲の画面
        static var filterPartsOnly: LocalizedStringResource {
            LocalizedStringResource("songs.filter.parts_only", defaultValue: "パート分けがある曲のみ", table: "Songs", bundle: L10n.bundle)
        }
        /// すべてリセット — 楽曲の画面
        static var filterReset: LocalizedStringResource {
            LocalizedStringResource("songs.filter.reset", defaultValue: "すべてリセット", table: "Songs", bundle: L10n.bundle)
        }
        /// シリーズ — 楽曲の画面
        static var filterSeries: LocalizedStringResource {
            LocalizedStringResource("songs.filter.series", defaultValue: "シリーズ", table: "Songs", bundle: L10n.bundle)
        }
        /// サービス — 楽曲の画面
        static var filterService: LocalizedStringResource {
            LocalizedStringResource("songs.filter.service", defaultValue: "サービス", table: "Songs", bundle: L10n.bundle)
        }
        /// 「その他」を表示 — 楽曲の画面
        static var filterShowOther: LocalizedStringResource {
            LocalizedStringResource("songs.filter.show_other", defaultValue: "「その他」を表示", table: "Songs", bundle: L10n.bundle)
        }
        /// 歌枠で歌っただけのカバー等。既定では隠しています — 楽曲の画面
        static var filterShowOtherNote: LocalizedStringResource {
            LocalizedStringResource("songs.filter.show_other_note", defaultValue: "歌枠で歌っただけのカバー等。既定では隠しています", table: "Songs", bundle: L10n.bundle)
        }
        /// 歌唱 — 楽曲の画面
        static var filterSinger: LocalizedStringResource {
            LocalizedStringResource("songs.filter.singer", defaultValue: "歌唱", table: "Songs", bundle: L10n.bundle)
        }
        /// 並び順 — 楽曲の画面
        static var filterSort: LocalizedStringResource {
            LocalizedStringResource("songs.filter.sort", defaultValue: "並び順", table: "Songs", bundle: L10n.bundle)
        }
        /// おまかせ — 楽曲の画面
        static var filterSortAuto: LocalizedStringResource {
            LocalizedStringResource("songs.filter.sort_auto", defaultValue: "おまかせ", table: "Songs", bundle: L10n.bundle)
        }
        /// サブスク — Apple Music などで聴けるか
        static var filterStreaming: LocalizedStringResource {
            LocalizedStringResource("songs.filter.streaming", defaultValue: "サブスク", table: "Songs", bundle: L10n.bundle)
        }
        /// {name} {count}曲 — 楽曲の画面 — 引数: name (string), count (count)
        static func filterTagCount(name: String, count: Int) -> LocalizedStringResource {
            LocalizedStringResource("songs.filter.tag_count", defaultValue: "\(name) \(count)曲", table: "Songs", bundle: L10n.bundle)
        }
        /// タグ: {count}件 — 楽曲の画面 — 引数: count (count)
        static func filterTagsSelected(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("songs.filter.tags_selected", defaultValue: "タグ: \(count)件", table: "Songs", bundle: L10n.bundle)
        }
        /// 歌詞タイミング — 楽曲の画面
        static var filterTiming: LocalizedStringResource {
            LocalizedStringResource("songs.filter.timing", defaultValue: "歌詞タイミング", table: "Songs", bundle: L10n.bundle)
        }
        /// 歌詞のタイミングがある曲のみ — 楽曲の画面
        static var filterTimingOnly: LocalizedStringResource {
            LocalizedStringResource("songs.filter.timing_only", defaultValue: "歌詞のタイミングがある曲のみ", table: "Songs", bundle: L10n.bundle)
        }
        /// 絞り込み — 画面の題
        static var filterTitle: LocalizedStringResource {
            LocalizedStringResource("songs.filter.title", defaultValue: "絞り込み", table: "Songs", bundle: L10n.bundle)
        }
        /// 曲タイプ — 楽曲の画面
        static var filterType: LocalizedStringResource {
            LocalizedStringResource("songs.filter.type", defaultValue: "曲タイプ", table: "Songs", bundle: L10n.bundle)
        }
        /// 未回収 — まだ現地で聴いていない曲
        static var filterUncollected: LocalizedStringResource {
            LocalizedStringResource("songs.filter.uncollected", defaultValue: "未回収", table: "Songs", bundle: L10n.bundle)
        }
        /// 未解禁 — 楽曲の画面
        static var filterUnreleased: LocalizedStringResource {
            LocalizedStringResource("songs.filter.unreleased", defaultValue: "未解禁", table: "Songs", bundle: L10n.bundle)
        }
        /// ChatGPTに聞く — 楽曲の画面
        static var listAskChatgpt: LocalizedStringResource {
            LocalizedStringResource("songs.list.ask_chatgpt", defaultValue: "ChatGPTに聞く", table: "Songs", bundle: L10n.bundle)
        }
        /// コールガイドの情報を取得できませんでした。表示中の一覧にはコールガイド条件が反映されていません。 — 楽曲の画面
        static var listFailedCall: LocalizedStringResource {
            LocalizedStringResource("songs.list.failed_call", defaultValue: "コールガイドの情報を取得できませんでした。表示中の一覧にはコールガイド条件が反映されていません。", table: "Songs", bundle: L10n.bundle)
        }
        /// 歌詞のある曲の情報を取得できませんでした。表示中の一覧には歌詞の条件が反映されていません。 — 楽曲の画面
        static var listFailedLyrics: LocalizedStringResource {
            LocalizedStringResource("songs.list.failed_lyrics", defaultValue: "歌詞のある曲の情報を取得できませんでした。表示中の一覧には歌詞の条件が反映されていません。", table: "Songs", bundle: L10n.bundle)
        }
        /// パート分けの情報を取得できませんでした。表示中の一覧にはパート分けの条件が反映されていません。 — 楽曲の画面
        static var listFailedParts: LocalizedStringResource {
            LocalizedStringResource("songs.list.failed_parts", defaultValue: "パート分けの情報を取得できませんでした。表示中の一覧にはパート分けの条件が反映されていません。", table: "Songs", bundle: L10n.bundle)
        }
        /// タグ絞り込みの取得に失敗しました。表示中の一覧にはタグ条件が反映されていません。 — 楽曲の画面
        static var listFailedTag: LocalizedStringResource {
            LocalizedStringResource("songs.list.failed_tag", defaultValue: "タグ絞り込みの取得に失敗しました。表示中の一覧にはタグ条件が反映されていません。", table: "Songs", bundle: L10n.bundle)
        }
        /// 歌詞のタイミングの情報を取得できませんでした。表示中の一覧にはタイミング条件が反映されていません。 — 楽曲の画面
        static var listFailedTiming: LocalizedStringResource {
            LocalizedStringResource("songs.list.failed_timing", defaultValue: "歌詞のタイミングの情報を取得できませんでした。表示中の一覧にはタイミング条件が反映されていません。", table: "Songs", bundle: L10n.bundle)
        }
        /// 条件に一致する楽曲がありません — 楽曲の画面
        static var listFilterEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("songs.list.filter_empty.title", defaultValue: "条件に一致する楽曲がありません", table: "Songs", bundle: L10n.bundle)
        }
        /// イントロドン導線を隠す — 楽曲の画面
        static var listIntroHideA11y: LocalizedStringResource {
            LocalizedStringResource("songs.list.intro_hide.a11y", defaultValue: "イントロドン導線を隠す", table: "Songs", bundle: L10n.bundle)
        }
        /// {count}曲・4曲以上必要 — 楽曲の画面 — 引数: count (count)
        static func listIntroNeed(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("songs.list.intro_need", defaultValue: "\(count)曲・4曲以上必要", table: "Songs", bundle: L10n.bundle)
        }
        /// この範囲で出題 — 楽曲の画面
        static var listIntroPick: LocalizedStringResource {
            LocalizedStringResource("songs.list.intro_pick", defaultValue: "この範囲で出題", table: "Songs", bundle: L10n.bundle)
        }
        /// この絞り込みでイントロドン — 楽曲の画面
        static var listIntroStart: LocalizedStringResource {
            LocalizedStringResource("songs.list.intro_start", defaultValue: "この絞り込みでイントロドン", table: "Songs", bundle: L10n.bundle)
        }
        /// 曲一覧の絞り込み — イントロドンの出題範囲の名前
        static var listNarrowed: LocalizedStringResource {
            LocalizedStringResource("songs.list.narrowed", defaultValue: "曲一覧の絞り込み", table: "Songs", bundle: L10n.bundle)
        }
        /// {filters} で絞っているため 0 曲です{rest} — rest は「(외すと N 曲)」か空 — 引数: filters (string), rest (string)
        static func listNarrowedToZero(filters: String, rest: String) -> LocalizedStringResource {
            LocalizedStringResource("songs.list.narrowed_to_zero", defaultValue: "\(filters) で絞っているため 0 曲です\(rest)", table: "Songs", bundle: L10n.bundle)
        }
        /// 近い曲 — 語の一部だけが当たった曲
        static var listNear: LocalizedStringResource {
            LocalizedStringResource("songs.list.near", defaultValue: "近い曲", table: "Songs", bundle: L10n.bundle)
        }
        /// アルバムが見つかりません — 楽曲の画面
        static var listNoAlbum: LocalizedStringResource {
            LocalizedStringResource("songs.list.no_album", defaultValue: "アルバムが見つかりません", table: "Songs", bundle: L10n.bundle)
        }
        /// シリーズが見つかりません — 楽曲の画面
        static var listNoSeries: LocalizedStringResource {
            LocalizedStringResource("songs.list.no_series", defaultValue: "シリーズが見つかりません", table: "Songs", bundle: L10n.bundle)
        }
        /// 絞り込みを外す — 楽曲の画面
        static var listRemoveFilters: LocalizedStringResource {
            LocalizedStringResource("songs.list.remove_filters", defaultValue: "絞り込みを外す", table: "Songs", bundle: L10n.bundle)
        }
        /// 「{query}」に一致する楽曲がありません — 楽曲の画面 — 引数: query (string)
        static func listSearchEmpty(query: String) -> LocalizedStringResource {
            LocalizedStringResource("songs.list.search_empty", defaultValue: "「\(query)」に一致する楽曲がありません", table: "Songs", bundle: L10n.bundle)
        }
        /// 曲名・歌った人・会場など — 楽曲の画面
        static var listSearchPrompt: LocalizedStringResource {
            LocalizedStringResource("songs.list.search_prompt", defaultValue: "曲名・歌った人・会場など", table: "Songs", bundle: L10n.bundle)
        }
        /// 「{query}」検索 — 楽曲の画面 — 引数: query (string)
        static func listSearchRange(query: String) -> LocalizedStringResource {
            LocalizedStringResource("songs.list.search_range", defaultValue: "「\(query)」検索", table: "Songs", bundle: L10n.bundle)
        }
        /// アルバム名 — 検索欄の頭の札
        static var listTargetAlbums: LocalizedStringResource {
            LocalizedStringResource("songs.list.target_albums", defaultValue: "アルバム名", table: "Songs", bundle: L10n.bundle)
        }
        /// シリーズ名 — 検索欄の頭の札
        static var listTargetSeries: LocalizedStringResource {
            LocalizedStringResource("songs.list.target_series", defaultValue: "シリーズ名", table: "Songs", bundle: L10n.bundle)
        }
        /// 曲名 — 検索欄の頭の札
        static var listTargetSongs: LocalizedStringResource {
            LocalizedStringResource("songs.list.target_songs", defaultValue: "曲名", table: "Songs", bundle: L10n.bundle)
        }
        /// （外すと {count} 曲） — 楽曲の画面 — 引数: count (count)
        static func listWithoutFilters(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("songs.list.without_filters", defaultValue: "（外すと \(count) 曲）", table: "Songs", bundle: L10n.bundle)
        }
        /// （外しても 0 曲） — 楽曲の画面
        static var listWithoutFiltersZero: LocalizedStringResource {
            LocalizedStringResource("songs.list.without_filters_zero", defaultValue: "（外しても 0 曲）", table: "Songs", bundle: L10n.bundle)
        }
        /// 確認 — 見出し
        static var lyricConfirm: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.confirm", defaultValue: "確認", table: "Songs", bundle: L10n.bundle)
        }
        /// 投稿ガイドラインを読み、それに沿って入力しました — 楽曲の画面
        static var lyricConfirmLabel: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.confirm_label", defaultValue: "投稿ガイドラインを読み、それに沿って入力しました", table: "Songs", bundle: L10n.bundle)
        }
        /// 投稿ガイドライン — 楽曲の画面
        static var lyricGuideline: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.guideline", defaultValue: "投稿ガイドライン", table: "Songs", bundle: L10n.bundle)
        }
        /// 投稿できるもの・できないもの — 楽曲の画面
        static var lyricGuidelineDetail: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.guideline_detail", defaultValue: "投稿できるもの・できないもの", table: "Songs", bundle: L10n.bundle)
        }
        /// 直した行はすぐに公開され、運営があとから確認します。この行のタイミング・パート分け・コールはそのまま残ります。 — 楽曲の画面
        static var lyricLineFooter: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.line_footer", defaultValue: "直した行はすぐに公開され、運営があとから確認します。この行のタイミング・パート分け・コールはそのまま残ります。", table: "Songs", bundle: L10n.bundle)
        }
        /// この行を直す — 画面の題
        static var lyricLineTitle: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.line_title", defaultValue: "この行を直す", table: "Songs", bundle: L10n.bundle)
        }
        /// 1 行ずつ改行して入力してください — 楽曲の画面
        static var lyricPlaceholder: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.placeholder", defaultValue: "1 行ずつ改行して入力してください", table: "Songs", bundle: L10n.bundle)
        }
        /// 見本 — 入力した歌詞の見え方
        static var lyricPreview: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.preview", defaultValue: "見本", table: "Songs", bundle: L10n.bundle)
        }
        /// この曲には歌詞があるので、直しの提案として運営が確認します。ありがとうございました。 — 楽曲の画面
        static var lyricProposed: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.proposed", defaultValue: "この曲には歌詞があるので、直しの提案として運営が確認します。ありがとうございました。", table: "Songs", bundle: L10n.bundle)
        }
        /// 歌詞を公開しました。運営があとから確認します。ありがとうございました。 — 楽曲の画面
        static var lyricPublished: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.published", defaultValue: "歌詞を公開しました。運営があとから確認します。ありがとうございました。", table: "Songs", bundle: L10n.bundle)
        }
        /// この行を消す — 楽曲の画面
        static var lyricRemoveLine: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.remove_line", defaultValue: "この行を消す", table: "Songs", bundle: L10n.bundle)
        }
        /// 読み仮名 — 歌詞の漢字に付ける読み
        static var lyricRuby: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.ruby", defaultValue: "読み仮名", table: "Songs", bundle: L10n.bundle)
        }
        /// 読み仮名を付ける — 楽曲の画面
        static var lyricRubyAdd: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.ruby_add", defaultValue: "読み仮名を付ける", table: "Songs", bundle: L10n.bundle)
        }
        /// 選んだ字に読み仮名を付ける — 楽曲の画面
        static var lyricRubyAddSelected: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.ruby_add_selected", defaultValue: "選んだ字に読み仮名を付ける", table: "Songs", bundle: L10n.bundle)
        }
        /// 付ける — 楽曲の画面
        static var lyricRubyApply: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.ruby_apply", defaultValue: "付ける", table: "Songs", bundle: L10n.bundle)
        }
        /// 歌詞カードに振られている読み仮名だけを付けてください。 — 楽曲の画面
        static var lyricRubyFooter: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.ruby_footer", defaultValue: "歌詞カードに振られている読み仮名だけを付けてください。", table: "Songs", bundle: L10n.bundle)
        }
        /// 歌詞に見つかりません — 楽曲の画面
        static var lyricRubyMissing: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.ruby_missing", defaultValue: "歌詞に見つかりません", table: "Songs", bundle: L10n.bundle)
        }
        /// 歌詞カードに振られている読み — 楽曲の画面
        static var lyricRubyPrompt: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.ruby_prompt", defaultValue: "歌詞カードに振られている読み", table: "Songs", bundle: L10n.bundle)
        }
        /// {text} の読み仮名を外す — 楽曲の画面 — 引数: text (string)
        static func lyricRubyRemoveA11y(text: String) -> LocalizedStringResource {
            LocalizedStringResource("songs.lyric.ruby_remove.a11y", defaultValue: "\(text) の読み仮名を外す", table: "Songs", bundle: L10n.bundle)
        }
        /// 歌詞の字を選んでください — 楽曲の画面
        static var lyricRubySelectFirst: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.ruby_select_first", defaultValue: "歌詞の字を選んでください", table: "Songs", bundle: L10n.bundle)
        }
        /// ルビ — 本文の上の小さな読み
        static var lyricRubyShort: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.ruby_short", defaultValue: "ルビ", table: "Songs", bundle: L10n.bundle)
        }
        /// 歌詞カードを読み取る — カメラで読む
        static var lyricScanCamera: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.scan_camera", defaultValue: "歌詞カードを読み取る", table: "Songs", bundle: L10n.bundle)
        }
        /// 写真から読んだ字は、形の似た別の字 (嵐→風 など) になっていることがあります。送る前に 1 行ずつ見直してください。 — 楽曲の画面
        static var lyricScanCheck: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.scan_check", defaultValue: "写真から読んだ字は、形の似た別の字 (嵐→風 など) になっていることがあります。送る前に 1 行ずつ見直してください。", table: "Songs", bundle: L10n.bundle)
        }
        /// 文字を読み取れませんでした — 楽曲の画面
        static var lyricScanFailed: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.scan_failed", defaultValue: "文字を読み取れませんでした", table: "Songs", bundle: L10n.bundle)
        }
        /// 歌詞カードが画面いっぱいに写った、明るい写真を選んでください。 — 楽曲の画面
        static var lyricScanFailedHint: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.scan_failed_hint", defaultValue: "歌詞カードが画面いっぱいに写った、明るい写真を選んでください。", table: "Songs", bundle: L10n.bundle)
        }
        /// 写真から読む — 楽曲の画面
        static var lyricScanPhoto: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.scan_photo", defaultValue: "写真から読む", table: "Songs", bundle: L10n.bundle)
        }
        /// 文字の読み取りは端末の中だけで行い、映像や写真はどこにも送りません。 — 楽曲の画面
        static var lyricScanPrivacy: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.scan_privacy", defaultValue: "文字の読み取りは端末の中だけで行い、映像や写真はどこにも送りません。", table: "Songs", bundle: L10n.bundle)
        }
        /// 読み取った行 — 楽曲の画面
        static var lyricScannedLines: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.scanned_lines", defaultValue: "読み取った行", table: "Songs", bundle: L10n.bundle)
        }
        /// 読み取り中 — 楽曲の画面
        static var lyricScanning: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.scanning", defaultValue: "読み取り中", table: "Songs", bundle: L10n.bundle)
        }
        /// 歌詞を送りました — 楽曲の画面
        static var lyricSent: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.sent", defaultValue: "歌詞を送りました", table: "Songs", bundle: L10n.bundle)
        }
        /// {lines} 行 · {chars} / {max} 字 — 楽曲の画面 — 引数: lines (int), chars (int), max (int)
        static func lyricSize(lines: Int, chars: Int, max: Int) -> LocalizedStringResource {
            LocalizedStringResource("songs.lyric.size", defaultValue: "\(String(lines)) 行 · \(String(chars)) / \(String(max)) 字", table: "Songs", bundle: L10n.bundle)
        }
        /// 送った歌詞はすぐに公開され、運営があとから確認します。歌詞サイトや他のサービスから写した歌詞は、公開後でも削除し、投稿した人のアカウントを止めることがあります。聴き取りの書き起こしも投稿できません。 — 楽曲の画面
        static var lyricSubmitFooter: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.submit_footer", defaultValue: "送った歌詞はすぐに公開され、運営があとから確認します。歌詞サイトや他のサービスから写した歌詞は、公開後でも削除し、投稿した人のアカウントを止めることがあります。聴き取りの書き起こしも投稿できません。", table: "Songs", bundle: L10n.bundle)
        }
        /// 歌詞を投稿 — 楽曲の画面
        static var lyricSubmitTitle: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.submit_title", defaultValue: "歌詞を投稿", table: "Songs", bundle: L10n.bundle)
        }
        /// {places} か所 · {lines} 行 — 楽曲の画面 — 引数: places (int), lines (int)
        static func lyricTapCount(places: Int, lines: Int) -> LocalizedStringResource {
            LocalizedStringResource("songs.lyric.tap_count", defaultValue: "\(String(places)) か所 · \(String(lines)) 行", table: "Songs", bundle: L10n.bundle)
        }
        /// 歌詞を押した順に入ります — 楽曲の画面
        static var lyricTapOrder: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.tap_order", defaultValue: "歌詞を押した順に入ります", table: "Songs", bundle: L10n.bundle)
        }
        /// 歌詞を上から順に押してください — 楽曲の画面
        static var lyricTapPrompt: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.tap_prompt", defaultValue: "歌詞を上から順に押してください", table: "Songs", bundle: L10n.bundle)
        }
        /// この行 — 直す歌詞の行の見出し
        static var lyricThisLine: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.this_line", defaultValue: "この行", table: "Songs", bundle: L10n.bundle)
        }
        /// 1 つ戻す — 楽曲の画面
        static var lyricUndo: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.undo", defaultValue: "1 つ戻す", table: "Songs", bundle: L10n.bundle)
        }
        /// 作詞 — 楽曲の画面
        static var lyricist: LocalizedStringResource {
            LocalizedStringResource("songs.lyricist", defaultValue: "作詞", table: "Songs", bundle: L10n.bundle)
        }
        /// 歌詞 — 楽曲の画面
        static var lyrics: LocalizedStringResource {
            LocalizedStringResource("songs.lyrics", defaultValue: "歌詞", table: "Songs", bundle: L10n.bundle)
        }
        /// 補足 — 見出し
        static var note: LocalizedStringResource {
            LocalizedStringResource("songs.note", defaultValue: "補足", table: "Songs", bundle: L10n.bundle)
        }
        /// 補足を編集 — 編集の記録に残る題
        static var noteEdit: LocalizedStringResource {
            LocalizedStringResource("songs.note_edit", defaultValue: "補足を編集", table: "Songs", bundle: L10n.bundle)
        }
        /// 補足を編集 (出典: {source}) — 編集の記録に残る題 — 引数: source (string)
        static func noteEditSource(source: String) -> LocalizedStringResource {
            LocalizedStringResource("songs.note_edit_source", defaultValue: "補足を編集 (出典: \(source))", table: "Songs", bundle: L10n.bundle)
        }
        /// 例: ミリシタ 1 周年記念楽曲 — 楽曲の画面
        static var noteExample: LocalizedStringResource {
            LocalizedStringResource("songs.note_example", defaultValue: "例: ミリシタ 1 周年記念楽曲", table: "Songs", bundle: L10n.bundle)
        }
        /// 補足を直す — 楽曲の画面
        static var noteFix: LocalizedStringResource {
            LocalizedStringResource("songs.note_fix", defaultValue: "補足を直す", table: "Songs", bundle: L10n.bundle)
        }
        /// 由来や位置づけを 1 文で。曲詳細の曲名の下に表示されます。 — 楽曲の画面
        static var noteFooter: LocalizedStringResource {
            LocalizedStringResource("songs.note_footer", defaultValue: "由来や位置づけを 1 文で。曲詳細の曲名の下に表示されます。", table: "Songs", bundle: L10n.bundle)
        }
        /// 補足を書く — 楽曲の画面
        static var noteWrite: LocalizedStringResource {
            LocalizedStringResource("songs.note_write", defaultValue: "補足を書く", table: "Songs", bundle: L10n.bundle)
        }
        /// 出演者 — 楽曲の画面
        static var performers: LocalizedStringResource {
            LocalizedStringResource("songs.performers", defaultValue: "出演者", table: "Songs", bundle: L10n.bundle)
        }
        /// こんな探し方も — 楽曲の画面
        static var searchExamples: LocalizedStringResource {
            LocalizedStringResource("songs.search.examples", defaultValue: "こんな探し方も", table: "Songs", bundle: L10n.bundle)
        }
        /// 最近 — 楽曲の画面
        static var searchRecent: LocalizedStringResource {
            LocalizedStringResource("songs.search.recent", defaultValue: "最近", table: "Songs", bundle: L10n.bundle)
        }
        /// 曲 — 見出し・数の単位
        static var song: LocalizedStringResource {
            LocalizedStringResource("songs.song", defaultValue: "曲", table: "Songs", bundle: L10n.bundle)
        }
        /// 出典 — 楽曲の画面
        static var source: LocalizedStringResource {
            LocalizedStringResource("songs.source", defaultValue: "出典", table: "Songs", bundle: L10n.bundle)
        }
        /// 公式の告知や CD のクレジットなど、確かめられるものを書いてください。確認の目安にします。 — 楽曲の画面
        static var sourceFooter: LocalizedStringResource {
            LocalizedStringResource("songs.source_footer", defaultValue: "公式の告知や CD のクレジットなど、確かめられるものを書いてください。確認の目安にします。", table: "Songs", bundle: L10n.bundle)
        }
        /// 公式サイトの URL など — 楽曲の画面
        static var sourcePrompt: LocalizedStringResource {
            LocalizedStringResource("songs.source_prompt", defaultValue: "公式サイトの URL など", table: "Songs", bundle: L10n.bundle)
        }
        /// タグ — 楽曲の画面
        static var tag: LocalizedStringResource {
            LocalizedStringResource("songs.tag", defaultValue: "タグ", table: "Songs", bundle: L10n.bundle)
        }
        /// 回 — 披露の回数の単位
        static var timesUnit: LocalizedStringResource {
            LocalizedStringResource("songs.times_unit", defaultValue: "回", table: "Songs", bundle: L10n.bundle)
        }
        /// 全体曲 — 全員で歌う曲
        static var typeAll: LocalizedStringResource {
            LocalizedStringResource("songs.type.all", defaultValue: "全体曲", table: "Songs", bundle: L10n.bundle)
        }
        /// カバー — 楽曲の画面
        static var typeCover: LocalizedStringResource {
            LocalizedStringResource("songs.type.cover", defaultValue: "カバー", table: "Songs", bundle: L10n.bundle)
        }
        /// ソロ — 楽曲の画面
        static var typeSolo: LocalizedStringResource {
            LocalizedStringResource("songs.type.solo", defaultValue: "ソロ", table: "Songs", bundle: L10n.bundle)
        }
        /// タイアップ — 楽曲の画面
        static var typeTieIn: LocalizedStringResource {
            LocalizedStringResource("songs.type.tie_in", defaultValue: "タイアップ", table: "Songs", bundle: L10n.bundle)
        }
        /// 参考動画を追加 — 編集の記録に残る題
        static var videoAdd: LocalizedStringResource {
            LocalizedStringResource("songs.video.add", defaultValue: "参考動画を追加", table: "Songs", bundle: L10n.bundle)
        }
        /// 参考動画を編集 — 楽曲の画面
        static var videoEdit: LocalizedStringResource {
            LocalizedStringResource("songs.video.edit", defaultValue: "参考動画を編集", table: "Songs", bundle: L10n.bundle)
        }
        /// YouTube の URL を入力してください — 楽曲の画面
        static var videoNeedUrl: LocalizedStringResource {
            LocalizedStringResource("songs.video.need_url", defaultValue: "YouTube の URL を入力してください", table: "Songs", bundle: L10n.bundle)
        }
        /// メモ (任意) — 楽曲の画面
        static var videoNote: LocalizedStringResource {
            LocalizedStringResource("songs.video.note", defaultValue: "メモ (任意)", table: "Songs", bundle: L10n.bundle)
        }
        /// どの公演の映像かなどの補足。メモ {count}/{max} 文字 — 楽曲の画面 — 引数: count (int), max (int)
        static func videoNoteFooter(count: Int, max: Int) -> LocalizedStringResource {
            LocalizedStringResource("songs.video.note_footer", defaultValue: "どの公演の映像かなどの補足。メモ \(String(count))/\(String(max)) 文字", table: "Songs", bundle: L10n.bundle)
        }
        /// メモは {max} 文字以内で入力してください — 楽曲の画面 — 引数: max (int)
        static func videoNoteTooLong(max: Int) -> LocalizedStringResource {
            LocalizedStringResource("songs.video.note_too_long", defaultValue: "メモは \(String(max)) 文字以内で入力してください", table: "Songs", bundle: L10n.bundle)
        }
        /// 参考動画を投稿 — 楽曲の画面
        static var videoPost: LocalizedStringResource {
            LocalizedStringResource("songs.video.post", defaultValue: "参考動画を投稿", table: "Songs", bundle: L10n.bundle)
        }
        /// 動画タイトル — 楽曲の画面
        static var videoTitle: LocalizedStringResource {
            LocalizedStringResource("songs.video.title", defaultValue: "動画タイトル", table: "Songs", bundle: L10n.bundle)
        }
        /// タイトルは {max} 文字以内で入力してください — 楽曲の画面 — 引数: max (int)
        static func videoTitleTooLong(max: Int) -> LocalizedStringResource {
            LocalizedStringResource("songs.video.title_too_long", defaultValue: "タイトルは \(String(max)) 文字以内で入力してください", table: "Songs", bundle: L10n.bundle)
        }
        /// 動画 URL — 楽曲の画面
        static var videoUrl: LocalizedStringResource {
            LocalizedStringResource("songs.video.url", defaultValue: "動画 URL", table: "Songs", bundle: L10n.bundle)
        }
        /// YouTube の watch / youtu.be / shorts / embed URL に対応。 — 楽曲の画面
        static var videoUrlFooter: LocalizedStringResource {
            LocalizedStringResource("songs.video.url_footer", defaultValue: "YouTube の watch / youtu.be / shorts / embed URL に対応。", table: "Songs", bundle: L10n.bundle)
        }
    }
}
