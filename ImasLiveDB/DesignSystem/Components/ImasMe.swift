import SwiftUI

// =============================================================================
// 自分 (docs/DESIGN_SYSTEM.md §10.3)
//
// ImasMeAvatar      自分のアイコン。上げた写真があれば写真、無ければ頭文字の判子、サインインしていなければ人の記号。
//                   タブのルートの左上 (30、押すと横メニュー) と「自分」の画面の頭 (60)。
// ImasAvatarCropper プロフィール画像を丸に収めて切り抜く。指で動かし、2 本の指で大きさを変える。
//                   動かせる範囲と切り抜く四角はコア (user_avatar.rs)。
// ImasSideMenu      左から出る横メニュー (画面の 8 割・最大 360)。残りは暗く伏せた本体。押すか左へ払うと閉じる。
//                   紙の面に墨の文字。光・ぼかし・グラデーションは使わない。
// ImasSideMenuEdge  タブのルート画面の左端から右へ払って横メニューを開く口 (押し込んだ画面には付けない)。
// ImasSideMenuHeader 横メニューの頭 (自分のアイコン 56・表示名・@ID)。押すと「自分」の画面。
// =============================================================================

// MARK: - 自分のアイコン

/// 自分のアイコン。写真 (自前で上げたもの、無ければ Google ログインの写真) → 頭文字の判子 → サインインしていなければ人の記号。
/// 判子はアイドルの判子 (`ImasAvatar`) と同じ形で、色は環境の実体色。
struct ImasMeAvatar: View {
    /// 判子に書く 1 字 (コアの `userAvatarMonogram`)。nil はサインインしていない。
    let monogram: String?
    var imageURL: URL? = nil
    var size: CGFloat = 28

    var body: some View {
        if let monogram {
            ImasAvatar(label: monogram, size: size, imageURL: imageURL, reservesPickRing: false)
        } else {
            Image(systemName: "person.crop.circle")
                .resizable()
                .scaledToFit()
                .fontWeight(.light)
                .frame(width: size, height: size)
                .foregroundStyle(DS.ink2)
                .accessibilityLabel(String(localized: L10n.Design.meSignedOutA11y))
        }
    }
}

// MARK: - 切り抜き

/// プロフィール画像を丸に収めて切り抜く。枠は画面の幅いっぱいの正方形、丸の外は暗く伏せる。
/// 指で動かし、2 本の指で大きさを変える (動かせる範囲はコアが収める = 丸に空きができない)。
/// 決めたら元の画像の px の四角 (`UserAvatarCropRect`) を返す。縮めて JPEG にするのは呼ぶ側。
struct ImasAvatarCropper: View {
    let image: CGImage
    var hint: String
    var guideline: String? = nil
    var isSubmitting: Bool = false
    let onCancel: () -> Void
    let onDone: (UserAvatarCropRect) -> Void

    @State private var pan = UserAvatarPan(zoom: 1, offsetX: 0, offsetY: 0)
    /// 指を置いたときの状態 (動かした分をここに足す)。
    @State private var start: UserAvatarPan?
    @State private var side: CGFloat = 0

    private var w: Double { Double(image.width) }
    private var h: Double { Double(image.height) }

    var body: some View {
        VStack(spacing: DS.Space.section) {
            GeometryReader { geo in
                let s = geo.size.width
                frame(side: s)
                    .onAppear { side = s }
                    .onChange(of: s) { _, new in side = new }
            }
            .aspectRatio(1, contentMode: .fit)
            VStack(spacing: DS.Space.gap) {
                Text(hint).imasText(.note).multilineTextAlignment(.center)
                if let guideline {
                    Text(guideline).imasText(.meta).multilineTextAlignment(.center)
                }
            }
            .padding(.horizontal, DS.Space.rowH)
            Spacer(minLength: 0)
        }
        .padding(.top, DS.Space.gapLoose)
        .background(DS.bg)
        .imasSheetToolbar(.submit(isSubmitting: isSubmitting, onCancel: onCancel) {
            onDone(userAvatarCropRect(imageW: w, imageH: h, viewport: Double(side), pan: pan))
        })
    }

    private func frame(side s: CGFloat) -> some View {
        let fill = s / CGFloat(min(w, h))
        let scale = fill * CGFloat(pan.zoom)
        return ZStack {
            Image(decorative: image, scale: 1)
                .resizable()
                .frame(width: CGFloat(w) * scale, height: CGFloat(h) * scale)
                .offset(x: pan.offsetX, y: pan.offsetY)
            // 丸の外を伏せる (偶奇の塗りで丸だけ抜く)。
            Path { p in
                p.addRect(CGRect(x: 0, y: 0, width: s, height: s))
                p.addEllipse(in: CGRect(x: 0, y: 0, width: s, height: s))
            }
            .fill(DS.board.opacity(0.62), style: FillStyle(eoFill: true))
            Circle().strokeBorder(DS.boardInk.opacity(0.9), lineWidth: 1.5)
        }
        .frame(width: s, height: s)
        .clipped()
        .contentShape(Rectangle())
        .gesture(drag(side: s).simultaneously(with: pinch(side: s)))
        .accessibilityElement()
        .accessibilityLabel(String(localized: L10n.Design.meCropA11y))
    }

    private func drag(side s: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { v in
                let base = start ?? pan
                if start == nil { start = pan }
                pan = clamp(UserAvatarPan(zoom: pan.zoom,
                                          offsetX: base.offsetX + v.translation.width,
                                          offsetY: base.offsetY + v.translation.height), side: s)
            }
            .onEnded { _ in start = nil }
    }

    private func pinch(side s: CGFloat) -> some Gesture {
        MagnifyGesture()
            .onChanged { v in
                let base = start ?? pan
                if start == nil { start = pan }
                pan = clamp(UserAvatarPan(zoom: base.zoom * v.magnification,
                                          offsetX: pan.offsetX, offsetY: pan.offsetY), side: s)
            }
            .onEnded { _ in start = nil }
    }

    private func clamp(_ p: UserAvatarPan, side s: CGFloat) -> UserAvatarPan {
        userAvatarClampPan(imageW: w, imageH: h, viewport: Double(s), pan: p)
    }
}

// MARK: - 横メニュー

/// 左から出る横メニュー。本体の上に重ねて置く (アプリのルートに 1 つ)。
/// 幅は画面の 8 割 (最大 360)。外側は暗く伏せ、押すか左へ払うと閉じる。指に付いて動く。
struct ImasSideMenu<Content: View>: View {
    @Binding var isOpen: Bool
    @ViewBuilder var content: Content

    @State private var drag: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { geo in
            let width = min(geo.size.width * 0.8, 360)
            let shown = isOpen ? min(0, drag) : -width
            let progress = max(0, min(1, (width + shown) / width))
            ZStack(alignment: .leading) {
                // 伏せの色は明暗どちらでも黒 (ダークの面の色で伏せると本体と見分けが付かない)。
                Color.black.opacity((scheme == .dark ? 0.55 : 0.4) * progress)
                    .ignoresSafeArea()
                    .allowsHitTesting(isOpen)
                    .onTapGesture { close() }
                    .accessibilityLabel(String(localized: L10n.Design.meCloseMenuA11y))
                    .accessibilityAddTraits(.isButton)
                    .accessibilityHidden(!isOpen)
                VStack(alignment: .leading, spacing: 0) { content }
                    .frame(width: width)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .background(DS.bg.ignoresSafeArea())
                    .overlay(alignment: .trailing) {
                        DS.line.frame(width: 1).ignoresSafeArea()
                    }
                    .offset(x: shown)
                    .accessibilityHidden(!isOpen)
            }
            .gesture(
                DragGesture(minimumDistance: 12)
                    .onChanged { v in if isOpen { drag = v.translation.width } }
                    .onEnded { v in
                        guard isOpen else { return }
                        if v.translation.width < -width * 0.3 || v.predictedEndTranslation.width < -width * 0.5 {
                            close()
                        } else {
                            withAnimation(.snappy) { drag = 0 }
                        }
                    },
                including: isOpen ? .all : .subviews
            )
        }
        .animation(reduceMotion ? nil : .snappy(duration: 0.28), value: isOpen)
        .allowsHitTesting(isOpen)
    }

    private func close() {
        isOpen = false
        drag = 0
    }
}

/// タブのルート画面の左端から右へ払って横メニューを開く口。左端の細い帯だけが指を受ける。
struct ImasSideMenuEdge: ViewModifier {
    let open: () -> Void

    func body(content: Content) -> some View {
        content.overlay(alignment: .leading) {
            Color.clear
                .frame(width: 18)
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 16)
                        .onEnded { v in
                            if v.translation.width > 50 && abs(v.translation.height) < v.translation.width { open() }
                        }
                )
                .accessibilityHidden(true)
        }
    }
}

/// 横メニューの頭。自分のアイコン (56)・表示名・@ID。押すと「自分」の画面 (`onOpen`)。
struct ImasSideMenuHeader: View {
    let monogram: String?
    var imageURL: URL? = nil
    let title: String
    var subtitle: String? = nil
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: DS.Space.gap) {
                ImasMeAvatar(monogram: monogram, imageURL: imageURL, size: 56)
                VStack(alignment: .leading, spacing: DS.Space.gapTight) {
                    Text(title).imasText(.cardTitle).lineLimit(2)
                    if let subtitle { Text(subtitle).imasText(.rowSubtitle).lineLimit(1) }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, DS.Space.rowH)
            .padding(.vertical, DS.Space.gapLoose)
            .contentShape(Rectangle())
        }
        .buttonStyle(.imasPress)
        .accessibilityElement(children: .combine)
        .accessibilityHint(String(localized: L10n.Design.meOpenA11y))
    }
}

extension View {
    /// タブのルート画面の左端から右へ払って横メニューを開く。
    func imasSideMenuEdge(open: @escaping () -> Void) -> some View {
        modifier(ImasSideMenuEdge(open: open))
    }
}
