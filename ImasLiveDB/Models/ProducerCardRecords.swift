import Foundation
import GRDB

/// 自分の P名刺のうち、自分で書いた中身 (名前・ひとこと・P歴・リンク・外した項目)。
/// **端末ローカル唯一データ** (収支と同じ扱い、破壊的な移行はしない)。
///
/// 担当・記録の数・次の現場・参加公演はアプリの記録から交換のたびに作り直すので持たない
/// (持つと記録とずれる)。名刺の組み立て・QR の中身・リンクの正規化はコア (`domain/producer_card.rs`)。
struct MyProducerCard: Codable, FetchableRecord, PersistableRecord, Hashable, Sendable {
    static let databaseTableName = "my_producer_card"
    /// 自分の名刺は 1 枚だけ。
    static let singletonId = "me"

    var id: String
    var name: String
    var message: String
    /// P 歴の始まり (西暦)。
    var sinceYear: Int?
    /// リンクの保存の形 (`cardLinksToJson`)。
    var linksJson: String
    /// 名刺から外した項目 (`ProducerCardField` の rawValue をカンマで)。既定で外す項目
    /// (`ProducerCardField.optIn`) だけは逆で、書いてあれば**載せる** (足す前の行も既定どおり外れるように)。
    var hiddenFields: String
    var updatedAt: String
    /// 名刺のデザインの保存のキー (`cardDesignKey`)。空は既定のデザイン。書体を選んでいた頃の
    /// 書体のキーが残っていることもある (`cardDesignFromKey` が近いデザインに読み替える)。
    var design: String = ""
    /// 自分の QR の URL (正規化済み、`normalizeCardQrUrl`)。
    var qrUrl: String? = nil
    /// P名刺の画像 (SNS に貼る履歴書の様式) の選択と、P名刺の好きな曲 (コアの保存の形 `profileSheetToJson`)。
    /// 空はまだ選んでいない。名刺の中身 (QR) には入らない。
    var profileJson: String = ""
    /// 名刺に載せる担当の選択 (コアの保存の形 `cardOshiChoiceToJson`)。nil はまだ選んでいない
    /// (足す前の行もこれ。コアの自動の選び方で載る)。
    var cardOshiJson: String? = nil
    /// 名刺 id (同じ人の名刺を見分ける、コアの `producerCardNewId`)。端末で一度だけ作り、名刺の中身に載せる。
    /// 保存のときに無ければ作る (`AppDatabase.saveMyProducerCard`)。
    var cardId: String? = nil
    /// 名刺の刷る色のキー (コアの `cardInkKey`)。nil・空は先頭の担当の色。
    var ink: String? = nil

    enum CodingKeys: String, CodingKey {
        case id, name, message
        case sinceYear = "since_year"
        case linksJson = "links_json"
        case hiddenFields = "hidden_fields"
        case updatedAt = "updated_at"
        case design
        case qrUrl = "qr_url"
        case profileJson = "profile_json"
        case cardOshiJson = "card_oshi_json"
        case cardId = "card_id"
        case ink
    }

    static func empty() -> MyProducerCard {
        MyProducerCard(id: singletonId, name: "", message: "", sinceYear: nil,
                       linksJson: "[]", hiddenFields: "", updatedAt: "")
    }

    /// 名刺のデザイン (保存のキーが空・知らないものなら既定)。
    var cardDesign: CardDesign {
        get { cardDesignFromKey(key: design) ?? cardDesigns()[0].design }
        set { design = cardDesignKey(design: newValue) }
    }

    var links: [CardLink] {
        get { cardLinksFromJson(json: linksJson) }
        set { linksJson = cardLinksToJson(links: newValue) }
    }

    var hidden: Set<ProducerCardField> {
        get {
            let stored = Set(hiddenFields.split(separator: ",").compactMap { ProducerCardField(rawValue: String($0)) })
            return stored.symmetricDifference(ProducerCardField.optIn)
        }
        set {
            let stored = newValue.symmetricDifference(ProducerCardField.optIn)
            hiddenFields = ProducerCardField.allCases.filter(stored.contains).map(\.rawValue).joined(separator: ",")
        }
    }

    func shows(_ field: ProducerCardField) -> Bool { !hidden.contains(field) }

    /// 名刺 id が無ければ作った行 (形の壊れた id も作り直す)。
    func withCardId() -> MyProducerCard {
        if let cardId, producerCardIdIsValid(id: cardId) { return self }
        var row = self
        row.cardId = producerCardNewId(seed: UUID().uuidString)
        return row
    }

    /// 名刺の刷る色 (nil は先頭の担当の色)。名刺に載せない担当を指していても、組むときにコアが既定に揃える。
    var cardInk: CardInk? {
        get { ink.flatMap { cardInkFromKey(key: $0) } }
        set { ink = newValue.map { cardInkKey(ink: $0) } }
    }

    /// 名刺に載せる担当の選択 (アプリの担当の id、載せる順)。nil はまだ選んでいない。
    /// 選び方 (既定・上限・担当から外れた人を抜く) はコアの `producerCardOshiPickedIds`。
    var cardOshiChoice: [String]? {
        get { cardOshiJson.flatMap { cardOshiChoiceFromJson(json: $0) } }
        set { cardOshiJson = newValue.flatMap { $0.isEmpty ? nil : cardOshiChoiceToJson(ids: $0) } }
    }

    /// P名刺の画像の選択と好きな曲 (まだ選んでいなければ既定の中身。壊れた保存も既定に戻す、規則はコア)。
    var profile: ProfileSheet {
        get { profileJson.isEmpty ? profileSheetDefault() : profileSheetFromJson(json: profileJson) }
        set { profileJson = profileSheetToJson(sheet: newValue) }
    }

    /// P名刺の編集で直した行を、保存する時点の行 (`latest`) に重ねる。P名刺の画像の選択 (大きさ・載せる項目) は
    /// 画像の画面でその場で保存するので今の行のまま (開いた時の古い選択で戻さない)、好きな曲だけは編集のものにする。
    func applyingEdit(onto latest: MyProducerCard?) -> MyProducerCard {
        guard let latest else { return self }
        var row = self
        var profile = latest.profile
        profile.songs = self.profile.songs
        row.profile = profile
        return row
    }
}

/// 名刺に載せる項目のうち、1 つずつ外せるもの。rawValue は保存のキー (変えない)。
enum ProducerCardField: String, CaseIterable, Sendable {
    case oshi
    case message
    case since
    case links
    case showCount = "show_count"
    case songCount = "song_count"
    case next
    case attended
    /// 表の判子の下のブランドの略称 (既定で外す。コアの `ProducerCard.showBrandLabels`)。
    case brandLabels = "brand_labels"

    /// 既定で外す項目。保存の文字列には「載せる」と決めたときだけ書く。
    static let optIn: Set<ProducerCardField> = [.brandLabels]

    var label: String {
        switch self {
        case .oshi: return String(localized: L10n.Common.myPick)
        case .message: return String(localized: L10n.Models.cardFieldMessage)
        case .since: return String(localized: L10n.Models.cardFieldSince)
        case .links: return String(localized: L10n.Models.cardFieldLinks)
        case .showCount: return String(localized: L10n.Models.cardFieldShowCount)
        case .songCount: return String(localized: L10n.Models.cardFieldSongCount)
        case .next: return String(localized: L10n.Models.cardFieldNext)
        case .attended: return String(localized: L10n.Models.cardFieldAttended)
        case .brandLabels: return String(localized: L10n.Models.cardFieldBrandLabels)
        }
    }
}

/// 受け取った P名刺 1 枚。**端末ローカル唯一データ**。
///
/// 名刺の中身は `#` の後ろ (`payload`) のまま持ち、表示のたびにコアで読み解く
/// (読み解き方が変わっても保存した名刺は壊れない)。紙の名刺もコアの `producerCardPayload` で
/// 同じ形にして入れる。写真・受け取った担当の画像は端末のファイル (`ProducerCardFiles`)。
struct ReceivedProducerCard: Codable, FetchableRecord, PersistableRecord, Hashable, Identifiable, Sendable {
    static let databaseTableName = "received_producer_cards"

    enum Source: String, Sendable {
        /// アプリの QR・名刺ファイル・近くの端末から。
        case app
        /// 紙の名刺を撮って取り込んだもの。
        case paper
    }

    var id: String
    var payload: String
    var source: String
    /// 受け取った公演。
    var showId: String?
    /// 受け取った公演の日付 (`YYYY-MM-DD`)。束ねるときに使う。
    var showDate: String?
    var memo: String?
    /// 受け取った日時 (ISO 8601)。会った記録があれば最後に会った日時。
    var receivedAt: String
    var updatedAt: String
    /// 最後に会ったときの受け取り方 (コアの `cardReceiveViaKey`)。nil は不明 (足す前に受け取った名刺)。
    /// 受け取った公演・日時と同じく、最後の会った記録 (`ReceivedCardMeeting`) を写して持つ。
    var via: String? = nil

    enum CodingKeys: String, CodingKey {
        case id, payload, source, memo, via
        case showId = "show_id"
        case showDate = "show_date"
        case receivedAt = "received_at"
        case updatedAt = "updated_at"
    }

    enum Columns {
        static let id = Column(CodingKeys.id)
        static let payload = Column(CodingKeys.payload)
        static let receivedAt = Column(CodingKeys.receivedAt)
    }

    var sourceValue: Source { Source(rawValue: source) ?? .app }

    /// 名刺の中身。読み解けなければ nil (画面は名前の無い名刺として出さずに飛ばす)。
    var card: ProducerCard? { decodeProducerCard(text: payload) }

    static func make(payload: String, source: Source, showId: String?, showDate: String?,
                     memo: String? = nil, via: CardReceiveVia? = nil, now: Date = Date()) -> ReceivedProducerCard {
        let stamp = ISO8601DateFormatter.shared.string(from: now)
        return ReceivedProducerCard(
            id: UUID().uuidString, payload: payload, source: source.rawValue,
            showId: showId, showDate: showDate,
            memo: memo?.isEmpty == true ? nil : memo,
            receivedAt: stamp, updatedAt: stamp,
            via: via.map { cardReceiveViaKey(via: $0) }
        )
    }

    /// 受け取り方 (不明なら nil)。
    var receiveVia: CardReceiveVia? { via.flatMap { cardReceiveViaFromKey(key: $0) } }
}

/// 受け取った名刺の会った記録 1 つ。**端末ローカル唯一データ**。同じ人の名刺は 1 枚にまとめ、会うたびにここへ積む
/// (同じ人の見分け・積み方・何回目かはコアの `cardReceivePlan` / `cardMeetingViews`)。名刺を消すと一緒に消える。
struct ReceivedCardMeeting: Codable, FetchableRecord, PersistableRecord, Hashable, Identifiable, Sendable {
    static let databaseTableName = "received_card_meetings"

    var id: String
    /// 受け取った名刺の行の id。
    var cardId: String
    var showId: String?
    var showDate: String?
    /// 受け取り方 (コアの `cardReceiveViaKey`)。nil は不明。
    var via: String?
    /// 受け取った日時 (ISO 8601)。
    var metAt: String
    /// そのとき受け取った名刺の中身 (詳細の「この時の名刺に戻す」)。足す前の記録は nil。
    var payload: String? = nil

    enum CodingKeys: String, CodingKey {
        case id, via, payload
        case cardId = "card_id"
        case showId = "show_id"
        case showDate = "show_date"
        case metAt = "met_at"
    }

    enum Columns {
        static let cardId = Column(CodingKeys.cardId)
        static let metAt = Column(CodingKeys.metAt)
        static let id = Column(CodingKeys.id)
    }

    /// コアに渡す形。
    var record: CardMeetingRecord {
        CardMeetingRecord(id: id, cardId: cardId, showId: showId, showDate: showDate, via: via, metAt: metAt,
                          payload: payload)
    }

    init(id: String, cardId: String, showId: String?, showDate: String?, via: String?, metAt: String,
         payload: String? = nil) {
        self.id = id
        self.cardId = cardId
        self.showId = showId
        self.showDate = showDate
        self.via = via
        self.metAt = metAt
        self.payload = payload
    }

    init(_ record: CardMeetingRecord) {
        self.init(id: record.id, cardId: record.cardId, showId: record.showId, showDate: record.showDate,
                  via: record.via, metAt: record.metAt, payload: record.payload)
    }
}

/// 名刺に出す公演 1 件 (受け取った公演・共通点・次の現場)。
struct ProducerCardShowInfo: Hashable, Sendable {
    let id: String
    let eventId: String
    let date: String
    /// `showDisplayTitle` で組んだ表記。
    let label: String
    let venue: String?
    /// ライブのブランド (P名刺の画像の担当ブランド・職務経歴に使う)。
    var brandId: String? = nil
}
