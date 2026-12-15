import SwiftUI

/// 曲の行に出すマイマーク (メモ・担当が歌う・現地回収)。
///
/// 楽曲タブの一覧と、シリーズ・アルバム・作家などで絞った一覧は同じ「曲の一覧」なので、
/// 行の印も同じものを出す。片方だけで集めると、開く場所によって行の情報が減って見える。
struct SongRowMarks: Equatable {
    var notedSongIds: Set<String> = []
    var myPickSongIds: Set<String> = []
    var collectedCounts: [String: Int] = [:]

    @MainActor
    static func load(songReading: any SongReading,
                     markService: UserMarkService = .shared) async -> SongRowMarks {
        SongRowMarks(
            notedSongIds: Set(markService.allMarked(kind: .note, entity: .song)),
            myPickSongIds: await pickSongIds(songReading: songReading, markService: markService),
            collectedCounts: (try? await songReading.songCollectedCounts()) ?? [:]
        )
    }

    /// 担当アイドルが原唱に絡む曲の song_id 集合。担当未設定なら空集合。
    @MainActor
    static func pickSongIds(songReading: any SongReading,
                            markService: UserMarkService = .shared) async -> Set<String> {
        let pickIdols = Set(markService.allMarked(kind: .myPick, entity: .idol))
        guard !pickIdols.isEmpty else { return [] }
        return (try? await songReading.songIdsWithAnyArtist(idolIds: pickIdols)) ?? []
    }
}

extension View {
    /// 曲の一覧 (List) の器。楽曲タブと絞り込み一覧で同じ地・余白にする。
    func songListContainer() -> some View {
        self
            .listStyle(.plain)
            .readableContentMargins()
            .scrollContentBackground(.hidden)
            .background(DS.bg)
    }

    /// 曲の一覧の 1 行の置き方 (紙の面・List の余白なし・区切り線の色)。
    ///
    /// 余白は `ImasRow` が自分で持つので、List の余白は 0 にする。`ImasRow` も自分で 0 を指定しているが、
    /// それが効くのは行そのものが List の直下にあるときだけで、`VStack` などで包むと List の余白が
    /// 足されて行が右にずれ、縦にも間延びする (シリーズの曲一覧がそうなっていた)。
    func songListRow() -> some View {
        self
            .listRowInsets(EdgeInsets())
            .listRowBackground(DS.surface)
            .listRowSeparatorTint(DS.sep)
    }
}
