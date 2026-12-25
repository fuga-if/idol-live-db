import SwiftUI

// 画面の待ちを測るためのコード (docs/perf/SCREEN-SPEED.md)。
// コンパイル条件 `PERF_MEASURE` を付けたビルドでだけ動く。付けないビルドでは `perfShown` は何もしない。

extension View {
    /// 「中身が出た」時刻を残す。`when` が真の状態で現れたとき・真になったとき・真のまま `key` が変わったときに 1 行書く。
    @ViewBuilder
    func perfShown<K: Equatable>(_ name: String, when: Bool = true, key: K) -> some View {
        #if PERF_MEASURE
        self
            .onAppear { if when { PerfProbe.shared.shown(name, "appear") } }
            .onChange(of: when) { _, now in if now { PerfProbe.shared.shown(name, "ready") } }
            .onChange(of: key) { _, _ in if when { PerfProbe.shared.shown(name, "changed") } }
        #else
        self
        #endif
    }

    func perfShown(_ name: String, when: Bool = true) -> some View {
        perfShown(name, when: when, key: 0)
    }
}

#if PERF_MEASURE
import QuartzCore
import UIKit

/// 時刻はすべて `CACurrentMediaTime()` (UITouch.timestamp と同じ、起動からの秒)。
/// Caches/perf.jsonl に 1 行ずつ足す。サーバーには何も送らない。
@MainActor
final class PerfProbe: NSObject {
    static let shared = PerfProbe()

    private let label = ProcessInfo.processInfo.environment["PERF_RUN"] ?? "manual"
    private let queue = DispatchQueue(label: "perf.probe", qos: .utility)
    private let handle: FileHandle?
    private var link: CADisplayLink?
    private var lastFrame: CFTimeInterval = 0
    private var watchUntil: CFTimeInterval = 0
    private var stalls: [(CFTimeInterval, CFTimeInterval)] = []
    /// 次に画面へ出るフレームの時刻を待っている印。
    private var pending: [(name: String, how: String, at: CFTimeInterval)] = []

    override private init() {
        let url = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("perf.jsonl")
        if !FileManager.default.fileExists(atPath: url.path) {
            FileManager.default.createFile(atPath: url.path, contents: nil)
        }
        handle = try? FileHandle(forWritingTo: url)
        _ = try? handle?.seekToEnd()
        super.init()
    }

    /// App の init の頭で呼ぶ。
    func start() {
        write(["ev": "launch", "process_start": Self.processStart(), "t": CACurrentMediaTime()])
        UIWindow.perfSwizzle()
        let center = NotificationCenter.default
        center.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { PerfProbe.shared.begin("foreground") }
        }
        center.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { PerfProbe.shared.shown("active", "notification") }
        }
        watch()
    }

    func begin(_ name: String, at time: CFTimeInterval = CACurrentMediaTime()) {
        write(["ev": "begin", "name": name, "t": time])
        watch()
    }

    func shown(_ name: String, _ how: String) {
        pending.append((name, how, CACurrentMediaTime()))
        watch()
    }

    /// これから 4 秒、フレームの間隔を見る (ずっと見続けて画面の更新の速さを変えない)。
    private func watch() {
        watchUntil = CACurrentMediaTime() + 4
        guard link == nil else { return }
        lastFrame = 0
        let new = CADisplayLink(target: self, selector: #selector(tick(_:)))
        new.add(to: .main, forMode: .common)
        link = new
    }

    @objc private func tick(_ link: CADisplayLink) {
        let now = CACurrentMediaTime()
        // いま来たフレームの前に、onAppear を含む描画の組み立ては終わっている。
        for p in pending {
            write(["ev": "shown", "name": p.name, "how": p.how, "t": p.at, "frame": now])
        }
        pending.removeAll()
        // 主スレッドが 50 ms 以上空かなかった所。
        if lastFrame > 0, now - lastFrame > 0.05 {
            write(["ev": "stall", "t": lastFrame, "ms": (now - lastFrame) * 1000])
        }
        lastFrame = now
        if now > watchUntil {
            link.invalidate()
            self.link = nil
        }
    }

    private func write(_ fields: [String: Any]) {
        var line = fields
        line["run"] = label
        guard var data = try? JSONSerialization.data(withJSONObject: line, options: [.sortedKeys]) else { return }
        data.append(0x0A)
        let handle = self.handle
        queue.async { try? handle?.write(contentsOf: data) }
    }

    /// プロセスができた時刻を `CACurrentMediaTime()` の時計に直したもの。
    private static func processStart() -> CFTimeInterval {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        guard sysctl(&mib, 4, &info, &size, nil, 0) == 0 else { return 0 }
        let tv = info.kp_proc.p_starttime
        let started = Double(tv.tv_sec) + Double(tv.tv_usec) / 1_000_000
        return CACurrentMediaTime() - (Date().timeIntervalSince1970 - started)
    }
}

extension UIWindow {
    fileprivate static func perfSwizzle() {
        guard let a = class_getInstanceMethod(UIWindow.self, #selector(UIWindow.sendEvent(_:))),
              let b = class_getInstanceMethod(UIWindow.self, #selector(UIWindow.perf_sendEvent(_:))) else { return }
        method_exchangeImplementations(a, b)
    }

    /// 指が離れた時刻を残してから、元の処理に渡す。
    @objc private func perf_sendEvent(_ event: UIEvent) {
        if event.type == .touches, let touch = event.allTouches?.first(where: { $0.phase == .ended }) {
            PerfProbe.shared.begin("touch", at: touch.timestamp)
        }
        perf_sendEvent(event)
    }
}
#endif
