import os
import SwiftUI

/// 公演の画面の「参加レポ」タブの状態。
///
/// 中身は List の行に分けて出すので、シートを行に付けられない (行ごとに同じシートが付き、
/// 行の描き直しで閉じる)。状態はここに集め、シートは画面の側 (`ShowReportPresentations`) が 1 回だけ付ける。
@MainActor
@Observable
final class ShowReportController {
    /// 参戦レポの種類 (ブログの種類の保存値)。
    static let reportKind = "report"
    /// 「みんなの参戦レポ」にそのまま並べる数 (残りは「すべて見る」)。
    static let previewCount = 3

    // MARK: 参戦レポ (ブログ)
    /// ほかの人の参戦レポ (新しい順)。
    private(set) var others: [NoteService.Item] = []
    /// 自分が公開した、この公演の参戦レポ。
    private(set) var mine: NoteService.Item?
    /// 自分の、この公演の参戦レポの下書き (公開したものの書き直しも含む)。
    private(set) var draft: NoteService.DraftItem?
    /// この公演に参戦レポを書けるか (開催済みでセトリがある。規則はコアの `noteReportableShowIds`)。
    private(set) var reportable = false
    private var loadedShowId: String?

    // MARK: 画面が出すもの
    var seatSheet = false
    var seatDraft = ""
    var editing: NoteEditorRequest?
    var showLogin = false
    var reporting: NoteService.Item?
    var showsReported = false
    var showsAll = false
    var errorMessage: String?
    var glowstickEdit: GlowstickEditTarget?
    /// シートで決まった本数。シートが閉じ終えてから書く (閉じる途中に行の高さが変わると List が落ちた)。
    var pendingGlowsticks: (itemId: String, counts: [String: Int])?
    /// この公演で折った本数 (集計はコア)。
    private(set) var glowstickSummary: GlowstickShowSummary?
    /// 見た記録を変えるたびに増える (画面が回収の要約を読み直す鍵)。
    private(set) var recordVersion = 0

    // MARK: - 読む

    func load(showId: String) async {
        if loadedShowId != showId {
            others = []
            mine = nil
            draft = nil
            reportable = false
            loadedShowId = showId
        }
        #if DEBUG
        if let sample = ShowPagePreviewHarness.sampleNotes {
            // 見本の参戦レポで見た目を確かめる (本番 API に触らない)。
            reportable = true
            mine = sample.mine
            others = sample.others
            return
        }
        #endif
        if let store = try? await AppContainer.shared.coreSnapshot.loadedStore(),
           let ids = try? store.noteReportableShowIds(showIds: [showId], today: JSTDay.today()) {
            reportable = ids.contains(showId)
        }
        var myNotes: [NoteService.Item] = []
        if AuthService.shared.isSignedIn {
            myNotes = (try? await NoteService.mine()) ?? []
            let drafts = (try? await NoteService.drafts()) ?? []
            guard loadedShowId == showId else { return }
            let mineHere = myNotes.first {
                $0.kind == Self.reportKind && NoteService.shows($0.showIds, $0.showId).contains(showId)
            }
            mine = mineHere
            draft = drafts.first {
                $0.kind == Self.reportKind && NoteService.shows($0.showIds, $0.showId).contains(showId)
                    && ($0.noteId == nil || $0.noteId == mineHere?.id)
            }
        } else {
            mine = nil
            draft = nil
        }
        let refs = (try? await NoteService.refs(kind: "show", id: showId)) ?? []
        guard loadedShowId == showId else { return }
        let myIds = Set(myNotes.map(\.id))
        others = refs.filter { $0.kind == Self.reportKind && !myIds.contains($0.id) }
    }

    func loadGlowsticks(showId: String) async {
        glowstickSummary = try? await AppContainer.shared.statsReading.glowstickShowSummary(
            showId: showId, marks: UserMarkService.shared.glowstickMarks())
    }

    // MARK: - 見た記録

    /// 「会場で見た」。座席は空でもよい。配信・LV の形態が付いていても残す (会場で見て配信も見た)。
    func recordVenue(show: Show) {
        AppAnalytics.tap("show_report.record_venue")
        do {
            let type = AttendanceType(rawValue: seenVenueAttendanceType()) ?? .live
            try UserMarkService.shared.setAttendance(entity: .show, id: show.id, type: type, on: true)
            try UserMarkService.shared.setSeat(entity: .show, id: show.id, text: seatDraft)
        } catch {
            LocalWriteFailure.report(error, action: String(localized: L10n.Events.writeSeen))
        }
        seatSheet = false
        recordVersion &+= 1
    }

    /// 座席だけ直す。
    func saveSeat(show: Show) {
        do {
            try UserMarkService.shared.setSeat(entity: .show, id: show.id, text: seatDraft)
        } catch {
            LocalWriteFailure.report(error, action: String(localized: L10n.Events.writeSeat))
        }
        seatSheet = false
        recordVersion &+= 1
    }

    /// 「配信・LVで見た」。書く形態はコアが決める。会場の記録から替えるときは現地を外す。
    func recordRemote(show: Show, event: Event?) {
        AppAnalytics.tap("show_report.record_remote")
        let raw = seenRemoteAttendanceType(
            hasStreaming: show.hasStreaming ?? event?.hasStreaming,
            hasLiveViewing: show.hasLiveViewing ?? event?.hasLiveViewing)
        let venue = AttendanceType(rawValue: seenVenueAttendanceType()) ?? .live
        do {
            let current = UserMarkService.shared.attendedTypes(entity: .show, id: show.id)
            // すでに配信か LV が付いていれば足さない (どちらで見たかの記録を上書きしない)。
            if current.allSatisfy({ $0 == venue }) {
                try UserMarkService.shared.setAttendance(
                    entity: .show, id: show.id, type: AttendanceType(rawValue: raw) ?? .stream, on: true)
            }
            if current.contains(venue) {
                try UserMarkService.shared.setAttendance(entity: .show, id: show.id, type: venue, on: false)
            }
        } catch {
            LocalWriteFailure.report(error, action: String(localized: L10n.Events.writeSeen))
        }
        recordVersion &+= 1
    }

    /// 見た記録を取り消す (参加の形態をすべて外し、視聴済みも外す)。座席と本数は残す。
    func clearRecord(show: Show) {
        AppAnalytics.tap("show_report.clear_record")
        do {
            try UserMarkService.shared.clearAttendance(entity: .show, id: show.id)
            if UserMarkService.shared.bool(.watched, entity: .show, id: show.id) {
                try UserMarkService.shared.setBool(.watched, entity: .show, id: show.id, value: false)
            }
        } catch {
            LocalWriteFailure.report(error, action: String(localized: L10n.Events.writeSeen))
        }
        recordVersion &+= 1
    }

    // MARK: - 参戦レポを書く・直す

    /// 今のブログの書く画面を、種類「参戦レポ」とこの公演を選んだ状態で開く。
    /// 下書きがあれば下書きから、公開済みなら書き直しで開く。
    func startWriting(showId: String) async {
        guard AuthService.shared.isSignedIn else {
            showLogin = true
            return
        }
        AppAnalytics.tap("show_report.write")
        do {
            if let draft {
                let full = try await NoteService.draft(id: draft.id)
                editing = NoteEditorRequest(kind: full.kind, title: full.title, markdown: full.markdown,
                                            showIds: full.shows, noteId: full.noteId, draftId: full.id,
                                            draftUpdatedAt: full.updatedAt)
            } else if let mine {
                let full = try await NoteService.note(id: mine.id)
                editing = NoteEditorRequest(kind: full.kind, title: full.title, markdown: full.markdown,
                                            showIds: full.shows, noteId: full.id)
            } else {
                editing = NoteEditorRequest(kind: Self.reportKind, showIds: [showId])
            }
        } catch let failure as NoteService.Failure {
            errorMessage = failure.message
        } catch {
            errorMessage = noteRejectionMessage(status: 0, responseJson: "")
        }
    }

    // MARK: - 折ったサイリウム

    func applyPendingGlowsticks() {
        guard let pending = pendingGlowsticks else { return }
        pendingGlowsticks = nil
        for (kind, count) in pending.counts {
            try? UserMarkService.shared.setGlowstick(
                setlistItemId: pending.itemId, kind: kind, count: UInt32(max(0, count)))
        }
    }
}

// MARK: - 行

/// 「参加レポ」タブの中身 (List の行の並び)。
///
/// 記録する前: 「このライブを見ましたか？」と 2 つの答え。記録したあと: 見た記録と回収の 1 行 →
/// 自分の参戦レポ → 折ったサイリウム (曲ごとの −／＋)。みんなの参戦レポはどちらでも最後に並べる。
struct ShowPageReportRows: View {
    let show: Show
    let event: Event?
    let setlist: [SetlistRow]
    /// 自分の回収の要約 (コア)。
    let collection: ShowCollectionRecord?
    @Bindable var report: ShowReportController

    @Environment(\.openURL) private var openURL

    private static let quickKind = ShowGlowstick.quickKind
    private static let maxPerKind = ShowGlowstick.maxPerKind

    /// これからの公演か (予定の言い方にする)。今日の公演は「見た」の側。
    private var isUpcoming: Bool { show.date > JSTDay.today() }
    private var texts: SeenTexts { seenTexts(isUpcoming: isUpcoming) }

    /// 参加と視聴済みを 1 つに読んだ見た記録 (読み方はコア)。
    private var seen: SeenKind? {
        seenKind(
            attendanceText: UserMarkService.shared.attendanceText(entity: .show, id: show.id),
            watched: UserMarkService.shared.bool(.watched, entity: .show, id: show.id))
    }

    private var seat: String? {
        UserMarkService.shared.seat(entity: .show, id: show.id)
    }

    private var collectionLine: String? {
        guard let collection, collection.attended else { return nil }
        return seenCollectionLine(
            collectedSongs: collection.collectedSongs, firstCollectedSongs: collection.firstCollectedSongs)
    }

    /// 折った本数を残せるか (見た記録があり、始まった公演で、セトリがある)。
    private var recordsGlowsticks: Bool {
        seen != nil && !isUpcoming && !setlist.isEmpty
    }

    var body: some View {
        recordRows
        if seen != nil, report.reportable { myReportRows }
        if recordsGlowsticks { glowstickRows }
        if !report.others.isEmpty { othersRows }
        Color.clear.frame(height: DS.Space.section).quietRow()
    }

    // MARK: 見た記録

    @ViewBuilder
    private var recordRows: some View {
        if let seen {
            ImasQuietGroup {
                ImasQuietRecordCell(
                    title: seen == .venue ? texts.venue : texts.remote,
                    subtitle: seen == .venue ? seat : nil,
                    actionTitle: texts.changeAction
                ) {
                    if seen == .venue {
                        Button { openSeatSheet() } label: { Label(texts.editSeatAction, systemImage: "chair") }
                        Button { report.recordRemote(show: show, event: event) } label: {
                            Label(texts.switchToRemoteAction, systemImage: "play.tv")
                        }
                    } else {
                        Button { openSeatSheet() } label: {
                            Label(texts.switchToVenueAction, systemImage: "figure.wave")
                        }
                    }
                    Button(role: .destructive) { report.clearRecord(show: show) } label: {
                        Label(texts.clearAction, systemImage: "xmark.circle")
                    }
                }
            }
            .quietRow(top: ImasQuiet.recordTop)
            if let collectionLine {
                ImasQuietFootnote(text: collectionLine).quietRow(top: ImasQuiet.captionGap)
            }
        } else {
            ImasQuietGroup {
                ImasQuietAsk(
                    question: texts.question, first: texts.venue, second: texts.remote,
                    onFirst: { openSeatSheet() },
                    onSecond: { report.recordRemote(show: show, event: event) }
                )
            }
            .quietRow(top: ImasQuiet.groupTop)
        }
    }

    private func openSeatSheet() {
        report.seatDraft = seat ?? ""
        report.seatSheet = true
    }

    // MARK: 自分の参戦レポ

    @ViewBuilder
    private var myReportRows: some View {
        ImasQuietSectionHeader(String(localized: L10n.Events.reportMine)).quietRow(top: ImasQuiet.sectionTop)
        ImasQuietGroup {
            if let mine = report.mine {
                Button { open(mine) } label: {
                    ImasQuietNoteCard(title: mine.title, preview: mine.preview, meta: Self.meta(mine))
                }
                .buttonStyle(.plain)
                ImasQuietMoreCell(title: String(localized: L10n.Events.reportEdit)) { Task { await report.startWriting(showId: show.id) } }
                    .imasQuietDivider()
            } else {
                ImasQuietNavCell(systemImage: "note.text", title: String(localized: L10n.Events.reportWrite)) {
                    Task { await report.startWriting(showId: show.id) }
                }
            }
        }
        .quietRow(top: ImasQuiet.groupTop)
    }

    // MARK: 折ったサイリウム

    @ViewBuilder
    private var glowstickRows: some View {
        ImasQuietSectionHeader(
            glowstickHeading(),
            trailing: report.glowstickSummary
                .flatMap { glowstickTotalLine(total: $0.tally.total, songCount: $0.songCount) }
                .map { Text($0).monospacedDigit() }
        )
        .quietRow(top: ImasQuiet.sectionTop)
        let lastIndex = setlist.count - 1
        ForEach(Array(setlist.enumerated()), id: \.element.id) { index, item in
            glowstickRow(item: item, number: index + 1)
                .imasQuietDivider(index > 0)
                .imasQuietSegment(isFirst: index == 0, isLast: index == lastIndex)
                .quietRow(top: index == 0 ? ImasQuiet.groupTop : 0)
        }
    }

    private func glowstickRow(item: SetlistRow, number: Int) -> some View {
        let counts = UserMarkService.shared.glowstickCounts(setlistItemId: item.id)
        let total = counts.reduce(0) { $0 + Int($1.count) }
        let quick = Self.quickKind
        let quickCount = counts.first { $0.kind.key == quick?.key }.map { Int($0.count) } ?? 0
        let edit = { report.glowstickEdit = GlowstickEditTarget(setlistItemId: item.id, songTitle: item.songTitle) }
        return ImasQuietStepperRow(
            number: "\(number)",
            title: item.songTitle,
            count: total,
            // 数字の色は、いちばん多く折った色 (記録が無ければ押して足す色)。
            rgb: counts.max { $0.count < $1.count }?.kind.rgb ?? quick?.rgb ?? 0,
            isAtMax: quickCount >= Self.maxPerKind,
            onMinus: {
                // 押して足す色 (UO) が無く別の色だけなら、色ごとのシートで直す。
                guard let quick, quickCount > 0 else { edit(); return }
                try? UserMarkService.shared.addGlowstick(setlistItemId: item.id, kind: quick.key, delta: -1)
            },
            onPlus: {
                guard let quick else { return }
                try? UserMarkService.shared.addGlowstick(setlistItemId: item.id, kind: quick.key, delta: 1)
            },
            onLongPress: edit
        )
    }

    // MARK: みんなの参戦レポ

    @ViewBuilder
    private var othersRows: some View {
        ImasQuietSectionHeader(
            String(localized: L10n.Events.reportOthers),
            trailing: Text(String(localized: L10n.Events.count(count: report.others.count))).monospacedDigit()
        )
        .quietRow(top: ImasQuiet.sectionTop)
        ImasQuietGroup {
            ForEach(Array(report.others.prefix(ShowReportController.previewCount).enumerated()), id: \.element.id) { index, item in
                ShowReportNoteButton(item: item, report: report)
                    .imasQuietDivider(index > 0)
            }
            ImasQuietMoreCell(title: String(localized: L10n.Events.reportShowAll)) { report.showsAll = true }
                .imasQuietDivider()
        }
        .quietRow(top: ImasQuiet.groupTop)
    }

    private func open(_ item: NoteService.Item) {
        if let url = URL(string: noteWebUrlFor(id: item.id)) { openURL(url) }
    }

    /// 「あお・11/8・♥ 24」。
    static func meta(_ item: NoteService.Item) -> String {
        let day = item.publishedAt.prefix(10).split(separator: "-")
        let date = day.count == 3 ? "\(Int(day[1]) ?? 0)/\(Int(day[2]) ?? 0)" : ""
        return [item.author.name, date, "♥ \(item.likeCount ?? 0)"].filter { !$0.isEmpty }.joined(separator: "・")
    }
}

/// ほかの人の参戦レポ 1 件。押すとブログを読む (今のブログと同じく Web のページ)。長押しで通報。
struct ShowReportNoteButton: View {
    let item: NoteService.Item
    @Bindable var report: ShowReportController
    @Environment(\.openURL) private var openURL

    var body: some View {
        Button {
            AppAnalytics.tap("show_report.open_note")
            if let url = URL(string: noteWebUrlFor(id: item.id)) { openURL(url) }
        } label: {
            ImasQuietNoteCard(title: item.title, preview: item.preview, meta: ShowPageReportRows.meta(item))
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                AppAnalytics.tap("show_report.report_note")
                if AuthService.shared.isSignedIn { report.reporting = item } else { report.showLogin = true }
            } label: { Label(noteModerationTexts().reportAction, systemImage: "flag") }
        }
    }
}

/// この公演の参戦レポの全部 (「すべて見る」)。
struct ShowReportListSheet: View {
    @Bindable var report: ShowReportController
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                ImasQuietGroup {
                    ForEach(Array(report.others.enumerated()), id: \.element.id) { index, item in
                        ShowReportNoteButton(item: item, report: report)
                            .imasQuietDivider(index > 0)
                    }
                }
                .padding(.vertical, DS.Space.screen)
            }
            .background(DS.bg)
            .navigationTitle(String(localized: L10n.Events.reportOthers))
            .navigationBarTitleDisplayMode(.inline)
            .imasSheetToolbar(.read(onClose: { dismiss() }))
        }
    }
}

// MARK: - シート

/// 「参加レポ」タブが出すシートをまとめて付ける (画面の List に 1 回だけ)。
struct ShowReportPresentations: ViewModifier {
    @Bindable var report: ShowReportController
    let show: Show?

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $report.seatSheet) {
                if let show {
                    let texts = seenTexts(isUpcoming: show.date > JSTDay.today())
                    let needsRecord = !UserMarkService.shared.attendedTypes(entity: .show, id: show.id).contains(.live)
                    ImasQuietSeatSheet(
                        title: texts.seatTitle, cancelTitle: texts.cancelAction,
                        fieldLabel: texts.seatLabel, help: texts.seatHelp, submitTitle: texts.recordAction,
                        seat: $report.seatDraft,
                        onCancel: { report.seatSheet = false },
                        // 会場の記録がまだ無ければ記録ごと、あれば座席だけ直す。
                        onSubmit: { needsRecord ? report.recordVenue(show: show) : report.saveSeat(show: show) }
                    )
                }
            }
            .fullScreenCover(item: $report.editing) { request in
                NoteWritingSheet(request: request) {
                    if let show { Task { await report.load(showId: show.id) } }
                }
            }
            .sheet(isPresented: $report.showLogin) {
                LoginToEditSheet(onSignedIn: {
                    guard let show else { return }
                    Task {
                        // ログインして初めて自分の下書き・公開済みが分かるので、読んでから書く画面を開く。
                        await report.load(showId: show.id)
                        await report.startWriting(showId: show.id)
                    }
                })
            }
            .sheet(item: $report.reporting) { item in
                NoteReportSheet(noteId: item.id) { report.showsReported = true }
            }
            .alert(noteModerationTexts().reported, isPresented: $report.showsReported) {
                Button("OK", role: .cancel) {}
            }
            .sheet(isPresented: $report.showsAll) {
                ShowReportListSheet(report: report)
            }
            .sheet(item: $report.glowstickEdit, onDismiss: { report.applyPendingGlowsticks() }) { target in
                GlowstickEditSheet(target: target) { changed in
                    report.pendingGlowsticks = (target.setlistItemId, changed)
                }
            }
            .imasErrorAlert(String(localized: L10n.Events.reportOpenFailed), message: $report.errorMessage)
    }
}

extension View {
    /// 静かな一覧の行を List に置く (区切り線・地・OS の余白を消し、上下の間だけ渡す)。
    func quietRow(top: CGFloat = 0, bottom: CGFloat = 0) -> some View {
        listRowInsets(EdgeInsets(top: top, leading: 0, bottom: bottom, trailing: 0))
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
    }
}
