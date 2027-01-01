// 生成物: i18n/catalog/playlists.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/playlists.json の文言 (表 Playlists)
    enum Playlists {
        /// 作って足す — 新しく作って、この曲を足す
        static var addCreate: LocalizedStringResource {
            LocalizedStringResource("playlists.add.create", defaultValue: "作って足す", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プレイリストに追加 — 画面の題
        static var addTitle: LocalizedStringResource {
            LocalizedStringResource("playlists.add.title", defaultValue: "プレイリストに追加", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// やめる — プレイリスト
        static var cancel: LocalizedStringResource {
            LocalizedStringResource("playlists.cancel", defaultValue: "やめる", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 自分のプレイリストを開いて、そのほかから公開できます。 — プレイリスト
        static var communityEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("playlists.community.empty.message", defaultValue: "自分のプレイリストを開いて、そのほかから公開できます。", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まだ公開されたプレイリストがありません — プレイリスト
        static var communityEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("playlists.community.empty.title", defaultValue: "まだ公開されたプレイリストがありません", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 非表示にする (モデレーター) — 運営だけに出る
        static var communityHide: LocalizedStringResource {
            LocalizedStringResource("playlists.community.hide", defaultValue: "非表示にする (モデレーター)", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この端末にまだ無い {count} 曲は表示していません。 — プレイリスト — 引数: count (count)
        static func communityMissing(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("playlists.community.missing", defaultValue: "この端末にまだ無い \(count) 曲は表示していません。", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 取り下げられませんでした。{reason} — reason は OS・サーバのエラー文 — 引数: reason (string)
        static func communityRemoveFailed(reason: String) -> LocalizedStringResource {
            LocalizedStringResource("playlists.community.remove_failed", defaultValue: "取り下げられませんでした。\(reason)", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 自分のプレイリストに保存 — プレイリスト
        static var communitySaveCopy: LocalizedStringResource {
            LocalizedStringResource("playlists.community.save_copy", defaultValue: "自分のプレイリストに保存", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 自分のプレイリストに保存しました。 — プレイリスト
        static var communitySaved: LocalizedStringResource {
            LocalizedStringResource("playlists.community.saved", defaultValue: "自分のプレイリストに保存しました。", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 作る — プレイリスト
        static var createAction: LocalizedStringResource {
            LocalizedStringResource("playlists.create.action", defaultValue: "作る", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 作ったら、曲を検索して足せます。 — プレイリスト
        static var createMessage: LocalizedStringResource {
            LocalizedStringResource("playlists.create.message", defaultValue: "作ったら、曲を検索して足せます。", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名前を付けて作り、曲を検索して足す — プレイリスト
        static var createSubtitle: LocalizedStringResource {
            LocalizedStringResource("playlists.create.subtitle", defaultValue: "名前を付けて作り、曲を検索して足す", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 新しいプレイリスト — プレイリスト
        static var createTitle: LocalizedStringResource {
            LocalizedStringResource("playlists.create.title", defaultValue: "新しいプレイリスト", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲を足す — プレイリスト
        static var detailAddSong: LocalizedStringResource {
            LocalizedStringResource("playlists.detail.add_song", defaultValue: "曲を足す", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲を検索して足しましょう。曲の詳細や曲一覧の左スワイプからも足せます。 — プレイリスト
        static var detailEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("playlists.detail.empty.message", defaultValue: "曲を検索して足しましょう。曲の詳細や曲一覧の左スワイプからも足せます。", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲がまだありません — プレイリスト
        static var detailEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("playlists.detail.empty.title", defaultValue: "曲がまだありません", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}件 — プレイリスト — 引数: count (count)
        static func listCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("playlists.list.count", defaultValue: "\(count)件", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲の詳細・曲一覧の左スワイプ・歌詞プレイヤーからも足せます。 — プレイリスト
        static var listHint: LocalizedStringResource {
            LocalizedStringResource("playlists.list.hint", defaultValue: "曲の詳細・曲一覧の左スワイプ・歌詞プレイヤーからも足せます。", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 読み込めませんでした — プレイリスト
        static var loadFailed: LocalizedStringResource {
            LocalizedStringResource("playlists.load_failed", defaultValue: "読み込めませんでした", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// そのほか — メニューのボタンの読み上げ
        static var more: LocalizedStringResource {
            LocalizedStringResource("playlists.more", defaultValue: "そのほか", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名前 — プレイリストの名前の欄
        static var name: LocalizedStringResource {
            LocalizedStringResource("playlists.name", defaultValue: "名前", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 再生 — プレイリスト
        static var play: LocalizedStringResource {
            LocalizedStringResource("playlists.play", defaultValue: "再生", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プレイリストの再生には Apple Music の契約が要ります。 — プレイリスト
        static var playNeedSubscription: LocalizedStringResource {
            LocalizedStringResource("playlists.play.need_subscription", defaultValue: "プレイリストの再生には Apple Music の契約が要ります。", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Apple Music で聴けない {count} 曲は飛ばします。 — プレイリスト — 引数: count (count)
        static func playSkips(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("playlists.play.skips", defaultValue: "Apple Music で聴けない \(count) 曲は飛ばします。", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公開する — プレイリスト
        static var publishAction: LocalizedStringResource {
            LocalizedStringResource("playlists.publish.action", defaultValue: "公開する", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ひとこと (なくてもよい) — プレイリスト
        static var publishCommentPrompt: LocalizedStringResource {
            LocalizedStringResource("playlists.publish.comment_prompt", defaultValue: "ひとこと (なくてもよい)", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公開しました。みんなのプレイリストに数分で並びます。 — プレイリスト
        static var publishDone: LocalizedStringResource {
            LocalizedStringResource("playlists.publish.done", defaultValue: "公開しました。みんなのプレイリストに数分で並びます。", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公開できませんでした。{reason} — reason は OS・サーバのエラー文 — 引数: reason (string)
        static func publishFailed(reason: String) -> LocalizedStringResource {
            LocalizedStringResource("playlists.publish.failed", defaultValue: "公開できませんでした。\(reason)", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タイトル・ひとこと・曲の並びが「みんなのプレイリスト」に載ります。名前は出ません。 — プレイリスト
        static var publishMessage: LocalizedStringResource {
            LocalizedStringResource("playlists.publish.message", defaultValue: "タイトル・ひとこと・曲の並びが「みんなのプレイリスト」に載ります。名前は出ません。", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// みんなに公開する — プレイリスト
        static var publishStart: LocalizedStringResource {
            LocalizedStringResource("playlists.publish.start", defaultValue: "みんなに公開する", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公開をやめる — プレイリスト
        static var publishStop: LocalizedStringResource {
            LocalizedStringResource("playlists.publish.stop", defaultValue: "公開をやめる", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公開をやめられませんでした。{reason} — reason は OS・サーバのエラー文 — 引数: reason (string)
        static func publishStopFailed(reason: String) -> LocalizedStringResource {
            LocalizedStringResource("playlists.publish.stop_failed", defaultValue: "公開をやめられませんでした。\(reason)", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タイトル (40 文字まで) — プレイリスト
        static var publishTitlePrompt: LocalizedStringResource {
            LocalizedStringResource("playlists.publish.title_prompt", defaultValue: "タイトル (40 文字まで)", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公開中の中身を更新する — プレイリスト
        static var publishUpdate: LocalizedStringResource {
            LocalizedStringResource("playlists.publish.update", defaultValue: "公開中の中身を更新する", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 更新する — プレイリスト
        static var publishUpdateAction: LocalizedStringResource {
            LocalizedStringResource("playlists.publish.update_action", defaultValue: "更新する", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 変える — プレイリスト
        static var renameAction: LocalizedStringResource {
            LocalizedStringResource("playlists.rename.action", defaultValue: "変える", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名前を変える — プレイリスト
        static var renameTitle: LocalizedStringResource {
            LocalizedStringResource("playlists.rename.title", defaultValue: "名前を変える", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 詳細 — スワイプで曲の詳細を開く
        static var songDetail: LocalizedStringResource {
            LocalizedStringResource("playlists.song.detail", defaultValue: "詳細", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 聴けない — Apple Music で聴けない曲の行の印
        static var songUnplayable: LocalizedStringResource {
            LocalizedStringResource("playlists.song.unplayable", defaultValue: "聴けない", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {n}曲 — プレイリスト — 引数: n (int)
        static func songs(n: Int) -> LocalizedStringResource {
            LocalizedStringResource("playlists.songs", defaultValue: "\(String(n))曲", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {n}曲 · 公開中 — プレイリスト — 引数: n (int)
        static func songsPublished(n: Int) -> LocalizedStringResource {
            LocalizedStringResource("playlists.songs_published", defaultValue: "\(String(n))曲 · 公開中", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 自分の Spotify アカウントで作った「アプリ」の Client ID を使います。最初の 1 回だけ設定が要ります。 — プレイリスト
        static var spotifyClientNote: LocalizedStringResource {
            LocalizedStringResource("playlists.spotify.client_note", defaultValue: "自分の Spotify アカウントで作った「アプリ」の Client ID を使います。最初の 1 回だけ設定が要ります。", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Spotify と連携する — プレイリスト
        static var spotifyConnect: LocalizedStringResource {
            LocalizedStringResource("playlists.spotify.connect", defaultValue: "Spotify と連携する", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 書き出せませんでした — プレイリスト
        static var spotifyFailed: LocalizedStringResource {
            LocalizedStringResource("playlists.spotify.failed", defaultValue: "書き出せませんでした", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 見つからなかった曲 — プレイリスト
        static var spotifyMissing: LocalizedStringResource {
            LocalizedStringResource("playlists.spotify.missing", defaultValue: "見つからなかった曲", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Spotify で配信されていないか、名義が違って見分けられなかった曲です。 — プレイリスト
        static var spotifyMissingNote: LocalizedStringResource {
            LocalizedStringResource("playlists.spotify.missing_note", defaultValue: "Spotify で配信されていないか、名義が違って見分けられなかった曲です。", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プレイリスト名 — プレイリスト
        static var spotifyName: LocalizedStringResource {
            LocalizedStringResource("playlists.spotify.name", defaultValue: "プレイリスト名", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Spotify で開く — プレイリスト
        static var spotifyOpen: LocalizedStringResource {
            LocalizedStringResource("playlists.spotify.open", defaultValue: "Spotify で開く", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 非公開のプレイリストとして作ります。 — プレイリスト
        static var spotifyPrivateNote: LocalizedStringResource {
            LocalizedStringResource("playlists.spotify.private_note", defaultValue: "非公開のプレイリストとして作ります。", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {done} / {total} 曲 — プレイリスト — 引数: done (int), total (count)
        static func spotifyProgress(done: Int, total: Int) -> LocalizedStringResource {
            LocalizedStringResource("playlists.spotify.progress", defaultValue: "\(String(done)) / \(total) 曲", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Spotify にログインし直す — プレイリスト
        static var spotifyReconnect: LocalizedStringResource {
            LocalizedStringResource("playlists.spotify.reconnect", defaultValue: "Spotify にログインし直す", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Spotify で曲を探しています — プレイリスト
        static var spotifySearching: LocalizedStringResource {
            LocalizedStringResource("playlists.spotify.searching", defaultValue: "Spotify で曲を探しています", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {n} 曲 — プレイリスト — 引数: n (int)
        static func spotifySongCount(n: Int) -> LocalizedStringResource {
            LocalizedStringResource("playlists.spotify.song_count", defaultValue: "\(String(n)) 曲", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲 — 書き出す曲数の行の見出し
        static var spotifySongs: LocalizedStringResource {
            LocalizedStringResource("playlists.spotify.songs", defaultValue: "曲", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Spotify に書き出す — プレイリスト
        static var spotifyTitle: LocalizedStringResource {
            LocalizedStringResource("playlists.spotify.title", defaultValue: "Spotify に書き出す", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// みんな — 切り替え (自分 / みんな)
        static var tabEveryone: LocalizedStringResource {
            LocalizedStringResource("playlists.tab.everyone", defaultValue: "みんな", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 自分 — 切り替え (自分 / みんな)
        static var tabMine: LocalizedStringResource {
            LocalizedStringResource("playlists.tab.mine", defaultValue: "自分", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プレイリスト — プレイリスト
        static var title: LocalizedStringResource {
            LocalizedStringResource("playlists.title", defaultValue: "プレイリスト", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プレイリストへの追加 — 保存できなかったときの知らせに入る操作の名前
        static var writeAdd: LocalizedStringResource {
            LocalizedStringResource("playlists.write.add", defaultValue: "プレイリストへの追加", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プレイリストの作成 — 保存できなかったときの知らせに入る操作の名前
        static var writeCreate: LocalizedStringResource {
            LocalizedStringResource("playlists.write.create", defaultValue: "プレイリストの作成", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プレイリストの削除 — 保存できなかったときの知らせに入る操作の名前
        static var writeDelete: LocalizedStringResource {
            LocalizedStringResource("playlists.write.delete", defaultValue: "プレイリストの削除", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プレイリストの名前の変更 — 保存できなかったときの知らせに入る操作の名前
        static var writeRename: LocalizedStringResource {
            LocalizedStringResource("playlists.write.rename", defaultValue: "プレイリストの名前の変更", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プレイリストの並び替え — 保存できなかったときの知らせに入る操作の名前
        static var writeReorder: LocalizedStringResource {
            LocalizedStringResource("playlists.write.reorder", defaultValue: "プレイリストの並び替え", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プレイリストの保存 — 保存できなかったときの知らせに入る操作の名前
        static var writeSave: LocalizedStringResource {
            LocalizedStringResource("playlists.write.save", defaultValue: "プレイリストの保存", table: "Playlists", locale: L10n.locale, bundle: L10n.bundle)
        }
    }
}
