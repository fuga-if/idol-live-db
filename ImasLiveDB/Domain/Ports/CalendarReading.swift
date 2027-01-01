import Foundation

/// カレンダー表示用エントリの読み取りポート (driven port)。
///
/// 実装は `Adapters/Persistence/CoreCalendarRepository` (共有コアのスナップショット)。
/// ⚠️ Domain 規約: このファイルは `SwiftUI` / `GRDB` / `CloudKit` を import しない。
protocol CalendarReading: Sendable {
    /// 指定期間に該当する公演/リリース/チケット等のカレンダーエントリ。
    func calendarEntries(in interval: DateInterval) async throws -> [CalendarEntry]
    /// 月表示の「これからの予定」(予定のある日だけ)。並びとまとめ方はコア (`calendar_agenda.rs`)。
    func agenda(_ query: CalendarAgendaQuery, nowEpochSeconds: Int64) async throws -> CalendarAgendaDigest
    /// 月のますの印 (公演の線・締切・点)。
    func dayMarks(_ query: CalendarAgendaQuery, nowEpochSeconds: Int64) async throws -> [CalendarDayMark]
    /// その日と同じ月日の、過去の記念日・ライブ・リリースと誕生日 (「今日は何の日？」)。
    func onThisDay(_ date: Date) async throws -> OnThisDayDigest
}

/// 「今日は何の日？」の中身。何を拾うか・何年前か・共有文はコア (`on_this_day.rs`) が決め、
/// ここでは行に出す曲とアイドルを実体にしたものを添えるだけ。
struct OnThisDayDigest: @unchecked Sendable {
    let day: OnThisDay
    /// リリースの曲 (id → 曲)。
    let songs: [String: Song]
    /// 誕生日のアイドル (id → アイドル)。
    let idols: [String: Idol]
}

/// 「これからの予定」の中身と、行に出す実体 (id → 実体)。
struct CalendarAgendaDigest: @unchecked Sendable {
    var days: [CalendarAgendaDay] = []
    var songs: [String: Song] = [:]
    var idols: [String: Idol] = [:]
    var staff: [String: Staff] = [:]
    var anniversaries: [String: Anniversary] = [:]
    /// 公演の行のライブと公演 (開く・参加を付ける)。
    var events: [String: Event] = [:]
    var shows: [String: Show] = [:]
}
