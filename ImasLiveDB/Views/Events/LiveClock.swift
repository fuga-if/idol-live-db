import Foundation

/// ライブの一覧 (本日開催・今後の予定・開催済み) が使う「今」。
///
/// 製品版では本当の現在時刻そのもの。DEBUG と、確認用に `LIVE_CLOCK_PREVIEW` を付けて作った
/// TestFlight のビルド (付けるのは xcodebuild の引数だけ。project.yml には書かない) では、公演の無い日でも本日開催を触れるように
/// 日時を差し替えられる (設定 › 開発者向け、または起動の環境変数 `LIVE_NOW="2026-11-07 14:00"`)。
/// 差し替えるのはこのタブだけで、記録・同期・ほかの画面の「今日」は変えない。
enum LiveClock {
    /// 差し替えた日時の保存場所 (JST の `yyyy-MM-dd HH:mm`。空なら差し替えない)。
    static let storageKey = "debug_live_clock"

    #if DEBUG || LIVE_CLOCK_PREVIEW
    /// 選べる日時。学マス K アリーナ公演の、開演前・DAY1 のあと・DAY2 のあと。
    static let presets = ["2026-11-07 14:00", "2026-11-07 18:30", "2026-11-07 22:00", "2026-11-08 22:00"]

    static var override: String {
        let env = ProcessInfo.processInfo.environment["LIVE_NOW"] ?? ""
        return env.isEmpty ? (UserDefaults.standard.string(forKey: storageKey) ?? "") : env
    }

    private static func parse(_ text: String) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = JSTDay.timeZone
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter.date(from: text)
    }
    #endif

    static var now: Date {
        #if DEBUG || LIVE_CLOCK_PREVIEW
        if let date = parse(override) { return date }
        #endif
        return Date()
    }

    static var isSimulated: Bool {
        #if DEBUG || LIVE_CLOCK_PREVIEW
        return parse(override) != nil
        #else
        return false
        #endif
    }

    static var nowEpochSeconds: Int64 { JSTDay.nowEpochSeconds(now: now) }
}
