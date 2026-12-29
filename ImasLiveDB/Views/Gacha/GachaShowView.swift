import SwiftUI

/// 称号ガチャの演出 → 1 枚ずつ → リザルト (1 回・10 回)。
///
/// 時間割・光の色・鳴らす音・タップの受け方はコア (`GachaShowScript`)。ここは場面を進めて重ねるだけ。
/// 場面を変えるのは `enter` だけ。変えるたびに、前の場面の予約と音を必ず止める。
struct GachaShowView: View {
    let request: GachaShowRequest
    let brand: String?
    /// 閉じる。続けて引くならそのボタンを渡す。
    let onClose: (GachaDrawButton?) -> Void

    private enum Phase: Equatable {
        case waiting, venue, card(Int), result
    }

    private let script: GachaShowScript
    private let plan: GachaShowPlan

    @State private var store = GachaStore.shared
    @State private var phase: Phase = .waiting
    /// リザルトに入る直前までモニターに出ていた札。会場から飛ばしたときは無い。
    @State private var shownCard: Int?
    /// 今の場面が始まった時刻。タップで出し切るときは、ここを早める。
    @State private var since = Date()
    /// 明かりの揺れの基準。
    @State private var opened = Date()
    @State private var renderer: GachaVenueRenderer?
    @State private var timeline: Task<Void, Never>?
    @State private var arts: [Int: ImasGachaArt] = [:]
    @State private var destinations: [Int: DetailDestination] = [:]
    @State private var details: [String: String] = [:]
    @State private var previewSong: Song?
    @State private var music = MusicKitService.shared
    @State private var path: [Route] = []
    @State private var showsPick = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Route: Hashable {
        case titles
        case detail(DetailDestination)
    }

    init(request: GachaShowRequest, brand: String?, onClose: @escaping (GachaDrawButton?) -> Void) {
        self.request = request
        self.brand = brand
        self.onClose = onClose
        let e = request.response.effect
        let s = GachaShowScript(effect: GachaEffectInput(cue: e.cue, closeups: e.closeups, puchun: e.puchun),
                                items: request.response.items.map(\.coreInput))
        script = s
        plan = s.plan()
    }

    private var items: [GachaDrawnItem] { request.response.items }
    private var hasPicks: Bool { items.contains { i in store.picks.contains { $0.id == i.pickId } } }
    private var isSingle: Bool { items.count == 1 }
    private var top: Int { Int(plan.topIndex) }

    var body: some View {
        NavigationStack(path: $path) {
            GeometryReader { geo in
                let inset = geo.safeAreaInsets
                // 会場は画面の端まで描くので、安全域も足した大きさで置く。
                let stage = Stage(size: CGSize(width: geo.size.width + inset.leading + inset.trailing, height: geo.size.height + inset.top + inset.bottom),
                                  insets: inset, single: isSingle)
                ZStack {
                    QS.bg
                    if let renderer {
                        GachaVenueView(renderer: renderer)
                            .onAppear { renderer.layers = { layers(stage) } }
                            .onChange(of: geo.size) { renderer.layers = { layers(stage) } }
                            .accessibilityHidden(true)
                    }
                    switch phase {
                    case .waiting, .venue: venueOverlay(stage)
                    case .card(let i): cardOverlay(i, stage)
                    case .result: result(stage)
                    }
                }
                .ignoresSafeArea()
            }
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .titles: GachaTitlesView().toolbar(.visible, for: .navigationBar)
                case .detail(let d):
                    DetailContentView(destination: d) { path.append(.detail($0)) }.toolbar(.visible, for: .navigationBar)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .sheet(isPresented: $showsPick) { GachaPickView() }
        .task { await prepare() }
        .onDisappear {
            timeline?.cancel()
            renderer?.stop()
            stopPreview()
            GachaSoundPlayer.shared.stopAll()
        }
    }

    // MARK: - 位置

    /// 絵と札の置き場所。見本の画面 (393×852) を基準に、画面へ合わせて拡大する。
    private struct Stage {
        let size: CGSize
        let insets: EdgeInsets
        let single: Bool
        /// 会場の動画 1 コマの大きさ (見本の画面の横幅いっぱい)。
        private static let picture = CGSize(width: 393, height: 393 * 2340.0 / 1080)

        /// 横長や低い画面。モニターの下に一覧を置く高さが無い。
        var isShort: Bool { size.height < size.width * 1.25 }
        private var scale: CGFloat { max(min(size.width / 393, size.height / (isShort ? 300 : 852)), size.width / 540) }

        /// 会場の動画: 画面いっぱい。
        var clip: CGRect {
            let k = max(size.width / Self.picture.width, size.height / Self.picture.height)
            let s = CGSize(width: Self.picture.width * k, height: Self.picture.height * k)
            return CGRect(x: (size.width - s.width) / 2, y: (size.height - s.height) / 2, width: s.width, height: s.height)
        }

        /// 1 枚ずつの場面 (settle 0) からリザルト (settle 1) への寄り。1080 幅の絵の中の倍率と、ずれ。
        func board(settle u: Double) -> CGRect {
            let zoom = single ? 0.52 : 0.52 - 0.06 * u
            let y = single ? -216 : -144 - 128 * u
            let c = scale
            let w = 1080 * zoom * c, h = 2340 * zoom * c
            // モニターの中心 (絵の 0.4995 の所) を画面の横の真ん中へ。
            let top = isShort ? size.height * 0.55 - 997 * zoom * c : y * c
            return CGRect(x: size.width / 2 - 538 * zoom * c, y: top, width: w, height: h)
        }

        /// 吊りモニターの 4 隅へ札を貼る変形。
        func monitor(settle: Double) -> ProjectionTransform {
            let r = board(settle: settle), k = r.width / 1080
            let q = [(212.0, 803.0), (864, 832), (880, 1184), (195, 1171)].map { CGPoint(x: r.minX + $0.0 * k, y: r.minY + $0.1 * k) }
            return GachaQuad.transform(from: ImasGachaBoard.size, to: q)
        }

        /// 見本の画面の高さ y が、この画面でどこか。
        func y(_ v: CGFloat) -> CGFloat { v * scale }
        var headerTop: CGFloat { max(insets.top, 8) }
    }

    private func elapsed(_ now: Date = Date()) -> UInt32 { UInt32(clamping: Int(now.timeIntervalSince(since) * 1000)) }

    /// 今の時刻に描く会場。
    private func layers(_ stage: Stage) -> [GachaVenueLayer] {
        let ms = elapsed(), clock = UInt32(clamping: Int(Date().timeIntervalSince(opened) * 1000))
        switch phase {
        case .waiting:
            return [GachaVenueLayer(source: .clip, light: script.waitingLight(ms: reduceMotion ? 1000 : ms), rect: stage.clip)]
        case .venue:
            return [GachaVenueLayer(source: .clip, light: script.venueLight(ms: ms), rect: stage.clip)]
        case .card(let i):
            let still = script.cardLight(index: UInt32(i), ms: ms, clockMs: reduceMotion ? 0 : clock)
            let u = i == 0 ? ImasGachaBoard.ease(Double(ms) / 300) : 1
            let board = GachaVenueLayer(source: .still, light: still, rect: stage.board(settle: 0), opacity: u)
            guard u < 1, !reduceMotion else { return [board] }
            return [GachaVenueLayer(source: .clip, light: script.venueLight(ms: plan.venueMs), rect: stage.clip), board]
        case .result:
            return [GachaVenueLayer(source: .still, light: script.resultLight(ms: ms, clockMs: reduceMotion ? 0 : clock),
                                    rect: stage.board(settle: settle(ms)))]
        }
    }

    private func settle(_ ms: UInt32) -> Double { reduceMotion ? 1 : ImasGachaBoard.ease(Double(ms) / 400) }

    // MARK: - 会場

    private func venueOverlay(_ stage: Stage) -> some View {
        ZStack {
            tapArea(String(localized: L10n.Gacha.showTapToStart)) { tap() }
            VStack {
                header(isSingle ? String(localized: L10n.Gacha.title) : "\(items.count) DRAW", stage: stage)
                Spacer()
                if phase == .waiting {
                    ImasGachaCueText(text: String(localized: L10n.Gacha.showTapToStart), cue: plan.cue)
                        .padding(.bottom, max(stage.insets.bottom, DS.sp6) + DS.sp9)
                        .allowsHitTesting(false).accessibilityHidden(true)
                        .transition(.opacity)
                }
            }
        }
    }

    private func tapArea(_ label: String, action: @escaping () -> Void) -> some View {
        Color.clear.contentShape(Rectangle()).onTapGesture(perform: action)
            .accessibilityElement().accessibilityLabel(label).accessibilityAddTraits(.isButton)
            .accessibilityAction { action() }
    }

    private func header(_ text: String, large: Bool = false, stage: Stage, showsSkip: Bool = true) -> some View {
        ZStack {
            Text(text).font(QS.mono(large ? 17 : 12)).tracking(1.4).foregroundStyle(large ? QS.ink : QS.dim)
            HStack {
                QuizStageRoundButton(systemImage: "xmark", label: String(localized: L10n.Common.actionClose)) { close(nil) }
                Spacer()
                if showsSkip {
                    Button(String(localized: L10n.Gacha.showSkip)) { enter(.result) }
                        .font(QS.text(14, weight: .bold)).foregroundStyle(QS.ink)
                        .frame(minWidth: 44, minHeight: 44)
                }
            }
        }
        .padding(.horizontal, DS.sp6)
        .padding(.top, stage.headerTop)
    }

    // MARK: - 1 枚ずつ

    private func cardOverlay(_ i: Int, _ stage: Stage) -> some View {
        ZStack(alignment: .top) {
            TimelineView(.animation) { context in
                let at = elapsed(context.date), ms = Double(at)
                let shot = script.cardBoard(index: UInt32(i), ms: at)
                let b = plan.cards[i], isCurrent = Int(shot.index) == i
                let isUp = b.upMs.map { at >= $0 } ?? true
                // 札は必ず 1 枚だけ置く。畳む間の前の札も、同じ 1 枚の続きとして描く。
                board(shot, rarity: isCurrent && !isUp ? b.low : nil, name: isCurrent ? (ms - Double(b.nameMs)) / 250 : 1,
                      pop: isCurrent ? pop(b, ms) : 1, stage: stage)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            if !stage.isShort, let from = items[i].promotedFrom.flatMap({ gachaParseRarity(rarity: $0) }), let up = plan.cards[i].upMs {
                TimelineView(.animation) { context in
                    let u = ImasGachaBoard.ease((Double(elapsed(context.date)) - Double(up)) / 180)
                    ImasGachaRankUp(from: from, to: plan.cards[i].rarity)
                        .opacity(u)
                        .scaleEffect(reduceMotion ? 1 : 1.25 - 0.25 * u)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, stage.y(140))
                .allowsHitTesting(false)
            }
            let m = model(i)
            tapArea("\(gachaRarityLabel(rarity: m.rarity)) \(m.title)") { tap() }
            header(isSingle ? String(localized: L10n.Gacha.title) : "\(i + 1) / \(items.count)", large: !isSingle, stage: stage)
        }
    }

    /// レア度の札の弾み。昇格の前は少しずつふくらんで震え、変わった瞬間に弾む。
    private func pop(_ b: GachaCardBeats, _ ms: Double) -> Double {
        guard let promote = b.promoteMs.map(Double.init), let up = b.upMs.map(Double.init), ms > promote else { return 1 }
        if ms >= up { return 1 + 0.45 * pow(1 - min((ms - up) / 280, 1), 3) }
        return 1 + 0.10 * ImasGachaBoard.ease((ms - promote) / (up - promote)) + 0.02 * sin((ms - promote) * 0.07)
    }

    /// - Parameter rarity: 昇格の前だけ、見せるレア度を渡す。
    private func board(_ shot: GachaBoardShot, rarity: GachaRarity? = nil, name: Double = 1, pop: Double = 1,
                       settle: Double = 0, showsChevron: Bool = false, stage: Stage) -> some View {
        let i = Int(shot.index), fold = Double(shot.fold)
        return ImasGachaBoard(model: model(i), rarity: rarity ?? plan.cards[i].rarity, name: name, pop: pop, showsChevron: showsChevron)
            .scaleEffect(y: max(fold, 0.001))
            .opacity(fold > 0 ? 1 : 0)
            .projectionEffect(stage.monitor(settle: settle))
            // 札が替わるときに、前の札の絵やフェードを持ち越さない。
            .id(i)
            .transition(.identity)
    }

    // MARK: - リザルト

    @ViewBuilder
    private func result(_ stage: Stage) -> some View {
        if stage.isShort {
            shortResult(stage)
        } else {
            TimelineView(.animation(paused: false)) { context in
                resultBody(stage, ms: Double(elapsed(context.date)))
            }
        }
    }

    private func resultBody(_ stage: Stage, ms: Double) -> some View {
        let u = settle(UInt32(clamping: Int(ms)))
        return ZStack(alignment: .top) {
            if !isSingle {
                Rectangle().fill(QS.bg.opacity(0.55 * u)).padding(.top, stage.y(272))
            }
            resultBoard(stage, ms: ms, settle: u)
            VStack(spacing: 0) {
                resultHeader(stage)
                if isSingle {
                    singleBar.padding(.top, stage.y(520) - stage.headerTop - 44)
                    Spacer(minLength: 0)
                } else {
                    ScrollView { resultRows(ms: ms).padding(.bottom, DS.sp3) }
                    .scrollIndicators(.hidden)
                    .scrollBounceBehavior(.basedOnSize)
                    .padding(.horizontal, DS.sp6)
                    .padding(.top, stage.y(288) - stage.headerTop - 44)
                }
                footer.padding(.horizontal, DS.sp6).padding(.top, DS.sp4).padding(.bottom, max(stage.insets.bottom, DS.sp4))
                    .frame(maxWidth: .infinity)
                    .background(QS.bg)
            }
            .opacity(isSingle ? u : min(ms / 150, 1))
        }
    }

    /// いちばんの当たりをモニターに。押すと詳細。直前に出ていた札があれば、畳んでから開く (コア)。
    @ViewBuilder
    private func resultBoard(_ stage: Stage, ms: Double, settle u: Double) -> some View {
        let shot = script.resultBoard(from: shownCard.map(UInt32.init), ms: UInt32(clamping: Int(ms)))
        if Int(shot.index) != top {
            board(shot, settle: u, stage: stage)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .accessibilityHidden(true)
        } else {
            Button { open(top) } label: {
                board(shot, settle: u, showsChevron: destinations[top] != nil, stage: stage)
                    .accessibilityElement(children: .combine)
            }
            .buttonStyle(.imasPress)
            .disabled(destinations[top] == nil)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    /// ほかの札の行。上から順に出てくる。
    private func resultRows(ms: Double) -> some View {
        let rest = Array(items.indices.filter { $0 != top }.enumerated())
        return VStack(spacing: DS.sp2) {
            ForEach(rest, id: \.element) { n, i in
                let a = rowAppear(n, ms: ms)
                row(i).opacity(a).offset(y: (1 - a) * 14)
            }
        }
    }

    private func rowAppear(_ n: Int, ms: Double) -> Double {
        if reduceMotion { return 1 }
        let t: Double = (ms / 1000 - 0.35 - Double(n) * 0.05) / 0.25
        return 1 - pow(1 - min(max(t, 0), 1), 3)
    }

    /// 横向きや低い画面: モニターを出さず、一覧に全部並べる。
    private func shortResult(_ stage: Stage) -> some View {
        VStack(spacing: DS.sp3) {
            resultHeader(stage)
            ScrollView {
                VStack(spacing: DS.sp2) {
                    ForEach(items.indices, id: \.self) { row($0) }
                    if isSingle { singleBar.padding(.top, DS.sp3) }
                }
                .padding(.horizontal, DS.sp6)
            }
            footer.padding(.horizontal, DS.sp6).padding(.bottom, max(stage.insets.bottom, DS.sp3))
        }
        .padding(.horizontal, max(stage.insets.leading, stage.insets.trailing))
        .background(QS.bg)
    }

    private func resultHeader(_ stage: Stage) -> some View {
        ZStack {
            Text(String(localized: L10n.Gacha.title)).font(QS.text(15, weight: .bold)).foregroundStyle(QS.ink)
            HStack {
                QuizStageRoundButton(systemImage: "xmark", label: String(localized: L10n.Common.actionClose)) { close(nil) }
                Spacer()
            }
        }
        .frame(height: 44)
        .padding(.horizontal, DS.sp6)
        .padding(.top, stage.headerTop)
    }

    private func row(_ i: Int) -> some View {
        Button { open(i) } label: { ImasGachaResultRow(model: model(i), showsChevron: destinations[i] != nil) }
            .buttonStyle(.imasPress)
            .disabled(destinations[i] == nil)
    }

    private var singleBar: some View {
        ImasGachaResultBar(rarity: plan.cards[0].rarity, hasPreview: previewSong?.previewUrl != nil) {
            if let song = previewSong, let url = song.previewUrl.flatMap(URL.init(string:)) {
                ImasGachaPreviewBar(title: song.title, isPlaying: music.isPlaying(songId: song.id)) {
                    GachaSoundPlayer.shared.fadeOut(0.4)
                    music.togglePreview(url: url, songId: song.id, countsAsPlay: false)
                }
            }
        } onWear: {
            Task { await store.wear(items[0].ownedTitle) }
        }
        .padding(.horizontal, DS.sp6)
        .environment(\.colorScheme, .light)
    }

    private var footer: some View {
        let buttons = store.drawButtons(brandSelected: brand != nil)
        let again = buttons.first { Int($0.count) == items.count }
        return VStack(spacing: DS.sp3) {
            // UR がもう一度出た分。選ぶ前に閉じても、ガチャの画面から選べる。
            if hasPicks {
                QuizStagePrimaryButton(title: String(localized: L10n.Gacha.pickTitle)) { showsPick = true }
            }
            HStack(spacing: DS.sp4) {
                if isSingle, let again {
                    ImasGachaDrawButtons(buttons: [again], surface: .stage, again: true) { close($0) }
                }
                QuizStageSecondaryButton(title: String(localized: L10n.Gacha.showSeeTitles)) { push(.titles) }
                if !isSingle, let again {
                    ImasGachaDrawButtons(buttons: [again], surface: .stage, again: true) { close($0) }
                }
            }
            Text(isSingle ? String(localized: L10n.Gacha.showBalanceOne(count: request.response.draw.balance)) : String(localized: L10n.Gacha.showBalanceMany(count: request.response.draw.balance)))
                .font(QS.text(12)).foregroundStyle(QS.dim)
            if isSingle, store.isWorn(items[0].ownedTitle) {
                Text(String(localized: L10n.Gacha.showWorn)).font(QS.text(12, weight: .bold)).foregroundStyle(QS.ink)
            }
        }
    }

    // MARK: - 札

    private func model(_ i: Int) -> ImasGachaTicketModel {
        let item = items[i]
        return ImasGachaTicketModel(
            rarity: plan.cards[i].rarity, kindTag: gachaKindTag(kind: item.kind), title: item.title,
            detail: details["\(item.kind):\(item.id)"] ?? item.brand, color: item.color,
            isNew: item.isNew,
            dupBadge: gachaRepeatBadge(rarity: item.rarity, promotedFrom: item.promotedFrom, hasPick: item.pickId != nil,
                                       count: UInt32(clamping: item.count)),
            art: arts[i] ?? fallbackArt(item))
    }

    /// マスタから引けるまで (引けなければずっと) の絵。
    private func fallbackArt(_ item: GachaDrawnItem) -> ImasGachaArt {
        switch item.kind {
        case "idol": .idol(nil, label: String(item.title.prefix(2)), color: item.color)
        case "unit": .unit(nil)
        case "event": .event(nil)
        default: .song(title: item.title, brand: BrandColors.hex(for: item.brandId), url: nil)
        }
    }

    private func load(_ i: Int) async {
        let item = items[i], app = AppContainer.shared
        if let d = try? await app.gachaReading.itemDetail(kind: item.kind, id: item.id) { details["\(item.kind):\(item.id)"] = d }
        switch item.kind {
        case "song":
            guard let song = try? await app.songReading.song(id: item.id) else { return }
            arts[i] = .song(title: song.title, brand: BrandColors.hex(for: item.brandId), url: song.artworkUrl.flatMap(URL.init(string:)))
            destinations[i] = .song(song)
        case "idol":
            guard let idol = try? await app.idolReading.idol(id: item.id) else { return }
            arts[i] = .idol(idol, label: idol.shortName, color: item.color)
            destinations[i] = .idol(idol)
        case "unit":
            guard let unit = try? await app.unitReading.unit(id: item.id) else { return }
            arts[i] = .unit(unit)
            destinations[i] = .unit(unit)
        case "event":
            if let first = (try? await app.showReading.shows(eventId: item.id))?.map(\.date).min() { arts[i] = .event(ImasGachaDate(first)) }
            if let event = try? await app.eventReading.event(id: item.id) { destinations[i] = .event(event) }
        default: break
        }
    }

    // MARK: - 進め方

    private func prepare() async {
        guard renderer == nil else { return }
        let r = GachaVenueRenderer(pillars: items.count)
        r?.prepare(.tour)
        r?.prepare(.wait)
        r?.prepare(.run, hasPillars: plan.clips.count == 1)
        renderer = r
        // 会場が映ってから回り始める (読めない端末では待ち続けない)。
        for _ in 0..<40 where r?.isReady(.tour) == false { try? await Task.sleep(for: .milliseconds(25)) }
        if phase == .waiting {
            opened = Date()
            since = Date()
        }
        GachaSoundPlayer.shared.prepare()
        #if DEBUG
        if GachaDemo.step == "result" { enter(.result) }
        #endif
        if phase == .waiting { GachaSoundPlayer.shared.play(Sound.crowd, loops: true, fadeIn: 0.15) }
        async let stills: Void? = r?.prepareStills()
        for i in items.indices { await load(i) }
        if isSingle {
            let songId = items[0].kind == "song" ? items[0].id : items[0].previewSongId
            if let songId { previewSong = try? await AppContainer.shared.songReading.song(id: songId) }
        }
        _ = await stills
        #if DEBUG
        if GachaDemo.step == "auto", phase == .waiting { enter(.venue) }
        #endif
    }

    private enum Sound {
        static let crowd = "gacha_crowd_loop"
        static let resultIn = "gacha_result_in"
        static let resultLoop = "gacha_result_loop"
        static let flip = "gacha_flip"
    }

    /// 場面を変える。前の場面の予約と音は、ここで必ず止める。
    private func enter(_ next: Phase) {
        timeline?.cancel()
        let sounds = GachaSoundPlayer.shared
        let isCard = if case .card = next { true } else { false }
        sounds.fadeOut(except: isCard ? [Sound.crowd] : [])
        if case .card(let i) = phase, elapsed() >= plan.cards[i].doneMs { shownCard = i } else { shownCard = nil }
        since = Date()
        // ふわっと替えるのは会場の文字だけ。札の場面でフェードさせると、畳んだはずの前の札が次の札に重なる。
        if next == .venue || next == .card(0) {
            withAnimation(.easeOut(duration: 0.15)) { phase = next }
        } else {
            phase = next
        }
        switch next {
        case .waiting:
            break
        case .venue:
            renderer?.release([.tour, .wait])
            for clip in plan.clips { renderer?.prepare(clip) }
            sounds.play(plan.venueSound)
            schedule([Beat(plan.venueMs) { enter(.card(0)) }])
        case .card(let i):
            // ざわめきは 1 枚目から敷き、大当たりの間だけ少し上げる。
            let level: Float = plan.cards[i].lockMs > plan.venueLockMs ? 0.99 : 0.71
            if i == 0 { sounds.play(Sound.crowd, volume: level, loops: true, fadeIn: 0.3) } else { sounds.setVolume(Sound.crowd, level, over: 0.4) }
            var beats = plan.cards[i].cues.map { cue in Beat(cue.atMs) { sounds.play(cue.sound) } }
            // 1 回のときは、出し切ったらそのままリザルトへ。
            if isSingle { beats.append(Beat(plan.cards[i].doneMs + 400) { enter(.result) }) }
            schedule(beats)
        case .result:
            renderer?.release([.tour, .wait, .run, .burst, .burstIdol])
            var beats = [
                Beat(50) { sounds.play(Sound.resultIn) },
                Beat(850) { sounds.play(Sound.resultLoop, loops: true, fadeIn: 0.12) },
            ]
            if !isSingle { beats.insert(Beat(0) { sounds.play(Sound.flip, volume: 0.79) }, at: 0) }
            schedule(beats)
        }
    }

    /// 場面が始まってから `ms` にすること。
    private struct Beat {
        let ms: UInt32
        let action: @MainActor () -> Void
        init(_ ms: UInt32, _ action: @escaping @MainActor () -> Void) {
            self.ms = ms
            self.action = action
        }
    }

    private func schedule(_ beats: [Beat]) {
        let start = since
        timeline = Task { @MainActor in
            for beat in beats {
                let wait = Double(beat.ms) / 1000 - Date().timeIntervalSince(start)
                if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
                if Task.isCancelled { return }
                beat.action()
            }
        }
    }

    private func tap() {
        switch phase {
        case .waiting:
            enter(reduceMotion ? .card(0) : .venue)
        case .venue:
            if elapsed() >= plan.venueLockMs { enter(.card(0)) }
        case .card(let i):
            switch script.cardTap(index: UInt32(i), ms: elapsed()) {
            case .ignore: break
            case .finish: finish(i)
            case .next: enter(i + 1 < items.count ? .card(i + 1) : .result)
            }
        case .result: break
        }
    }

    /// 出し切る。決めの音だけは鳴らす。
    private func finish(_ i: Int) {
        timeline?.cancel()
        let b = plan.cards[i], sounds = GachaSoundPlayer.shared
        sounds.fadeOut(except: [Sound.crowd])
        since = Date().addingTimeInterval(-Double(b.doneMs) / 1000)
        if let last = b.cues.last { sounds.play(last.sound) }
        if isSingle { schedule([Beat(b.doneMs + 400) { enter(.result) }]) }
    }

    private func open(_ i: Int) {
        guard let d = destinations[i] else { return }
        push(.detail(d))
    }

    private func push(_ route: Route) {
        timeline?.cancel()
        GachaSoundPlayer.shared.fadeOut(0.4)
        stopPreview()
        path.append(route)
    }

    private func stopPreview() {
        if let s = previewSong, music.isPlaying(songId: s.id) { music.stop() }
    }

    private func close(_ next: GachaDrawButton?) {
        timeline?.cancel()
        GachaSoundPlayer.shared.fadeOut()
        stopPreview()
        onClose(next)
    }
}

/// 四角を、4 隅がずれた四角へ貼る変形。
enum GachaQuad {
    /// - Parameter to: 左上・右上・右下・左下。
    static func transform(from size: CGSize, to p: [CGPoint]) -> ProjectionTransform {
        // 1×1 の四角から 4 点への射影 (Heckbert)。
        let dx1 = p[1].x - p[2].x, dx2 = p[3].x - p[2].x, sx = p[0].x - p[1].x + p[2].x - p[3].x
        let dy1 = p[1].y - p[2].y, dy2 = p[3].y - p[2].y, sy = p[0].y - p[1].y + p[2].y - p[3].y
        let det = dx1 * dy2 - dx2 * dy1
        let g = (sx * dy2 - dx2 * sy) / det, h = (dx1 * sy - sx * dy1) / det
        var t = ProjectionTransform()
        t.m11 = (p[1].x - p[0].x + g * p[1].x) / size.width
        t.m12 = (p[1].y - p[0].y + g * p[1].y) / size.width
        t.m13 = g / size.width
        t.m21 = (p[3].x - p[0].x + h * p[3].x) / size.height
        t.m22 = (p[3].y - p[0].y + h * p[3].y) / size.height
        t.m23 = h / size.height
        t.m31 = p[0].x
        t.m32 = p[0].y
        t.m33 = 1
        return t
    }
}
