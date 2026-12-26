import AVFoundation

/// 称号ガチャの効果音 (Resources/GachaSounds。tools/gacha_sounds/make_gacha_sounds.py で作った自作の音)。
///
/// 消音スイッチに従う (ambient)。ほかのアプリの音楽は止めない。
@MainActor
final class GachaSoundPlayer {
    static let shared = GachaSoundPlayer()

    enum Sound: String, CaseIterable {
        case open = "gacha_open"
        case closeup = "gacha_closeup"
        case puchun = "gacha_puchun"
        case hit = "gacha_hit"
        case hitRainbow = "gacha_hit_rainbow"
        case pillar = "gacha_pillar"
        case flip = "gacha_flip"
        case promote = "gacha_promote"
        case eggMillion = "gacha_egg_ml"
        case eggCinderellaBell = "gacha_egg_cg_bell"
        case eggCinderellaGlass = "gacha_egg_cg_glass"
        case eggGakuen = "gacha_egg_gakuen"
        case egg765 = "gacha_egg_765"
        case eggShinyColors = "gacha_egg_sc"
    }

    private var players: [Sound: AVAudioPlayer] = [:]

    private init() {}

    func play(_ sound: Sound) {
        if players[sound] == nil,
           let url = Bundle.main.url(forResource: sound.rawValue, withExtension: "wav") {
            players[sound] = try? AVAudioPlayer(contentsOf: url)
            players[sound]?.prepareToPlay()
        }
        guard let p = players[sound] else { return }
        if AVAudioSession.sharedInstance().category == .soloAmbient {
            try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        }
        p.currentTime = 0
        p.play()
    }

    func stopAll() {
        players.values.forEach { $0.stop() }
    }
}
