import SwiftUI

// =============================================================================
// 再生画面の部品 (docs/DESIGN_SYSTEM.md §2.14)
//
// ImasPlayerHead    頭の 1 段: ジャケ 44・曲名・歌手名・お気に入り・閉じる。ほかのボタンを足さない。
// ImasPlayerSwitch  下の端の切り替え 1 つ (記号の下に 11 の文字)。押せないものは薄くし、場所は動かさない。
// ImasPlayerJacket  真ん中のジャケット 326 と曲名 (狭い端末では左右 32 を残して縮める)。
// ImasPlayerTimes   経過と残り。試聴なら残りの前に「試聴」。
// ImasPlayerSection 区切りの段: 今の区切りの名前・くり返す・右端に今の行の ♥。
// ImasPlayerTrack   「次の曲」の 1 行。
// =============================================================================

/// 再生画面の頭。`title` が nil なら閉じるだけ (ジャケットの表示では、曲名を 2 回出さない)。
struct ImasPlayerHead<Media: View, Trailing: View>: View {
    let title: String?
    var subtitle: String? = nil
    @ViewBuilder var media: Media
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 12) {
            if let title {
                HStack(spacing: 12) {
                    media
                    VStack(alignment: .leading, spacing: 0) {
                        Text(title).imasQuiet(16, .bold, lineHeight: 21).lineLimit(1)
                        if let subtitle, !subtitle.isEmpty {
                            Text(subtitle).imasQuiet(13, lineHeight: 18, color: DS.ink2).lineLimit(1)
                        }
                    }
                }
                .accessibilityElement(children: .combine)
            }
            Spacer(minLength: 0)
            trailing
        }
        .frame(minHeight: 58)
        .padding(.leading, ImasQuiet.headInset)
        .padding(.trailing, 8)
    }
}

/// 再生画面の下の端の切り替え 1 つ。
struct ImasPlayerSwitch: View {
    let systemImage: String
    let title: String
    /// 読み上げる名前 (文字だけでは何か分からない・ほかのボタンと同じ名前になるとき)。
    var label: String? = nil
    var isOn: Bool = false

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: systemImage)
                .font(.imasScaled(18, weight: isOn ? .semibold : .regular))
                .frame(height: 24)
            Text(title)
                .font(.imasScaled(11, weight: isOn ? .semibold : .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .foregroundStyle(isOn ? DS.ink : DS.ink2)
        .frame(maxWidth: .infinity, minHeight: DS.Size.touch)
        .contentShape(Rectangle())
        .opacity(isEnabled ? 1 : 0.35)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label ?? title)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// 再生画面の真ん中のジャケット。下に曲名・歌手名・お気に入り、その下に `below` (今の行など)。
struct ImasPlayerJacket<Mark: View, Below: View>: View {
    let title: String
    var subtitle: String? = nil
    var seed: String? = nil
    var imageURL: URL? = nil
    /// ジャケットの後ろに敷く層 (小窓の元)。
    var source: AnyView? = nil
    @ViewBuilder var mark: Mark
    @ViewBuilder var below: Below

    /// ジャケットより下に残す高さ (曲名・歌手名・今の行)。
    @ScaledMetric(relativeTo: .body) private var textHeight: CGFloat = 176

    var body: some View {
        GeometryReader { geo in
            let side = max(120, min(326, geo.size.width - 64, geo.size.height - textHeight))
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                ImasArtwork(title: title, seed: seed, size: side, imageURL: imageURL)
                    .background { source }
                    .accessibilityHidden(true)
                HStack(alignment: .center, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.imasHeading(22, weight: .bold))
                            .foregroundStyle(DS.ink)
                            .lineLimit(2)
                            .minimumScaleFactor(0.75)
                            .accessibilityAddTraits(.isHeader)
                        if let subtitle, !subtitle.isEmpty {
                            Text(subtitle).imasQuiet(15, lineHeight: 21, color: DS.ink2).lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    mark
                }
                .padding(.top, 20)
                below
                    .frame(maxWidth: .infinity, minHeight: 72, alignment: .topLeading)
                    .padding(.top, 14)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 32)
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }
}

/// 経過と残り。
struct ImasPlayerTimes: View {
    let positionMs: Int
    let durationMs: Int
    /// 残りの前に添える印 (試聴)。
    var mark: String? = nil

    var body: some View {
        HStack(spacing: 6) {
            Text(Self.clock(positionMs))
            Spacer(minLength: 0)
            if let mark { Text(mark).fontWeight(.semibold).foregroundStyle(DS.ink2) }
            Text("-" + Self.clock(max(0, durationMs - positionMs)))
        }
        .font(.imasScaled(12, weight: .medium))
        .monospacedDigit()
        .foregroundStyle(DS.ink3)
        .accessibilityElement(children: .combine)
    }

    static func clock(_ ms: Int) -> String {
        let s = max(0, ms) / 1000
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}

/// 区切りの段。名前が無いときも高さは変えない (帯と操作が上下に動かないように)。
struct ImasPlayerSection: View {
    let name: String?
    /// くり返しているか。nil ならボタンを出さない (くり返せない区切り)。
    let isLooping: Bool?
    let loopTitle: String
    let isLiked: Bool
    let likeLabel: String
    /// 今の行に付けられるか (間奏など歌が無いときは押せない)。
    let canLike: Bool
    let onLoop: () -> Void
    let onLike: () -> Void

    @Environment(\.imasTheme) private var theme

    var body: some View {
        HStack(spacing: 10) {
            if let name { Text(name).imasQuiet(15, .semibold, lineHeight: 21).lineLimit(1) }
            if let isLooping {
                Button(action: onLoop) {
                    HStack(spacing: 5) {
                        Image(systemName: "repeat").font(.imasScaled(12, weight: .semibold))
                        Text(loopTitle).font(.imasScaled(13, weight: .semibold)).lineLimit(1)
                    }
                    .foregroundStyle(isLooping ? DS.onSys : DS.ink)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 32)
                    .background(isLooping ? DS.sys : DS.fill, in: Capsule())
                    .frame(minHeight: DS.Size.touch)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.imasPress)
                .accessibilityAddTraits(isLooping ? .isSelected : [])
            }
            Spacer(minLength: 0)
            Button(action: onLike) {
                Image(systemName: isLiked ? "heart.fill" : "heart")
                    .font(.imasScaled(20, weight: isLiked ? .semibold : .regular))
                    .foregroundStyle(isLiked ? theme.accent : DS.ink2)
                    .symbolEffect(.bounce, value: isLiked)
                    .frame(minWidth: DS.Size.touch, minHeight: DS.Size.touch)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.imasPress)
            .disabled(!canLike)
            .opacity(canLike ? 1 : 0.35)
            .accessibilityLabel(likeLabel)
        }
        .frame(minHeight: DS.Size.touch)
    }
}

/// 「次の曲」の 1 行: ジャケ 44・曲名・歌手名 (足された曲は理由)。右端につかむ印。
struct ImasPlayerTrack: View {
    let title: String
    var subtitle: String? = nil
    var seed: String? = nil
    var imageURL: URL? = nil
    /// 並びを変えられるとき (外すボタンとつかむ印を出す)。
    var onRemove: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 12) {
            ImasArtwork(title: title, seed: seed, size: 44, imageURL: imageURL)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(title).imasQuiet(15, .medium, lineHeight: 21).lineLimit(1)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle).imasQuiet(13, lineHeight: 18, color: DS.ink2).lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let onRemove {
                ImasIconButton(systemImage: "minus.circle", label: String(localized: L10n.Design.queueRemoveA11y),
                               size: .small, style: .plain, action: onRemove)
                Image(systemName: "line.3.horizontal")
                    .font(.imasScaled(14, weight: .medium))
                    .foregroundStyle(DS.ink3)
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
    }
}
