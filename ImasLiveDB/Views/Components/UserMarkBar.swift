import SwiftUI

/// 参加 / 視聴 / 円盤 / お気に入り / メモ / 座席 のマーキングバー。
/// 見た目は DesignSystem の `ImasMarkBar` (1 本の帯) + `ImasMarkTile` (ON は記号が実体の色で点く)。
struct UserMarkBar: View {
    let entity: UserMarkEntity
    let entityId: String
    let kinds: [UserMarkKind]
    /// テーマ色シード (公演/ライブのブランド色など)。ON 状態の発色に使う。
    var seed: String? = nil
    var brand: String? = nil
    /// `.attended` セルのタップを差し替える (イベントでは公演選択シートを開くため)。
    /// 指定時は通常のトグルではなく onAttendedTap を呼び、ON 状態は attendedIsOn で決める。
    var onAttendedTap: (() -> Void)? = nil
    var attendedIsOn: Bool = false
    /// `.watched` セルのタップを差し替える (ライブでは視聴した公演を選ぶシートを開く。視聴は公演の印)。
    var onWatchedTap: (() -> Void)? = nil
    var watchedIsOn: Bool = false

    @Environment(\.colorScheme) private var scheme
    @State private var showingNote = false
    @State private var noteDraft = ""
    @State private var showingSeat = false
    @State private var seatDraft = ""

    private let markService = UserMarkService.shared

    /// 座席は「参加」済みの公演でのみ意味があるので attended の時だけ出す。
    private var visibleKinds: [UserMarkKind] {
        kinds.filter { kind in
            kind != .seat || markService.bool(.attended, entity: entity, id: entityId)
        }
    }

    @Environment(\.imasTheme) private var envTheme

    var body: some View {
        // seed / brand を渡されたらその色、無ければ画面の実体色 (`.imasTheme`) を使う。
        let t = (seed != nil || brand != nil) ? ImasTheme.derive(seed: seed, brand: brand, scheme: scheme) : envTheme
        ImasMarkBar {
            ForEach(visibleKinds, id: \.self) { kind in
                cell(for: kind, theme: t)
            }
        }
        .environment(\.imasTheme, t)
        .sheet(isPresented: $showingNote) {
            NoteEditorSheet(entity: entity, entityId: entityId, draft: $noteDraft)
        }
        .sheet(isPresented: $showingSeat) {
            SeatEditorSheet(entity: entity, entityId: entityId, draft: $seatDraft)
        }
    }

    @ViewBuilder
    private func cell(for kind: UserMarkKind, theme t: ImasTheme) -> some View {
        switch kind {
        case .note:
            let hasNote = !(markService.note(entity: entity, id: entityId) ?? "").isEmpty
            markCell(
                icon: hasNote ? "note.text.badge.plus" : "note.text",
                label: String(localized: L10n.Components.note), isOn: hasNote, theme: t,
                a11y: hasNote ? String(localized: L10n.Events.filterHasNote) : String(localized: L10n.Components.note)
            ) {
                noteDraft = markService.note(entity: entity, id: entityId) ?? ""
                showingNote = true
            }
        case .seat:
            let seat = markService.seat(entity: entity, id: entityId) ?? ""
            let hasSeat = !seat.isEmpty
            markCell(
                icon: hasSeat ? UserMarkKind.seat.activeIcon : UserMarkKind.seat.icon,
                label: String(localized: L10n.Components.seatTitle), isOn: hasSeat, theme: t,
                a11y: hasSeat ? String(localized: L10n.Components.seatValueA11y(seat: seat)) : String(localized: L10n.Components.seatAddA11y)
            ) {
                seatDraft = seat
                showingSeat = true
            }
        case .attended where onAttendedTap != nil:
            // イベント用: タップで公演選択シートを開く (公演単位で参加管理)。ON は派生状態。
            markCell(
                icon: attendedIsOn ? UserMarkKind.attended.activeIcon : UserMarkKind.attended.icon,
                label: UserMarkKind.attended.label, isOn: attendedIsOn, theme: t,
                a11y: attendedIsOn ? String(localized: L10n.Components.attendanceEditShowsA11y) : String(localized: L10n.Components.attendancePickShowsA11y)
            ) {
                onAttendedTap?()
            }
        case .watched where onWatchedTap != nil:
            markCell(
                icon: watchedIsOn ? UserMarkKind.watched.activeIcon : UserMarkKind.watched.icon,
                label: UserMarkKind.watched.label, isOn: watchedIsOn, theme: t,
                a11y: watchedIsOn ? String(localized: L10n.Components.watchedEditShowsA11y) : String(localized: L10n.Components.watchedPickShowsA11y)
            ) {
                onWatchedTap?()
            }
        case .owned where entity == .event:
            // ライブの所有は「そのライブの円盤」。カード所持と同じ kind だが、ここでは円盤と言う。
            let isOn = markService.bool(.owned, entity: entity, id: entityId)
            markCell(
                icon: isOn ? "opticaldisc.fill" : "opticaldisc",
                label: String(localized: L10n.Components.discTitle), isOn: isOn, theme: t,
                a11y: isOn ? String(localized: L10n.Components.discOwnedA11y) : String(localized: L10n.Components.discNotOwnedA11y)
            ) {
                do {
                    try markService.toggle(.owned, entity: entity, id: entityId)
                } catch {
                    LocalWriteFailure.report(error, action: String(localized: L10n.Events.writeOwnedDisc))
                }
            }
        default:
            let isOn = markService.bool(kind, entity: entity, id: entityId)
            markCell(
                icon: isOn ? kind.activeIcon : kind.icon,
                label: kind.label, isOn: isOn, theme: t, a11y: kind.label
            ) {
                do {
                    try markService.toggle(kind, entity: entity, id: entityId)
                } catch {
                    LocalWriteFailure.report(error, action: String(localized: L10n.Components.writeToggle(kind: kind.label)))
                }
            }
        }
    }

    /// 印のタイル 1 つ (見た目は DesignSystem の `ImasMarkTile`)。
    private func markCell(icon: String, label: String, isOn: Bool, theme t: ImasTheme, a11y: String, action: @escaping () -> Void) -> some View {
        ImasMarkTile(systemImage: icon, label: label, isOn: isOn, accessibilityText: a11y, action: action)
    }
}
