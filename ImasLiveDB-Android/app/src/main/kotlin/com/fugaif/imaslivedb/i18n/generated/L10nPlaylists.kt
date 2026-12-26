// 生成物: i18n/catalog/playlists.json → python3 tools/i18n/i18n.py generate。手で直さない。
package com.fugaif.imaslivedb.i18n.generated

import com.fugaif.imaslivedb.R
import com.fugaif.imaslivedb.i18n.DisplayText

/** i18n/catalog/playlists.json の文言。L10n.Playlists から引く (iOS の L10n.Playlists と同じ名前)。 */
object L10nPlaylists {
    /** 作って足す — 新しく作って、この曲を足す */
    val addCreate: DisplayText get() = DisplayText.Res(R.string.playlists_add_create)
    /** プレイリストに追加 — 画面の題 */
    val addTitle: DisplayText get() = DisplayText.Res(R.string.playlists_add_title)
    /** みんなのプレイリスト — 知らせの題 */
    val communityAlertTitle: DisplayText get() = DisplayText.Res(R.string.playlists_community_alert_title)
    /** 自分のプレイリストを開いて、そのほかから公開できます。 — プレイリスト */
    val communityEmptyMessage: DisplayText get() = DisplayText.Res(R.string.playlists_community_empty_message)
    /** まだ公開されたプレイリストがありません — プレイリスト */
    val communityEmptyTitle: DisplayText get() = DisplayText.Res(R.string.playlists_community_empty_title)
    /** 非表示にする (モデレーター) — 運営だけに出る */
    val communityHide: DisplayText get() = DisplayText.Res(R.string.playlists_community_hide)
    /** この端末にまだ無い {count} 曲は表示していません。 — プレイリスト — 引数: count (count) */
    fun communityMissing(count: Int): DisplayText = DisplayText.Plural(R.plurals.playlists_community_missing, count, listOf(count))
    /** 取り下げられませんでした。 — 公開を取り下げられなかった */
    val communityRemoveFailedShort: DisplayText get() = DisplayText.Res(R.string.playlists_community_remove_failed_short)
    /** 自分のプレイリストに保存 — プレイリスト */
    val communitySaveCopy: DisplayText get() = DisplayText.Res(R.string.playlists_community_save_copy)
    /** 保存できませんでした。 — みんなのプレイリストを自分のものに保存できなかった */
    val communitySaveFailed: DisplayText get() = DisplayText.Res(R.string.playlists_community_save_failed)
    /** 自分のプレイリストに保存しました。 — プレイリスト */
    val communitySaved: DisplayText get() = DisplayText.Res(R.string.playlists_community_saved)
    /** 作る — プレイリスト */
    val createAction: DisplayText get() = DisplayText.Res(R.string.playlists_create_action)
    /** 名前を付けて作り、曲を検索して足す — プレイリスト */
    val createSubtitle: DisplayText get() = DisplayText.Res(R.string.playlists_create_subtitle)
    /** 新しいプレイリスト — プレイリスト */
    val createTitle: DisplayText get() = DisplayText.Res(R.string.playlists_create_title)
    /** 曲を足す — プレイリスト */
    val detailAddSong: DisplayText get() = DisplayText.Res(R.string.playlists_detail_add_song)
    /** 曲を検索して足しましょう。曲の詳細や曲一覧の左スワイプからも足せます。 — プレイリスト */
    val detailEmptyMessage: DisplayText get() = DisplayText.Res(R.string.playlists_detail_empty_message)
    /** 曲がまだありません — プレイリスト */
    val detailEmptyTitle: DisplayText get() = DisplayText.Res(R.string.playlists_detail_empty_title)
    /** 外す — プレイリストから曲を外すボタンの読み上げ */
    val detailRemoveA11y: DisplayText get() = DisplayText.Res(R.string.playlists_detail_remove_a11y)
    /** 曲の詳細・曲一覧の左スワイプ・歌詞プレイヤーからも足せます。 — プレイリスト */
    val listHint: DisplayText get() = DisplayText.Res(R.string.playlists_list_hint)
    /** {songs}曲 ・ 公開中 — 自分のプレイリストの行。みんなに公開しているもの — 引数: songs (int) */
    fun listPublishedCount(songs: Int): DisplayText = DisplayText.Res(R.string.playlists_list_published_count, listOf(songs))
    /** 読み込めませんでした — プレイリスト */
    val loadFailed: DisplayText get() = DisplayText.Res(R.string.playlists_load_failed)
    /** そのほか — メニューのボタンの読み上げ */
    val more: DisplayText get() = DisplayText.Res(R.string.playlists_more)
    /** 再生 — プレイリスト */
    val play: DisplayText get() = DisplayText.Res(R.string.playlists_play)
    /** プレイリストの再生には Apple Music の契約が要ります。 — プレイリスト */
    val playNeedSubscription: DisplayText get() = DisplayText.Res(R.string.playlists_play_need_subscription)
    /** Apple Music で聴けない {count} 曲は飛ばします。 — プレイリスト — 引数: count (count) */
    fun playSkips(count: Int): DisplayText = DisplayText.Plural(R.plurals.playlists_play_skips, count, listOf(count))
    /** 公開する — プレイリスト */
    val publishAction: DisplayText get() = DisplayText.Res(R.string.playlists_publish_action)
    /** ひとこと (なくてもよい) — プレイリスト */
    val publishCommentPrompt: DisplayText get() = DisplayText.Res(R.string.playlists_publish_comment_prompt)
    /** 公開しました。みんなのプレイリストに数分で並びます。 — プレイリスト */
    val publishDone: DisplayText get() = DisplayText.Res(R.string.playlists_publish_done)
    /** 公開できませんでした。 — プレイリストを公開できなかった */
    val publishFailedShort: DisplayText get() = DisplayText.Res(R.string.playlists_publish_failed_short)
    /** タイトル・ひとこと・曲の並びが「みんなのプレイリスト」に載ります。名前は出ません。 — プレイリスト */
    val publishMessage: DisplayText get() = DisplayText.Res(R.string.playlists_publish_message)
    /** タイトルを入れてください。 — タイトルが空のまま公開しようとした */
    val publishNeedTitle: DisplayText get() = DisplayText.Res(R.string.playlists_publish_need_title)
    /** プレイリストの公開にはログインが必要です。 — ログインしていないとき */
    val publishSignIn: DisplayText get() = DisplayText.Res(R.string.playlists_publish_sign_in)
    /** みんなに公開する — プレイリスト */
    val publishStart: DisplayText get() = DisplayText.Res(R.string.playlists_publish_start)
    /** 公開をやめる — プレイリスト */
    val publishStop: DisplayText get() = DisplayText.Res(R.string.playlists_publish_stop)
    /** 公開をやめられませんでした。 — 公開をやめられなかった */
    val publishStopFailedShort: DisplayText get() = DisplayText.Res(R.string.playlists_publish_stop_failed_short)
    /** 公開をやめました。 — 公開をやめたあとの知らせ */
    val publishStopped: DisplayText get() = DisplayText.Res(R.string.playlists_publish_stopped)
    /** タイトル (40 文字まで) — プレイリスト */
    val publishTitlePrompt: DisplayText get() = DisplayText.Res(R.string.playlists_publish_title_prompt)
    /** 公開中の中身を更新する — プレイリスト */
    val publishUpdate: DisplayText get() = DisplayText.Res(R.string.playlists_publish_update)
    /** 更新する — プレイリスト */
    val publishUpdateAction: DisplayText get() = DisplayText.Res(R.string.playlists_publish_update_action)
    /** 変える — プレイリスト */
    val renameAction: DisplayText get() = DisplayText.Res(R.string.playlists_rename_action)
    /** 名前を変える — プレイリスト */
    val renameTitle: DisplayText get() = DisplayText.Res(R.string.playlists_rename_title)
    /** 聴けない — Apple Music で聴けない曲の行の印 */
    val songUnplayable: DisplayText get() = DisplayText.Res(R.string.playlists_song_unplayable)
    /** {n}曲 — プレイリスト — 引数: n (int) */
    fun songs(n: Int): DisplayText = DisplayText.Res(R.string.playlists_songs, listOf(n))
    /** 自分の Spotify アカウントで作った「アプリ」の Client ID を使います。最初の 1 回だけ設定が要ります。 — プレイリスト */
    val spotifyClientNote: DisplayText get() = DisplayText.Res(R.string.playlists_spotify_client_note)
    /** Spotify と連携する — プレイリスト */
    val spotifyConnect: DisplayText get() = DisplayText.Res(R.string.playlists_spotify_connect)
    /** 書き出せませんでした — プレイリスト */
    val spotifyFailed: DisplayText get() = DisplayText.Res(R.string.playlists_spotify_failed)
    /** 見つからなかった曲 — プレイリスト */
    val spotifyMissing: DisplayText get() = DisplayText.Res(R.string.playlists_spotify_missing)
    /** Spotify で配信されていないか、名義が違って見分けられなかった曲です。 — プレイリスト */
    val spotifyMissingNote: DisplayText get() = DisplayText.Res(R.string.playlists_spotify_missing_note)
    /** プレイリスト名 — プレイリスト */
    val spotifyName: DisplayText get() = DisplayText.Res(R.string.playlists_spotify_name)
    /** Spotify で開く — プレイリスト */
    val spotifyOpen: DisplayText get() = DisplayText.Res(R.string.playlists_spotify_open)
    /** 非公開のプレイリストとして作ります。 — プレイリスト */
    val spotifyPrivateNote: DisplayText get() = DisplayText.Res(R.string.playlists_spotify_private_note)
    /** {done} / {total} 曲 — プレイリスト — 引数: done (int), total (count) */
    fun spotifyProgress(done: Int, total: Int): DisplayText = DisplayText.Plural(R.plurals.playlists_spotify_progress, total, listOf(done, total))
    /** Spotify にログインし直す — プレイリスト */
    val spotifyReconnect: DisplayText get() = DisplayText.Res(R.string.playlists_spotify_reconnect)
    /** Spotify で曲を探しています — プレイリスト */
    val spotifySearching: DisplayText get() = DisplayText.Res(R.string.playlists_spotify_searching)
    /** {n} 曲 — プレイリスト — 引数: n (int) */
    fun spotifySongCount(n: Int): DisplayText = DisplayText.Res(R.string.playlists_spotify_song_count, listOf(n))
    /** 曲 — 書き出す曲数の行の見出し */
    val spotifySongs: DisplayText get() = DisplayText.Res(R.string.playlists_spotify_songs)
    /** Spotify に書き出す — プレイリスト */
    val spotifyTitle: DisplayText get() = DisplayText.Res(R.string.playlists_spotify_title)
    /** みんな — 切り替え (自分 / みんな) */
    val tabEveryone: DisplayText get() = DisplayText.Res(R.string.playlists_tab_everyone)
    /** 自分 — 切り替え (自分 / みんな) */
    val tabMine: DisplayText get() = DisplayText.Res(R.string.playlists_tab_mine)
    /** プレイリスト — プレイリスト */
    val title: DisplayText get() = DisplayText.Res(R.string.playlists_title)
    /** 件 — 自分のプレイリストの数の単位 */
    val unitItems: DisplayText get() = DisplayText.Res(R.string.playlists_unit_items)
}
