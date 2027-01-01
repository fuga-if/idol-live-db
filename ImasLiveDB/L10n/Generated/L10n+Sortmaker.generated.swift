// 生成物: i18n/catalog/sortmaker.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/sortmaker.json の文言 (表 Sortmaker)
    enum Sortmaker {
        /// 削除 — ソートメーカー・ティアー表
        static var boardsDelete: LocalizedStringResource {
            LocalizedStringResource("sortmaker.boards.delete", defaultValue: "削除", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「{title}」を削除しますか？ — title はティアー表の名前 — 引数: title (string)
        static func boardsDeleteConfirm(title: String) -> LocalizedStringResource {
            LocalizedStringResource("sortmaker.boards.delete_confirm", defaultValue: "「\(title)」を削除しますか？", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 長押しで削除できます。 — ソートメーカー・ティアー表
        static var boardsDeleteNote: LocalizedStringResource {
            LocalizedStringResource("sortmaker.boards.delete_note", defaultValue: "長押しで削除できます。", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {placed} / {total} 振り分け済み · {date} — date は保存した日時 — 引数: placed (int), total (int), date (string)
        static func boardsSummary(placed: Int, total: Int, date: String) -> LocalizedStringResource {
            LocalizedStringResource("sortmaker.boards.summary", defaultValue: "\(String(placed)) / \(String(total)) 振り分け済み · \(date)", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 保存したティアー表 — ソートメーカー・ティアー表
        static var boardsTitle: LocalizedStringResource {
            LocalizedStringResource("sortmaker.boards.title", defaultValue: "保存したティアー表", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全順位 — ソートメーカー・ティアー表
        static var depthAll: LocalizedStringResource {
            LocalizedStringResource("sortmaker.depth.all", defaultValue: "全順位", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ベスト10 — ソートメーカー・ティアー表
        static var depthTop10: LocalizedStringResource {
            LocalizedStringResource("sortmaker.depth.top10", defaultValue: "ベスト10", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 段を追加 — ソートメーカー・ティアー表
        static var editAddTier: LocalizedStringResource {
            LocalizedStringResource("sortmaker.edit.add_tier", defaultValue: "段を追加", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 色を変える — ソートメーカー・ティアー表
        static var editColorA11y: LocalizedStringResource {
            LocalizedStringResource("sortmaker.edit.color.a11y", defaultValue: "色を変える", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 表の名前 — 見出し
        static var editName: LocalizedStringResource {
            LocalizedStringResource("sortmaker.edit.name", defaultValue: "表の名前", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 画像の見出しになります。空にすると「{title}」に戻ります。 — title は既定の表の名前 — 引数: title (string)
        static func editNameNote(title: String) -> LocalizedStringResource {
            LocalizedStringResource("sortmaker.edit.name_note", defaultValue: "画像の見出しになります。空にすると「\(title)」に戻ります。", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 削除する段にいる {count} 件は未分類に戻ります。 — ソートメーカー・ティアー表 — 引数: count (int)
        static func editRemovedNote(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("sortmaker.edit.removed_note", defaultValue: "削除する段にいる \(String(count)) 件は未分類に戻ります。", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 保存 — ソートメーカー・ティアー表
        static var editSave: LocalizedStringResource {
            LocalizedStringResource("sortmaker.edit.save", defaultValue: "保存", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 段の名前 — ソートメーカー・ティアー表
        static var editTierName: LocalizedStringResource {
            LocalizedStringResource("sortmaker.edit.tier_name", defaultValue: "段の名前", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 段 ({count} / {max}) — 見出し。今の段の数 / 上限 — 引数: count (count), max (int)
        static func editTiers(count: Int, max: Int) -> LocalizedStringResource {
            LocalizedStringResource("sortmaker.edit.tiers", defaultValue: "段 (\(count) / \(String(max)))", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 色の札をタップすると色が変わります。名前は{max}文字まで (「神」「沼」「好き」など)。右の三本線で並べ替え、左の赤丸で削除できます。 — ソートメーカー・ティアー表 — 引数: max (int)
        static func editTiersNote(max: Int) -> LocalizedStringResource {
            LocalizedStringResource("sortmaker.edit.tiers_note", defaultValue: "色の札をタップすると色が変わります。名前は\(String(max))文字まで (「神」「沼」「好き」など)。右の三本線で並べ替え、左の赤丸で削除できます。", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 写真への保存が許可されていません。設定アプリの「写真」から許可してください。 — ソートメーカー・ティアー表
        static var exportPhotosDenied: LocalizedStringResource {
            LocalizedStringResource("sortmaker.export.photos_denied", defaultValue: "写真への保存が許可されていません。設定アプリの「写真」から許可してください。", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 画像を作っています… — ソートメーカー・ティアー表
        static var exportRendering: LocalizedStringResource {
            LocalizedStringResource("sortmaker.export.rendering", defaultValue: "画像を作っています…", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 写真に保存 — ソートメーカー・ティアー表
        static var exportSave: LocalizedStringResource {
            LocalizedStringResource("sortmaker.export.save", defaultValue: "写真に保存", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 保存できませんでした。もう一度試してください。 — ソートメーカー・ティアー表
        static var exportSaveFailed: LocalizedStringResource {
            LocalizedStringResource("sortmaker.export.save_failed", defaultValue: "保存できませんでした。もう一度試してください。", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 写真に保存しました — ソートメーカー・ティアー表
        static var exportSaved: LocalizedStringResource {
            LocalizedStringResource("sortmaker.export.saved", defaultValue: "写真に保存しました", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// シェア — ソートメーカー・ティアー表
        static var exportShare: LocalizedStringResource {
            LocalizedStringResource("sortmaker.export.share", defaultValue: "シェア", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 画像にする — ソートメーカー・ティアー表
        static var exportTitle: LocalizedStringResource {
            LocalizedStringResource("sortmaker.export.title", defaultValue: "画像にする", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 未分類の {count} 件は画像に入りません。 — ソートメーカー・ティアー表 — 引数: count (int)
        static func exportUnplacedNote(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("sortmaker.export.unplaced_note", defaultValue: "未分類の \(String(count)) 件は画像に入りません。", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// （見つかりません） — データから無くなった曲・アイドルの名前の代わり
        static var missing: LocalizedStringResource {
            LocalizedStringResource("sortmaker.missing", defaultValue: "（見つかりません）", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// こちらが好き — ソートメーカー・ティアー表
        static var playChooseA11y: LocalizedStringResource {
            LocalizedStringResource("sortmaker.play.choose.a11y", defaultValue: "こちらが好き", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 対象のうち {count} 件がデータの更新で見つからなくなりました。気になるときは設定から作り直してください。 — ソートメーカー・ティアー表 — 引数: count (count)
        static func playMissingNote(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("sortmaker.play.missing_note", defaultValue: "対象のうち \(count) 件がデータの更新で見つからなくなりました。気になるときは設定から作り直してください。", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 試聴 — ソートメーカー・ティアー表
        static var playPreview: LocalizedStringResource {
            LocalizedStringResource("sortmaker.play.preview", defaultValue: "試聴", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 停止 — 試聴を止めるボタン
        static var playPreviewStop: LocalizedStringResource {
            LocalizedStringResource("sortmaker.play.preview_stop", defaultValue: "停止", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// いまの順位 — ソートメーカー・ティアー表
        static var playProvisional: LocalizedStringResource {
            LocalizedStringResource("sortmaker.play.provisional", defaultValue: "いまの順位", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ここまでの対戦で並んだ分だけの暫定順位です。 — ソートメーカー・ティアー表
        static var playProvisionalNote: LocalizedStringResource {
            LocalizedStringResource("sortmaker.play.provisional_note", defaultValue: "ここまでの対戦で並んだ分だけの暫定順位です。", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// どっちが好き？ — ソートメーカー・ティアー表
        static var playQuestion: LocalizedStringResource {
            LocalizedStringResource("sortmaker.play.question", defaultValue: "どっちが好き？", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 残り約{count}戦 · {percent}% — ソートメーカー・ティアー表 — 引数: count (count), percent (int)
        static func playRemaining(count: Int, percent: Int) -> LocalizedStringResource {
            LocalizedStringResource("sortmaker.play.remaining", defaultValue: "残り約\(count)戦 · \(String(percent))%", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 第{count}戦 — ソートメーカー・ティアー表 — 引数: count (count)
        static func playRound(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("sortmaker.play.round", defaultValue: "第\(count)戦", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 引き分け — ソートメーカー・ティアー表
        static var playTie: LocalizedStringResource {
            LocalizedStringResource("sortmaker.play.tie", defaultValue: "引き分け", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// どちらも同じくらい好き — ソートメーカー・ティアー表
        static var playTieA11y: LocalizedStringResource {
            LocalizedStringResource("sortmaker.play.tie.a11y", defaultValue: "どちらも同じくらい好き", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 1つ戻る — 直前の答えを取り消すボタン
        static var playUndo: LocalizedStringResource {
            LocalizedStringResource("sortmaker.play.undo", defaultValue: "1つ戻る", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// もう一度 — ソートメーカー・ティアー表
        static var resultAgain: LocalizedStringResource {
            LocalizedStringResource("sortmaker.result.again", defaultValue: "もう一度", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まだ順位はありません — ソートメーカー・ティアー表
        static var resultEmpty: LocalizedStringResource {
            LocalizedStringResource("sortmaker.result.empty", defaultValue: "まだ順位はありません", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// あなたの好きなアイドルランキング — ソートメーカー・ティアー表
        static var resultIdolTitle: LocalizedStringResource {
            LocalizedStringResource("sortmaker.result.idol_title", defaultValue: "あなたの好きなアイドルランキング", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 設定に戻ってやり直す — ソートメーカー・ティアー表
        static var resultRestart: LocalizedStringResource {
            LocalizedStringResource("sortmaker.result.restart", defaultValue: "設定に戻ってやり直す", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この結果を消して、同じ対象でやり直しますか？ — ソートメーカー・ティアー表
        static var resultRestartConfirm: LocalizedStringResource {
            LocalizedStringResource("sortmaker.result.restart_confirm", defaultValue: "この結果を消して、同じ対象でやり直しますか？", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 結果をシェア — ソートメーカー・ティアー表
        static var resultShare: LocalizedStringResource {
            LocalizedStringResource("sortmaker.result.share", defaultValue: "結果をシェア", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// あなたの好きな曲ランキング — ソートメーカー・ティアー表
        static var resultSongTitle: LocalizedStringResource {
            LocalizedStringResource("sortmaker.result.song_title", defaultValue: "あなたの好きな曲ランキング", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {scope} · {count}戦で決定 — scope は対象の説明 — 引数: scope (string), count (count)
        static func resultSummary(scope: String, count: Int) -> LocalizedStringResource {
            LocalizedStringResource("sortmaker.result.summary", defaultValue: "\(scope) · \(count)戦で決定", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この順位でティアー表をつくる — ソートメーカー・ティアー表
        static var resultToTier: LocalizedStringResource {
            LocalizedStringResource("sortmaker.result.to_tier", defaultValue: "この順位でティアー表をつくる", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 最後の1戦をやり直す — ソートメーカー・ティアー表
        static var resultUndoLast: LocalizedStringResource {
            LocalizedStringResource("sortmaker.result.undo_last", defaultValue: "最後の1戦をやり直す", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {scope}から全順位 — 対象の説明。scope は「シャイニーカラーズ・ソロ曲 28曲」 — 引数: scope (string)
        static func scopeAll(scope: String) -> LocalizedStringResource {
            LocalizedStringResource("sortmaker.scope.all", defaultValue: "\(scope)から全順位", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全ブランド — 対象の説明の部品
        static var scopeAllBrands: LocalizedStringResource {
            LocalizedStringResource("sortmaker.scope.all_brands", defaultValue: "全ブランド", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name}ほか — 対象の説明の部品。3 人以上を選んだとき、1 人目の名前 — 引数: name (string)
        static func scopeAndMore(name: String) -> LocalizedStringResource {
            LocalizedStringResource("sortmaker.scope.and_more", defaultValue: "\(name)ほか", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ・ — 対象の説明の部品をつなぐ記号 (「シャイニーカラーズ・ソロ曲」)
        static var scopeSeparator: LocalizedStringResource {
            LocalizedStringResource("sortmaker.scope.separator", defaultValue: "・", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {scope}からベスト10 — 対象の説明。scope は「シャイニーカラーズ・ソロ曲 28曲」 — 引数: scope (string)
        static func scopeTop10(scope: String) -> LocalizedStringResource {
            LocalizedStringResource("sortmaker.scope.top10", defaultValue: "\(scope)からベスト10", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 約{number} — 対戦の回数の目安。右に単位が付く — 引数: number (int)
        static func setupAbout(number: Int) -> LocalizedStringResource {
            LocalizedStringResource("sortmaker.setup.about", defaultValue: "約\(String(number))", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 対戦の目安 — ソートメーカー・ティアー表
        static var setupBattles: LocalizedStringResource {
            LocalizedStringResource("sortmaker.setup.battles", defaultValue: "対戦の目安", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ブランド — ソートメーカー・ティアー表
        static var setupBrands: LocalizedStringResource {
            LocalizedStringResource("sortmaker.setup.brands", defaultValue: "ブランド", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 複数選択可 · 空=全ブランド — ソートメーカー・ティアー表
        static var setupBrandsNote: LocalizedStringResource {
            LocalizedStringResource("sortmaker.setup.brands_note", defaultValue: "複数選択可 · 空=全ブランド", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌っているアイドルで絞る — ソートメーカー・ティアー表
        static var setupBySinger: LocalizedStringResource {
            LocalizedStringResource("sortmaker.setup.by_singer", defaultValue: "歌っているアイドルで絞る", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 決める順位 — 見出し
        static var setupDepth: LocalizedStringResource {
            LocalizedStringResource("sortmaker.setup.depth", defaultValue: "決める順位", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全部に順位をつけます — ソートメーカー・ティアー表
        static var setupDepthAllNote: LocalizedStringResource {
            LocalizedStringResource("sortmaker.setup.depth_all_note", defaultValue: "全部に順位をつけます", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 上位だけ決めるので対戦が少なく済みます — ソートメーカー・ティアー表
        static var setupDepthTopNote: LocalizedStringResource {
            LocalizedStringResource("sortmaker.setup.depth_top_note", defaultValue: "上位だけ決めるので対戦が少なく済みます", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 前回の結果 — ソートメーカー・ティアー表
        static var setupLastResult: LocalizedStringResource {
            LocalizedStringResource("sortmaker.setup.last_result", defaultValue: "前回の結果", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 長めです。途中保存されるので、少しずつ進めても大丈夫です。 — ソートメーカー・ティアー表
        static var setupLong: LocalizedStringResource {
            LocalizedStringResource("sortmaker.setup.long", defaultValue: "長めです。途中保存されるので、少しずつ進めても大丈夫です。", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 未分類は名前で絞り込めるので、全人からでも探して振り分けられます。 — ソートメーカー・ティアー表
        static var setupManyIdols: LocalizedStringResource {
            LocalizedStringResource("sortmaker.setup.many_idols", defaultValue: "未分類は名前で絞り込めるので、全人からでも探して振り分けられます。", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 未分類は名前で絞り込めるので、全曲からでも探して振り分けられます。 — ソートメーカー・ティアー表
        static var setupManySongs: LocalizedStringResource {
            LocalizedStringResource("sortmaker.setup.many_songs", defaultValue: "未分類は名前で絞り込めるので、全曲からでも探して振り分けられます。", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 見る — 前回の結果を開くボタン
        static var setupOpenResult: LocalizedStringResource {
            LocalizedStringResource("sortmaker.setup.open_result", defaultValue: "見る", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {percent}% · {count}戦 済み — ソートメーカー・ティアー表 — 引数: percent (int), count (count)
        static func setupProgress(percent: Int, count: Int) -> LocalizedStringResource {
            LocalizedStringResource("sortmaker.setup.progress", defaultValue: "\(String(percent))% · \(count)戦 済み", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// リミックス・別バージョンも入れる — ソートメーカー・ティアー表
        static var setupRemixes: LocalizedStringResource {
            LocalizedStringResource("sortmaker.setup.remixes", defaultValue: "リミックス・別バージョンも入れる", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 最初から始める — ソートメーカー・ティアー表
        static var setupRestart: LocalizedStringResource {
            LocalizedStringResource("sortmaker.setup.restart", defaultValue: "最初から始める", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 前回の結果を消して新しく始めますか？ — ソートメーカー・ティアー表
        static var setupRestartFinished: LocalizedStringResource {
            LocalizedStringResource("sortmaker.setup.restart_finished", defaultValue: "前回の結果を消して新しく始めますか？", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 前回の続きを消して最初から始めますか？ — ソートメーカー・ティアー表
        static var setupRestartUnfinished: LocalizedStringResource {
            LocalizedStringResource("sortmaker.setup.restart_unfinished", defaultValue: "前回の続きを消して最初から始めますか？", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 再開 — 途中のものを続けるボタン
        static var setupResume: LocalizedStringResource {
            LocalizedStringResource("sortmaker.setup.resume", defaultValue: "再開", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// つづきから — ソートメーカー・ティアー表
        static var setupResumeLabel: LocalizedStringResource {
            LocalizedStringResource("sortmaker.setup.resume_label", defaultValue: "つづきから", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌唱 — アイドルを選ぶ画面の題
        static var setupSinger: LocalizedStringResource {
            LocalizedStringResource("sortmaker.setup.singer", defaultValue: "歌唱", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドルの指定を外す — ソートメーカー・ティアー表
        static var setupSingerClear: LocalizedStringResource {
            LocalizedStringResource("sortmaker.setup.singer_clear", defaultValue: "アイドルの指定を外す", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 指定なし — ソートメーカー・ティアー表
        static var setupSingerNone: LocalizedStringResource {
            LocalizedStringResource("sortmaker.setup.singer_none", defaultValue: "指定なし", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 対戦を重ねると、あなたの好きなアイドルランキングができあがります。途中でやめても続きから遊べます。 — ソートメーカー・ティアー表
        static var setupSortIdolsLead: LocalizedStringResource {
            LocalizedStringResource("sortmaker.setup.sort_idols_lead", defaultValue: "対戦を重ねると、あなたの好きなアイドルランキングができあがります。途中でやめても続きから遊べます。", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 対戦を重ねると、あなたの好きな曲ランキングができあがります。途中でやめても続きから遊べます。 — ソートメーカー・ティアー表
        static var setupSortSongsLead: LocalizedStringResource {
            LocalizedStringResource("sortmaker.setup.sort_songs_lead", defaultValue: "対戦を重ねると、あなたの好きな曲ランキングができあがります。途中でやめても続きから遊べます。", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 2つから好きな方を選ぶだけ — ソートメーカー・ティアー表
        static var setupSortTitle: LocalizedStringResource {
            LocalizedStringResource("sortmaker.setup.sort_title", defaultValue: "2つから好きな方を選ぶだけ", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// はじめる — ソートメーカー・ティアー表
        static var setupStart: LocalizedStringResource {
            LocalizedStringResource("sortmaker.setup.start", defaultValue: "はじめる", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ティアー表をつくる — ソートメーカー・ティアー表
        static var setupStartTier: LocalizedStringResource {
            LocalizedStringResource("sortmaker.setup.start_tier", defaultValue: "ティアー表をつくる", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 対象 — 対象の数の見出し
        static var setupTarget: LocalizedStringResource {
            LocalizedStringResource("sortmaker.setup.target", defaultValue: "対象", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 選んだ対象がぜんぶ未分類に並びます。段の数・名前・色は自由に変えられ、何枚でも端末に保存できます。 — ソートメーカー・ティアー表
        static var setupTierLead: LocalizedStringResource {
            LocalizedStringResource("sortmaker.setup.tier_lead", defaultValue: "選んだ対象がぜんぶ未分類に並びます。段の数・名前・色は自由に変えられ、何枚でも端末に保存できます。", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 段に振り分けて1枚の画像に — ソートメーカー・ティアー表
        static var setupTierTitle: LocalizedStringResource {
            LocalizedStringResource("sortmaker.setup.tier_title", defaultValue: "段に振り分けて1枚の画像に", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 2{unit}以上になるように絞り込みをゆるめてください。 — unit は 曲 / 人 — 引数: unit (string)
        static func setupTooFew(unit: String) -> LocalizedStringResource {
            LocalizedStringResource("sortmaker.setup.too_few", defaultValue: "2\(unit)以上になるように絞り込みをゆるめてください。", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 1位 {name} — name は曲名かアイドル名 — 引数: name (string)
        static func setupTopName(name: String) -> LocalizedStringResource {
            LocalizedStringResource("sortmaker.setup.top_name", defaultValue: "1位 \(name)", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲の種類 — ソートメーカー・ティアー表
        static var setupType: LocalizedStringResource {
            LocalizedStringResource("sortmaker.setup.type", defaultValue: "曲の種類", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// かなり長くなります。ブランドを絞るか「ベスト10」がおすすめです。途中保存されるので少しずつでも大丈夫です。 — ソートメーカー・ティアー表
        static var setupVeryLong: LocalizedStringResource {
            LocalizedStringResource("sortmaker.setup.very_long", defaultValue: "かなり長くなります。ブランドを絞るか「ベスト10」がおすすめです。途中保存されるので少しずつでも大丈夫です。", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// テキストでシェア — ソートメーカー・ティアー表
        static var shareText: LocalizedStringResource {
            LocalizedStringResource("sortmaker.share.text", defaultValue: "テキストでシェア", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全部振り分けました — ソートメーカー・ティアー表
        static var tierAllPlaced: LocalizedStringResource {
            LocalizedStringResource("sortmaker.tier.all_placed", defaultValue: "全部振り分けました", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全部を未分類に戻す — ソートメーカー・ティアー表
        static var tierClear: LocalizedStringResource {
            LocalizedStringResource("sortmaker.tier.clear", defaultValue: "全部を未分類に戻す", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 未分類に戻す — ソートメーカー・ティアー表
        static var tierClearAction: LocalizedStringResource {
            LocalizedStringResource("sortmaker.tier.clear_action", defaultValue: "未分類に戻す", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全部を未分類に戻しますか？ — ソートメーカー・ティアー表
        static var tierClearConfirm: LocalizedStringResource {
            LocalizedStringResource("sortmaker.tier.clear_confirm", defaultValue: "全部を未分類に戻しますか？", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ここへ移す — ソートメーカー・ティアー表
        static var tierDropHere: LocalizedStringResource {
            LocalizedStringResource("sortmaker.tier.drop_here", defaultValue: "ここへ移す", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名前と段を編集 — ソートメーカー・ティアー表
        static var tierEdit: LocalizedStringResource {
            LocalizedStringResource("sortmaker.tier.edit", defaultValue: "名前と段を編集", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 段を編集 — ソートメーカー・ティアー表
        static var tierEditTiers: LocalizedStringResource {
            LocalizedStringResource("sortmaker.tier.edit_tiers", defaultValue: "段を編集", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名前で絞り込み — 入力欄の薄い文字
        static var tierFilterIdols: LocalizedStringResource {
            LocalizedStringResource("sortmaker.tier.filter_idols", defaultValue: "名前で絞り込み", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲名・歌唱で絞り込み — 入力欄の薄い文字
        static var tierFilterSongs: LocalizedStringResource {
            LocalizedStringResource("sortmaker.tier.filter_songs", defaultValue: "曲名・歌唱で絞り込み", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タップで選んで下のボタンで段を選ぶか、長押しでつかんで段まで運んでください。段の中の札の上に落とすと、その左に入ります。変えるたびに端末に保存されます。 — ソートメーカー・ティアー表
        static var tierHowTo: LocalizedStringResource {
            LocalizedStringResource("sortmaker.tier.how_to", defaultValue: "タップで選んで下のボタンで段を選ぶか、長押しでつかんで段まで運んでください。段の中の札の上に落とすと、その左に入ります。変えるたびに端末に保存されます。", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 好きなアイドルティアー表 — 名前を付けていない表の名前
        static var tierIdolDefault: LocalizedStringResource {
            LocalizedStringResource("sortmaker.tier.idol_default", defaultValue: "好きなアイドルティアー表", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドルのティアー表 — ソートメーカー・ティアー表
        static var tierIdolTitle: LocalizedStringResource {
            LocalizedStringResource("sortmaker.tier.idol_title", defaultValue: "アイドルのティアー表", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 選んだものをこの左へ移す — ソートメーカー・ティアー表
        static var tierInsertLeftA11y: LocalizedStringResource {
            LocalizedStringResource("sortmaker.tier.insert_left.a11y", defaultValue: "選んだものをこの左へ移す", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// その他 — メニューのボタンの読み上げ
        static var tierMoreA11y: LocalizedStringResource {
            LocalizedStringResource("sortmaker.tier.more.a11y", defaultValue: "その他", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「{title}」をどこへ？ — title は曲名かアイドル名 — 引数: title (string)
        static func tierMoveTitle(title: String) -> LocalizedStringResource {
            LocalizedStringResource("sortmaker.tier.move_title", defaultValue: "「\(title)」をどこへ？", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 当てはまるものがありません — ソートメーカー・ティアー表
        static var tierNoMatch: LocalizedStringResource {
            LocalizedStringResource("sortmaker.tier.no_match", defaultValue: "当てはまるものがありません", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 詳細を見る — ソートメーカー・ティアー表
        static var tierOpenDetail: LocalizedStringResource {
            LocalizedStringResource("sortmaker.tier.open_detail", defaultValue: "詳細を見る", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ソート結果のたたき台に戻す — ソートメーカー・ティアー表
        static var tierResetToSort: LocalizedStringResource {
            LocalizedStringResource("sortmaker.tier.reset_to_sort", defaultValue: "ソート結果のたたき台に戻す", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name} {count}件 — name は段の名前 — 引数: name (string), count (int)
        static func tierRowA11y(name: String, count: Int) -> LocalizedStringResource {
            LocalizedStringResource("sortmaker.tier.row.a11y", defaultValue: "\(name) \(String(count))件", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 選んでから段を指定 — ソートメーカー・ティアー表
        static var tierSelectA11y: LocalizedStringResource {
            LocalizedStringResource("sortmaker.tier.select.a11y", defaultValue: "選んでから段を指定", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 好きな曲ティアー表 — 名前を付けていない表の名前
        static var tierSongDefault: LocalizedStringResource {
            LocalizedStringResource("sortmaker.tier.song_default", defaultValue: "好きな曲ティアー表", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲のティアー表 — ソートメーカー・ティアー表
        static var tierSongTitle: LocalizedStringResource {
            LocalizedStringResource("sortmaker.tier.song_title", defaultValue: "曲のティアー表", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {scope} · {placed} / {total} 振り分け済み — scope は対象の説明 — 引数: scope (string), placed (int), total (int)
        static func tierSummary(scope: String, placed: Int, total: Int) -> LocalizedStringResource {
            LocalizedStringResource("sortmaker.tier.summary", defaultValue: "\(scope) · \(String(placed)) / \(String(total)) 振り分け済み", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 選んだものを未分類へ戻す — ソートメーカー・ティアー表
        static var tierUnplaceA11y: LocalizedStringResource {
            LocalizedStringResource("sortmaker.tier.unplace.a11y", defaultValue: "選んだものを未分類へ戻す", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 未分類 — まだ段に入れていないもの
        static var tierUnplaced: LocalizedStringResource {
            LocalizedStringResource("sortmaker.tier.unplaced", defaultValue: "未分類", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 好きなアイドルソート — 機能名。2 人ずつ選んで好きな順に並べる
        static var titleIdol: LocalizedStringResource {
            LocalizedStringResource("sortmaker.title.idol", defaultValue: "好きなアイドルソート", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 好きな曲ソート — 機能名。2 曲ずつ選んで好きな順に並べる
        static var titleSong: LocalizedStringResource {
            LocalizedStringResource("sortmaker.title.song", defaultValue: "好きな曲ソート", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全体曲 — 曲の種類の絞り込み。全員で歌う曲
        static var typeAll: LocalizedStringResource {
            LocalizedStringResource("sortmaker.type.all", defaultValue: "全体曲", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// すべて — 曲の種類の絞り込み
        static var typeAny: LocalizedStringResource {
            LocalizedStringResource("sortmaker.type.any", defaultValue: "すべて", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ソロ曲 — 曲の種類の絞り込み
        static var typeSolo: LocalizedStringResource {
            LocalizedStringResource("sortmaker.type.solo", defaultValue: "ソロ曲", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ユニット曲 — 曲の種類の絞り込み
        static var typeUnit: LocalizedStringResource {
            LocalizedStringResource("sortmaker.type.unit", defaultValue: "ユニット曲", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 戦 — 対戦の回数に付く単位
        static var unitBattles: LocalizedStringResource {
            LocalizedStringResource("sortmaker.unit.battles", defaultValue: "戦", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 人 — 数の横に付く単位
        static var unitPeople: LocalizedStringResource {
            LocalizedStringResource("sortmaker.unit.people", defaultValue: "人", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲 — 数の横に付く単位
        static var unitSongs: LocalizedStringResource {
            LocalizedStringResource("sortmaker.unit.songs", defaultValue: "曲", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 不明 — データから無くなった曲・アイドルの読み上げ
        static var unknownA11y: LocalizedStringResource {
            LocalizedStringResource("sortmaker.unknown.a11y", defaultValue: "不明", table: "Sortmaker", locale: L10n.locale, bundle: L10n.bundle)
        }
    }
}
