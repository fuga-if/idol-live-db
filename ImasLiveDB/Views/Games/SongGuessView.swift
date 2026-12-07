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
        QuizStageScaffold(title: "曲当て", header: header, onClose: { dismiss() }, trailing: {
            if result != nil, let game {
                ShareLink(item: songGuessShareText(mode: mode.core, rows: rows, solved: solved)) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(QS.ink)
                        .frame(width: 40, height: 40)
                        .background(QS.raised, in: Circle())
                }
                .accessibilityLabel("結果をシェア")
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
            ImasEmptyState(systemImage: "checklist", title: "出題できる曲がありません")
        }
    }

    // MARK: - 遊ぶ画面

    @ViewBuilder
    private func playView(_ game: SongGuessGame) -> some View {
        progress
        SongGuessNotesCard(notes: notes, remaining: remaining)
        SongGuessBoard(rows: rows, opening: game.opening, openId: $openRowId)
        giveUpButton.padding(.top, 4)
    }

    /// 画面の下の入力欄 + 候補。
    private var inputDock: some View {
        VStack(spacing: 8) {
            if !candidates.isEmpty && isFieldFocused {
                candidateList
            }
            answerField
        }
        .padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 8)
        .background(QS.bg)
        .overlay(alignment: .top) { Rectangle().fill(QS.rowLine).frame(height: 1) }
    }

    /// 残り回数 (ペンライト) と持ち時間。
    @ViewBuilder
    private var progress: some View {
        VStack(spacing: 10) {
            if let maxGuesses {
                QuizPenlightRow(slots: (0..<maxGuesses).map { i -> QuizPenlight in
                    if i < rows.count { return .miss }
                    return i == rows.count ? .now : .next
                })
                HStack {
                    Text("あと \(max(0, maxGuesses - rows.count)) 回")
                    Spacer()
                    if let timeLimit { timeText(timeLimit) }
                }
                .font(QS.text(12, weight: .bold)).foregroundStyle(QS.dim)
            } else {
                HStack {
                    Text(rows.isEmpty ? "回数の上限はありません" : "\(rows.count) 曲答えました")
                    Spacer()
                }
                .font(QS.text(12, weight: .bold)).foregroundStyle(QS.dim)
            }
            if let timeLimit {
                ImasStageProgressBar(fraction: Double(secondsLeft) / Double(timeLimit), isUrgent: secondsLeft <= 10)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func timeText(_ limit: Int) -> some View {
        HStack(spacing: 4) {
            Image(systemName: "timer")
            Text("\(secondsLeft)").font(QS.num(15)).contentTransition(.numericText())
            Text("秒")
        }
        .foregroundStyle(secondsLeft <= 10 ? QS.stamp : QS.dim)
    }

    private var answerField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").font(.system(size: 16, weight: .bold)).foregroundStyle(QS.dim)
            TextField("", text: $query, prompt: Text("曲名を入力 (ひらがなでも)").foregroundColor(QS.faint))
                .font(QS.text(17, weight: .bold))
                .foregroundStyle(QS.ink)
                .focused($isFieldFocused)
                .submitLabel(.done)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .onSubmit { if let first = candidates.first { pick(first.songId) } }
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(QS.faint)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("入力を消す")
            }
            if isJudging { ProgressView().tint(QS.dim) }
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 52)
        .background(QS.raised, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
            .strokeBorder(isFieldFocused ? QS.ink : QS.line, lineWidth: isFieldFocused ? 2 : 1))
        .task(id: query) { await search() }
    }

    private var candidateList: some View {
        VStack(spacing: 0) {
            ForEach(Array(candidates.prefix(5).enumerated()), id: \.element.songId) { i, c in
                Button { pick(c.songId) } label: {
                    HStack(spacing: 12) {
                        ImasArtwork(title: c.title, size: 40, imageURL: c.artworkUrl.flatMap { URL(string: $0) })
                        VStack(alignment: .leading, spacing: 1) {
                            Text(c.title).font(QS.text(15, weight: .bold)).foregroundStyle(QS.ink).lineLimit(1)
                            Text(c.detail).font(QS.text(11)).foregroundStyle(QS.dim).lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 12)
                    .frame(minHeight: 54)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.imasPress)
                .overlay(alignment: .top) {
                    if i > 0 { Rectangle().fill(QS.rowLine).frame(height: 1) }
                }
            }
        }
        .background(QS.panel, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .transition(.opacity)
    }

    /// 降参は押し間違えないよう長押しにする。
    private var giveUpButton: some View {
        HStack(spacing: 8) {
            Image(systemName: "flag")
            Text("長押しで降参")
        }
        .font(QS.text(14, weight: .bold))
        .foregroundStyle(QS.dim)
        .frame(maxWidth: .infinity, minHeight: 50)
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(QS.line, lineWidth: 1))
        .contentShape(Rectangle())
        .onLongPressGesture(minimumDuration: 0.7) {
            AppAnalytics.tap("song_guess.give_up")
            UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
            finish()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("降参する")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { finish() }
    }

    // MARK: - 結果

    @ViewBuilder
    private func resultView(_ game: SongGuessGame, _ result: QuizSessionResult) -> some View {
        answerTicket(game)
        HStack(spacing: 10) {
            ImasStageStatTile(label: "獲得") {
                HStack(alignment: .lastTextBaseline, spacing: 4) {
                    Text("\(result.points)").font(QS.num(36))
                    Text("/ \(result.maxPoints) pt").font(QS.text(12, weight: .bold)).foregroundStyle(QS.dim)
                }
            } trailing: {
                if isNewBest {
                    ImasStageBadgeStamp(title: "自己ベスト", detail: previousBest.map { "\($0) → \(result.points)" },
                                        appeared: appeared)
                }
            }
            ImasStageStatTile(label: "回答") {
                HStack(alignment: .lastTextBaseline, spacing: 4) {
                    Text("\(rows.count)").font(QS.num(36))
                    Text("曲").font(QS.text(12, weight: .bold)).foregroundStyle(QS.dim)
                }
            } trailing: { EmptyView() }
        }
        if !rows.isEmpty { review }
        HStack(spacing: 10) {
            QuizStageSecondaryButton(title: "一覧へ") { dismiss() }
            QuizStagePrimaryButton(title: "新しい問題", systemImage: "arrow.counterclockwise") {
                AppAnalytics.tap("song_guess.replay")
                Task { await startGame() }
            }
            .layoutPriority(1)
        }
        .padding(.top, 4)
        ImasStageInfoRow(systemImage: "safari", title: "着想元: \(SongGuessCredit.title)",
                         detail: "\(SongGuessCredit.author)のクイズを参考に作りました", showsChevron: true) {
            AppAnalytics.tap("song_guess.credit")
            openURL(SongGuessCredit.url)
        }
        .padding(.top, 4)
    }

    private func answerTicket(_ game: SongGuessGame) -> some View {
        QuizTicket {
            VStack(alignment: .leading, spacing: 12) {
                Text(solved ? "\(rows.count) 曲目で正解" : "正解は…")
                    .font(QS.mono(12)).tracking(1.2).foregroundStyle(solved ? QS.stamp : QS.paperSub)
                HStack(spacing: 14) {
                    ImasArtwork(title: game.answerTitle, size: 84,
                                imageURL: game.answerArtworkUrl.flatMap { URL(string: $0) },
                                previewURL: answerPreviewURL, isPreviewing: isPreviewing,
                                onPreview: answerPreviewURL == nil ? nil : { togglePreview() })
                    VStack(alignment: .leading, spacing: 4) {
                        Text(game.answerTitle).font(QS.text(22, weight: .black))
                            .lineLimit(3).minimumScaleFactor(0.7)
                            .fixedSize(horizontal: false, vertical: true)
                        if !game.answerDetail.isEmpty {
                            Text(game.answerDetail).font(QS.text(12, weight: .bold)).foregroundStyle(QS.paperSub).lineLimit(2)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .scaleEffect(appeared ? 1 : 0.94)
                .opacity(appeared ? 1 : 0)
            }
            .padding(.horizontal, 18).padding(.top, 16).padding(.bottom, 14)
            if let answerSong {
                QuizTicketNotch()
                Button {
                    AppAnalytics.tap("song_guess.answer_detail")
                    detail = .song(answerSong)
                } label: {
                    HStack {
                        Text("曲の詳細を見る").font(QS.text(15, weight: .bold))
                        Spacer()
                        Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold))
                    }
                    .foregroundStyle(QS.paperInk)
                    .padding(.horizontal, 18)
                    .frame(minHeight: 48)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.imasPress)
            }
        }
    }

    /// 回答の振り返り (遊んでいたときと同じ盤面。行をタップすると内訳が開く)。
    private var review: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("回答の盤面").font(QS.text(12, weight: .bold)).foregroundStyle(QS.dim)
            SongGuessBoard(rows: rows, opening: game?.opening, openId: $openRowId)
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
