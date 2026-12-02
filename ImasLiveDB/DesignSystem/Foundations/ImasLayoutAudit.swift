import OSLog
import SwiftUI

/// 画面の崩れの機械的な検知 (デバッグ版で、起動時の環境変数 `LAYOUT_AUDIT=1` のときだけ動く)。
///
/// 面を描く部品 (`imasSurfaceEdge` を通る面・数の格子のマス) が自分の位置を報告し、`ImasPage` が集めて
/// コアの `auditLayout` (規則は imas-core `layout_audit.rs`) に渡す。崩れがあれば
/// - その面を赤枠で囲む
/// - ログ (subsystem `com.fugaif.ImasLiveDB`, category `layout-audit`) に書く
/// - 画面に伏せた要素 (accessibilityIdentifier `imas.layoutAudit`) の値に並べる → UI テストが読む
///
/// 製品版・既定のデバッグ起動では何も報告せず、描き方も変えない。
enum ImasLayoutAudit {
    static let isEnabled: Bool = {
        #if DEBUG
        ProcessInfo.processInfo.environment["LAYOUT_AUDIT"] == "1"
        #else
        false
        #endif
    }()

    /// 面の座標を測る基準 (`ImasPage` の本文の左上)。
    static let space = "imas.layoutAudit.page"

    /// UI テストが読む伏せた要素の識別子。
    static let accessibilityID = "imas.layoutAudit"

    static let logger = Logger(subsystem: "com.fugaif.ImasLiveDB", category: "layout-audit")
}

// MARK: - 報告

struct ImasLayoutAuditBoxesKey: PreferenceKey {
    static let defaultValue: [LayoutBox] = []
    static func reduce(value: inout [LayoutBox], nextValue: () -> [LayoutBox]) {
        value.append(contentsOf: nextValue())
    }
}

struct ImasLayoutAuditGridsKey: PreferenceKey {
    static let defaultValue: [LayoutGrid] = []
    static func reduce(value: inout [LayoutGrid], nextValue: () -> [LayoutGrid]) {
        value.append(contentsOf: nextValue())
    }
}

private struct ImasLayoutAuditActiveKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// 報告を集めるページの中にいる。横に流れる列 (カルーセル) の中では切る (はみ出して見えるのが正しい)。
    var imasLayoutAuditActive: Bool {
        get { self[ImasLayoutAuditActiveKey.self] }
        set { self[ImasLayoutAuditActiveKey.self] = newValue }
    }
}

extension View {
    /// この View の枠を崩れの検知に報告する。検知が切れているときは何もしない。
    func imasAuditBox(_ id: String, kind: LayoutBoxKind = .surface, gridID: String? = nil) -> some View {
        modifier(ImasAuditBoxModifier(id: id, kind: kind, gridID: gridID))
    }

    /// 中の面を崩れの検知から外す (横に流れる列など、本文の幅の外へ出るのが正しい場所)。
    func imasAuditExcluded() -> some View {
        environment(\.imasLayoutAuditActive, false)
    }
}

private struct ImasAuditBoxModifier: ViewModifier {
    let id: String
    let kind: LayoutBoxKind
    let gridID: String?
    @Environment(\.imasLayoutAuditActive) private var active

    func body(content: Content) -> some View {
        if ImasLayoutAudit.isEnabled && active {
            content.background {
                GeometryReader { proxy in
                    let f = proxy.frame(in: .named(ImasLayoutAudit.space))
                    Color.clear.preference(
                        key: ImasLayoutAuditBoxesKey.self,
                        value: [LayoutBox(id: id, kind: kind, x: f.minX, y: f.minY,
                                          width: f.width, height: f.height, gridId: gridID)]
                    )
                }
            }
        } else {
            content
        }
    }
}

// MARK: - ページで集めて判定

extension View {
    /// 本文の中の報告を集めて判定し、赤枠・ログ・伏せた要素で出す (`ImasPage` が付ける)。
    @ViewBuilder
    func imasLayoutAuditRoot() -> some View {
        if ImasLayoutAudit.isEnabled {
            modifier(ImasLayoutAuditRoot())
        } else {
            self
        }
    }
}

private struct ImasLayoutAuditRoot: ViewModifier {
    @State private var boxes: [LayoutBox] = []
    @State private var grids: [LayoutGrid] = []
    @State private var width: CGFloat = 0
    @State private var found: [LayoutViolation] = []

    /// 判定し直す合図。報告は描き直しのたびに届くので、落ち着いてから (0.3 秒) 1 回だけ判定する
    /// (動き続ける面がある画面で毎こま判定すると、主スレッドが埋まって操作できなくなる)。
    private struct Trigger: Equatable {
        let boxes: [LayoutBox]
        let grids: [LayoutGrid]
        let width: CGFloat
    }

    func body(content: Content) -> some View {
        content
            .environment(\.imasLayoutAuditActive, true)
            .coordinateSpace(name: ImasLayoutAudit.space)
            .background {
                GeometryReader { proxy in
                    Color.clear
                        .onAppear { width = proxy.size.width }
                        .onChange(of: proxy.size.width) { _, w in width = w }
                }
            }
            // 端数の揺れで同じ配置を別物と見ないよう、0.5 単位に丸めてから持つ。
            .onPreferenceChange(ImasLayoutAuditBoxesKey.self) { new in
                let rounded = new.map(Self.rounded)
                if rounded != boxes { boxes = rounded }
            }
            .onPreferenceChange(ImasLayoutAuditGridsKey.self) { new in
                if new != grids { grids = new }
            }
            .task(id: Trigger(boxes: boxes, grids: grids, width: width)) {
                try? await Task.sleep(for: .milliseconds(300))
                guard !Task.isCancelled, width > 0 else { return }
                // ページの縦の積み方の最小の間 (DS.Space.gapTight)。これより狭いと「くっついている」。
                let result = auditLayout(input: LayoutAuditInput(pageWidth: width, minGap: DS.Space.gapTight,
                                                                 boxes: boxes, grids: grids))
                if result != found {
                    found = result
                    for v in result { ImasLayoutAudit.logger.error("崩れ: \(v.message, privacy: .public)") }
                }
            }
            .overlay(alignment: .topLeading) {
                ZStack(alignment: .topLeading) {
                    ForEach(Array(outlined(found).enumerated()), id: \.offset) { _, b in
                        Rectangle()
                            .strokeBorder(Color.red, lineWidth: 2)
                            .frame(width: b.width, height: b.height)
                            .offset(x: b.x, y: b.y)
                    }
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
            .overlay(alignment: .topLeading) {
                // UI テストが読む。値は崩れの説明を改行で並べたもの (無ければ空)。
                // 透明な Color は読み上げの木から落ちるので、見えない文字にする (件数を書く)。
                Text(verbatim: "\(found.count)")
                    .font(.system(size: 1))
                    .foregroundStyle(.clear)
                    .accessibilityIdentifier(ImasLayoutAudit.accessibilityID)
                    .accessibilityValue(found.map(\.message).joined(separator: "\n"))
            }
    }

    private static func rounded(_ b: LayoutBox) -> LayoutBox {
        func r(_ v: Double) -> Double { (v * 2).rounded() / 2 }
        return LayoutBox(id: b.id, kind: b.kind, x: r(b.x), y: r(b.y), width: r(b.width), height: r(b.height),
                         gridId: b.gridId)
    }

    /// 崩れに関わる面とマス (格子の規則では格子の外枠)。
    private func outlined(_ found: [LayoutViolation]) -> [LayoutBox] {
        let ids = Set(found.flatMap(\.ids))
        return boxes.filter { ids.contains($0.id) }
    }
}
