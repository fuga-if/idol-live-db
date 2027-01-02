import SwiftUI

/// お題作成シート (申込書)。上に一覧での見え方の見本を固定し、種類を大きな札で先に選ぶ。
///
/// 種類は初期値なしで開く (「このお題」から種類付きで開いたときだけ選んだ状態)。曲とアイドルの取り違えが多かったため。
/// 種類を選ぶまでカテゴリと投票候補の欄は出さず、投稿もできない。
///
/// 欄: 種類 (曲/アイドル/ユニット/ペア/ライブ/公演/披露) → カテゴリ (必須) → 題・説明 → 主役 (任意) → 候補の範囲 → 期間 → 締切まで順位を伏せる。
/// 主役が公演で種類が披露のときは、その公演のセトリ全曲を指定候補にする。
/// 披露の「候補指定」は「公演を指定」。ライブまるごとか公演ごとに選び、要らない曲はセトリから外す。
struct PollCreateSheet: View {
    /// 主役を入れた状態で開く (アイドル・ユニット・曲・ライブ・公演の詳細の「このお題」から)。
    var initialSubject: PollSubject? = nil
    var initialTarget: PollTargetType? = nil
    let onCreate: (Poll) -> Void

    init(initialSubject: PollSubject? = nil, initialTarget: PollTargetType? = nil, onCreate: @escaping (Poll) -> Void) {
        self.initialSubject = initialSubject
        self.initialTarget = initialTarget
        self.onCreate = onCreate
        // 種類付きで開いたときは最初の描画から選んだ状態にする (未選択の注記を一瞬も出さない)。
        _targetType = State(initialValue: initialTarget)
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(AppDatabase.self) private var database

    @State private var title = ""
    @State private var description = ""
    @State private var targetType: PollTargetType?
    /// カテゴリの値 (必須)。選べる組は種類で変わる (コアの `pollCategoryOptions`)。
    @State private var category: String?
    @State private var dayIndex = 1   // 0:7 / 1:14 / 2:30
    @State private var scopeIndex = 0 // 0:all 1:brand 2:manual
    @State private var hideInterim = true
    @State private var selectedBrandIds: Set<String> = []
    /// 指定候補 (選んだ順)。id は種類ごとの候補の id (ペア・披露はコアの形)。
    @State private var manualIds: [String] = []
    @State private var manualCandidates: [String: PollCandidate] = [:]
    /// 披露の候補を公演で決めるときのライブ (全部) と、そのうち候補のあるもの・曲を外す画面で開いているもの。
    @State private var lives: [PollLive] = []
    @State private var pickedLives: [PollLive] = []
    @State private var showsShowsPicker = false
    @State private var editingLive: PollLive?
    @State private var subject: PollSubject?
    @State private var subjectCandidate: PollCandidate?
    @State private var brands: [Brand] = []
    @State private var allIdolsForPicker: [Idol] = []
    @State private var allUnitsForPicker: [Unit] = []
    @State private var candidatePicker: PollPickerKind?
    @State private var subjectPicker: PollSubjectKind?
    @State private var showSubjectKinds = false
    @State private var pendingPerformanceSong: Song?
    @State private var performanceSong: Song?
    @State private var isSubmitting = false
    @State private var errorMessage: String?
    @State private var didApplyInitial = false
    /// 今日あと何件作れるか。読めなかったとき (古いサーバ・オフライン) は出さず、送信も止めない。
    @State private var quotaNote: PollCreateQuotaNote?

    private let dayOptions = [7, 14, 30]
    private var days: Int { dayOptions[dayIndex] }

    private var scope: PollCandidateScope {
        switch scopeIndex {
        case 1: return .brand
        case 2: return .manual
        default: return .all
        }
    }

    private var trimmedTitle: String { title.trimmingCharacters(in: .whitespaces) }
    private var manualCount: Int { manualIds.count }
    private var targetLabel: String { targetType?.label ?? "" }

    private var canSubmit: Bool {
        guard InputLimits.isAcceptable(.pollTitle, title), !isSubmitting else { return false }
        if quotaNote?.isExhausted == true { return false }
        guard targetType != nil, category != nil else { return false }
        switch scope {
        case .all: return true
        case .brand: return !selectedBrandIds.isEmpty
        case .manual: return manualCount >= 2
        }
    }

    var body: some View {
        NavigationStack {
            ImasFormPage {
                ImasNote(String(localized: L10n.Polls.createIntro(max: CommunityVoteLimit.perTarget)))

                quotaSection

                VStack(alignment: .leading, spacing: DS.Space.header) {
                    ImasSectionHeader(String(localized: L10n.Polls.createTarget), style: .small)
                    let kinds = PollTargetType.inCreateOrder
                    ImasChoiceCards(choices: kinds.prefix(4).map(choice), selection: $targetType)
                    ImasChoiceCards(choices: kinds.dropFirst(4).map(choice), selection: $targetType)
                    if targetType == nil {
                        ImasNote(String(localized: L10n.Polls.createTargetHint), systemImage: "info.circle")
                    }
                }

                if let targetType { categorySection(targetType) }

                ImasFormCard {
                    ImasFormField(label: String(localized: L10n.Polls.createFieldTitle), imprint: "TITLE") {
                        VStack(alignment: .trailing, spacing: DS.Space.gapTight) {
                            TextField(String(localized: L10n.Polls.createTitlePrompt), text: $title, axis: .vertical)
                                .lineLimit(1...3)
                                .onChange(of: title) { _, new in
                                    let clamped = InputLimits.clamp(.pollTitle, new)
                                    if clamped != new { title = clamped }
                                }
                            Text(InputLimits.counter(.pollTitle, title, separator: "/", unit: ""))
                                .font(.imasCaption.monospacedDigit())
                                .foregroundStyle(DS.ink3)
                        }
                    }
                    ImasFormField(label: String(localized: L10n.Polls.createFieldDescription), imprint: "DESCRIPTION", systemImage: "text.alignleft") {
                        VStack(alignment: .trailing, spacing: DS.Space.gapTight) {
                            TextField(String(localized: L10n.Polls.createDescriptionPrompt), text: $description, axis: .vertical)
                                .font(.imasBody)
                                .lineLimit(2...5)
                                .onChange(of: description) { _, new in
                                    let clamped = InputLimits.clamp(.pollDescription, new)
                                    if clamped != new { description = clamped }
                                }
                            Text(InputLimits.counter(.pollDescription, description, separator: "/", unit: ""))
                                .font(.imasCaption.monospacedDigit())
                                .foregroundStyle(DS.ink3)
                        }
                    }
                    ImasFormLink(label: String(localized: L10n.Polls.createFieldSubject), imprint: "SUBJECT", systemImage: "person.crop.square",
                                 value: subjectCandidate.map { String(localized: L10n.Polls.createSubjectValue(name: $0.title, kind: subjectKindLabel)) },
                                 placeholder: String(localized: L10n.Polls.createSubjectNone)) {
                        AppAnalytics.tap("poll_create.subject")
                        showSubjectKinds = true
                    }
                }

                if targetType != nil { scopeSection }

                VStack(alignment: .leading, spacing: DS.Space.header) {
                    ImasSectionHeader(String(localized: L10n.Polls.createPeriod), style: .small)
                    ImasSegmented(labels: dayOptions.map { String(localized: L10n.Polls.createDays(count: $0)) }, selection: $dayIndex)
                }

                ImasFormCard {
                    ImasFormToggle(label: String(localized: L10n.Polls.createRank), imprint: "HIDE", systemImage: "eye.slash",
                                   title: String(localized: L10n.Polls.hideRank), isOn: $hideInterim)
                }
                ImasNote(String(localized: L10n.Polls.createHideRankNote))

                if let msg = errorMessage {
                    ImasNotice(kind: .error, message: msg)
                }
            }
            .imasPinnedPreview { preview }
            .navigationTitle(String(localized: L10n.Polls.createTitle))
            .navigationBarTitleDisplayMode(.inline)
            .trackScreen("poll_create")
            .imasSheetToolbar(.submit(canSubmit: canSubmit, onCancel: { dismiss() }, onSubmit: {
                AppAnalytics.tap("poll_create.submit")
                Task { await submit() }
            }))
            .task { await loadQuota() }
            .task {
                async let brandsTask = AppContainer.shared.brandReading.brands()
                async let idolsTask = AppContainer.shared.idolReading.idols(brandId: nil)
                async let unitsTask = AppContainer.shared.unitReading.allUnits()
                // 「その他」は寄せ集めで限る意味が無いので並べない (規則はコア)。
                brands = ((try? await brandsTask) ?? []).filter { pollScopeBrandSelectable(brandId: $0.id) }
                allIdolsForPicker = (try? await idolsTask) ?? []
                allUnitsForPicker = (try? await unitsTask) ?? []
            }
            .task { await applyInitial() }
            .onChange(of: targetType) { _, new in
                // 種類を切り替えたら指定候補をリセット (混在不可)
                manualIds.removeAll()
                // カテゴリはその種類の組に無ければ外す (アイドル⇄ユニットのように同じ組なら選んだまま)。
                if let new, pollCategory(target: new.cardTarget, wire: category) == nil { category = nil }
                Task { await fillSetlistIfNeeded() }
            }
            .onChange(of: subject) { _, _ in
                Task {
                    if let subject {
                        subjectCandidate = await PollCandidateResolver.resolveSubject(subject)
                    } else {
                        subjectCandidate = nil
                    }
                    await fillSetlistIfNeeded()
                }
            }
            .onChange(of: manualIds) { _, ids in
                // 披露は公演ごとのカードで出すので、1 曲ずつ名前を引かない。
                guard targetType != .performance else { return refreshPickedLives() }
                Task {
                    let missing = ids.filter { manualCandidates[$0] == nil }
                    guard !missing.isEmpty else { return }
                    guard let targetType else { return }
                    let found = await PollCandidateResolver.resolve(ids: missing, target: targetType)
                    manualCandidates.merge(found) { _, new in new }
                }
            }
            .task(id: targetType == .performance) {
                guard targetType == .performance, lives.isEmpty else { return }
                lives = (try? await AppContainer.shared.pollLiveReading.pollLives(brandIds: nil)) ?? []
                refreshPickedLives()
            }
            .navigationDestination(item: $editingLive) { live in
                PollLiveSongsEditor(live: live, ids: $manualIds)
            }
            .sheet(isPresented: $showsShowsPicker) {
                PollShowsPickerView(selected: manualIds) { manualIds = $0 }
            }
            .confirmationDialog(String(localized: L10n.Polls.createSubjectKind), isPresented: $showSubjectKinds, titleVisibility: .visible) {
                ForEach([PollSubjectKind.idol, .unit, .song, .event, .show], id: \.self) { kind in
                    Button(kind.candidateTarget.label) { subjectPicker = kind }
                }
                if subject != nil {
                    Button(String(localized: L10n.Polls.createSubjectRemove), role: .destructive) { subject = nil }
                }
                Button(String(localized: L10n.Common.actionCancel), role: .cancel) {}
            }
            .sheet(item: $subjectPicker) { kind in subjectPickerSheet(kind) }
            .sheet(item: $candidatePicker, onDismiss: {
                if let song = pendingPerformanceSong {
                    pendingPerformanceSong = nil
                    performanceSong = song
                }
            }) { kind in candidatePickerSheet(kind) }
            .sheet(item: $performanceSong) { song in
                PollPerformancePickerView(song: song) { appendManual($0) }
            }
        }
    }

    private func choice(_ kind: PollTargetType) -> ImasChoiceCards<PollTargetType?>.Choice {
        .init(value: Optional(kind), title: kind.label, systemImage: kind.systemImage)
    }

    private var subjectKindLabel: String { subject?.kind.candidateTarget.label ?? "" }

    // MARK: - カテゴリ

    /// 種類を選んだ直後に必須で 1 つ選ぶ。並び・名前・例はコア。例は選択肢の下の小さな文字。
    private func categorySection(_ targetType: PollTargetType) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.header) {
            ImasSectionHeader(String(localized: L10n.Polls.category), style: .small)
            ImasChoiceCards(
                choices: pollCategoryOptions(target: targetType.cardTarget).map {
                    .init(value: Optional($0.wire), title: $0.label, subtitle: $0.hint)
                },
                selection: $category,
                style: .row)
            if category == nil {
                ImasNote(String(localized: L10n.Polls.createPickOne), systemImage: "info.circle")
            }
        }
    }

    // MARK: - 見本

    /// いま作ったときの締切 (サーバと同じ計算。N 日後の、次の朝 4 時)。
    private var previewEndsAt: Date {
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        return Date(timeIntervalSince1970: Double(pollEndsAtMs(days: UInt32(days), nowMs: nowMs)) / 1000)
    }

    /// 一覧での見え方 (題の上の印字・主役の顔)。
    private var preview: some View {
        ImasCardList {
            PollRowView(poll: Poll(
                id: "preview", title: trimmedTitle.isEmpty ? String(localized: L10n.Polls.createSampleTitle) : trimmedTitle, description: nil,
                targetType: targetType ?? .song, createdBy: nil, createdAt: Date(),
                endsAt: previewEndsAt, status: "active",
                totalVotes: nil, entryCount: nil, candidateScope: scope,
                scopeBrandIds: scope == .brand ? Array(selectedBrandIds) : nil,
                scopeEntityIds: scope == .manual ? manualIds : nil, topEntityId: nil,
                subjectType: subject?.wire, subjectId: subject?.id, hideInterim: hideInterim, category: category),
                // 種類を選ぶまでは種類の印字・記号を出さない (曲と決めつけて見せない)。
                placeholderImprint: targetType == nil ? String(localized: L10n.Polls.createSampleKind) : nil)
            .id("\(targetType?.rawValue ?? "none")-\(subject?.queryKey ?? "")")
        }
    }

    // MARK: - 今日の作成枠

    /// 書き始める前に分かるよう、案内のすぐ下に出す。使い切ったら読まないと困るので注意にする。
    @ViewBuilder
    private var quotaSection: some View {
        if let quotaNote {
            if quotaNote.isExhausted {
                ImasNotice(kind: .warning, message: quotaNote.text)
            } else {
                ImasNote(quotaNote.text, systemImage: "square.and.pencil")
            }
        }
    }

    private func loadQuota() async {
        guard let quota = try? await AppContainer.shared.communityVoting.pollCreateQuota() else { return }
        quotaNote = quota.note()
    }

    // MARK: - 主役

    private func applyInitial() async {
        guard !didApplyInitial else { return }
        didApplyInitial = true
        if let initialSubject { subject = initialSubject }
    }

    @ViewBuilder
    private func subjectPickerSheet(_ kind: PollSubjectKind) -> some View {
        let set: (String) -> Void = { id in subject = PollSubject(kind: kind, id: id) }
        switch kind {
        case .idol:
            IdolPickerView(title: String(localized: L10n.Polls.createSubject), mode: .single, idols: allIdolsForPicker) { ids in
                if let id = ids.first { set(id) }
            }
            .environment(database)
        case .unit:
            UnitMultiPickerView(selected: [], units: allUnitsForPicker) { ids in
                if let id = ids.first { set(id) }
            }
        case .song:
            SongSearchPickerView { songs in
                if let id = songs.first?.id { set(id) }
            }
            .environment(database)
        case .event:
            PollLivePickerView(mode: .event) { set($0) }
        case .show:
            PollLivePickerView(mode: .show) { set($0) }
        }
    }

    /// 主役が公演で種類が披露なら、セトリ全曲 (歌った行) を指定候補にする。
    private func fillSetlistIfNeeded() async {
        guard targetType == .performance, let subject, subject.kind == .show else { return }
        let rows = (try? await AppContainer.shared.showReading.setlist(showId: subject.id)) ?? []
        var seen = Set<String>()
        manualIds = Array(rows.filter(\.isSung).compactMap { row in
            let key = pollPerformanceKey(showId: subject.id, songId: row.songId)
            return seen.insert(key).inserted ? key : nil
        }.prefix(Int(pollManualMax())))
        scopeIndex = 2
    }

    // MARK: - スコープ選択

    private var scopeSection: some View {
        VStack(alignment: .leading, spacing: DS.Space.header) {
            ImasSectionHeader(String(localized: L10n.Polls.createCandidates), style: .small)
            ImasSegmented(labels: [String(localized: L10n.Polls.createScopeAll), String(localized: L10n.Polls.scopeBrand), String(localized: targetType == .performance ? L10n.Polls.createScopeShows : L10n.Polls.createScopeManual)], selection: $scopeIndex)

            switch scope {
            case .all:
                ImasNote(targetType == .performance ? String(localized: L10n.Polls.createScopeShowsNote)
                                                    : String(localized: L10n.Polls.createScopeAllNote(target: targetLabel)))
            case .brand:
                brandScopePicker
            case .manual:
                if targetType == .performance { showsScopePicker } else { manualScopePicker }
            }
        }
    }

    private var brandScopePicker: some View {
        VStack(alignment: .leading, spacing: DS.Space.gap) {
            ImasNote(String(localized: L10n.Polls.createScopeBrandNote(target: targetLabel)))

            ImasCard {
                ImasBrandPicker(brands: brands, selection: $selectedBrandIds, includesAll: false)
            }

            if selectedBrandIds.isEmpty {
                ImasNote(String(localized: L10n.Polls.createPickSome), systemImage: "info.circle")
            }
        }
    }

    private var manualScopePicker: some View {
        VStack(alignment: .leading, spacing: DS.Space.gap) {
            HStack {
                ImasNote(String(localized: L10n.Polls.createNeedTwo))
                Spacer()
                Text(String(localized: L10n.Polls.createSelectedCount(count: manualCount)))
                    .imasText(.meta, color: manualCount >= 2 ? DS.ink2 : DS.danger)
            }

            ImasCardList {
                ForEach(Array(manualIds.enumerated()), id: \.element) { idx, id in
                    if idx > 0 { ImasRowDivider() }
                    let c = manualCandidates[id]
                    manualRow(label: c?.title ?? String(localized: L10n.Polls.loading), subtitle: c?.subtitle) {
                        manualIds.removeAll { $0 == id }
                    }
                }

                if manualCount == 0 {
                    ImasEmptyState(.empty, title: String(localized: L10n.Polls.createCandidatesEmpty))
                }
            }

            ImasActionRow(title: String(localized: L10n.Polls.createAddCandidate), systemImage: "plus.circle.fill") {
                AppAnalytics.tap("poll_create.add_manual_candidate")
                if let targetType { candidatePicker = PollPickerKind(target: targetType) }
            }
        }
    }

    /// 披露の候補を公演で決める欄。選んだライブを並べ、押すとセトリから曲を外せる。
    private var showsScopePicker: some View {
        let picked = Set(manualIds)
        return VStack(alignment: .leading, spacing: DS.Space.gap) {
            if manualIds.isEmpty {
                ImasCardList { ImasEmptyState(.empty, title: String(localized: L10n.Polls.createShowsEmpty)) }
            }
            ForEach(pickedLives) { live in
                ImasEventPickCard(title: eventDisplayName(live.event.name), brandId: live.event.brandId,
                                  banner: EventBannerService.shared.bannerURL(for: live.event.id),
                                  detail: pickedLabel(live, picked: picked),
                                  trailing: .remove(label: String(localized: L10n.Polls.createRemoveCandidate)) {
                                      let gone = Set(live.shows.flatMap(\.entityIds))
                                      manualIds.removeAll { gone.contains($0) }
                                  }) {
                    AppAnalytics.tap("poll_create.edit_live_songs")
                    editingLive = live
                }
            }
            ImasActionRow(title: String(localized: L10n.Polls.createAddShow), systemImage: "plus.circle.fill") {
                AppAnalytics.tap("poll_create.add_shows")
                showsShowsPicker = true
            }
            ImasActionRow(title: String(localized: L10n.Polls.createAddFromSong), systemImage: "music.note") {
                AppAnalytics.tap("poll_create.add_from_song")
                candidatePicker = PollPickerKind(target: .performance)
            }
            Text(String(localized: L10n.Polls.createCandidateSongs(count: manualCount, max: Int(pollManualMax()))))
                .imasText(.meta, color: manualCount >= 2 ? DS.ink2 : DS.danger)
            if !manualIds.isEmpty { ImasNote(String(localized: L10n.Polls.createShowsHint)) }
        }
    }

    /// 「DAY1・DAY2 · 59曲」。一部の曲だけなら「DAY1 · 30 / 35曲が候補」。
    private func pickedLabel(_ live: PollLive, picked: Set<String>) -> String {
        let days = live.shows.map { ($0, $0.entityIds.filter(picked.contains).count) }.filter { $0.1 > 0 }
        let count = days.reduce(0) { $0 + $1.1 }
        let total = days.reduce(0) { $0 + $1.0.entityIds.count }
        let songs = count == total ? String(localized: L10n.Polls.liveSongCount(count: count))
                                   : String(localized: L10n.Polls.createPickedSongs(picked: count, total: total))
        return "\(days.map(\.0.label).joined(separator: "・")) · \(songs)"
    }

    private func refreshPickedLives() {
        let picked = Set(manualIds)
        pickedLives = lives.filter { $0.shows.contains { $0.entityIds.contains(where: picked.contains) } }
    }

    private func manualRow(label: String, subtitle: String?, onRemove: @escaping () -> Void) -> some View {
        ImasRow(
            title: label,
            subtitle: subtitle,
            trailing: .custom(AnyView(
                ImasIconButton(systemImage: "minus.circle.fill", label: String(localized: L10n.Polls.createRemoveCandidate), size: .small, style: .plain,
                               action: onRemove)
            )),
            density: .compact,
            titleRole: .rowLabel
        )
    }

    private func appendManual(_ id: String) {
        if !manualIds.contains(id), manualIds.count < Int(pollManualMax()) { manualIds.append(id) }
    }

    /// 選択差分を順序を保って反映する (既存はそのまま、新規分だけ末尾に)。
    private func applySelection(_ ids: Set<String>, ordered: [String]) {
        manualIds.removeAll { !ids.contains($0) }
        for id in ordered where ids.contains(id) && !manualIds.contains(id) { manualIds.append(id) }
    }

    @ViewBuilder
    private func candidatePickerSheet(_ kind: PollPickerKind) -> some View {
        switch kind.target {
        case .song:
            SongSearchPickerView { songs in
                for s in songs { appendManual(s.id) }
            }
            .environment(database)
        case .idol:
            IdolPickerView(title: String(localized: L10n.Polls.createCandidateIdols), idols: allIdolsForPicker, selected: Set(manualIds)) { ids in
                applySelection(ids, ordered: allIdolsForPicker.map(\.id))
            }
            .environment(database)
        case .unit:
            UnitMultiPickerView(selected: Set(manualIds), units: allUnitsForPicker) { ids in
                applySelection(ids, ordered: allUnitsForPicker.map(\.id))
            }
        case .pair:
            IdolPickerView(title: String(localized: L10n.Polls.pair), idols: allIdolsForPicker, exactCount: 2) { ids in
                let list = Array(ids)
                if list.count == 2, let key = pollPairKey(a: list[0], b: list[1]) { appendManual(key) }
            }
            .environment(database)
        case .event:
            PollLivePickerView(mode: .event, selectedIds: Set(manualIds)) { appendManual($0) }
        case .show:
            PollLivePickerView(mode: .show, selectedIds: Set(manualIds)) { appendManual($0) }
        case .performance:
            SongSearchPickerView { songs in pendingPerformanceSong = songs.first }
                .environment(database)
        }
    }

    // MARK: - Submit

    private func submit() async {
        guard let targetType else { return }
        isSubmitting = true
        defer { isSubmitting = false }
        errorMessage = nil

        let trimmedDesc = description.trimmingCharacters(in: .whitespaces)
        let scopeBrandIds: [String]? = scope == .brand ? Array(selectedBrandIds).sorted() : nil
        let scopeEntityIds: [String]? = scope == .manual ? manualIds : nil

        do {
            let poll = try await AppContainer.shared.communityVoting.createPoll(
                title: trimmedTitle,
                description: trimmedDesc.isEmpty ? nil : trimmedDesc,
                targetType: targetType,
                days: days,
                candidateScope: scope,
                scopeBrandIds: scopeBrandIds,
                scopeEntityIds: scopeEntityIds,
                subject: subject,
                hideInterim: hideInterim,
                category: category
            )
            onCreate(poll)
            dismiss()
        } catch {
            // APIClientError の説明 (認証エラー/上限到達等) をそのまま見せる
            errorMessage = (error as? APIClientError)?.errorDescription
                ?? String(localized: L10n.Polls.createFailed)
            // 弾かれた送信も枠に数えられるので、残りを読み直す (上限に達していれば送信を止める)。
            await loadQuota()
        }
    }
}

extension PollSubjectKind: Identifiable {
    public var id: String { pollSubjectWire(kind: self) }
}
