import SwiftUI

/// スケジュールに出す予定の種類。切り替えるとすぐ下の画面に効く。
struct CalendarFilterSheet: View {
    @Environment(\.dismiss) private var dismiss

    @AppStorage("calendar_show_shows") private var showShows = true
    @AppStorage("calendar_show_releases") private var showReleases = true
    @AppStorage("calendar_show_birthdays") private var showBirthdays = false
    @AppStorage("calendar_show_staff_birthdays") private var showStaffBirthdays = false
    @AppStorage("calendar_show_anniversaries") private var showAnniversaries = true
    @AppStorage("calendar_show_tickets") private var showTickets = true
    @AppStorage("calendar_show_personal") private var showPersonal = false

    @State private var showPermissionAlert = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            List {
                ImasListSection {
                    ImasToggleRow(title: String(localized: L10n.Calendar.filterShow), systemImage: "music.mic", isOn: $showShows)
                    ImasToggleRow(title: String(localized: L10n.Calendar.ticketTitle), systemImage: "ticket", isOn: $showTickets)
                    ImasToggleRow(title: String(localized: L10n.Calendar.filterRelease), systemImage: "opticaldisc", isOn: $showReleases)
                    ImasToggleRow(title: String(localized: L10n.Calendar.filterAnniversary), systemImage: "sparkles", isOn: $showAnniversaries)
                    ImasToggleRow(title: String(localized: L10n.Calendar.filterBirthday), systemImage: "gift", isOn: $showBirthdays)
                    ImasToggleRow(title: String(localized: L10n.Calendar.filterStaff), systemImage: "person.text.rectangle", isOn: $showStaffBirthdays)
                    ImasToggleRow(title: String(localized: L10n.Calendar.filterPersonal),
                                  subtitle: String(localized: L10n.Calendar.filterPersonalNote),
                                  systemImage: "person.crop.circle", isOn: personal)
                }
            }
            .imasFilterSheetChrome()
            .imasSheetToolbar(.read(onClose: { dismiss() }))
        }
        .presentationDetents([.medium, .large])
        .alert(String(localized: L10n.Calendar.personalDeniedTitle), isPresented: $showPermissionAlert) {
            Button(String(localized: L10n.Common.actionOpenSettings)) {
                if let url = CalendarImportService.shared.settingsURL { UIApplication.shared.open(url) }
            }
            Button(String(localized: L10n.Common.actionCancel), role: .cancel) {}
        } message: {
            Text(String(localized: L10n.Calendar.personalDeniedMessage))
        }
        .alert(
            String(localized: L10n.Calendar.personalLoadFailed),
            isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    /// マイ予定は、端末のカレンダーを読む許可が取れてからオンにする。
    private var personal: Binding<Bool> {
        Binding(get: { showPersonal }, set: { on in
            guard on else {
                showPersonal = false
                return
            }
            Task {
                do {
                    if try await CalendarImportService.shared.ensureFullAccess() {
                        showPersonal = true
                    } else {
                        showPermissionAlert = true
                    }
                } catch {
                    errorMessage = error.localizedDescription
                }
            }
        })
    }
}
