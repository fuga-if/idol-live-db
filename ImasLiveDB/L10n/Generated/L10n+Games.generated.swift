// 生成物: i18n/catalog/games.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/games.json の文言 (表 Games)
    enum Games {
        /// 全員正解！ — クイズ・ゲーム
        static var colorAllCorrect: LocalizedStringResource {
            LocalizedStringResource("games.color.all_correct", defaultValue: "全員正解！", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 答え合わせ — 見出し
        static var colorAnswers: LocalizedStringResource {
            LocalizedStringResource("games.color.answers", defaultValue: "答え合わせ", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 丸の中が選んだ色、名前の下が本人の色 — クイズ・ゲーム
        static var colorAnswersNote: LocalizedStringResource {
            LocalizedStringResource("games.color.answers_note", defaultValue: "丸の中が選んだ色、名前の下が本人の色", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名前からイメージカラーを — ゲーム一覧の説明
        static var colorBlurb: LocalizedStringResource {
            LocalizedStringResource("games.color.blurb", defaultValue: "名前からイメージカラーを", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名前を見て、その子のイメージカラーを 4 色から選ぶ — クイズ・ゲーム
        static var colorChoiceNote: LocalizedStringResource {
            LocalizedStringResource("games.color.choice_note", defaultValue: "名前を見て、その子のイメージカラーを 4 色から選ぶ", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 色の系統 — ヒントの名前
        static var colorHintFamily: LocalizedStringResource {
            LocalizedStringResource("games.color.hint_family", defaultValue: "色の系統", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 2色に — 2択のヒントを開いた後の表示
        static var colorHintFiftyOpen: LocalizedStringResource {
            LocalizedStringResource("games.color.hint_fifty_open", defaultValue: "2色に", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 判定する — 答え合わせをするボタン
        static var colorJudge: LocalizedStringResource {
            LocalizedStringResource("games.color.judge", defaultValue: "判定する", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 出題ブランドを選んで、似た色のメンバーの色を当てよう。 — クイズ・ゲーム
        static var colorLead: LocalizedStringResource {
            LocalizedStringResource("games.color.lead", defaultValue: "出題ブランドを選んで、似た色のメンバーの色を当てよう。", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全員当てると点灯 · {level} — ペンライトの帯の下の一言。level は難易度 — 引数: level (string)
        static func colorLightAll(level: String) -> LocalizedStringResource {
            LocalizedStringResource("games.color.light_all", defaultValue: "全員当てると点灯 · \(level)", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 色をドラッグ、またはタップで割り当て — クイズ・ゲーム
        static var colorMatchHint: LocalizedStringResource {
            LocalizedStringResource("games.color.match_hint", defaultValue: "色をドラッグ、またはタップで割り当て", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// カラーマッチ — ゲーム名
        static var colorMatchName: LocalizedStringResource {
            LocalizedStringResource("games.color.match_name", defaultValue: "カラーマッチ", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 何人かの名前に、色をドラッグで割り当てる — クイズ・ゲーム
        static var colorMatchNote: LocalizedStringResource {
            LocalizedStringResource("games.color.match_note", defaultValue: "何人かの名前に、色をドラッグで割り当てる", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// だれのイメージカラー？ — 問題文
        static var colorMatchQuestion: LocalizedStringResource {
            LocalizedStringResource("games.color.match_question", defaultValue: "だれのイメージカラー？", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 並べる — 何人かの名前に色を割り当てる遊び方
        static var colorModeMatch: LocalizedStringResource {
            LocalizedStringResource("games.color.mode_match", defaultValue: "並べる", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// あと {count} 人 — まだ色を割り当てていない人数 (押せないボタンの文字) — 引数: count (count)
        static func colorPeopleLeft(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("games.color.people_left", defaultValue: "あと \(count) 人", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この子のイメージカラーはどれ？ — 問題文
        static var colorQuestion: LocalizedStringResource {
            LocalizedStringResource("games.color.question", defaultValue: "この子のイメージカラーはどれ？", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// メンバーカラー — ゲーム中の画面の上に出る短い名前
        static var colorShortTitle: LocalizedStringResource {
            LocalizedStringResource("games.color.short_title", defaultValue: "メンバーカラー", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// メンバーカラー合わせ — ゲーム名
        static var colorTitle: LocalizedStringResource {
            LocalizedStringResource("games.color.title", defaultValue: "メンバーカラー合わせ", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 今日のアイドル — 画面の題
        static var dailyIdol: LocalizedStringResource {
            LocalizedStringResource("games.daily.idol", defaultValue: "今日のアイドル", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 各ブランドから今日のアイドルをピックしました。性格でも髪型でも口ぐせでも、思いついたタグを付けて投票しよう（複数OK・同じタグは人数が貯まります）。 — クイズ・ゲーム
        static var dailyIdolLead: LocalizedStringResource {
            LocalizedStringResource("games.daily.idol_lead", defaultValue: "各ブランドから今日のアイドルをピックしました。性格でも髪型でも口ぐせでも、思いついたタグを付けて投票しよう（複数OK・同じタグは人数が貯まります）。", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 今日の1曲 — 画面の題
        static var dailySong: LocalizedStringResource {
            LocalizedStringResource("games.daily.song", defaultValue: "今日の1曲", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 各ブランドから今日の1曲をピックしました。ジャケットをタップで試聴、気になる曲にタグを付けて投票しよう（複数OK・同じタグは人数が貯まります）。 — クイズ・ゲーム
        static var dailySongLead: LocalizedStringResource {
            LocalizedStringResource("games.daily.song_lead", defaultValue: "各ブランドから今日の1曲をピックしました。ジャケットをタップで試聴、気になる曲にタグを付けて投票しよう（複数OK・同じタグは人数が貯まります）。", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグ — タグを付けるボタン
        static var dailyTag: LocalizedStringResource {
            LocalizedStringResource("games.daily.tag", defaultValue: "タグ", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 投票済 — タグの投票を済ませた印
        static var dailyVoted: LocalizedStringResource {
            LocalizedStringResource("games.daily.voted", defaultValue: "投票済", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 未開封 — まだ開いていないヒントの読み上げ
        static var hintClosedA11y: LocalizedStringResource {
            LocalizedStringResource("games.hint.closed.a11y", defaultValue: "未開封", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 2択にする — ヒントの名前。選択肢を 2 つに減らす
        static var hintFifty: LocalizedStringResource {
            LocalizedStringResource("games.hint.fifty", defaultValue: "2択にする", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 無料 — 点が下がらないヒント
        static var hintFree: LocalizedStringResource {
            LocalizedStringResource("games.hint.free", defaultValue: "無料", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ヒント — 開くほど点が下がる — 見出し
        static var hintHeading: LocalizedStringResource {
            LocalizedStringResource("games.hint.heading", defaultValue: "ヒント — 開くほど点が下がる", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name}のヒント (前のヒントを開くと開けます) — name はヒントの名前 — 引数: name (string)
        static func hintLockedA11y(name: String) -> LocalizedStringResource {
            LocalizedStringResource("games.hint.locked.a11y", defaultValue: "\(name)のヒント (前のヒントを開くと開けます)", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 正解でもらえる点 — 見出し
        static var hintMeter: LocalizedStringResource {
            LocalizedStringResource("games.hint.meter", defaultValue: "正解でもらえる点", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 正解でもらえる点 {count}点。{note} — note は「ヒントを開くと減ります」など — 引数: count (count), note (string)
        static func hintMeterA11y(count: Int, note: String) -> LocalizedStringResource {
            LocalizedStringResource("games.hint.meter.a11y", defaultValue: "正解でもらえる点 \(count)点。\(note)", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ヒントを開くと減ります — もらえる点の横の一言
        static var hintMeterNote: LocalizedStringResource {
            LocalizedStringResource("games.hint.meter_note", defaultValue: "ヒントを開くと減ります", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ヒント {count} 枚で −{points} — もらえる点の横の一言 — 引数: count (count), points (int)
        static func hintMeterUsed(count: Int, points: Int) -> LocalizedStringResource {
            LocalizedStringResource("games.hint.meter_used", defaultValue: "ヒント \(count) 枚で −\(String(points))", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 開く — ヒントを開くボタン
        static var hintOpen: LocalizedStringResource {
            LocalizedStringResource("games.hint.open", defaultValue: "開く", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name}のヒントを開く。{count}点下がります — name はヒントの名前 — 引数: name (string), count (count)
        static func hintOpenCostA11y(name: String, count: Int) -> LocalizedStringResource {
            LocalizedStringResource("games.hint.open_cost.a11y", defaultValue: "\(name)のヒントを開く。\(count)点下がります", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name}のヒントを開く。点は下がりません — name はヒントの名前 — 引数: name (string)
        static func hintOpenFreeA11y(name: String) -> LocalizedStringResource {
            LocalizedStringResource("games.hint.open_free.a11y", defaultValue: "\(name)のヒントを開く。点は下がりません", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 再生中 — 開いた試聴ヒントの状態
        static var hintPlaying: LocalizedStringResource {
            LocalizedStringResource("games.hint.playing", defaultValue: "再生中", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 表示中 — 開いたヒントの状態
        static var hintShown: LocalizedStringResource {
            LocalizedStringResource("games.hint.shown", defaultValue: "表示中", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 正解で{count}点 — クイズ・ゲーム — 引数: count (count)
        static func hintWorthA11y(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("games.hint.worth.a11y", defaultValue: "正解で\(count)点", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 最高グレード — S〜D の成績
        static var hubBestGrade: LocalizedStringResource {
            LocalizedStringResource("games.hub.best_grade", defaultValue: "最高グレード", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 最高 {percent}% — 自己ベストの正答率 — 引数: percent (int)
        static func hubBestPercent(percent: Int) -> LocalizedStringResource {
            LocalizedStringResource("games.hub.best_percent", defaultValue: "最高 \(String(percent))%", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 最高 {points} pt — 自己ベストの点 — 引数: points (int)
        static func hubBestPoints(points: Int) -> LocalizedStringResource {
            LocalizedStringResource("games.hub.best_points", defaultValue: "最高 \(String(points)) pt", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 称号ガチャ — 機能名
        static var hubGacha: LocalizedStringResource {
            LocalizedStringResource("games.hub.gacha", defaultValue: "称号ガチャ", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Pポイントで引いて、曲・アイドル・ユニット・公演の称号を集める — クイズ・ゲーム
        static var hubGachaNote: LocalizedStringResource {
            LocalizedStringResource("games.hub.gacha_note", defaultValue: "Pポイントで引いて、曲・アイドル・ユニット・公演の称号を集める", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ゲーム — 一覧の見出し
        static var hubGames: LocalizedStringResource {
            LocalizedStringResource("games.hub.games", defaultValue: "ゲーム", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 前回の1位: {name} — name は曲名かアイドル名 — 引数: name (string)
        static func hubLastTop(name: String) -> LocalizedStringResource {
            LocalizedStringResource("games.hub.last_top", defaultValue: "前回の1位: \(name)", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 未プレイ — まだ遊んでいないゲームの状態
        static var hubNotPlayed: LocalizedStringResource {
            LocalizedStringResource("games.hub.not_played", defaultValue: "未プレイ", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プレイ中 — 途中でやめたゲームの状態
        static var hubPlaying: LocalizedStringResource {
            LocalizedStringResource("games.hub.playing", defaultValue: "プレイ中", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プレイ — 遊んだ回数の見出し。右に「12 回」と続く
        static var hubPlays: LocalizedStringResource {
            LocalizedStringResource("games.hub.plays", defaultValue: "プレイ", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 再開 — 途中のゲームに戻るボタン
        static var hubResume: LocalizedStringResource {
            LocalizedStringResource("games.hub.resume", defaultValue: "再開", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// つづきから — 途中でやめたゲームの見出し
        static var hubResumeLabel: LocalizedStringResource {
            LocalizedStringResource("games.hub.resume_label", defaultValue: "つづきから", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 保存 {count} 件 — 保存したティアー表の数 — 引数: count (count)
        static func hubSavedBoards(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("games.hub.saved_boards", defaultValue: "保存 \(count) 件", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 2人ずつ選んで好きなアイドルの順位を決める — クイズ・ゲーム
        static var hubSortIdolsNote: LocalizedStringResource {
            LocalizedStringResource("games.hub.sort_idols_note", defaultValue: "2人ずつ選んで好きなアイドルの順位を決める", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 2曲ずつ選んで好きな曲の順位を決める — クイズ・ゲーム
        static var hubSortSongsNote: LocalizedStringResource {
            LocalizedStringResource("games.hub.sort_songs_note", defaultValue: "2曲ずつ選んで好きな曲の順位を決める", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ソートメーカー・ティアー表 — 一覧の見出し
        static var hubSortTier: LocalizedStringResource {
            LocalizedStringResource("games.hub.sort_tier", defaultValue: "ソートメーカー・ティアー表", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 連続プレイ — 見出し
        static var hubStreak: LocalizedStringResource {
            LocalizedStringResource("games.hub.streak", defaultValue: "連続プレイ", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count} 日つづけて遊んでいます — クイズ・ゲーム — 引数: count (count)
        static func hubStreakDays(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("games.hub.streak_days", defaultValue: "\(count) 日つづけて遊んでいます", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 今日の 1 ゲームで連続記録が始まります — クイズ・ゲーム
        static var hubStreakStart: LocalizedStringResource {
            LocalizedStringResource("games.hub.streak_start", defaultValue: "今日の 1 ゲームで連続記録が始まります", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 段に振り分けて1枚の画像に — クイズ・ゲーム
        static var hubTierNote: LocalizedStringResource {
            LocalizedStringResource("games.hub.tier_note", defaultValue: "段に振り分けて1枚の画像に", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// クイズ・ゲーム — 画面の題
        static var hubTitle: LocalizedStringResource {
            LocalizedStringResource("games.hub.title", defaultValue: "クイズ・ゲーム", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 累計ポイント — クイズ・ゲーム
        static var hubTotalPoints: LocalizedStringResource {
            LocalizedStringResource("games.hub.total_points", defaultValue: "累計ポイント", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 答える — 選択画面の題
        static var idolAnswer: LocalizedStringResource {
            LocalizedStringResource("games.idol.answer", defaultValue: "答える", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プロフィールから当てる — ゲーム一覧の説明
        static var idolBlurb: LocalizedStringResource {
            LocalizedStringResource("games.idol.blurb", defaultValue: "プロフィールから当てる", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 4人の中から当てる — クイズ・ゲーム
        static var idolChoiceNote: LocalizedStringResource {
            LocalizedStringResource("games.idol.choice_note", defaultValue: "4人の中から当てる", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 出題できる候補が不足しています — クイズ・ゲーム
        static var idolEmpty: LocalizedStringResource {
            LocalizedStringResource("games.idol.empty", defaultValue: "出題できる候補が不足しています", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 出題候補の全員から選ぶ — クイズ・ゲーム
        static var idolHardNote: LocalizedStringResource {
            LocalizedStringResource("games.idol.hard_note", defaultValue: "出題候補の全員から選ぶ", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プロフィールのヒントを手がかりに誰かを当てよう — クイズ・ゲーム
        static var idolLead: LocalizedStringResource {
            LocalizedStringResource("games.idol.lead", defaultValue: "プロフィールのヒントを手がかりに誰かを当てよう", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 4 択を出すにはアイドルが最低 4 名必要です。ブランドの選択を増やしてください。 — クイズ・ゲーム
        static var idolNeedMore: LocalizedStringResource {
            LocalizedStringResource("games.idol.need_more", defaultValue: "4 択を出すにはアイドルが最低 4 名必要です。ブランドの選択を増やしてください。", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドルを選ぶ — 選択画面を開くボタン
        static var idolPick: LocalizedStringResource {
            LocalizedStringResource("games.idol.pick", defaultValue: "アイドルを選ぶ", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// このアイドルはだれ？ — 問題文
        static var idolQuestion: LocalizedStringResource {
            LocalizedStringResource("games.idol.question", defaultValue: "このアイドルはだれ？", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドル当て — ゲーム名 (短い形)
        static var idolShortTitle: LocalizedStringResource {
            LocalizedStringResource("games.idol.short_title", defaultValue: "アイドル当て", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドル当てクイズ — ゲーム名
        static var idolTitle: LocalizedStringResource {
            LocalizedStringResource("games.idol.title", defaultValue: "アイドル当てクイズ", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// イントロを聴いて曲を当てる — ゲーム一覧の説明
        static var introBlurb: LocalizedStringResource {
            LocalizedStringResource("games.intro.blurb", defaultValue: "イントロを聴いて曲を当てる", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// イントロドン — ゲーム名
        static var introTitle: LocalizedStringResource {
            LocalizedStringResource("games.intro.title", defaultValue: "イントロドン", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// やさしい — 難易度
        static var levelEasy: LocalizedStringResource {
            LocalizedStringResource("games.level.easy", defaultValue: "やさしい", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// むずい — 難易度
        static var levelHard: LocalizedStringResource {
            LocalizedStringResource("games.level.hard", defaultValue: "むずい", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ふつう — 難易度
        static var levelNormal: LocalizedStringResource {
            LocalizedStringResource("games.level.normal", defaultValue: "ふつう", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲名当て／続きの行当て — ゲーム一覧の説明
        static var lyricsBlurb: LocalizedStringResource {
            LocalizedStringResource("games.lyrics.blurb", defaultValue: "曲名当て／続きの行当て", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞のある曲を確認中… — クイズ・ゲーム
        static var lyricsCounting: LocalizedStringResource {
            LocalizedStringResource("games.lyrics.counting", defaultValue: "歌詞のある曲を確認中…", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 出題できる歌詞が不足しています — クイズ・ゲーム
        static var lyricsEmpty: LocalizedStringResource {
            LocalizedStringResource("games.lyrics.empty", defaultValue: "出題できる歌詞が不足しています", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞を読み込めませんでした — クイズ・ゲーム
        static var lyricsFetchFailed: LocalizedStringResource {
            LocalizedStringResource("games.lyrics.fetch_failed", defaultValue: "歌詞を読み込めませんでした", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 通信状態を確認して、もう一度お試しください。 — クイズ・ゲーム
        static var lyricsFetchFailedNote: LocalizedStringResource {
            LocalizedStringResource("games.lyrics.fetch_failed_note", defaultValue: "通信状態を確認して、もう一度お試しください。", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 2 択に絞る — ヒントの名前
        static var lyricsHintFifty: LocalizedStringResource {
            LocalizedStringResource("games.lyrics.hint_fifty", defaultValue: "2 択に絞る", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 2 択に — 2択のヒントを開いた後の表示
        static var lyricsHintFiftyOpen: LocalizedStringResource {
            LocalizedStringResource("games.lyrics.hint_fifty_open", defaultValue: "2 択に", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 次の行 — ヒントの名前
        static var lyricsHintNext: LocalizedStringResource {
            LocalizedStringResource("games.lyrics.hint_next", defaultValue: "次の行", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 前の行 — ヒントの名前
        static var lyricsHintPrevious: LocalizedStringResource {
            LocalizedStringResource("games.lyrics.hint_previous", defaultValue: "前の行", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌唱 — ヒントの名前
        static var lyricsHintSinger: LocalizedStringResource {
            LocalizedStringResource("games.lyrics.hint_singer", defaultValue: "歌唱", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞のワンフレーズから、曲名や続きを 4 択で当てよう — クイズ・ゲーム
        static var lyricsLead: LocalizedStringResource {
            LocalizedStringResource("games.lyrics.lead", defaultValue: "歌詞のワンフレーズから、曲名や続きを 4 択で当てよう", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞のある曲を確認できませんでした。歌詞クイズは通信が必要です。 — クイズ・ゲーム
        static var lyricsLoadFailed: LocalizedStringResource {
            LocalizedStringResource("games.lyrics.load_failed", defaultValue: "歌詞のある曲を確認できませんでした。歌詞クイズは通信が必要です。", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 次の歌詞を読み込み中… — クイズ・ゲーム
        static var lyricsLoadingNext: LocalizedStringResource {
            LocalizedStringResource("games.lyrics.loading_next", defaultValue: "次の歌詞を読み込み中…", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 続きはどれ — 出題形式
        static var lyricsModeNext: LocalizedStringResource {
            LocalizedStringResource("games.lyrics.mode_next", defaultValue: "続きはどれ", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞の続きのフレーズを当てる — クイズ・ゲーム
        static var lyricsModeNextNote: LocalizedStringResource {
            LocalizedStringResource("games.lyrics.mode_next_note", defaultValue: "歌詞の続きのフレーズを当てる", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲名当て — 出題形式
        static var lyricsModeTitle: LocalizedStringResource {
            LocalizedStringResource("games.lyrics.mode_title", defaultValue: "曲名当て", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞の1行から曲名を当てる — クイズ・ゲーム
        static var lyricsModeTitleNote: LocalizedStringResource {
            LocalizedStringResource("games.lyrics.mode_title_note", defaultValue: "歌詞の1行から曲名を当てる", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 4 択を出すには歌詞のある曲が最低 {count} 曲必要です。ブランドの選択を増やしてください。 — クイズ・ゲーム — 引数: count (count)
        static func lyricsNeedMore(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("games.lyrics.need_more", defaultValue: "4 択を出すには歌詞のある曲が最低 \(count) 曲必要です。ブランドの選択を増やしてください。", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 続き: {line} — 判定の下に出す正しい続きの行 — 引数: line (string)
        static func lyricsNextLine(line: String) -> LocalizedStringResource {
            LocalizedStringResource("games.lyrics.next_line", defaultValue: "続き: \(line)", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞 · 続きはどれ — ゲーム中の画面の上に出る名前
        static var lyricsNextTitle: LocalizedStringResource {
            LocalizedStringResource("games.lyrics.next_title", defaultValue: "歌詞 · 続きはどれ", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞で出題箇所を見る — クイズ・ゲーム
        static var lyricsOpen: LocalizedStringResource {
            LocalizedStringResource("games.lyrics.open", defaultValue: "歌詞で出題箇所を見る", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲の歌詞を開きます — クイズ・ゲーム
        static var lyricsOpenA11y: LocalizedStringResource {
            LocalizedStringResource("games.lyrics.open.a11y", defaultValue: "曲の歌詞を開きます", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲の歌詞を開いて、出題された行に印を付けます — クイズ・ゲーム
        static var lyricsOpenNote: LocalizedStringResource {
            LocalizedStringResource("games.lyrics.open_note", defaultValue: "曲の歌詞を開いて、出題された行に印を付けます", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞を掲載している曲から出題します — クイズ・ゲーム
        static var lyricsPoolNote: LocalizedStringResource {
            LocalizedStringResource("games.lyrics.pool_note", defaultValue: "歌詞を掲載している曲から出題します", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この歌詞の続きは？ — 問題文
        static var lyricsQuestionNext: LocalizedStringResource {
            LocalizedStringResource("games.lyrics.question_next", defaultValue: "この歌詞の続きは？", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この一節はどの曲？ — 問題文
        static var lyricsQuestionTitle: LocalizedStringResource {
            LocalizedStringResource("games.lyrics.question_title", defaultValue: "この一節はどの曲？", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞クイズ — ゲーム名
        static var lyricsTitle: LocalizedStringResource {
            LocalizedStringResource("games.lyrics.title", defaultValue: "歌詞クイズ", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 4択 — 遊び方・選び方の札
        static var modeChoice4: LocalizedStringResource {
            LocalizedStringResource("games.mode.choice4", defaultValue: "4択", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ハード — 選び方の札 (4択 の難しい方)
        static var modeHard: LocalizedStringResource {
            LocalizedStringResource("games.mode.hard", defaultValue: "ハード", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// もう一度 — 同じ設定でもう 1 回遊ぶボタン
        static var resultAgain: LocalizedStringResource {
            LocalizedStringResource("games.result.again", defaultValue: "もう一度", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {correct} / {total} 正解 — 正解した数 / 全体の数 — 引数: correct (string), total (string)
        static func resultCorrect(correct: String, total: String) -> LocalizedStringResource {
            LocalizedStringResource("games.result.correct", defaultValue: "\(correct) / \(total) 正解", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {correct} / {total} 正解 · 最大 {count} 連続 — 正解した数 / 問題数・連続正解の最長 — 引数: correct (string), total (string), count (count)
        static func resultCorrectStreak(correct: String, total: String, count: Int) -> LocalizedStringResource {
            LocalizedStringResource("games.result.correct_streak", defaultValue: "\(correct) / \(total) 正解 · 最大 \(count) 連続", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count} 本点灯 — 正解した数だけペンライトが点く — 引数: count (count)
        static func resultLit(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("games.result.lit", defaultValue: "\(count) 本点灯", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {total}問中{count}問正解 — クイズ・ゲーム — 引数: total (int), count (count)
        static func resultLitA11y(total: Int, count: Int) -> LocalizedStringResource {
            LocalizedStringResource("games.result.lit.a11y", defaultValue: "\(String(total))問中\(count)問正解", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 自己ベスト更新 — 判子
        static var resultNewBest: LocalizedStringResource {
            LocalizedStringResource("games.result.new_best", defaultValue: "自己ベスト更新", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// あなた: {name} — 間違えて選んだもの — 引数: name (string)
        static func resultPicked(name: String) -> LocalizedStringResource {
            LocalizedStringResource("games.result.picked", defaultValue: "あなた: \(name)", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 見直す — 間違えた問題の一覧の見出し
        static var resultReview: LocalizedStringResource {
            LocalizedStringResource("games.result.review", defaultValue: "見直す", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 今回のセトリ — 各問の正誤をペンライトで並べた欄
        static var resultSetlist: LocalizedStringResource {
            LocalizedStringResource("games.result.setlist", defaultValue: "今回のセトリ", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {title} · 全{count}問 — title はゲーム名 — 引数: title (string), count (count)
        static func resultTitle(title: String, count: Int) -> LocalizedStringResource {
            LocalizedStringResource("games.result.title", defaultValue: "\(title) · 全\(count)問", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 一覧へ — ゲーム一覧に戻るボタン
        static var resultToList: LocalizedStringResource {
            LocalizedStringResource("games.result.to_list", defaultValue: "一覧へ", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 後に {count} 曲 — セトリの隠れている分 — 引数: count (count)
        static func setlistAfter(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("games.setlist.after", defaultValue: "後に \(count) 曲", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 前に {count} 曲 — セトリの隠れている分 — 引数: count (count)
        static func setlistBefore(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("games.setlist.before", defaultValue: "前に \(count) 曲", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 空欄 — 答えの入る行の読み上げ
        static var setlistBlankA11y: LocalizedStringResource {
            LocalizedStringResource("games.setlist.blank.a11y", defaultValue: "空欄", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セトリの空欄に入る曲を当てる — ゲーム一覧の説明
        static var setlistBlurb: LocalizedStringResource {
            LocalizedStringResource("games.setlist.blurb", defaultValue: "セトリの空欄に入る曲を当てる", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 出題できる公演がありません — クイズ・ゲーム
        static var setlistEmpty: LocalizedStringResource {
            LocalizedStringResource("games.setlist.empty", defaultValue: "出題できる公演がありません", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 2曲に — 2択のヒントを開いた後の表示
        static var setlistHintFiftyOpen: LocalizedStringResource {
            LocalizedStringResource("games.setlist.hint_fifty_open", defaultValue: "2曲に", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}人 — ヒントを開いた後の表示 — 引数: count (count)
        static func setlistHintPerformersOpen(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("games.setlist.hint_performers_open", defaultValue: "\(count)人", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 前後をもっと見る — ヒントの名前
        static var setlistHintWider: LocalizedStringResource {
            LocalizedStringResource("games.setlist.hint_wider", defaultValue: "前後をもっと見る", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全{count}曲 — ヒントを開いた後の表示 — 引数: count (count)
        static func setlistHintWiderOpen(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("games.setlist.hint_wider_open", defaultValue: "全\(count)曲", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演のセトリの空欄に入る曲を 4 択で当てよう — クイズ・ゲーム
        static var setlistLead: LocalizedStringResource {
            LocalizedStringResource("games.setlist.lead", defaultValue: "公演のセトリの空欄に入る曲を 4 択で当てよう", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// このブランドには出題できる公演がありません。ブランドの選択を増やしてください。 — クイズ・ゲーム
        static var setlistNeedMore: LocalizedStringResource {
            LocalizedStringResource("games.setlist.need_more", defaultValue: "このブランドには出題できる公演がありません。ブランドの選択を増やしてください。", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌唱メンバー — クイズ・ゲーム
        static var setlistPerformers: LocalizedStringResource {
            LocalizedStringResource("games.setlist.performers", defaultValue: "歌唱メンバー", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セトリが 6 曲以上ある公演から出します — クイズ・ゲーム
        static var setlistPoolNote: LocalizedStringResource {
            LocalizedStringResource("games.setlist.pool_note", defaultValue: "セトリが 6 曲以上ある公演から出します", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 空欄に入る曲は？ — 問題文
        static var setlistQuestion: LocalizedStringResource {
            LocalizedStringResource("games.setlist.question", defaultValue: "空欄に入る曲は？", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セトリ当て — ゲーム名
        static var setlistTitle: LocalizedStringResource {
            LocalizedStringResource("games.setlist.title", defaultValue: "セトリ当て", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 選び方 — 答えの選び方を選ぶ札の見出し
        static var setupAnswerStyle: LocalizedStringResource {
            LocalizedStringResource("games.setup.answer_style", defaultValue: "選び方", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 出題ブランド — 見出し
        static var setupBrands: LocalizedStringResource {
            LocalizedStringResource("games.setup.brands", defaultValue: "出題ブランド", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 複数選択可 · 空=全ブランド対象 — クイズ・ゲーム
        static var setupBrandsFooter: LocalizedStringResource {
            LocalizedStringResource("games.setup.brands_footer", defaultValue: "複数選択可 · 空=全ブランド対象", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 未選択なら全ブランドから出題 — クイズ・ゲーム
        static var setupBrandsNote: LocalizedStringResource {
            LocalizedStringResource("games.setup.brands_note", defaultValue: "未選択なら全ブランドから出題", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全てに戻す — ブランドの選択を消すボタン
        static var setupBrandsReset: LocalizedStringResource {
            LocalizedStringResource("games.setup.brands_reset", defaultValue: "全てに戻す", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 候補を計算中… — クイズ・ゲーム
        static var setupCounting: LocalizedStringResource {
            LocalizedStringResource("games.setup.counting", defaultValue: "候補を計算中…", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 出題形式 — 見出し
        static var setupFormat: LocalizedStringResource {
            LocalizedStringResource("games.setup.format", defaultValue: "出題形式", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 遊び方 — 遊び方を選ぶ札の見出し
        static var setupHowToPlay: LocalizedStringResource {
            LocalizedStringResource("games.setup.how_to_play", defaultValue: "遊び方", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 難易度 — クイズ・ゲーム
        static var setupLevel: LocalizedStringResource {
            LocalizedStringResource("games.setup.level", defaultValue: "難易度", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 出題候補 — 出題できる件数の見出し
        static var setupPool: LocalizedStringResource {
            LocalizedStringResource("games.setup.pool", defaultValue: "出題候補", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 問題数 — クイズ・ゲーム
        static var setupQuestionCount: LocalizedStringResource {
            LocalizedStringResource("games.setup.question_count", defaultValue: "問題数", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}問 — 問題数の札 — 引数: count (count)
        static func setupQuestions(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("games.setup.questions", defaultValue: "\(count)問", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// スタート — ゲームを始めるボタン
        static var setupStart: LocalizedStringResource {
            LocalizedStringResource("games.setup.start", defaultValue: "スタート", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// はじめる（全{count}問） — 始めるボタン — 引数: count (count)
        static func setupStartCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("games.setup.start_count", defaultValue: "はじめる（全\(count)問）", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドルライブDB — シェア画像の下のアプリ名
        static var shareAppName: LocalizedStringResource {
            LocalizedStringResource("games.share.app_name", defaultValue: "アイドルライブDB", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// App Store で配信中 — シェア画像の下の宣伝
        static var shareAppStore: LocalizedStringResource {
            LocalizedStringResource("games.share.app_store", defaultValue: "App Store で配信中", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 結果を画像でシェア — シェアのボタンの読み上げ
        static var shareImageA11y: LocalizedStringResource {
            LocalizedStringResource("games.share.image.a11y", defaultValue: "結果を画像でシェア", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// もっと遊ぶなら本家アプリ — シェア画像の下の宣伝。本家アプリは姉妹アプリのこと
        static var shareIntroApp: LocalizedStringResource {
            LocalizedStringResource("games.share.intro_app", defaultValue: "もっと遊ぶなら本家アプリ", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// App Storeで「イントロクイズ」 — 姉妹アプリのストアでの名前 (検索語) なので訳さない
        static var shareIntroAppSearch: LocalizedStringResource {
            LocalizedStringResource("games.share.intro_app_search", defaultValue: "App Storeで「イントロクイズ」", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 今回のセトリ {count} 本点灯 — シェア画像。正解した数だけペンライトが点く — 引数: count (count)
        static func shareLit(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("games.share.lit", defaultValue: "今回のセトリ \(count) 本点灯", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ほか {count} 問 — シェア画像に載せきれない問題の数 — 引数: count (count)
        static func shareMore(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("games.share.more", defaultValue: "ほか \(count) 問", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲名から歌っているアイドルを — ゲーム一覧の説明
        static var soloBlurb: LocalizedStringResource {
            LocalizedStringResource("games.solo.blurb", defaultValue: "曲名から歌っているアイドルを", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 出題できるソロ曲が不足しています — クイズ・ゲーム
        static var soloEmpty: LocalizedStringResource {
            LocalizedStringResource("games.solo.empty", defaultValue: "出題できるソロ曲が不足しています", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ジャケット — ヒントの名前
        static var soloHintArtwork: LocalizedStringResource {
            LocalizedStringResource("games.solo.hint_artwork", defaultValue: "ジャケット", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ブランド — ヒントの名前
        static var soloHintBrand: LocalizedStringResource {
            LocalizedStringResource("games.solo.hint_brand", defaultValue: "ブランド", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 収録CD — ヒントの名前
        static var soloHintCd: LocalizedStringResource {
            LocalizedStringResource("games.solo.hint_cd", defaultValue: "収録CD", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// イメージカラー — ヒントの名前
        static var soloHintColor: LocalizedStringResource {
            LocalizedStringResource("games.solo.hint_color", defaultValue: "イメージカラー", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 試聴 — ヒントの名前
        static var soloHintPreview: LocalizedStringResource {
            LocalizedStringResource("games.solo.hint_preview", defaultValue: "試聴", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ソロ曲を聴いてその歌手を 4 択で当てよう — クイズ・ゲーム
        static var soloLead: LocalizedStringResource {
            LocalizedStringResource("games.solo.lead", defaultValue: "ソロ曲を聴いてその歌手を 4 択で当てよう", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 4 択を出すには原唱歌手が最低 4 名必要です。ブランドの選択を増やしてください。 — クイズ・ゲーム
        static var soloNeedMore: LocalizedStringResource {
            LocalizedStringResource("games.solo.need_more", defaultValue: "4 択を出すには原唱歌手が最低 4 名必要です。ブランドの選択を増やしてください。", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 4択の選択肢は歌手数が基準です — クイズ・ゲーム
        static var soloPoolNote: LocalizedStringResource {
            LocalizedStringResource("games.solo.pool_note", defaultValue: "4択の選択肢は歌手数が基準です", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この曲を歌っているのは？ — 問題文
        static var soloQuestion: LocalizedStringResource {
            LocalizedStringResource("games.solo.question", defaultValue: "この曲を歌っているのは？", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ソロ曲クイズ — ゲーム名
        static var soloTitle: LocalizedStringResource {
            LocalizedStringResource("games.solo.title", defaultValue: "ソロ曲クイズ", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 自己ベスト — 判子
        static var songBest: LocalizedStringResource {
            LocalizedStringResource("games.song.best", defaultValue: "自己ベスト", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲名で答えて、合っている項目から当てる — ゲーム一覧の説明
        static var songBlurb: LocalizedStringResource {
            LocalizedStringResource("games.song.blurb", defaultValue: "曲名で答えて、合っている項目から当てる", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 回答の盤面 — 答えた曲の並びの見出し
        static var songBoard: LocalizedStringResource {
            LocalizedStringResource("games.song.board", defaultValue: "回答の盤面", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 正解に選ぶ曲のブランド · 答えるときは全曲から選べます — クイズ・ゲーム
        static var songBrandsFooter: LocalizedStringResource {
            LocalizedStringResource("games.song.brands_footer", defaultValue: "正解に選ぶ曲のブランド · 答えるときは全曲から選べます", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 着想元 — 元にしたクイズを紹介する欄の見出し
        static var songCredit: LocalizedStringResource {
            LocalizedStringResource("games.song.credit", defaultValue: "着想元", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name} さんのクイズを参考に作りました — name は元のクイズの作者の名前 — 引数: name (string)
        static func songCreditNote(name: String) -> LocalizedStringResource {
            LocalizedStringResource("games.song.credit_note", defaultValue: "\(name) さんのクイズを参考に作りました", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 着想元: {title} — title は元にしたクイズの名前 — 引数: title (string)
        static func songCreditTitle(title: String) -> LocalizedStringResource {
            LocalizedStringResource("games.song.credit_title", defaultValue: "着想元: \(title)", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 獲得 — もらった点の見出し
        static var songEarned: LocalizedStringResource {
            LocalizedStringResource("games.song.earned", defaultValue: "獲得", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 出題できる曲がありません — クイズ・ゲーム
        static var songEmpty: LocalizedStringResource {
            LocalizedStringResource("games.song.empty", defaultValue: "出題できる曲がありません", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲名を入力 (ひらがなでも) — 入力欄の薄い文字
        static var songField: LocalizedStringResource {
            LocalizedStringResource("games.song.field", defaultValue: "曲名を入力 (ひらがなでも)", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 降参する — クイズ・ゲーム
        static var songGiveUpA11y: LocalizedStringResource {
            LocalizedStringResource("games.song.give_up.a11y", defaultValue: "降参する", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 長押しで降参 — クイズ・ゲーム
        static var songGiveUpHold: LocalizedStringResource {
            LocalizedStringResource("games.song.give_up_hold", defaultValue: "長押しで降参", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 回答 — 答えた曲数の見出し
        static var songGuesses: LocalizedStringResource {
            LocalizedStringResource("games.song.guesses", defaultValue: "回答", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲名で答えると、正解と合っている項目が点灯します。ブランド・歌唱・初出年・作曲・作詞から当てよう — クイズ・ゲーム
        static var songLead: LocalizedStringResource {
            LocalizedStringResource("games.song.lead", defaultValue: "曲名で答えると、正解と合っている項目が点灯します。ブランド・歌唱・初出年・作曲・作詞から当てよう", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 10回まで — 遊び方
        static var songModeStandard: LocalizedStringResource {
            LocalizedStringResource("games.song.mode_standard", defaultValue: "10回まで", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 10回のうちに当てる — クイズ・ゲーム
        static var songModeStandardNote: LocalizedStringResource {
            LocalizedStringResource("games.song.mode_standard_note", defaultValue: "10回のうちに当てる", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 30秒 — 遊び方
        static var songModeTimed: LocalizedStringResource {
            LocalizedStringResource("games.song.mode_timed", defaultValue: "30秒", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 1回30秒。切れたら適当な曲で答える — クイズ・ゲーム
        static var songModeTimedNote: LocalizedStringResource {
            LocalizedStringResource("games.song.mode_timed_note", defaultValue: "1回30秒。切れたら適当な曲で答える", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 回数なし — 遊び方
        static var songModeUnlimited: LocalizedStringResource {
            LocalizedStringResource("games.song.mode_unlimited", defaultValue: "回数なし", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 当たるまで何回でも — クイズ・ゲーム
        static var songModeUnlimitedNote: LocalizedStringResource {
            LocalizedStringResource("games.song.mode_unlimited_note", defaultValue: "当たるまで何回でも", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// このブランドには出題できる曲がありません。ブランドの選択を増やしてください。 — クイズ・ゲーム
        static var songNeedMore: LocalizedStringResource {
            LocalizedStringResource("games.song.need_more", defaultValue: "このブランドには出題できる曲がありません。ブランドの選択を増やしてください。", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 新しい問題 — クイズ・ゲーム
        static var songNewGame: LocalizedStringResource {
            LocalizedStringResource("games.song.new_game", defaultValue: "新しい問題", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲の詳細を見る — クイズ・ゲーム
        static var songOpenDetail: LocalizedStringResource {
            LocalizedStringResource("games.song.open_detail", defaultValue: "曲の詳細を見る", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// カバー・リミックスは出しません — クイズ・ゲーム
        static var songPoolNote: LocalizedStringResource {
            LocalizedStringResource("games.song.pool_note", defaultValue: "カバー・リミックスは出しません", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 正解は… — クイズ・ゲーム
        static var songReveal: LocalizedStringResource {
            LocalizedStringResource("games.song.reveal", defaultValue: "正解は…", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count} 曲目で正解 — 何曲答えて当たったか — 引数: count (count)
        static func songSolvedAt(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("games.song.solved_at", defaultValue: "\(count) 曲目で正解", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲当て — ゲーム名
        static var songTitle: LocalizedStringResource {
            LocalizedStringResource("games.song.title", defaultValue: "曲当て", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全 {total} 問中 {count} 問 回答済み — クイズ・ゲーム — 引数: total (int), count (count)
        static func stageAnswered(total: Int, count: Int) -> LocalizedStringResource {
            LocalizedStringResource("games.stage.answered", defaultValue: "全 \(String(total)) 問中 \(count) 問 回答済み", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 次の問題へ — 次へ進むボタン
        static var stageNext: LocalizedStringResource {
            LocalizedStringResource("games.stage.next", defaultValue: "次の問題へ", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {title} 第{number}問 全{count}問 — title はゲーム名。number は何問目か — 引数: title (string), number (int), count (count)
        static func stagePositionA11y(title: String, number: Int, count: Int) -> LocalizedStringResource {
            LocalizedStringResource("games.stage.position.a11y", defaultValue: "\(title) 第\(String(number))問 全\(count)問", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// クイズを終了 — × ボタンの読み上げ
        static var stageQuitA11y: LocalizedStringResource {
            LocalizedStringResource("games.stage.quit.a11y", defaultValue: "クイズを終了", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// スコア — 見出し
        static var stageScore: LocalizedStringResource {
            LocalizedStringResource("games.stage.score", defaultValue: "スコア", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// スコア {count} — 右上の点の読み上げ — 引数: count (count)
        static func stageScoreA11y(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("games.stage.score.a11y", defaultValue: "スコア \(count)", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 結果を見る — 最後の問題のあとのボタン
        static var stageSeeResult: LocalizedStringResource {
            LocalizedStringResource("games.stage.see_result", defaultValue: "結果を見る", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count} 連続正解中 — クイズ・ゲーム — 引数: count (count)
        static func stageStreak(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("games.stage.streak", defaultValue: "\(count) 連続正解中", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 連続正解 {count} でストップ — クイズ・ゲーム — 引数: count (count)
        static func stageStreakBroken(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("games.stage.streak_broken", defaultValue: "連続正解 \(count) でストップ", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 連続正解 — 見出し
        static var stageStreakLabel: LocalizedStringResource {
            LocalizedStringResource("games.stage.streak_label", defaultValue: "連続正解", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名 — 数の横に付く単位
        static var unitNames: LocalizedStringResource {
            LocalizedStringResource("games.unit.names", defaultValue: "名", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 人 — 数の横に付く単位
        static var unitPeople: LocalizedStringResource {
            LocalizedStringResource("games.unit.people", defaultValue: "人", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演 — 数の横に付く単位
        static var unitShows: LocalizedStringResource {
            LocalizedStringResource("games.unit.shows", defaultValue: "公演", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌手 — 数の横に付く単位 (曲数と並んで「37曲 / 12歌手」)
        static var unitSingers: LocalizedStringResource {
            LocalizedStringResource("games.unit.singers", defaultValue: "歌手", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲 — 数の横に付く単位
        static var unitSongs: LocalizedStringResource {
            LocalizedStringResource("games.unit.songs", defaultValue: "曲", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 回 — 数の横に付く単位
        static var unitTimes: LocalizedStringResource {
            LocalizedStringResource("games.unit.times", defaultValue: "回", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 正解は — 下に答えが出る見出し
        static var verdictAnswer: LocalizedStringResource {
            LocalizedStringResource("games.verdict.answer", defaultValue: "正解は", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 正解！ — 答えた直後の大きな文字
        static var verdictCorrect: LocalizedStringResource {
            LocalizedStringResource("games.verdict.correct", defaultValue: "正解！", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 正解。{name} — name は答え — 引数: name (string)
        static func verdictCorrectA11y(name: String) -> LocalizedStringResource {
            LocalizedStringResource("games.verdict.correct.a11y", defaultValue: "正解。\(name)", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 正解。{name}。{count}点 — name は答え — 引数: name (string), count (count)
        static func verdictCorrectPointsA11y(name: String, count: Int) -> LocalizedStringResource {
            LocalizedStringResource("games.verdict.correct_points.a11y", defaultValue: "正解。\(name)。\(count)点", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この問題は結果画面から見直せます — クイズ・ゲーム
        static var verdictReviewLater: LocalizedStringResource {
            LocalizedStringResource("games.verdict.review_later", defaultValue: "この問題は結果画面から見直せます", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 次に正解すると連続記録がまた始まります — クイズ・ゲーム
        static var verdictStreakRestart: LocalizedStringResource {
            LocalizedStringResource("games.verdict.streak_restart", defaultValue: "次に正解すると連続記録がまた始まります", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 不正解 — 答えた直後の大きな文字
        static var verdictWrong: LocalizedStringResource {
            LocalizedStringResource("games.verdict.wrong", defaultValue: "不正解", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 不正解。正解は{name} — name は答え — 引数: name (string)
        static func verdictWrongA11y(name: String) -> LocalizedStringResource {
            LocalizedStringResource("games.verdict.wrong.a11y", defaultValue: "不正解。正解は\(name)", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// あなたの回答 — クイズ・ゲーム
        static var verdictYourAnswer: LocalizedStringResource {
            LocalizedStringResource("games.verdict.your_answer", defaultValue: "あなたの回答", table: "Games", locale: L10n.locale, bundle: L10n.bundle)
        }
    }
}
