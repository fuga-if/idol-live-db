import os
import PhotosUI
import SwiftUI

/// シートに渡す最初の発言 (`.sheet(item:)` 用)。空なら何も送らずに開く。
struct AssistantOrder: Identifiable {
    let id = UUID()
    let text: String
}

/// チャット。利用者の ChatGPT プランで、データベースを引いて答え、頼まれた操作を一覧にする。
///
/// 返事の事実はコアの読み取りツールで引いたもの。操作は、返事の下に「これからやること」として
/// 出て、利用者が選んで押すまで何も変わらない。一覧に出るのはコアが検査した操作だけ
/// (`domain::ai_actions`) で、サーバに届く操作・外す操作・前の中身を置き換える操作は初めは選ばれていない。
struct AssistantSheet: View {
    let initialOrder: String
    /// タブバーの行き先として出しているか (閉じるボタンを出さない)。
    var isTab = false

    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var turns: [Turn] = []
    /// ここまでの会話 (コアが組んだ input)。次の番にそのまま渡す。
    @State private var history: [String] = []
    @State private var path: [DetailDestination] = []
    /// チャットから開いた持ち物の画面 (直した P名刺もここで見せる)。
    @State private var screen: AssistantExecutor.Screen?
    @State private var runTask: Task<Void, Never>?
    /// いまの会話の id (端末に残すときの鍵)。新しい会話のたびに振り直す。
    @State private var sessionID = UUID().uuidString
    @State private var showsHistory = false
    /// 次の発言に添える画像。
    @State private var attachments: [UIImage] = []
    @State private var showsPhotoPicker = false
    @State private var pickedItems: [PhotosPickerItem] = []

    private var session: ChatGPTPlanSession { .shared }

    private struct Turn: Identifiable {
        let id = UUID()
        let order: String
        var images: [UIImage] = []
        /// 画像を添えなかった発言に、端末が付け直して送る直前の画像 (紙片には出さない)。
        /// 「さっきの画像で名刺を作って」と続けて頼めるようにする。
        var carried: [UIImage] = []
        var state: State

        /// この番で ChatGPT に送る画像 (操作が番号で指すのもこの並び)。
        var sent: [UIImage] { images.isEmpty ? carried : images }

        enum State {
            case running(label: String)
            case done(Review)
            case failed(String)
            /// 履歴から読み直した番。操作は見るだけ (実行できる形では残していない)。
            case restored(reply: String, actions: [ChatSavedAction], imageCount: UInt32)
        }
    }

    private enum Outcome {
        case done
        case failed(String)
    }

    /// 1 番ぶんの返事と一覧、その場の選択・実行の結果。
    private struct Review {
        var plan: AssistantPlan
        /// この番で描いてもらった画像 (会話には残さない)。
        var images: [UIImage] = []
        var selected: Set<Int>
        var outcomes: [Int: Outcome] = [:]
        var isExecuting = false

        var pending: [Int] { selected.filter { outcomes[$0] == nil }.sorted() }
    }

    private var isRunning: Bool {
        if case .running? = turns.last?.state { return true }
        return false
    }

    /// どれかの番が操作を実行している途中か (その間は会話を消させない)。
    private var isExecuting: Bool {
        turns.contains { turn in
            if case .done(let review) = turn.state { return review.isExecuting }
            return false
        }
    }

    private static let bottomID = "assistant.bottom"

    var body: some View {
        NavigationStack(path: $path) {
            ScrollViewReader { proxy in
                ImasPage {
                    content
                    Color.clear.frame(height: 1).id(Self.bottomID)
                }
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: turns.count) { scrollToBottom(proxy) }
                .onChange(of: isRunning) { scrollToBottom(proxy) }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if session.canUsePlan { composer }
            }
            .photosPicker(isPresented: $showsPhotoPicker, selection: $pickedItems,
                          maxSelectionCount: max(1, maxImages - attachments.count), matching: .images)
            .onChange(of: pickedItems) { _, items in loadPicked(items) }
            .navigationTitle(String(localized: L10n.Nav.destinationChat))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if session.canUsePlan {
                    ToolbarItemGroup(placement: .topBarLeading) {
                        Button {
                            AppAnalytics.tap("assistant.history")
                            showsHistory = true
                        } label: {
                            Image(systemName: "clock.arrow.circlepath")
                        }
                        .accessibilityLabel(String(localized: L10n.Assistant.historyTitle))
                        // 返事待ち・実行中は会話を替えられないので、開かせない。
                        .disabled(isRunning || isExecuting)
                        Button {
                            AppAnalytics.tap("assistant.new")
                            reset()
                        } label: {
                            Image(systemName: "square.and.pencil")
                        }
                        .accessibilityLabel(String(localized: L10n.Assistant.chatNew))
                        .disabled(turns.isEmpty || isRunning || isExecuting)
                    }
                }
                if !isTab {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            dismiss()
                        } label: {
                            Image(systemName: "xmark")
                        }
                        .accessibilityLabel(String(localized: L10n.Common.actionClose))
                    }
                }
            }
            .sheet(isPresented: $showsHistory) {
                ChatHistorySheet(currentID: sessionID, onOpen: { open($0) }, onDelete: { id in
                    if id == sessionID { reset() }
                })
            }
            .navigationDestination(item: $screen) { screen in
                AssistantScreenView(screen: screen)
            }
            .navigationDestination(for: DetailDestination.self) { dest in
                DetailContentView(destination: dest) { path.append($0) }
            }
        }
        .onAppear {
            guard turns.isEmpty, text.isEmpty, session.canUsePlan, assistantAccepts(order: initialOrder) else { return }
            send(initialOrder)
        }
        .onChange(of: text) { _, new in
            let limit = Int(assistantMaxOrderChars())
            if new.count > limit { text = String(new.prefix(limit)) }
        }
        // タブとして出しているときは、別のタブへ移っても返事を待ち続ける (戻ったら出ている)。
        // シートは閉じたら止める。
        .onDisappear { if !isTab { runTask?.cancel() } }
        .trackScreen("assistant")
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy) {
        withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo(Self.bottomID, anchor: .bottom) }
    }

    // MARK: - 中身

    @ViewBuilder
    private var content: some View {
        if !session.canUsePlan {
            ImasEmptyState(
                systemImage: "bubble.left.and.text.bubble.right",
                title: String(localized: L10n.Assistant.needConnectTitle),
                message: String(localized: L10n.Assistant.needConnectMessage)
            )
        } else if turns.isEmpty {
            examples
        } else {
            ForEach(turns) { turn in
                turnView(turn)
            }
        }
    }

    private var examples: some View {
        ImasSection(String(localized: L10n.Assistant.examples), style: .small) {
            ImasCardList(assistantExamples(), id: \.self) { example in
                Button {
                    AppAnalytics.tap("assistant.example")
                    send(example)
                } label: {
                    ImasNavRow(title: example, systemImage: "text.bubble", iconTone: .neutral, showsChevron: false)
                }
                .buttonStyle(.imasRow)
            }
            ImasNote(String(localized: L10n.Assistant.chatNote), systemImage: "hand.raised")
        }
    }

    @ViewBuilder
    private func turnView(_ turn: Turn) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.gap) {
            ImasChatBubble(turn.order, images: turn.images)

            switch turn.state {
            case .running(let label):
                ImasChatThinking(label)
            case .done(let review):
                reviewView(review, turnID: turn.id)
            case .restored(let reply, let actions, let imageCount):
                if imageCount > 0 {
                    ImasNote(String(localized: L10n.Assistant.chatImagesAttached(count: Int(imageCount))), systemImage: "photo")
                }
                restoredView(reply: reply, actions: actions)
            case .failed(let message):
                ImasNotice(kind: .error, title: String(localized: L10n.Assistant.chatFailed), message: message,
                           actionTitle: String(localized: L10n.Assistant.retry), action: { retry(turn) })
            }
        }
    }

    @ViewBuilder
    private func reviewView(_ review: Review, turnID: UUID) -> some View {
        let plan = review.plan
        if !plan.message.isEmpty {
            Text(Self.linkified(plan.message))
                .imasText(.body)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        ForEach(Array(review.images.enumerated()), id: \.offset) { _, image in
            ImasChatGeneratedImage(image: image)
        }
        if !plan.actions.isEmpty {
            ImasSection(String(localized: L10n.Assistant.actionsTitle), count: String(localized: L10n.Assistant.count(count: plan.actions.count)), style: .small) {
                ImasCardList(Array(plan.actions.enumerated()), id: \.offset) { index, item in
                    ImasSelectableRow(
                        title: item.title,
                        subtitle: item.target,
                        trailing: .value(trailingLabel(item, outcome: review.outcomes[index])),
                        isSelected: review.selected.contains(index),
                        isDisabled: review.isExecuting || review.outcomes[index] != nil
                    ) {
                        toggle(index, in: turnID)
                    }
                }
                if plan.actions.contains(where: { $0.reach == .shared }) {
                    ImasNote(String(localized: L10n.Assistant.actionsServerNote),
                             systemImage: "arrow.up.circle")
                }
                if plan.externalContent {
                    ImasNote(String(localized: L10n.Assistant.actionsExternalNote),
                             systemImage: "hand.raised")
                } else if plan.actions.contains(where: { !$0.preselected && $0.reach != .shared }) {
                    ImasNote(String(localized: L10n.Assistant.actionsUnselectedNote), systemImage: "hand.raised")
                }
                ForEach(failures(review), id: \.self) { message in
                    ImasNote(message, systemImage: "exclamationmark.triangle")
                }
                if review.isExecuting {
                    ImasInlineLoading(tint: DS.sys).frame(maxWidth: .infinity)
                } else if !review.pending.isEmpty {
                    ImasButton(title: String(localized: L10n.Assistant.actionsRun(count: review.pending.count)), systemImage: "checkmark",
                               role: .primary, size: .medium) { execute(turnID) }
                }
            }
        }
        if plan.rejected > 0 {
            ImasNote(String(localized: L10n.Assistant.actionsRejected(count: Int(plan.rejected))), systemImage: "exclamationmark.circle")
        }
    }

    /// 履歴から読み直した番。返事と、そのとき頼んだことの記録。
    @ViewBuilder
    private func restoredView(reply: String, actions: [ChatSavedAction]) -> some View {
        if !reply.isEmpty {
            Text(Self.linkified(reply))
                .imasText(.body)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        if !actions.isEmpty {
            ImasSection(String(localized: L10n.Assistant.actionsPast), count: String(localized: L10n.Assistant.count(count: actions.count)), style: .small) {
                ImasCardList(Array(actions.enumerated()), id: \.offset) { _, action in
                    ImasRow(title: action.title, subtitle: action.target,
                            trailing: .value(action.done ? String(localized: L10n.Assistant.actionsDone) : String(localized: L10n.Assistant.actionsNotRun)), density: .compact)
                }
                if actions.contains(where: { !$0.done }) {
                    ImasNote(String(localized: L10n.Assistant.actionsPastNote), systemImage: "hand.raised")
                }
            }
        }
    }

    private var composer: some View {
        ImasChatComposer(
            prompt: String(localized: L10n.Assistant.chatPrompt),
            text: $text,
            attachments: attachments,
            onRemoveAttachment: { index in
                if attachments.indices.contains(index) { attachments.remove(at: index) }
            },
            canSend: canSend,
            isRunning: isRunning,
            onSend: { send(text) },
            onStop: { cancel() }
        ) {
            Menu {
                Button {
                    AppAnalytics.tap("assistant.attach_photo")
                    showsPhotoPicker = true
                } label: {
                    Label(String(localized: L10n.Assistant.attachPhoto), systemImage: "photo.on.rectangle")
                }
                Button {
                    AppAnalytics.tap("assistant.attach_paste")
                    pasteImages()
                } label: {
                    Label(String(localized: L10n.Assistant.attachPaste), systemImage: "doc.on.clipboard")
                }
            } label: {
                ImasChatAccessoryLabel(systemImage: "plus")
            }
            .disabled(attachments.count >= maxImages)
            .accessibilityLabel(String(localized: L10n.Assistant.attachA11y))
        }
    }

    private var maxImages: Int { Int(assistantMaxImages()) }

    private func loadPicked(_ items: [PhotosPickerItem]) {
        guard !items.isEmpty else { return }
        pickedItems = []
        Task {
            for item in items {
                guard attachments.count < maxImages,
                      let data = try? await item.loadTransferable(type: Data.self),
                      let image = UIImage(data: data) else { continue }
                attachments.append(await Self.shrunk(image))
            }
        }
    }

    /// クリップボードの画像を添える (スクリーンショットをコピーして貼る流れ)。
    private func pasteImages() {
        let images = (UIPasteboard.general.images ?? []).prefix(max(0, maxImages - attachments.count))
        Task {
            for image in images { attachments.append(await Self.shrunk(image)) }
        }
    }

    /// 手元に持つ画像は、送る大きさ (長辺 2048) まで縮めておく。原寸の写真を番ごとに持ち続けると、
    /// 数枚でメモリを使い切る。
    private static func shrunk(_ image: UIImage) async -> UIImage {
        let longest = max(image.size.width, image.size.height) * image.scale
        guard longest > 2048 else { return image }
        let ratio = 2048 / longest
        let size = CGSize(width: image.size.width * image.scale * ratio, height: image.size.height * image.scale * ratio)
        return await image.byPreparingThumbnail(ofSize: size) ?? image
    }

    private var canSend: Bool {
        !isRunning && assistantAcceptsMessage(order: text, imageCount: UInt32(attachments.count))
    }

    /// 返事の中の URL を押せるようにする (Web や X の出どころ)。
    private static func linkified(_ text: String) -> AttributedString {
        var out = AttributedString(text)
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return out }
        for match in detector.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
            guard let url = match.url, url.scheme == "https" || url.scheme == "http",
                  let range = Range(match.range, in: text),
                  let lower = AttributedString.Index(range.lowerBound, within: out),
                  let upper = AttributedString.Index(range.upperBound, within: out) else { continue }
            out[lower..<upper].link = url
            out[lower..<upper].underlineStyle = .single
        }
        return out
    }

    private func trailingLabel(_ item: AiPlannedAction, outcome: Outcome?) -> String {
        switch outcome {
        case .done?: return String(localized: L10n.Assistant.actionsDone)
        case .failed?: return String(localized: L10n.Assistant.actionsFailed)
        case nil:
            switch item.reach {
            case .device: return String(localized: L10n.Assistant.actionsReachDevice)
            case .shared: return String(localized: L10n.Assistant.actionsReachServer)
            case .screen: return String(localized: L10n.Assistant.actionsReachScreen)
            }
        }
    }

    private func failures(_ review: Review) -> [String] {
        review.outcomes.keys.sorted().compactMap { index in
            guard case .failed(let message)? = review.outcomes[index] else { return nil }
            return "\(review.plan.actions[index].title): \(message)"
        }
    }

    // MARK: - 処理

    private func send(_ order: String) {
        let images = attachments
        guard session.canUsePlan, !isRunning,
              assistantAcceptsMessage(order: order, imageCount: UInt32(images.count)) else { return }
        AppAnalytics.tap(images.isEmpty ? "assistant.send" : "assistant.send_with_image")
        text = ""
        attachments = []
        // 画像を添えていなければ、直前に添えた画像を付け直す (会話には画像を持ち越していないため)。
        let carried = images.isEmpty ? (turns.last { !$0.sent.isEmpty }?.sent ?? []) : []
        let turn = Turn(order: order.trimmingCharacters(in: .whitespacesAndNewlines), images: images,
                        carried: carried, state: .running(label: String(localized: L10n.Assistant.chatThinking)))
        turns.append(turn)
        start(turn)
    }

    private func retry(_ turn: Turn) {
        guard !isRunning, turns.last?.id == turn.id else { return }
        update(turn.id) { $0.state = .running(label: String(localized: L10n.Assistant.chatThinking)) }
        start(turn)
    }

    private func start(_ turn: Turn) {
        runTask?.cancel()
        let before = history
        runTask = Task {
            do {
                let outcome = try await AssistantRunner.run(history: before, order: turn.order, images: turn.sent) { label in
                    update(turn.id) { $0.state = .running(label: label) }
                }
                let plan = outcome.plan
                if Task.isCancelled { return }
                history = plan.history
                // 初めから選んでおくかはコアが決める (サーバに届く・外す・置き換える操作は選ばない)。
                let selected = Set(plan.actions.indices.filter { plan.actions[$0].preselected })
                update(turn.id) { $0.state = .done(Review(plan: plan, images: outcome.images, selected: selected)) }
                persist()
            } catch is CancellationError {
                abandon(turn.id)
            } catch {
                if Task.isCancelled {
                    abandon(turn.id)
                    return
                }
                Logger.database.error("assistant_failed: \(error.localizedDescription)")
                update(turn.id) { $0.state = .failed(error.localizedDescription) }
            }
        }
    }

    /// 止まった番が「考えています…」のまま残らないようにする。`cancel()` が先に片付けていれば何もしない。
    private func abandon(_ id: UUID) {
        guard let index = turns.firstIndex(where: { $0.id == id }), case .running = turns[index].state else { return }
        let turn = turns.remove(at: index)
        if text.isEmpty { text = turn.order }
        if attachments.isEmpty { attachments = turn.images }
    }

    /// 考えている途中の番をやめる。発言は入力欄に戻す。
    private func cancel() {
        runTask?.cancel()
        runTask = nil
        guard isRunning, let last = turns.popLast() else { return }
        text = last.order
        attachments = last.images
    }

    private func reset() {
        runTask?.cancel()
        runTask = nil
        turns = []
        history = []
        attachments = []
        sessionID = UUID().uuidString
    }

    // MARK: - 履歴

    /// いまの会話を端末に残す。返事まで終わった番だけ (途中・失敗の番は残さない)。
    private func persist() {
        let saved: [ChatSavedTurn] = turns.compactMap { turn in
            switch turn.state {
            case .done(let review):
                let actions = review.plan.actions.enumerated().map { index, item in
                    var done = false
                    if case .done? = review.outcomes[index] { done = true }
                    return ChatSavedAction(title: item.title, target: item.target, done: done)
                }
                return ChatSavedTurn(order: turn.order, imageCount: UInt32(turn.images.count),
                                     reply: review.plan.message, actions: actions)
            case .restored(let reply, let actions, let imageCount):
                return ChatSavedTurn(order: turn.order, imageCount: imageCount, reply: reply, actions: actions)
            case .running, .failed:
                return nil
            }
        }
        guard let first = saved.first else { return }
        let session = ChatSession(
            id: sessionID, title: chatSessionTitle(firstOrder: first.order),
            updatedAt: Int64(Date().timeIntervalSince1970), history: history, turns: saved
        )
        Task.detached(priority: .utility) { ChatSessionStore.save(session) }
    }

    /// 履歴の会話を開いて、続きから話せるようにする。
    private func open(_ id: String) {
        guard !isRunning, !isExecuting else { return }
        Task {
            guard let saved = await Task.detached(priority: .userInitiated, operation: { ChatSessionStore.load(id) }).value,
                  !isRunning, !isExecuting else { return }
            runTask?.cancel()
            runTask = nil
            sessionID = saved.id
            history = saved.history
            attachments = []
            turns = saved.turns.map {
                Turn(order: $0.order, state: .restored(reply: $0.reply, actions: $0.actions, imageCount: $0.imageCount))
            }
        }
    }

    private func update(_ id: UUID, _ change: (inout Turn) -> Void) {
        guard let index = turns.firstIndex(where: { $0.id == id }) else { return }
        change(&turns[index])
    }

    private func review(_ id: UUID) -> Review? {
        guard case .done(let review)? = turns.first(where: { $0.id == id })?.state else { return nil }
        return review
    }

    private func toggle(_ index: Int, in turnID: UUID) {
        guard var review = review(turnID), !review.isExecuting, review.outcomes[index] == nil else { return }
        if review.selected.contains(index) {
            review.selected.remove(index)
        } else {
            review.selected.insert(index)
        }
        update(turnID) { $0.state = .done(review) }
    }

    /// 選んだ操作を上から順に 1 件ずつ実行する。1 件の失敗で残りを止めない。
    private func execute(_ turnID: UUID) {
        guard var review = review(turnID), !review.isExecuting else { return }
        let targets = review.pending
        guard !targets.isEmpty else { return }
        AppAnalytics.tap("assistant.execute")
        review.isExecuting = true
        update(turnID) { $0.state = .done(review) }
        // 名刺の写真・素材は、この番の発言に添えた画像から取る。
        let attached = turns.first { $0.id == turnID }?.sent ?? []
        Task {
            var opened: AssistantExecutor.Opened?
            for index in targets {
                do {
                    let result = try await AssistantExecutor.perform(review.plan.actions[index].action, images: attached,
                                                                     generated: review.images)
                    opened = opened ?? result
                    review.outcomes[index] = .done
                } catch {
                    Logger.database.error("assistant_action_failed: \(error.localizedDescription)")
                    review.outcomes[index] = .failed(error.localizedDescription)
                }
                update(turnID) { $0.state = .done(review) }
            }
            review.isExecuting = false
            update(turnID) { $0.state = .done(review) }
            persist()
            switch opened {
            case .detail(let destination)?: path.append(destination)
            // 一覧のタブへ移ったので、上に被さっているこのシートは閉じる。
            case .list?: dismiss()
            case .screen(let opened)?: screen = opened
            case nil: break
            }
        }
    }
}

/// チャットから開く持ち物の画面。中身はプロデュースタブから開くものと同じ。
private struct AssistantScreenView: View {
    let screen: AssistantExecutor.Screen

    var body: some View {
        switch screen {
        case .producerCard: MyProducerCardView()
        case .cardCase: CardCaseView()
        case .ledger: LedgerView().environment(AppDatabase.shared)
        case .playlists: PlaylistsView().environment(AppDatabase.shared)
        case .mastery: MasteryView().environment(AppDatabase.shared)
        case .favorites: FavoritesListView().environment(AppDatabase.shared)
        case .myPredictions: MyPredictionsView().environment(AppDatabase.shared)
        case .myVotes: MyVotesView().environment(AppDatabase.shared)
        case .myContributions: MyContributionsView()
        }
    }
}
