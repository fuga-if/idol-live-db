// 生成物: i18n/catalog/introdon.json → python3 tools/i18n/i18n.py generate。手で直さない。
package com.fugaif.imaslivedb.i18n.generated

import com.fugaif.imaslivedb.R
import com.fugaif.imaslivedb.i18n.DisplayText

/** i18n/catalog/introdon.json の文言。L10n.Introdon から引く (iOS の L10n.Introdon と同じ名前)。 */
object L10nIntrodon {
    /** わかったらタップ — イントロドン */
    val gameBuzzHint: DisplayText get() = DisplayText.Res(R.string.introdon_game_buzz_hint)
    /** {label} {seconds}秒 — label は「再生」 — 引数: label (string), seconds (string) */
    fun gameElapsed(label: String, seconds: String): DisplayText = DisplayText.Res(R.string.introdon_game_elapsed, listOf(label, seconds))
    /** 次の曲 — この曲を飛ばすボタン */
    val gameNextSong: DisplayText get() = DisplayText.Res(R.string.introdon_game_next_song)
    /** 曲名を選んでください — イントロドン */
    val gamePickTitle: DisplayText get() = DisplayText.Res(R.string.introdon_game_pick_title)
    /** 再生 — 流した秒数の前に付く言葉 (「再生 3.2秒」) */
    val gamePlaying: DisplayText get() = DisplayText.Res(R.string.introdon_game_playing)
    /** 曲名は？ — イントロドン */
    val gameQuestion: DisplayText get() = DisplayText.Res(R.string.introdon_game_question)
    /** 終了 — 確かめのボタン */
    val gameQuit: DisplayText get() = DisplayText.Res(R.string.introdon_game_quit)
    /** ゲームを終了しますか？ — イントロドン */
    val gameQuitConfirm: DisplayText get() = DisplayText.Res(R.string.introdon_game_quit_confirm)
    /** もう一度 — イントロを頭から流し直すボタン */
    val gameReplay: DisplayText get() = DisplayText.Res(R.string.introdon_game_replay)
    /** 曲のイントロを聴いて\n曲名をいち早く当てよう — ゲーム名の下の説明 (2 行) */
    val homeLeadPreview: DisplayText get() = DisplayText.Res(R.string.introdon_home_lead_preview)
    /** 各曲の30秒プレビューからイントロ部分を再生します。プレビューを持たない曲は出題対象外です。 — お知らせの本文 */
    val homePreviewNote: DisplayText get() = DisplayText.Res(R.string.introdon_home_preview_note)
    /** プレビュー再生で出題します — お知らせの見出し */
    val homePreviewTitle: DisplayText get() = DisplayText.Res(R.string.introdon_home_preview_title)
    /** ゲームをはじめる — イントロドン */
    val homeStart: DisplayText get() = DisplayText.Res(R.string.introdon_home_start)
    /** 問題を生成中... — イントロドン */
    val loading: DisplayText get() = DisplayText.Res(R.string.introdon_loading)
    /** 全曲チャレンジ — モード名 */
    val modeAll: DisplayText get() = DisplayText.Res(R.string.introdon_mode_all)
    /** 全曲出し切るまで・タイムと正答率を競う — イントロドン */
    val modeAllNote: DisplayText get() = DisplayText.Res(R.string.introdon_mode_all_note)
    /** ノーマル — モード名 */
    val modeNormal: DisplayText get() = DisplayText.Res(R.string.introdon_mode_normal)
    /** 決めた問題数で挑戦 — イントロドン */
    val modeNormalNote: DisplayText get() = DisplayText.Res(R.string.introdon_mode_normal_note)
    /** パーティ対戦 — モード名 */
    val modeParty: DisplayText get() = DisplayText.Res(R.string.introdon_mode_party)
    /** 1台2人・分割画面で早押し — イントロドン */
    val modePartyNote: DisplayText get() = DisplayText.Res(R.string.introdon_mode_party_note)
    /** ラッシュ — モード名 */
    val modeRush: DisplayText get() = DisplayText.Res(R.string.introdon_mode_rush)
    /** 制限時間内に何問正解できるか — イントロドン */
    val modeRushNote: DisplayText get() = DisplayText.Res(R.string.introdon_mode_rush_note)
    /** もう一度 — 同じ設定でもう 1 回対戦するボタン */
    val partyAgain: DisplayText get() = DisplayText.Res(R.string.introdon_party_again)
    /** 正解 — 下に正しい曲名が出る見出し */
    val partyAnswer: DisplayText get() = DisplayText.Res(R.string.introdon_party_answer)
    /** {name} 回答中 — name は 1P / 2P — 引数: name (string) */
    fun partyAnswering(name: String): DisplayText = DisplayText.Res(R.string.introdon_party_answering, listOf(name))
    /** タップで早押し！ — イントロドン */
    val partyBuzz: DisplayText get() = DisplayText.Res(R.string.introdon_party_buzz)
    /** 早押し成立！回答してください — イントロドン */
    val partyBuzzed: DisplayText get() = DisplayText.Res(R.string.introdon_party_buzzed)
    /** 正解！ +1 — イントロドン */
    val partyCorrectPoint: DisplayText get() = DisplayText.Res(R.string.introdon_party_correct_point)
    /** 引き分け — イントロドン */
    val partyDraw: DisplayText get() = DisplayText.Res(R.string.introdon_party_draw)
    /** わからない — 降参するボタン */
    val partyGiveUp: DisplayText get() = DisplayText.Res(R.string.introdon_party_give_up)
    /** 退出 — イントロドン */
    val partyLeave: DisplayText get() = DisplayText.Res(R.string.introdon_party_leave)
    /** 次のラウンドへ — イントロドン */
    val partyNextRound: DisplayText get() = DisplayText.Res(R.string.introdon_party_next_round)
    /** 相手が回答中… — イントロドン */
    val partyOpponentAnswering: DisplayText get() = DisplayText.Res(R.string.introdon_party_opponent_answering)
    /** タップで頭から再生します。長押しの間は流し続けます — イントロドン */
    val partyPlayA11y: DisplayText get() = DisplayText.Res(R.string.introdon_party_play_a11y)
    /** 頭から再生 — イントロドン */
    val partyPlayFromStart: DisplayText get() = DisplayText.Res(R.string.introdon_party_play_from_start)
    /** 対戦を終了しますか？ — イントロドン */
    val partyQuitConfirm: DisplayText get() = DisplayText.Res(R.string.introdon_party_quit_confirm)
    /** 結果を見る — イントロドン */
    val partySeeResult: DisplayText get() = DisplayText.Res(R.string.introdon_party_see_result)
    /** {name} の勝ち！ — name は 1P / 2P — 引数: name (string) */
    fun partyWinner(name: String): DisplayText = DisplayText.Res(R.string.introdon_party_winner, listOf(name))
    /** 正答率 {percent}% — 結果の画面 — 引数: percent (int) */
    fun resultAccuracy(percent: Int): DisplayText = DisplayText.Res(R.string.introdon_result_accuracy, listOf(percent))
    /** 全問の結果 — 結果の一覧の見出し */
    val resultAll: DisplayText get() = DisplayText.Res(R.string.introdon_result_all)
    /** 回答: {title} — 間違えて選んだ曲名 — 引数: title (string) */
    fun resultAnswered(title: String): DisplayText = DisplayText.Res(R.string.introdon_result_answered, listOf(title))
    /** ベストスコア更新！ — 結果の画面の帯 */
    val resultBestScoreBanner: DisplayText get() = DisplayText.Res(R.string.introdon_result_best_score_banner)
    /** ベストタイム更新！ — 結果の画面の帯 */
    val resultBestTimeBanner: DisplayText get() = DisplayText.Res(R.string.introdon_result_best_time_banner)
    /** もう少し！ — 正答率 40% 以上 */
    val resultPraiseClose: DisplayText get() = DisplayText.Res(R.string.introdon_result_praise_close)
    /** なかなか！ — 正答率 60% 以上 */
    val resultPraiseGood: DisplayText get() = DisplayText.Res(R.string.introdon_result_praise_good)
    /** すごい！ — 正答率 80% 以上 */
    val resultPraiseGreat: DisplayText get() = DisplayText.Res(R.string.introdon_result_praise_great)
    /** パーフェクト! 🎵 — 正答率 100% */
    val resultPraisePerfect: DisplayText get() = DisplayText.Res(R.string.introdon_result_praise_perfect)
    /** 練習あるのみ！ — 正答率 40% 未満 */
    val resultPraisePractice: DisplayText get() = DisplayText.Res(R.string.introdon_result_praise_practice)
    /** ラッシュ {seconds}秒 — モード名と制限時間 — 引数: seconds (int) */
    fun resultRush(seconds: Int): DisplayText = DisplayText.Res(R.string.introdon_result_rush, listOf(seconds))
    /** スキップ — 答えずに飛ばした問題の「あなたの回答」に出る */
    val resultSkipped: DisplayText get() = DisplayText.Res(R.string.introdon_result_skipped)
    /** タイム — かかった時間の見出し */
    val resultTime: DisplayText get() = DisplayText.Res(R.string.introdon_result_time)
    /** ホームに戻る — イントロドンの最初の画面に戻るボタン */
    val resultToHome: DisplayText get() = DisplayText.Res(R.string.introdon_result_to_home)
    /** 選択した出題範囲の全曲を出し切るまで挑戦。タイムと正答率を競います。 — イントロドン */
    val setupAllNote: DisplayText get() = DisplayText.Res(R.string.introdon_setup_all_note)
    /** 問題数 — 見出し */
    val setupCount: DisplayText get() = DisplayText.Res(R.string.introdon_setup_count)
    /** 再生時間 — イントロドン */
    val setupDuration: DisplayText get() = DisplayText.Res(R.string.introdon_setup_duration)
    /** 難易度 (イントロ再生時間) — 見出し */
    val setupLevel: DisplayText get() = DisplayText.Res(R.string.introdon_setup_level)
    /** モード — 見出し */
    val setupMode: DisplayText get() = DisplayText.Res(R.string.introdon_setup_mode)
    /** 出題するにはプレビュー付きの曲が最低 4 曲必要です。ブランドの選択を増やしてください。 — 候補が足りないときの説明 */
    val setupNeedMore: DisplayText get() = DisplayText.Res(R.string.introdon_setup_need_more)
    /** 対象の曲が見つかりませんでした。ブランドを増やしてお試しください。 — イントロドン */
    val setupNoSongs: DisplayText get() = DisplayText.Res(R.string.introdon_setup_no_songs)
    /** 再生 — 流す秒数の下の一言 (「2秒 / 再生」) */
    val setupPlay: DisplayText get() = DisplayText.Res(R.string.introdon_setup_play)
    /** {seconds}秒 — イントロを流す秒数 — 引数: seconds (string) */
    fun setupSeconds(seconds: String): DisplayText = DisplayText.Res(R.string.introdon_setup_seconds, listOf(seconds))
    /** スタート — ゲームを始めるボタン */
    val setupStart: DisplayText get() = DisplayText.Res(R.string.introdon_setup_start)
    /** 超イントロ — 1 秒未満だけ流す難しい設定 */
    val setupSuperIntro: DisplayText get() = DisplayText.Res(R.string.introdon_setup_super_intro)
    /** 制限時間 — 見出し */
    val setupTimeLimit: DisplayText get() = DisplayText.Res(R.string.introdon_setup_time_limit)
    /** 設定 — 画面の題 */
    val setupTitle: DisplayText get() = DisplayText.Res(R.string.introdon_setup_title)
    /** イントロドン — ゲーム名 */
    val title: DisplayText get() = DisplayText.Res(R.string.introdon_title)
    /** 問 — 数の下に付く単位 */
    val unitQuestions: DisplayText get() = DisplayText.Res(R.string.introdon_unit_questions)
    /** 秒 — 数の下に付く単位 */
    val unitSeconds: DisplayText get() = DisplayText.Res(R.string.introdon_unit_seconds)
}
