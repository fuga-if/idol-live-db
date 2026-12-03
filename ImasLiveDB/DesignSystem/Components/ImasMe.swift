import SwiftUI

// =============================================================================
// 自分 (docs/DESIGN_SYSTEM.md §10.3)
//
// ImasMeAvatar      自分のアイコン。上げた写真があれば写真、無ければ頭文字の判子、サインインしていなければ人の記号。
//                   プロデュースの右上 (28) と「自分」の画面の頭 (60)。
// ImasAvatarCropper プロフィール画像を丸に収めて切り抜く。指で動かし、2 本の指で大きさを変える。
//                   動かせる範囲と切り抜く四角はコア (user_avatar.rs)。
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
                .accessibilityLabel("サインインしていません")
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
        .accessibilityLabel("切り抜く範囲")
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
