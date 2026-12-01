import NukeUI
import SwiftUI

// =============================================================================
// ファンアートの部品 (docs/DESIGN_SYSTEM.md §6.18)
//
// 用途      ImasFanartThumb   絵 1 枚 (縦横比を保つ / 段の 3 枚は 3:4 に切る)。紙に貼った絵の見立てで細い線の縁。
//           ImasFanartBoard   一覧の石垣 (2 列)。どの絵をどの列に積むかはコア (`fanartBoardLayout`)。
//           ImasFanartStrip   詳細の段の 3 枚 (3:4 に切って横に並べる)。
//           ImasFanartTag     作品に付いたアイドル・曲・公演の札。行頭の色の帯 + アイコン (アイドルは写真か判子)。
//           ImasFanartCredit  作品の作者と元の投稿 (いちばん目立たせる) と ♡。
//           ImasHeartButton   ♡ と数。押すと担当色で塗る。
//           ImasZoomableImage 作品を大きく見せる。ピンチで拡大、ダブルタップで ♡ (♡ が浮いて消える)。
// 使わない  ジャケ → ImasArtwork / 参考動画 → ImasVideoThumbnail / 端末に置いた写真 → GallerySectionView
// 状態      読み込み中・読めないとき = 面の中の面 (DS.surface2) の地だけ。確認待ちの札は ImasMediaBadge を重ねる。
// やらない  丸いチップ (タグはアイドルの色の帯が入った四角い札)。保存・共有のボタン (作者の権利のため)。
// =============================================================================

// MARK: - 絵 1 枚

struct ImasFanartThumb: View {
    let url: URL?
    /// 手元の画像 (投稿する前の見本)。あれば url より優先。
    var localImage: UIImage? = nil
    /// 縦 ÷ 横。
    var aspect: CGFloat = 1
    /// 枠の縦 ÷ 横を決めて切る (段の 3 枚は 4/3)。nil なら絵の比のまま。
    var cropAspect: CGFloat? = nil
    /// 左上に重ねる札 (確認待ちなど)。
    var badge: String? = nil
    var accessibilityLabel: String = "ファンアート"

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: DS.rTag, style: .continuous)
        Color.clear
            .aspectRatio(1 / max(0.25, min(4, cropAspect ?? aspect)), contentMode: .fit)
            .overlay {
                if let localImage {
                    Image(uiImage: localImage).resizable().aspectRatio(contentMode: .fill)
                } else {
                    LazyImage(url: url) { state in
                        if let image = state.image {
                            image.resizable().aspectRatio(contentMode: .fill)
                        } else {
                            Rectangle().fill(DS.surface2)
                        }
                    }
                }
            }
            .clipShape(shape)
            .overlay { shape.strokeBorder(DS.line, lineWidth: 0.5) }
            .overlay(alignment: .topLeading) {
                if let badge { ImasMediaBadge(systemImage: "clock", label: badge).padding(DS.Space.gapTight) }
            }
            .contentShape(shape)
            .accessibilityElement()
            .accessibilityLabel(accessibilityLabel)
            .accessibilityAddTraits(.isImage)
    }
}

// MARK: - 石垣

/// 縦横比を保って 2 列に積む。`columns` は列ごとの `items` の添字 (コアの `fanartBoardLayout`)。
struct ImasFanartBoard<Item: Identifiable, Cell: View>: View {
    let items: [Item]
    let columns: [[Int]]
    @ViewBuilder let cell: (Item) -> Cell

    var body: some View {
        HStack(alignment: .top, spacing: DS.Space.gapTight) {
            ForEach(columns.indices, id: \.self) { c in
                LazyVStack(spacing: DS.Space.gapTight) {
                    ForEach(columns[c].filter { $0 < items.count }, id: \.self) { i in
                        cell(items[i])
                    }
                }
                .frame(maxWidth: .infinity, alignment: .top)
            }
        }
    }
}

// MARK: - 段の 3 枚

/// 詳細の段。3 枚を 3:4 に切って横に並べる (足りないときも 1 枚の幅は 3 等分のまま)。
struct ImasFanartStrip: View {
    let urls: [URL?]
    /// 読み上げ (題と作者)。無ければ「ファンアート」。
    var labels: [String] = []
    let onTap: (Int) -> Void

    var body: some View {
        HStack(spacing: DS.Space.gapTight) {
            ForEach(0..<3, id: \.self) { i in
                if i < urls.count {
                    Button { onTap(i) } label: {
                        ImasFanartThumb(url: urls[i], cropAspect: 4.0 / 3.0,
                                        accessibilityLabel: i < labels.count && !labels[i].isEmpty ? labels[i] : "ファンアート")
                    }
                    .buttonStyle(.imasPress)
                } else {
                    Color.clear.aspectRatio(3.0 / 4.0, contentMode: .fit)
                }
            }
        }
    }
}

// MARK: - 札

/// 作品に付いたアイドル・曲・公演の札。押すとその詳細へ (押せるかは呼び出し側の Button)。
struct ImasFanartTag: View {
    enum Kind {
        /// アイドル。アイコン (写真か略称の判子) を必ず出す。
        case idol(iconLabel: String, imageURL: URL?)
        case song
        case show
    }

    let text: String
    let kind: Kind
    var seed: String? = nil
    var brand: String? = nil
    /// 渡すと末尾に × を出し、押すと外す (投稿の画面)。
    var onRemove: (() -> Void)? = nil

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: DS.rTag, style: .continuous)
        HStack(spacing: DS.Space.gap) {
            ImasLeadBar(seed: seed, brand: brand)
                .frame(maxHeight: .infinity)
            switch kind {
            case .idol(let label, let url):
                ImasAvatar(label: label, seed: seed, brand: brand, size: 22, imageURL: url, reservesPickRing: false)
            case .song:
                Image(systemName: "music.note").font(.imasScaled(12, weight: .semibold)).foregroundStyle(DS.ink2)
            case .show:
                Image(systemName: "ticket").font(.imasScaled(12, weight: .semibold)).foregroundStyle(DS.ink2)
            }
            Text(text)
                .font(ImasTextRole.chip.font)
                .foregroundStyle(DS.ink)
                .lineLimit(1)
                .padding(.trailing, onRemove == nil ? DS.Space.gapLoose : 0)
            if let onRemove {
                Button(action: onRemove) {
                    Image(systemName: "xmark")
                        .font(.imasScaled(11, weight: .bold))
                        .foregroundStyle(DS.ink2)
                        .frame(width: DS.Size.chip, height: DS.Size.chip)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(text) を外す")
            }
        }
        .frame(minHeight: DS.Size.chip)
        .fixedSize(horizontal: false, vertical: true)
        .background(DS.surface, in: shape)
        .overlay { shape.strokeBorder(DS.line, lineWidth: 1) }
        .clipShape(shape)
        .contentShape(shape)
    }
}

// MARK: - ♡

struct ImasHeartButton: View {
    let isOn: Bool
    let count: Int
    var isBusy: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: DS.Space.gapTight) {
                Image(systemName: isOn ? "heart.fill" : "heart")
                    .font(.imasScaled(20, weight: isOn ? .semibold : .regular))
                    .foregroundStyle(isOn ? DS.pick : DS.ink2)
                    .contentTransition(.symbolEffect(.replace))
                if count > 0 {
                    Text("\(count)").font(ImasNumeralSize.small.font).foregroundStyle(DS.ink2)
                }
            }
            .frame(minWidth: DS.Size.touch, minHeight: DS.Size.touch)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isBusy)
        .sensoryFeedback(.impact(weight: .light), trigger: isOn)
        .accessibilityLabel(isOn ? "♡ を外す" : "♡ を付ける")
        .accessibilityValue("\(count)")
    }
}

// MARK: - 作者と元の投稿

/// 作品の下に置く作者の欄。上下を墨の線で挟み、作者名を大きく、元の投稿へのボタンを全幅で。
struct ImasFanartCredit: View {
    let artistName: String
    /// 「2026年11月20日」。
    var date: String? = nil
    /// 「pixiv で元の投稿を見る」。無ければボタンを出さない。
    var sourceTitle: String? = nil
    let isLiked: Bool
    let likeCount: Int
    var isLikeBusy: Bool = false
    let onArtist: () -> Void
    var onSource: (() -> Void)? = nil
    /// nil なら ♡ を出さない (確認待ちの自分の絵など)。
    let onLike: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.gapLoose) {
            HStack(alignment: .center, spacing: DS.Space.gap) {
                Button(action: onArtist) {
                    VStack(alignment: .leading, spacing: DS.Space.gapTight) {
                        Text("ARTIST").imasText(.imprint, color: DS.ink3)
                        HStack(alignment: .firstTextBaseline, spacing: DS.Space.gapTight) {
                            Text(artistName).font(.imasHeading(20, weight: .heavy)).foregroundStyle(DS.ink)
                            Text("さんの作品").font(.imasSubhead).foregroundStyle(DS.ink2)
                            Image(systemName: "chevron.right").font(.imasScaled(11, weight: .semibold)).foregroundStyle(DS.ink3)
                        }
                        if let date { Text(date).imasText(.meta) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(artistName) さんの作品。作者のページへ")
                if let onLike {
                    ImasHeartButton(isOn: isLiked, count: likeCount, isBusy: isLikeBusy, action: onLike)
                }
            }
            if let sourceTitle, let onSource {
                Button(action: onSource) {
                    Label(sourceTitle, systemImage: "arrow.up.right.square")
                }
                .buttonStyle(.imas(.secondary, size: .medium, fillsWidth: true))
            }
        }
        .padding(.vertical, DS.Space.gapLoose)
        .overlay(alignment: .top) { Rectangle().fill(DS.ink).frame(height: 1) }
        .overlay(alignment: .bottom) { Rectangle().fill(DS.ink).frame(height: 1) }
    }
}

// MARK: - 大きく見せる

/// 作品 1 枚を大きく。ピンチで拡大 (1〜4 倍、離すと 1 倍未満は戻る)、拡大中は指で動かせる。
/// ダブルタップで `onDoubleTap` (♡) を呼び、♡ が浮いて消える。
struct ImasZoomableImage: View {
    let url: URL?
    /// 縦 ÷ 横。
    let aspect: CGFloat
    var onDoubleTap: (() -> Void)? = nil

    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero
    @State private var heartPulse = 0
    @State private var showsHeart = false
    @State private var frameSize: CGSize = .zero
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Color.clear
            .aspectRatio(1 / max(0.25, min(4, aspect)), contentMode: .fit)
            .overlay {
                LazyImage(url: url) { state in
                    if let image = state.image {
                        image.resizable().aspectRatio(contentMode: .fit)
                    } else {
                        Rectangle().fill(DS.surface2)
                    }
                }
                .scaleEffect(scale)
                .offset(offset)
            }
            .clipped()
            .onGeometryChange(for: CGSize.self) { $0.size } action: { frameSize = $0 }
            .overlay {
                Image(systemName: "heart.fill")
                    .font(.imasScaled(84, weight: .bold))
                    .foregroundStyle(DS.pick)
                    .scaleEffect(showsHeart ? 1 : 0.4)
                    .opacity(showsHeart ? 0.95 : 0)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
            .onTapGesture(count: 2) {
                onDoubleTap?()
                heartPulse += 1
                withAnimation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.55)) { showsHeart = true }
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(650))
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.25)) { showsHeart = false }
                }
            }
            .sensoryFeedback(.impact(weight: .medium), trigger: heartPulse)
            .gesture(
                MagnifyGesture()
                    .onChanged { v in scale = min(4, max(0.8, lastScale * v.magnification)) }
                    .onEnded { _ in
                        withAnimation(.imasStandard) {
                            if scale <= 1 { scale = 1; offset = .zero; lastOffset = .zero }
                        }
                        lastScale = scale
                    }
            )
            .highPriorityGesture(scale > 1 ? panGesture : nil)
            .accessibilityElement()
            .accessibilityAddTraits(.isImage)
            .accessibilityAction(named: "♡") { onDoubleTap?() }
    }

    /// 拡大中に指で動かす。絵が枠の外へ抜けない範囲 (拡大で増えた分の半分) に収める。
    private var panGesture: some Gesture {
        DragGesture()
            .onChanged { v in
                let limitX = (scale - 1) * frameSize.width / 2
                let limitY = (scale - 1) * frameSize.height / 2
                offset = CGSize(
                    width: min(limitX, max(-limitX, lastOffset.width + v.translation.width)),
                    height: min(limitY, max(-limitY, lastOffset.height + v.translation.height)))
            }
            .onEnded { _ in lastOffset = offset }
    }
}

// MARK: - 段の進み

/// 3 段ほどの手順の進み (① 画像 — ② タグ — ③ 確認)。今の段は墨の太字と下線、済んだ段は ✓、先の段は薄く。
/// 済んだ段は押すと戻れる (`onSelect`)。
struct ImasStepIndicator: View {
    let labels: [String]
    let current: Int
    var onSelect: ((Int) -> Void)? = nil

    var body: some View {
        HStack(spacing: DS.Space.gap) {
            ForEach(labels.indices, id: \.self) { i in
                if i > 0 {
                    Rectangle().fill(DS.line).frame(height: 1).frame(maxWidth: .infinity)
                }
                Button { onSelect?(i) } label: {
                    HStack(spacing: DS.Space.gapTight) {
                        Text(i < current ? "✓" : "\(i + 1)").font(ImasNumeralSize.small.font)
                        Text(labels[i]).font(.imasSubhead.weight(i == current ? .bold : .regular))
                    }
                    .foregroundStyle(i == current ? DS.ink : (i < current ? DS.ink2 : DS.ink3))
                    .padding(.bottom, DS.Space.gapTight)
                    .overlay(alignment: .bottom) {
                        if i == current { Rectangle().fill(DS.ink).frame(height: 2) }
                    }
                }
                .buttonStyle(.plain)
                .disabled(i >= current || onSelect == nil)
                .accessibilityLabel("\(i + 1) \(labels[i])")
                .accessibilityAddTraits(i == current ? .isSelected : [])
            }
        }
    }
}
