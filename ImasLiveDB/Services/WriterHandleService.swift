import Foundation

/// 書き手の @ID の読み書き (`imas-live-api/src/routes/handles.ts`)。
/// 形・言い方・次に変えられる日の規則はコア (`writer_handle.rs`)。ここは通信と AuthService への反映だけ。
@MainActor
enum WriterHandleService {
    struct Mine: Decodable, Sendable {
        let handle: String?
        /// 次に変えられる日時 (ISO 8601)。nil なら今変えられる。
        let changeableAt: String?
    }

    /// 保存の失敗。画面に出す 1 行はコアが決める。
    struct SaveFailure: Error {
        let message: String
    }

    /// 自分の @ID と次に変えられる日時。
    static func loadMine() async throws -> Mine {
        let mine: Mine = try await APIClient.shared.request("GET", path: "/users/me/handle", authorized: true)
        AuthService.shared.adoptWriterHandle(mine.handle)
        return mine
    }

    /// その @ID が使えるか (入力中に引く)。通信の失敗は `.unknown` (保存のときにサーバがもう一度確かめる)。
    static func check(_ handle: String) async -> HandleCheck {
        struct Resp: Decodable { let available: Bool; let reason: String? }
        do {
            // ログインしていれば付ける (自分が持っていた ID は「使える」と答えてもらうため)。
            let resp: Resp = try await APIClient.shared.request(
                "GET", path: "/handles/\(handle)", authorized: AuthService.shared.isSignedIn)
            return writerHandleCheckFromServer(
                handle: handle, current: AuthService.shared.writerHandle,
                available: resp.available, reason: resp.reason)
        } catch {
            return .unknown
        }
    }

    /// @ID を決める・変える。決まった @ID と次に変えられる日時を返す。
    static func save(_ handle: String) async throws -> Mine {
        let body = try String(data: JSONEncoder().encode(["handle": handle]), encoding: .utf8)
        do {
            let data = try await APIClient.shared.requestKeepingRejection(
                "PUT", path: "/users/me/handle", queryItems: nil, jsonBody: body, authorized: true)
            let mine = try JSONDecoder().decode(Mine.self, from: data)
            AuthService.shared.adoptWriterHandle(mine.handle)
            return mine
        } catch let rejection as APIRejection {
            struct Body: Decodable { let reason: String?; let changeableAt: String? }
            let parsed = try? JSONDecoder().decode(Body.self, from: Data(rejection.body.utf8))
            throw SaveFailure(message: writerHandleSaveError(
                status: UInt16(clamping: rejection.status), reason: parsed?.reason,
                changeableAt: parsed?.changeableAt, nowEpochSeconds: Int64(Date().timeIntervalSince1970)))
        } catch APIClientError.notAuthorized {
            throw SaveFailure(message: writerHandleSaveError(
                status: 401, reason: nil, changeableAt: nil, nowEpochSeconds: Int64(Date().timeIntervalSince1970)))
        } catch let failure as SaveFailure {
            throw failure
        } catch {
            throw SaveFailure(message: writerHandleSaveError(
                status: 0, reason: nil, changeableAt: nil, nowEpochSeconds: Int64(Date().timeIntervalSince1970)))
        }
    }

    /// ノートを公開する前に通す。@ID が無ければ決める画面を出し、決まった @ID を返す
    /// (決めずに閉じたら nil。呼ぶ側は公開をやめる)。
    static func ensureBeforePublish() async -> String? {
        if let handle = AuthService.shared.writerHandle { return handle }
        if let handle = try? await loadMine().handle { return handle }
        return await WriterHandlePrompt.present(.beforePublish)
    }
}
