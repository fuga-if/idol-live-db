// 生成物: i18n/catalog/gacha.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/gacha.json の文言 (表 Gacha)
    enum Gacha {
        /// 引けませんでした。通信を確かめてもう一度どうぞ — 称号ガチャ
        static var errorDraw: LocalizedStringResource {
            LocalizedStringResource("gacha.error.draw", defaultValue: "引けませんでした。通信を確かめてもう一度どうぞ", table: "Gacha", bundle: L10n.bundle)
        }
        /// うまくいきませんでした — 称号ガチャ
        static var errorTitle: LocalizedStringResource {
            LocalizedStringResource("gacha.error.title", defaultValue: "うまくいきませんでした", table: "Gacha", bundle: L10n.bundle)
        }
        /// 名刺に付けられませんでした — 称号ガチャ
        static var errorWear: LocalizedStringResource {
            LocalizedStringResource("gacha.error.wear", defaultValue: "名刺に付けられませんでした", table: "Gacha", bundle: L10n.bundle)
        }
        /// ポイントがつくこと — 称号ガチャ
        static var pointsTitle: LocalizedStringResource {
            LocalizedStringResource("gacha.points.title", defaultValue: "ポイントがつくこと", table: "Gacha", bundle: L10n.bundle)
        }
        /// すべて — ブランドを絞らない
        static var poolAll: LocalizedStringResource {
            LocalizedStringResource("gacha.pool.all", defaultValue: "すべて", table: "Gacha", bundle: L10n.bundle)
        }
        /// ブランド — 見出し
        static var poolBrand: LocalizedStringResource {
            LocalizedStringResource("gacha.pool.brand", defaultValue: "ブランド", table: "Gacha", bundle: L10n.bundle)
        }
        /// 当たる候補 — 数の見出し
        static var poolCount: LocalizedStringResource {
            LocalizedStringResource("gacha.pool.count", defaultValue: "当たる候補", table: "Gacha", bundle: L10n.bundle)
        }
        /// 数えています… — 称号ガチャ
        static var poolCounting: LocalizedStringResource {
            LocalizedStringResource("gacha.pool.counting", defaultValue: "数えています…", table: "Gacha", bundle: L10n.bundle)
        }
        /// 件 — 当たる候補の数に付く単位
        static var poolUnit: LocalizedStringResource {
            LocalizedStringResource("gacha.pool.unit", defaultValue: "件", table: "Gacha", bundle: L10n.bundle)
        }
        /// ブランドを選ぶ — ブランドを絞って引くときの値段
        static var ratesByBrand: LocalizedStringResource {
            LocalizedStringResource("gacha.rates.by_brand", defaultValue: "ブランドを選ぶ", table: "Gacha", bundle: L10n.bundle)
        }
        /// 1回の値段 — 称号ガチャ
        static var ratesCost: LocalizedStringResource {
            LocalizedStringResource("gacha.rates.cost", defaultValue: "1回の値段", table: "Gacha", bundle: L10n.bundle)
        }
        /// {one}pt　10回 {ten}pt — 1 回と 10 回の値段 — 引数: one (int), ten (int)
        static func ratesCostValue(one: Int, ten: Int) -> LocalizedStringResource {
            LocalizedStringResource("gacha.rates.cost_value", defaultValue: "\(String(one))pt　10回 \(String(ten))pt", table: "Gacha", bundle: L10n.bundle)
        }
        /// 出るもの — 称号ガチャ
        static var ratesKinds: LocalizedStringResource {
            LocalizedStringResource("gacha.rates.kinds", defaultValue: "出るもの", table: "Gacha", bundle: L10n.bundle)
        }
        /// レア度 — 称号ガチャ
        static var ratesRarity: LocalizedStringResource {
            LocalizedStringResource("gacha.rates.rarity", defaultValue: "レア度", table: "Gacha", bundle: L10n.bundle)
        }
        /// 値段と出る割合 — 称号ガチャ
        static var ratesTitle: LocalizedStringResource {
            LocalizedStringResource("gacha.rates.title", defaultValue: "値段と出る割合", table: "Gacha", bundle: L10n.bundle)
        }
        /// あと{count}pt — 残りの P ポイント (10 回引いたとき) — 引数: count (count)
        static func showBalanceMany(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("gacha.show.balance_many", defaultValue: "あと\(count)pt", table: "Gacha", bundle: L10n.bundle)
        }
        /// 残り {count}pt — 残りの P ポイント (1 回引いたとき) — 引数: count (count)
        static func showBalanceOne(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("gacha.show.balance_one", defaultValue: "残り \(count)pt", table: "Gacha", bundle: L10n.bundle)
        }
        /// めくる — 当たりを見せるボタン
        static var showFlip: LocalizedStringResource {
            LocalizedStringResource("gacha.show.flip", defaultValue: "めくる", table: "Gacha", bundle: L10n.bundle)
        }
        /// {count}枚めくる — 当たりをまとめて見せるボタン — 引数: count (count)
        static func showFlipCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("gacha.show.flip_count", defaultValue: "\(count)枚めくる", table: "Gacha", bundle: L10n.bundle)
        }
        /// 称号を見る — 称号ガチャ
        static var showSeeTitles: LocalizedStringResource {
            LocalizedStringResource("gacha.show.see_titles", defaultValue: "称号を見る", table: "Gacha", bundle: L10n.bundle)
        }
        /// スキップ — 演出を飛ばすボタン
        static var showSkip: LocalizedStringResource {
            LocalizedStringResource("gacha.show.skip", defaultValue: "スキップ", table: "Gacha", bundle: L10n.bundle)
        }
        /// タップで開演 — 称号ガチャ
        static var showTapToStart: LocalizedStringResource {
            LocalizedStringResource("gacha.show.tap_to_start", defaultValue: "タップで開演", table: "Gacha", bundle: L10n.bundle)
        }
        /// 名刺に付けました — 称号ガチャ
        static var showWorn: LocalizedStringResource {
            LocalizedStringResource("gacha.show.worn", defaultValue: "名刺に付けました", table: "Gacha", bundle: L10n.bundle)
        }
        /// ガチャを引くにはログインが必要です — 称号ガチャ
        static var signIn: LocalizedStringResource {
            LocalizedStringResource("gacha.sign_in", defaultValue: "ガチャを引くにはログインが必要です", table: "Gacha", bundle: L10n.bundle)
        }
        /// 称号ガチャ — 機能名。ポイントで引いて称号を集める
        static var title: LocalizedStringResource {
            LocalizedStringResource("gacha.title", defaultValue: "称号ガチャ", table: "Gacha", bundle: L10n.bundle)
        }
        /// やめる — 何もせず閉じる
        static var titlesCancel: LocalizedStringResource {
            LocalizedStringResource("gacha.titles.cancel", defaultValue: "やめる", table: "Gacha", bundle: L10n.bundle)
        }
        /// 集めた称号 — 称号ガチャ
        static var titlesCollected: LocalizedStringResource {
            LocalizedStringResource("gacha.titles.collected", defaultValue: "集めた称号", table: "Gacha", bundle: L10n.bundle)
        }
        /// まだ称号がありません — 称号ガチャ
        static var titlesEmpty: LocalizedStringResource {
            LocalizedStringResource("gacha.titles.empty", defaultValue: "まだ称号がありません", table: "Gacha", bundle: L10n.bundle)
        }
        /// ガチャを引くと、曲・アイドル・ユニット・公演の称号が当たります — 称号ガチャ
        static var titlesEmptyNote: LocalizedStringResource {
            LocalizedStringResource("gacha.titles.empty_note", defaultValue: "ガチャを引くと、曲・アイドル・ユニット・公演の称号が当たります", table: "Gacha", bundle: L10n.bundle)
        }
        /// 付けない — 名刺に称号を付けない
        static var titlesNone: LocalizedStringResource {
            LocalizedStringResource("gacha.titles.none", defaultValue: "付けない", table: "Gacha", bundle: L10n.bundle)
        }
        /// 名刺から外す — 称号ガチャ
        static var titlesTakeOff: LocalizedStringResource {
            LocalizedStringResource("gacha.titles.take_off", defaultValue: "名刺から外す", table: "Gacha", bundle: L10n.bundle)
        }
        /// 称号 — 画面の題
        static var titlesTitle: LocalizedStringResource {
            LocalizedStringResource("gacha.titles.title", defaultValue: "称号", table: "Gacha", bundle: L10n.bundle)
        }
        /// 名刺に付ける — 称号ガチャ
        static var titlesWear: LocalizedStringResource {
            LocalizedStringResource("gacha.titles.wear", defaultValue: "名刺に付ける", table: "Gacha", bundle: L10n.bundle)
        }
    }
}
