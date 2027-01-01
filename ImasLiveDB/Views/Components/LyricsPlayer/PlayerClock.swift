import Foundation
import Observation

/// 再生画面の「今」。位置・今の行・今のコール・今の区切りと、区切りのくり返し。
///
/// 位置は 0.15 秒ごとに変わる。画面全体を描き直さないよう、値ごとに読む部品を分け、
/// 変わったときだけ書き込む。どの行か・どの区切りか・戻すか外すかの決まりはコア。
@MainActor @Observable
final class PlayerClock {
    private(set) var positionMs: Int?
    private(set) var durationMs: Int?
    private(set) var activeLineId: String?
    /// いま光らせる被せの行。
    private(set) var activeOverlayId: String?
    /// いま出しているコールの添字 (曲の順)。
    private(set) var activeCallIndex: Int?
    private(set) var activeCallId: String?
    private(set) var sections: [LyricSection] = []
    /// いま鳴っている所の区切り (`sections` の添字)。
    private(set) var sectionIndex: Int?
    /// くり返している区切り (`sections` の添字)。
    private(set) var loopIndex: Int?

    /// 指で歌詞をめくっている間、追従を止めておく時刻。位置を動かしたらすぐ戻す。
    @ObservationIgnored var followPausedUntil: Date = .distantPast

    @ObservationIgnored private var lyrics: Lyrics?
    @ObservationIgnored private var starts: [Int64?] = []
    /// メインの行だけに時刻を入れた並び (被せの行に今の行を取られない)。
    @ObservationIgnored private var mainStarts: [Int64?] = []
    @ObservationIgnored private var overlayStarts: [Int64?] = []
    @ObservationIgnored private var calls: [LyricCall] = []
    /// 区切りの頭へ戻した時刻。位置が追いつくまで、戻す頼みを重ねない (Spotify は通信のぶん遅れる)。
    @ObservationIgnored private var loopedAt: Date = .distantPast

    /// 曲が替わった・画面を開き直したとき。
    func reset() {
        positionMs = nil
        durationMs = nil
        loopIndex = nil
        load(nil)
    }

    func tick(positionMs ms: Int?, durationMs duration: Int?, lyrics: Lyrics?, seek: (Int) -> Void) {
        if lyrics != self.lyrics || (duration != nil && duration != durationMs) {
            if let duration { durationMs = duration }
            load(lyrics)
        }
        guard let ms else { return }
        if ms != positionMs { positionMs = ms }
        guard let lyrics = self.lyrics else { return }
        let at = Int64(ms)
        set(\.activeLineId, lyricActiveLine(starts: mainStarts, positionMs: at).map { lyrics.lines[Int($0)].id })
        set(\.activeOverlayId, lyricActiveOverlay(starts: overlayStarts, positionMs: at).map { lyrics.lines[Int($0)].id })
        let call = lyricActiveCall(starts: calls.map { $0.startMs.map(Int64.init) }, positionMs: at).map(Int.init)
        set(\.activeCallIndex, call)
        set(\.activeCallId, call.flatMap { calls.indices.contains($0) ? calls[$0].id : nil })
        set(\.sectionIndex, lyricSectionAt(sections: sections, starts: starts, positionMs: at).map(Int.init))
        keepLoop(at: at, seek: seek)
    }

    /// 今の区切りのくり返しを入れる・外す。
    func toggleLoop() {
        loopIndex = loopIndex == nil ? loopableIndex : nil
    }

    /// 今の区切りがくり返せるなら、その添字 (始まりと終わりの時刻が分かる区切りだけ)。
    var loopableIndex: Int? {
        sectionIndex.flatMap { sections[$0].repeatStartMs == nil ? nil : $0 }
    }

    /// くり返している範囲 (曲の長さに対する 0〜1)。
    var loopRange: ClosedRange<Double>? {
        guard let loopIndex, let durationMs, durationMs > 0, sections.indices.contains(loopIndex),
              let start = sections[loopIndex].repeatStartMs, let end = sections[loopIndex].repeatEndMs else { return nil }
        let total = Double(durationMs)
        let low = min(1, max(0, Double(start) / total))
        return low...min(1, max(low, Double(end) / total))
    }

    private func keepLoop(at ms: Int64, seek: (Int) -> Void) {
        guard let loopIndex, sections.indices.contains(loopIndex),
              Date().timeIntervalSince(loopedAt) > 1.2 else { return }
        let section = sections[loopIndex]
        switch lyricRepeatStep(section: section, positionMs: ms) {
        case .play: break
        case .back:
            loopedAt = Date()
            if let start = section.repeatStartMs { seek(Int(start)) }
        case .leave: self.loopIndex = nil
        }
    }

    private func load(_ lyrics: Lyrics?) {
        self.lyrics = lyrics
        let lines = lyrics?.lines ?? []
        starts = lines.map { $0.startMs.map(Int64.init) }
        mainStarts = lines.map { $0.isOverlay ? nil : $0.startMs.map(Int64.init) }
        overlayStarts = lines.map { $0.isOverlay ? $0.startMs.map(Int64.init) : nil }
        calls = lines.flatMap(\.calls)
        sections = lyricSections(kinds: lines.map(\.kind.rawValue), starts: starts, durationMs: Int64(durationMs ?? 0))
        if lyrics == nil {
            set(\.activeLineId, nil)
            set(\.activeOverlayId, nil)
            set(\.activeCallIndex, nil)
            set(\.activeCallId, nil)
            set(\.sectionIndex, nil)
        }
    }

    /// 変わったときだけ書く (同じ値を書いても、読んでいる部品が描き直しになるため)。
    private func set<Value: Equatable>(_ path: ReferenceWritableKeyPath<PlayerClock, Value>, _ value: Value) {
        if self[keyPath: path] != value { self[keyPath: path] = value }
    }
}

extension Lyrics {
    /// 再生に付いていけるだけの時刻があるか。
    var hasTiming: Bool { lyricHasTiming(starts: lines.map { $0.startMs.map(Int64.init) }) }
}
