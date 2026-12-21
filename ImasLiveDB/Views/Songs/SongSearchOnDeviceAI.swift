import Foundation
import os
#if canImport(FoundationModels)
import FoundationModels
#endif

/// 楽曲の検索欄の文を、端末の中の AI (Apple の Foundation Models) に読ませる。
///
/// 呼ぶのは**規則 (コアの `song_sentence`) で拾い残しがあり、打つ手が止まったときだけ**
/// (`SongListViewModel.scheduleAI`)。通信もしない・費用もかからないが、1 回あたり
/// 数百 ms〜秒かかるので打鍵ごとには回さない。
///
/// AI にはデータを渡さない。**条件の形だけ**を答えさせ (`@Generable`)、名前は文字のまま
/// 受け取ってコアの名前の引き当て (`song_sentence_from_ai`) に通す。AI がデータを知らなくて
/// よく、引けない名前は札に「見つからない」で残る。
///
/// Apple Intelligence に対応した端末で iOS 26 以降、日本語に対応しているときだけ動く。
/// それ以外 (未対応端末・Apple Intelligence が切ってある・モデルの準備中) では何もしない。
enum SongSearchOnDeviceAI {
    /// いまこの端末で使えるか。
    static var isAvailable: Bool {
        #if canImport(FoundationModels)
        if #available(iOS 26, *) {
            let model = SystemLanguageModel.default
            guard case .available = model.availability else { return false }
            return model.supportsLocale(Locale(identifier: "ja_JP"))
        }
        #endif
        return false
    }

    /// 文を読ませて条件の形を返す。使えない・失敗したら nil。
    static func read(_ text: String) async -> SongSearchAiShape? {
        #if canImport(FoundationModels)
        if #available(iOS 26, *) {
            return await Reader.read(text)
        }
        #endif
        return nil
    }
}

#if canImport(FoundationModels)
@available(iOS 26, *)
private enum Reader {
    static let instructions = """
    あなたはアイドルの楽曲データベースの検索欄に打たれた日本語の文を、検索条件に分解する係です。
    データは持っていないので、名前は文に書かれた文字のまま答えてください (補ったり言い換えたりしない)。
    当てはまらない欄は空にしてください。
    """

    static func read(_ text: String) async -> SongSearchAiShape? {
        do {
            let session = LanguageModelSession(instructions: instructions)
            let answer = try await session.respond(to: text, generating: SongSearchAIAnswer.self).content
            return answer.shape
        } catch {
            Logger.database.error("song_search_ai_failed: \(error.localizedDescription)")
            return nil
        }
    }
}

/// AI に答えさせる形。コアの `SongSearchAiShape` と 1:1 (語の意味はそちらのドキュメント)。
@available(iOS 26, *)
@Generable
private struct SongSearchAIAnswer {
    @Guide(description: "その人の持ち歌を探しているときの、アイドルまたはユニットの名前")
    var singers: [String]
    @Guide(description: "ライブなどでその曲を歌った (披露した) アイドルの名前")
    var performers: [String]
    @Guide(description: "会場の名前 (例: 武道館、さいたまスーパーアリーナ)")
    var venues: [String]
    @Guide(description: "ライブ (公演) の名前や略称")
    var lives: [String]
    @Guide(description: "作詞者の名前")
    var lyricists: [String]
    @Guide(description: "作曲者の名前")
    var composers: [String]
    @Guide(description: "編曲者の名前")
    var arrangers: [String]
    @Guide(description: "CD やシリーズの名前・略称")
    var cdNames: [String]
    @Guide(description: "年の範囲の始まり (西暦)。去年・今年などは西暦に直す。無ければ空")
    var yearFrom: Int?
    @Guide(description: "年の範囲の終わり (西暦)。1 年だけなら始まりと同じ。無ければ空")
    var yearTo: Int?
    @Guide(description: "年がライブで歌った年なら true、曲が出た年なら false")
    var yearIsPerformance: Bool
    @Guide(description: "合同ライブ (複数ブランドのライブ) での披露を探しているか")
    var joint: Bool
    @Guide(description: "初披露を探しているか")
    var firstTime: Bool
    @Guide(description: "曲の種類。solo / unit / all (全体曲) / cover / tie_in のどれか")
    var songTypes: [String]
    @Guide(description: "サブスクの配信。配信中なら available、未解禁なら unreleased、指定が無ければ空")
    var streaming: String?
    @Guide(description: "配信サービス。apple_music / spotify / youtube_music / amazon_music / line_music")
    var services: [String]
    @Guide(description: "現地で聴いた (回収した) 曲なら true、まだなら false、指定が無ければ空")
    var collected: Bool?
    @Guide(description: "お気に入りの曲だけを探しているか")
    var favorite: Bool
    @Guide(description: "並び順。披露が多い順なら performance、新しい順なら release、五十音順なら kana。指定が無ければ空")
    var sort: String?
    @Guide(description: "並びが少ない順・古い順なら true")
    var sortAscending: Bool?
    @Guide(description: "上のどれにも当たらない、曲名の一部と思われる語")
    var titleWords: [String]

    var shape: SongSearchAiShape {
        SongSearchAiShape(
            singers: singers, performers: performers, venues: venues, lives: lives,
            lyricists: lyricists, composers: composers, arrangers: arrangers, cdNames: cdNames,
            yearFrom: yearFrom.map(Int32.init), yearTo: yearTo.map(Int32.init),
            yearIsPerformance: yearIsPerformance, joint: joint, firstTime: firstTime,
            songTypes: songTypes, streaming: streaming, services: services, collected: collected,
            favorite: favorite, sort: sort, sortAscending: sortAscending, titleWords: titleWords)
    }
}
#endif
