// 生成物: i18n/catalog/stats.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/stats.json の文言 (表 Stats)
    enum Stats {
        /// 活動量 ・ 出演回数 — 統計 (回収) の画面
        static var activityCast: LocalizedStringResource {
            LocalizedStringResource("stats.activity.cast", defaultValue: "活動量 ・ 出演回数", table: "Stats", bundle: L10n.bundle)
        }
        /// 活動量 ・ 披露回数 — 統計 (回収) の画面
        static var activitySongs: LocalizedStringResource {
            LocalizedStringResource("stats.activity.songs", defaultValue: "活動量 ・ 披露回数", table: "Stats", bundle: L10n.bundle)
        }
        /// ブランド別の回収率 — 統計 (回収) の画面
        static var byBrand: LocalizedStringResource {
            LocalizedStringResource("stats.by_brand", defaultValue: "ブランド別の回収率", table: "Stats", bundle: L10n.bundle)
        }
        /// ver違いは原曲にまとめて数えています。バーを押すと未回収の曲が見られます。 — 統計 (回収) の画面
        static var byBrandFooter: LocalizedStringResource {
            LocalizedStringResource("stats.by_brand.footer", defaultValue: "ver違いは原曲にまとめて数えています。バーを押すと未回収の曲が見られます。", table: "Stats", bundle: L10n.bundle)
        }
        /// {brand}の未回収曲を見る — 統計 (回収) の画面 — 引数: brand (string)
        static func byBrandOpenA11y(brand: String) -> LocalizedStringResource {
            LocalizedStringResource("stats.by_brand.open.a11y", defaultValue: "\(brand)の未回収曲を見る", table: "Stats", bundle: L10n.bundle)
        }
        /// この公演で聴けるかも — 統計 (回収) の画面
        static var chance: LocalizedStringResource {
            LocalizedStringResource("stats.chance", defaultValue: "この公演で聴けるかも", table: "Stats", bundle: L10n.bundle)
        }
        /// 過去に披露 — このあとに「12」「곡」と続く。その公演の出演者が過去に披露した未回収の曲
        static var chancePrefix: LocalizedStringResource {
            LocalizedStringResource("stats.chance.prefix", defaultValue: "過去に披露", table: "Stats", bundle: L10n.bundle)
        }
        /// あなたの回収率 — 統計 (回収) の画面
        static var collection: LocalizedStringResource {
            LocalizedStringResource("stats.collection", defaultValue: "あなたの回収率", table: "Stats", bundle: L10n.bundle)
        }
        /// 現地ライブで聴けた曲 — 統計 (回収) の画面
        static var collectionHeard: LocalizedStringResource {
            LocalizedStringResource("stats.collection.heard", defaultValue: "現地ライブで聴けた曲", table: "Stats", bundle: L10n.bundle)
        }
        /// 披露済みの曲 — ライブで歌われたことのある曲
        static var collectionPerformed: LocalizedStringResource {
            LocalizedStringResource("stats.collection.performed", defaultValue: "披露済みの曲", table: "Stats", bundle: L10n.bundle)
        }
        /// ライブで披露された曲のうち {percent}% を回収 — 統計 (回収) の画面 — 引数: percent (int)
        static func collectionPerformedNote(percent: Int) -> LocalizedStringResource {
            LocalizedStringResource("stats.collection.performed_note", defaultValue: "ライブで披露された曲のうち \(String(percent))% を回収", table: "Stats", bundle: L10n.bundle)
        }
        /// カードでシェア — 統計 (回収) の画面
        static var collectionShare: LocalizedStringResource {
            LocalizedStringResource("stats.collection.share", defaultValue: "カードでシェア", table: "Stats", bundle: L10n.bundle)
        }
        /// コミュニティの熱量 — 見出し。人気・急上昇などの順位
        static var heat: LocalizedStringResource {
            LocalizedStringResource("stats.heat", defaultValue: "コミュニティの熱量", table: "Stats", bundle: L10n.bundle)
        }
        /// 最新の動き — 統計 (回収) の画面
        static var latest: LocalizedStringResource {
            LocalizedStringResource("stats.latest", defaultValue: "最新の動き", table: "Stats", bundle: L10n.bundle)
        }
        /// 最新公演 — 統計 (回収) の画面
        static var latestBadge: LocalizedStringResource {
            LocalizedStringResource("stats.latest.badge", defaultValue: "最新公演", table: "Stats", bundle: L10n.bundle)
        }
        /// セトリを見る — 統計 (回収) の画面
        static var latestOpenSetlist: LocalizedStringResource {
            LocalizedStringResource("stats.latest.open_setlist", defaultValue: "セトリを見る", table: "Stats", bundle: L10n.bundle)
        }
        /// セトリ {count}曲 — 統計 (回収) の画面 — 引数: count (count)
        static func latestSetlistCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("stats.latest.setlist_count", defaultValue: "セトリ \(count)曲", table: "Stats", bundle: L10n.bundle)
        }
        /// すべて — ブランドで絞らない
        static var rankingAllBrands: LocalizedStringResource {
            LocalizedStringResource("stats.ranking.all_brands", defaultValue: "すべて", table: "Stats", bundle: L10n.bundle)
        }
        /// まだデータがありません — 統計 (回収) の画面
        static var rankingEmpty: LocalizedStringResource {
            LocalizedStringResource("stats.ranking.empty", defaultValue: "まだデータがありません", table: "Stats", bundle: L10n.bundle)
        }
        /// お気に入りや再生が増えると、ここにランキングが表示されます。 — 統計 (回収) の画面
        static var rankingEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("stats.ranking.empty_message", defaultValue: "お気に入りや再生が増えると、ここにランキングが表示されます。", table: "Stats", bundle: L10n.bundle)
        }
        /// ランキングを取得できませんでした — 統計 (回収) の画面
        static var rankingFailed: LocalizedStringResource {
            LocalizedStringResource("stats.ranking.failed", defaultValue: "ランキングを取得できませんでした", table: "Stats", bundle: L10n.bundle)
        }
        /// 通信を確かめてもう一度開いてください。 — 統計 (回収) の画面
        static var rankingFailedMessage: LocalizedStringResource {
            LocalizedStringResource("stats.ranking.failed_message", defaultValue: "通信を確かめてもう一度開いてください。", table: "Stats", bundle: L10n.bundle)
        }
        /// お気に入り — 統計 (回収) の画面
        static var rankingFavorites: LocalizedStringResource {
            LocalizedStringResource("stats.ranking.favorites", defaultValue: "お気に入り", table: "Stats", bundle: L10n.bundle)
        }
        /// フル再生 — 曲を最後まで再生した回数
        static var rankingFull: LocalizedStringResource {
            LocalizedStringResource("stats.ranking.full", defaultValue: "フル再生", table: "Stats", bundle: L10n.bundle)
        }
        /// 人気 — 統計 (回収) の画面
        static var rankingPopular: LocalizedStringResource {
            LocalizedStringResource("stats.ranking.popular", defaultValue: "人気", table: "Stats", bundle: L10n.bundle)
        }
        /// 試聴 — 統計 (回収) の画面
        static var rankingPreview: LocalizedStringResource {
            LocalizedStringResource("stats.ranking.preview", defaultValue: "試聴", table: "Stats", bundle: L10n.bundle)
        }
        /// {year}年{month}月{day}日から集計 — 統計 (回収) の画面 — 引数: year (string), month (int), day (int)
        static func rankingSince(year: String, month: Int, day: Int) -> LocalizedStringResource {
            LocalizedStringResource("stats.ranking.since", defaultValue: "\(year)年\(String(month))月\(String(day))日から集計", table: "Stats", bundle: L10n.bundle)
        }
        /// みんなの曲ランキング — 統計 (回収) の画面
        static var rankingTitle: LocalizedStringResource {
            LocalizedStringResource("stats.ranking.title", defaultValue: "みんなの曲ランキング", table: "Stats", bundle: L10n.bundle)
        }
        /// 急上昇 — 統計 (回収) の画面
        static var rankingTrending: LocalizedStringResource {
            LocalizedStringResource("stats.ranking.trending", defaultValue: "急上昇", table: "Stats", bundle: L10n.bundle)
        }
        /// 回/今週 — 数の単位
        static var rankingUnitWeek: LocalizedStringResource {
            LocalizedStringResource("stats.ranking.unit_week", defaultValue: "回/今週", table: "Stats", bundle: L10n.bundle)
        }
        /// マスタ規模 ・ ブランド別楽曲数 — 統計 (回収) の画面
        static var scaleBrandSongs: LocalizedStringResource {
            LocalizedStringResource("stats.scale.brand_songs", defaultValue: "マスタ規模 ・ ブランド別楽曲数", table: "Stats", bundle: L10n.bundle)
        }
        /// 全体 — 統計 (回収) の画面
        static var scopeAll: LocalizedStringResource {
            LocalizedStringResource("stats.scope.all", defaultValue: "全体", table: "Stats", bundle: L10n.bundle)
        }
        /// 全ブランド — 統計 (回収) の画面
        static var scopeAllBrands: LocalizedStringResource {
            LocalizedStringResource("stats.scope.all_brands", defaultValue: "全ブランド", table: "Stats", bundle: L10n.bundle)
        }
        /// 担当のオリ曲 — 統計 (回収) の画面
        static var scopeMyPick: LocalizedStringResource {
            LocalizedStringResource("stats.scope.my_pick", defaultValue: "担当のオリ曲", table: "Stats", bundle: L10n.bundle)
        }
        /// すべて見る — 統計 (回収) の画面
        static var seeAll: LocalizedStringResource {
            LocalizedStringResource("stats.see_all", defaultValue: "すべて見る", table: "Stats", bundle: L10n.bundle)
        }
        /// 画像{count}枚とリンクをシェア — 回収をシェアする画面のボタン — 引数: count (count)
        static func shareActionBoth(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("stats.share.action.both", defaultValue: "画像\(count)枚とリンクをシェア", table: "Stats", bundle: L10n.bundle)
        }
        /// 画像{count}枚をシェア — 回収をシェアする画面のボタン — 引数: count (count)
        static func shareActionImages(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("stats.share.action.images", defaultValue: "画像\(count)枚をシェア", table: "Stats", bundle: L10n.bundle)
        }
        /// リンクをシェア — 回収をシェアする画面のボタン
        static var shareActionLink: LocalizedStringResource {
            LocalizedStringResource("stats.share.action.link", defaultValue: "リンクをシェア", table: "Stats", bundle: L10n.bundle)
        }
        /// 全曲 — シェアの画像の中の文字
        static var shareImageAll: LocalizedStringResource {
            LocalizedStringResource("stats.share.image.all", defaultValue: "全曲", table: "Stats", bundle: L10n.bundle)
        }
        /// 現地で聴けた曲 — シェアの画像の中の文字
        static var shareImageHeard: LocalizedStringResource {
            LocalizedStringResource("stats.share.image.heard", defaultValue: "現地で聴けた曲", table: "Stats", bundle: L10n.bundle)
        }
        /// ライブで聴けた曲 — シェアの画像の中の文字。配信の参加も数える設定のとき
        static var shareImageHeardAny: LocalizedStringResource {
            LocalizedStringResource("stats.share.image.heard_any", defaultValue: "ライブで聴けた曲", table: "Stats", bundle: L10n.bundle)
        }
        /// 回収できる曲　{count}曲 — シェアの画像の中の文字 — 引数: count (count)
        static func shareImageList(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("stats.share.image.list", defaultValue: "回収できる曲　\(count)曲", table: "Stats", bundle: L10n.bundle)
        }
        /// 回収できる曲　{all}曲のうち、披露の多い{shown}曲 — シェアの画像の中の文字。全部は載らないとき — 引数: all (int), shown (int)
        static func shareImageListPart(all: Int, shown: Int) -> LocalizedStringResource {
            LocalizedStringResource("stats.share.image.list_part", defaultValue: "回収できる曲　\(String(all))曲のうち、披露の多い\(String(shown))曲", table: "Stats", bundle: L10n.bundle)
        }
        /// 披露済み — シェアの画像の中の文字
        static var shareImagePerformed: LocalizedStringResource {
            LocalizedStringResource("stats.share.image.performed", defaultValue: "披露済み", table: "Stats", bundle: L10n.bundle)
        }
        /// 回収率の画像 — 回収をシェアする画面の画像の読み上げ
        static var shareImageRate: LocalizedStringResource {
            LocalizedStringResource("stats.share.image.rate", defaultValue: "回収率の画像", table: "Stats", bundle: L10n.bundle)
        }
        /// {name}の未回収 — シェアの画像の中の文字の題。name はブランドの名前など — 引数: name (string)
        static func shareImageUncollected(name: String) -> LocalizedStringResource {
            LocalizedStringResource("stats.share.image.uncollected", defaultValue: "\(name)の未回収", table: "Stats", bundle: L10n.bundle)
        }
        /// リンクも付ける — 回収をシェアする画面
        static var shareLink: LocalizedStringResource {
            LocalizedStringResource("stats.share.link", defaultValue: "リンクも付ける", table: "Stats", bundle: L10n.bundle)
        }
        /// リンクを知っている人は、Webで未回収の曲を全部見られます。参加した公演は出ません。 — 回収をシェアする画面。リンクを付けると誰に何が見えるか
        static var shareLinkNote: LocalizedStringResource {
            LocalizedStringResource("stats.share.link.note", defaultValue: "リンクを知っている人は、Webで未回収の曲を全部見られます。参加した公演は出ません。", table: "Stats", bundle: L10n.bundle)
        }
        /// ログインすると、リンクも付けられます。 — 回収をシェアする画面。ログインしていないとき
        static var shareLinkSignedOut: LocalizedStringResource {
            LocalizedStringResource("stats.share.link.signed_out", defaultValue: "ログインすると、リンクも付けられます。", table: "Stats", bundle: L10n.bundle)
        }
        /// リンクを作れませんでした。少し時間をおいてもう一度試してください。 — 回収をシェアする画面
        static var shareLinkFailed: LocalizedStringResource {
            LocalizedStringResource("stats.share.link_failed", defaultValue: "リンクを作れませんでした。少し時間をおいてもう一度試してください。", table: "Stats", bundle: L10n.bundle)
        }
        /// 置けるリンクの数がいっぱいです。使っていないリンクを消してください。 — 回収をシェアする画面
        static var shareLinkFull: LocalizedStringResource {
            LocalizedStringResource("stats.share.link_full", defaultValue: "置けるリンクの数がいっぱいです。使っていないリンクを消してください。", table: "Stats", bundle: L10n.bundle)
        }
        /// シェアしたリンク — 回収をシェアする画面。作ったリンクの一覧
        static var shareLinks: LocalizedStringResource {
            LocalizedStringResource("stats.share.links", defaultValue: "シェアしたリンク", table: "Stats", bundle: L10n.bundle)
        }
        /// {count}件 — 回収をシェアする画面 — 引数: count (count)
        static func shareLinksCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("stats.share.links.count", defaultValue: "\(count)件", table: "Stats", bundle: L10n.bundle)
        }
        /// 消す — 回収をシェアする画面
        static var shareLinksDelete: LocalizedStringResource {
            LocalizedStringResource("stats.share.links.delete", defaultValue: "消す", table: "Stats", bundle: L10n.bundle)
        }
        /// 消せませんでした。少し時間をおいてもう一度試してください。 — 回収をシェアする画面
        static var shareLinksDeleteFailed: LocalizedStringResource {
            LocalizedStringResource("stats.share.links.delete_failed", defaultValue: "消せませんでした。少し時間をおいてもう一度試してください。", table: "Stats", bundle: L10n.bundle)
        }
        /// シェアしたリンクはありません — 回収をシェアする画面
        static var shareLinksEmpty: LocalizedStringResource {
            LocalizedStringResource("stats.share.links.empty", defaultValue: "シェアしたリンクはありません", table: "Stats", bundle: L10n.bundle)
        }
        /// リンクを読み込めませんでした。通信を確かめてもう一度開いてください。 — 回収をシェアする画面
        static var shareLinksFailed: LocalizedStringResource {
            LocalizedStringResource("stats.share.links.failed", defaultValue: "リンクを読み込めませんでした。通信を確かめてもう一度開いてください。", table: "Stats", bundle: L10n.bundle)
        }
        /// 名前あり — 回収をシェアする画面。名前を出しているリンク
        static var shareLinksNamed: LocalizedStringResource {
            LocalizedStringResource("stats.share.links.named", defaultValue: "名前あり", table: "Stats", bundle: L10n.bundle)
        }
        /// 消すと、リンクを開いても見られなくなります。反映まで1分ほどかかることがあります。 — 回収をシェアする画面
        static var shareLinksNote: LocalizedStringResource {
            LocalizedStringResource("stats.share.links.note", defaultValue: "消すと、リンクを開いても見られなくなります。反映まで1分ほどかかることがあります。", table: "Stats", bundle: L10n.bundle)
        }
        /// 名前を出す — 回収をシェアする画面
        static var shareName: LocalizedStringResource {
            LocalizedStringResource("stats.share.name", defaultValue: "名前を出す", table: "Stats", bundle: L10n.bundle)
        }
        /// ブログの名前を、画像とリンク先に出します。 — 回収をシェアする画面
        static var shareNameNote: LocalizedStringResource {
            LocalizedStringResource("stats.share.name.note", defaultValue: "ブログの名前を、画像とリンク先に出します。", table: "Stats", bundle: L10n.bundle)
        }
        /// 未回収の曲の範囲 — 回収をシェアする画面
        static var shareScope: LocalizedStringResource {
            LocalizedStringResource("stats.share.scope", defaultValue: "未回収の曲の範囲", table: "Stats", bundle: L10n.bundle)
        }
        /// 回収をシェア — 回収をシェアする画面の題
        static var shareTitle: LocalizedStringResource {
            LocalizedStringResource("stats.share.title", defaultValue: "回収をシェア", table: "Stats", bundle: L10n.bundle)
        }
        /// {songs}曲 — 未回収の曲の数 — 引数: songs (int)
        static func songCount(songs: Int) -> LocalizedStringResource {
            LocalizedStringResource("stats.song_count", defaultValue: "\(String(songs))曲", table: "Stats", bundle: L10n.bundle)
        }
        /// 回収ダッシュボード — 画面の題
        static var title: LocalizedStringResource {
            LocalizedStringResource("stats.title", defaultValue: "回収ダッシュボード", table: "Stats", bundle: L10n.bundle)
        }
        /// まだ生で聴けていない曲 — 統計 (回収) の画面
        static var uncollected: LocalizedStringResource {
            LocalizedStringResource("stats.uncollected", defaultValue: "まだ生で聴けていない曲", table: "Stats", bundle: L10n.bundle)
        }
        /// 全曲（{percent}%） — 回収率 — 引数: percent (int)
        static func uncollectedAllPercent(percent: Int) -> LocalizedStringResource {
            LocalizedStringResource("stats.uncollected.all_percent", defaultValue: "全曲（\(String(percent))%）", table: "Stats", bundle: L10n.bundle)
        }
        /// コンプリート！ — 統計 (回収) の画面
        static var uncollectedComplete: LocalizedStringResource {
            LocalizedStringResource("stats.uncollected.complete", defaultValue: "コンプリート！", table: "Stats", bundle: L10n.bundle)
        }
        /// ここにある曲はすべて生で聴けています。 — 統計 (回収) の画面
        static var uncollectedCompleteMessage: LocalizedStringResource {
            LocalizedStringResource("stats.uncollected.complete_message", defaultValue: "ここにある曲はすべて生で聴けています。", table: "Stats", bundle: L10n.bundle)
        }
        /// 担当曲はコンプリート！ — 統計 (回収) の画面
        static var uncollectedCompleteMyPick: LocalizedStringResource {
            LocalizedStringResource("stats.uncollected.complete_my_pick", defaultValue: "担当曲はコンプリート！", table: "Stats", bundle: L10n.bundle)
        }
        /// 未回収曲を読み込めませんでした — 統計 (回収) の画面
        static var uncollectedFailed: LocalizedStringResource {
            LocalizedStringResource("stats.uncollected.failed", defaultValue: "未回収曲を読み込めませんでした", table: "Stats", bundle: L10n.bundle)
        }
        /// もう一度開いてください。 — 統計 (回収) の画面
        static var uncollectedFailedMessage: LocalizedStringResource {
            LocalizedStringResource("stats.uncollected.failed_message", defaultValue: "もう一度開いてください。", table: "Stats", bundle: L10n.bundle)
        }
        /// 参加ライブを記録すると、未回収曲がここに並びます。 — 統計 (回収) の画面
        static var uncollectedHintAll: LocalizedStringResource {
            LocalizedStringResource("stats.uncollected.hint_all", defaultValue: "参加ライブを記録すると、未回収曲がここに並びます。", table: "Stats", bundle: L10n.bundle)
        }
        /// 参加ライブを記録すると、担当のオリ曲の回収状況がここに出ます。 — 統計 (回収) の画面
        static var uncollectedHintMyPick: LocalizedStringResource {
            LocalizedStringResource("stats.uncollected.hint_my_pick", defaultValue: "参加ライブを記録すると、担当のオリ曲の回収状況がここに出ます。", table: "Stats", bundle: L10n.bundle)
        }
        /// 担当 {collected}/{total} — 担当の曲の回収した数/全部の数 — 引数: collected (int), total (int)
        static func uncollectedMyPickCount(collected: Int, total: Int) -> LocalizedStringResource {
            LocalizedStringResource("stats.uncollected.my_pick_count", defaultValue: "担当 \(String(collected))/\(String(total))", table: "Stats", bundle: L10n.bundle)
        }
        /// 担当がその曲の原曲を歌っているものを数えます。ソロVer. などの ver 違いだけで歌っている曲は入りません。 — 統計 (回収) の画面
        static var uncollectedMyPickNote: LocalizedStringResource {
            LocalizedStringResource("stats.uncollected.my_pick_note", defaultValue: "担当がその曲の原曲を歌っているものを数えます。ソロVer. などの ver 違いだけで歌っている曲は入りません。", table: "Stats", bundle: L10n.bundle)
        }
        /// 未回収曲はありません — 統計 (回収) の画面
        static var uncollectedNone: LocalizedStringResource {
            LocalizedStringResource("stats.uncollected.none", defaultValue: "未回収曲はありません", table: "Stats", bundle: L10n.bundle)
        }
        /// 回収できる曲 — 統計 (回収) の画面
        static var uncollectedPerformed: LocalizedStringResource {
            LocalizedStringResource("stats.uncollected.performed", defaultValue: "回収できる曲", table: "Stats", bundle: L10n.bundle)
        }
        /// ライブで披露されたことのある曲です。披露の多い順。 — 統計 (回収) の画面
        static var uncollectedPerformedFooter: LocalizedStringResource {
            LocalizedStringResource("stats.uncollected.performed_footer", defaultValue: "ライブで披露されたことのある曲です。披露の多い順。", table: "Stats", bundle: L10n.bundle)
        }
        /// 披露済み（{percent}%） — 回収率 — 引数: percent (int)
        static func uncollectedPerformedPercent(percent: Int) -> LocalizedStringResource {
            LocalizedStringResource("stats.uncollected.performed_percent", defaultValue: "披露済み（\(String(percent))%）", table: "Stats", bundle: L10n.bundle)
        }
        /// {name}の未回収 — name はブランドの名前など — 引数: name (string)
        static func uncollectedTitle(name: String) -> LocalizedStringResource {
            LocalizedStringResource("stats.uncollected.title", defaultValue: "\(name)の未回収", table: "Stats", bundle: L10n.bundle)
        }
        /// {name}の未回収 {count}曲 — name はブランドの名前など — 引数: name (string), count (int)
        static func uncollectedTitleCount(name: String, count: Int) -> LocalizedStringResource {
            LocalizedStringResource("stats.uncollected.title_count", defaultValue: "\(name)の未回収 \(String(count))曲", table: "Stats", bundle: L10n.bundle)
        }
        /// まだ披露されていない曲 — 統計 (回収) の画面
        static var uncollectedUnperformed: LocalizedStringResource {
            LocalizedStringResource("stats.uncollected.unperformed", defaultValue: "まだ披露されていない曲", table: "Stats", bundle: L10n.bundle)
        }
        /// リアルライブでまだ一度も披露されていない曲です。 — 統計 (回収) の画面
        static var uncollectedUnperformedFooter: LocalizedStringResource {
            LocalizedStringResource("stats.uncollected.unperformed_footer", defaultValue: "リアルライブでまだ一度も披露されていない曲です。", table: "Stats", bundle: L10n.bundle)
        }
        /// ユニットVer.・Game Size などの ver 違いは原曲にまとめて数えます。どれか 1 つを生で聴けば回収です。 — 統計 (回収) の画面
        static var uncollectedVariantsNote: LocalizedStringResource {
            LocalizedStringResource("stats.uncollected.variants_note", defaultValue: "ユニットVer.・Game Size などの ver 違いは原曲にまとめて数えます。どれか 1 つを生で聴けば回収です。", table: "Stats", bundle: L10n.bundle)
        }
        /// 本 — 折ったサイリウムの本数の単位
        static var unitGlowsticks: LocalizedStringResource {
            LocalizedStringResource("stats.unit.glowsticks", defaultValue: "本", table: "Stats", bundle: L10n.bundle)
        }
        /// 回披露 — 披露回数の単位
        static var unitPerformed: LocalizedStringResource {
            LocalizedStringResource("stats.unit.performed", defaultValue: "回披露", table: "Stats", bundle: L10n.bundle)
        }
        /// 公演 — 出演した公演の数の単位
        static var unitShows: LocalizedStringResource {
            LocalizedStringResource("stats.unit.shows", defaultValue: "公演", table: "Stats", bundle: L10n.bundle)
        }
        /// 曲 — 数の単位
        static var unitSongs: LocalizedStringResource {
            LocalizedStringResource("stats.unit.songs", defaultValue: "曲", table: "Stats", bundle: L10n.bundle)
        }
        /// 回 — 数の単位
        static var unitTimes: LocalizedStringResource {
            LocalizedStringResource("stats.unit.times", defaultValue: "回", table: "Stats", bundle: L10n.bundle)
        }
        /// 未披露 — 一度も披露されていない曲の札
        static var unperformed: LocalizedStringResource {
            LocalizedStringResource("stats.unperformed", defaultValue: "未披露", table: "Stats", bundle: L10n.bundle)
        }
        /// ver違い — ソロVer. など、同じ原曲の別バージョン
        static var variants: LocalizedStringResource {
            LocalizedStringResource("stats.variants", defaultValue: "ver違い", table: "Stats", bundle: L10n.bundle)
        }
        /// ver違い {count} — ソロVer. など、同じ原曲の別バージョンの数 — 引数: count (int)
        static func variantsCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("stats.variants_count", defaultValue: "ver違い \(String(count))", table: "Stats", bundle: L10n.bundle)
        }
        /// {count}曲・すべて未回収 — 統計 (回収) の画面 — 引数: count (count)
        static func variantsUncollected(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("stats.variants_uncollected", defaultValue: "\(count)曲・すべて未回収", table: "Stats", bundle: L10n.bundle)
        }
    }
}
