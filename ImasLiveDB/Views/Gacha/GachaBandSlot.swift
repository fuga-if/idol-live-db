import SwiftUI

/// アプリを開いたとき、タブバーの上に出す称号ガチャの帯。今日の無料の 10 連が残っている間だけ、1 日 1 回。
/// × で閉じるか、「引く」で移ると、その日はもう出さない。出すかどうかはコア (`gacha_shows_entry_band`)。
struct GachaBandSlot: View {
    @State private var store = GachaStore.shared
    @State private var arts = GachaArtStore.shared

    var body: some View {
        if store.showsBand, !arts.entry.isEmpty {
            ImasGachaBand(art: arts.bandArt) {
                AppAnalytics.tap("gacha_band.draw")
                store.closeBand()
                SideMenuState.shared.destination = .gacha
            } onClose: {
                AppAnalytics.tap("gacha_band.close")
                withAnimation(.imasStandard) { store.closeBand() }
            }
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
}
