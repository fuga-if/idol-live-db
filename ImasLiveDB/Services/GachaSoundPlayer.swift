import AVFoundation

/// 称号ガチャの音 (Resources/GachaSounds。作り方は tools/gacha_sounds/build_gacha_sounds.py)。
///
/// 消音スイッチに従う (ambient)。ほかのアプリの音楽は止めない。
/// ファイルが無いときは何も鳴らさない (音の無いビルドでも演出は進む)。
@MainActor
final class GachaSoundPlayer {
    static let shared = GachaSoundPlayer()

    private var players: [String: AVAudioPlayer] = [:]

    private init() {}

    /// 鳴らし始めが遅れないよう、先に読んでおく。
    func prepare() {
        for name in gachaSoundNames() { _ = player(name) }
    }

    func play(_ name: String, volume: Float = 1, loops: Bool = false, fadeIn: TimeInterval = 0) {
        guard let p = player(name) else { return }
        if AVAudioSession.sharedInstance().category == .soloAmbient {
            try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        }
        p.stop()
        p.currentTime = 0
        p.numberOfLoops = loops ? -1 : 0
        p.volume = fadeIn > 0 ? 0 : volume
        p.play()
        if fadeIn > 0 { p.setVolume(volume, fadeDuration: fadeIn) }
    }

    /// いま鳴っている音 (下げて止める途中のものは含まない)。
    var playing: Set<String> { Set(players.filter(\.value.isPlaying).keys) }

    /// 鳴っているものの大きさを変える。
    func setVolume(_ name: String, _ volume: Float, over seconds: TimeInterval) {
        players[name]?.setVolume(volume, fadeDuration: seconds)
    }

    /// 鳴っている音を短く下げて止める。`except` は残す。
    func fadeOut(_ seconds: TimeInterval = 0.12, except: Set<String> = []) {
        for (name, p) in players where p.isPlaying && !except.contains(name) {
            // 下げている間に同じ音を鳴らし直せるよう、下げるものは手放して新しく読み直す。
            players[name] = nil
            p.setVolume(0, fadeDuration: seconds)
            Task {
                try? await Task.sleep(for: .seconds(seconds + 0.03))
                p.stop()
            }
        }
    }

    func stopAll() {
        players.values.forEach { $0.stop() }
        players = [:]
    }

    private func player(_ name: String) -> AVAudioPlayer? {
        if let p = players[name] { return p }
        guard let url = Bundle.main.url(forResource: name, withExtension: "m4a"),
              let p = try? AVAudioPlayer(contentsOf: url) else { return nil }
        p.prepareToPlay()
        players[name] = p
        return p
    }
}
