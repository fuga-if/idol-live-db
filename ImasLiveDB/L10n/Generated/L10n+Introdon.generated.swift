// 生成物: i18n/catalog/introdon.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/introdon.json の文言 (表 Introdon)
    enum Introdon {
        /// 4択 — イントロドン
        static var answerChoices: LocalizedStringResource {
            LocalizedStringResource("introdon.answer.choices", defaultValue: "4択", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タップで回答 — イントロドン
        static var answerChoicesNote: LocalizedStringResource {
            LocalizedStringResource("introdon.answer.choices_note", defaultValue: "タップで回答", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 音声判定 — 声で答える方式
        static var answerVoice: LocalizedStringResource {
            LocalizedStringResource("introdon.answer.voice", defaultValue: "音声判定", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 声で曲名を回答 — イントロドン
        static var answerVoiceNote: LocalizedStringResource {
            LocalizedStringResource("introdon.answer.voice_note", defaultValue: "声で曲名を回答", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Apple Music を許可する — 許可を求めるボタン
        static var authAllow: LocalizedStringResource {
            LocalizedStringResource("introdon.auth.allow", defaultValue: "Apple Music を許可する", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Apple Music が未認証です — イントロドン
        static var authNeeded: LocalizedStringResource {
            LocalizedStringResource("introdon.auth.needed", defaultValue: "Apple Music が未認証です", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全曲チャレンジ · {number} / {total} — 何曲目か / 全曲数 — 引数: number (string), total (string)
        static func gameAllPosition(number: String, total: String) -> LocalizedStringResource {
            LocalizedStringResource("introdon.game.all_position", defaultValue: "全曲チャレンジ · \(number) / \(total)", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全 {total} 問中 {count} 問 回答済み — イントロドン — 引数: total (int), count (count)
        static func gameAnswered(total: Int, count: Int) -> LocalizedStringResource {
            LocalizedStringResource("introdon.game.answered", defaultValue: "全 \(String(total)) 問中 \(count) 問 回答済み", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// わかったらタップ — イントロドン
        static var gameBuzzHint: LocalizedStringResource {
            LocalizedStringResource("introdon.game.buzz_hint", defaultValue: "わかったらタップ", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count} 連続正解中 — イントロドン — 引数: count (count)
        static func gameCombo(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("introdon.game.combo", defaultValue: "\(count) 連続正解中", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {label} {seconds}秒 — label は「再生」 — 引数: label (string), seconds (string)
        static func gameElapsed(label: String, seconds: String) -> LocalizedStringResource {
            LocalizedStringResource("introdon.game.elapsed", defaultValue: "\(label) \(seconds)秒", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 次の曲 — この曲を飛ばすボタン
        static var gameNextSong: LocalizedStringResource {
            LocalizedStringResource("introdon.game.next_song", defaultValue: "次の曲", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲名を選んでください — イントロドン
        static var gamePickTitle: LocalizedStringResource {
            LocalizedStringResource("introdon.game.pick_title", defaultValue: "曲名を選んでください", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 再生 — 流した秒数の前に付く言葉 (「再生 3.2秒」)
        static var gamePlaying: LocalizedStringResource {
            LocalizedStringResource("introdon.game.playing", defaultValue: "再生", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count} 曲目まで · {correct} 曲正解 — イントロドン — 引数: count (count), correct (string)
        static func gameProgress(count: Int, correct: String) -> LocalizedStringResource {
            LocalizedStringResource("introdon.game.progress", defaultValue: "\(count) 曲目まで · \(correct) 曲正解", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲名は？ — イントロドン
        static var gameQuestion: LocalizedStringResource {
            LocalizedStringResource("introdon.game.question", defaultValue: "曲名は？", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 終了 — 確かめのボタン
        static var gameQuit: LocalizedStringResource {
            LocalizedStringResource("introdon.game.quit", defaultValue: "終了", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ゲームを終了 — × ボタンの読み上げ
        static var gameQuitA11y: LocalizedStringResource {
            LocalizedStringResource("introdon.game.quit.a11y", defaultValue: "ゲームを終了", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ゲームを終了しますか？ — イントロドン
        static var gameQuitConfirm: LocalizedStringResource {
            LocalizedStringResource("introdon.game.quit_confirm", defaultValue: "ゲームを終了しますか？", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// もう一度 — イントロを頭から流し直すボタン
        static var gameReplay: LocalizedStringResource {
            LocalizedStringResource("introdon.game.replay", defaultValue: "もう一度", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ラッシュ 残り{seconds}秒 — イントロドン — 引数: seconds (int)
        static func gameRushLeftA11y(seconds: Int) -> LocalizedStringResource {
            LocalizedStringResource("introdon.game.rush_left.a11y", defaultValue: "ラッシュ 残り\(String(seconds))秒", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲名を声で答えてください — イントロドン
        static var gameSayTitle: LocalizedStringResource {
            LocalizedStringResource("introdon.game.say_title", defaultValue: "曲名を声で答えてください", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 対戦モード — 見出し
        static var homeBattle: LocalizedStringResource {
            LocalizedStringResource("introdon.home.battle", defaultValue: "対戦モード", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 姉妹アプリ「イントロドン」でローカル・オンライン対戦ができます — イントロドン
        static var homeBattleNote: LocalizedStringResource {
            LocalizedStringResource("introdon.home.battle_note", defaultValue: "姉妹アプリ「イントロドン」でローカル・オンライン対戦ができます", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 友達と対戦したい方へ — イントロドン
        static var homeBattleTitle: LocalizedStringResource {
            LocalizedStringResource("introdon.home.battle_title", defaultValue: "友達と対戦したい方へ", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Apple Music のイントロを聴いて曲名をいち早く当てよう — イントロドン
        static var homeLead: LocalizedStringResource {
            LocalizedStringResource("introdon.home.lead", defaultValue: "Apple Music のイントロを聴いて曲名をいち早く当てよう", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// App Store で開く — イントロドン
        static var homeOpenStore: LocalizedStringResource {
            LocalizedStringResource("introdon.home.open_store", defaultValue: "App Store で開く", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ゲームをはじめる — イントロドン
        static var homeStart: LocalizedStringResource {
            LocalizedStringResource("introdon.home.start", defaultValue: "ゲームをはじめる", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 問題を生成中... — イントロドン
        static var loading: LocalizedStringResource {
            LocalizedStringResource("introdon.loading", defaultValue: "問題を生成中...", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全曲チャレンジ — モード名
        static var modeAll: LocalizedStringResource {
            LocalizedStringResource("introdon.mode.all", defaultValue: "全曲チャレンジ", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全曲出し切るまで・タイムと正答率を競う — イントロドン
        static var modeAllNote: LocalizedStringResource {
            LocalizedStringResource("introdon.mode.all_note", defaultValue: "全曲出し切るまで・タイムと正答率を競う", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ノーマル — モード名
        static var modeNormal: LocalizedStringResource {
            LocalizedStringResource("introdon.mode.normal", defaultValue: "ノーマル", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 決めた問題数で挑戦 — イントロドン
        static var modeNormalNote: LocalizedStringResource {
            LocalizedStringResource("introdon.mode.normal_note", defaultValue: "決めた問題数で挑戦", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// パーティ対戦 — モード名
        static var modeParty: LocalizedStringResource {
            LocalizedStringResource("introdon.mode.party", defaultValue: "パーティ対戦", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 1台2人・分割画面で早押し — イントロドン
        static var modePartyNote: LocalizedStringResource {
            LocalizedStringResource("introdon.mode.party_note", defaultValue: "1台2人・分割画面で早押し", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ラッシュ — モード名
        static var modeRush: LocalizedStringResource {
            LocalizedStringResource("introdon.mode.rush", defaultValue: "ラッシュ", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 制限時間内に何問正解できるか — イントロドン
        static var modeRushNote: LocalizedStringResource {
            LocalizedStringResource("introdon.mode.rush_note", defaultValue: "制限時間内に何問正解できるか", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// もう一度 — 同じ設定でもう 1 回対戦するボタン
        static var partyAgain: LocalizedStringResource {
            LocalizedStringResource("introdon.party.again", defaultValue: "もう一度", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 正解 — 下に正しい曲名が出る見出し
        static var partyAnswer: LocalizedStringResource {
            LocalizedStringResource("introdon.party.answer", defaultValue: "正解", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name} 回答中 — name は 1P / 2P — 引数: name (string)
        static func partyAnswering(name: String) -> LocalizedStringResource {
            LocalizedStringResource("introdon.party.answering", defaultValue: "\(name) 回答中", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タップで早押し！ — イントロドン
        static var partyBuzz: LocalizedStringResource {
            LocalizedStringResource("introdon.party.buzz", defaultValue: "タップで早押し！", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 早押し成立！回答してください — イントロドン
        static var partyBuzzed: LocalizedStringResource {
            LocalizedStringResource("introdon.party.buzzed", defaultValue: "早押し成立！回答してください", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 正解！ +1 — イントロドン
        static var partyCorrectPoint: LocalizedStringResource {
            LocalizedStringResource("introdon.party.correct_point", defaultValue: "正解！ +1", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 引き分け — イントロドン
        static var partyDraw: LocalizedStringResource {
            LocalizedStringResource("introdon.party.draw", defaultValue: "引き分け", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// わからない — 降参するボタン
        static var partyGiveUp: LocalizedStringResource {
            LocalizedStringResource("introdon.party.give_up", defaultValue: "わからない", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 退出 — イントロドン
        static var partyLeave: LocalizedStringResource {
            LocalizedStringResource("introdon.party.leave", defaultValue: "退出", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 次のラウンドへ — イントロドン
        static var partyNextRound: LocalizedStringResource {
            LocalizedStringResource("introdon.party.next_round", defaultValue: "次のラウンドへ", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 相手が回答中… — イントロドン
        static var partyOpponentAnswering: LocalizedStringResource {
            LocalizedStringResource("introdon.party.opponent_answering", defaultValue: "相手が回答中…", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タップで頭から再生します。長押しの間は流し続けます — イントロドン
        static var partyPlayA11y: LocalizedStringResource {
            LocalizedStringResource("introdon.party.play.a11y", defaultValue: "タップで頭から再生します。長押しの間は流し続けます", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 頭から再生 — イントロドン
        static var partyPlayFromStart: LocalizedStringResource {
            LocalizedStringResource("introdon.party.play_from_start", defaultValue: "頭から再生", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 対戦を終了 — × ボタンの読み上げ
        static var partyQuitA11y: LocalizedStringResource {
            LocalizedStringResource("introdon.party.quit.a11y", defaultValue: "対戦を終了", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 対戦を終了しますか？ — イントロドン
        static var partyQuitConfirm: LocalizedStringResource {
            LocalizedStringResource("introdon.party.quit_confirm", defaultValue: "対戦を終了しますか？", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 結果を見る — イントロドン
        static var partySeeResult: LocalizedStringResource {
            LocalizedStringResource("introdon.party.see_result", defaultValue: "結果を見る", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name} の勝ち！ — name は 1P / 2P — 引数: name (string)
        static func partyWinner(name: String) -> LocalizedStringResource {
            LocalizedStringResource("introdon.party.winner", defaultValue: "\(name) の勝ち！", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// フル再生 — 曲そのものを Apple Music で流す方式
        static var playbackFull: LocalizedStringResource {
            LocalizedStringResource("introdon.playback.full", defaultValue: "フル再生", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 実イントロ(要サブスク) — イントロドン
        static var playbackFullNote: LocalizedStringResource {
            LocalizedStringResource("introdon.playback.full_note", defaultValue: "実イントロ(要サブスク)", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プレビュー — 30 秒の試聴音源を流す方式
        static var playbackPreview: LocalizedStringResource {
            LocalizedStringResource("introdon.playback.preview", defaultValue: "プレビュー", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 30秒・サクサク — イントロドン
        static var playbackPreviewNote: LocalizedStringResource {
            LocalizedStringResource("introdon.playback.preview_note", defaultValue: "30秒・サクサク", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ベストタイム更新 — 判子
        static var resultBestTime: LocalizedStringResource {
            LocalizedStringResource("introdon.result.best_time", defaultValue: "ベストタイム更新", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ラッシュ {seconds}秒 — モード名と制限時間 — 引数: seconds (int)
        static func resultRush(seconds: Int) -> LocalizedStringResource {
            LocalizedStringResource("introdon.result.rush", defaultValue: "ラッシュ \(String(seconds))秒", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 結果を画像でシェア — シェアのボタンの読み上げ
        static var resultShareA11y: LocalizedStringResource {
            LocalizedStringResource("introdon.result.share.a11y", defaultValue: "結果を画像でシェア", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// スキップ — 答えずに飛ばした問題の「あなたの回答」に出る
        static var resultSkipped: LocalizedStringResource {
            LocalizedStringResource("introdon.result.skipped", defaultValue: "スキップ", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タイム — かかった時間の見出し
        static var resultTime: LocalizedStringResource {
            LocalizedStringResource("introdon.result.time", defaultValue: "タイム", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// イントロドン · {mode} — mode はモード名 — 引数: mode (string)
        static func resultTitle(mode: String) -> LocalizedStringResource {
            LocalizedStringResource("introdon.result.title", defaultValue: "イントロドン · \(mode)", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 詳細設定 — 見出し
        static var setupAdvanced: LocalizedStringResource {
            LocalizedStringResource("introdon.setup.advanced", defaultValue: "詳細設定", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 選択した出題範囲の全曲を出し切るまで挑戦。タイムと正答率を競います。 — イントロドン
        static var setupAllNote: LocalizedStringResource {
            LocalizedStringResource("introdon.setup.all_note", defaultValue: "選択した出題範囲の全曲を出し切るまで挑戦。タイムと正答率を競います。", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 回答方式 — 見出し
        static var setupAnswerMode: LocalizedStringResource {
            LocalizedStringResource("introdon.setup.answer_mode", defaultValue: "回答方式", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 問題数 — 見出し
        static var setupCount: LocalizedStringResource {
            LocalizedStringResource("introdon.setup.count", defaultValue: "問題数", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 再生時間 — イントロドン
        static var setupDuration: LocalizedStringResource {
            LocalizedStringResource("introdon.setup.duration", defaultValue: "再生時間", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// エラー: {reason} — reason は OS のエラー文 — 引数: reason (string)
        static func setupError(reason: String) -> LocalizedStringResource {
            LocalizedStringResource("introdon.setup.error", defaultValue: "エラー: \(reason)", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 難易度 (イントロ再生時間) — 見出し
        static var setupLevel: LocalizedStringResource {
            LocalizedStringResource("introdon.setup.level", defaultValue: "難易度 (イントロ再生時間)", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// モード — 見出し
        static var setupMode: LocalizedStringResource {
            LocalizedStringResource("introdon.setup.mode", defaultValue: "モード", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 対象の曲が見つかりませんでした。ブランドを増やしてお試しください。 — イントロドン
        static var setupNoSongs: LocalizedStringResource {
            LocalizedStringResource("introdon.setup.no_songs", defaultValue: "対象の曲が見つかりませんでした。ブランドを増やしてお試しください。", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 再生 — 流す秒数の下の一言 (「2秒 / 再生」)
        static var setupPlay: LocalizedStringResource {
            LocalizedStringResource("introdon.setup.play", defaultValue: "再生", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 再生方式 — 見出し
        static var setupPlayback: LocalizedStringResource {
            LocalizedStringResource("introdon.setup.playback", defaultValue: "再生方式", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲一覧の絞り込み — 曲一覧の絞り込みから来たときの出題範囲の名前
        static var setupPreset: LocalizedStringResource {
            LocalizedStringResource("introdon.setup.preset", defaultValue: "曲一覧の絞り込み", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {songs}曲から出題 — イントロドン — 引数: songs (int)
        static func setupPresetCount(songs: Int) -> LocalizedStringResource {
            LocalizedStringResource("introdon.setup.preset_count", defaultValue: "\(String(songs))曲から出題", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 出題範囲 — 見出し
        static var setupRange: LocalizedStringResource {
            LocalizedStringResource("introdon.setup.range", defaultValue: "出題範囲", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ブランドで絞る — 見出しの横の一言
        static var setupRangeByBrand: LocalizedStringResource {
            LocalizedStringResource("introdon.setup.range_by_brand", defaultValue: "ブランドで絞る", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 出題範囲を変更 — イントロドン
        static var setupRangeChange: LocalizedStringResource {
            LocalizedStringResource("introdon.setup.range_change", defaultValue: "出題範囲を変更", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグ・担当・検索で絞り込んで出題 — 曲一覧を開いて絞り込むボタン
        static var setupRangeRefine: LocalizedStringResource {
            LocalizedStringResource("introdon.setup.range_refine", defaultValue: "タグ・担当・検索で絞り込んで出題", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ラウンド数 — 見出し
        static var setupRounds: LocalizedStringResource {
            LocalizedStringResource("introdon.setup.rounds", defaultValue: "ラウンド数", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {seconds}秒 — イントロを流す秒数 — 引数: seconds (string)
        static func setupSeconds(seconds: String) -> LocalizedStringResource {
            LocalizedStringResource("introdon.setup.seconds", defaultValue: "\(seconds)秒", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// スタート — ゲームを始めるボタン
        static var setupStart: LocalizedStringResource {
            LocalizedStringResource("introdon.setup.start", defaultValue: "スタート", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 超イントロ — 1 秒未満だけ流す難しい設定
        static var setupSuperIntro: LocalizedStringResource {
            LocalizedStringResource("introdon.setup.super_intro", defaultValue: "超イントロ", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 制限時間 — 見出し
        static var setupTimeLimit: LocalizedStringResource {
            LocalizedStringResource("introdon.setup.time_limit", defaultValue: "制限時間", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 設定 — 画面の題
        static var setupTitle: LocalizedStringResource {
            LocalizedStringResource("introdon.setup.title", defaultValue: "設定", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// イントロドン — ゲーム名
        static var title: LocalizedStringResource {
            LocalizedStringResource("introdon.title", defaultValue: "イントロドン", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 問 — 数の下に付く単位
        static var unitQuestions: LocalizedStringResource {
            LocalizedStringResource("introdon.unit.questions", defaultValue: "問", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 秒 — 数の下に付く単位
        static var unitSeconds: LocalizedStringResource {
            LocalizedStringResource("introdon.unit.seconds", defaultValue: "秒", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 設定アプリでマイクと音声認識を許可してください — イントロドン
        static var voiceDenied: LocalizedStringResource {
            LocalizedStringResource("introdon.voice.denied", defaultValue: "設定アプリでマイクと音声認識を許可してください", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 設定アプリから「マイク」と「音声認識」の権限を許可してください。 — イントロドン
        static var voiceDeniedNote: LocalizedStringResource {
            LocalizedStringResource("introdon.voice.denied_note", defaultValue: "設定アプリから「マイク」と「音声認識」の権限を許可してください。", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 音声認識を許可してください — イントロドン
        static var voiceDeniedTitle: LocalizedStringResource {
            LocalizedStringResource("introdon.voice.denied_title", defaultValue: "音声認識を許可してください", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 聴取中… 曲名を声で答えてください — イントロドン
        static var voiceListening: LocalizedStringResource {
            LocalizedStringResource("introdon.voice.listening", defaultValue: "聴取中… 曲名を声で答えてください", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// マイクで回答 — イントロドン
        static var voiceStart: LocalizedStringResource {
            LocalizedStringResource("introdon.voice.start", defaultValue: "マイクで回答", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 聴取を停止 — イントロドン
        static var voiceStop: LocalizedStringResource {
            LocalizedStringResource("introdon.voice.stop", defaultValue: "聴取を停止", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// マイクをタップして回答 — イントロドン
        static var voiceTap: LocalizedStringResource {
            LocalizedStringResource("introdon.voice.tap", defaultValue: "マイクをタップして回答", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// マイクをタップして声で回答 — イントロドン
        static var voiceTapFirst: LocalizedStringResource {
            LocalizedStringResource("introdon.voice.tap_first", defaultValue: "マイクをタップして声で回答", table: "Introdon", locale: L10n.locale, bundle: L10n.bundle)
        }
    }
}
