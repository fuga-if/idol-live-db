// 生成物: i18n/catalog/gacha.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/gacha.json の文言 (表 Gacha)
    enum Gacha {
        /// 全部あります — 「まだ」に切り替えて 1 つも無いとき
        static var contentsEmptyMissing: LocalizedStringResource {
            LocalizedStringResource("gacha.contents.empty_missing", defaultValue: "全部あります", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まだありません — 「ある」に切り替えて 1 つも無いとき
        static var contentsEmptyOwned: LocalizedStringResource {
            LocalizedStringResource("gacha.contents.empty_owned", defaultValue: "まだありません", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// すべて — 中身の一覧の切り替え
        static var contentsFilterAll: LocalizedStringResource {
            LocalizedStringResource("gacha.contents.filter_all", defaultValue: "すべて", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まだ — 中身の一覧の切り替え。持っていないものだけ
        static var contentsFilterMissing: LocalizedStringResource {
            LocalizedStringResource("gacha.contents.filter_missing", defaultValue: "まだ", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ある — 中身の一覧の切り替え。持っているものだけ
        static var contentsFilterOwned: LocalizedStringResource {
            LocalizedStringResource("gacha.contents.filter_owned", defaultValue: "ある", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {title} まだ — 持っていない称号の読み上げ — 引数: title (string)
        static func contentsMissingA11y(title: String) -> LocalizedStringResource {
            LocalizedStringResource("gacha.contents.missing.a11y", defaultValue: "\(title) まだ", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {title} {rarity} — 持っている称号の読み上げ — 引数: title (string), rarity (string)
        static func contentsOwnedA11y(title: String, rarity: String) -> LocalizedStringResource {
            LocalizedStringResource("gacha.contents.owned.a11y", defaultValue: "\(title) \(rarity)", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 出る割合 — 中身の一覧から、値段と出る割合を開く
        static var contentsRates: LocalizedStringResource {
            LocalizedStringResource("gacha.contents.rates", defaultValue: "出る割合", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name}で出る称号 — 中身の一覧の題。name は ALL やブランドの名前 — 引数: name (string)
        static func contentsTitle(name: String) -> LocalizedStringResource {
            LocalizedStringResource("gacha.contents.title", defaultValue: "\(name)で出る称号", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 引く — 開いたときの帯のボタン
        static var entryDraw: LocalizedStringResource {
            LocalizedStringResource("gacha.entry.draw", defaultValue: "引く", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 毎日10連無料！ — ガチャの入口 (Pデスク・横メニュー・開いたときの帯)
        static var entryFree: LocalizedStringResource {
            LocalizedStringResource("gacha.entry.free", defaultValue: "毎日10連無料！", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// このガチャは全部URになりました — 中身が全部 UR になったガチャを引こうとしたとき
        static var errorAllUr: LocalizedStringResource {
            LocalizedStringResource("gacha.error.all_ur", defaultValue: "このガチャは全部URになりました", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 引けませんでした。通信を確かめてもう一度どうぞ — 称号ガチャ
        static var errorDraw: LocalizedStringResource {
            LocalizedStringResource("gacha.error.draw", defaultValue: "引けませんでした。通信を確かめてもう一度どうぞ", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// もらえませんでした。通信を確かめてもう一度どうぞ — 好きなSSRを選んで、通信に失敗したとき
        static var errorPick: LocalizedStringResource {
            LocalizedStringResource("gacha.error.pick", defaultValue: "もらえませんでした。通信を確かめてもう一度どうぞ", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// うまくいきませんでした — 称号ガチャ
        static var errorTitle: LocalizedStringResource {
            LocalizedStringResource("gacha.error.title", defaultValue: "うまくいきませんでした", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺に付けられませんでした — 称号ガチャ
        static var errorWear: LocalizedStringResource {
            LocalizedStringResource("gacha.error.wear", defaultValue: "名刺に付けられませんでした", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {title} がもう一度出た — もう一度出た UR の名前 — 引数: title (string)
        static func pickAgain(title: String) -> LocalizedStringResource {
            LocalizedStringResource("gacha.pick.again", defaultValue: "\(title) がもう一度出た", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {title} をSSRでもらう — 選んだものをもらうボタン — 引数: title (string)
        static func pickGet(title: String) -> LocalizedStringResource {
            LocalizedStringResource("gacha.pick.get", defaultValue: "\(title) をSSRでもらう", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {title} をURにする — 選んだものを UR にするボタン — 引数: title (string)
        static func pickGetUr(title: String) -> LocalizedStringResource {
            LocalizedStringResource("gacha.pick.get_ur", defaultValue: "\(title) をURにする", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 好きなSSRを選ぶ — URがもう一度出たときに、好きなものを SSR でもらう画面の題
        static var pickTitle: LocalizedStringResource {
            LocalizedStringResource("gacha.pick.title", defaultValue: "好きなSSRを選ぶ", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// URにするSSRを選ぶ — SSR より下が残っていないときの題
        static var pickTitleUr: LocalizedStringResource {
            LocalizedStringResource("gacha.pick.title_ur", defaultValue: "URにするSSRを選ぶ", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ポイントがつくこと — 称号ガチャ
        static var pointsTitle: LocalizedStringResource {
            LocalizedStringResource("gacha.points.title", defaultValue: "ポイントがつくこと", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ブランド — 見出し
        static var poolBrand: LocalizedStringResource {
            LocalizedStringResource("gacha.pool.brand", defaultValue: "ブランド", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 楽曲 — 値段の表の、楽曲のガチャの行
        static var poolSongs: LocalizedStringResource {
            LocalizedStringResource("gacha.pool.songs", defaultValue: "楽曲", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 値段 — 称号ガチャ
        static var ratesCost: LocalizedStringResource {
            LocalizedStringResource("gacha.rates.cost", defaultValue: "値段", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 1回 {one}pt　10連 {ten}pt — 1 回と 10 回の値段 — 引数: one (int), ten (int)
        static func ratesCostValue(one: Int, ten: Int) -> LocalizedStringResource {
            LocalizedStringResource("gacha.rates.cost_value", defaultValue: "1回 \(String(one))pt　10連 \(String(ten))pt", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name}で出るもの — 値段と出る割合の見出し。name は ALL やブランドの名前 — 引数: name (string)
        static func ratesKinds(name: String) -> LocalizedStringResource {
            LocalizedStringResource("gacha.rates.kinds", defaultValue: "\(name)で出るもの", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// レア度 — 称号ガチャ
        static var ratesRarity: LocalizedStringResource {
            LocalizedStringResource("gacha.rates.rarity", defaultValue: "レア度", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// もう一度出たら — 同じ称号がもう一度出たときの決まりの見出し
        static var ratesRepeat: LocalizedStringResource {
            LocalizedStringResource("gacha.rates.repeat", defaultValue: "もう一度出たら", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 値段と出る割合 — 称号ガチャ
        static var ratesTitle: LocalizedStringResource {
            LocalizedStringResource("gacha.rates.title", defaultValue: "値段と出る割合", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// あと{count}pt — 残りの P ポイント (10 回引いたとき) — 引数: count (count)
        static func showBalanceMany(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("gacha.show.balance_many", defaultValue: "あと\(count)pt", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 残り {count}pt — 残りの P ポイント (1 回引いたとき) — 引数: count (count)
        static func showBalanceOne(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("gacha.show.balance_one", defaultValue: "残り \(count)pt", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 昇格 — 同じ称号がもう一度出て、レア度が上がったとき
        static var showRankUp: LocalizedStringResource {
            LocalizedStringResource("gacha.show.rank_up", defaultValue: "昇格", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 称号を見る — 称号ガチャ
        static var showSeeTitles: LocalizedStringResource {
            LocalizedStringResource("gacha.show.see_titles", defaultValue: "称号を見る", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// スキップ — 演出を飛ばすボタン
        static var showSkip: LocalizedStringResource {
            LocalizedStringResource("gacha.show.skip", defaultValue: "スキップ", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タップで開演 — 称号ガチャ
        static var showTapToStart: LocalizedStringResource {
            LocalizedStringResource("gacha.show.tap_to_start", defaultValue: "タップで開演", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺に付けました — 称号ガチャ
        static var showWorn: LocalizedStringResource {
            LocalizedStringResource("gacha.show.worn", defaultValue: "名刺に付けました", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ガチャを引くにはログインが必要です — 称号ガチャ
        static var signIn: LocalizedStringResource {
            LocalizedStringResource("gacha.sign_in", defaultValue: "ガチャを引くにはログインが必要です", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name}のガチャ — 券の読み上げ — 引数: name (string)
        static func ticketA11y(name: String) -> LocalizedStringResource {
            LocalizedStringResource("gacha.ticket.a11y", defaultValue: "\(name)のガチャ", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全部UR — 中身が全部 UR になったガチャ
        static var ticketAllUr: LocalizedStringResource {
            LocalizedStringResource("gacha.ticket.all_ur", defaultValue: "全部UR", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コンプリート — そのガチャの称号を全部集めたときの判子の文字
        static var ticketComplete: LocalizedStringResource {
            LocalizedStringResource("gacha.ticket.complete", defaultValue: "コンプリート", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 出る称号を見る — 券の下の行。押すと中身の一覧
        static var ticketContents: LocalizedStringResource {
            LocalizedStringResource("gacha.ticket.contents", defaultValue: "出る称号を見る", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// あと — 残りの数の前に付く
        static var ticketLeft: LocalizedStringResource {
            LocalizedStringResource("gacha.ticket.left", defaultValue: "あと", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全部URまであと — 全部集めたあと、全部を UR にするまでの残り。後ろに数が付く
        static var ticketToAllUr: LocalizedStringResource {
            LocalizedStringResource("gacha.ticket.to_all_ur", defaultValue: "全部URまであと", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コンプリートまで — 券の見出し。下に残りの数が大きく出る
        static var ticketToComplete: LocalizedStringResource {
            LocalizedStringResource("gacha.ticket.to_complete", defaultValue: "コンプリートまで", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 称号ガチャ — 機能名。ポイントで引いて称号を集める
        static var title: LocalizedStringResource {
            LocalizedStringResource("gacha.title", defaultValue: "称号ガチャ", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全ブランド — ブランドの札の先頭。絞り込まない
        static var titlesAllBrands: LocalizedStringResource {
            LocalizedStringResource("gacha.titles.all_brands", defaultValue: "全ブランド", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// やめる — 何もせず閉じる
        static var titlesCancel: LocalizedStringResource {
            LocalizedStringResource("gacha.titles.cancel", defaultValue: "やめる", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 集めた称号 — 称号ガチャ
        static var titlesCollected: LocalizedStringResource {
            LocalizedStringResource("gacha.titles.collected", defaultValue: "集めた称号", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}枚 — その称号が出た回数 — 引数: count (count)
        static func titlesCopies(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("gacha.titles.copies", defaultValue: "\(count)枚", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まだ称号がありません — 称号ガチャ
        static var titlesEmpty: LocalizedStringResource {
            LocalizedStringResource("gacha.titles.empty", defaultValue: "まだ称号がありません", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ガチャを引くと、曲・アイドル・ユニット・公演の称号が当たります — 称号ガチャ
        static var titlesEmptyNote: LocalizedStringResource {
            LocalizedStringResource("gacha.titles.empty_note", defaultValue: "ガチャを引くと、曲・アイドル・ユニット・公演の称号が当たります", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {rarity} へ — 右端の、レア度へ飛ぶ印の読み上げ — 引数: rarity (string)
        static func titlesJumpA11y(rarity: String) -> LocalizedStringResource {
            LocalizedStringResource("gacha.titles.jump_a11y", defaultValue: "\(rarity) へ", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まだ持っていません — 探して出た、持っていない称号を押したとき
        static var titlesMissing: LocalizedStringResource {
            LocalizedStringResource("gacha.titles.missing", defaultValue: "まだ持っていません", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 付けない — 名刺に称号を付けない
        static var titlesNone: LocalizedStringResource {
            LocalizedStringResource("gacha.titles.none", defaultValue: "付けない", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 見つかりません — 名前で探して、1つも当たらなかったとき
        static var titlesNotFound: LocalizedStringResource {
            LocalizedStringResource("gacha.titles.not_found", defaultValue: "見つかりません", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 新しい順 — 並べ方の切り替え。はじめて出た日の新しい順
        static var titlesOrderNewest: LocalizedStringResource {
            LocalizedStringResource("gacha.titles.order_newest", defaultValue: "新しい順", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// レア度順 — 並べ方の切り替え。英語は短く
        static var titlesOrderRarity: LocalizedStringResource {
            LocalizedStringResource("gacha.titles.order_rarity", defaultValue: "レア度順", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲名・アイドル名 — 集めた称号の検索欄に薄く出す字
        static var titlesSearch: LocalizedStringResource {
            LocalizedStringResource("gacha.titles.search", defaultValue: "曲名・アイドル名", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺から外す — 称号ガチャ
        static var titlesTakeOff: LocalizedStringResource {
            LocalizedStringResource("gacha.titles.take_off", defaultValue: "名刺から外す", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 称号 — 画面の題
        static var titlesTitle: LocalizedStringResource {
            LocalizedStringResource("gacha.titles.title", defaultValue: "称号", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺に付ける — 称号ガチャ
        static var titlesWear: LocalizedStringResource {
            LocalizedStringResource("gacha.titles.wear", defaultValue: "名刺に付ける", table: "Gacha", locale: L10n.locale, bundle: L10n.bundle)
        }
    }
}
