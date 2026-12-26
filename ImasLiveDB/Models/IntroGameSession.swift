import Foundation
import Observation
import AVFoundation
import MediaPlayer

enum IntroGamePhase: Sendable {
    case idle
    case loading
    case playing
    case answering
    case revealed
    case finished
}

struct IntroAnswerRecord: Identifiable, Sendable {
    let id: String
    let title: String
    let selectedTitle: String?
    let correct: Bool
}

/// ゲームモード (本家 IntroQuiz 準拠)。
enum IntroGameMode: String, Sendable, CaseIterable {
    case normal   // 固定問数
    case rush     // 制限時間内に連続出題、正解数を競う
    case allSongs // 全曲チャレンジ: 全曲出し切るまで終わらない、タイムと正答率を競う
    case party    // 1台2人・分割対戦 (早押し奪い合い)

    /// コアの規則 (問題数・始めてよいか) に渡す種類。対戦は固定問数と同じ扱い。
    var sessionKind: IntroSessionKind {
        switch self {
        case .normal, .party: .standard
        case .rush: .rush
        case .allSongs: .allSongs
        }
    }
}

/// 回答方式。ユーザーが切替可能。音声不可/未許可時は choices にフォールバック。
enum IntroAnswerMode: String, Sendable, CaseIterable {
    case choices  // 4択タップ
    case voice    // 音声で曲名を発話
}

/// 再生方式。フル再生=Apple Musicカタログの実イントロ(頭出し)、プレビュー=30秒クリップ(サクサク)。
enum IntroPlaybackMode: String, Sendable, CaseIterable {
    case full     // 実イントロ (要サブスク)
    case preview  // 30秒プレビュー (高速)
}

struct IntroGameSettings: Sendable {
    var mode: IntroGameMode = .normal
    var answerMode: IntroAnswerMode = .choices
    var playback: IntroPlaybackMode = .full
    var questionCount: Int = 10
    var introDuration: TimeInterval = 5.0
    /// Rush の制限時間 (秒)。mode == .rush のとき使用。
    var rushTimeLimit: TimeInterval = 60
    var selectedBrandIds: Set<String>? = nil
}

@Observable @MainActor
final class IntroGameSession {

    private(set) var phase: IntroGamePhase = .idle
    private(set) var questions: [IntroGameQuestion] = []
    private(set) var currentIndex: Int = 0
    private(set) var score: Int = 0
    /// 連続正解数 (本家のコンボ表示用)。正解で+1、不正解/スキップで0。
    private(set) var combo: Int = 0
    private(set) var bestCombo: Int = 0
    private(set) var records: [IntroAnswerRecord] = []
    private(set) var selectedTitle: String? = nil
    private(set) var isCorrect: Bool? = nil
    /// Rush モードの残り時間 (秒)。UI のカウントダウン表示用。
    private(set) var rushRemaining: TimeInterval = 0
    /// 全曲チャレンジ等の経過タイム (秒)。完走時に確定。タイムと正答率を競う用。
    private(set) var elapsedTime: TimeInterval = 0
    @ObservationIgnored private var sessionStart: Date? = nil

    /// 全曲チャレンジか (全曲を出し切るまで終わらない・タイムを競う)。
    var isAllSongsChallenge: Bool { settings.mode == .allSongs }

    /// プレイ中の現在経過秒 (ライブ表示用)。完走後は確定値 elapsedTime を返す。
    var elapsedSoFar: TimeInterval {
        if elapsedTime > 0 { return elapsedTime }
        return sessionStart.map { Date().timeIntervalSince($0) } ?? 0
    }
    /// Rush の回答エフェクト用シグナル (tick が増えるたびに UI が○/✕を一瞬出す)。
    private(set) var rushFlashTick: Int = 0
    private(set) var rushFlashCorrect: Bool = false

    var settings: IntroGameSettings = IntroGameSettings()

    /// 曲一覧の絞り込みをそのまま出題プールに使う場合のプリセット (nil ならブランド条件でDB取得)。
    @ObservationIgnored var presetPool: [Song]? = nil

    /// IntroDon 出題に使える曲だけに絞る (端末の Apple Music 契約状態を差し込むだけ)。
    ///
    /// 絞り込みの条件そのものは `IntroQuizChoices.playable` 経由でコアが持つ。
    /// **ここに条件を書き足さないこと。**
    static func playable(_ songs: [Song]) -> [Song] {
        IntroQuizChoices.playable(
            songs,
            hasAppleMusicSubscription: MusicKitService.shared.hasAppleMusicSubscription
        )
    }

    /// 出題プール。候補は曲一覧の絞り込み (`preset`) か、選んだブランドの曲。
    /// **どちらの入口でも**、出題できるかはコアが決める (`IntroQuizChoices.playable`)。
    /// ブランド指定の経路だけ SQL で「apple_music_id がある曲」に絞っていたため、
    /// Apple Music を契約していない端末で preview の無い曲が出題され、無音になっていた。
    nonisolated static func questionPool(
        preset: [Song]?, brandIds: Set<String>?, database: AppDatabase, hasAppleMusicSubscription: Bool
    ) throws -> [Song] {
        let candidates = try preset ?? database.fetchIntroDonSongs(brandIds: brandIds).withDisplayNames()
        return IntroQuizChoices.playable(candidates, hasAppleMusicSubscription: hasAppleMusicSubscription)
    }

    @ObservationIgnored private var rushTimerTask: Task<Void, Never>? = nil

    /// イントロ再生は共通エンジンに委譲 (ソロ/Rush/パーティで同一の安定ロジックを共有)。
    @ObservationIgnored let audio = IntroAudioEngine()

    /// 再生中フラグはエンジンの状態をそのまま反映 (UI は従来どおり session.isPlayingIntro を見る)。
    var isPlayingIntro: Bool { audio.isPlaying }

    var currentQuestion: IntroGameQuestion? {
        questions.indices.contains(currentIndex) ? questions[currentIndex] : nil
    }

    var totalCount: Int { questions.count }

    var progressText: String { "\(currentIndex + 1) / \(totalCount)" }

    // MARK: - Start

    func generateQuestions(database: AppDatabase) async throws {
        phase = .loading
        audio.preferFull = settings.playback == .full
        questions = []
        currentIndex = 0
        score = 0
        combo = 0
        bestCombo = 0
        records = []
        selectedTitle = nil
        isCorrect = nil
        isNewBest = false

        // プリセット (曲一覧の絞り込み) があればそれを使う。無ければブランド条件でDB取得。
        let pool = try Self.questionPool(
            preset: presetPool, brandIds: settings.selectedBrandIds, database: database,
            hasAppleMusicSubscription: MusicKitService.shared.hasAppleMusicSubscription)

        // 始めてよいか (候補が 4 曲以上) と問題数 (Rush / 全曲は候補を全部、Normal は指定数) はコア。
        guard let count = introQuestionCount(
            kind: settings.mode.sessionKind, poolSize: UInt32(clamping: pool.count),
            requested: UInt32(clamping: settings.questionCount)) else {
            phase = .idle
            return
        }
        let picked = Array(pool.shuffled().prefix(Int(count)))
        // 選択肢は 1 ゲームぶんまとめて 1 回の FFI 呼び出しで生成する (出題ごとのループ呼び出しにしない)。
        questions = zip(picked, IntroQuizChoices.makeAll(for: picked, pool: pool)).map { song, choices in
            IntroGameQuestion(
                id: song.id,
                title: song.title,
                brandId: song.brandId,
                appleMusicId: song.appleMusicId ?? "",
                previewUrl: song.previewUrl,
                artworkUrl: song.artworkUrl,
                choices: choices
            )
        }

        phase = .playing
        elapsedTime = 0
        newBestTimeAchieved = false
        sessionStart = Date()
        if settings.mode == .rush { startRushTimer() }
        await playCurrentIntro()
    }

    // MARK: - Rush

    private func startRushTimer() {
        rushRemaining = settings.rushTimeLimit
        let deadline = Date().addingTimeInterval(settings.rushTimeLimit)
        rushTimerTask?.cancel()
        rushTimerTask = Task {
            while !Task.isCancelled {
                let remaining = deadline.timeIntervalSinceNow
                rushRemaining = max(0, remaining)
                if remaining <= 0 { finishRush(); return }
                try? await Task.sleep(nanoseconds: 100_000_000)
            }
        }
    }

    private func finishRush() {
        rushTimerTask?.cancel()
        rushTimerTask = nil
        stopPlayback()
        phase = .finished
        recordFinishedGame()
    }

    // MARK: - Playback (共通エンジンに委譲)

    /// 高速形式 (押すまで流す・選択肢常時・即次へ)。Rush と 全曲チャレンジ。
    var isFastFlow: Bool { settings.mode == .rush || settings.mode == .allSongs }

    func playCurrentIntro() async {
        guard let q = currentQuestion else { return }
        // 高速形式は「押すまで流す」(duration=nil)。通常は introDuration で自動停止。
        let fast = isFastFlow
        audio.play(
            appleMusicId: q.appleMusicId,
            previewUrl: q.previewUrl.flatMap(URL.init(string:)),
            duration: fast ? nil : settings.introDuration
        ) { [weak self] in
            guard let self else { return }
            if !fast, self.phase == .playing { self.phase = .answering }
        }
        prefetchNext()
    }

    /// 次に出題する曲の preview を裏で先読みしておく (本家 prefetchUpcoming 相当)。
    private func prefetchNext() {
        guard !questions.isEmpty else { return }
        let nextIndex = settings.mode == .rush
            ? (currentIndex + 1) % questions.count
            : currentIndex + 1
        guard questions.indices.contains(nextIndex) else { return }
        audio.prefetch(previewUrl: questions[nextIndex].previewUrl.flatMap(URL.init(string:)))
    }

    func stopPlayback() {
        audio.stop()
    }

    /// 音声判定の録音へ引き継ぐ前に、再生を完全停止しオーディオセッションを解放する。
    func releasePlaybackForRecording() {
        audio.releaseForRecording()
    }

    // MARK: - もう少し流す / リプレイ

    /// 「もう少し流す」(長押し中): 停止タイマー無しで現在位置から再生継続 (押してる間ずっと)。
    func continueIntroHeld() {
        audio.continuePlaying()
    }

    /// 「続きから」(タップ): 停止位置から introDuration 秒だけ再生して自動停止。
    func continueIntroForDuration() {
        audio.continueForDuration(settings.introDuration)
    }

    /// 長押しを離したら一時停止する (回答フェーズに留まる)。
    func pauseHeldIntro() {
        audio.pauseHeld()
    }

    /// 「わかった！」: 再生を止めて回答フェーズへ (本家の buzz 相当)。Rush では使わない。
    func buzzToAnswer() {
        guard phase == .playing, settings.mode != .rush else { return }
        stopPlayback()
        phase = .answering
    }

    /// 現在の問題のイントロを頭出しして再生し直す。
    func replayIntro() async {
        await playCurrentIntro()
    }

    // MARK: - Answer

    func submitAnswer(_ title: String) {
        // 再生中 (.playing) の早押しも受け付ける。
        // 以前は .answering 限定で、 UI 上は「早押し可能！」と表示しているのに
        // submitAnswer がスキップされて入力が無視されていた。
        guard phase == .playing || phase == .answering, let q = currentQuestion else { return }
        stopPlayback()
        selectedTitle = title
        let correct = title == q.title
        isCorrect = correct
        // 点とコンボの進め方はコア。
        let next = introScoreAfterAnswer(
            current: IntroScore(score: UInt32(clamping: score), combo: UInt32(clamping: combo),
                                bestCombo: UInt32(clamping: bestCombo)),
            correct: correct)
        score = Int(next.score)
        combo = Int(next.combo)
        bestCombo = Int(next.bestCombo)
        records.append(IntroAnswerRecord(id: q.id, title: q.title, selectedTitle: title, correct: correct))
        // 高速形式 (Rush/全曲) は正解画面を出さず ○/✕ エフェクトで即次へ。
        if settings.mode == .rush {
            flashRush(correct: correct)
            advanceRush()
        } else if settings.mode == .allSongs {
            flashRush(correct: correct)
            advanceAllSongs()
        } else {
            phase = .revealed
            // 本家相当: 答え合わせフェーズに入ったタイミングで次の問題のフル再生を
            // 裏で preload しておく。「次の問題」ボタン押下までの数秒で prepare 完了
            // → 押下時に即 play() で鳴る (Orange Sapphire 等の固着回避)。
            preloadNextFullIfAvailable()
        }
    }

    /// 次の問題が分かっているなら、 そのフル再生 prepare を裏で開始する (本家 preloadIntro 相当)。
    private func preloadNextFullIfAvailable() {
        guard settings.playback == .full else { return }
        let nextIndex = currentIndex + 1
        guard questions.indices.contains(nextIndex) else { return }
        let next = questions[nextIndex]
        guard !next.appleMusicId.isEmpty else { return }
        audio.preloadFull(appleMusicId: next.appleMusicId)
    }

    func skipQuestion() {
        guard let q = currentQuestion else { return }
        stopPlayback()
        selectedTitle = nil
        isCorrect = false
        // 飛ばしは不正解と同じ進め方 (コンボ 0)。規則はコア。
        let next = introScoreAfterAnswer(
            current: IntroScore(score: UInt32(clamping: score), combo: UInt32(clamping: combo),
                                bestCombo: UInt32(clamping: bestCombo)),
            correct: false)
        score = Int(next.score)
        combo = Int(next.combo)
        bestCombo = Int(next.bestCombo)
        records.append(IntroAnswerRecord(id: q.id, title: q.title, selectedTitle: nil, correct: false))
        if settings.mode == .rush {
            advanceRush()
        } else if settings.mode == .allSongs {
            advanceAllSongs()
        } else {
            phase = .revealed
        }
    }

    /// 全曲チャレンジ: 高速で次へ。最後まで行ったら完走 (タイム確定)。
    private func advanceAllSongs() {
        selectedTitle = nil
        isCorrect = nil
        let next = currentIndex + 1
        if next >= questions.count {
            stopPlayback()
            if let s = sessionStart { elapsedTime = Date().timeIntervalSince(s) }
            phase = .finished
            recordFinishedGame()
            saveBestTime()
        } else {
            currentIndex = next
            phase = .playing
            Task { await playCurrentIntro() }
        }
    }

    /// Rush: 正解画面を挟まず次の出題へ即移行 (尽きたら先頭へ wrap)。
    private func advanceRush() {
        currentIndex = questions.isEmpty ? 0 : (currentIndex + 1) % questions.count
        selectedTitle = nil
        isCorrect = nil
        phase = .playing
        Task { await playCurrentIntro() }
    }

    /// Rush の○/✕フラッシュ用シグナル。tick 変化を UI が監視してエフェクトを出す。
    private func flashRush(correct: Bool) {
        rushFlashCorrect = correct
        rushFlashTick += 1
    }

    // MARK: - Navigation

    func nextQuestion() async {
        guard phase == .revealed else { return }
        selectedTitle = nil
        isCorrect = nil

        // Rush: 終了は rushTimerTask が .finished にする。ここでは出題を回し続ける (尽きたら先頭へ)。
        if settings.mode == .rush {
            currentIndex = questions.isEmpty ? 0 : (currentIndex + 1) % questions.count
            phase = .playing
            await playCurrentIntro()
            return
        }

        let next = currentIndex + 1
        if next >= questions.count {
            stopPlayback()
            if let s = sessionStart { elapsedTime = Date().timeIntervalSince(s) }
            phase = .finished
            recordFinishedGame()
            if isAllSongsChallenge { saveBestTime() }
        } else {
            currentIndex = next
            phase = .playing
            await playCurrentIntro()
        }
    }

    func reset() {
        rushTimerTask?.cancel()
        rushTimerTask = nil
        rushRemaining = 0
        stopPlayback()
        phase = .idle
        questions = []
        currentIndex = 0
        score = 0
        combo = 0
        bestCombo = 0
        records = []
        selectedTitle = nil
        isCorrect = nil
    }

    // MARK: - Best Score

    var bestScore: Int {
        UserDefaults.standard.integer(forKey: bestScoreKey)
    }

    /// 今回のプレイが新記録だったか。recordFinishedGame() が更新した**後の** bestScore と比較すると
    /// 同点タイでも常に true になってしまうため、更新前のベストスコアと比較したスナップショットを保持する。
    private(set) var isNewBest: Bool = false
    /// 記録する前のベストスコア (未記録なら nil)。結果画面の「7 → 9」に使う。
    private(set) var previousBestScore: Int?

    private var bestScoreKey: String {
        // %g で整数は "2"、サブ秒は "0.2" になり、超イントロのベストスコアが別管理される
        // (Int だと 0.2→0 で衝突していた)。整数値の既存キーは "2" のまま維持される。
        switch settings.mode {
        case .rush:
            return "introDonBestScore_rush_\(String(format: "%g", settings.rushTimeLimit))s"
        case .allSongs:
            return "introDonBestScore_allsongs"
        default:
            return "introDonBestScore_\(String(format: "%g", settings.introDuration))s_\(settings.questionCount)q"
        }
    }

    /// 1 ゲーム終わったときの記録をまとめて書く (ベストスコア + ゲーム一覧の進捗)。
    ///
    /// 終了地点が 3 つ (通常 / ラッシュ / 全曲チャレンジ) あるので、**記録は必ずここ 1 か所に
    /// 足す。** 画面側から呼ぶ形にしていた進捗記録が一度も呼ばれておらず、何度遊んでも
    /// 一覧が「未プレイ」のままだった (App Store のレビューで報告済み)。
    private func recordFinishedGame() {
        let key = bestScoreKey
        let previousBest = UserDefaults.standard.integer(forKey: key)
        previousBestScore = UserDefaults.standard.object(forKey: key) == nil ? nil : previousBest
        // 新記録か (前より多いときだけ) はコア。キーは端末に残る識別子なので変えない。
        isNewBest = introIsNewBestScore(score: UInt32(clamping: score), previousBest: UInt32(clamping: previousBest))
        if isNewBest {
            UserDefaults.standard.set(score, forKey: key)
        }
        // ゲーム一覧・連続クリア日数が見るのはこちら。**上のベストスコアとは別の器。**
        // 母数は結果画面の正答率と同じ「実際に回答した数」。ラッシュは候補曲 (最大 300) を
        // 全部出せるわけがないので questions.count で割ると常に惨敗の記録になる。
        GameProgressStore.shared.recordResult(.introDon, score: score, outOf: records.count)
    }

    // MARK: - Best Time (全曲チャレンジ: タイムを競う)

    /// 全曲チャレンジのベストタイム (秒)。0 = 未記録。ブランド選択ごとに別管理。
    private var bestTimeKey: String {
        let brands = settings.selectedBrandIds.map { $0.sorted().joined(separator: ",") } ?? "all"
        return "introDonBestTime_\(brands)"
    }

    var bestTime: TimeInterval {
        UserDefaults.standard.double(forKey: bestTimeKey)
    }

    /// 今回が自己ベストタイム更新だったか (保存時に確定。結果画面はこれを見る)。
    private(set) var newBestTimeAchieved = false

    private func saveBestTime() {
        let prev = UserDefaults.standard.double(forKey: bestTimeKey)
        // 記録が無い (0) か前より速いときだけ。判定はコア。
        if elapsedTime > 0, introIsNewBestTime(elapsed: elapsedTime, previousBest: prev) {
            newBestTimeAchieved = true
            UserDefaults.standard.set(elapsedTime, forKey: bestTimeKey)
        }
    }
}
