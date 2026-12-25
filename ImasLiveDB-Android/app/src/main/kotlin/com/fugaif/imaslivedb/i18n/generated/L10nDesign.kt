// 生成物: i18n/catalog/design.json → python3 tools/i18n/i18n.py generate。手で直さない。
package com.fugaif.imaslivedb.i18n.generated

import com.fugaif.imaslivedb.R
import com.fugaif.imaslivedb.i18n.DisplayText

/** i18n/catalog/design.json の文言。L10n.Design から引く (iOS の L10n.Design と同じ名前)。 */
object L10nDesign {
    /** {name} 欠席 — その公演に出ていない人 — 引数: name (string) */
    fun absentA11y(name: String): DisplayText = DisplayText.Res(R.string.design_absent_a11y, listOf(name))
    /** すべて — 絞り込みなし */
    val all: DisplayText get() = DisplayText.Res(R.string.design_all)
    /** すべてのブランド — ブランドの絞り込みの行 */
    val allBrands: DisplayText get() = DisplayText.Res(R.string.design_all_brands)
    /** 桁が多すぎます — 金額の欄のエラー */
    val amountTooLarge: DisplayText get() = DisplayText.Res(R.string.design_amount_too_large)
    /** {count} 件 — ボタンの右上の札の数の読み上げ — 引数: count (count) */
    fun badgeCountA11y(count: Int): DisplayText = DisplayText.Plural(R.plurals.design_badge_count_a11y, count, listOf(count))
    /** このブランドのアイドルを見る — 共通の部品 */
    val brandOpenIdolsA11y: DisplayText get() = DisplayText.Res(R.string.design_brand_open_idols_a11y)
    /** 上の階層 — パンくずの読み上げ */
    val breadcrumbA11y: DisplayText get() = DisplayText.Res(R.string.design_breadcrumb_a11y)
    /** 処理中 — ボタンの処理が終わるのを待つ間の読み上げ */
    val buttonLoadingA11y: DisplayText get() = DisplayText.Res(R.string.design_button_loading_a11y)
    /** コール {text} — 歌詞のコールの読み上げ — 引数: text (string) */
    fun callA11y(text: String): DisplayText = DisplayText.Res(R.string.design_call_a11y, listOf(text))
    /** {label} 歌に被せる — コール表の凡例。歌に被せるコールの印の説明 — 引数: label (string) */
    fun callOverLegend(label: String): DisplayText = DisplayText.Res(R.string.design_call_over_legend, listOf(label))
    /** {from}から{to}へは「{value}」 — 2 人の呼び方 — 引数: from (string), to (string), value (string) */
    fun callNameToA11y(from: String, to: String, value: String): DisplayText = DisplayText.Res(R.string.design_call_name_to_a11y, listOf(from, to, value))
    /** {from}から{to}への呼び方は未登録 — 2 人の呼び方 — 引数: from (string), to (string) */
    fun callNameUnregisteredA11y(from: String, to: String): DisplayText = DisplayText.Res(R.string.design_call_name_unregistered_a11y, listOf(from, to))
    /** カメラ — 共通の部品 */
    val cameraA11y: DisplayText get() = DisplayText.Res(R.string.design_camera_a11y)
    /** 裏 — 名刺の裏 */
    val cardBack: DisplayText get() = DisplayText.Res(R.string.design_card_back)
    /** {name}の名刺の裏 — 共通の部品 — 引数: name (string) */
    fun cardBackOfA11y(name: String): DisplayText = DisplayText.Res(R.string.design_card_back_of_a11y, listOf(name))
    /** 名刺のデザイン — 共通の部品 */
    val cardDesignA11y: DisplayText get() = DisplayText.Res(R.string.design_card_design_a11y)
    /** {name}の名刺の画像 — 共通の部品 — 引数: name (string) */
    fun cardFaceA11y(name: String): DisplayText = DisplayText.Res(R.string.design_card_face_a11y, listOf(name))
    /** {name}の名刺の画像の裏 — 共通の部品 — 引数: name (string) */
    fun cardFaceBackA11y(name: String): DisplayText = DisplayText.Res(R.string.design_card_face_back_a11y, listOf(name))
    /** 押すと裏を見せます — 共通の部品 */
    val cardFlipBackA11y: DisplayText get() = DisplayText.Res(R.string.design_card_flip_back_a11y)
    /** 押すと表を見せます — 共通の部品 */
    val cardFlipFrontA11y: DisplayText get() = DisplayText.Res(R.string.design_card_flip_front_a11y)
    /** 表 — 名刺の表 */
    val cardFront: DisplayText get() = DisplayText.Res(R.string.design_card_front)
    /** 写真あり — 共通の部品 */
    val cardHasPhotoA11y: DisplayText get() = DisplayText.Res(R.string.design_card_has_photo_a11y)
    /** 名刺の画像 — 共通の部品 */
    val cardImageA11y: DisplayText get() = DisplayText.Res(R.string.design_card_image_a11y)
    /** リンク — 名刺の SNS などのリンクの見出し */
    val cardLinks: DisplayText get() = DisplayText.Res(R.string.design_card_links)
    /** ひとこと — 名刺の自己紹介の見出し */
    val cardMessage: DisplayText get() = DisplayText.Res(R.string.design_card_message)
    /** {name}の名刺 — 共通の部品 — 引数: name (string) */
    fun cardOfA11y(name: String): DisplayText = DisplayText.Res(R.string.design_card_of_a11y, listOf(name))
    /** 担当 {names} — 共通の部品 — 引数: names (string) */
    fun cardOshiNamesA11y(names: String): DisplayText = DisplayText.Res(R.string.design_card_oshi_names_a11y, listOf(names))
    /** 名刺の QR コード — 共通の部品 */
    val cardOwnQrA11y: DisplayText get() = DisplayText.Res(R.string.design_card_own_qr_a11y)
    /** 名刺の写真 — 共通の部品 */
    val cardPhotoA11y: DisplayText get() = DisplayText.Res(R.string.design_card_photo_a11y)
    /** {name}の写真 — 共通の部品 — 引数: name (string) */
    fun cardPhotoOfA11y(name: String): DisplayText = DisplayText.Res(R.string.design_card_photo_of_a11y, listOf(name))
    /** 名刺の写真の位置。引いて動かし、2 本の指で広げます — 名刺の写真の切り抜きの枠の読み上げ */
    val cardPhotoPositionGuideA11y: DisplayText get() = DisplayText.Res(R.string.design_card_photo_position_guide_a11y)
    /** 広げる — 名刺の写真を拡大する操作の読み上げ */
    val cardPhotoZoomInA11y: DisplayText get() = DisplayText.Res(R.string.design_card_photo_zoom_in_a11y)
    /** 縮める — 名刺の写真を縮小する操作の読み上げ */
    val cardPhotoZoomOutA11y: DisplayText get() = DisplayText.Res(R.string.design_card_photo_zoom_out_a11y)
    /** 画像を選ぶ — 共通の部品 */
    val cardPickImage: DisplayText get() = DisplayText.Res(R.string.design_card_pick_image)
    /** 交換用の QR コード — 共通の部品 */
    val cardQrA11y: DisplayText get() = DisplayText.Res(R.string.design_card_qr_a11y)
    /** 読み取るとアプリの名刺入れに入ります。アプリが無ければ Web で開きます。 — P名刺の裏の QR の説明 */
    val cardQrNote: DisplayText get() = DisplayText.Res(R.string.design_card_qr_note)
    /** 担当被り — 名刺の相手と担当アイドルが同じ */
    val cardSharedPick: DisplayText get() = DisplayText.Res(R.string.design_card_shared_pick)
    /** 裏を見せる — 名刺を裏返す操作の読み上げ */
    val cardShowBackA11y: DisplayText get() = DisplayText.Res(R.string.design_card_show_back_a11y)
    /** 表を見せる — 名刺を裏返す操作の読み上げ */
    val cardShowFrontA11y: DisplayText get() = DisplayText.Res(R.string.design_card_show_front_a11y)
    /** 参加公演 — P名刺の裏の数字の見出し */
    val cardShows: DisplayText get() = DisplayText.Res(R.string.design_card_shows)
    /** 参加公演 {number} — 共通の部品 — 引数: number (int) */
    fun cardShowsA11y(number: Int): DisplayText = DisplayText.Res(R.string.design_card_shows_a11y, listOf(number))
    /** {year}年就任 — P名刺の縦書きのデザインに刷る、プロデューサーになった年。ja は漢数字、ほかの言語は算用数字 — 引数: year (string) */
    fun cardSinceVertical(year: String): DisplayText = DisplayText.Res(R.string.design_card_since_vertical, listOf(year))
    /** 回収曲 — P名刺の裏の数字の見出し */
    val cardSongs: DisplayText get() = DisplayText.Res(R.string.design_card_songs)
    /** 回収曲 {number} — 共通の部品 — 引数: number (int) */
    fun cardSongsA11y(number: Int): DisplayText = DisplayText.Res(R.string.design_card_songs_a11y, listOf(number))
    /** 称号 {title} {rarity} — P名刺に付けた称号。rarity は SR など — 引数: title (string), rarity (string) */
    fun cardTitleA11y(title: String, rarity: String): DisplayText = DisplayText.Res(R.string.design_card_title_a11y, listOf(title, rarity))
    /** 字数 {counter} — counter は「12/200」 — 引数: counter (string) */
    fun charCountA11y(counter: String): DisplayText = DisplayText.Res(R.string.design_char_count_a11y, listOf(counter))
    /** 添えた画像 — 共通の部品 */
    val chatAttachedImageA11y: DisplayText get() = DisplayText.Res(R.string.design_chat_attached_image_a11y)
    /** 描いてもらった画像 — チャットで描いてもらった画像の読み上げ */
    val chatGeneratedImageA11y: DisplayText get() = DisplayText.Res(R.string.design_chat_generated_image_a11y)
    /** 画像を外す — 送る前に添えた画像を外す */
    val chatRemoveImageA11y: DisplayText get() = DisplayText.Res(R.string.design_chat_remove_image_a11y)
    /** 保存・共有 — 画像の下のボタン */
    val chatSaveShare: DisplayText get() = DisplayText.Res(R.string.design_chat_save_share)
    /** 送る — チャットを送るボタンの読み上げ */
    val chatSendA11y: DisplayText get() = DisplayText.Res(R.string.design_chat_send_a11y)
    /** 止める — 返事を作るのを止めるボタンの読み上げ */
    val chatStopA11y: DisplayText get() = DisplayText.Res(R.string.design_chat_stop_a11y)
    /** {label} を解除 — 選んだ条件のチップの × の読み上げ — 引数: label (string) */
    fun chipClearA11y(label: String): DisplayText = DisplayText.Res(R.string.design_chip_clear_a11y, listOf(label))
    /** {name} を外す — 選んだ条件の札を外す — 引数: name (string) */
    fun chipRemoveA11y(name: String): DisplayText = DisplayText.Res(R.string.design_chip_remove_a11y, listOf(name))
    /** 入力を消す — 共通の部品 */
    val clearInputA11y: DisplayText get() = DisplayText.Res(R.string.design_clear_input_a11y)
    /** 畳む — 共通の部品 */
    val collapseA11y: DisplayText get() = DisplayText.Res(R.string.design_collapse_a11y)
    /** 畳んでいる — 開閉する行の状態の読み上げ */
    val collapsedA11y: DisplayText get() = DisplayText.Res(R.string.design_collapsed_a11y)
    /** カラー: {name} — 色の見本の読み上げ — 引数: name (string) */
    fun colorA11y(name: String): DisplayText = DisplayText.Res(R.string.design_color_a11y, listOf(name))
    /** 色なし — 共通の部品 */
    val colorNoneA11y: DisplayText get() = DisplayText.Res(R.string.design_color_none_a11y)
    /** コメント — 共通の部品 */
    val commentA11y: DisplayText get() = DisplayText.Res(R.string.design_comment_a11y)
    /** {name}を外す — 検索の条件の札の読み上げ (種類・名前・添え字を空白でつないだもの) — 引数: name (string) */
    fun conditionRemoveNameA11y(name: String): DisplayText = DisplayText.Res(R.string.design_condition_remove_name_a11y, listOf(name))
    /** コピー済み — 共通の部品 */
    val copied: DisplayText get() = DisplayText.Res(R.string.design_copied)
    /** コピー — 共通の部品 */
    val copy: DisplayText get() = DisplayText.Res(R.string.design_copy)
    /** {corner}の角 — corner は「左上」など — 引数: corner (string) */
    fun cornerA11y(corner: String): DisplayText = DisplayText.Res(R.string.design_corner_a11y, listOf(corner))
    /** 左下 — 紙の名刺の写真の角 */
    val cornerBottomLeft: DisplayText get() = DisplayText.Res(R.string.design_corner_bottom_left)
    /** 右下 — 紙の名刺の写真の角 */
    val cornerBottomRight: DisplayText get() = DisplayText.Res(R.string.design_corner_bottom_right)
    /** 内側へ寄せる — 名刺の紙の角のつまみを動かす操作の読み上げ */
    val cornerNudgeInA11y: DisplayText get() = DisplayText.Res(R.string.design_corner_nudge_in_a11y)
    /** 外へ広げる — 名刺の紙の角のつまみを動かす操作の読み上げ */
    val cornerNudgeOutA11y: DisplayText get() = DisplayText.Res(R.string.design_corner_nudge_out_a11y)
    /** 左上 — 紙の名刺の写真の角 */
    val cornerTopLeft: DisplayText get() = DisplayText.Res(R.string.design_corner_top_left)
    /** 右上 — 紙の名刺の写真の角 */
    val cornerTopRight: DisplayText get() = DisplayText.Res(R.string.design_corner_top_right)
    /** あと — チケットの半券。下に日数と「DAYS」が付く */
    val countdownPrefix: DisplayText get() = DisplayText.Res(R.string.design_countdown_prefix)
    /** 削除 — 消す確認のボタン */
    val delete: DisplayText get() = DisplayText.Res(R.string.design_delete)
    /** 変更を破棄 — 共通の部品 */
    val discardConfirm: DisplayText get() = DisplayText.Res(R.string.design_discard_confirm)
    /** 編集を続ける — 共通の部品 */
    val discardKeep: DisplayText get() = DisplayText.Res(R.string.design_discard_keep)
    /** 変更を破棄しますか？ — 共通の部品 */
    val discardTitle: DisplayText get() = DisplayText.Res(R.string.design_discard_title)
    /** ライブのバナー — 共通の部品 */
    val eventBannerA11y: DisplayText get() = DisplayText.Res(R.string.design_event_banner_a11y)
    /** 開く — 開閉する行を開く操作の読み上げ (畳む と対) */
    val expandA11y: DisplayText get() = DisplayText.Res(R.string.design_expand_a11y)
    /** 開いている — 開閉する行の状態の読み上げ */
    val expandedA11y: DisplayText get() = DisplayText.Res(R.string.design_expanded_a11y)
    /** お気に入りを外す — 共通の部品 */
    val favoriteOffA11y: DisplayText get() = DisplayText.Res(R.string.design_favorite_off_a11y)
    /** お気に入りに入れる — 共通の部品 */
    val favoriteOnA11y: DisplayText get() = DisplayText.Res(R.string.design_favorite_on_a11y)
    /** 絞り込みを解除 — 絞り込みの欄の × の読み上げ */
    val filterClearA11y: DisplayText get() = DisplayText.Res(R.string.design_filter_clear_a11y)
    /** すべて解除 — 効いている条件を全部外す */
    val filterClearAll: DisplayText get() = DisplayText.Res(R.string.design_filter_clear_all)
    /** 絞り込み {title} — 見出しの右の絞り込みのメニューの読み上げ。title は今の値 — 引数: title (string) */
    fun filterMenuA11y(title: String): DisplayText = DisplayText.Res(R.string.design_filter_menu_a11y, listOf(title))
    /** リセット — 絞り込みの条件を全部外すボタン */
    val filterReset: DisplayText get() = DisplayText.Res(R.string.design_filter_reset)
    /** フィルタ — 絞り込みシートの題 */
    val filterTitle: DisplayText get() = DisplayText.Res(R.string.design_filter_title)
    /** 予想する — この曲をセトリの予想に入れるボタン */
    val forecastVote: DisplayText get() = DisplayText.Res(R.string.design_forecast_vote)
    /** 予想した — 自分が予想に入れた曲 */
    val forecastVoted: DisplayText get() = DisplayText.Res(R.string.design_forecast_voted)
    /** もう1回 — ガチャをもう 1 回引くボタン */
    val gachaAgain: DisplayText get() = DisplayText.Res(R.string.design_gacha_again)
    /** もう{count}回 — ガチャをもう 10 回引くボタン — 引数: count (count) */
    fun gachaAgainCount(count: Int): DisplayText = DisplayText.Plural(R.plurals.design_gacha_again_count, count, listOf(count))
    /** 持っている — ガチャのポイントの残り。下に「120pt」 */
    val gachaBalance: DisplayText get() = DisplayText.Res(R.string.design_gacha_balance)
    /** {number}枚目をめくる — 共通の部品 — 引数: number (int) */
    fun gachaFlipA11y(number: Int): DisplayText = DisplayText.Res(R.string.design_gacha_flip_a11y, listOf(number))
    /** {title} {rarity} — 称号の一覧の行の読み上げ (名刺に付けていないとき) — 引数: title (string), rarity (string) */
    fun gachaRowA11y(title: String, rarity: String): DisplayText = DisplayText.Res(R.string.design_gacha_row_a11y, listOf(title, rarity))
    /** 称号 — ガチャで当てた称号の数 */
    val gachaTitles: DisplayText get() = DisplayText.Res(R.string.design_gacha_titles)
    /** 今日 — 今日もらったポイント。下に「20/50」 */
    val gachaToday: DisplayText get() = DisplayText.Res(R.string.design_gacha_today)
    /** 名刺に付ける — 称号を名刺に付けるボタン */
    val gachaWear: DisplayText get() = DisplayText.Res(R.string.design_gacha_wear)
    /** 名刺 — 名刺に付けている称号の札 */
    val gachaWorn: DisplayText get() = DisplayText.Res(R.string.design_gacha_worn)
    /** {title} {rarity} 名刺に付けている — 称号の行の読み上げ。rarity は SR など — 引数: title (string), rarity (string) */
    fun gachaWornRowA11y(title: String, rarity: String): DisplayText = DisplayText.Res(R.string.design_gacha_worn_row_a11y, listOf(title, rarity))
    /** Good を取り消す — 公演の曲に付けた Good */
    val goodOffA11y: DisplayText get() = DisplayText.Res(R.string.design_good_off_a11y)
    /** この曲が良かった — 公演の曲に Good を付ける */
    val goodOnA11y: DisplayText get() = DisplayText.Res(R.string.design_good_on_a11y)
    /** 答えの曲は… — 共通の部品 */
    val guessAnswerIs: DisplayText get() = DisplayText.Res(R.string.design_guess_answer_is)
    /** {count} 曲答えました — 共通の部品 — 引数: count (count) */
    fun guessAnswered(count: Int): DisplayText = DisplayText.Plural(R.plurals.design_guess_answered, count, listOf(count))
    /** ブランド — 曲当ての手がかり */
    val guessBrand: DisplayText get() = DisplayText.Res(R.string.design_guess_brand)
    /** 作曲 — 曲当ての手がかり */
    val guessComposer: DisplayText get() = DisplayText.Res(R.string.design_guess_composer)
    /** 正解 — 共通の部品 */
    val guessCorrect: DisplayText get() = DisplayText.Res(R.string.design_guess_correct)
    /** {title} 正解 — 曲当ての回答の行の読み上げ。title は答えた曲 — 引数: title (string) */
    fun guessCorrectTitleA11y(title: String): DisplayText = DisplayText.Res(R.string.design_guess_correct_title_a11y, listOf(title))
    /** 候補を数えています — 共通の部品 */
    val guessCountingA11y: DisplayText get() = DisplayText.Res(R.string.design_guess_counting_a11y)
    /** 正解はもっと前 — 正解の曲の初出年は、答えた曲より前 */
    val guessEarlier: DisplayText get() = DisplayText.Res(R.string.design_guess_earlier)
    /** 正解はもっと後 — 正解の曲の初出年は、答えた曲より後 */
    val guessLater: DisplayText get() = DisplayText.Res(R.string.design_guess_later)
    /** 作詞 — 曲当ての手がかり */
    val guessLyricist: DisplayText get() = DisplayText.Res(R.string.design_guess_lyricist)
    /** 一致 — 共通の部品 */
    val guessMatchA11y: DisplayText get() = DisplayText.Res(R.string.design_guess_match_a11y)
    /** 不一致 — 共通の部品 */
    val guessMissA11y: DisplayText get() = DisplayText.Res(R.string.design_guess_miss_a11y)
    /** 回数の上限はありません — 共通の部品 */
    val guessNoLimit: DisplayText get() = DisplayText.Res(R.string.design_guess_no_limit)
    /** 一部一致 — 共通の部品 */
    val guessPartialA11y: DisplayText get() = DisplayText.Res(R.string.design_guess_partial_a11y)
    /** 残り — 条件に合う曲の残り。下に「123 曲」 */
    val guessRemaining: DisplayText get() = DisplayText.Res(R.string.design_guess_remaining)
    /** 候補は残り{number}曲 — 共通の部品 — 引数: number (int) */
    fun guessRemainingA11y(number: Int): DisplayText = DisplayText.Res(R.string.design_guess_remaining_a11y, listOf(number))
    /** {title}。{clues} — 曲当ての盤面の 1 行の読み上げ — 引数: title (string), clues (string) */
    fun guessRowA11y(title: String, clues: String): DisplayText = DisplayText.Res(R.string.design_guess_row_a11y, listOf(title, clues))
    /** 結果をシェア — 共通の部品 */
    val guessShareA11y: DisplayText get() = DisplayText.Res(R.string.design_guess_share_a11y)
    /** 歌唱 — 曲当ての手がかり */
    val guessSingers: DisplayText get() = DisplayText.Res(R.string.design_guess_singers)
    /** あと {count} 回 — 答えられる残りの回数 — 引数: count (count) */
    fun guessTurnsLeft(count: Int): DisplayText = DisplayText.Plural(R.plurals.design_guess_turns_left, count, listOf(count))
    /** 情報なし — 共通の部品 */
    val guessUnknownA11y: DisplayText get() = DisplayText.Res(R.string.design_guess_unknown_a11y)
    /** 初出年 — 曲当ての手がかり (その曲が最初に出た年) */
    val guessYear: DisplayText get() = DisplayText.Res(R.string.design_guess_year)
    /** ここ — 使い方の図で、押す所や入れる所に付ける札 */
    val howToHere: DisplayText get() = DisplayText.Res(R.string.design_how_to_here)
    /** 使わない — 使い方の図で、使わない欄に付ける札 */
    val howToUnused: DisplayText get() = DisplayText.Res(R.string.design_how_to_unused)
    /** ♥ を付ける — 共通の部品 */
    val likeAddA11y: DisplayText get() = DisplayText.Res(R.string.design_like_add_a11y)
    /** ♥ を外す — 共通の部品 */
    val likeRemoveA11y: DisplayText get() = DisplayText.Res(R.string.design_like_remove_a11y)
    /** ♥ を外す {number} — number は ♥ の数 — 引数: number (int) */
    fun likeRemoveCountA11y(number: Int): DisplayText = DisplayText.Res(R.string.design_like_remove_count_a11y, listOf(number))
    /** もう一度 — 読み込みをやり直すボタン */
    val loadFailedAction: DisplayText get() = DisplayText.Res(R.string.design_load_failed_action)
    /** 通信状況を確かめて、もう一度試してください。 — 共通の部品 */
    val loadFailedMessage: DisplayText get() = DisplayText.Res(R.string.design_load_failed_message)
    /** 読み込めませんでした — 共通の部品 */
    val loadFailedTitle: DisplayText get() = DisplayText.Res(R.string.design_load_failed_title)
    /** {value}のアイドル — value は髪型など見た目の特徴 — 引数: value (string) */
    fun lookIdolsA11y(value: String): DisplayText = DisplayText.Res(R.string.design_look_idols_a11y, listOf(value))
    /** {time} から — 歌詞の行の歌い出しの時刻 — 引数: time (string) */
    fun lyricFromA11y(time: String): DisplayText = DisplayText.Res(R.string.design_lyric_from_a11y, listOf(time))
    /** 時刻なし — 共通の部品 */
    val lyricNoTimeA11y: DisplayText get() = DisplayText.Res(R.string.design_lyric_no_time_a11y)
    /** 選んだ歌詞の共有 — 共通の部品 */
    val lyricShareA11y: DisplayText get() = DisplayText.Res(R.string.design_lyric_share_a11y)
    /** 選択を解除 — 共通の部品 */
    val lyricShareClearA11y: DisplayText get() = DisplayText.Res(R.string.design_lyric_share_clear_a11y)
    /** リンクをコピーしました — 共通の部品 */
    val lyricShareCopied: DisplayText get() = DisplayText.Res(R.string.design_lyric_share_copied)
    /** この部分へのリンクをコピー — 共通の部品 */
    val lyricShareCopyA11y: DisplayText get() = DisplayText.Res(R.string.design_lyric_share_copy_a11y)
    /** この部分へのリンク — 共通の部品 */
    val lyricShareNote: DisplayText get() = DisplayText.Res(R.string.design_lyric_share_note)
    /** この部分へのリンクを共有 — 共通の部品 */
    val lyricShareShareA11y: DisplayText get() = DisplayText.Res(R.string.design_lyric_share_share_a11y)
    /** {label}、{count} 人 — 担当・お気に入りのボタンの読み上げ (みんなが付けた数つき) — 引数: label (string), count (int) */
    fun markCountA11y(label: String, count: Int): DisplayText = DisplayText.Res(R.string.design_mark_count_a11y, listOf(label, count))
    /** お気に入りから外す — 共通の部品 */
    val markFavoriteOffA11y: DisplayText get() = DisplayText.Res(R.string.design_mark_favorite_off_a11y)
    /** お気に入りにする — 共通の部品 */
    val markFavoriteOnA11y: DisplayText get() = DisplayText.Res(R.string.design_mark_favorite_on_a11y)
    /** 所有から外す — 共通の部品 */
    val markOwnedOffA11y: DisplayText get() = DisplayText.Res(R.string.design_mark_owned_off_a11y)
    /** 所有を記録 — 共通の部品 */
    val markOwnedOnA11y: DisplayText get() = DisplayText.Res(R.string.design_mark_owned_on_a11y)
    /** 担当に追加 — 担当のボタンの読み上げ */
    val markPickAddA11y: DisplayText get() = DisplayText.Res(R.string.design_mark_pick_add_a11y)
    /** 担当解除 — 担当のボタンの読み上げ */
    val markPickReleaseA11y: DisplayText get() = DisplayText.Res(R.string.design_mark_pick_release_a11y)
    /** メニューを閉じる — 共通の部品 */
    val meCloseMenuA11y: DisplayText get() = DisplayText.Res(R.string.design_me_close_menu_a11y)
    /** 切り抜く範囲 — 共通の部品 */
    val meCropA11y: DisplayText get() = DisplayText.Res(R.string.design_me_crop_a11y)
    /** サインインしていません — 共通の部品 */
    val meSignedOutA11y: DisplayText get() = DisplayText.Res(R.string.design_me_signed_out_a11y)
    /** {title}を試聴 — 共通の部品 — 引数: title (string) */
    fun mediaPreviewA11y(title: String): DisplayText = DisplayText.Res(R.string.design_media_preview_a11y, listOf(title))
    /** 消す — 入力した文字を消す */
    val memoClearA11y: DisplayText get() = DisplayText.Res(R.string.design_memo_clear_a11y)
    /** 中央寄せ — 共通の部品 */
    val noteAlignCenter: DisplayText get() = DisplayText.Res(R.string.design_note_align_center)
    /** 左寄せ — 共通の部品 */
    val noteAlignLeft: DisplayText get() = DisplayText.Res(R.string.design_note_align_left)
    /** 右寄せ — 共通の部品 */
    val noteAlignRight: DisplayText get() = DisplayText.Res(R.string.design_note_align_right)
    /** 書く画面に戻る — ブログのプレビューから編集に戻るボタン */
    val noteBackToEditA11y: DisplayText get() = DisplayText.Res(R.string.design_note_back_to_edit_a11y)
    /** 本文 — 共通の部品 */
    val noteBody: DisplayText get() = DisplayText.Res(R.string.design_note_body)
    /** 太字 — 共通の部品 */
    val noteBold: DisplayText get() = DisplayText.Res(R.string.design_note_bold)
    /** 下へ — 共通の部品 */
    val noteDown: DisplayText get() = DisplayText.Res(R.string.design_note_down)
    /** 書式 — 共通の部品 */
    val noteFormatA11y: DisplayText get() = DisplayText.Res(R.string.design_note_format_a11y)
    /** キーボードに戻ります — 共通の部品 */
    val noteFormatCloseA11y: DisplayText get() = DisplayText.Res(R.string.design_note_format_close_a11y)
    /** キーボードの代わりに書式のパネルを出します — 共通の部品 */
    val noteFormatOpenA11y: DisplayText get() = DisplayText.Res(R.string.design_note_format_open_a11y)
    /** ここから {number} 曲目 — 共通の部品 — 引数: number (int) */
    fun noteFromSongA11y(number: Int): DisplayText = DisplayText.Res(R.string.design_note_from_song_a11y, listOf(number))
    /** 大見出し — 共通の部品 */
    val noteH1: DisplayText get() = DisplayText.Res(R.string.design_note_h1)
    /** 小見出し — 共通の部品 */
    val noteH2: DisplayText get() = DisplayText.Res(R.string.design_note_h2)
    /** 箇条書き — 共通の部品 */
    val noteList: DisplayText get() = DisplayText.Res(R.string.design_note_list)
    /** 引用 — 共通の部品 */
    val noteQuote: DisplayText get() = DisplayText.Res(R.string.design_note_quote)
    /** 区切り線 — 共通の部品 */
    val noteRule: DisplayText get() = DisplayText.Res(R.string.design_note_rule)
    /** ここまで {number} 曲目 — 共通の部品 — 引数: number (int) */
    fun noteToSongA11y(number: Int): DisplayText = DisplayText.Res(R.string.design_note_to_song_a11y, listOf(number))
    /** 上へ — 共通の部品 */
    val noteUp: DisplayText get() = DisplayText.Res(R.string.design_note_up)
    /** {title} (ブラウザで開きます) — 外のページへのリンクの読み上げ — 引数: title (string) */
    fun openBrowserTitleA11y(title: String): DisplayText = DisplayText.Res(R.string.design_open_browser_title_a11y, listOf(title))
    /** {title} の画像を開く — 共通の部品 — 引数: title (string) */
    fun openImageA11y(title: String): DisplayText = DisplayText.Res(R.string.design_open_image_a11y, listOf(title))
    /** {total} ページ中 {page} ページ目 — 共通の部品 — 引数: total (int), page (int) */
    fun pageA11y(total: Int, page: Int): DisplayText = DisplayText.Res(R.string.design_page_a11y, listOf(total, page))
    /** {first}と{second} — 2 人組の顔 — 引数: first (string), second (string) */
    fun pairA11y(first: String, second: String): DisplayText = DisplayText.Res(R.string.design_pair_a11y, listOf(first, second))
    /** 歌唱 {names} — 行を歌う人の読み上げ — 引数: names (string) */
    fun partNamesA11y(names: String): DisplayText = DisplayText.Res(R.string.design_part_names_a11y, listOf(names))
    /** 、つづいて  — 行の途中で歌う人が変わるとき、名前と名前の間に入る */
    val partThenA11y: DisplayText get() = DisplayText.Res(R.string.design_part_then_a11y)
    /** 押すと 1 本足します — 共通の部品 */
    val penlightAddHintA11y: DisplayText get() = DisplayText.Res(R.string.design_penlight_add_hint_a11y)
    /** 1 本足す — ペンライトを 1 本足す操作の読み上げ */
    val penlightAddOneA11y: DisplayText get() = DisplayText.Res(R.string.design_penlight_add_one_a11y)
    /** {count} 本 — ペンライトの本数 — 引数: count (count) */
    fun penlightCountA11y(count: Int): DisplayText = DisplayText.Plural(R.plurals.design_penlight_count_a11y, count, listOf(count))
    /** {color}を 1 本足す、{count} 本 — 折ったペンライトの数のボタンの読み上げ — 引数: color (string), count (int) */
    fun penlightCounterA11y(color: String, count: Int): DisplayText = DisplayText.Res(R.string.design_penlight_counter_a11y, listOf(color, count))
    /** 色ごとに直す — ペンライトの色ごとの本数を直す */
    val penlightEditA11y: DisplayText get() = DisplayText.Res(R.string.design_penlight_edit_a11y)
    /** {name}の色 — ペンライトの色の名前。name はアイドル名 — 引数: name (string) */
    fun penlightIdolColor(name: String): DisplayText = DisplayText.Res(R.string.design_penlight_idol_color, listOf(name))
    /** {title} を 1 本減らす — 共通の部品 — 引数: title (string) */
    fun penlightMinusA11y(title: String): DisplayText = DisplayText.Res(R.string.design_penlight_minus_a11y, listOf(title))
    /** {title} を 1 本足す — 共通の部品 — 引数: title (string) */
    fun penlightPlusA11y(title: String): DisplayText = DisplayText.Res(R.string.design_penlight_plus_a11y, listOf(title))
    /** {count} 人 — 共通の部品 — 引数: count (int) */
    fun peopleA11y(count: Int): DisplayText = DisplayText.Res(R.string.design_people_a11y, listOf(count))
    /** {label} {count}名 — 並んだ顔の人数の読み上げ — 引数: label (string), count (count) */
    fun peopleCountA11y(label: String, count: Int): DisplayText = DisplayText.Plural(R.plurals.design_people_count_a11y, count, listOf(label, count))
    /** {percent}パーセント — 進み具合の読み上げ — 引数: percent (int) */
    fun percentA11y(percent: Int): DisplayText = DisplayText.Res(R.string.design_percent_a11y, listOf(percent))
    /** 選ぶ — 選ぶ行にまだ何も入っていないとき */
    val pick: DisplayText get() = DisplayText.Res(R.string.design_pick)
    /** 再生中 — 共通の部品 */
    val playing: DisplayText get() = DisplayText.Res(R.string.design_playing)
    /** {rank}位 {title} — 共通の部品 — 引数: rank (int), title (string) */
    fun podiumA11y(rank: Int, title: String): DisplayText = DisplayText.Res(R.string.design_podium_a11y, listOf(rank, title))
    /** 候補を足す — お題に候補を足すボタン */
    val pollAddCandidate: DisplayText get() = DisplayText.Res(R.string.design_poll_add_candidate)
    /** {imprint} {name}。主役の詳細を開きます — お題の主役の札の読み上げ — 引数: imprint (string), name (string) */
    fun pollSubjectOpenA11y(imprint: String, name: String): DisplayText = DisplayText.Res(R.string.design_poll_subject_open_a11y, listOf(imprint, name))
    /** {title} で{rank} — title はお題、rank は「優勝」か「第N位」 — 引数: title (string), rank (string) */
    fun pollRankA11y(title: String, rank: String): DisplayText = DisplayText.Res(R.string.design_poll_rank_a11y, listOf(title, rank))
    /** 第{rank}位 — お題での順位 — 引数: rank (int) */
    fun pollRankPlace(rank: Int): DisplayText = DisplayText.Res(R.string.design_poll_rank_place, listOf(rank))
    /** 優勝 — お題で 1 位だったとき */
    val pollRankWinner: DisplayText get() = DisplayText.Res(R.string.design_poll_rank_winner)
    /** 行った都道府県の地図 {number} 都道府県 — 共通の部品 — 引数: number (int) */
    fun prefectureMapA11y(number: Int): DisplayText = DisplayText.Res(R.string.design_prefecture_map_a11y, listOf(number))
    /** 試聴 — 共通の部品 */
    val previewLabel: DisplayText get() = DisplayText.Res(R.string.design_preview_label)
    /** 原寸の見本を開く — 縮めた見本を押したときの操作の読み上げ */
    val previewOpenFullA11y: DisplayText get() = DisplayText.Res(R.string.design_preview_open_full_a11y)
    /** 試聴する — 共通の部品 */
    val previewPlayA11y: DisplayText get() = DisplayText.Res(R.string.design_preview_play_a11y)
    /** 試聴を止める — 共通の部品 */
    val previewStopA11y: DisplayText get() = DisplayText.Res(R.string.design_preview_stop_a11y)
    /** {title}を止める — title は「試聴」など — 引数: title (string) */
    fun previewStopTitleA11y(title: String): DisplayText = DisplayText.Res(R.string.design_preview_stop_title_a11y, listOf(title))
    /** ここ好きの多い場所 — 「ここ好き」が集まった所の山のグラフ */
    val previewPeakA11y: DisplayText get() = DisplayText.Res(R.string.design_preview_peak_a11y)
    /** おすすめ地点 — 試聴の波形の、ここ好きが多い所の印 */
    val previewPeakMarkA11y: DisplayText get() = DisplayText.Res(R.string.design_preview_peak_mark_a11y)
    /** 出題できる候補 — クイズの設定で、条件に合う曲の数の見出し */
    val quizSetupCandidates: DisplayText get() = DisplayText.Res(R.string.design_quiz_setup_candidates)
    /** {rank}位 — 共通の部品 — 引数: rank (int) */
    fun rankA11y(rank: Int): DisplayText = DisplayText.Res(R.string.design_rank_a11y, listOf(rank))
    /** ここから既読 — 未読と既読の境の線の読み上げ */
    val readDividerA11y: DisplayText get() = DisplayText.Res(R.string.design_read_divider_a11y)
    /** 保存できませんでした — エラーの見出し */
    val saveFailed: DisplayText get() = DisplayText.Res(R.string.design_save_failed)
    /** すべて見る — 見出しの右のリンク */
    val seeAll: DisplayText get() = DisplayText.Res(R.string.design_see_all)
    /** 選択中 — 共通の部品 */
    val selectedA11y: DisplayText get() = DisplayText.Res(R.string.design_selected_a11y)
    /** 選んだもの {number} — 共通の部品 — 引数: number (int) */
    fun selectedCount(number: Int): DisplayText = DisplayText.Res(R.string.design_selected_count, listOf(number))
    /** 詳しく › — セトリの行の、歌唱者の一覧を開く小さな字 */
    val setlistDetailsLink: DisplayText get() = DisplayText.Res(R.string.design_setlist_details_link)
    /** 歌唱者の一覧を開く — 共通の部品 */
    val setlistOpenSingersA11y: DisplayText get() = DisplayText.Res(R.string.design_setlist_open_singers_a11y)
    /** この条件で絞る — 絞り込みのシートの確定ボタン */
    val sheetApplyFilter: DisplayText get() = DisplayText.Res(R.string.design_sheet_apply_filter)
    /** 決める — 共通の部品 */
    val sheetDecide: DisplayText get() = DisplayText.Res(R.string.design_sheet_decide)
    /** 完了 — 共通の部品 */
    val sheetDone: DisplayText get() = DisplayText.Res(R.string.design_sheet_done)
    /** あとで — 共通の部品 */
    val sheetLater: DisplayText get() = DisplayText.Res(R.string.design_sheet_later)
    /** プレビュー — 投稿の見え方を確かめる */
    val sheetPreview: DisplayText get() = DisplayText.Res(R.string.design_sheet_preview)
    /** 公開する — 共通の部品 */
    val sheetPublish: DisplayText get() = DisplayText.Res(R.string.design_sheet_publish)
    /** 記録する — 共通の部品 */
    val sheetRecord: DisplayText get() = DisplayText.Res(R.string.design_sheet_record)
    /** 保存 — 共通の部品 */
    val sheetSave: DisplayText get() = DisplayText.Res(R.string.design_sheet_save)
    /** 送信 — 共通の部品 */
    val sheetSend: DisplayText get() = DisplayText.Res(R.string.design_sheet_send)
    /** 並び替え: {order} — order は並びの名前 — 引数: order (string) */
    fun sortA11y(order: String): DisplayText = DisplayText.Res(R.string.design_sort_a11y, listOf(order))
    /** {base}、{direction} — base は「並び替え: 〇〇順」、direction は「昇順」「降順」 — 引数: base (string), direction (string) */
    fun sortA11yDirection(base: String, direction: String): DisplayText = DisplayText.Res(R.string.design_sort_a11y_direction, listOf(base, direction))
    /** 昇順 — 共通の部品 */
    val sortAscending: DisplayText get() = DisplayText.Res(R.string.design_sort_ascending)
    /** 降順 — 共通の部品 */
    val sortDescending: DisplayText get() = DisplayText.Res(R.string.design_sort_descending)
    /** 色 — 色当ての色の見本。後ろに記号と色番号が付く */
    val stageColorA11y: DisplayText get() = DisplayText.Res(R.string.design_stage_color_a11y)
    /** 長押しでもう少し — 共通の部品 */
    val stageHoldMore: DisplayText get() = DisplayText.Res(R.string.design_stage_hold_more)
    /** タップで続きを流す。長押しの間は流し続けます — 共通の部品 */
    val stagePlayHintA11y: DisplayText get() = DisplayText.Res(R.string.design_stage_play_hint_a11y)
    /** 続きから — イントロ当てで、続きを流すボタン */
    val stageResume: DisplayText get() = DisplayText.Res(R.string.design_stage_resume)
    /** {title}の担当 — 共通の部品 — 引数: title (string) */
    fun stepPickA11y(title: String): DisplayText = DisplayText.Res(R.string.design_step_pick_a11y, listOf(title))
    /** {label} を減らす — 数を減らすボタンの読み上げ — 引数: label (string) */
    fun stepperMinusA11y(label: String): DisplayText = DisplayText.Res(R.string.design_stepper_minus_a11y, listOf(label))
    /** {label} を増やす — 数を増やすボタンの読み上げ — 引数: label (string) */
    fun stepperPlusA11y(label: String): DisplayText = DisplayText.Res(R.string.design_stepper_plus_a11y, listOf(label))
    /** {total} 段中 {value} 段 — 共通の部品 — 引数: total (int), value (int) */
    fun stepsA11y(total: Int, value: Int): DisplayText = DisplayText.Res(R.string.design_steps_a11y, listOf(total, value))
    /** 素材 — 名刺に貼った画像 */
    val stickerA11y: DisplayText get() = DisplayText.Res(R.string.design_sticker_a11y)
    /** 素材を置く名刺 — 名刺に素材を置く面の読み上げ */
    val stickerCanvasA11y: DisplayText get() = DisplayText.Res(R.string.design_sticker_canvas_a11y)
    /** 停止中 — 共通の部品 */
    val stoppedA11y: DisplayText get() = DisplayText.Res(R.string.design_stopped_a11y)
    /** 提案を閉じる — 共通の部品 */
    val suggestionDismissA11y: DisplayText get() = DisplayText.Res(R.string.design_suggestion_dismiss_a11y)
    /** カテゴリ: {name} — 共通の部品 — 引数: name (string) */
    fun tagCategoryA11y(name: String): DisplayText = DisplayText.Res(R.string.design_tag_category_a11y, listOf(name))
    /** タグカラー: {name} — 共通の部品 — 引数: name (string) */
    fun tagColorA11y(name: String): DisplayText = DisplayText.Res(R.string.design_tag_color_a11y, listOf(name))
    /** 説明なし — 共通の部品 */
    val tagNoDescription: DisplayText get() = DisplayText.Res(R.string.design_tag_no_description)
    /** 次のチケット — 共通の部品 */
    val ticketNextA11y: DisplayText get() = DisplayText.Res(R.string.design_ticket_next_a11y)
    /** やめる — ティア表で、選んだものを移すのをやめる */
    val tierCancel: DisplayText get() = DisplayText.Res(R.string.design_tier_cancel)
    /** 名前と段を編集 — ティアー表の見出しを押したときの操作の読み上げ */
    val tierEditA11y: DisplayText get() = DisplayText.Res(R.string.design_tier_edit_a11y)
    /** 選んだものをここへ移す — 共通の部品 */
    val tierMoveHereA11y: DisplayText get() = DisplayText.Res(R.string.design_tier_move_here_a11y)
    /** 未分類へ — ティア表の段から外す */
    val tierToUnsortedA11y: DisplayText get() = DisplayText.Res(R.string.design_tier_to_unsorted_a11y)
    /** 歌い出しのつまみ — 共通の部品 */
    val timelineHandleA11y: DisplayText get() = DisplayText.Res(R.string.design_timeline_handle_a11y)
    /** 元に戻す — 直前の操作を取り消すボタン */
    val undo: DisplayText get() = DisplayText.Res(R.string.design_undo)
    /** 件 — 一覧の件数の単位。前に数が付く */
    val unitItems: DisplayText get() = DisplayText.Res(R.string.design_unit_items)
    /** 秒 — 前に残り秒数が付く */
    val unitSeconds: DisplayText get() = DisplayText.Res(R.string.design_unit_seconds)
    /** 曲 — 前に曲数が付く */
    val unitSongs: DisplayText get() = DisplayText.Res(R.string.design_unit_songs)
    /** 回 — 順位の行の数の単位 */
    val unitTimes: DisplayText get() = DisplayText.Res(R.string.design_unit_times)
    /** 票 — 前に票数が付く */
    val unitVotes: DisplayText get() = DisplayText.Res(R.string.design_unit_votes)
    /** 未選択 — 共通の部品 */
    val unselectedA11y: DisplayText get() = DisplayText.Res(R.string.design_unselected_a11y)
    /** YouTube で開く — 共通の部品 */
    val videoOpenYoutube: DisplayText get() = DisplayText.Res(R.string.design_video_open_youtube)
    /** 動画プレーヤー — 共通の部品 */
    val videoPlayerA11y: DisplayText get() = DisplayText.Res(R.string.design_video_player_a11y)
    /** この動画はアプリ内で再生できません — 共通の部品 */
    val videoUnavailable: DisplayText get() = DisplayText.Res(R.string.design_video_unavailable)
}
