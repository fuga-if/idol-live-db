// 生成物: i18n/catalog/produce.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/produce.json の文言 (表 Produce)
    enum Produce {
        /// 回収した楽曲 — 一覧の題
        static var collectedSongs: LocalizedStringResource {
            LocalizedStringResource("produce.collected_songs", defaultValue: "回収した楽曲", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブの画面の「円盤」で記録できます。 — P デスクの画面
        static var discEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("produce.disc.empty.message", defaultValue: "ライブの画面の「円盤」で記録できます。", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 円盤の記録はまだありません — P デスクの画面
        static var discEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("produce.disc.empty.title", defaultValue: "円盤の記録はまだありません", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Blu-ray・DVD を持っているライブ — P デスクの画面
        static var discSubtitle: LocalizedStringResource {
            LocalizedStringResource("produce.disc.subtitle", defaultValue: "Blu-ray・DVD を持っているライブ", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 円盤を持っているライブ — ライブの Blu-ray / DVD を持っているライブ
        static var discTitle: LocalizedStringResource {
            LocalizedStringResource("produce.disc.title", defaultValue: "円盤を持っているライブ", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Discord のロールを受け取る — サーバのロール
        static var discordLink: LocalizedStringResource {
            LocalizedStringResource("produce.discord.link", defaultValue: "Discord のロールを受け取る", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 編集の協力者のロール — P デスクの画面
        static var discordLinkDetail: LocalizedStringResource {
            LocalizedStringResource("produce.discord.link_detail", defaultValue: "編集の協力者のロール", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Discord と連携できませんでした — P デスクの画面
        static var discordLinkFailed: LocalizedStringResource {
            LocalizedStringResource("produce.discord.link_failed", defaultValue: "Discord と連携できませんでした", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Discord を開いています — P デスクの画面
        static var discordLinking: LocalizedStringResource {
            LocalizedStringResource("produce.discord.linking", defaultValue: "Discord を開いています", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// しらべる — 見出し。統計や年表などの入口
        static var explore: LocalizedStringResource {
            LocalizedStringResource("produce.explore", defaultValue: "しらべる", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コールガイド — P デスクの画面
        static var exploreCallGuide: LocalizedStringResource {
            LocalizedStringResource("produce.explore.call_guide", defaultValue: "コールガイド", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 編集の動き — みんなの最近の編集
        static var exploreEdits: LocalizedStringResource {
            LocalizedStringResource("produce.explore.edits", defaultValue: "編集の動き", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 用語辞典 — P デスクの画面
        static var exploreGlossary: LocalizedStringResource {
            LocalizedStringResource("produce.explore.glossary", defaultValue: "用語辞典", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞の投稿状況 — 曲ごとに歌詞が投稿されているか
        static var exploreLyricCoverage: LocalizedStringResource {
            LocalizedStringResource("produce.explore.lyric_coverage", defaultValue: "歌詞の投稿状況", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 統計 — P デスクの画面
        static var exploreStats: LocalizedStringResource {
            LocalizedStringResource("produce.explore.stats", defaultValue: "統計", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグ — P デスクの画面
        static var exploreTags: LocalizedStringResource {
            LocalizedStringResource("produce.explore.tags", defaultValue: "タグ", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 年表 — P デスクの画面
        static var exploreTimeline: LocalizedStringResource {
            LocalizedStringResource("produce.explore.timeline", defaultValue: "年表", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// あなたの編集に Good が {count} 件届きました — Good は編集への「いいね」の名前 — 引数: count (count)
        static func feedbackGoods(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("produce.feedback.goods", defaultValue: "あなたの編集に Good が \(count) 件届きました", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ここ好き {count} — 歌詞の好きな所に付ける印 (ここ好き) の合計 — 引数: count (int)
        static func feedbackLyricLikes(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("produce.feedback.lyric_likes", defaultValue: "ここ好き \(String(count))", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// あなたが投稿した歌詞が {count} 曲公開されました — お知らせのカードの題 — 引数: count (count)
        static func feedbackLyricsPublished(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("produce.feedback.lyrics_published", defaultValue: "あなたが投稿した歌詞が \(count) 曲公開されました", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count} 公演のセトリ — P デスクの画面 — 引数: count (count)
        static func feedbackSetlistShows(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("produce.feedback.setlist_shows", defaultValue: "\(count) 公演のセトリ", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 先週、あなたが入れたセトリが のべ {count} 人に見られました — P デスクの画面 — 引数: count (count)
        static func feedbackSetlistViewers(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("produce.feedback.setlist_viewers", defaultValue: "先週、あなたが入れたセトリが のべ \(count) 人に見られました", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ブランドを絞る — P デスクの画面
        static var filterA11y: LocalizedStringResource {
            LocalizedStringResource("produce.filter.a11y", defaultValue: "ブランドを絞る", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// すべて — 絞っていないときの値の読み上げ
        static var filterAllA11y: LocalizedStringResource {
            LocalizedStringResource("produce.filter.all.a11y", defaultValue: "すべて", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// すべてのブランド — P デスクの画面
        static var filterAllBrands: LocalizedStringResource {
            LocalizedStringResource("produce.filter.all_brands", defaultValue: "すべてのブランド", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当ブランドに合わせる — P デスクの画面
        static var filterMyBrands: LocalizedStringResource {
            LocalizedStringResource("produce.filter.my_brands", defaultValue: "担当ブランドに合わせる", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// お知らせ — 受信箱を開くボタンの読み上げ
        static var inboxA11y: LocalizedStringResource {
            LocalizedStringResource("produce.inbox.a11y", defaultValue: "お知らせ", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// お知らせ (未読{count}件) — P デスクの画面 — 引数: count (count)
        static func inboxUnreadA11y(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("produce.inbox.unread.a11y", defaultValue: "お知らせ (未読\(count)件)", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// もっと前を見る — さかのぼって読み込むボタン
        static var loadMore: LocalizedStringResource {
            LocalizedStringResource("produce.load_more", defaultValue: "もっと前を見る", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 読み込んでいます — P デスクの画面
        static var loading: LocalizedStringResource {
            LocalizedStringResource("produce.loading", defaultValue: "読み込んでいます", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Pデスクのメニュー — P デスクの画面
        static var menuA11y: LocalizedStringResource {
            LocalizedStringResource("produce.menu.a11y", defaultValue: "Pデスクのメニュー", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プレイリスト — P デスクの画面
        static var playlists: LocalizedStringResource {
            LocalizedStringResource("produce.playlists", defaultValue: "プレイリスト", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲を並べて Apple Music で続けて聴く — P デスクの画面
        static var playlistsSubtitle: LocalizedStringResource {
            LocalizedStringResource("produce.playlists.subtitle", defaultValue: "曲を並べて Apple Music で続けて聴く", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// すべて既読にする — P デスクの画面
        static var readAll: LocalizedStringResource {
            LocalizedStringResource("produce.read_all", defaultValue: "すべて既読にする", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 参加ライブ — 記録のタイルの名前。上に数が出る
        static var recordsAttended: LocalizedStringResource {
            LocalizedStringResource("produce.records.attended", defaultValue: "参加ライブ", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺入れ — 記録のタイルの名前。受け取った P名刺
        static var recordsCardCase: LocalizedStringResource {
            LocalizedStringResource("produce.records.card_case", defaultValue: "名刺入れ", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 回収 — 記録のタイルの名前。ライブで生で聴いた曲
        static var recordsCollected: LocalizedStringResource {
            LocalizedStringResource("produce.records.collected", defaultValue: "回収", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 投稿 — 記録のタイルの名前。自分が投稿・編集したもの
        static var recordsContributions: LocalizedStringResource {
            LocalizedStringResource("produce.records.contributions", defaultValue: "投稿", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// お気に入り — 記録のタイルの名前
        static var recordsFavorites: LocalizedStringResource {
            LocalizedStringResource("produce.records.favorites", defaultValue: "お気に入り", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 収支 — 記録のタイルの名前。上に使った額が出る
        static var recordsLedger: LocalizedStringResource {
            LocalizedStringResource("produce.records.ledger", defaultValue: "収支", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 習熟度 — 記録のタイルの名前
        static var recordsMastery: LocalizedStringResource {
            LocalizedStringResource("produce.records.mastery", defaultValue: "習熟度", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 予想 — 記録のタイルの名前。セトリ予想
        static var recordsPredictions: LocalizedStringResource {
            LocalizedStringResource("produce.records.predictions", defaultValue: "予想", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 投票 — 記録のタイルの名前
        static var recordsVotes: LocalizedStringResource {
            LocalizedStringResource("produce.records.votes", defaultValue: "投票", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Pデスク — タブの画面の題
        static var title: LocalizedStringResource {
            LocalizedStringResource("produce.title", defaultValue: "Pデスク", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演の画面の「視聴」で記録できます。アーカイブ・円盤・レンタル、見た手段は問いません。 — P デスクの画面
        static var watchedEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("produce.watched.empty.message", defaultValue: "公演の画面の「視聴」で記録できます。アーカイブ・円盤・レンタル、見た手段は問いません。", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 視聴したライブはまだありません — P デスクの画面
        static var watchedEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("produce.watched.empty.title", defaultValue: "視聴したライブはまだありません", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アーカイブ・円盤・レンタルで見たライブ — P デスクの画面
        static var watchedSubtitle: LocalizedStringResource {
            LocalizedStringResource("produce.watched.subtitle", defaultValue: "アーカイブ・円盤・レンタルで見たライブ", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 視聴したライブ — アーカイブなどで見たライブ
        static var watchedTitle: LocalizedStringResource {
            LocalizedStringResource("produce.watched.title", defaultValue: "視聴したライブ", table: "Produce", locale: L10n.locale, bundle: L10n.bundle)
        }
    }
}
