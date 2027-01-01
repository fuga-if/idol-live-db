import SwiftUI

// =============================================================================
// 曲の詳細の頭 (docs/DESIGN_SYSTEM.md §2.13)
//
// ImasSongHead     ジャケを左、種類・曲名・歌った人を右。
// ImasActionTile   頭の操作の段の、記号だけの四角いボタン (お気に入り・プレイリスト・カード所持)。
//                  主の操作は `ImasButton(size: .bar)` を隣に置く。高さは同じ 46。
// ImasFillButton   記号と短い言葉のボタン。歌詞の上の段 (再生画面で見る・カラオケ)。
// ImasMenuGlyph    メニューの見出しの記号 (鉛筆)。
// ImasFactLine     数を文字の 1 行で (披露 29回　回収 7回　最後 2026年7月)。
// ImasCompactTitle 頭が流れて見えなくなったあと、ナビバーに出す小さいジャケと曲名。
// =============================================================================

/// 曲の詳細の頭。
struct ImasSongHead<Media: View, Facts: View>: View {
    /// 種類とブランド (`オリジナル ・ シャニマス`)。
    var eyebrow: String? = nil
    let title: String
    @ViewBuilder var media: Media
    /// 曲名の下 (歌った人・再生時間・補足)。
    @ViewBuilder var facts: Facts

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // 字がとても大きいときは縦に積む (横に並べると曲名が 1 字ずつ折れる)。
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 18))
        layout {
            media
            VStack(alignment: .leading, spacing: 4) {
                if let eyebrow {
                    Text(eyebrow).imasQuiet(13, lineHeight: 18, color: DS.ink2).lineLimit(1)
                }
                Text(title)
                    .font(.imasHeading(22, weight: .bold))
                    .foregroundStyle(DS.ink)
                    .lineLimit(3)
                    .minimumScaleFactor(0.8)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                facts
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, ImasQuiet.headInset)
        .padding(.top, 12)
    }
}

/// 頭の操作の段の、記号だけの四角いボタン。高さ 46。
struct ImasActionTile: View {
    let systemImage: String
    /// 読み上げる名前。
    let label: String
    var isOn: Bool = false
    /// 付いているときの記号の色。
    var onColor: Color = DS.ink
    /// 記号の横に小さく添える数 (みんなのお気に入り)。
    var count: Int? = nil
    let action: () -> Void

    @ScaledMetric(relativeTo: .body) private var side: CGFloat = ImasButtonSize.bar.height

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: systemImage)
                    .font(.imasScaled(18, weight: isOn ? .semibold : .regular))
                    .foregroundStyle(isOn ? onColor : DS.ink)
                    .symbolEffect(.bounce, value: isOn)
                if let count {
                    Text(count.formatted())
                        .font(.imasScaled(13, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(DS.ink2)
                        .contentTransition(.numericText(value: Double(count)))
                }
            }
            .padding(.horizontal, count == nil ? 0 : 12)
            .frame(minWidth: side, minHeight: side)
            .background(DS.fill, in: RoundedRectangle(cornerRadius: ImasButtonSize.bar.cornerRadius, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.imasPress)
        .sensoryFeedback(.impact(weight: .light), trigger: isOn)
        .accessibilityLabel(label)
        .accessibilityValue(count.map { String(localized: L10n.Design.peopleA11y(count: $0)) } ?? "")
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// 記号と短い言葉のボタン (`再生画面で見る`・`カラオケ`)。高さ 44・角丸 12 の灰の地。
/// 中身の上の 1 段に、左から並べる。
struct ImasFillButton: View {
    let systemImage: String
    let title: String
    let action: () -> Void

    @ScaledMetric(relativeTo: .body) private var height: CGFloat = DS.Size.touch

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: systemImage).font(.imasScaled(15, weight: .semibold))
                Text(title).font(.imasScaled(14, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8)
            }
            .foregroundStyle(DS.ink)
            .padding(.horizontal, 14)
            .frame(minHeight: height)
            .background(DS.fill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.imasPress)
        .accessibilityLabel(title)
    }
}

/// `Menu` の見出しにする、地の無い記号 (鉛筆・その他)。押せる所は 44。
struct ImasMenuGlyph: View {
    let systemImage: String
    /// 読み上げる名前。
    let label: String

    var body: some View {
        Image(systemName: systemImage)
            .font(.imasScaled(18, weight: .medium))
            .foregroundStyle(DS.ink2)
            .frame(minWidth: DS.Size.touch, minHeight: DS.Size.touch)
            .contentShape(Rectangle())
            .accessibilityLabel(label)
    }
}

/// 数を文字の 1 行で。入りきらない幅では縦に積む。
struct ImasFactLine: View {
    struct Fact: Identifiable {
        let label: String
        let value: String
        var id: String { label }
    }

    let facts: [Fact]

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 20) { ForEach(facts) { item($0) } }
            VStack(alignment: .leading, spacing: 4) { ForEach(facts) { item($0) } }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func item(_ fact: Fact) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(fact.label).imasQuiet(13, color: DS.ink2)
            Text(fact.value).imasQuiet(15, .semibold).monospacedDigit()
        }
        .lineLimit(1)
        .fixedSize()
        .accessibilityElement(children: .combine)
    }
}

/// ナビバーに出す小さいジャケと名前。頭が見えている間は `isShown` を false にする。
struct ImasCompactTitle: View {
    let title: String
    var seed: String? = nil
    var imageURL: URL? = nil
    let isShown: Bool

    var body: some View {
        HStack(spacing: 8) {
            ImasArtwork(title: title, seed: seed, size: 28, imageURL: imageURL)
            Text(title).imasQuiet(15, .semibold).lineLimit(1)
        }
        .opacity(isShown ? 1 : 0)
        .animation(.easeOut(duration: 0.15), value: isShown)
        .accessibilityHidden(!isShown)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
    }
}
