import SwiftUI

/// 曲当て。伏せた 1 曲を、曲名で答えて点灯した項目 (ブランド・歌唱・初出年・作曲・作詞) から当てる。
///
/// 正解と 0 曲目の選び方・項目の比べ方・候補の探し方・点は imas-core の `domain/song_guess.rs` にあり、
/// Android と同じ実装を共有する。この画面は描画・入力・持ち時間の数えだけ。
///
/// 着想元: アイマス楽曲当てクイズ (famiellie さん)。結果画面にクレジットを出す。
struct SongGuessView: View {
    let selectedBrandIds: Set<String>
    let mode: SongGuessModeSetting

    @State private var game: SongGuessGame?
    /// 自分の回答 (古い順)。0 曲目は `game.opening`。
    @State private var rows: [SongGuessRow] = []
    @State private var query = ""
    @State private var candidates: [SongGuessCandidate] = []
    @State private var isJudging = false
    @State private var isOver = false
    @State private var result: QuizSessionResult?
    @State private var isNewBest = false
    @State private var previousBest: Int?
    @State private var isLoading = true
    /// 真剣モードの残り秒。
    @State private var secondsLeft = 0
    @State private var timer: Task<Void, Never>?
    /// 結果画面の「曲の詳細を見る」で開く曲。
    @State private var answerSong: Song?
    @State private var detail: DetailDestination?
    /// 盤面で内訳を開いている行。
    @State private var openRowId: String?
    /// 推理メモ (回答を足すたびにコアが作り直す)。
    @State private var notes: [SongGuessNote] = []
    /// まだ答えの候補として残っている曲の数 (推理メモの「残り N 曲」)。数えている間は nil。
    @State private var remaining: Int?
    @State private var appeared = false
    @FocusState private var isFieldFocused: Bool
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(AppDatabase.self) private var database

    private var maxGuesses: Int? { songGuessMaxGuesses(mode: mode.core).map(Int.init) }
    private var timeLimit: Int? { songGuessTimeLimitSecs(mode: mode.core).map(Int.init) }
    private var solved: Bool { rows.last?.isCorrect == true }

    /// 次に当てたときにもらえる点 (ナビゲーションバーの SCORE)。
    private var nextValue: Int { Int(songGuessResult(solved: true, guessesUsed: UInt32(rows.count + 1)).points) }

    private var header: QuizStageHeader {
        // 結果は 1 問だけなので「全 N 問」の見出しは出さず、ゲーム名だけにする。
        if result != nil { return .none }
        guard game != nil, !isLoading, let maxGuesses else { return .none }
        return .question(current: min(rows.count + 1, maxGuesses), total: maxGuesses, points: nextValue)
    }

    var body: some View {
        QuizStageScaffold(title: String(localized: L10n.Games.songTitle), header: header, onClose: { dismiss() }, trailing: {
            if result != nil, let game {
                ImasStageShareButton(text: songGuessShareText(mode: mode.core, rows: rows, solved: solved))
                    .id(game.answerSongId)
            }
        }) {
            content
        }
        // 入力欄は指の届く画面の下に置き、候補はその上に出す (キーボードと一緒に上がる)。
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if game != nil && result == nil && !isLoading { inputDock }
        }
        .sheet(item: $detail) { dest in
            DetailSheetView(destination: dest).environment(database)
        }
        .task { await startGame() }
        // 回答が増えるたびに、残りの候補を数え直す (判定はコア)。
        .task(id: "\(game?.answerSongId ?? "")#\(rows.count)") { await countRemaining() }
        .onDisappear {
            timer?.cancel()
            MusicKitService.shared.stop()
        }
        .trackScreen("song_guess")
    }

    @ViewBuilder
    private var content: some View {
        if isLoading {
            ImasInlineLoading(tint: QS.ink)
        } else if let game {
            if let result {
                resultView(game, result)
            } else {
                playView(game)
            }
        } else {
            ImasEmptyState(systemImage: "checklist", title: String(localized: L10n.Games.songEmpty))
        }
    }

    // MARK: - 遊ぶ画面

    @ViewBuilder
    private func playView(_ game: SongGuessGame) -> some View {
        ImasStageTurnMeter(used: rows.count, total: maxGuesses,
                           secondsLeft: timeLimit == nil ? nil : secondsLeft, timeLimit: timeLimit)
        ImasStageGuessMemo(notes: notes, remaining: remaining)
        ImasStageGuessBoard(rows: rows, opening: game.opening, openId: $openRowId)
        // 降参は押し間違えないよう長押しにする。
        ImasStageHoldButton(title: String(localized: L10n.Games.songGiveUpHold), systemImage: "flag", accessibilityTitle: String(localized: L10n.Games.songGiveUpA11y)) {
            AppAnalytics.tap("song_guess.give_up")
            finish()
        }
    }

    /// 画面の下の入力欄 + 候補。
    private var inputDock: some View {
        ImasStageDock {
            if !candidates.isEmpty && isFieldFocused {
                ImasStageCandidateList(items: candidates.map {
                    ImasStageCandidate(id: $0.songId, title: $0.title, detail: $0.detail,
                                       artworkURL: $0.artworkUrl.flatMap { URL(string: $0) })
                }) { pick($0.id) }
            }
            ImasStageSearchField(text: $query, prompt: String(localized: L10n.Games.songField), isFocused: $isFieldFocused,
                                 isBusy: isJudging) {
                if let first = candidates.first { pick(first.songId) }
            }
            .task(id: query) { await search() }
        }
    }

    // MARK: - 結果

    @ViewBuilder
    private func resultView(_ game: SongGuessGame, _ result: QuizSessionResult) -> some View {
        ImasStageRevealTicket(
            caption: solved ? String(localized: L10n.Games.songSolvedAt(count: rows.count)) : String(localized: L10n.Games.songReveal), captionHighlighted: solved,
            title: game.answerTitle, detail: game.answerDetail,
            artworkURL: game.answerArtworkUrl.flatMap { URL(string: $0) },
            previewURL: answerPreviewURL, isPreviewing: isPreviewing,
            onPreview: answerPreviewURL == nil ? nil : { togglePreview() },
            appeared: appeared,
            actionTitle: answerSong == nil ? nil : String(localized: L10n.Games.songOpenDetail),
            onAction: answerSong.map { song in {
                AppAnalytics.tap("song_guess.answer_detail")
                detail = .song(song)
            } }
        )
        HStack(spacing: DS.sp3) {
            ImasStageStatTile(label: String(localized: L10n.Games.songEarned)) {
                ImasStageStatValue(number: "\(result.points)", unit: "/ \(result.maxPoints) pt")
            } trailing: {
                if isNewBest {
                    ImasStageBadgeStamp(title: String(localized: L10n.Games.songBest), detail: previousBest.map { "\($0) → \(result.points)" },
                                        appeared: appeared)
                }
            }
            ImasStageStatTile(label: String(localized: L10n.Games.songGuesses)) {
                ImasStageStatValue(number: "\(rows.count)", unit: String(localized: L10n.Games.unitSongs))
            } trailing: { EmptyView() }
        }
        if !rows.isEmpty {
            // 回答の振り返り (遊んでいたときと同じ盤面。行をタップすると内訳が開く)。
            ImasStageCaption(text: String(localized: L10n.Games.songBoard))
            ImasStageGuessBoard(rows: rows, opening: game.opening, openId: $openRowId)
        }
        HStack(spacing: DS.sp3) {
            QuizStageSecondaryButton(title: String(localized: L10n.Games.resultToList)) { dismiss() }
            QuizStagePrimaryButton(title: String(localized: L10n.Games.songNewGame), systemImage: "arrow.counterclockwise") {
                AppAnalytics.tap("song_guess.replay")
                Task { await startGame() }
            }
            .layoutPriority(1)
        }
        ImasStageInfoRow(systemImage: "safari", title: String(localized: L10n.Games.songCreditTitle(title: SongGuessCredit.title)),
                         detail: String(localized: L10n.Games.songCreditNote(name: SongGuessCredit.author)), showsChevron: true) {
            AppAnalytics.tap("song_guess.credit")
            openURL(SongGuessCredit.url)
        }
    }

    // MARK: - 試聴

    private var answerPreviewURL: URL? { game?.answerPreviewUrl.flatMap { URL(string: $0) } }

    private var isPreviewing: Bool {
        guard let id = game?.answerSongId else { return false }
        return MusicKitService.shared.playFlag(songId: id).isPlaying
    }

    private func togglePreview() {
        guard let game else { return }
        AppAnalytics.tap("song_guess.preview")
        Task {
            await MusicKitService.shared.toggleSong(songId: game.answerSongId, appleMusicId: game.answerAppleMusicId,
                                                    previewURL: answerPreviewURL)
        }
    }

    // MARK: - 進行

    private func search() async {
        let text = query
        guard !text.trimmingCharacters(in: .whitespaces).isEmpty, let game else {
            candidates = []
            return
        }
        let exclude = rows.map(\.songId) + [game.opening.songId]
        let hits = (try? await AppContainer.shared.songGuessReading.candidates(query: text, excludeSongIds: exclude)) ?? []
        guard text == query else { return }
        withAnimation(.easeOut(duration: 0.15)) { candidates = hits }
    }

    private func countRemaining() async {
        guard let game else { remaining = nil; return }
        let guessed = [game.opening.songId] + rows.map(\.songId)
        let n = try? await AppContainer.shared.songGuessReading.remainingCount(
            brandIds: Array(selectedBrandIds), answerSongId: game.answerSongId, guessedSongIds: guessed)
        guard !Task.isCancelled else { return }
        remaining = n.map(Int.init)
    }

    private func pick(_ songId: String) {
        guard let game, !isJudging, !isOver else { return }
        AppAnalytics.tap("song_guess.answer")
        isJudging = true
        Task {
            defer { isJudging = false }
            guard let row = try? await AppContainer.shared.songGuessReading.judge(
                answerSongId: game.answerSongId, guessSongId: songId) else { return }
            append(row)
        }
    }

    private func append(_ row: SongGuessRow) {
        query = ""
        candidates = []
        withAnimation(.spring(response: 0.4, dampingFraction: 0.82)) {
            rows.append(row)
            notes = songGuessNotes(rows: (game.map { [$0.opening] } ?? []) + rows)
        }
        UINotificationFeedbackGenerator().notificationOccurred(row.isCorrect ? .success : .warning)
        if songGuessIsOver(mode: mode.core, solved: row.isCorrect, guessesUsed: UInt32(rows.count)) {
            finish()
        } else {
            restartTimer()
        }
    }

    private func finish() {
        guard !isOver else { return }
        isOver = true
        timer?.cancel()
        isFieldFocused = false
        let sessionResult = songGuessResult(solved: solved, guessesUsed: UInt32(rows.count))
        previousBest = GameProgressStore.shared.previousBestScore(for: .songGuess)
        let update = GameProgressStore.shared.recordResult(
            .songGuess, score: Int(sessionResult.points), outOf: Int(sessionResult.outOf))
        isNewBest = update.isNewBest
        openRowId = nil
        appeared = false
        withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) { result = sessionResult }
        withAnimation(.spring(response: 0.5, dampingFraction: 0.62).delay(0.15)) { appeared = true }
        if let id = game?.answerSongId {
            Task { answerSong = try? await AppContainer.shared.songReading.song(id: id) }
        }
    }

    private func startGame() async {
        timer?.cancel()
        MusicKitService.shared.stop()
        var generator = SystemRandomNumberGenerator()
        let seed: UInt64 = generator.next()
        let next = try? await AppContainer.shared.songGuessReading.start(brandIds: Array(selectedBrandIds), seed: seed)
        rows = []
        query = ""
        candidates = []
        isOver = false
        result = nil
        isNewBest = false
        previousBest = nil
        answerSong = nil
        openRowId = nil
        game = next
        notes = next.map { songGuessNotes(rows: [$0.opening]) } ?? []
        isLoading = false
        restartTimer()
    }

    /// 真剣モードの持ち時間を数え直す。切れたら、適当な曲を答えたことにする (選ぶのはコア)。
    private func restartTimer() {
        timer?.cancel()
        guard let timeLimit, let game, !isOver else { return }
        secondsLeft = timeLimit
        timer = Task {
            while !Task.isCancelled && secondsLeft > 0 {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { return }
                withAnimation { secondsLeft -= 1 }
            }
            guard !Task.isCancelled, !isOver else { return }
            var generator = SystemRandomNumberGenerator()
            let exclude = rows.map(\.songId) + [game.opening.songId]
            guard let picked = try? await AppContainer.shared.songGuessReading.timeoutPick(
                answerSongId: game.answerSongId, excludeSongIds: exclude, seed: generator.next()),
                  let row = try? await AppContainer.shared.songGuessReading.judge(
                    answerSongId: game.answerSongId, guessSongId: picked) else { return }
            AppAnalytics.tap("song_guess.timeout")
            append(row)
        }
    }
}
