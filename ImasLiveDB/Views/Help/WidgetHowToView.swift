import SwiftUI

/// 担当画像ウィジェットの使い方を、各ステップのイラスト付きで案内する画面。
/// ヘルプ → 「担当ウィジェットの使い方」から開く。
struct WidgetHowToView: View {
    @Environment(\.colorScheme) private var scheme

    private var pink: ImasTheme { ImasTheme.derive(seed: "#FF4D8C", scheme: scheme) }
    private var purple: ImasTheme { ImasTheme.derive(seed: "#8C59F2", scheme: scheme) }

    var body: some View {
        ImasPage {
            header

            ImasCard {
                ImasStepList(steps: [
                    .init(title: String(localized: L10n.Help.widgetStepImageTitle),
                          detail: String(localized: L10n.Help.widgetStepImageDetail)) {
                        addImageArt
                    },
                ], startIndex: 1)
            }

            ImasCard {
                ImasStepList(steps: [
                    .init(title: String(localized: L10n.Help.widgetStepAddTitle),
                          detail: String(localized: L10n.Help.widgetStepAddDetail)) {
                        homeAddArt
                    },
                ], startIndex: 2)
            }

            ImasCard {
                ImasStepList(steps: [
                    .init(title: String(localized: L10n.Help.widgetStepSearchTitle),
                          detail: String(localized: L10n.Help.widgetStepSearchDetail)) {
                        searchArt
                    },
                ], startIndex: 3)
            }

            ImasCard {
                ImasStepList(steps: [
                    .init(title: String(localized: L10n.Help.widgetStepPickTitle),
                          detail: String(localized: L10n.Help.widgetStepPickDetail)) {
                        editArt
                    },
                ], startIndex: 4)
            }

            ImasCard {
                ImasStepList(steps: [
                    .init(title: String(localized: L10n.Help.widgetStepTapTitle),
                          detail: String(localized: L10n.Help.widgetStepTapDetail)) {
                        tapArt
                    },
                ], startIndex: 5)
            }

            tips
        }
        .navigationTitle(String(localized: L10n.Help.widgetTitle))
        .navigationBarTitleDisplayMode(.inline)
        .trackScreen("widget_how_to")
    }

    // MARK: - Header / Tips

    private var header: some View {
        VStack(spacing: DS.Space.gap) {
            phoneFrame { imageFill }
                .frame(width: 120, height: 120)
            Text(String(localized: L10n.Help.widgetLead)).imasText(.cardTitle)
            Text(String(localized: L10n.Help.widgetLeadDetail))
                .imasText(.note)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, DS.Space.gap)
    }

    private var tips: some View {
        ImasCard {
            VStack(alignment: .leading, spacing: DS.Space.gap) {
                Label(String(localized: L10n.Help.widgetTipRefresh), systemImage: "arrow.triangle.2.circlepath")
                Label(String(localized: L10n.Help.widgetTipLock), systemImage: "lock.iphone")
            }
            .imasText(.note)
        }
    }

    // MARK: - Illustrations

    /// 端末/ウィジェットらしい角丸フレーム (実機の角丸を模した図解なので RoundedRectangle を使う)。
    private func phoneFrame<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var imageFill: some View {
        ZStack {
            pink.accent.opacity(0.85)
            Image(systemName: "person.fill")
                .font(ImasTextRole.heroTitle.font)
                .foregroundStyle(pink.onAccent.opacity(0.9))
                .offset(y: 6)
        }
    }

    private var addImageArt: some View {
        ZStack(alignment: .bottomTrailing) {
            phoneFrame { imageFill }
                .frame(width: 92, height: 92)
            Image(systemName: "plus.circle.fill")
                .font(ImasNumeralSize.large.font)
                .symbolRenderingMode(.palette)
                .foregroundStyle(DS.ticket, .green)
                .offset(x: 6, y: 6)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 140)
    }

    private var homeAddArt: some View {
        ZStack(alignment: .topLeading) {
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(34), spacing: DS.Space.gap), count: 3),
                      spacing: DS.Space.gap) {
                ForEach(0..<6, id: \.self) { _ in
                    // ホーム画面のアプリアイコンの実形状を模した図解。
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(DS.fill)
                        .frame(width: 34, height: 34)
                }
            }
            .frame(width: 122)
            Image(systemName: "plus.circle.fill")
                .font(ImasNumeralSize.large.font)
                .symbolRenderingMode(.palette)
                .foregroundStyle(DS.ticket, purple.accent)
                .offset(x: -10, y: -10)
        }
        .padding(.top, DS.Space.gapTight)
        .frame(maxWidth: .infinity)
        .frame(height: 140)
    }

    private var searchArt: some View {
        VStack(spacing: DS.Space.rowGap) {
            HStack(spacing: DS.Space.gap) {
                Image(systemName: "magnifyingglass").foregroundStyle(DS.ink2)
                Text(String(localized: L10n.Common.myPick)).imasText(.value)
                Spacer()
            }
            // 検索欄の実形状を模した図解。
            .padding(.horizontal, DS.Space.rowGap).padding(.vertical, DS.Space.gap)
            .background(DS.fill, in: Capsule())
            .frame(width: 150)
            phoneFrame { imageFill }.frame(width: 64, height: 64)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 140)
    }

    private var editArt: some View {
        HStack(spacing: DS.Space.rowGap) {
            phoneFrame { imageFill }.frame(width: 70, height: 70)
            Image(systemName: "arrow.right").foregroundStyle(DS.ink3)
            HStack(spacing: DS.Space.gap) {
                Image(systemName: "slider.horizontal.3")
                Text(String(localized: L10n.Common.actionEdit)).imasText(.chip)
            }
            // 編集ボタンの実形状を模した図解。
            .padding(.horizontal, DS.Space.rowGap).padding(.vertical, DS.Space.gap)
            .background(DS.fill, in: Capsule())
        }
        .frame(maxWidth: .infinity)
        .frame(height: 140)
    }

    private var tapArt: some View {
        ZStack(alignment: .bottomTrailing) {
            phoneFrame { imageFill }.frame(width: 92, height: 92)
            Image(systemName: "hand.tap.fill")
                .font(ImasNumeralSize.large.font)
                .foregroundStyle(DS.ticket)
                .offset(x: 8, y: 8)
        }
        .overlay(alignment: .topTrailing) {
            Image(systemName: "arrow.triangle.2.circlepath")
                .font(ImasTextRole.sectionTitle.font)
                .foregroundStyle(pink.accent)
                .offset(x: 10, y: -4)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 140)
    }
}

#Preview {
    NavigationStack { WidgetHowToView() }
}
