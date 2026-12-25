// 生成物: i18n/catalog/notes.json → python3 tools/i18n/i18n.py generate。手で直さない。
package com.fugaif.imaslivedb.i18n.generated

import com.fugaif.imaslivedb.R
import com.fugaif.imaslivedb.i18n.DisplayText

/** i18n/catalog/notes.json の文言。L10n.Notes から引く (iOS の L10n.Notes と同じ名前)。 */
object L10nNotes {
    /** {chars} 字 — 書いた文字数 (書式済み) — 引数: chars (string) */
    fun editorChars(chars: String): DisplayText = DisplayText.Res(R.string.notes_editor_chars, listOf(chars))
    /** キーボードを閉じる — ブログ */
    val editorCloseKeyboard: DisplayText get() = DisplayText.Res(R.string.notes_editor_close_keyboard)
    /** 下書き — 保存の状態 */
    val editorDraft: DisplayText get() = DisplayText.Res(R.string.notes_editor_draft)
    /** 下書きを分けました — ほかの端末で同じ下書きが変わっていたとき */
    val editorForked: DisplayText get() = DisplayText.Res(R.string.notes_editor_forked)
    /** 差し込む — ブログ */
    val editorInsert: DisplayText get() = DisplayText.Res(R.string.notes_editor_insert)
    /** 種類 {kind} — ブログ — 引数: kind (core) */
    fun editorKindA11y(kind: String): DisplayText = DisplayText.Res(R.string.notes_editor_kind_a11y, listOf(kind))
    /** リンク — ブログ */
    val editorLink: DisplayText get() = DisplayText.Res(R.string.notes_editor_link)
    /** 下へ — 選んだ差し込みを下へ動かす */
    val editorMoveDown: DisplayText get() = DisplayText.Res(R.string.notes_editor_move_down)
    /** 上へ — 選んだ差し込みを上へ動かす */
    val editorMoveUp: DisplayText get() = DisplayText.Res(R.string.notes_editor_move_up)
    /** プレビュー · まだ公開していません — ブログ */
    val editorPreviewing: DisplayText get() = DisplayText.Res(R.string.notes_editor_previewing)
    /** 公開できませんでした — ブログ */
    val editorPublishFailed: DisplayText get() = DisplayText.Res(R.string.notes_editor_publish_failed)
    /** 公開中 — 公開の処理をしている間 */
    val editorPublishing: DisplayText get() = DisplayText.Res(R.string.notes_editor_publishing)
    /** 進む — 取り消しをやり直すボタンの読み上げ */
    val editorRedo: DisplayText get() = DisplayText.Res(R.string.notes_editor_redo)
    /** 保存せずに閉じる — ブログ */
    val editorSaveFailedDiscard: DisplayText get() = DisplayText.Res(R.string.notes_editor_save_failed_discard)
    /** 閉じると書いたものが消えます。電波のよいところで、もう一度閉じてください。 — ブログ */
    val editorSaveFailedMessage: DisplayText get() = DisplayText.Res(R.string.notes_editor_save_failed_message)
    /** 下書きに保存できませんでした — ブログ */
    val editorSaveFailedTitle: DisplayText get() = DisplayText.Res(R.string.notes_editor_save_failed_title)
    /** 下書きに保存しました — 保存の状態 */
    val editorSaved: DisplayText get() = DisplayText.Res(R.string.notes_editor_saved)
    /** 保存しています — 保存の状態 */
    val editorSaving: DisplayText get() = DisplayText.Res(R.string.notes_editor_saving)
    /** 戻る — 1 つ前の状態に戻すボタンの読み上げ */
    val editorUndo: DisplayText get() = DisplayText.Res(R.string.notes_editor_undo)
    /** リンクを外す — ブログ */
    val editorUnlink: DisplayText get() = DisplayText.Res(R.string.notes_editor_unlink)
    /** 画像やページを差し込む — ブログ */
    val editorWebTitle: DisplayText get() = DisplayText.Res(R.string.notes_editor_web_title)
    /** 下に書く — ブログ */
    val editorWriteBelow: DisplayText get() = DisplayText.Res(R.string.notes_editor_write_below)
    /** 太字 — ブログ */
    val formatBold: DisplayText get() = DisplayText.Res(R.string.notes_format_bold)
    /** アイドル — 差し込むもの・選ぶ画面の題 */
    val insertIdol: DisplayText get() = DisplayText.Res(R.string.notes_insert_idol)
    /** 歌詞の引用 — 差し込むもの */
    val insertLyrics: DisplayText get() = DisplayText.Res(R.string.notes_insert_lyrics)
    /** 歌詞を引用する曲 — 曲を選ぶ画面の題 */
    val insertLyricsTitle: DisplayText get() = DisplayText.Res(R.string.notes_insert_lyrics_title)
    /** セトリの曲 — 差し込むもの */
    val insertSetlist: DisplayText get() = DisplayText.Res(R.string.notes_insert_setlist)
    /** どの公演の曲？ — 公演を選ぶ画面の題 */
    val insertSetlistTitle: DisplayText get() = DisplayText.Res(R.string.notes_insert_setlist_title)
    /** 曲 — 差し込むもの */
    val insertSong: DisplayText get() = DisplayText.Res(R.string.notes_insert_song)
    /** 曲を差し込む — 曲を選ぶ画面の題 */
    val insertSongTitle: DisplayText get() = DisplayText.Res(R.string.notes_insert_song_title)
    /** ユニット — 差し込むもの・選ぶ画面の題 */
    val insertUnit: DisplayText get() = DisplayText.Res(R.string.notes_insert_unit)
    /** ページ・画像の URL — 差し込むもの */
    val insertUrl: DisplayText get() = DisplayText.Res(R.string.notes_insert_url)
    /** 下書きを消す — ブログ */
    val listDeleteDraft: DisplayText get() = DisplayText.Res(R.string.notes_list_delete_draft)
    /** まだブログがありません。最初の 1 本を書いてみませんか。 — ブログ */
    val listEmptyEveryone: DisplayText get() = DisplayText.Res(R.string.notes_list_empty_everyone)
    /** 書いたブログと下書きがここに並びます。右上から書きはじめられます。 — ブログ */
    val listEmptyMine: DisplayText get() = DisplayText.Res(R.string.notes_list_empty_mine)
    /** 通報が集まったため伏せられています — ブログ */
    val listHidden: DisplayText get() = DisplayText.Res(R.string.notes_list_hidden)
    /** 読み込んでいます — ブログ */
    val listLoading: DisplayText get() = DisplayText.Res(R.string.notes_list_loading)
    /** 開けませんでした — ブログ */
    val listOpenFailed: DisplayText get() = DisplayText.Res(R.string.notes_list_open_failed)
    /** 公開したブログ — 見出し */
    val listPublished: DisplayText get() = DisplayText.Res(R.string.notes_list_published)
    /** 公開中のブログの書き直し — ブログ */
    val listRewriting: DisplayText get() = DisplayText.Res(R.string.notes_list_rewriting)
    /** ブログを書くにはログインが必要です — ブログ */
    val listSignIn: DisplayText get() = DisplayText.Res(R.string.notes_list_sign_in)
    /** ブログを書く・通報するにはログインが必要です。 — ログインしていないとき */
    val listSignInOrReport: DisplayText get() = DisplayText.Res(R.string.notes_list_sign_in_or_report)
    /** みんな — 切り替え (みんな / 自分) */
    val listTabEveryone: DisplayText get() = DisplayText.Res(R.string.notes_list_tab_everyone)
    /** 自分 — 切り替え (みんな / 自分) */
    val listTabMine: DisplayText get() = DisplayText.Res(R.string.notes_list_tab_mine)
    /** ブログ — ブログ */
    val listTitle: DisplayText get() = DisplayText.Res(R.string.notes_list_title)
    /** （題なし） — ブログ */
    val listUntitled: DisplayText get() = DisplayText.Res(R.string.notes_list_untitled)
    /** 書く — ボタンの読み上げ */
    val listWrite: DisplayText get() = DisplayText.Res(R.string.notes_list_write)
    /** この曲は歌詞が登録されていないので、引用できません。 — ブログ */
    val lyricsEmptyMessage: DisplayText get() = DisplayText.Res(R.string.notes_lyrics_empty_message)
    /** 歌詞がまだありません — ブログ */
    val lyricsEmptyTitle: DisplayText get() = DisplayText.Res(R.string.notes_lyrics_empty_title)
    /** 電波のよいところで、もう一度開いてください。 — ブログ */
    val lyricsFailedMessage: DisplayText get() = DisplayText.Res(R.string.notes_lyrics_failed_message)
    /** 歌詞を読み込めませんでした — ブログ */
    val lyricsFailedTitle: DisplayText get() = DisplayText.Res(R.string.notes_lyrics_failed_title)
    /** 歌詞を読み込んでいます — ブログ */
    val lyricsLoading: DisplayText get() = DisplayText.Res(R.string.notes_lyrics_loading)
    /** 続いた行を {max} 行まで選べます。ブログには曲と行の場所だけが入り、読む人の画面で歌詞を表示します。 — ブログ — 引数: max (int) */
    fun lyricsNote(max: Int): DisplayText = DisplayText.Res(R.string.notes_lyrics_note, listOf(max))
    /** 引用する行を選んでください — ブログ */
    val lyricsPick: DisplayText get() = DisplayText.Res(R.string.notes_lyrics_pick)
    /** {lines} / {max} 行を選んでいます — ブログ — 引数: lines (int), max (int) */
    fun lyricsPicked(lines: Int, max: Int): DisplayText = DisplayText.Res(R.string.notes_lyrics_picked, listOf(lines, max))
    /** 歌詞を見るにはログインしてください。 — 引用する歌詞を選ぶ画面。ログインしていないとき */
    val lyricsSignIn: DisplayText get() = DisplayText.Res(R.string.notes_lyrics_sign_in)
    /** ページを見る — ブログ */
    val openPage: DisplayText get() = DisplayText.Res(R.string.notes_open_page)
    /** 公開しました — ブログ */
    val published: DisplayText get() = DisplayText.Res(R.string.notes_published)
    /** 参加を付けた公演で、セトリが入っているものがまだありません。ライブの公演で「参加」を付けると、セトリが入ったあとにここから選べます。 — ブログ */
    val reportEmpty: DisplayText get() = DisplayText.Res(R.string.notes_report_empty)
    /** 公演を選ばずに書く — ブログ */
    val reportNoShow: DisplayText get() = DisplayText.Res(R.string.notes_report_no_show)
    /** 公演を選ぶ — ブログ */
    val reportPickShow: DisplayText get() = DisplayText.Res(R.string.notes_report_pick_show)
    /** 公演を探す — ブログ */
    val reportSearch: DisplayText get() = DisplayText.Res(R.string.notes_report_search)
    /** どの公演のレポ？ — 公演を選ぶ画面の題 */
    val reportShowTitle: DisplayText get() = DisplayText.Res(R.string.notes_report_show_title)
    /** 外す — この区切り (本編・アンコールなど) の曲をまとめて外す */
    val setlistDeselect: DisplayText get() = DisplayText.Res(R.string.notes_setlist_deselect)
    /** 全部外す — ブログ */
    val setlistDeselectAll: DisplayText get() = DisplayText.Res(R.string.notes_setlist_deselect_all)
    /** この公演はセトリが登録されていないので、曲を差し込めません。 — ブログ */
    val setlistEmptyMessage: DisplayText get() = DisplayText.Res(R.string.notes_setlist_empty_message)
    /** セトリがまだありません — ブログ */
    val setlistEmptyTitle: DisplayText get() = DisplayText.Res(R.string.notes_setlist_empty_title)
    /** セトリを読み込んでいます — ブログ */
    val setlistLoading: DisplayText get() = DisplayText.Res(R.string.notes_setlist_loading)
    /** 選んだ曲は 1 曲ずつのカードで入ります。カードの間に感想を書けます。何も書かなければ、つながった 1 つの表に見えます。 — ブログ */
    val setlistNote: DisplayText get() = DisplayText.Res(R.string.notes_setlist_note)
    /** {count} 曲を選んでいます — ブログ — 引数: count (count) */
    fun setlistPicked(count: Int): DisplayText = DisplayText.Plural(R.plurals.notes_setlist_picked, count, listOf(count))
    /** まとめて選ぶ — この区切り (本編・アンコールなど) の曲をまとめて選ぶ */
    val setlistSelect: DisplayText get() = DisplayText.Res(R.string.notes_setlist_select)
    /** 全部選ぶ — ブログ */
    val setlistSelectAll: DisplayText get() = DisplayText.Res(R.string.notes_setlist_select_all)
    /** 差し込む曲 — 画面の題 */
    val setlistTitle: DisplayText get() = DisplayText.Res(R.string.notes_setlist_title)
    /** 共有する — ブログ */
    val share: DisplayText get() = DisplayText.Res(R.string.notes_share)
    /** なにを書く？ — ブログ */
    val startTitle: DisplayText get() = DisplayText.Res(R.string.notes_start_title)
}
