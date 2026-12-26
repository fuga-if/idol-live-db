import os
import SwiftUI

/// 担当アイドル (横メニューの「担当アイドル」)。入場証を縦に並べ、押すとアイドル詳細。
struct MyOshiView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var picks: [Idol] = []
    @State private var brands: [String: Brand] = [:]
    @State private var imageService = CustomImageService.shared
    @State private var isLoaded = false

    var body: some View {
        NavigationStack {
            ImasPage {
                if picks.isEmpty {
                    if isLoaded {
                        ImasCard {
                            ImasEmptyState(systemImage: "heart", title: String(localized: L10n.Mypage.oshiEmptyTitle),
                                           message: String(localized: L10n.Mypage.oshiEmptyMessage))
                        }
                    }
                } else {
                    VStack(spacing: DS.Space.gap) {
                        ForEach(picks) { idol in
                            let brand = brands[idol.brandId]
                            NavigationLink(value: idol) {
                                ImasPass(leftImprint: "PRODUCER PASS", rightImprint: String(localized: L10n.Common.myPick), title: idol.name,
                                         subtitle: metaLine(idol, brand: brand),
                                         seed: idol.color, brand: brand?.color, onOpen: nil) {
                                    // アイコンは写真か判子で必ず出す (担当なので二重の輪)。
                                    ImasAvatar(label: idol.shortName, seed: idol.color, brand: brand?.color,
                                               size: 60, isPick: true, imageURL: imageService.imageURL(for: idol.id))
                                }
                            }
                            .buttonStyle(.imasPress)
                        }
                    }
                }
            }
            .navigationTitle(String(localized: L10n.Mypage.oshiTitle))
            .navigationDestination(for: Idol.self) { IdolDetailView(idol: $0) }
            .imasSheetToolbar(.read(onClose: { dismiss() }))
            .task { await load() }
            .trackScreen("my_oshi")
        }
    }

    /// ブランド · CV。
    private func metaLine(_ idol: Idol, brand: Brand?) -> String {
        var parts: [String] = []
        if let name = brand?.shortName, !name.isEmpty { parts.append(name) }
        if let cv = VoiceActorDirectory.shared.current(for: idol.id), !cv.isEmpty { parts.append("CV \(cv)") }
        return parts.joined(separator: " · ")
    }

    private func load() async {
        defer { isLoaded = true }
        do {
            let c = AppContainer.shared
            brands = Dictionary(uniqueKeysWithValues: try await c.brandReading.brands().map { ($0.id, $0) })
            picks = try await c.idolReading.idols(ids: try await c.markReading.markedEntityIds(entity: .idol, kind: .myPick))
        } catch {
            Logger.database.error("load_failed my_oshi: \(error.localizedDescription)")
        }
    }
}
