// 生成物: i18n/catalog/notes.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/notes.json の文言 (表 Notes)
    enum Notes {
        /// {chars} 字 — 書いた文字数 (書式済み) — 引数: chars (string)
        static func editorChars(chars: String) -> LocalizedStringResource {
            LocalizedStringResource("notes.editor.chars", defaultValue: "\(chars) 字", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// キーボードを閉じる — ブログ
        static var editorCloseKeyboard: LocalizedStringResource {
            LocalizedStringResource("notes.editor.close_keyboard", defaultValue: "キーボードを閉じる", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 下書き — 保存の状態
        static var editorDraft: LocalizedStringResource {
            LocalizedStringResource("notes.editor.draft", defaultValue: "下書き", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 下書きを分けました — ほかの端末で同じ下書きが変わっていたとき
        static var editorForked: LocalizedStringResource {
            LocalizedStringResource("notes.editor.forked", defaultValue: "下書きを分けました", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 差し込む — ブログ
        static var editorInsert: LocalizedStringResource {
            LocalizedStringResource("notes.editor.insert", defaultValue: "差し込む", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 種類 — ブログ
        static var editorKind: LocalizedStringResource {
            LocalizedStringResource("notes.editor.kind", defaultValue: "種類", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 種類 {kind} — ブログ — 引数: kind (core)
        static func editorKindA11y(kind: String) -> LocalizedStringResource {
            LocalizedStringResource("notes.editor.kind.a11y", defaultValue: "種類 \(kind)", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// リンク — ブログ
        static var editorLink: LocalizedStringResource {
            LocalizedStringResource("notes.editor.link", defaultValue: "リンク", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 下へ — 選んだ差し込みを下へ動かす
        static var editorMoveDown: LocalizedStringResource {
            LocalizedStringResource("notes.editor.move_down", defaultValue: "下へ", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 上へ — 選んだ差し込みを上へ動かす
        static var editorMoveUp: LocalizedStringResource {
            LocalizedStringResource("notes.editor.move_up", defaultValue: "上へ", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プレビュー · まだ公開していません — ブログ
        static var editorPreviewing: LocalizedStringResource {
            LocalizedStringResource("notes.editor.previewing", defaultValue: "プレビュー · まだ公開していません", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公開できませんでした — ブログ
        static var editorPublishFailed: LocalizedStringResource {
            LocalizedStringResource("notes.editor.publish_failed", defaultValue: "公開できませんでした", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公開中 — 公開の処理をしている間
        static var editorPublishing: LocalizedStringResource {
            LocalizedStringResource("notes.editor.publishing", defaultValue: "公開中", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 進む — 取り消しをやり直すボタンの読み上げ
        static var editorRedo: LocalizedStringResource {
            LocalizedStringResource("notes.editor.redo", defaultValue: "進む", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 保存せずに閉じる — ブログ
        static var editorSaveFailedDiscard: LocalizedStringResource {
            LocalizedStringResource("notes.editor.save_failed.discard", defaultValue: "保存せずに閉じる", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 閉じると書いたものが消えます。電波のよいところで、もう一度閉じてください。 — ブログ
        static var editorSaveFailedMessage: LocalizedStringResource {
            LocalizedStringResource("notes.editor.save_failed.message", defaultValue: "閉じると書いたものが消えます。電波のよいところで、もう一度閉じてください。", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 閉じずに戻る — ブログ
        static var editorSaveFailedStay: LocalizedStringResource {
            LocalizedStringResource("notes.editor.save_failed.stay", defaultValue: "閉じずに戻る", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 下書きに保存できませんでした — ブログ
        static var editorSaveFailedTitle: LocalizedStringResource {
            LocalizedStringResource("notes.editor.save_failed.title", defaultValue: "下書きに保存できませんでした", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 下書きに保存しました — 保存の状態
        static var editorSaved: LocalizedStringResource {
            LocalizedStringResource("notes.editor.saved", defaultValue: "下書きに保存しました", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 保存しています — 保存の状態
        static var editorSaving: LocalizedStringResource {
            LocalizedStringResource("notes.editor.saving", defaultValue: "保存しています", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 戻る — 1 つ前の状態に戻すボタンの読み上げ
        static var editorUndo: LocalizedStringResource {
            LocalizedStringResource("notes.editor.undo", defaultValue: "戻る", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// リンクを外す — ブログ
        static var editorUnlink: LocalizedStringResource {
            LocalizedStringResource("notes.editor.unlink", defaultValue: "リンクを外す", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 画像やページを差し込む — ブログ
        static var editorWebTitle: LocalizedStringResource {
            LocalizedStringResource("notes.editor.web_title", defaultValue: "画像やページを差し込む", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 下に書く — ブログ
        static var editorWriteBelow: LocalizedStringResource {
            LocalizedStringResource("notes.editor.write_below", defaultValue: "下に書く", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 中央寄せ — ブログ
        static var formatAlignCenter: LocalizedStringResource {
            LocalizedStringResource("notes.format.align_center", defaultValue: "中央寄せ", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 左寄せ — ブログ
        static var formatAlignLeft: LocalizedStringResource {
            LocalizedStringResource("notes.format.align_left", defaultValue: "左寄せ", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 右寄せ — ブログ
        static var formatAlignRight: LocalizedStringResource {
            LocalizedStringResource("notes.format.align_right", defaultValue: "右寄せ", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 本文 — 段落の種類
        static var formatBody: LocalizedStringResource {
            LocalizedStringResource("notes.format.body", defaultValue: "本文", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 太字 — ブログ
        static var formatBold: LocalizedStringResource {
            LocalizedStringResource("notes.format.bold", defaultValue: "太字", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 小見出し — 段落の種類
        static var formatHeading: LocalizedStringResource {
            LocalizedStringResource("notes.format.heading", defaultValue: "小見出し", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 大見出し — 段落の種類
        static var formatHeadingLarge: LocalizedStringResource {
            LocalizedStringResource("notes.format.heading_large", defaultValue: "大見出し", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 書式 — 文字を選んだときのメニュー
        static var formatTitle: LocalizedStringResource {
            LocalizedStringResource("notes.format.title", defaultValue: "書式", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドル — 差し込むもの・選ぶ画面の題
        static var insertIdol: LocalizedStringResource {
            LocalizedStringResource("notes.insert.idol", defaultValue: "アイドル", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞の引用 — 差し込むもの
        static var insertLyrics: LocalizedStringResource {
            LocalizedStringResource("notes.insert.lyrics", defaultValue: "歌詞の引用", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞を引用する曲 — 曲を選ぶ画面の題
        static var insertLyricsTitle: LocalizedStringResource {
            LocalizedStringResource("notes.insert.lyrics_title", defaultValue: "歌詞を引用する曲", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セトリの曲 — 差し込むもの
        static var insertSetlist: LocalizedStringResource {
            LocalizedStringResource("notes.insert.setlist", defaultValue: "セトリの曲", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// どの公演の曲？ — 公演を選ぶ画面の題
        static var insertSetlistTitle: LocalizedStringResource {
            LocalizedStringResource("notes.insert.setlist_title", defaultValue: "どの公演の曲？", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲 — 差し込むもの
        static var insertSong: LocalizedStringResource {
            LocalizedStringResource("notes.insert.song", defaultValue: "曲", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲を差し込む — 曲を選ぶ画面の題
        static var insertSongTitle: LocalizedStringResource {
            LocalizedStringResource("notes.insert.song_title", defaultValue: "曲を差し込む", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ユニット — 差し込むもの・選ぶ画面の題
        static var insertUnit: LocalizedStringResource {
            LocalizedStringResource("notes.insert.unit", defaultValue: "ユニット", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ページ・画像の URL — 差し込むもの
        static var insertUrl: LocalizedStringResource {
            LocalizedStringResource("notes.insert.url", defaultValue: "ページ・画像の URL", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 下書きを消す — ブログ
        static var listDeleteDraft: LocalizedStringResource {
            LocalizedStringResource("notes.list.delete_draft", defaultValue: "下書きを消す", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 下書き — 見出し
        static var listDrafts: LocalizedStringResource {
            LocalizedStringResource("notes.list.drafts", defaultValue: "下書き", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まだブログがありません。最初の 1 本を書いてみませんか。 — ブログ
        static var listEmptyEveryone: LocalizedStringResource {
            LocalizedStringResource("notes.list.empty_everyone", defaultValue: "まだブログがありません。最初の 1 本を書いてみませんか。", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 書いたブログと下書きがここに並びます。右上から書きはじめられます。 — ブログ
        static var listEmptyMine: LocalizedStringResource {
            LocalizedStringResource("notes.list.empty_mine", defaultValue: "書いたブログと下書きがここに並びます。右上から書きはじめられます。", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 通報が集まったため伏せられています — ブログ
        static var listHidden: LocalizedStringResource {
            LocalizedStringResource("notes.list.hidden", defaultValue: "通報が集まったため伏せられています", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 読み込んでいます — ブログ
        static var listLoading: LocalizedStringResource {
            LocalizedStringResource("notes.list.loading", defaultValue: "読み込んでいます", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 開けませんでした — ブログ
        static var listOpenFailed: LocalizedStringResource {
            LocalizedStringResource("notes.list.open_failed", defaultValue: "開けませんでした", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公開したブログ — 見出し
        static var listPublished: LocalizedStringResource {
            LocalizedStringResource("notes.list.published", defaultValue: "公開したブログ", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公開中のブログの書き直し — ブログ
        static var listRewriting: LocalizedStringResource {
            LocalizedStringResource("notes.list.rewriting", defaultValue: "公開中のブログの書き直し", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ブログを書くにはログインが必要です — ブログ
        static var listSignIn: LocalizedStringResource {
            LocalizedStringResource("notes.list.sign_in", defaultValue: "ブログを書くにはログインが必要です", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// みんな — 切り替え (みんな / 自分)
        static var listTabEveryone: LocalizedStringResource {
            LocalizedStringResource("notes.list.tab_everyone", defaultValue: "みんな", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 自分 — 切り替え (みんな / 自分)
        static var listTabMine: LocalizedStringResource {
            LocalizedStringResource("notes.list.tab_mine", defaultValue: "自分", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ブログ — ブログ
        static var listTitle: LocalizedStringResource {
            LocalizedStringResource("notes.list.title", defaultValue: "ブログ", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// （題なし） — ブログ
        static var listUntitled: LocalizedStringResource {
            LocalizedStringResource("notes.list.untitled", defaultValue: "（題なし）", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 書く — ボタンの読み上げ
        static var listWrite: LocalizedStringResource {
            LocalizedStringResource("notes.list.write", defaultValue: "書く", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この曲は歌詞が登録されていないので、引用できません。 — ブログ
        static var lyricsEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("notes.lyrics.empty.message", defaultValue: "この曲は歌詞が登録されていないので、引用できません。", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞がまだありません — ブログ
        static var lyricsEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("notes.lyrics.empty.title", defaultValue: "歌詞がまだありません", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 電波のよいところで、もう一度開いてください。 — ブログ
        static var lyricsFailedMessage: LocalizedStringResource {
            LocalizedStringResource("notes.lyrics.failed.message", defaultValue: "電波のよいところで、もう一度開いてください。", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞を読み込めませんでした — ブログ
        static var lyricsFailedTitle: LocalizedStringResource {
            LocalizedStringResource("notes.lyrics.failed.title", defaultValue: "歌詞を読み込めませんでした", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞を読み込んでいます — ブログ
        static var lyricsLoading: LocalizedStringResource {
            LocalizedStringResource("notes.lyrics.loading", defaultValue: "歌詞を読み込んでいます", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 続いた行を {max} 行まで選べます。ブログには曲と行の場所だけが入り、読む人の画面で歌詞を表示します。 — ブログ — 引数: max (int)
        static func lyricsNote(max: Int) -> LocalizedStringResource {
            LocalizedStringResource("notes.lyrics.note", defaultValue: "続いた行を \(String(max)) 行まで選べます。ブログには曲と行の場所だけが入り、読む人の画面で歌詞を表示します。", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 引用する行を選んでください — ブログ
        static var lyricsPick: LocalizedStringResource {
            LocalizedStringResource("notes.lyrics.pick", defaultValue: "引用する行を選んでください", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {lines} / {max} 行を選んでいます — ブログ — 引数: lines (int), max (int)
        static func lyricsPicked(lines: Int, max: Int) -> LocalizedStringResource {
            LocalizedStringResource("notes.lyrics.picked", defaultValue: "\(String(lines)) / \(String(max)) 行を選んでいます", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ページを見る — ブログ
        static var openPage: LocalizedStringResource {
            LocalizedStringResource("notes.open_page", defaultValue: "ページを見る", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公開しました — ブログ
        static var published: LocalizedStringResource {
            LocalizedStringResource("notes.published", defaultValue: "公開しました", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 参加を付けた公演で、セトリが入っているものがまだありません。ライブの公演で「参加」を付けると、セトリが入ったあとにここから選べます。 — ブログ
        static var reportEmpty: LocalizedStringResource {
            LocalizedStringResource("notes.report.empty", defaultValue: "参加を付けた公演で、セトリが入っているものがまだありません。ライブの公演で「参加」を付けると、セトリが入ったあとにここから選べます。", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演を選ばずに書く — ブログ
        static var reportNoShow: LocalizedStringResource {
            LocalizedStringResource("notes.report.no_show", defaultValue: "公演を選ばずに書く", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演を選ぶ — ブログ
        static var reportPickShow: LocalizedStringResource {
            LocalizedStringResource("notes.report.pick_show", defaultValue: "公演を選ぶ", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演を探す — ブログ
        static var reportSearch: LocalizedStringResource {
            LocalizedStringResource("notes.report.search", defaultValue: "公演を探す", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// どの公演のレポ？ — 公演を選ぶ画面の題
        static var reportShowTitle: LocalizedStringResource {
            LocalizedStringResource("notes.report.show_title", defaultValue: "どの公演のレポ？", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 外す — この区切り (本編・アンコールなど) の曲をまとめて外す
        static var setlistDeselect: LocalizedStringResource {
            LocalizedStringResource("notes.setlist.deselect", defaultValue: "外す", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全部外す — ブログ
        static var setlistDeselectAll: LocalizedStringResource {
            LocalizedStringResource("notes.setlist.deselect_all", defaultValue: "全部外す", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この公演はセトリが登録されていないので、曲を差し込めません。 — ブログ
        static var setlistEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("notes.setlist.empty.message", defaultValue: "この公演はセトリが登録されていないので、曲を差し込めません。", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セトリがまだありません — ブログ
        static var setlistEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("notes.setlist.empty.title", defaultValue: "セトリがまだありません", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セトリを読み込んでいます — ブログ
        static var setlistLoading: LocalizedStringResource {
            LocalizedStringResource("notes.setlist.loading", defaultValue: "セトリを読み込んでいます", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 選んだ曲は 1 曲ずつのカードで入ります。カードの間に感想を書けます。何も書かなければ、つながった 1 つの表に見えます。 — ブログ
        static var setlistNote: LocalizedStringResource {
            LocalizedStringResource("notes.setlist.note", defaultValue: "選んだ曲は 1 曲ずつのカードで入ります。カードの間に感想を書けます。何も書かなければ、つながった 1 つの表に見えます。", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count} 曲を選んでいます — ブログ — 引数: count (count)
        static func setlistPicked(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("notes.setlist.picked", defaultValue: "\(count) 曲を選んでいます", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まとめて選ぶ — この区切り (本編・アンコールなど) の曲をまとめて選ぶ
        static var setlistSelect: LocalizedStringResource {
            LocalizedStringResource("notes.setlist.select", defaultValue: "まとめて選ぶ", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全部選ぶ — ブログ
        static var setlistSelectAll: LocalizedStringResource {
            LocalizedStringResource("notes.setlist.select_all", defaultValue: "全部選ぶ", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 差し込む曲 — 画面の題
        static var setlistTitle: LocalizedStringResource {
            LocalizedStringResource("notes.setlist.title", defaultValue: "差し込む曲", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 共有する — ブログ
        static var share: LocalizedStringResource {
            LocalizedStringResource("notes.share", defaultValue: "共有する", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// なにを書く？ — ブログ
        static var startTitle: LocalizedStringResource {
            LocalizedStringResource("notes.start.title", defaultValue: "なにを書く？", table: "Notes", locale: L10n.locale, bundle: L10n.bundle)
        }
    }
}
