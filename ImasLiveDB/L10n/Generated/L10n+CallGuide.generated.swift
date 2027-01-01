// 生成物: i18n/catalog/call_guide.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/call_guide.json の文言 (表 CallGuide)
    enum CallGuide {
        /// 歌詞の行ごとに「ここでこう叫ぶ」を書き込むのがコールガイドです。歌詞タブから直接付けられます。 — コールガイドのまとめの画面
        static var about: LocalizedStringResource {
            LocalizedStringResource("call_guide.about", defaultValue: "歌詞の行ごとに「ここでこう叫ぶ」を書き込むのがコールガイドです。歌詞タブから直接付けられます。", table: "CallGuide", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {time}時点の情報です (最大 30 分ほど遅れます)。 — time は「3分前」のような書式済みの時刻 — 引数: time (string)
        static func asOf(time: String) -> LocalizedStringResource {
            LocalizedStringResource("call_guide.as_of", defaultValue: "\(time)時点の情報です (最大 30 分ほど遅れます)。", table: "CallGuide", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count} 曲は、この端末の曲一覧に出ない曲 (別バージョン等) のため表示していません。 — コールガイドのまとめの画面 — 引数: count (count)
        static func dropped(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("call_guide.dropped", defaultValue: "\(count) 曲は、この端末の曲一覧に出ない曲 (別バージョン等) のため表示していません。", table: "CallGuide", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コールを付けた ({count}件・{lines}行) — 編集の行 — 引数: count (int), lines (int)
        static func editAdded(count: Int, lines: Int) -> LocalizedStringResource {
            LocalizedStringResource("call_guide.edit.added", defaultValue: "コールを付けた (\(String(count))件・\(String(lines))行)", table: "CallGuide", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コールを削除した ({count}件→0) — 編集の行 — 引数: count (int)
        static func editRemoved(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("call_guide.edit.removed", defaultValue: "コールを削除した (\(String(count))件→0)", table: "CallGuide", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コールを更新 ({before}→{after}件) — 編集の行 — 引数: before (int), after (int)
        static func editUpdated(before: Int, after: Int) -> LocalizedStringResource {
            LocalizedStringResource("call_guide.edit.updated", defaultValue: "コールを更新 (\(String(before))→\(String(after))件)", table: "CallGuide", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コールガイドの情報を取得できませんでした ({reason}) — コールガイドのまとめの画面 — 引数: reason (string)
        static func loadFailed(reason: String) -> LocalizedStringResource {
            LocalizedStringResource("call_guide.load_failed", defaultValue: "コールガイドの情報を取得できませんでした (\(reason))", table: "CallGuide", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 通信エラー — コールガイドの情報を取れなかった理由
        static var networkError: LocalizedStringResource {
            LocalizedStringResource("call_guide.network_error", defaultValue: "通信エラー", table: "CallGuide", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「{tag}」タグを見る — リンク — 引数: tag (string)
        static func openTag(tag: String) -> LocalizedStringResource {
            LocalizedStringResource("call_guide.open_tag", defaultValue: "「\(tag)」タグを見る", table: "CallGuide", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 誰かがコールを書き込むと、ここに残ります。 — 空の画面の説明
        static var recentEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("call_guide.recent.empty.message", defaultValue: "誰かがコールを書き込むと、ここに残ります。", table: "CallGuide", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まだ編集がありません — 空の画面の題
        static var recentEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("call_guide.recent.empty.title", defaultValue: "まだ編集がありません", table: "CallGuide", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 最近の編集 — 見出し
        static var recentTitle: LocalizedStringResource {
            LocalizedStringResource("call_guide.recent.title", defaultValue: "最近の編集", table: "CallGuide", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {lines}行・{calls}コール — 曲の行 — 引数: lines (int), calls (int)
        static func rowDetail(lines: Int, calls: Int) -> LocalizedStringResource {
            LocalizedStringResource("call_guide.row.detail", defaultValue: "\(String(lines))行・\(String(calls))コール", table: "CallGuide", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ログインして書く — ボタン
        static var signInToWrite: LocalizedStringResource {
            LocalizedStringResource("call_guide.sign_in_to_write", defaultValue: "ログインして書く", table: "CallGuide", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コール曲タグ — 数の札
        static var statTagged: LocalizedStringResource {
            LocalizedStringResource("call_guide.stat.tagged", defaultValue: "コール曲タグ", table: "CallGuide", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 書き手募集中 — 数の札。タグはあるがコールがまだ無い曲の数
        static var statWanted: LocalizedStringResource {
            LocalizedStringResource("call_guide.stat.wanted", defaultValue: "書き手募集中", table: "CallGuide", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ガイドあり — 数の札
        static var statWithGuide: LocalizedStringResource {
            LocalizedStringResource("call_guide.stat.with_guide", defaultValue: "ガイドあり", table: "CallGuide", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「コール曲」タグが付いた曲は、いまのところ全部書かれています。 — 空の画面の説明。コール曲 はサーバのタグ名
        static var wantedEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("call_guide.wanted.empty.message", defaultValue: "「コール曲」タグが付いた曲は、いまのところ全部書かれています。", table: "CallGuide", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 未整備の曲はありません — 空の画面の題
        static var wantedEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("call_guide.wanted.empty.title", defaultValue: "未整備の曲はありません", table: "CallGuide", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コール曲タグが付いているのに未整備 — 見出し
        static var wantedTitle: LocalizedStringResource {
            LocalizedStringResource("call_guide.wanted.title", defaultValue: "コール曲タグが付いているのに未整備", table: "CallGuide", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コール曲タグが付いているのに未整備 ({count}曲) — 見出し — 引数: count (count)
        static func wantedTitleCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("call_guide.wanted.title_count", defaultValue: "コール曲タグが付いているのに未整備 (\(count)曲)", table: "CallGuide", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ここに出ているのは、タグの票が多い順に上位 100 件です。 — コールガイドのまとめの画面
        static var wantedTruncated: LocalizedStringResource {
            LocalizedStringResource("call_guide.wanted.truncated", defaultValue: "ここに出ているのは、タグの票が多い順に上位 100 件です。", table: "CallGuide", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞が未登録の {count} 曲は、歌詞が入るまで書けません。 — コールガイドのまとめの画面 — 引数: count (count)
        static func wantedWithoutLyrics(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("call_guide.wanted.without_lyrics", defaultValue: "歌詞が未登録の \(count) 曲は、歌詞が入るまで書けません。", table: "CallGuide", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「コール曲」タグの付いた曲から書き始められます。 — 空の画面の説明。コール曲 はサーバのタグ名
        static var withCallsEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("call_guide.with_calls.empty.message", defaultValue: "「コール曲」タグの付いた曲から書き始められます。", table: "CallGuide", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まだコールガイドがありません — 空の画面の題
        static var withCallsEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("call_guide.with_calls.empty.title", defaultValue: "まだコールガイドがありません", table: "CallGuide", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コールガイドがある曲 ({count}曲) — 見出し — 引数: count (count)
        static func withCallsTitle(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("call_guide.with_calls.title", defaultValue: "コールガイドがある曲 (\(count)曲)", table: "CallGuide", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ここに出ているのは、最近更新された 200 曲です。 — コールガイドのまとめの画面
        static var withCallsTruncated: LocalizedStringResource {
            LocalizedStringResource("call_guide.with_calls.truncated", defaultValue: "ここに出ているのは、最近更新された 200 曲です。", table: "CallGuide", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 書く — ボタン
        static var write: LocalizedStringResource {
            LocalizedStringResource("call_guide.write", defaultValue: "書く", table: "CallGuide", locale: L10n.locale, bundle: L10n.bundle)
        }
    }
}
