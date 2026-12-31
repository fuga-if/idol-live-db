import AVFoundation
import os

/// 会場の動画 1 本分 (同じ長さの 2〜3 ファイル) を、コマをそろえて先に読んでおく。
///
/// 絵はコアが出すコマ番号で引くので、再生の時計は持たない。遅れたら途中のコマを捨てて追いつく。
/// 読むのは専用のキューだけ、取り出すのは描くスレッド。やり取りは `state` の錠で守る。
final class GachaClipReader: @unchecked Sendable {
    /// 1 コマの画像。`pillar` は柱が出ているコマだけ。
    struct Frame {
        let index: Int
        let a: CVPixelBuffer
        let b: CVPixelBuffer
        let pillar: CVPixelBuffer?
    }

    private struct State {
        var frames: [Frame] = []
        var stopped = false
    }

    let info: GachaClipInfo
    private let names: [String]
    private let loops: Bool
    private let state = OSAllocatedUnfairLock(uncheckedState: State())
    /// 先に読んでおける残りのコマ数。初めの値を 0 にするのは、待っている間に捨てても落ちないため。
    private let room = DispatchSemaphore(value: 0)
    private let queue: DispatchQueue

    /// - Parameter pillars: 柱の本数。柱が出る前に終わる場面では 0 (読む動画が 1 本減る)。
    init(info: GachaClipInfo, pillars: Int, loops: Bool = false) {
        self.info = info
        self.loops = loops
        names = ["a", "b"] + (info.pillarFrom == nil || pillars == 0 ? [] : [pillars > 1 ? "p10" : "p1"])
        queue = DispatchQueue(label: "gacha.clip.\(info.name)", qos: .userInitiated)
        for _ in 0..<4 { room.signal() }
        queue.async { [weak self] in self?.run() }
    }

    func stop() {
        state.withLockUnchecked { $0.stopped = true }
        room.signal()
    }

    /// `index` コマ目。まだ読めていなければ、読めている中でいちばん近い手前のもの。
    func frame(_ index: Int) -> Frame? {
        let (frame, dropped) = state.withLockUnchecked { s -> (Frame?, Int) in
            guard let first = s.frames.first else { return (nil, 0) }
            // 繰り返しでは、頭に戻った番号を「1 周先」とみなす。
            let n = Int(info.frames)
            func ahead(_ f: Frame) -> Int {
                let d = f.index - first.index
                return d < 0 && loops ? d + n : d
            }
            var want = index - first.index
            if loops, want < -n / 2 { want += n }
            let keep = s.frames.lastIndex { ahead($0) <= want } ?? 0
            s.frames.removeFirst(keep)
            return (s.frames.first, keep)
        }
        for _ in 0..<dropped { room.signal() }
        return frame
    }

    var isReady: Bool { state.withLockUnchecked { !$0.frames.isEmpty } }

    private func run() {
        var next = 0
        var failures = 0
        var tracks: [Track] = []
        while true {
            room.wait()
            if state.withLockUnchecked({ $0.stopped }) { return }
            if tracks.isEmpty {
                tracks = names.compactMap { Track(name: "\(info.name)_\($0)", from: next, offset: $0.hasPrefix("p") ? Int(info.pillarFrom ?? 0) : 0) }
                guard tracks.count == names.count else { return }
            }
            let images = tracks.map { $0.image(at: next) }
            guard let a = images[0], let b = images[1] else {
                // アプリが裏に回ると読み込みが切れる。続きのコマから開き直す。
                tracks = []
                failures += 1
                room.signal()
                if failures > 20 { return }
                Thread.sleep(forTimeInterval: 0.1)
                continue
            }
            failures = 0
            let frame = Frame(index: next, a: a, b: b, pillar: images.count > 2 ? images[2] : nil)
            state.withLockUnchecked { $0.frames.append(frame) }
            next += 1
            if next == Int(info.frames) {
                guard loops else { return }
                next = 0
                tracks = []
            }
        }
    }

    /// 1 ファイルを頭 (か途中のコマ) から順に読む。
    private final class Track {
        private let reader: AVAssetReader
        private let output: AVAssetReaderTrackOutput
        private let offset: Int

        init?(name: String, from: Int, offset: Int) {
            guard let url = GachaClipReader.url(name) else { return nil }
            let asset = AVURLAsset(url: url)
            // 手元のファイルなので待たない。読むのは専用のキュー。
            guard let track = Self.videoTrack(asset), let r = try? AVAssetReader(asset: asset) else { return nil }
            let out = AVAssetReaderTrackOutput(track: track, outputSettings: [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
                kCVPixelBufferMetalCompatibilityKey as String: true,
            ])
            out.alwaysCopiesSampleData = false
            r.add(out)
            let start = max(0, from - offset)
            if start > 0 { r.timeRange = CMTimeRange(start: CMTime(value: CMTimeValue(start), timescale: 30), duration: .positiveInfinity) }
            guard r.startReading() else { return nil }
            reader = r
            output = out
            self.offset = offset
        }

        func image(at index: Int) -> CVPixelBuffer? {
            index < offset ? nil : output.copyNextSampleBuffer().flatMap(CMSampleBufferGetImageBuffer)
        }

        private static func videoTrack(_ asset: AVURLAsset) -> AVAssetTrack? {
            let box = OSAllocatedUnfairLock<AVAssetTrack?>(uncheckedState: nil)
            let done = DispatchSemaphore(value: 0)
            asset.loadTracks(withMediaType: .video) { tracks, _ in
                let first = tracks?.first
                box.withLockUnchecked { $0 = first }
                done.signal()
            }
            done.wait()
            return box.withLockUnchecked { $0 }
        }
    }

    static func url(_ name: String) -> URL? {
        Bundle.main.url(forResource: "gacha_\(name)", withExtension: "mp4")
    }

    /// 動かない絵 (1 枚ずつの場面の背景) を全部のコマまとめて読む。
    static func stills(_ name: String) async -> [CVPixelBuffer] {
        await withCheckedContinuation { (c: CheckedContinuation<Images, Never>) in
            DispatchQueue.global(qos: .userInitiated).async {
                var out: [CVPixelBuffer] = []
                if let t = Track(name: name, from: 0, offset: 0) {
                    while let i = t.image(at: 0) { out.append(i) }
                }
                c.resume(returning: Images(list: out))
            }
        }.list
    }

    private struct Images: @unchecked Sendable { let list: [CVPixelBuffer] }
}
