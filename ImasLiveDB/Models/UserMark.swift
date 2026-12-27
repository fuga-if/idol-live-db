import Foundation
import GRDB
import SwiftUI

// MARK: - UserMarkEntity

enum UserMarkEntity: String, Codable, CaseIterable, Sendable {
    case song
    case idol
    case event
    case show
    case release  // 映像円盤 (event_releases)
    /// チケット受付 (ticket_sales)。自分の申込の記録 (`.application`) だけを付ける。
    case ticketSale = "ticket_sale"
    /// セトリの 1 行 (setlist_items)。折ったサイリウムの本数 (`.glowsticks`) だけを付ける。
    /// 保存の語はコア (`glowstickMarkEntityType`) と同じ。
    case setlistItem = "setlist_item"
}

// MARK: - AttendanceType

/// 公演の参加種別 (.attended マークの text_value に保存)。nil(未保存)/旧bool参加は現地扱い。
/// 選択肢は「そのライブに実在した形態だけ」UIに出す (開催形態フラグで出し分け)。
enum AttendanceType: String, Codable, CaseIterable, Sendable {
    case live        // 現地参加
    case stream      // 配信参加
    case liveViewing = "live_viewing" // ライブビューイング参加

    /// 語はコアの vocabulary (券の形態も同じ語)。
    var label: String {
        Vocab.attendanceType(rawValue)?.shortLabel ?? rawValue
    }

    var icon: String {
        switch self {
        case .live:        return "figure.wave"
        case .stream:      return "play.tv"
        case .liveViewing: return "popcorn"
        }
    }
}

// MARK: - UserMarkKind

enum UserMarkKind: String, Codable, CaseIterable, Sendable {
    case collected
    case favorite
    case myPick
    case attended
    case note
    case seat
    case owned
    /// 視聴済み。公演 (show) に付ける。アーカイブ・円盤・レンタル…手段を問わず「あとから見た」の印。
    /// 参加 (`.attended`) とは別で、回収・参加ライブの数には数えない。規則はコア (`viewingMarksOffered` ほか)。
    case watched
    /// 楽曲の習熟度 (段階)。`text_value` に序数 "0".."8" を入れる。
    /// bool 系マークと違って**順序がある**ので、ラベルはユーザー設定から引く。
    case mastery
    /// 歌詞の「ここ好き」。曲 1 行の `text_value` に**行 ID の並び**を入れる (並べ方はコアの
    /// `lyricLikesToggle`)。歌詞本文は入れない (JASRAC 許諾の条件、`Models/Lyrics.swift` 冒頭)。
    case lyricLikes
    /// チケット受付への申込の記録。`text_value` に保存値 ("applied" / "won" / "lost")。
    /// 保存値・表示文字列・選べる段階はコア (`ticketApplication*`)。
    case application
    /// 折ったサイリウム (UO・UW…) の本数。セトリ 1 行の `text_value` に色ごとの本数
    /// (`orange:3,white:1`)。読み書き・並び・上限はコア (`glowstick*`)。
    case glowsticks

    var label: String {
        switch self {
        case .collected: return String(localized: L10n.Models.markCollected)
        case .favorite:  return String(localized: L10n.Models.markFavorite)
        case .myPick:    return String(localized: L10n.Common.myPick)
        case .attended:  return String(localized: L10n.Models.markAttended)
        case .note:      return String(localized: L10n.Models.markNote)
        case .seat:      return String(localized: L10n.Models.markSeat)
        case .owned:     return String(localized: L10n.Models.markOwned)
        case .watched:   return String(localized: L10n.Models.markWatched)
        case .mastery:   return String(localized: L10n.Models.markMastery)
        case .lyricLikes: return String(localized: L10n.Models.markLyricLikes)
        case .application: return String(localized: L10n.Models.markApplication)
        case .glowsticks: return String(localized: L10n.Models.markGlowsticks)
        }
    }

    var icon: String {
        switch self {
        case .collected: return "checkmark.circle"
        case .favorite:  return "star"
        case .myPick:    return "heart"
        case .attended:  return "person.crop.circle.badge.checkmark"
        case .note:      return "note.text"
        case .seat:      return "chair"
        // 円盤 (release) だけでなくカード (song) にも付くようになったため、
        // 円盤専用の見た目 (opticaldisc) から「所有物」を表す中立なアイコンに変更。
        case .owned:     return "shippingbox"
        case .watched:   return "play.rectangle"
        case .mastery:   return "chart.bar"
        case .lyricLikes: return "heart"
        case .application: return "ticket"
        case .glowsticks: return "light.max"
        }
    }

    var activeIcon: String {
        switch self {
        case .collected: return "checkmark.circle.fill"
        case .favorite:  return "star.fill"
        case .myPick:    return "heart.fill"
        case .attended:  return "person.crop.circle.badge.checkmark"
        case .note:      return "note.text.badge.plus"
        case .seat:      return "chair.fill"
        case .owned:     return "shippingbox.fill"
        case .watched:   return "play.rectangle.fill"
        case .mastery:   return "chart.bar.fill"
        case .lyricLikes: return "heart.fill"
        case .application: return "ticket.fill"
        case .glowsticks: return "light.max"
        }
    }

    var tint: Color {
        switch self {
        case .collected: return .green
        case .favorite:  return .yellow
        case .myPick:    return .pink
        case .attended:  return .blue
        case .note:      return .orange
        case .seat:      return .teal
        case .owned:     return .purple
        case .watched:   return .blue
        case .mastery:   return .indigo
        case .lyricLikes: return .pink
        case .application: return .primary
        case .glowsticks: return .orange
        }
    }

    var applicableTo: Set<UserMarkEntity> {
        switch self {
        case .collected: return [.song]
        case .favorite:  return [.song, .idol, .event, .show]
        case .myPick:    return [.idol]
        case .attended:  return [.event, .show]
        case .note:      return [.song, .idol, .event, .show]
        case .seat:      return [.show, .event]
        // 円盤所有と同じ器を KAMISABI カード所持にも使う。`user_marks` は CloudKit には
        // 乗らない (端末ローカル唯一データ) が、`UserMarkBackup` 経由の iCloud KVS
        // バックアップ (機種変・再インストール復元用) はそのまま効く。
        // ライブ (event) には「そのライブの円盤を持っている」の印 (円盤 1 タイトルの表が空でも付けられる)。
        case .owned:     return [.release, .song, .event]
        case .watched:   return [.show]
        case .mastery:   return [.song]
        case .lyricLikes: return [.song]
        case .application: return [.ticketSale]
        case .glowsticks: return [.setlistItem]
        }
    }
}

// MARK: - UserMark (GRDB Record)

struct UserMark: Codable, FetchableRecord, PersistableRecord, Sendable {
    static let databaseTableName = "user_marks"

    var entityType: String
    var entityId: String
    var kind: String
    var boolValue: Bool
    var textValue: String?
    var updatedAt: String

    enum Columns {
        static let entityType = Column(CodingKeys.entityType)
        static let entityId   = Column(CodingKeys.entityId)
        static let kind       = Column(CodingKeys.kind)
        static let boolValue  = Column(CodingKeys.boolValue)
        static let textValue  = Column(CodingKeys.textValue)
        static let updatedAt  = Column(CodingKeys.updatedAt)
    }

    enum CodingKeys: String, CodingKey {
        case entityType = "entity_type"
        case entityId   = "entity_id"
        case kind
        case boolValue  = "bool_value"
        case textValue  = "text_value"
        case updatedAt  = "updated_at"
    }

    /// バックアップとコアに渡す射影。
    var backupRecord: BackupUserMarkRecord {
        BackupUserMarkRecord(
            entityType: entityType, entityId: entityId, kind: kind,
            boolValue: boolValue, textValue: textValue, updatedAt: updatedAt)
    }

    /// 付いている行だけを残す (フラグが立っているか、空白以外の文字がある)。
    ///
    /// 規則はコア (`backupMeaningfulMarkIndices`) 1 本で、iCloud KVS に載せる行と同じ。
    /// 習熟度・メモ・座席はフラグを立てずに中身を文字で持つので、フラグだけで絞ると落ちる。
    static func meaningful(_ marks: [UserMark]) -> [UserMark] {
        backupMeaningfulMarkIndices(marks: marks.map(\.backupRecord)).map { marks[Int($0)] }
    }
}
