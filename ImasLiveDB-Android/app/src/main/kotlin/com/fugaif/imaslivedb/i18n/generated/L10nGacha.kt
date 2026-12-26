// 生成物: i18n/catalog/gacha.json → python3 tools/i18n/i18n.py generate。手で直さない。
package com.fugaif.imaslivedb.i18n.generated

import com.fugaif.imaslivedb.R
import com.fugaif.imaslivedb.i18n.DisplayText

/** i18n/catalog/gacha.json の文言。L10n.Gacha から引く (iOS の L10n.Gacha と同じ名前)。 */
object L10nGacha {
    /** 引けませんでした。通信を確かめてもう一度どうぞ — 称号ガチャ */
    val errorDraw: DisplayText get() = DisplayText.Res(R.string.gacha_error_draw)
    /** 引けませんでした — ガチャを引けなかったときの見出し */
    val errorDrawTitle: DisplayText get() = DisplayText.Res(R.string.gacha_error_draw_title)
    /** 名刺に付けられませんでした — 称号ガチャ */
    val errorWear: DisplayText get() = DisplayText.Res(R.string.gacha_error_wear)
    /** 付けられませんでした — 称号を名刺に付けられなかったときの見出し */
    val errorWearTitle: DisplayText get() = DisplayText.Res(R.string.gacha_error_wear_title)
    /** ポイントがつくこと — 称号ガチャ */
    val pointsTitle: DisplayText get() = DisplayText.Res(R.string.gacha_points_title)
    /** すべて — ブランドを絞らない */
    val poolAll: DisplayText get() = DisplayText.Res(R.string.gacha_pool_all)
    /** ブランド — 見出し */
    val poolBrand: DisplayText get() = DisplayText.Res(R.string.gacha_pool_brand)
    /** 当たる候補 — 数の見出し */
    val poolCount: DisplayText get() = DisplayText.Res(R.string.gacha_pool_count)
    /** 数えています… — 称号ガチャ */
    val poolCounting: DisplayText get() = DisplayText.Res(R.string.gacha_pool_counting)
    /** 件 — 当たる候補の数に付く単位 */
    val poolUnit: DisplayText get() = DisplayText.Res(R.string.gacha_pool_unit)
    /** ブランドを選ぶ — ブランドを絞って引くときの値段 */
    val ratesByBrand: DisplayText get() = DisplayText.Res(R.string.gacha_rates_by_brand)
    /** 1回の値段 — 称号ガチャ */
    val ratesCost: DisplayText get() = DisplayText.Res(R.string.gacha_rates_cost)
    /** {one}pt　10回 {ten}pt — 1 回と 10 回の値段 — 引数: one (int), ten (int) */
    fun ratesCostValue(one: Int, ten: Int): DisplayText = DisplayText.Res(R.string.gacha_rates_cost_value, listOf(one, ten))
    /** 出るもの — 称号ガチャ */
    val ratesKinds: DisplayText get() = DisplayText.Res(R.string.gacha_rates_kinds)
    /** レア度 — 称号ガチャ */
    val ratesRarity: DisplayText get() = DisplayText.Res(R.string.gacha_rates_rarity)
    /** 値段と出る割合 — 称号ガチャ */
    val ratesTitle: DisplayText get() = DisplayText.Res(R.string.gacha_rates_title)
    /** あと{count}pt — 残りの P ポイント (10 回引いたとき) — 引数: count (count) */
    fun showBalanceMany(count: Int): DisplayText = DisplayText.Plural(R.plurals.gacha_show_balance_many, count, listOf(count))
    /** 残り {count}pt — 残りの P ポイント (1 回引いたとき) — 引数: count (count) */
    fun showBalanceOne(count: Int): DisplayText = DisplayText.Plural(R.plurals.gacha_show_balance_one, count, listOf(count))
    /** めくる — 当たりを見せるボタン */
    val showFlip: DisplayText get() = DisplayText.Res(R.string.gacha_show_flip)
    /** {count}枚めくる — 当たりをまとめて見せるボタン — 引数: count (count) */
    fun showFlipCount(count: Int): DisplayText = DisplayText.Plural(R.plurals.gacha_show_flip_count, count, listOf(count))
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
    /** 称号ガチャ — 機能名。ポイントで引いて称号を集める */
    val title: DisplayText get() = DisplayText.Res(R.string.gacha_title)
    /** やめる — 何もせず閉じる */
    val titlesCancel: DisplayText get() = DisplayText.Res(R.string.gacha_titles_cancel)
    /** 集めた称号 — 称号ガチャ */
    val titlesCollected: DisplayText get() = DisplayText.Res(R.string.gacha_titles_collected)
    /** まだ称号がありません — 称号ガチャ */
    val titlesEmpty: DisplayText get() = DisplayText.Res(R.string.gacha_titles_empty)
    /** ガチャを引くと、曲・アイドル・ユニット・公演の称号が当たります — 称号ガチャ */
    val titlesEmptyNote: DisplayText get() = DisplayText.Res(R.string.gacha_titles_empty_note)
    /** 付けない — 名刺に称号を付けない */
    val titlesNone: DisplayText get() = DisplayText.Res(R.string.gacha_titles_none)
    /** 名刺から外す — 称号ガチャ */
    val titlesTakeOff: DisplayText get() = DisplayText.Res(R.string.gacha_titles_take_off)
    /** 称号 — 画面の題 */
    val titlesTitle: DisplayText get() = DisplayText.Res(R.string.gacha_titles_title)
    /** 名刺に付ける — 称号ガチャ */
    val titlesWear: DisplayText get() = DisplayText.Res(R.string.gacha_titles_wear)
}
