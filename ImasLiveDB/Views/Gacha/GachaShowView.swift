import SwiftUI

/// 称号ガチャの演出 → めくる → 結果 (1 回・10 回)。
///
/// 流れ (キャンバス「演出の絵コンテ」):
/// 1. 会場を回る → 2. タップで開演 (文字の色が合図) → 3. ステージに 3 回寄る (寄るたびに色が上がる)
/// → プチュン → 当たりの色 (UR はその前にブランドの小ネタ) → 4. アイドルならモニターにシルエット・
/// ペンライトがその子の色・曲がソロ曲に → 5. 引いた数の光の柱 → めくって結果へ。
///
/// 時間割はコア (`gacha_effect_plan`)。ここは時間割どおりに会場の状態を書き換えるだけ。
struct GachaShowView: View {
    let request: GachaShowRequest
    let brand: String?
    /// 閉じる。続けて引くならそのボタンを渡す。
    let onClose: (GachaDrawButton?) -> Void

    private enum Phase { case tour, running, pillars, result }

    @State private var store = GachaStore.shared
    @State private var phase: Phase = .tour
    @State private var venue = GachaVenueState()
    @State private var pillars: [ImasGachaPillarState] = []
    @State private var revealed: [Int: GachaRarity] = [:]
    @State private var lastRevealed: Int?
    @State private var details: [String: String] = [:]
    @State private var idolLabels: [String: String] = [:]
    @State private var previewSong: Song?
    @State private var runTask: Task<Void, Never>?
    @State private var music = MusicKitService.shared
    @State private var showTitles = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var items: [GachaDrawnItem] { request.response.items }
    private var plan: GachaEffectPlan {
        let e = request.response.effect
        return gachaEffectPlan(effect: GachaEffectInput(cue: e.cue, closeups: e.closeups, puchun: e.puchun, urBrand: e.urBrand),
                               items: items.map(\.coreInput))
    }
    private var cue: GachaStage { plan.cue }

    var body: some View {
        NavigationStack {
            ZStack {
                QS.bg.ignoresSafeArea()
                switch phase {
                case .tour, .running, .pillars:
                    stage
                case .result:
                    result
                }
            }
            .navigationDestination(isPresented: $showTitles) { GachaTitlesView() }
            .toolbar(.hidden, for: .navigationBar)
        }
        .task { await prepare() }
        .onDisappear {
            runTask?.cancel()
            stopPreview()
            GachaSoundPlayer.shared.stopAll()
        }
    }

    // MARK: - 会場

    private var stage: some View {
        ZStack {
            ImasGachaVenue(state: venue, pillars: pillars, onTapPillar: tapPillar)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { if phase == .tour { start() } }
            VStack {
                HStack {
                    QuizStageRoundButton(systemImage: "xmark", label: String(localized: L10n.Common.actionClose)) { close(nil) }
                    Spacer()
                    Text(items.count == 1 ? String(localized: L10n.Gacha.title) : "\(items.count) DRAW").font(QS.mono(12)).tracking(1.4)
                        .foregroundStyle(QS.dim)
                    Spacer()
                    Button(String(localized: L10n.Gacha.showSkip)) { skip() }
                        .font(QS.text(14, weight: .bold)).foregroundStyle(QS.dim)
                        .frame(minWidth: 44, minHeight: 44)
                        .opacity(phase == .result ? 0 : 1)
                }
                .padding(.horizontal, DS.sp5)
                Spacer()
                if phase == .tour {
                    ImasGachaCueText(text: String(localized: L10n.Gacha.showTapToStart), cue: cue)
                        .padding(.bottom, DS.sp9)
                        .allowsHitTesting(false)
                }
                if phase == .pillars {
                    if let i = lastRevealed, let r = revealed[i] {
                        ImasGachaResultRow(model: model(items[i], rarity: r))
                            .padding(.horizontal, DS.sp6)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                            .id(i)
                    }
                    QuizStagePrimaryButton(title: items.count == 1 ? String(localized: L10n.Gacha.showFlip) : String(localized: L10n.Gacha.showFlipCount(count: items.count))) {
                        Task { await flipAll() }
                    }
                    .padding(.horizontal, DS.sp6).padding(.bottom, DS.sp5)
                }
            }
        }
    }

    private var tapPillar: ((Int) -> Void)? {
        guard phase == .pillars else { return nil }
        return { i in Task { await flip(i) } }
    }

    // MARK: - 結果

    @ViewBuilder
    private var result: some View {
        VStack(spacing: DS.sp5) {
            HStack {
                QuizStageRoundButton(systemImage: "xmark", label: String(localized: L10n.Common.actionClose)) { close(nil) }
                Spacer()
                Text(String(localized: L10n.Gacha.title)).font(QS.text(15, weight: .bold)).foregroundStyle(QS.ink)
                Spacer()
                Color.clear.frame(width: 44, height: 44)
            }
            if items.count == 1, let item = items.first {
                Spacer(minLength: 0)
                ImasGachaStickRow(color: GachaInk.hex(item.color, QS.ink))
                ImasGachaResultTicket(model: model(item, rarity: rarity(item))) {
                    if let song = previewSong, let url = song.previewUrl.flatMap(URL.init(string:)) {
                        ImasGachaPreviewBar(title: song.title, isPlaying: music.isPlaying(songId: song.id)) {
                            music.togglePreview(url: url, songId: song.id, countsAsPlay: false)
                        }
                    }
                } onWear: {
                    Task { await store.wear(item.ownedTitle) }
                }
                .environment(\.colorScheme, .light)
                Spacer(minLength: 0)
            } else {
                ScrollView {
                    VStack(spacing: DS.sp3) {
                        ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                            ImasGachaResultRow(model: model(item, rarity: rarity(item)))
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
            footer
        }
        .padding(.horizontal, DS.sp6)
        .padding(.bottom, DS.sp3)
        .foregroundStyle(QS.ink)
    }

    private var footer: some View {
        let buttons = store.drawButtons(brandSelected: brand != nil)
        let again = buttons.first { Int($0.count) == items.count }
        return VStack(spacing: DS.sp3) {
            HStack(spacing: DS.sp4) {
                if items.count == 1, let again {
                    ImasGachaDrawButtons(buttons: [again], surface: .stage, again: true) { close($0) }
                }
                QuizStageSecondaryButton(title: String(localized: L10n.Gacha.showSeeTitles)) { stopPreview(); showTitles = true }
                if items.count != 1, let again {
                    ImasGachaDrawButtons(buttons: [again], surface: .stage, again: true) { close($0) }
                }
            }
            Text(items.count == 1 ? String(localized: L10n.Gacha.showBalanceOne(count: request.response.draw.balance)) : String(localized: L10n.Gacha.showBalanceMany(count: request.response.draw.balance)))
                .font(QS.text(12)).foregroundStyle(QS.dim)
            if store.isWorn(items[0].ownedTitle), items.count == 1 {
                Text(String(localized: L10n.Gacha.showWorn)).font(QS.text(12, weight: .bold)).foregroundStyle(QS.ink)
            }
        }
    }

    // MARK: - 札

    private func rarity(_ item: GachaDrawnItem) -> GachaRarity { gachaParseRarity(rarity: item.rarity) ?? .n }

    private func model(_ item: GachaDrawnItem, rarity: GachaRarity) -> ImasGachaTicketModel {
        ImasGachaTicketModel(
            rarity: rarity, kindTag: gachaKindTag(kind: item.kind), title: item.title,
            detail: details["\(item.kind):\(item.id)"] ?? item.brand,
            color: item.color, brandColor: BrandColors.hex(for: item.brandId),
            isNew: item.isNew, dupBadge: gachaDupBadge(count: UInt32(clamping: item.count)),
            avatarLabel: item.kind == "idol" ? (idolLabels[item.id] ?? String(item.title.prefix(2))) : nil)
    }

    // MARK: - 進め方

    private func prepare() async {
        let reading = AppContainer.shared.gachaReading
        for item in items {
            if let d = try? await reading.itemDetail(kind: item.kind, id: item.id) { details["\(item.kind):\(item.id)"] = d }
            if item.kind == "idol", let idol = try? await AppContainer.shared.idolReading.idol(id: item.id) {
                idolLabels[item.id] = idol.shortName
            }
        }
        if items.count == 1, let item = items.first {
            let songId = item.kind == "song" ? item.id : item.previewSongId
            if let songId { previewSong = try? await AppContainer.shared.songReading.song(id: songId) }
        }
        #if DEBUG
        switch GachaDemo.step {
        case "result": phase = .result; return
        case "auto":
            try? await Task.sleep(for: .seconds(1.2))
            start(); return
        default: break
        }
        #endif
        // 1. 会場を回る (タップの前)。
        venue.penlights = [GachaInk.unlit]
        if reduceMotion {
            venue.pan = 0
        } else {
            venue.pan = -1
            withAnimation(.easeInOut(duration: Double(plan.tourMs) / 1000)) { venue.pan = 0 }
        }
    }

    private func start() {
        guard phase == .tour else { return }
        phase = .running
        GachaSoundPlayer.shared.play(.open)
        let plan = self.plan
        runTask = Task { @MainActor in
            let t0 = Date()
            for step in plan.steps {
                let wait = Double(step.startMs) / 1000 - Date().timeIntervalSince(t0)
                if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
                if Task.isCancelled { return }
                apply(step)
            }
            try? await Task.sleep(for: .seconds(max(0, Double(plan.totalMs) / 1000 - Date().timeIntervalSince(t0))))
            if Task.isCancelled { return }
            phase = .pillars
        }
    }

    private func animate(_ seconds: Double, _ body: () -> Void) {
        if reduceMotion { body() } else { withAnimation(.easeInOut(duration: seconds), body) }
    }

    /// 少し後に状態を変える (小ネタの中の段取り)。
    private func later(_ seconds: Double, _ body: @escaping @MainActor () -> Void) {
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(seconds))
            if runTask?.isCancelled == false { body() }
        }
    }

    private func apply(_ step: GachaEffectStep) {
        let sec = Double(step.durationMs) / 1000
        switch step.kind {
        case .closeup(let index, let stage):
            GachaSoundPlayer.shared.play(.closeup)
            let colors = GachaInk.stage(stage)
            animate(sec * 0.7) {
                venue.zoom = Int(index)
                venue.stageLight = colors
                venue.penlights = colors
            }
        case .puchun:
            puchun()
        case .egg(let egg):
            puchun()
            later(0.3) { playEgg(egg, seconds: sec - 0.3) }
        case .hit(let stage, let isUr):
            GachaSoundPlayer.shared.play(stage == .rainbow ? .hitRainbow : .hit)
            let colors = GachaInk.stage(stage)
            venue.blackout = false
            venue.puchunLine = nil
            animate(0.3) {
                venue.curtain = nil
                venue.waveColors = []
                venue.penlightWave = 0
                venue.monitor = .blank
                venue.penlights = isUr ? GachaInk.rainbow.shuffled() : colors
                venue.stageLight = colors
                venue.zoom = 3
            }
        case .spotlight(let color, _):
            let c = GachaInk.hex(color, GachaInk.lampWhite)
            animate(0.5) {
                venue.monitor = .silhouette(c)
                venue.penlights = [c]
                venue.stageLight = [c]
            }
            if let song = previewSong, items.count == 1, let url = song.previewUrl.flatMap(URL.init(string:)),
               !music.isPlaying(songId: song.id) {
                music.togglePreview(url: url, songId: song.id, countsAsPlay: false)
            }
        case .pillars:
            GachaSoundPlayer.shared.play(.pillar)
            pillars = plan.pillars.map { p in
                ImasGachaPillarState(colors: GachaInk.pillar(p.to), fromColors: p.from.map(GachaInk.pillar))
            }
            animate(0.2) { venue.zoom = 0 }
            animate(sec * 0.8) {
                for i in pillars.indices { pillars[i].rise = 1 }
            }
        }
    }

    private func puchun() {
        GachaSoundPlayer.shared.play(.puchun)
        venue.blackout = true
        venue.puchunLine = 0
        animate(0.3) { venue.puchunLine = 1 }
        later(0.32) { venue.puchunLine = nil }
    }

    private func playEgg(_ egg: GachaUrEgg, seconds: Double) {
        switch egg {
        case .million:
            // 開演ブザーが鳴りながら赤い幕が上がる。すき間から黄色の明かり。
            GachaSoundPlayer.shared.play(.eggMillion)
            venue.blackout = false
            venue.penlights = [GachaInk.unlit]
            venue.stageLight = nil
            venue.curtain = 0
            animate(seconds * 0.6) { venue.curtain = 1 }
            later(seconds * 0.55) { animate(0.3) { venue.stageLight = [GachaInk.theaterYellow] } }
        case .cinderella:
            // 吊りモニターの時計が 12 時で重なって鐘 12 回 → ガラスの靴が片方光る。
            venue.blackout = false
            venue.penlights = [GachaInk.unlit]
            venue.stageLight = nil
            venue.monitor = .clock(0)
            animate(0.5) { venue.monitor = .clock(1) }
            later(0.5) { GachaSoundPlayer.shared.play(.eggCinderellaBell) }
            later(min(1.3, seconds * 0.75)) {
                GachaSoundPlayer.shared.play(.eggCinderellaGlass)
                animate(0.2) { venue.monitor = .glassShoe }
            }
        case .gakuen:
            // 暗いままチャイムの音だけ (絵は変えない)。
            GachaSoundPlayer.shared.play(.eggGakuen)
        case .as765:
            // 客席のペンライトが端から 13 人の色に変わる。
            GachaSoundPlayer.shared.play(.egg765)
            venue.blackout = false
            venue.penlights = [GachaInk.unlit]
            venue.stageLight = nil
            venue.waveColors = gachaAs765Colors().map { GachaInk.hex($0, GachaInk.lampWhite) }
            venue.penlightWave = 0
            animate(seconds * 0.6) { venue.penlightWave = 1 }
        case .shinyColors:
            // モニターの下から白い羽が舞い上がり、青空に抜ける。
            GachaSoundPlayer.shared.play(.eggShinyColors)
            venue.blackout = false
            venue.penlights = [GachaInk.unlit]
            venue.stageLight = nil
            venue.monitor = .feathers(0, sky: false)
            animate(seconds * 0.5) { venue.monitor = .feathers(1, sky: false) }
            later(seconds * 0.5) { animate(0.4) { venue.monitor = .feathers(1, sky: true) } }
        }
    }

    /// 1 本めくる (from があれば 1 つ下で見せてから上げる)。
    private func flip(_ i: Int) async {
        guard phase == .pillars, pillars.indices.contains(i), !pillars[i].flipped else { return }
        let seq = gachaRevealSequence(rarity: items[i].rarity, from: items[i].from)
        GachaSoundPlayer.shared.play(.flip)
        withAnimation(.easeOut(duration: 0.2)) {
            revealed[i] = seq.first
            lastRevealed = i
        }
        if seq.count > 1 {
            try? await Task.sleep(for: .seconds(0.45))
            GachaSoundPlayer.shared.play(.promote)
            animate(0.4) {
                pillars[i].promote = 1
                revealed[i] = seq.last
            }
            try? await Task.sleep(for: .seconds(0.4))
        }
        pillars[i].flipped = true
        if pillars.allSatisfy(\.flipped) {
            try? await Task.sleep(for: .seconds(0.7))
            showResult()
        }
    }

    private func flipAll() async {
        for i in pillars.indices where !pillars[i].flipped {
            await flip(i)
            try? await Task.sleep(for: .seconds(0.12))
        }
    }

    private func skip() {
        runTask?.cancel()
        showResult()
    }

    private func showResult() {
        guard phase != .result else { return }
        venue.blackout = false
        withAnimation(.easeOut(duration: 0.3)) { phase = .result }
    }

    private func stopPreview() {
        if let s = previewSong, music.isPlaying(songId: s.id) { music.stop() }
    }

    private func close(_ next: GachaDrawButton?) {
        runTask?.cancel()
        stopPreview()
        onClose(next)
    }
}
