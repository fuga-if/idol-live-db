// 生成物: i18n/catalog/models.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/models.json の文言 (表 Models)
    enum Models {
        /// ブロンズ — 編集の貢献のバッジの段
        static var badgeBronze: LocalizedStringResource {
            LocalizedStringResource("models.badge.bronze", defaultValue: "ブロンズ", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ゴールド — 編集の貢献のバッジの段
        static var badgeGold: LocalizedStringResource {
            LocalizedStringResource("models.badge.gold", defaultValue: "ゴールド", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// なし — 編集の貢献のバッジの段
        static var badgeNone: LocalizedStringResource {
            LocalizedStringResource("models.badge.none", defaultValue: "なし", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プラチナ — 編集の貢献のバッジの段
        static var badgePlatinum: LocalizedStringResource {
            LocalizedStringResource("models.badge.platinum", defaultValue: "プラチナ", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// シルバー — 編集の貢献のバッジの段
        static var badgeSilver: LocalizedStringResource {
            LocalizedStringResource("models.badge.silver", defaultValue: "シルバー", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {total} 件 — ライブのバナーの取り込みの結果 — 引数: total (int)
        static func bannerDone(total: Int) -> LocalizedStringResource {
            LocalizedStringResource("models.banner.done", defaultValue: "\(String(total)) 件", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {total} 件 (新しく {added} 件) — ライブのバナーの取り込みの結果 — 引数: total (int), added (int)
        static func bannerDoneAdded(total: Int, added: Int) -> LocalizedStringResource {
            LocalizedStringResource("models.banner.done_added", defaultValue: "\(String(total)) 件 (新しく \(String(added)) 件)", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {total} 件 (新しく {added} 件)・取り込めなかった {failed} 件 — ライブのバナーの取り込みの結果 — 引数: total (int), added (int), failed (int)
        static func bannerDoneAddedFailed(total: Int, added: Int, failed: Int) -> LocalizedStringResource {
            LocalizedStringResource("models.banner.done_added_failed", defaultValue: "\(String(total)) 件 (新しく \(String(added)) 件)・取り込めなかった \(String(failed)) 件", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {total} 件・取り込めなかった {failed} 件 — ライブのバナーの取り込みの結果 — 引数: total (int), failed (int)
        static func bannerDoneFailed(total: Int, failed: Int) -> LocalizedStringResource {
            LocalizedStringResource("models.banner.done_failed", defaultValue: "\(String(total)) 件・取り込めなかった \(String(failed)) 件", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 読み込み中… — ライブのバナーの取り込みの状態
        static var bannerLoading: LocalizedStringResource {
            LocalizedStringResource("models.banner.loading", defaultValue: "読み込み中…", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {month}月{day}日 — アイドルの誕生日。month は月の数か名前 (monthLabel) — 引数: month (string), day (int)
        static func birthday(month: String, day: Int) -> LocalizedStringResource {
            LocalizedStringResource("models.birthday", defaultValue: "\(month)月\(String(day))日", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// (タイトルなし) — 端末のカレンダーの、題の無い予定
        static var calendarEventUntitled: LocalizedStringResource {
            LocalizedStringResource("models.calendar_event.untitled", defaultValue: "(タイトルなし)", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 都市: {city} — 端末のカレンダーに書く予定のメモ — 引数: city (string)
        static func calendarNoteCity(city: String) -> LocalizedStringResource {
            LocalizedStringResource("models.calendar_note.city", defaultValue: "都市: \(city)", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 会場: {venue} — 端末のカレンダーに書く予定のメモ — 引数: venue (string)
        static func calendarNoteVenue(venue: String) -> LocalizedStringResource {
            LocalizedStringResource("models.calendar_note.venue", defaultValue: "会場: \(venue)", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 通常 — コールの強さ
        static var callEmphasisNormal: LocalizedStringResource {
            LocalizedStringResource("models.call_emphasis.normal", defaultValue: "通常", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// おこのみで — コールの強さ
        static var callEmphasisOptional: LocalizedStringResource {
            LocalizedStringResource("models.call_emphasis.optional", defaultValue: "おこのみで", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 演者要望 — コールの強さ
        static var callEmphasisPerformerRequest: LocalizedStringResource {
            LocalizedStringResource("models.call_emphasis.performer_request", defaultValue: "演者要望", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 画像の字を確かめています… — コール表の画像を読んでいる間
        static var callSheetChecking: LocalizedStringResource {
            LocalizedStringResource("models.call_sheet.checking", defaultValue: "画像の字を確かめています…", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ChatGPT が書き写しています… — コール表の画像を読んでいる間
        static var callSheetTranscribing: LocalizedStringResource {
            LocalizedStringResource("models.call_sheet.transcribing", defaultValue: "ChatGPT が書き写しています…", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 追っかけ — コールのタイミング
        static var callTimingAfter: LocalizedStringResource {
            LocalizedStringResource("models.call_timing.after", defaultValue: "追っかけ", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// フレーズを聞いてから返す。アイマスではこちらが主。 — コールのタイミングの説明
        static var callTimingAfterHint: LocalizedStringResource {
            LocalizedStringResource("models.call_timing.after_hint", defaultValue: "フレーズを聞いてから返す。アイマスではこちらが主。", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 同時 — コールのタイミング
        static var callTimingOver: LocalizedStringResource {
            LocalizedStringResource("models.call_timing.over", defaultValue: "同時", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌に被せて叫ぶ。歌詞と同じタイミング。 — コールのタイミングの説明
        static var callTimingOverHint: LocalizedStringResource {
            LocalizedStringResource("models.call_timing.over_hint", defaultValue: "歌に被せて叫ぶ。歌詞と同じタイミング。", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 参加した公演の一覧 — P名刺に載せる項目
        static var cardFieldAttended: LocalizedStringResource {
            LocalizedStringResource("models.card_field.attended", defaultValue: "参加した公演の一覧", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ブランド名 — P名刺に載せる項目
        static var cardFieldBrandLabels: LocalizedStringResource {
            LocalizedStringResource("models.card_field.brand_labels", defaultValue: "ブランド名", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// リンク — P名刺に載せる項目
        static var cardFieldLinks: LocalizedStringResource {
            LocalizedStringResource("models.card_field.links", defaultValue: "リンク", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ひとこと — P名刺に載せる項目
        static var cardFieldMessage: LocalizedStringResource {
            LocalizedStringResource("models.card_field.message", defaultValue: "ひとこと", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 次の現場 — P名刺に載せる項目 (次に行く公演)
        static var cardFieldNext: LocalizedStringResource {
            LocalizedStringResource("models.card_field.next", defaultValue: "次の現場", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 参加公演数 — P名刺に載せる項目
        static var cardFieldShowCount: LocalizedStringResource {
            LocalizedStringResource("models.card_field.show_count", defaultValue: "参加公演数", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// P歴 — P名刺に載せる項目 (プロデューサー歴)
        static var cardFieldSince: LocalizedStringResource {
            LocalizedStringResource("models.card_field.since", defaultValue: "P歴", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 回収曲数 — P名刺に載せる項目
        static var cardFieldSongCount: LocalizedStringResource {
            LocalizedStringResource("models.card_field.song_count", defaultValue: "回収曲数", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 裏拍 — コールガイドの手拍子
        static var clapBackBeat: LocalizedStringResource {
            LocalizedStringResource("models.clap.back_beat", defaultValue: "裏拍", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 4つ打ち — コールガイドの手拍子
        static var clapFourOnFloor: LocalizedStringResource {
            LocalizedStringResource("models.clap.four_on_floor", defaultValue: "4つ打ち", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コールなし — コールガイドの手拍子 (声を出さない所)
        static var clapNoCall: LocalizedStringResource {
            LocalizedStringResource("models.clap.no_call", defaultValue: "コールなし", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 回収済のみ — 楽曲の絞り込みの「現地回収」
        static var collectFilterCollected: LocalizedStringResource {
            LocalizedStringResource("models.collect_filter.collected", defaultValue: "回収済のみ", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 未回収のみ — 楽曲の絞り込みの「現地回収」
        static var collectFilterUncollected: LocalizedStringResource {
            LocalizedStringResource("models.collect_filter.uncollected", defaultValue: "未回収のみ", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 披露済み {collected}/{total}（{percent}%） — ライブで披露された曲のうち回収した数 — 引数: collected (int), total (int), percent (int)
        static func collectionPerformed(collected: Int, total: Int, percent: Int) -> LocalizedStringResource {
            LocalizedStringResource("models.collection.performed", defaultValue: "披露済み \(String(collected))/\(String(total))（\(String(percent))%）", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名無しのプロデューサー — 編集した人の表示名が無いとき
        static var editAnonymous: LocalizedStringResource {
            LocalizedStringResource("models.edit.anonymous", defaultValue: "名無しのプロデューサー", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// (空) — 編集履歴の値
        static var editEmptyValue: LocalizedStringResource {
            LocalizedStringResource("models.edit.empty_value", defaultValue: "(空)", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count} 件 — 編集履歴の値 (並びの数) — 引数: count (count)
        static func editItemCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("models.edit.item_count", defaultValue: "\(count) 件", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// なし — 編集履歴の値 (真偽)
        static var editNo: LocalizedStringResource {
            LocalizedStringResource("models.edit.no", defaultValue: "なし", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// (なし) — 編集履歴の値
        static var editNullValue: LocalizedStringResource {
            LocalizedStringResource("models.edit.null_value", defaultValue: "(なし)", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// あり — 編集履歴の値 (真偽)
        static var editYes: LocalizedStringResource {
            LocalizedStringResource("models.edit.yes", defaultValue: "あり", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {label}のライブ — 絞り込んだ一覧の題。label はブランド — 引数: label (string)
        static func filterTitleEvents(label: String) -> LocalizedStringResource {
            LocalizedStringResource("models.filter_title.events", defaultValue: "\(label)のライブ", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {year}年のライブ — 絞り込んだ一覧の題 — 引数: year (int)
        static func filterTitleEventsYear(year: Int) -> LocalizedStringResource {
            LocalizedStringResource("models.filter_title.events_year", defaultValue: "\(String(year))年のライブ", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {label}のアイドル — 絞り込んだ一覧の題。label はブランド・星座・属性・髪型 — 引数: label (string)
        static func filterTitleIdols(label: String) -> LocalizedStringResource {
            LocalizedStringResource("models.filter_title.idols", defaultValue: "\(label)のアイドル", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {type}型のアイドル — 絞り込んだ一覧の題 (血液型) — 引数: type (string)
        static func filterTitleIdolsBlood(type: String) -> LocalizedStringResource {
            LocalizedStringResource("models.filter_title.idols_blood", defaultValue: "\(type)型のアイドル", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {month}月生まれのアイドル — 絞り込んだ一覧の題。month は月の数か名前 (monthLabel) — 引数: month (string)
        static func filterTitleIdolsMonth(month: String) -> LocalizedStringResource {
            LocalizedStringResource("models.filter_title.idols_month", defaultValue: "\(month)月生まれのアイドル", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {place}出身のアイドル — 絞り込んだ一覧の題 — 引数: place (string)
        static func filterTitleIdolsPlace(place: String) -> LocalizedStringResource {
            LocalizedStringResource("models.filter_title.idols_place", defaultValue: "\(place)出身のアイドル", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {date}の公演 — 絞り込んだ一覧の題 — 引数: date (string)
        static func filterTitleShowsDate(date: String) -> LocalizedStringResource {
            LocalizedStringResource("models.filter_title.shows_date", defaultValue: "\(date)の公演", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {venue}での公演 — 絞り込んだ一覧の題 — 引数: venue (string)
        static func filterTitleShowsVenue(venue: String) -> LocalizedStringResource {
            LocalizedStringResource("models.filter_title.shows_venue", defaultValue: "\(venue)での公演", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {label}の楽曲 — 絞り込んだ一覧の題。label はブランド・曲の種類 — 引数: label (string)
        static func filterTitleSongs(label: String) -> LocalizedStringResource {
            LocalizedStringResource("models.filter_title.songs", defaultValue: "\(label)の楽曲", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name}が関わった楽曲 — 絞り込んだ一覧の題。name は作詞・作曲・編曲した人 — 引数: name (string)
        static func filterTitleSongsCreator(name: String) -> LocalizedStringResource {
            LocalizedStringResource("models.filter_title.songs_creator", defaultValue: "\(name)が関わった楽曲", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {year}年リリースの楽曲 — 絞り込んだ一覧の題 — 引数: year (string)
        static func filterTitleSongsYear(year: String) -> LocalizedStringResource {
            LocalizedStringResource("models.filter_title.songs_year", defaultValue: "\(year)年リリースの楽曲", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ブランド — 画像の一括取り込みの対象の種類
        static var imageImportBrand: LocalizedStringResource {
            LocalizedStringResource("models.image_import.brand", defaultValue: "ブランド", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// カスタム画像を全削除しました — 画像の一括取り込みの状態
        static var imageImportCleared: LocalizedStringResource {
            LocalizedStringResource("models.image_import.cleared", defaultValue: "カスタム画像を全削除しました", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// データ取得中... — 画像の一括取り込みの状態
        static var imageImportFetching: LocalizedStringResource {
            LocalizedStringResource("models.image_import.fetching", defaultValue: "データ取得中...", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 完了: {imported}件成功, {failed}件失敗 — 画像の一括取り込みの結果 — 引数: imported (int), failed (int)
        static func imageImportFinished(imported: Int, failed: Int) -> LocalizedStringResource {
            LocalizedStringResource("models.image_import.finished", defaultValue: "完了: \(String(imported))件成功, \(String(failed))件失敗", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 完了: {imported}件成功, {failed}件失敗, {kept}件は今の画像のまま — 画像の一括取り込みの結果。自分で入れた画像があって取り込まなかったアイドルがいるとき — 引数: imported (int), failed (int), kept (int)
        static func imageImportFinishedKept(imported: Int, failed: Int, kept: Int) -> LocalizedStringResource {
            LocalizedStringResource("models.image_import.finished_kept", defaultValue: "完了: \(String(imported))件成功, \(String(failed))件失敗, \(String(kept))件は今の画像のまま", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドル — 画像の一括取り込みの対象の種類
        static var imageImportIdol: LocalizedStringResource {
            LocalizedStringResource("models.image_import.idol", defaultValue: "アイドル", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {imported}/{total} ダウンロード中... — 画像の一括取り込みの状態 — 引数: imported (int), total (int)
        static func imageImportProgress(imported: Int, total: Int) -> LocalizedStringResource {
            LocalizedStringResource("models.image_import.progress", defaultValue: "\(String(imported))/\(String(total)) ダウンロード中...", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ユニット — 画像の一括取り込みの対象の種類
        static var imageImportUnit: LocalizedStringResource {
            LocalizedStringResource("models.image_import.unit", defaultValue: "ユニット", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {length} / {max}文字 — 入力欄の下の文字数 — 引数: length (int), max (int)
        static func inputCounter(length: Int, max: Int) -> LocalizedStringResource {
            LocalizedStringResource("models.input.counter", defaultValue: "\(String(length)) / \(String(max))文字", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全角空白でくっつける — 歌詞の 2 行をつなぐときのメニュー
        static var lyricJoinerFull: LocalizedStringResource {
            LocalizedStringResource("models.lyric_joiner.full", defaultValue: "全角空白でくっつける", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 半角空白でくっつける — 歌詞の 2 行をつなぐときのメニュー
        static var lyricJoinerHalf: LocalizedStringResource {
            LocalizedStringResource("models.lyric_joiner.half", defaultValue: "半角空白でくっつける", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 空白なしでくっつける — 歌詞の 2 行をつなぐときのメニュー
        static var lyricJoinerNone: LocalizedStringResource {
            LocalizedStringResource("models.lyric_joiner.none", defaultValue: "空白なしでくっつける", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞サイト・他サービスからの転載 — 歌詞を報告する理由
        static var lyricsReportCopied: LocalizedStringResource {
            LocalizedStringResource("models.lyrics_report.copied", defaultValue: "歌詞サイト・他サービスからの転載", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// その他 — 歌詞を報告する理由
        static var lyricsReportOther: LocalizedStringResource {
            LocalizedStringResource("models.lyrics_report.other", defaultValue: "その他", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 権利者としての削除の求め — 歌詞を報告する理由
        static var lyricsReportRights: LocalizedStringResource {
            LocalizedStringResource("models.lyrics_report.rights", defaultValue: "権利者としての削除の求め", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞の誤り — 歌詞を報告する理由
        static var lyricsReportWrong: LocalizedStringResource {
            LocalizedStringResource("models.lyrics_report.wrong", defaultValue: "歌詞の誤り", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 申込 — チケットの申込の記録
        static var markApplication: LocalizedStringResource {
            LocalizedStringResource("models.mark.application", defaultValue: "申込", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 参加 — 自分の記録の印
        static var markAttended: LocalizedStringResource {
            LocalizedStringResource("models.mark.attended", defaultValue: "参加", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 回収済 — 自分の記録の印
        static var markCollected: LocalizedStringResource {
            LocalizedStringResource("models.mark.collected", defaultValue: "回収済", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// お気に入り — 自分の記録の印
        static var markFavorite: LocalizedStringResource {
            LocalizedStringResource("models.mark.favorite", defaultValue: "お気に入り", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 折ったサイリウム — 自分の記録の印
        static var markGlowsticks: LocalizedStringResource {
            LocalizedStringResource("models.mark.glowsticks", defaultValue: "折ったサイリウム", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ここ好き — 歌詞の好きな行に付ける印
        static var markLyricLikes: LocalizedStringResource {
            LocalizedStringResource("models.mark.lyric_likes", defaultValue: "ここ好き", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 習熟度 — 自分の記録の印
        static var markMastery: LocalizedStringResource {
            LocalizedStringResource("models.mark.mastery", defaultValue: "習熟度", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// メモ — 自分の記録の印
        static var markNote: LocalizedStringResource {
            LocalizedStringResource("models.mark.note", defaultValue: "メモ", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 所有 — 自分の記録の印
        static var markOwned: LocalizedStringResource {
            LocalizedStringResource("models.mark.owned", defaultValue: "所有", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 座席 — 自分の記録の印
        static var markSeat: LocalizedStringResource {
            LocalizedStringResource("models.mark.seat", defaultValue: "座席", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 視聴 — 自分の記録の印 (アーカイブ・円盤などであとから見た)
        static var markWatched: LocalizedStringResource {
            LocalizedStringResource("models.mark.watched", defaultValue: "視聴", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 聞いた — 習熟度の段の名前 (4 文字以内)
        static var masteryHeard: LocalizedStringResource {
            LocalizedStringResource("models.mastery.heard", defaultValue: "聞いた", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 覚えた — 習熟度の段の名前 (4 文字以内)
        static var masteryLearned: LocalizedStringResource {
            LocalizedStringResource("models.mastery.learned", defaultValue: "覚えた", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// だいたい — 習熟度の段の名前 (4 文字以内)
        static var masteryMostly: LocalizedStringResource {
            LocalizedStringResource("models.mastery.mostly", defaultValue: "だいたい", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 完璧 — 習熟度の段の名前 (4 文字以内)
        static var masteryPerfect: LocalizedStringResource {
            LocalizedStringResource("models.mastery.perfect", defaultValue: "完璧", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {steps}段 — 習熟度の段数を選ぶボタン — 引数: steps (int)
        static func masteryPreset(steps: Int) -> LocalizedStringResource {
            LocalizedStringResource("models.mastery.preset", defaultValue: "\(String(steps))段", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 未設定 — 習熟度の段が付いていない
        static var masteryUnset: LocalizedStringResource {
            LocalizedStringResource("models.mastery.unset", defaultValue: "未設定", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 第{rank}位 — お題の順位 — 引数: rank (int)
        static func pollRankPlace(rank: Int) -> LocalizedStringResource {
            LocalizedStringResource("models.poll_rank.place", defaultValue: "第\(String(rank))位", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 優勝 — お題の順位
        static var pollRankWinner: LocalizedStringResource {
            LocalizedStringResource("models.poll_rank.winner", defaultValue: "優勝", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 作成日順 — お題の一覧の並び
        static var pollSortCreated: LocalizedStringResource {
            LocalizedStringResource("models.poll_sort.created", defaultValue: "作成日順", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 締切日順 — お題の一覧の並び
        static var pollSortDeadline: LocalizedStringResource {
            LocalizedStringResource("models.poll_sort.deadline", defaultValue: "締切日順", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 急上昇 — お題の一覧の並び。この 2 日で投票した人が多い順
        static var pollSortHot: LocalizedStringResource {
            LocalizedStringResource("models.poll_sort.hot", defaultValue: "急上昇", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 票数順 — お題の一覧の並び
        static var pollSortVotes: LocalizedStringResource {
            LocalizedStringResource("models.poll_sort.votes", defaultValue: "票数順", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 失敗: {detail} — マイページの診断の「reseed 結果」 — 引数: detail (string)
        static func reseedFailed(detail: String) -> LocalizedStringResource {
            LocalizedStringResource("models.reseed.failed", defaultValue: "失敗: \(detail)", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 未実行 — マイページの診断の「reseed 結果」
        static var reseedNone: LocalizedStringResource {
            LocalizedStringResource("models.reseed.none", defaultValue: "未実行", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// スキップ (revert 済み) — 編集の差戻しの結果
        static var revertAlready: LocalizedStringResource {
            LocalizedStringResource("models.revert.already", defaultValue: "スキップ (revert 済み)", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// スキップ (後続編集あり) — 編集の差戻しの結果
        static var revertConflict: LocalizedStringResource {
            LocalizedStringResource("models.revert.conflict", defaultValue: "スキップ (後続編集あり)", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 失敗 — 編集の差戻しの結果
        static var revertFailed: LocalizedStringResource {
            LocalizedStringResource("models.revert.failed", defaultValue: "失敗", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 権限なし — 編集の差戻しの結果
        static var revertForbidden: LocalizedStringResource {
            LocalizedStringResource("models.revert.forbidden", defaultValue: "権限なし", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 未適用 — 編集の差戻しの結果
        static var revertNotApplied: LocalizedStringResource {
            LocalizedStringResource("models.revert.not_applied", defaultValue: "未適用", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 対象なし — 編集の差戻しの結果
        static var revertNotFound: LocalizedStringResource {
            LocalizedStringResource("models.revert.not_found", defaultValue: "対象なし", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 巻き戻し済み — 編集の差戻しの結果
        static var revertReverted: LocalizedStringResource {
            LocalizedStringResource("models.revert.reverted", defaultValue: "巻き戻し済み", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {cds}枚 / {songs}曲 — CD シリーズの枚数と曲数 — 引数: cds (int), songs (int)
        static func seriesCounts(cds: Int, songs: Int) -> LocalizedStringResource {
            LocalizedStringResource("models.series.counts", defaultValue: "\(String(cds))枚 / \(String(songs))曲", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 現地回収回数順 — 曲の並び
        static var songSortCollectedCount: LocalizedStringResource {
            LocalizedStringResource("models.song_sort.collected_count", defaultValue: "現地回収回数順", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 回収率順 — 曲の並び
        static var songSortCollectedRate: LocalizedStringResource {
            LocalizedStringResource("models.song_sort.collected_rate", defaultValue: "回収率順", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 披露回数順 — 曲を選ぶ画面の並び
        static var songSortPerformances: LocalizedStringResource {
            LocalizedStringResource("models.song_sort.performances", defaultValue: "披露回数順", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// リリース日順 — 曲を選ぶ画面の並び
        static var songSortReleaseDate: LocalizedStringResource {
            LocalizedStringResource("models.song_sort.release_date", defaultValue: "リリース日順", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全件再同期が必要です — データの同期の状態
        static var syncFullResyncNeeded: LocalizedStringResource {
            LocalizedStringResource("models.sync.full_resync_needed", defaultValue: "全件再同期が必要です", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 待機中 — データの同期の状態
        static var syncIdle: LocalizedStringResource {
            LocalizedStringResource("models.sync.idle", defaultValue: "待機中", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 最終同期: {date} — データの同期の状態 — 引数: date (string)
        static func syncLast(date: String) -> LocalizedStringResource {
            LocalizedStringResource("models.sync.last", defaultValue: "最終同期: \(date)", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name}を同期中… — データの同期の状態。name はコアが返す種類の名前 — 引数: name (core)
        static func syncRunning(name: String) -> LocalizedStringResource {
            LocalizedStringResource("models.sync.running", defaultValue: "\(name)を同期中…", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アーカイブ終了 — 配信アーカイブを見られる最後の日
        static var ticketDateArchiveEnd: LocalizedStringResource {
            LocalizedStringResource("models.ticket_date.archive_end", defaultValue: "アーカイブ終了", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブ — 年表の段の名前
        static var timelineLaneLive: LocalizedStringResource {
            LocalizedStringResource("models.timeline_lane.live", defaultValue: "ライブ", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 節目 — 年表の段の名前 (サービス開始・アニメ放送など)
        static var timelineLaneMilestone: LocalizedStringResource {
            LocalizedStringResource("models.timeline_lane.milestone", defaultValue: "節目", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 楽曲 — 年表の段の名前
        static var timelineLaneMusic: LocalizedStringResource {
            LocalizedStringResource("models.timeline_lane.music", defaultValue: "楽曲", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// その他 — 年表の段の名前 (リリイベ・ラジオ・配信番組など)
        static var timelineLaneOther: LocalizedStringResource {
            LocalizedStringResource("models.timeline_lane.other", defaultValue: "その他", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// マイタグの追加 — 書き込みに失敗した操作の名前
        static var writeAddTag: LocalizedStringResource {
            LocalizedStringResource("models.write.add_tag", defaultValue: "マイタグの追加", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// マイタグの削除 — 書き込みに失敗した操作の名前
        static var writeRemoveTag: LocalizedStringResource {
            LocalizedStringResource("models.write.remove_tag", defaultValue: "マイタグの削除", table: "Models", locale: L10n.locale, bundle: L10n.bundle)
        }
    }
}
