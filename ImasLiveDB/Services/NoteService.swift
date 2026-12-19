import Foundation
import ImageIO
import UIKit

/// ノート (ブログ) の読み書き (`imas-live-api/src/routes/notes.ts`)。
/// 書き方の規則・断られたときの言い方はコア (`notes.rs`)。ここは通信だけ。
@MainActor
enum NoteService {
    /// 一覧の 1 行 (公開したノート)。
    struct Item: Decodable, Identifiable, Hashable, Sendable {
        struct Author: Decodable, Hashable, Sendable {
            let name: String
            let handle: String?
            /// プロフィール画像 (無ければ頭文字の判子)。
            let avatarUrl: String?
        }
        let id: String
        let kind: String
        let title: String
        let preview: String?
        let charCount: Int?
        let showId: String?
        let showIds: [String]?
        let likeCount: Int?
        let publishedAt: String
        let updatedAt: String?
        let author: Author
        /// 自分のノートだけ (`published` / `hidden`)。
        let status: String?
    }

    /// 1 本 (本文つき)。
    struct Full: Decodable, Sendable {
        let id: String
        let kind: String
        let title: String
        let showId: String?
        let showIds: [String]?
        let markdown: String

        /// 付けた公演 (古い順)。`showIds` を返さない頃の API なら `showId` の 1 つ。
        var shows: [String] { NoteService.shows(showIds, showId) }
    }

    /// 下書きの一覧の 1 行。
    struct DraftItem: Decodable, Identifiable, Hashable, Sendable {
        let id: String
        let noteId: String?
        let kind: String
        let title: String
        let head: String
        let showId: String?
        let showIds: [String]?
        let updatedAt: String
    }

    /// 下書き 1 本。
    struct Draft: Decodable, Sendable {
        let id: String
        let noteId: String?
        let kind: String
        let title: String
        let markdown: String
        let showId: String?
        let showIds: [String]?
        /// 最後に保存した時刻 (保存のときに送り、別の端末が先に書き換えていたら気づくため)。
        let updatedAt: String?

        var shows: [String] { NoteService.shows(showIds, showId) }
    }

    /// 付けた公演。`showIds` が正、無ければ `showId` の 1 つ。
    nonisolated static func shows(_ ids: [String]?, _ first: String?) -> [String] {
        ids ?? first.map { [$0] } ?? []
    }

    /// 送る中身。
    struct Payload: Sendable, Equatable {
        var kind: String
        var title: String
        var markdown: String
        /// 参戦レポの公演 (古い順。同じライブの DAY1・DAY2 など)。
        var showIds: [String] = []
        /// 書き直しの元のノート (新しく書くなら nil)。
        var noteId: String?
    }

    /// 断られた (画面に出す 1 行はコアが決めたもの)。
    struct Failure: Error {
        let message: String
    }

    // MARK: - 読む

    static func latest() async throws -> [Item] {
        #if DEBUG
        if NotesPreviewHarness.envMode != nil { return NotesPreviewHarness.latest }
        #endif
        struct R: Decodable { let notes: [Item] }
        let r: R = try await decode(send("GET", "/notes", query: [URLQueryItem(name: "sort", value: "latest")], authorized: false))
        return r.notes
    }

    /// フォロー中の書き手のノート (新しい順。Pデスク)。
    static func following(limit: Int = 20) async throws -> [Item] {
        struct R: Decodable { let notes: [Item] }
        let r: R = try await decode(send("GET", "/me/following-notes", query: [URLQueryItem(name: "limit", value: String(limit))]))
        return r.notes
    }

    /// 人気のノート (Pデスクで、誰もフォローしていないときに少し出す)。
    static func popular(limit: Int = 5) async throws -> [Item] {
        struct R: Decodable { let notes: [Item] }
        let r: R = try await decode(send("GET", "/notes", query: [
            URLQueryItem(name: "sort", value: "popular"), URLQueryItem(name: "limit", value: String(limit)),
        ], authorized: false))
        return r.notes
    }

    /// その公演・曲などが出てくるブログ (新しい順。`GET /notes/refs/:kind/:id`)。
    static func refs(kind: String, id: String, limit: Int = 50) async throws -> [Item] {
        #if DEBUG
        if NotesPreviewHarness.envMode != nil { return NotesPreviewHarness.latest }
        #endif
        struct R: Decodable { let notes: [Item] }
        let escaped = id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? id
        let r: R = try await decode(send("GET", "/notes/refs/\(kind)/\(escaped)",
                                         query: [URLQueryItem(name: "limit", value: String(limit))], authorized: false))
        return r.notes
    }

    static func mine() async throws -> [Item] {
        #if DEBUG
        if NotesPreviewHarness.envMode != nil { return NotesPreviewHarness.mine }
        #endif
        struct R: Decodable { let notes: [Item] }
        let r: R = try await decode(send("GET", "/me/notes"))
        return r.notes
    }

    static func drafts() async throws -> [DraftItem] {
        #if DEBUG
        if NotesPreviewHarness.envMode != nil { return [] }
        #endif
        struct R: Decodable { let drafts: [DraftItem] }
        let r: R = try await decode(send("GET", "/me/note-drafts"))
        return r.drafts
    }

    static func note(id: String) async throws -> Full {
        struct R: Decodable { let note: Full }
        let r: R = try await decode(send("GET", "/notes/\(id)", authorized: false))
        return r.note
    }

    static func draft(id: String) async throws -> Draft {
        struct R: Decodable { let draft: Draft }
        let r: R = try await decode(send("GET", "/me/note-drafts/\(id)"))
        return r.draft
    }

    // MARK: - 書く

    /// 下書きを残した結果。
    struct SavedDraft: Sendable {
        let id: String
        /// 次の保存で送る時刻 (古い API は返さない)。
        let updatedAt: String?
        /// 別の端末が先に同じ下書きを書き換えていたので、新しい下書きに分けて残した (そのときに出す 1 行)。
        let forkedMessage: String?
    }

    /// 下書きを残す。`draftId` が nil なら作る。
    /// `baseUpdatedAt` は書く画面が最後に読んだ・保存した時刻。アプリと Web で同じ下書きを開いていて
    /// 向こうが先に書き換えていたら、API は上書きせず 409 (conflict) を返すので、こちらは新しい下書きに残す。
    static func saveDraft(_ p: Payload, draftId: String?, baseUpdatedAt: String?) async throws -> SavedDraft {
        #if DEBUG
        if NotesPreviewHarness.envMode != nil { return SavedDraft(id: draftId ?? "draft_preview", updatedAt: nil, forkedMessage: nil) }
        #endif
        struct R: Decodable { let id: String; let updatedAt: String? }
        var body: [String: Any] = ["kind": p.kind, "title": p.title, "markdown": p.markdown, "showIds": p.showIds]
        if let s = p.showIds.first { body["showId"] = s }
        if let n = p.noteId { body["noteId"] = n }
        if let draftId {
            var put = body
            if let baseUpdatedAt { put["baseUpdatedAt"] = baseUpdatedAt }
            do {
                let r: R = try decode(try await sendKeepingRejection("PUT", "/me/note-drafts/\(draftId)", json: put))
                return SavedDraft(id: draftId, updatedAt: r.updatedAt, forkedMessage: nil)
            } catch let rejection as APIRejection where rejection.status == 409 && rejection.body.contains("\"conflict\":true") {
                let r: R = try decode(try await send("POST", "/me/note-drafts", json: body))
                return SavedDraft(id: r.id, updatedAt: r.updatedAt,
                                  forkedMessage: noteRejectionMessage(status: 409, responseJson: rejection.body))
            }
        }
        let r: R = try decode(try await send("POST", "/me/note-drafts", json: body))
        return SavedDraft(id: r.id, updatedAt: r.updatedAt, forkedMessage: nil)
    }

    static func deleteDraft(id: String) async {
        _ = try? await send("DELETE", "/me/note-drafts/\(id)")
    }

    /// 公開する (`noteId` があれば書き直し)。公開したノートの id を返す。
    static func publish(_ p: Payload, draftId: String?) async throws -> String {
        struct R: Decodable { let note: Full? }
        var body: [String: Any] = ["kind": p.kind, "title": p.title, "markdown": p.markdown, "showIds": p.showIds]
        body["showId"] = p.showIds.first ?? NSNull()
        if let draftId { body["draftId"] = draftId }
        let data = try await send(p.noteId == nil ? "POST" : "PUT",
                                  p.noteId.map { "/notes/\($0)" } ?? "/notes", json: body)
        let r: R = try decode(data)
        guard let id = r.note?.id ?? p.noteId else { throw Failure(message: noteRejectionMessage(status: 500, responseJson: "")) }
        return id
    }

    /// 取り下げる (本人)。ページも見られなくなる。
    static func withdraw(id: String) async throws {
        _ = try await send("DELETE", "/notes/\(id)", rejection: noteModerationRejectionMessage)
    }

    // MARK: - 画像

    /// 写真を上げる。長辺と品質はコアの値に縮めた JPEG にしてから送る (位置情報などの付帯情報は付けない)。
    /// 返すのは本文に差し込む URL。`progress` には送った割合 (0〜1)。
    static func uploadImage(_ original: Data, progress: @escaping @Sendable (Double) -> Void) async throws -> String {
        struct R: Decodable { let url: String }
        #if DEBUG
        // 見た目確認用: 縮めるところまでは本物、送るのは止めて進み具合だけ流す。
        if NotesPreviewHarness.envMode != nil {
            _ = jpegForUpload(original)
            for step in 1...10 {
                try? await Task.sleep(for: .milliseconds(120))
                progress(Double(step) / 10)
            }
            return "https://idollivedb.fugaapp.site/notes/img/preview0001.jpg"
        }
        #endif
        guard let jpeg = await Task.detached(priority: .userInitiated, operation: { jpegForUpload(original) }).value else {
            throw Failure(message: noteImageRejectionMessage(status: 400, responseJson: ""))
        }
        do {
            let data = try await APIClient.shared.uploadKeepingRejection(
                "POST", path: "/notes/images", data: jpeg, contentType: "image/jpeg", progress: progress)
            let r: R = try decode(data)
            return r.url
        } catch let r as APIRejection {
            throw Failure(message: noteImageRejectionMessage(status: UInt16(clamping: r.status), responseJson: r.body))
        } catch APIClientError.notAuthorized {
            throw Failure(message: noteImageRejectionMessage(status: 401, responseJson: ""))
        } catch let f as Failure {
            throw f
        } catch {
            throw Failure(message: noteImageRejectionMessage(status: 0, responseJson: ""))
        }
    }

    /// 長辺を縮めた JPEG。向きは焼き込み、元の付帯情報 (位置・機種など) は持ち越さない。
    nonisolated static func jpegForUpload(_ data: Data) -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: Int(noteImageMaxEdge()),
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: image).jpegData(compressionQuality: noteImageJpegQuality())
    }

    // MARK: - 通報

    /// 読む人とノートの間柄 (`GET /notes/:id/me`)。ここで使うのは通報に要る 2 つだけ。
    struct ViewerState: Decodable, Sendable {
        let reported: Bool
        let mine: Bool
    }

    static func viewerState(id: String) async throws -> ViewerState {
        #if DEBUG
        if NotesPreviewHarness.envMode != nil { return ViewerState(reported: false, mine: false) }
        #endif
        let state: ViewerState = try decode(await send("GET", "/notes/\(id)/me", rejection: noteModerationRejectionMessage))
        return state
    }

    /// 通報する (本人のノートはサーバが断る)。`reason` は `noteReportReasons()` の wire。
    static func report(id: String, reason: String, detail: String) async throws {
        let body = noteReportBodyJson(reason: reason, detail: detail)
        _ = try await send("POST", "/notes/\(id)/report", rawJson: body, rejection: noteModerationRejectionMessage)
    }

    // MARK: - 通信

    /// `rejection` は断られたときの言い方 (書く側と、消す・通報する側で言葉が違う。どちらもコア)。
    private static func send(_ method: String, _ path: String, query: [URLQueryItem]? = nil,
                             json: [String: Any]? = nil, rawJson: String? = nil, authorized: Bool = true,
                             rejection: (UInt16, String) -> String = noteRejectionMessage) async throws -> Data {
        let body = try rawJson ?? json.map { String(decoding: try JSONSerialization.data(withJSONObject: $0), as: UTF8.self) }
        do {
            return try await APIClient.shared.requestKeepingRejection(
                method, path: path, queryItems: query, jsonBody: body, authorized: authorized)
        } catch let r as APIRejection {
            throw Failure(message: rejection(UInt16(clamping: r.status), r.body))
        } catch APIClientError.notAuthorized {
            throw Failure(message: rejection(401, ""))
        } catch let f as Failure {
            throw f
        } catch {
            throw Failure(message: rejection(0, ""))
        }
    }

    /// `send` と同じだが、断られたら `APIRejection` のまま投げる (下書きの 409 を見分けるため)。
    /// それ以外の失敗は `send` と同じく `Failure` にする。
    private static func sendKeepingRejection(_ method: String, _ path: String, json: [String: Any]) async throws -> Data {
        let body = String(decoding: try JSONSerialization.data(withJSONObject: json), as: UTF8.self)
        do {
            return try await APIClient.shared.requestKeepingRejection(
                method, path: path, queryItems: nil, jsonBody: body, authorized: true)
        } catch let r as APIRejection where r.status == 409 {
            throw r
        } catch let r as APIRejection {
            throw Failure(message: noteRejectionMessage(status: UInt16(clamping: r.status), responseJson: r.body))
        } catch APIClientError.notAuthorized {
            throw Failure(message: noteRejectionMessage(status: 401, responseJson: ""))
        } catch {
            throw Failure(message: noteRejectionMessage(status: 0, responseJson: ""))
        }
    }

    private static func decode<T: Decodable>(_ data: Data) throws -> T {
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw Failure(message: noteRejectionMessage(status: 500, responseJson: ""))
        }
    }
}
