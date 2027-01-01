import Foundation

/// 自然文検索 1 回ぶん。往復は `ChatGPTPlanTaskRunner`、判断はコア (`agent::tools::natural_search`)。
@MainActor
enum NaturalSearchRunner {
    /// - Parameters:
    ///   - history: 前のやり取り (続けて聞くとき)。コアが質問と答えを先に積む。
    ///   - onProgress: いま何を調べているかの一言 (コアの文言)。
    static func run(query: String, history: [NaturalSearchTurn] = [],
                    onProgress: (String) -> Void) async throws -> NaturalSearchAnswer {
        let today = JSTDay.today()
        let store = try await AppContainer.shared.coreSnapshot.loadedStore()
        // 楽曲一覧の検索欄と同じ読み取り (札と拾えなかった語) をコアが添える。
        guard let request = try store.naturalSearchChatRequest(query: query, history: history, todayKey: today) else {
            throw ChatGPTPlanTaskRunner.RunnerError(message: String(localized: L10n.Errors.chatgptSearchLength))
        }
        return try await ChatGPTPlanTaskRunner.run(request: request, onProgress: onProgress) { input, items, text in
            let step = try store.naturalSearchStep(input: input, outputItems: items, text: text, todayKey: today)
            return step.answer.map { .finished($0) } ?? .next(step.nextInput)
        }
    }

    /// 答えの下の入力欄に添える、続けて聞く例 (当たった曲で実際に絞れる言い方)。
    static func followUpHint(songIds: [String]) async -> String? {
        guard songIds.count > 1, let store = try? await AppContainer.shared.coreSnapshot.loadedStore() else { return nil }
        return (try? store.naturalSearchFollowUpHint(songIds: songIds)) ?? nil
    }
}
