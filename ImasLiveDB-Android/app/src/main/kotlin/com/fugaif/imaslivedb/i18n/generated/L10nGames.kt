// 生成物: i18n/catalog/games.json → python3 tools/i18n/i18n.py generate。手で直さない。
package com.fugaif.imaslivedb.i18n.generated

import com.fugaif.imaslivedb.R
import com.fugaif.imaslivedb.i18n.DisplayText

/** i18n/catalog/games.json の文言。L10n.Games から引く (iOS の L10n.Games と同じ名前)。 */
object L10nGames {
    /** 全員正解！ — クイズ・ゲーム */
    val colorAllCorrect: DisplayText get() = DisplayText.Res(R.string.games_color_all_correct)
    /** 答え合わせ — 見出し */
    val colorAnswers: DisplayText get() = DisplayText.Res(R.string.games_color_answers)
    /** 丸の中が選んだ色、名前の下が本人の色 — クイズ・ゲーム */
    val colorAnswersNote: DisplayText get() = DisplayText.Res(R.string.games_color_answers_note)
    /** 名前からイメージカラーを — ゲーム一覧の説明 */
    val colorBlurb: DisplayText get() = DisplayText.Res(R.string.games_color_blurb)
    /** 名前を見て、その子のイメージカラーを 4 色から選ぶ — クイズ・ゲーム */
    val colorChoiceNote: DisplayText get() = DisplayText.Res(R.string.games_color_choice_note)
    /** 色の系統 — ヒントの名前 */
    val colorHintFamily: DisplayText get() = DisplayText.Res(R.string.games_color_hint_family)
    /** 2色に — 2択のヒントを開いた後の表示 */
    val colorHintFiftyOpen: DisplayText get() = DisplayText.Res(R.string.games_color_hint_fifty_open)
    /** 判定する — 答え合わせをするボタン */
    val colorJudge: DisplayText get() = DisplayText.Res(R.string.games_color_judge)
    /** 出題ブランドを選んで、似た色のメンバーの色を当てよう。 — クイズ・ゲーム */
    val colorLead: DisplayText get() = DisplayText.Res(R.string.games_color_lead)
    /** 全員当てると点灯 · {level} — ペンライトの帯の下の一言。level は難易度 — 引数: level (string) */
    fun colorLightAll(level: String): DisplayText = DisplayText.Res(R.string.games_color_light_all, listOf(level))
    /** 色を選んでから、名前をタップで割り当て — 色を割り当てる問題の下の一言 */
    val colorMatchHintAndroid: DisplayText get() = DisplayText.Res(R.string.games_color_match_hint_android)
    /** カラーマッチ — ゲーム名 */
    val colorMatchName: DisplayText get() = DisplayText.Res(R.string.games_color_match_name)
    /** 何人かの名前に、色をタップで割り当てる — 「並べる」の遊び方の説明 */
    val colorMatchNoteAndroid: DisplayText get() = DisplayText.Res(R.string.games_color_match_note_android)
    /** だれのイメージカラー？ — 問題文 */
    val colorMatchQuestion: DisplayText get() = DisplayText.Res(R.string.games_color_match_question)
    /** 並べる — 何人かの名前に色を割り当てる遊び方 */
    val colorModeMatch: DisplayText get() = DisplayText.Res(R.string.games_color_mode_match)
    /** あと {count} 人 — まだ色を割り当てていない人数 (押せないボタンの文字) — 引数: count (count) */
    fun colorPeopleLeft(count: Int): DisplayText = DisplayText.Plural(R.plurals.games_color_people_left, count, listOf(count))
    /** この子のイメージカラーはどれ？ — 問題文 */
    val colorQuestion: DisplayText get() = DisplayText.Res(R.string.games_color_question)
    /** メンバーカラー — ゲーム中の画面の上に出る短い名前 */
    val colorShortTitle: DisplayText get() = DisplayText.Res(R.string.games_color_short_title)
    /** メンバーカラー合わせ — ゲーム名 */
    val colorTitle: DisplayText get() = DisplayText.Res(R.string.games_color_title)
    /** 今日のアイドル — 画面の題 */
    val dailyIdol: DisplayText get() = DisplayText.Res(R.string.games_daily_idol)
    /** 各ブランドから今日のアイドルをピックしました。性格でも髪型でも口ぐせでも、思いついたタグを付けて投票しよう（複数OK・同じタグは人数が貯まります）。 — クイズ・ゲーム */
    val dailyIdolLead: DisplayText get() = DisplayText.Res(R.string.games_daily_idol_lead)
    /** 今日の1曲 — 画面の題 */
    val dailySong: DisplayText get() = DisplayText.Res(R.string.games_daily_song)
    /** 各ブランドから今日の1曲をピックしました。ジャケットをタップで試聴、気になる曲にタグを付けて投票しよう（複数OK・同じタグは人数が貯まります）。 — クイズ・ゲーム */
    val dailySongLead: DisplayText get() = DisplayText.Res(R.string.games_daily_song_lead)
    /** タグ — タグを付けるボタン */
    val dailyTag: DisplayText get() = DisplayText.Res(R.string.games_daily_tag)
    /** 投票済 — タグの投票を済ませた印 */
    val dailyVoted: DisplayText get() = DisplayText.Res(R.string.games_daily_voted)
    /** 未開封 — まだ開いていないヒントの読み上げ */
    val hintClosedA11y: DisplayText get() = DisplayText.Res(R.string.games_hint_closed_a11y)
    /** 2択にする — ヒントの名前。選択肢を 2 つに減らす */
    val hintFifty: DisplayText get() = DisplayText.Res(R.string.games_hint_fifty)
    /** 無料 — 点が下がらないヒント */
    val hintFree: DisplayText get() = DisplayText.Res(R.string.games_hint_free)
    /** ヒント — 開くほど点が下がる — 見出し */
    val hintHeading: DisplayText get() = DisplayText.Res(R.string.games_hint_heading)
    /** {name}のヒント (前のヒントを開くと開けます) — name はヒントの名前 — 引数: name (string) */
    fun hintLockedA11y(name: String): DisplayText = DisplayText.Res(R.string.games_hint_locked_a11y, listOf(name))
    /** 正解でもらえる点 — 見出し */
    val hintMeter: DisplayText get() = DisplayText.Res(R.string.games_hint_meter)
    /** 正解でもらえる点 {count}点。{note} — note は「ヒントを開くと減ります」など — 引数: count (count), note (string) */
    fun hintMeterA11y(count: Int, note: String): DisplayText = DisplayText.Plural(R.plurals.games_hint_meter_a11y, count, listOf(count, note))
    /** ヒントを開くと減ります — もらえる点の横の一言 */
    val hintMeterNote: DisplayText get() = DisplayText.Res(R.string.games_hint_meter_note)
    /** ヒント {count} 枚で −{points} — もらえる点の横の一言 — 引数: count (count), points (int) */
    fun hintMeterUsed(count: Int, points: Int): DisplayText = DisplayText.Plural(R.plurals.games_hint_meter_used, count, listOf(count, points))
    /** 開く — ヒントを開くボタン */
    val hintOpen: DisplayText get() = DisplayText.Res(R.string.games_hint_open)
    /** {name}のヒントを開く。{count}点下がります — name はヒントの名前 — 引数: name (string), count (count) */
    fun hintOpenCostA11y(name: String, count: Int): DisplayText = DisplayText.Plural(R.plurals.games_hint_open_cost_a11y, count, listOf(name, count))
    /** {name}のヒントを開く。点は下がりません — name はヒントの名前 — 引数: name (string) */
    fun hintOpenFreeA11y(name: String): DisplayText = DisplayText.Res(R.string.games_hint_open_free_a11y, listOf(name))
    /** 再生中 — 開いた試聴ヒントの状態 */
    val hintPlaying: DisplayText get() = DisplayText.Res(R.string.games_hint_playing)
    /** 表示中 — 開いたヒントの状態 */
    val hintShown: DisplayText get() = DisplayText.Res(R.string.games_hint_shown)
    /** 正解で{count}点 — クイズ・ゲーム — 引数: count (count) */
    fun hintWorthA11y(count: Int): DisplayText = DisplayText.Plural(R.plurals.games_hint_worth_a11y, count, listOf(count))
    /** 最高グレード — S〜D の成績 */
    val hubBestGrade: DisplayText get() = DisplayText.Res(R.string.games_hub_best_grade)
    /** 最高 {percent}% — 自己ベストの正答率 — 引数: percent (int) */
    fun hubBestPercent(percent: Int): DisplayText = DisplayText.Res(R.string.games_hub_best_percent, listOf(percent))
    /** 最高 {points} pt — 自己ベストの点 — 引数: points (int) */
    fun hubBestPoints(points: Int): DisplayText = DisplayText.Res(R.string.games_hub_best_points, listOf(points))
    /** 称号ガチャ — 機能名 */
    val hubGacha: DisplayText get() = DisplayText.Res(R.string.games_hub_gacha)
    /** Pポイントで引いて、曲・アイドル・ユニット・公演の称号を集める — クイズ・ゲーム */
    val hubGachaNote: DisplayText get() = DisplayText.Res(R.string.games_hub_gacha_note)
    /** ゲーム — 一覧の見出し */
    val hubGames: DisplayText get() = DisplayText.Res(R.string.games_hub_games)
    /** 前回の1位: {name} — name は曲名かアイドル名 — 引数: name (string) */
    fun hubLastTop(name: String): DisplayText = DisplayText.Res(R.string.games_hub_last_top, listOf(name))
    /** 未プレイ — まだ遊んでいないゲームの状態 */
    val hubNotPlayed: DisplayText get() = DisplayText.Res(R.string.games_hub_not_played)
    /** プレイ中 — 途中でやめたゲームの状態 */
    val hubPlaying: DisplayText get() = DisplayText.Res(R.string.games_hub_playing)
    /** プレイ — 遊んだ回数の見出し。右に「12 回」と続く */
    val hubPlays: DisplayText get() = DisplayText.Res(R.string.games_hub_plays)
    /** 再開 — 途中のゲームに戻るボタン */
    val hubResume: DisplayText get() = DisplayText.Res(R.string.games_hub_resume)
    /** {title} を再開 — title はゲーム名 — 引数: title (string) */
    fun hubResumeA11y(title: String): DisplayText = DisplayText.Res(R.string.games_hub_resume_a11y, listOf(title))
    /** つづきから — 途中でやめたゲームの見出し */
    val hubResumeLabel: DisplayText get() = DisplayText.Res(R.string.games_hub_resume_label)
    /** 保存 {count}件 — 保存したティアー表の数 — 引数: count (count) */
    fun hubSavedBoardsAndroid(count: Int): DisplayText = DisplayText.Plural(R.plurals.games_hub_saved_boards_android, count, listOf(count))
    /** 2人ずつ選んで好きなアイドルの順位を決める — クイズ・ゲーム */
    val hubSortIdolsNote: DisplayText get() = DisplayText.Res(R.string.games_hub_sort_idols_note)
    /** 2曲ずつ選んで好きな曲の順位を決める — クイズ・ゲーム */
    val hubSortSongsNote: DisplayText get() = DisplayText.Res(R.string.games_hub_sort_songs_note)
    /** ソートメーカー・ティアー表 — 一覧の見出し */
    val hubSortTier: DisplayText get() = DisplayText.Res(R.string.games_hub_sort_tier)
    /** 連続プレイ — 見出し */
    val hubStreak: DisplayText get() = DisplayText.Res(R.string.games_hub_streak)
    /** {count} 日つづけて遊んでいます — クイズ・ゲーム — 引数: count (count) */
    fun hubStreakDays(count: Int): DisplayText = DisplayText.Plural(R.plurals.games_hub_streak_days, count, listOf(count))
    /** 今日の 1 ゲームで連続記録が始まります — クイズ・ゲーム */
    val hubStreakStart: DisplayText get() = DisplayText.Res(R.string.games_hub_streak_start)
    /** 段に振り分けて1枚の画像に — クイズ・ゲーム */
    val hubTierNote: DisplayText get() = DisplayText.Res(R.string.games_hub_tier_note)
    /** クイズ・ゲーム — 画面の題 */
    val hubTitle: DisplayText get() = DisplayText.Res(R.string.games_hub_title)
    /** 累計ポイント — クイズ・ゲーム */
    val hubTotalPoints: DisplayText get() = DisplayText.Res(R.string.games_hub_total_points)
    /** 累計ポイント {count} — 累計ポイントの読み上げ — 引数: count (count) */
    fun hubTotalPointsA11y(count: Int): DisplayText = DisplayText.Plural(R.plurals.games_hub_total_points_a11y, count, listOf(count))
    /** プロフィールから当てる — ゲーム一覧の説明 */
    val idolBlurb: DisplayText get() = DisplayText.Res(R.string.games_idol_blurb)
    /** 4人の中から当てる — クイズ・ゲーム */
    val idolChoiceNote: DisplayText get() = DisplayText.Res(R.string.games_idol_choice_note)
    /** 出題できる候補が不足しています — クイズ・ゲーム */
    val idolEmpty: DisplayText get() = DisplayText.Res(R.string.games_idol_empty)
    /** 出題候補の全員から選ぶ — クイズ・ゲーム */
    val idolHardNote: DisplayText get() = DisplayText.Res(R.string.games_idol_hard_note)
    /** プロフィールのヒントを手がかりに誰かを当てよう — クイズ・ゲーム */
    val idolLead: DisplayText get() = DisplayText.Res(R.string.games_idol_lead)
    /** 4 択を出すにはアイドルが最低 4 名必要です。ブランドの選択を増やしてください。 — クイズ・ゲーム */
    val idolNeedMore: DisplayText get() = DisplayText.Res(R.string.games_idol_need_more)
    /** アイドルを選ぶ — 選択画面を開くボタン */
    val idolPick: DisplayText get() = DisplayText.Res(R.string.games_idol_pick)
    /** このアイドルはだれ？ — 問題文 */
    val idolQuestion: DisplayText get() = DisplayText.Res(R.string.games_idol_question)
    /** アイドル名で探す — 選択画面の検索欄の薄い文字 */
    val idolSearch: DisplayText get() = DisplayText.Res(R.string.games_idol_search)
    /** アイドル当て — ゲーム名 (短い形) */
    val idolShortTitle: DisplayText get() = DisplayText.Res(R.string.games_idol_short_title)
    /** アイドル当てクイズ — ゲーム名 */
    val idolTitle: DisplayText get() = DisplayText.Res(R.string.games_idol_title)
    /** イントロを聴いて曲を当てる — ゲーム一覧の説明 */
    val introBlurb: DisplayText get() = DisplayText.Res(R.string.games_intro_blurb)
    /** イントロドン — ゲーム名 */
    val introTitle: DisplayText get() = DisplayText.Res(R.string.games_intro_title)
    /** やさしい — 難易度 */
    val levelEasy: DisplayText get() = DisplayText.Res(R.string.games_level_easy)
    /** むずい — 難易度 */
    val levelHard: DisplayText get() = DisplayText.Res(R.string.games_level_hard)
    /** ふつう — 難易度 */
    val levelNormal: DisplayText get() = DisplayText.Res(R.string.games_level_normal)
    /** 曲名当て／続きの行当て — ゲーム一覧の説明 */
    val lyricsBlurb: DisplayText get() = DisplayText.Res(R.string.games_lyrics_blurb)
    /** 歌詞のある曲を確認中… — クイズ・ゲーム */
    val lyricsCounting: DisplayText get() = DisplayText.Res(R.string.games_lyrics_counting)
    /** 出題できる歌詞が不足しています — クイズ・ゲーム */
    val lyricsEmpty: DisplayText get() = DisplayText.Res(R.string.games_lyrics_empty)
    /** 歌詞を読み込めませんでした — クイズ・ゲーム */
    val lyricsFetchFailed: DisplayText get() = DisplayText.Res(R.string.games_lyrics_fetch_failed)
    /** 通信状態を確認して、もう一度お試しください。 — クイズ・ゲーム */
    val lyricsFetchFailedNote: DisplayText get() = DisplayText.Res(R.string.games_lyrics_fetch_failed_note)
    /** 2 択に絞る — ヒントの名前 */
    val lyricsHintFifty: DisplayText get() = DisplayText.Res(R.string.games_lyrics_hint_fifty)
    /** 2 択に — 2択のヒントを開いた後の表示 */
    val lyricsHintFiftyOpen: DisplayText get() = DisplayText.Res(R.string.games_lyrics_hint_fifty_open)
    /** 次の行 — ヒントの名前 */
    val lyricsHintNext: DisplayText get() = DisplayText.Res(R.string.games_lyrics_hint_next)
    /** 前の行 — ヒントの名前 */
    val lyricsHintPrevious: DisplayText get() = DisplayText.Res(R.string.games_lyrics_hint_previous)
    /** 歌唱 — ヒントの名前 */
    val lyricsHintSinger: DisplayText get() = DisplayText.Res(R.string.games_lyrics_hint_singer)
    /** 歌詞のワンフレーズから、曲名や続きを 4 択で当てよう — クイズ・ゲーム */
    val lyricsLead: DisplayText get() = DisplayText.Res(R.string.games_lyrics_lead)
    /** 歌詞のある曲を確認できませんでした。歌詞クイズは通信が必要です。 — クイズ・ゲーム */
    val lyricsLoadFailed: DisplayText get() = DisplayText.Res(R.string.games_lyrics_load_failed)
    /** 次の歌詞を読み込み中… — クイズ・ゲーム */
    val lyricsLoadingNext: DisplayText get() = DisplayText.Res(R.string.games_lyrics_loading_next)
    /** 続きはどれ — 出題形式 */
    val lyricsModeNext: DisplayText get() = DisplayText.Res(R.string.games_lyrics_mode_next)
    /** 歌詞の続きのフレーズを当てる — クイズ・ゲーム */
    val lyricsModeNextNote: DisplayText get() = DisplayText.Res(R.string.games_lyrics_mode_next_note)
    /** 曲名当て — 出題形式 */
    val lyricsModeTitle: DisplayText get() = DisplayText.Res(R.string.games_lyrics_mode_title)
    /** 歌詞の1行から曲名を当てる — クイズ・ゲーム */
    val lyricsModeTitleNote: DisplayText get() = DisplayText.Res(R.string.games_lyrics_mode_title_note)
    /** 4 択を出すには歌詞のある曲が最低 {count} 曲必要です。ブランドの選択を増やしてください。 — クイズ・ゲーム — 引数: count (count) */
    fun lyricsNeedMore(count: Int): DisplayText = DisplayText.Plural(R.plurals.games_lyrics_need_more, count, listOf(count))
    /** 続き: {line} — 判定の下に出す正しい続きの行 — 引数: line (string) */
    fun lyricsNextLine(line: String): DisplayText = DisplayText.Res(R.string.games_lyrics_next_line, listOf(line))
    /** 歌詞 · 続きはどれ — ゲーム中の画面の上に出る名前 */
    val lyricsNextTitle: DisplayText get() = DisplayText.Res(R.string.games_lyrics_next_title)
    /** 歌詞で出題箇所を見る — クイズ・ゲーム */
    val lyricsOpen: DisplayText get() = DisplayText.Res(R.string.games_lyrics_open)
    /** 曲の歌詞を開いて、出題された行に印を付けます — クイズ・ゲーム */
    val lyricsOpenNote: DisplayText get() = DisplayText.Res(R.string.games_lyrics_open_note)
    /** 歌詞を掲載している曲から出題します — クイズ・ゲーム */
    val lyricsPoolNote: DisplayText get() = DisplayText.Res(R.string.games_lyrics_pool_note)
    /** この歌詞の続きは？ — 問題文 */
    val lyricsQuestionNext: DisplayText get() = DisplayText.Res(R.string.games_lyrics_question_next)
    /** この一節はどの曲？ — 問題文 */
    val lyricsQuestionTitle: DisplayText get() = DisplayText.Res(R.string.games_lyrics_question_title)
    /** ログインすると、歌詞クイズで遊べます。 — ログインしていないときの説明 */
    val lyricsSignInNote: DisplayText get() = DisplayText.Res(R.string.games_lyrics_sign_in_note)
    /** 歌詞クイズ — ゲーム名 */
    val lyricsTitle: DisplayText get() = DisplayText.Res(R.string.games_lyrics_title)
    /** 4択 — 遊び方・選び方の札 */
    val modeChoice4: DisplayText get() = DisplayText.Res(R.string.games_mode_choice4)
    /** ハード — 選び方の札 (4択 の難しい方) */
    val modeHard: DisplayText get() = DisplayText.Res(R.string.games_mode_hard)
    /** もう一度 — 同じ設定でもう 1 回遊ぶボタン */
    val resultAgain: DisplayText get() = DisplayText.Res(R.string.games_result_again)
    /** {correct} / {total} 正解 — 正解した数 / 全体の数 — 引数: correct (string), total (string) */
    fun resultCorrect(correct: String, total: String): DisplayText = DisplayText.Res(R.string.games_result_correct, listOf(correct, total))
    /** {correct} / {total} 正解 · 最大 {count} 連続 — 正解した数 / 問題数・連続正解の最長 — 引数: correct (string), total (string), count (count) */
    fun resultCorrectStreak(correct: String, total: String, count: Int): DisplayText = DisplayText.Plural(R.plurals.games_result_correct_streak, count, listOf(correct, total, count))
    /** {count} 本点灯 — 正解した数だけペンライトが点く — 引数: count (count) */
    fun resultLit(count: Int): DisplayText = DisplayText.Plural(R.plurals.games_result_lit, count, listOf(count))
    /** {total}問中{count}問正解 — クイズ・ゲーム — 引数: total (int), count (count) */
    fun resultLitA11y(total: Int, count: Int): DisplayText = DisplayText.Plural(R.plurals.games_result_lit_a11y, count, listOf(total, count))
    /** 自己ベスト更新 — 判子 */
    val resultNewBest: DisplayText get() = DisplayText.Res(R.string.games_result_new_best)
    /** あなた: {name} — 間違えて選んだもの — 引数: name (string) */
    fun resultPicked(name: String): DisplayText = DisplayText.Res(R.string.games_result_picked, listOf(name))
    /** 見直す — 間違えた問題の一覧の見出し */
    val resultReview: DisplayText get() = DisplayText.Res(R.string.games_result_review)
    /** 今回のセトリ — 各問の正誤をペンライトで並べた欄 */
    val resultSetlist: DisplayText get() = DisplayText.Res(R.string.games_result_setlist)
    /** {title} · 全{count}問 — title はゲーム名 — 引数: title (string), count (count) */
    fun resultTitle(title: String, count: Int): DisplayText = DisplayText.Plural(R.plurals.games_result_title, count, listOf(title, count))
    /** 一覧へ — ゲーム一覧に戻るボタン */
    val resultToList: DisplayText get() = DisplayText.Res(R.string.games_result_to_list)
    /** 後に {count} 曲 — セトリの隠れている分 — 引数: count (count) */
    fun setlistAfter(count: Int): DisplayText = DisplayText.Plural(R.plurals.games_setlist_after, count, listOf(count))
    /** 前に {count} 曲 — セトリの隠れている分 — 引数: count (count) */
    fun setlistBefore(count: Int): DisplayText = DisplayText.Plural(R.plurals.games_setlist_before, count, listOf(count))
    /** 空欄 — 答えの入る行の読み上げ */
    val setlistBlankA11y: DisplayText get() = DisplayText.Res(R.string.games_setlist_blank_a11y)
    /** セトリの空欄に入る曲を当てる — ゲーム一覧の説明 */
    val setlistBlurb: DisplayText get() = DisplayText.Res(R.string.games_setlist_blurb)
    /** 出題できる公演がありません — クイズ・ゲーム */
    val setlistEmpty: DisplayText get() = DisplayText.Res(R.string.games_setlist_empty)
    /** 2曲に — 2択のヒントを開いた後の表示 */
    val setlistHintFiftyOpen: DisplayText get() = DisplayText.Res(R.string.games_setlist_hint_fifty_open)
    /** {count}人 — ヒントを開いた後の表示 — 引数: count (count) */
    fun setlistHintPerformersOpen(count: Int): DisplayText = DisplayText.Plural(R.plurals.games_setlist_hint_performers_open, count, listOf(count))
    /** 前後をもっと見る — ヒントの名前 */
    val setlistHintWider: DisplayText get() = DisplayText.Res(R.string.games_setlist_hint_wider)
    /** 全{count}曲 — ヒントを開いた後の表示 — 引数: count (count) */
    fun setlistHintWiderOpen(count: Int): DisplayText = DisplayText.Plural(R.plurals.games_setlist_hint_wider_open, count, listOf(count))
    /** 公演のセトリの空欄に入る曲を 4 択で当てよう — クイズ・ゲーム */
    val setlistLead: DisplayText get() = DisplayText.Res(R.string.games_setlist_lead)
    /** このブランドには出題できる公演がありません。ブランドの選択を増やしてください。 — クイズ・ゲーム */
    val setlistNeedMore: DisplayText get() = DisplayText.Res(R.string.games_setlist_need_more)
    /** 歌唱メンバー — クイズ・ゲーム */
    val setlistPerformers: DisplayText get() = DisplayText.Res(R.string.games_setlist_performers)
    /** セトリが 6 曲以上ある公演から出します — クイズ・ゲーム */
    val setlistPoolNote: DisplayText get() = DisplayText.Res(R.string.games_setlist_pool_note)
    /** 空欄に入る曲は？ — 問題文 */
    val setlistQuestion: DisplayText get() = DisplayText.Res(R.string.games_setlist_question)
    /** セトリ当て — ゲーム名 */
    val setlistTitle: DisplayText get() = DisplayText.Res(R.string.games_setlist_title)
    /** 選び方 — 答えの選び方を選ぶ札の見出し */
    val setupAnswerStyle: DisplayText get() = DisplayText.Res(R.string.games_setup_answer_style)
    /** 出題ブランド — 見出し */
    val setupBrands: DisplayText get() = DisplayText.Res(R.string.games_setup_brands)
    /** 複数選択可 · 空=全ブランド対象 — クイズ・ゲーム */
    val setupBrandsFooter: DisplayText get() = DisplayText.Res(R.string.games_setup_brands_footer)
    /** 未選択なら全ブランドから出題 — クイズ・ゲーム */
    val setupBrandsNote: DisplayText get() = DisplayText.Res(R.string.games_setup_brands_note)
    /** 全てに戻す — ブランドの選択を消すボタン */
    val setupBrandsReset: DisplayText get() = DisplayText.Res(R.string.games_setup_brands_reset)
    /** 候補を計算中… — クイズ・ゲーム */
    val setupCounting: DisplayText get() = DisplayText.Res(R.string.games_setup_counting)
    /** 出題形式 — 見出し */
    val setupFormat: DisplayText get() = DisplayText.Res(R.string.games_setup_format)
    /** 遊び方 — 遊び方を選ぶ札の見出し */
    val setupHowToPlay: DisplayText get() = DisplayText.Res(R.string.games_setup_how_to_play)
    /** 難易度 — クイズ・ゲーム */
    val setupLevel: DisplayText get() = DisplayText.Res(R.string.games_setup_level)
    /** 出題候補 — 出題できる件数の見出し */
    val setupPool: DisplayText get() = DisplayText.Res(R.string.games_setup_pool)
    /** 問題数 — クイズ・ゲーム */
    val setupQuestionCount: DisplayText get() = DisplayText.Res(R.string.games_setup_question_count)
    /** {count}問 — 問題数の札 — 引数: count (count) */
    fun setupQuestions(count: Int): DisplayText = DisplayText.Plural(R.plurals.games_setup_questions, count, listOf(count))
    /** スタート — ゲームを始めるボタン */
    val setupStart: DisplayText get() = DisplayText.Res(R.string.games_setup_start)
    /** はじめる（全{count}問） — 始めるボタン — 引数: count (count) */
    fun setupStartCount(count: Int): DisplayText = DisplayText.Plural(R.plurals.games_setup_start_count, count, listOf(count))
    /** アイドルライブDB — シェア画像の下のアプリ名 */
    val shareAppName: DisplayText get() = DisplayText.Res(R.string.games_share_app_name)
    /** Google Play で配信中 — シェア画像の下の宣伝 */
    val shareGooglePlay: DisplayText get() = DisplayText.Res(R.string.games_share_google_play)
    /** 結果を画像でシェア — シェアのボタンの読み上げ */
    val shareImageA11y: DisplayText get() = DisplayText.Res(R.string.games_share_image_a11y)
    /** 今回のセトリ {count} 本点灯 — シェア画像。正解した数だけペンライトが点く — 引数: count (count) */
    fun shareLit(count: Int): DisplayText = DisplayText.Plural(R.plurals.games_share_lit, count, listOf(count))
    /** ほか {count} 問 — シェア画像に載せきれない問題の数 — 引数: count (count) */
    fun shareMore(count: Int): DisplayText = DisplayText.Plural(R.plurals.games_share_more, count, listOf(count))
    /** 曲名から歌っているアイドルを — ゲーム一覧の説明 */
    val soloBlurb: DisplayText get() = DisplayText.Res(R.string.games_solo_blurb)
    /** 出題できるソロ曲が不足しています — クイズ・ゲーム */
    val soloEmpty: DisplayText get() = DisplayText.Res(R.string.games_solo_empty)
    /** ジャケット — ヒントの名前 */
    val soloHintArtwork: DisplayText get() = DisplayText.Res(R.string.games_solo_hint_artwork)
    /** ブランド — ヒントの名前 */
    val soloHintBrand: DisplayText get() = DisplayText.Res(R.string.games_solo_hint_brand)
    /** 収録CD — ヒントの名前 */
    val soloHintCd: DisplayText get() = DisplayText.Res(R.string.games_solo_hint_cd)
    /** イメージカラー — ヒントの名前 */
    val soloHintColor: DisplayText get() = DisplayText.Res(R.string.games_solo_hint_color)
    /** 試聴 — ヒントの名前 */
    val soloHintPreview: DisplayText get() = DisplayText.Res(R.string.games_solo_hint_preview)
    /** ソロ曲を聴いてその歌手を 4 択で当てよう — クイズ・ゲーム */
    val soloLead: DisplayText get() = DisplayText.Res(R.string.games_solo_lead)
    /** 4 択を出すには原唱歌手が最低 4 名必要です。ブランドの選択を増やしてください。 — クイズ・ゲーム */
    val soloNeedMore: DisplayText get() = DisplayText.Res(R.string.games_solo_need_more)
    /** 4択の選択肢は歌手数が基準です — クイズ・ゲーム */
    val soloPoolNote: DisplayText get() = DisplayText.Res(R.string.games_solo_pool_note)
    /** この曲を歌っているのは？ — 問題文 */
    val soloQuestion: DisplayText get() = DisplayText.Res(R.string.games_solo_question)
    /** ソロ曲クイズ — ゲーム名 */
    val soloTitle: DisplayText get() = DisplayText.Res(R.string.games_solo_title)
    /** 自己ベスト — 判子 */
    val songBest: DisplayText get() = DisplayText.Res(R.string.games_song_best)
    /** 曲名で答えて、合っている項目から当てる — ゲーム一覧の説明 */
    val songBlurb: DisplayText get() = DisplayText.Res(R.string.games_song_blurb)
    /** 回答の盤面 — 答えた曲の並びの見出し */
    val songBoard: DisplayText get() = DisplayText.Res(R.string.games_song_board)
    /** 正解に選ぶ曲のブランド · 答えるときは全曲から選べます — クイズ・ゲーム */
    val songBrandsFooter: DisplayText get() = DisplayText.Res(R.string.games_song_brands_footer)
    /** 着想元 — 元にしたクイズを紹介する欄の見出し */
    val songCredit: DisplayText get() = DisplayText.Res(R.string.games_song_credit)
    /** {name} さんのクイズを参考に作りました — name は元のクイズの作者の名前 — 引数: name (string) */
    fun songCreditNote(name: String): DisplayText = DisplayText.Res(R.string.games_song_credit_note, listOf(name))
    /** 着想元: {title} — title は元にしたクイズの名前 — 引数: title (string) */
    fun songCreditTitle(title: String): DisplayText = DisplayText.Res(R.string.games_song_credit_title, listOf(title))
    /** 獲得 — もらった点の見出し */
    val songEarned: DisplayText get() = DisplayText.Res(R.string.games_song_earned)
    /** 出題できる曲がありません — クイズ・ゲーム */
    val songEmpty: DisplayText get() = DisplayText.Res(R.string.games_song_empty)
    /** 曲名を入力 (ひらがなでも) — 入力欄の薄い文字 */
    val songField: DisplayText get() = DisplayText.Res(R.string.games_song_field)
    /** 降参する — クイズ・ゲーム */
    val songGiveUpA11y: DisplayText get() = DisplayText.Res(R.string.games_song_give_up_a11y)
    /** 長押しで降参 — クイズ・ゲーム */
    val songGiveUpHold: DisplayText get() = DisplayText.Res(R.string.games_song_give_up_hold)
    /** 回答 — 答えた曲数の見出し */
    val songGuesses: DisplayText get() = DisplayText.Res(R.string.games_song_guesses)
    /** 曲名で答えると、正解と合っている項目が点灯します。ブランド・歌唱・初出年・作曲・作詞から当てよう — クイズ・ゲーム */
    val songLead: DisplayText get() = DisplayText.Res(R.string.games_song_lead)
    /** 10回まで — 遊び方 */
    val songModeStandard: DisplayText get() = DisplayText.Res(R.string.games_song_mode_standard)
    /** 10回のうちに当てる — クイズ・ゲーム */
    val songModeStandardNote: DisplayText get() = DisplayText.Res(R.string.games_song_mode_standard_note)
    /** 30秒 — 遊び方 */
    val songModeTimed: DisplayText get() = DisplayText.Res(R.string.games_song_mode_timed)
    /** 1回30秒。切れたら適当な曲で答える — クイズ・ゲーム */
    val songModeTimedNote: DisplayText get() = DisplayText.Res(R.string.games_song_mode_timed_note)
    /** 回数なし — 遊び方 */
    val songModeUnlimited: DisplayText get() = DisplayText.Res(R.string.games_song_mode_unlimited)
    /** 当たるまで何回でも — クイズ・ゲーム */
    val songModeUnlimitedNote: DisplayText get() = DisplayText.Res(R.string.games_song_mode_unlimited_note)
    /** このブランドには出題できる曲がありません。ブランドの選択を増やしてください。 — クイズ・ゲーム */
    val songNeedMore: DisplayText get() = DisplayText.Res(R.string.games_song_need_more)
    /** 新しい問題 — クイズ・ゲーム */
    val songNewGame: DisplayText get() = DisplayText.Res(R.string.games_song_new_game)
    /** 曲の詳細を見る — クイズ・ゲーム */
    val songOpenDetail: DisplayText get() = DisplayText.Res(R.string.games_song_open_detail)
    /** カバー・リミックスは出しません — クイズ・ゲーム */
    val songPoolNote: DisplayText get() = DisplayText.Res(R.string.games_song_pool_note)
    /** 正解は… — クイズ・ゲーム */
    val songReveal: DisplayText get() = DisplayText.Res(R.string.games_song_reveal)
    /** {count} 曲目で正解 — 何曲答えて当たったか — 引数: count (count) */
    fun songSolvedAt(count: Int): DisplayText = DisplayText.Plural(R.plurals.games_song_solved_at, count, listOf(count))
    /** 曲当て — ゲーム名 */
    val songTitle: DisplayText get() = DisplayText.Res(R.string.games_song_title)
    /** 全 {total} 問中 {count} 問 回答済み — クイズ・ゲーム — 引数: total (int), count (count) */
    fun stageAnswered(total: Int, count: Int): DisplayText = DisplayText.Plural(R.plurals.games_stage_answered, count, listOf(total, count))
    /** 次の問題へ — 次へ進むボタン */
    val stageNext: DisplayText get() = DisplayText.Res(R.string.games_stage_next)
    /** {title} 第{number}問 全{count}問 — title はゲーム名。number は何問目か — 引数: title (string), number (int), count (count) */
    fun stagePositionA11y(title: String, number: Int, count: Int): DisplayText = DisplayText.Plural(R.plurals.games_stage_position_a11y, count, listOf(title, number, count))
    /** クイズを終了 — × ボタンの読み上げ */
    val stageQuitA11y: DisplayText get() = DisplayText.Res(R.string.games_stage_quit_a11y)
    /** スコア — 見出し */
    val stageScore: DisplayText get() = DisplayText.Res(R.string.games_stage_score)
    /** スコア {count} — 右上の点の読み上げ — 引数: count (count) */
    fun stageScoreA11y(count: Int): DisplayText = DisplayText.Plural(R.plurals.games_stage_score_a11y, count, listOf(count))
    /** 結果を見る — 最後の問題のあとのボタン */
    val stageSeeResult: DisplayText get() = DisplayText.Res(R.string.games_stage_see_result)
    /** {count} 連続正解中 — クイズ・ゲーム — 引数: count (count) */
    fun stageStreak(count: Int): DisplayText = DisplayText.Plural(R.plurals.games_stage_streak, count, listOf(count))
    /** 連続正解 {count} でストップ — クイズ・ゲーム — 引数: count (count) */
    fun stageStreakBroken(count: Int): DisplayText = DisplayText.Plural(R.plurals.games_stage_streak_broken, count, listOf(count))
    /** 連続正解 — 見出し */
    val stageStreakLabel: DisplayText get() = DisplayText.Res(R.string.games_stage_streak_label)
    /** 名 — 数の横に付く単位 */
    val unitNames: DisplayText get() = DisplayText.Res(R.string.games_unit_names)
    /** 公演 — 数の横に付く単位 */
    val unitShows: DisplayText get() = DisplayText.Res(R.string.games_unit_shows)
    /** 歌手 — 数の横に付く単位 (曲数と並んで「37曲 / 12歌手」) */
    val unitSingers: DisplayText get() = DisplayText.Res(R.string.games_unit_singers)
    /** 曲 — 数の横に付く単位 */
    val unitSongs: DisplayText get() = DisplayText.Res(R.string.games_unit_songs)
    /** 回 — 数の横に付く単位 */
    val unitTimes: DisplayText get() = DisplayText.Res(R.string.games_unit_times)
    /** 正解は — 下に答えが出る見出し */
    val verdictAnswer: DisplayText get() = DisplayText.Res(R.string.games_verdict_answer)
    /** 正解！ — 答えた直後の大きな文字 */
    val verdictCorrect: DisplayText get() = DisplayText.Res(R.string.games_verdict_correct)
    /** 正解。{name} — name は答え — 引数: name (string) */
    fun verdictCorrectA11y(name: String): DisplayText = DisplayText.Res(R.string.games_verdict_correct_a11y, listOf(name))
    /** 正解。{name}。{count}点 — name は答え — 引数: name (string), count (count) */
    fun verdictCorrectPointsA11y(name: String, count: Int): DisplayText = DisplayText.Plural(R.plurals.games_verdict_correct_points_a11y, count, listOf(name, count))
    /** この問題は結果画面から見直せます — クイズ・ゲーム */
    val verdictReviewLater: DisplayText get() = DisplayText.Res(R.string.games_verdict_review_later)
    /** 次に正解すると連続記録がまた始まります — クイズ・ゲーム */
    val verdictStreakRestart: DisplayText get() = DisplayText.Res(R.string.games_verdict_streak_restart)
    /** 不正解 — 答えた直後の大きな文字 */
    val verdictWrong: DisplayText get() = DisplayText.Res(R.string.games_verdict_wrong)
    /** 不正解。正解は{name} — name は答え — 引数: name (string) */
    fun verdictWrongA11y(name: String): DisplayText = DisplayText.Res(R.string.games_verdict_wrong_a11y, listOf(name))
    /** あなたの回答 — クイズ・ゲーム */
    val verdictYourAnswer: DisplayText get() = DisplayText.Res(R.string.games_verdict_your_answer)
}
