// 生成物: i18n/catalog/gacha.json → python3 tools/i18n/i18n.py generate。手で直さない。
package com.fugaif.imaslivedb.i18n.generated

import com.fugaif.imaslivedb.R
import com.fugaif.imaslivedb.i18n.DisplayText

/** i18n/catalog/gacha.json の文言。L10n.Gacha から引く (iOS の L10n.Gacha と同じ名前)。 */
object L10nGacha {
    /** 全部あります — 「まだ」に切り替えて 1 つも無いとき */
    val contentsEmptyMissing: DisplayText get() = DisplayText.Res(R.string.gacha_contents_empty_missing)
    /** まだありません — 「ある」に切り替えて 1 つも無いとき */
    val contentsEmptyOwned: DisplayText get() = DisplayText.Res(R.string.gacha_contents_empty_owned)
    /** すべて — 中身の一覧の切り替え */
    val contentsFilterAll: DisplayText get() = DisplayText.Res(R.string.gacha_contents_filter_all)
    /** まだ — 中身の一覧の切り替え。持っていないものだけ */
    val contentsFilterMissing: DisplayText get() = DisplayText.Res(R.string.gacha_contents_filter_missing)
    /** ある — 中身の一覧の切り替え。持っているものだけ */
    val contentsFilterOwned: DisplayText get() = DisplayText.Res(R.string.gacha_contents_filter_owned)
    /** {title} まだ — 持っていない称号の読み上げ — 引数: title (string) */
    fun contentsMissingA11y(title: String): DisplayText = DisplayText.Res(R.string.gacha_contents_missing_a11y, listOf(title))
    /** {title} {rarity} — 持っている称号の読み上げ — 引数: title (string), rarity (string) */
    fun contentsOwnedA11y(title: String, rarity: String): DisplayText = DisplayText.Res(R.string.gacha_contents_owned_a11y, listOf(title, rarity))
    /** 出る割合 — 中身の一覧から、値段と出る割合を開く */
    val contentsRates: DisplayText get() = DisplayText.Res(R.string.gacha_contents_rates)
    /** {name}で出る称号 — 中身の一覧の題。name は ALL やブランドの名前 — 引数: name (string) */
    fun contentsTitle(name: String): DisplayText = DisplayText.Res(R.string.gacha_contents_title, listOf(name))
    /** 引く — 開いたときの帯のボタン */
    val entryDraw: DisplayText get() = DisplayText.Res(R.string.gacha_entry_draw)
    /** 毎日10連無料！ — ガチャの入口 (Pデスク・横メニュー・開いたときの帯) */
    val entryFree: DisplayText get() = DisplayText.Res(R.string.gacha_entry_free)
    /** このガチャは全部URになりました — 中身が全部 UR になったガチャを引こうとしたとき */
    val errorAllUr: DisplayText get() = DisplayText.Res(R.string.gacha_error_all_ur)
    /** 引けませんでした。通信を確かめてもう一度どうぞ — 称号ガチャ */
    val errorDraw: DisplayText get() = DisplayText.Res(R.string.gacha_error_draw)
    /** もらえませんでした。通信を確かめてもう一度どうぞ — 好きなSSRを選んで、通信に失敗したとき */
    val errorPick: DisplayText get() = DisplayText.Res(R.string.gacha_error_pick)
    /** うまくいきませんでした — 称号ガチャ */
    val errorTitle: DisplayText get() = DisplayText.Res(R.string.gacha_error_title)
    /** 名刺に付けられませんでした — 称号ガチャ */
    val errorWear: DisplayText get() = DisplayText.Res(R.string.gacha_error_wear)
    /** 付けられませんでした — 称号を名刺に付けられなかったときの見出し */
    val errorWearTitle: DisplayText get() = DisplayText.Res(R.string.gacha_error_wear_title)
    /** {title} がもう一度出た — もう一度出た UR の名前 — 引数: title (string) */
    fun pickAgain(title: String): DisplayText = DisplayText.Res(R.string.gacha_pick_again, listOf(title))
    /** {title} をSSRでもらう — 選んだものをもらうボタン — 引数: title (string) */
    fun pickGet(title: String): DisplayText = DisplayText.Res(R.string.gacha_pick_get, listOf(title))
    /** {title} をURにする — 選んだものを UR にするボタン — 引数: title (string) */
    fun pickGetUr(title: String): DisplayText = DisplayText.Res(R.string.gacha_pick_get_ur, listOf(title))
    /** 好きなSSRを選ぶ — URがもう一度出たときに、好きなものを SSR でもらう画面の題 */
    val pickTitle: DisplayText get() = DisplayText.Res(R.string.gacha_pick_title)
    /** URにするSSRを選ぶ — SSR より下が残っていないときの題 */
    val pickTitleUr: DisplayText get() = DisplayText.Res(R.string.gacha_pick_title_ur)
    /** ポイントがつくこと — 称号ガチャ */
    val pointsTitle: DisplayText get() = DisplayText.Res(R.string.gacha_points_title)
    /** ブランド — 見出し */
    val poolBrand: DisplayText get() = DisplayText.Res(R.string.gacha_pool_brand)
    /** 楽曲 — 値段の表の、楽曲のガチャの行 */
    val poolSongs: DisplayText get() = DisplayText.Res(R.string.gacha_pool_songs)
    /** 値段 — 称号ガチャ */
    val ratesCost: DisplayText get() = DisplayText.Res(R.string.gacha_rates_cost)
    /** 1回 {one}pt　10連 {ten}pt — 1 回と 10 回の値段 — 引数: one (int), ten (int) */
    fun ratesCostValue(one: Int, ten: Int): DisplayText = DisplayText.Res(R.string.gacha_rates_cost_value, listOf(one, ten))
    /** {name}で出るもの — 値段と出る割合の見出し。name は ALL やブランドの名前 — 引数: name (string) */
    fun ratesKinds(name: String): DisplayText = DisplayText.Res(R.string.gacha_rates_kinds, listOf(name))
    /** レア度 — 称号ガチャ */
    val ratesRarity: DisplayText get() = DisplayText.Res(R.string.gacha_rates_rarity)
    /** もう一度出たら — 同じ称号がもう一度出たときの決まりの見出し */
    val ratesRepeat: DisplayText get() = DisplayText.Res(R.string.gacha_rates_repeat)
    /** 値段と出る割合 — 称号ガチャ */
    val ratesTitle: DisplayText get() = DisplayText.Res(R.string.gacha_rates_title)
    /** あと{count}pt — 残りの P ポイント (10 回引いたとき) — 引数: count (count) */
    fun showBalanceMany(count: Int): DisplayText = DisplayText.Plural(R.plurals.gacha_show_balance_many, count, listOf(count))
    /** 残り {count}pt — 残りの P ポイント (1 回引いたとき) — 引数: count (count) */
    fun showBalanceOne(count: Int): DisplayText = DisplayText.Plural(R.plurals.gacha_show_balance_one, count, listOf(count))
    /** 昇格 — 同じ称号がもう一度出て、レア度が上がったとき */
    val showRankUp: DisplayText get() = DisplayText.Res(R.string.gacha_show_rank_up)
    /** 称号を見る — 称号ガチャ */
    val showSeeTitles: DisplayText get() = DisplayText.Res(R.string.gacha_show_see_titles)
    /** スキップ — 演出を飛ばすボタン */
    val showSkip: DisplayText get() = DisplayText.Res(R.string.gacha_show_skip)
    /** 開演する — 幕の全面のタップの読み上げ */
    val showStartA11y: DisplayText get() = DisplayText.Res(R.string.gacha_show_start_a11y)
    /** タップで開演 — 称号ガチャ */
    val showTapToStart: DisplayText get() = DisplayText.Res(R.string.gacha_show_tap_to_start)
    /** 名刺に付けました — 称号ガチャ */
    val showWorn: DisplayText get() = DisplayText.Res(R.string.gacha_show_worn)
    /** ガチャを引くにはログインが必要です — 称号ガチャ */
    val signIn: DisplayText get() = DisplayText.Res(R.string.gacha_sign_in)
    /** {name}のガチャ — 券の読み上げ — 引数: name (string) */
    fun ticketA11y(name: String): DisplayText = DisplayText.Res(R.string.gacha_ticket_a11y, listOf(name))
    /** 全部UR — 中身が全部 UR になったガチャ */
    val ticketAllUr: DisplayText get() = DisplayText.Res(R.string.gacha_ticket_all_ur)
    /** コンプリート — そのガチャの称号を全部集めたときの判子の文字 */
    val ticketComplete: DisplayText get() = DisplayText.Res(R.string.gacha_ticket_complete)
    /** 出る称号を見る — 券の下の行。押すと中身の一覧 */
    val ticketContents: DisplayText get() = DisplayText.Res(R.string.gacha_ticket_contents)
    /** あと — 残りの数の前に付く */
    val ticketLeft: DisplayText get() = DisplayText.Res(R.string.gacha_ticket_left)
    /** 全部URまであと — 全部集めたあと、全部を UR にするまでの残り。後ろに数が付く */
    val ticketToAllUr: DisplayText get() = DisplayText.Res(R.string.gacha_ticket_to_all_ur)
    /** コンプリートまで — 券の見出し。下に残りの数が大きく出る */
    val ticketToComplete: DisplayText get() = DisplayText.Res(R.string.gacha_ticket_to_complete)
    /** 称号ガチャ — 機能名。ポイントで引いて称号を集める */
    val title: DisplayText get() = DisplayText.Res(R.string.gacha_title)
    /** 全ブランド — ブランドの札の先頭。絞り込まない */
    val titlesAllBrands: DisplayText get() = DisplayText.Res(R.string.gacha_titles_all_brands)
    /** やめる — 何もせず閉じる */
    val titlesCancel: DisplayText get() = DisplayText.Res(R.string.gacha_titles_cancel)
    /** 集めた称号 — 称号ガチャ */
    val titlesCollected: DisplayText get() = DisplayText.Res(R.string.gacha_titles_collected)
    /** {count}枚 — その称号が出た回数 — 引数: count (count) */
    fun titlesCopies(count: Int): DisplayText = DisplayText.Plural(R.plurals.gacha_titles_copies, count, listOf(count))
    /** まだ称号がありません — 称号ガチャ */
    val titlesEmpty: DisplayText get() = DisplayText.Res(R.string.gacha_titles_empty)
    /** ガチャを引くと、曲・アイドル・ユニット・公演の称号が当たります — 称号ガチャ */
    val titlesEmptyNote: DisplayText get() = DisplayText.Res(R.string.gacha_titles_empty_note)
    /** {rarity} へ — 右端の、レア度へ飛ぶ印の読み上げ — 引数: rarity (string) */
    fun titlesJumpA11y(rarity: String): DisplayText = DisplayText.Res(R.string.gacha_titles_jump_a11y, listOf(rarity))
    /** まだ持っていません — 探して出た、持っていない称号を押したとき */
    val titlesMissing: DisplayText get() = DisplayText.Res(R.string.gacha_titles_missing)
    /** 付けない — 名刺に称号を付けない */
    val titlesNone: DisplayText get() = DisplayText.Res(R.string.gacha_titles_none)
    /** 見つかりません — 名前で探して、1つも当たらなかったとき */
    val titlesNotFound: DisplayText get() = DisplayText.Res(R.string.gacha_titles_not_found)
    /** 新しい順 — 並べ方の切り替え。はじめて出た日の新しい順 */
    val titlesOrderNewest: DisplayText get() = DisplayText.Res(R.string.gacha_titles_order_newest)
    /** レア度順 — 並べ方の切り替え。英語は短く */
    val titlesOrderRarity: DisplayText get() = DisplayText.Res(R.string.gacha_titles_order_rarity)
    /** 曲名・アイドル名 — 集めた称号の検索欄に薄く出す字 */
    val titlesSearch: DisplayText get() = DisplayText.Res(R.string.gacha_titles_search)
    /** 名刺から外す — 称号ガチャ */
    val titlesTakeOff: DisplayText get() = DisplayText.Res(R.string.gacha_titles_take_off)
    /** 称号 — 画面の題 */
    val titlesTitle: DisplayText get() = DisplayText.Res(R.string.gacha_titles_title)
    /** 名刺に付ける — 称号ガチャ */
    val titlesWear: DisplayText get() = DisplayText.Res(R.string.gacha_titles_wear)
}
