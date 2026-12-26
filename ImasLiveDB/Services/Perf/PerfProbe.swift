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
import MachO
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
        if ProcessInfo.processInfo.environment["PERF_SAMPLE"] != nil { PerfSampler.start() }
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

/// 主スレッドの呼び出し元を 5 ms ごとに残す (PERF_SAMPLE のときだけ。時間の数字は、これを付けない回で取る)。
/// Caches/perf-samples.txt に 1 行 1 回分: 時刻、内側から順の番地 (アプリの中は `A+差分`、外は関数の名前)。
enum PerfSampler {
    static func start() {
        let main = mach_thread_self()
        let url = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("perf-samples.txt")
        FileManager.default.createFile(atPath: url.path, contents: nil)
        guard let handle = try? FileHandle(forWritingTo: url) else { return }
        let thread = Thread { run(main, handle) }
        thread.qualityOfService = .userInteractive
        thread.start()
    }

    private static func run(_ main: thread_t, _ handle: FileHandle) {
        let base = UInt(bitPattern: _dyld_get_image_header(0))
        let depth = 160
        let buffer = UnsafeMutablePointer<UInt>.allocate(capacity: depth)
        var names: [UInt: String] = [:]
        while true {
            usleep(5000)
            // 止めている間はメモリを確保しない (主スレッドが確保の途中だと固まる)。
            var count = 0
            var state = arm_thread_state64_t()
            var size = mach_msg_type_number_t(MemoryLayout<arm_thread_state64_t>.size / MemoryLayout<UInt32>.size)
            guard thread_suspend(main) == KERN_SUCCESS else { continue }
            let ok = withUnsafeMutablePointer(to: &state) {
                $0.withMemoryRebound(to: natural_t.self, capacity: Int(size)) {
                    thread_get_state(main, ARM_THREAD_STATE64, $0, &size)
                }
            }
            if ok == KERN_SUCCESS {
                buffer[0] = UInt(state.__pc) & 0x7F_FFFF_FFFF
                count = 1
                var fp = UInt(state.__fp)
                while count < depth, fp != 0, fp & 7 == 0 {
                    var pair: (UInt, UInt) = (0, 0)
                    var got: vm_size_t = 0
                    let read = withUnsafeMutablePointer(to: &pair) {
                        vm_read_overwrite(mach_task_self_, vm_address_t(fp), 16, vm_address_t(UInt(bitPattern: $0)), &got)
                    }
                    guard read == KERN_SUCCESS, pair.1 != 0 else { break }
                    buffer[count] = pair.1 & 0x7F_FFFF_FFFF
                    count += 1
                    guard pair.0 > fp else { break }
                    fp = pair.0
                }
            }
            thread_resume(main)
            var frames: [String] = []
            for i in 0..<count {
                let pc = buffer[i]
                if let known = names[pc] { frames.append(known); continue }
                var info = Dl_info()
                var name = "?"
                if dladdr(UnsafeRawPointer(bitPattern: pc), &info) != 0 {
                    if UInt(bitPattern: info.dli_fbase) == base {
                        name = "A+\(pc - base)"
                    } else if let symbol = info.dli_sname {
                        name = String(cString: symbol)
                    } else if let file = info.dli_fname {
                        name = (String(cString: file) as NSString).lastPathComponent
                    }
                }
                names[pc] = name
                frames.append(name)
            }
            // 待っているだけの回は残さない。
            if frames.first == "mach_msg2_trap" { continue }
            try? handle.write(contentsOf: Data("\(CACurrentMediaTime())\t\(frames.joined(separator: "|"))\n".utf8))
        }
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
