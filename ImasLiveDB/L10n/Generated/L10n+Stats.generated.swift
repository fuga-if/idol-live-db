// 生成物: i18n/catalog/stats.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/stats.json の文言 (表 Stats)
    enum Stats {
        /// 活動量 ・ 出演回数 — 統計 (回収) の画面
        static var activityCast: LocalizedStringResource {
            LocalizedStringResource("stats.activity.cast", defaultValue: "活動量 ・ 出演回数", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 活動量 ・ 披露回数 — 統計 (回収) の画面
        static var activitySongs: LocalizedStringResource {
            LocalizedStringResource("stats.activity.songs", defaultValue: "活動量 ・ 披露回数", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ブランド別の回収率 — 統計 (回収) の画面
        static var byBrand: LocalizedStringResource {
            LocalizedStringResource("stats.by_brand", defaultValue: "ブランド別の回収率", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ver違いは原曲にまとめて数えています。バーを押すと未回収の曲が見られます。 — 統計 (回収) の画面
        static var byBrandFooter: LocalizedStringResource {
            LocalizedStringResource("stats.by_brand.footer", defaultValue: "ver違いは原曲にまとめて数えています。バーを押すと未回収の曲が見られます。", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {brand}の未回収曲を見る — 統計 (回収) の画面 — 引数: brand (string)
        static func byBrandOpenA11y(brand: String) -> LocalizedStringResource {
            LocalizedStringResource("stats.by_brand.open.a11y", defaultValue: "\(brand)の未回収曲を見る", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この公演で聴けるかも — 統計 (回収) の画面
        static var chance: LocalizedStringResource {
            LocalizedStringResource("stats.chance", defaultValue: "この公演で聴けるかも", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 過去に披露 — このあとに「12」「곡」と続く。その公演の出演者が過去に披露した未回収の曲
        static var chancePrefix: LocalizedStringResource {
            LocalizedStringResource("stats.chance.prefix", defaultValue: "過去に披露", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// あなたの回収率 — 統計 (回収) の画面
        static var collection: LocalizedStringResource {
            LocalizedStringResource("stats.collection", defaultValue: "あなたの回収率", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 現地ライブで聴けた曲 — 統計 (回収) の画面
        static var collectionHeard: LocalizedStringResource {
            LocalizedStringResource("stats.collection.heard", defaultValue: "現地ライブで聴けた曲", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 披露済みの曲 — ライブで歌われたことのある曲
        static var collectionPerformed: LocalizedStringResource {
            LocalizedStringResource("stats.collection.performed", defaultValue: "披露済みの曲", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブで披露された曲のうち {percent}% を回収 — 統計 (回収) の画面 — 引数: percent (int)
        static func collectionPerformedNote(percent: Int) -> LocalizedStringResource {
            LocalizedStringResource("stats.collection.performed_note", defaultValue: "ライブで披露された曲のうち \(String(percent))% を回収", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// カードでシェア — 統計 (回収) の画面
        static var collectionShare: LocalizedStringResource {
            LocalizedStringResource("stats.collection.share", defaultValue: "カードでシェア", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コミュニティの熱量 — 見出し。人気・急上昇などの順位
        static var heat: LocalizedStringResource {
            LocalizedStringResource("stats.heat", defaultValue: "コミュニティの熱量", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 最新の動き — 統計 (回収) の画面
        static var latest: LocalizedStringResource {
            LocalizedStringResource("stats.latest", defaultValue: "最新の動き", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 最新公演 — 統計 (回収) の画面
        static var latestBadge: LocalizedStringResource {
            LocalizedStringResource("stats.latest.badge", defaultValue: "最新公演", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セトリを見る — 統計 (回収) の画面
        static var latestOpenSetlist: LocalizedStringResource {
            LocalizedStringResource("stats.latest.open_setlist", defaultValue: "セトリを見る", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セトリ {count}曲 — 統計 (回収) の画面 — 引数: count (count)
        static func latestSetlistCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("stats.latest.setlist_count", defaultValue: "セトリ \(count)曲", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// すべて — ブランドで絞らない
        static var rankingAllBrands: LocalizedStringResource {
            LocalizedStringResource("stats.ranking.all_brands", defaultValue: "すべて", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まだデータがありません — 統計 (回収) の画面
        static var rankingEmpty: LocalizedStringResource {
            LocalizedStringResource("stats.ranking.empty", defaultValue: "まだデータがありません", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// お気に入りや再生が増えると、ここにランキングが表示されます。 — 統計 (回収) の画面
        static var rankingEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("stats.ranking.empty_message", defaultValue: "お気に入りや再生が増えると、ここにランキングが表示されます。", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ランキングを取得できませんでした — 統計 (回収) の画面
        static var rankingFailed: LocalizedStringResource {
            LocalizedStringResource("stats.ranking.failed", defaultValue: "ランキングを取得できませんでした", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 通信を確かめてもう一度開いてください。 — 統計 (回収) の画面
        static var rankingFailedMessage: LocalizedStringResource {
            LocalizedStringResource("stats.ranking.failed_message", defaultValue: "通信を確かめてもう一度開いてください。", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// お気に入り — 統計 (回収) の画面
        static var rankingFavorites: LocalizedStringResource {
            LocalizedStringResource("stats.ranking.favorites", defaultValue: "お気に入り", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// フル再生 — 曲を最後まで再生した回数
        static var rankingFull: LocalizedStringResource {
            LocalizedStringResource("stats.ranking.full", defaultValue: "フル再生", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 人気 — 統計 (回収) の画面
        static var rankingPopular: LocalizedStringResource {
            LocalizedStringResource("stats.ranking.popular", defaultValue: "人気", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 試聴 — 統計 (回収) の画面
        static var rankingPreview: LocalizedStringResource {
            LocalizedStringResource("stats.ranking.preview", defaultValue: "試聴", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {year}年{month}月{day}日から集計 — 統計 (回収) の画面。month は月の数か名前 (monthLabel) — 引数: year (string), month (string), day (int)
        static func rankingSince(year: String, month: String, day: Int) -> LocalizedStringResource {
            LocalizedStringResource("stats.ranking.since", defaultValue: "\(year)年\(month)月\(String(day))日から集計", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// みんなの曲ランキング — 統計 (回収) の画面
        static var rankingTitle: LocalizedStringResource {
            LocalizedStringResource("stats.ranking.title", defaultValue: "みんなの曲ランキング", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 急上昇 — 統計 (回収) の画面
        static var rankingTrending: LocalizedStringResource {
            LocalizedStringResource("stats.ranking.trending", defaultValue: "急上昇", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 回/今週 — 数の単位
        static var rankingUnitWeek: LocalizedStringResource {
            LocalizedStringResource("stats.ranking.unit_week", defaultValue: "回/今週", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// マスタ規模 ・ ブランド別楽曲数 — 統計 (回収) の画面
        static var scaleBrandSongs: LocalizedStringResource {
            LocalizedStringResource("stats.scale.brand_songs", defaultValue: "マスタ規模 ・ ブランド別楽曲数", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全体 — 統計 (回収) の画面
        static var scopeAll: LocalizedStringResource {
            LocalizedStringResource("stats.scope.all", defaultValue: "全体", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全ブランド — 統計 (回収) の画面
        static var scopeAllBrands: LocalizedStringResource {
            LocalizedStringResource("stats.scope.all_brands", defaultValue: "全ブランド", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当のオリ曲 — 統計 (回収) の画面
        static var scopeMyPick: LocalizedStringResource {
            LocalizedStringResource("stats.scope.my_pick", defaultValue: "担当のオリ曲", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// すべて見る — 統計 (回収) の画面
        static var seeAll: LocalizedStringResource {
            LocalizedStringResource("stats.see_all", defaultValue: "すべて見る", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {songs}曲 — 未回収の曲の数 — 引数: songs (int)
        static func songCount(songs: Int) -> LocalizedStringResource {
            LocalizedStringResource("stats.song_count", defaultValue: "\(String(songs))曲", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 回収ダッシュボード — 画面の題
        static var title: LocalizedStringResource {
            LocalizedStringResource("stats.title", defaultValue: "回収ダッシュボード", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まだ生で聴けていない曲 — 統計 (回収) の画面
        static var uncollected: LocalizedStringResource {
            LocalizedStringResource("stats.uncollected", defaultValue: "まだ生で聴けていない曲", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全曲（{percent}%） — 回収率 — 引数: percent (int)
        static func uncollectedAllPercent(percent: Int) -> LocalizedStringResource {
            LocalizedStringResource("stats.uncollected.all_percent", defaultValue: "全曲（\(String(percent))%）", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コンプリート！ — 統計 (回収) の画面
        static var uncollectedComplete: LocalizedStringResource {
            LocalizedStringResource("stats.uncollected.complete", defaultValue: "コンプリート！", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ここにある曲はすべて生で聴けています。 — 統計 (回収) の画面
        static var uncollectedCompleteMessage: LocalizedStringResource {
            LocalizedStringResource("stats.uncollected.complete_message", defaultValue: "ここにある曲はすべて生で聴けています。", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当曲はコンプリート！ — 統計 (回収) の画面
        static var uncollectedCompleteMyPick: LocalizedStringResource {
            LocalizedStringResource("stats.uncollected.complete_my_pick", defaultValue: "担当曲はコンプリート！", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 未回収曲を読み込めませんでした — 統計 (回収) の画面
        static var uncollectedFailed: LocalizedStringResource {
            LocalizedStringResource("stats.uncollected.failed", defaultValue: "未回収曲を読み込めませんでした", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// もう一度開いてください。 — 統計 (回収) の画面
        static var uncollectedFailedMessage: LocalizedStringResource {
            LocalizedStringResource("stats.uncollected.failed_message", defaultValue: "もう一度開いてください。", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 参加ライブを記録すると、未回収曲がここに並びます。 — 統計 (回収) の画面
        static var uncollectedHintAll: LocalizedStringResource {
            LocalizedStringResource("stats.uncollected.hint_all", defaultValue: "参加ライブを記録すると、未回収曲がここに並びます。", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 参加ライブを記録すると、担当のオリ曲の回収状況がここに出ます。 — 統計 (回収) の画面
        static var uncollectedHintMyPick: LocalizedStringResource {
            LocalizedStringResource("stats.uncollected.hint_my_pick", defaultValue: "参加ライブを記録すると、担当のオリ曲の回収状況がここに出ます。", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当 {collected}/{total} — 担当の曲の回収した数/全部の数 — 引数: collected (int), total (int)
        static func uncollectedMyPickCount(collected: Int, total: Int) -> LocalizedStringResource {
            LocalizedStringResource("stats.uncollected.my_pick_count", defaultValue: "担当 \(String(collected))/\(String(total))", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当がその曲の原曲を歌っているものを数えます。ソロVer. などの ver 違いだけで歌っている曲は入りません。 — 統計 (回収) の画面
        static var uncollectedMyPickNote: LocalizedStringResource {
            LocalizedStringResource("stats.uncollected.my_pick_note", defaultValue: "担当がその曲の原曲を歌っているものを数えます。ソロVer. などの ver 違いだけで歌っている曲は入りません。", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 未回収曲はありません — 統計 (回収) の画面
        static var uncollectedNone: LocalizedStringResource {
            LocalizedStringResource("stats.uncollected.none", defaultValue: "未回収曲はありません", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 回収できる曲 — 統計 (回収) の画面
        static var uncollectedPerformed: LocalizedStringResource {
            LocalizedStringResource("stats.uncollected.performed", defaultValue: "回収できる曲", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブで披露されたことのある曲です。披露の多い順。 — 統計 (回収) の画面
        static var uncollectedPerformedFooter: LocalizedStringResource {
            LocalizedStringResource("stats.uncollected.performed_footer", defaultValue: "ライブで披露されたことのある曲です。披露の多い順。", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 披露済み（{percent}%） — 回収率 — 引数: percent (int)
        static func uncollectedPerformedPercent(percent: Int) -> LocalizedStringResource {
            LocalizedStringResource("stats.uncollected.performed_percent", defaultValue: "披露済み（\(String(percent))%）", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name}の未回収 — name はブランドの名前など — 引数: name (string)
        static func uncollectedTitle(name: String) -> LocalizedStringResource {
            LocalizedStringResource("stats.uncollected.title", defaultValue: "\(name)の未回収", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name}の未回収 {count}曲 — name はブランドの名前など — 引数: name (string), count (int)
        static func uncollectedTitleCount(name: String, count: Int) -> LocalizedStringResource {
            LocalizedStringResource("stats.uncollected.title_count", defaultValue: "\(name)の未回収 \(String(count))曲", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まだ披露されていない曲 — 統計 (回収) の画面
        static var uncollectedUnperformed: LocalizedStringResource {
            LocalizedStringResource("stats.uncollected.unperformed", defaultValue: "まだ披露されていない曲", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// リアルライブでまだ一度も披露されていない曲です。 — 統計 (回収) の画面
        static var uncollectedUnperformedFooter: LocalizedStringResource {
            LocalizedStringResource("stats.uncollected.unperformed_footer", defaultValue: "リアルライブでまだ一度も披露されていない曲です。", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ユニットVer.・Game Size などの ver 違いは原曲にまとめて数えます。どれか 1 つを生で聴けば回収です。 — 統計 (回収) の画面
        static var uncollectedVariantsNote: LocalizedStringResource {
            LocalizedStringResource("stats.uncollected.variants_note", defaultValue: "ユニットVer.・Game Size などの ver 違いは原曲にまとめて数えます。どれか 1 つを生で聴けば回収です。", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 本 — 折ったサイリウムの本数の単位
        static var unitGlowsticks: LocalizedStringResource {
            LocalizedStringResource("stats.unit.glowsticks", defaultValue: "本", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 回披露 — 披露回数の単位
        static var unitPerformed: LocalizedStringResource {
            LocalizedStringResource("stats.unit.performed", defaultValue: "回披露", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演 — 出演した公演の数の単位
        static var unitShows: LocalizedStringResource {
            LocalizedStringResource("stats.unit.shows", defaultValue: "公演", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲 — 数の単位
        static var unitSongs: LocalizedStringResource {
            LocalizedStringResource("stats.unit.songs", defaultValue: "曲", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 回 — 数の単位
        static var unitTimes: LocalizedStringResource {
            LocalizedStringResource("stats.unit.times", defaultValue: "回", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 未披露 — 一度も披露されていない曲の札
        static var unperformed: LocalizedStringResource {
            LocalizedStringResource("stats.unperformed", defaultValue: "未披露", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ver違い — ソロVer. など、同じ原曲の別バージョン
        static var variants: LocalizedStringResource {
            LocalizedStringResource("stats.variants", defaultValue: "ver違い", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ver違い {count} — ソロVer. など、同じ原曲の別バージョンの数 — 引数: count (int)
        static func variantsCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("stats.variants_count", defaultValue: "ver違い \(String(count))", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}曲・すべて未回収 — 統計 (回収) の画面 — 引数: count (count)
        static func variantsUncollected(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("stats.variants_uncollected", defaultValue: "\(count)曲・すべて未回収", table: "Stats", locale: L10n.locale, bundle: L10n.bundle)
        }
    }
}
