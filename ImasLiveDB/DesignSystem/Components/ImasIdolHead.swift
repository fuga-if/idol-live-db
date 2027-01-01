import SwiftUI

// =============================================================================
// アイドルの詳細の頭 (docs/DESIGN_SYSTEM.md §2.15)
//
// ImasIdolHead   顔 84 を左、ブランド › ユニット・名前 26・よみ・CV と誕生日を右。名札の飾りは付けない。
// ImasCheckSlot  行の右端の ✓ (聴いた曲)。無いときも幅を取り、数の位置をそろえる。
// =============================================================================

/// アイドルの詳細の頭。担当・お気に入り・メモは下の `ImasMarkBar` に置く。
struct ImasIdolHead<IconAccessory: View>: View {
    let crumbs: [ImasQuietBreadcrumb.Crumb]
    let name: String
    var kana: String? = nil
    /// `CV 和久井優 ・ 5月4日`。
    var facts: String? = nil
    var seed: String? = nil
    var brand: String? = nil
    /// 判子に入れる短い名前。nil なら `name`。
    var iconLabel: String? = nil
    var imageURL: URL? = nil
    let isPick: Bool
    /// 名前を長押ししたときのコピー (名前・よみ・CV)。
    var copyItems: [CopyItem] = []
    /// 顔の右下に重ねるもの (写真を選ぶ口)。
    @ViewBuilder var iconAccessory: IconAccessory

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // 字がとても大きいときは縦に積む (横に並べると名前が 1 字ずつ折れる)。
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 14))
        layout {
            ImasAvatar(label: iconLabel ?? name, seed: seed, brand: brand, size: 84, isPick: isPick, imageURL: imageURL)
                .overlay(alignment: .bottomTrailing) { iconAccessory }
            VStack(alignment: .leading, spacing: 2) {
                if !crumbs.isEmpty { ImasQuietBreadcrumb(crumbs: crumbs) }
                Text(name)
                    .font(.imasHeading(26, weight: .bold))
                    .foregroundStyle(DS.ink)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .accessibilityAddTraits(.isHeader)
                    .imasCopyable(copyItems)
                if let kana { Text(kana).imasQuiet(13, lineHeight: 18, color: DS.ink2).lineLimit(1) }
                if let facts { Text(facts).imasQuiet(13, lineHeight: 18, color: DS.ink2).lineLimit(2) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, ImasQuiet.headInset)
        .padding(.top, 12)
    }
}

/// 行の右端の ✓。
struct ImasCheckSlot: View {
    let isOn: Bool
    /// 読み上げる言葉 (回収済)。付いているときだけ読む。
    let label: String

    @Environment(\.imasTheme) private var theme
    @ScaledMetric(relativeTo: .body) private var width: CGFloat = 18

    var body: some View {
        Image(systemName: "checkmark")
            .font(.imasScaled(13, weight: .bold))
            .foregroundStyle(theme.accent)
            .frame(width: width)
            .opacity(isOn ? 1 : 0)
            .accessibilityLabel(label)
            .accessibilityHidden(!isOn)
    }
}
