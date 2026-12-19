#if DEBUG
import SwiftUI

/// ノートの一覧 (消す・通報する) をサンプルで撮る DEBUG 専用ハーネス (本番 API には触らない)。
///
///     SIMCTL_CHILD_SCREENSHOT_MODE=1 SIMCTL_CHILD_NOTES_PREVIEW=everyone \
///     xcrun simctl launch <udid> com.fugaif.ImasLiveDB
///
/// mode: everyone (みんな・長押しで通報) / own (自分・払うと消す) / report (通報シート) /
///       write (書く画面。下書きは送らない。歌詞の引用は本物の歌詞 API から読む) /
///       writeSample (大見出し・寄せ・セトリの 1 曲のカードが入った書く画面)
struct NotesPreviewHarness: View {
    enum Mode: String {
        case everyone, own, report, write, writeSample
    }

    static var envMode: Mode? {
        ProcessInfo.processInfo.environment["NOTES_PREVIEW"].flatMap(Mode.init(rawValue:))
    }

    let mode: Mode

    var body: some View {
        NavigationStack {
            switch mode {
            case .everyone: NotesView(initialTab: 0)
            case .own: NotesView(initialTab: 1)
            case .report: NoteReportSheet(noteId: "sample") {}
            case .write: NoteWritingSheet(request: NoteEditorRequest(kind: "songs", title: "冬に聴きたい 5 曲"))
            case .writeSample: NoteWritingSheet(request: NoteEditorRequest(kind: "report", title: "シンデレラ初現地レポ",
                                                                         markdown: Self.sampleMarkdown))
            }
        }
        .onAppear { AuthService.shared.isSignedIn = true }
    }

    // MARK: - サンプル (NoteService が DEBUG で差し替える)

    static let sampleMarkdown = """
    先日のシンデレラ15thに参加してきたので、振り返っていきます。

    # LOVE-Party

    ::setlist[sh_シンデレラガールズ_15周年_大型イベント_1]{from=2 to=2}

    開幕直後のユニット曲でいきなり泣いた。

    ::setlist[sh_シンデレラガールズ_15周年_大型イベント_1]{from=3 to=3}

    ::setlist[sh_シンデレラガールズ_15周年_大型イベント_1]{from=4 to=4}

    ## MC

    ::: center
    「15 年いっしょにいてくれてありがとう」
    :::

    ::: right
    — DAY1 の締めの挨拶より
    :::
    """

    static func item(_ id: String, _ kind: String, _ title: String, _ preview: String, _ name: String,
                     _ handle: String?, _ date: String) -> NoteService.Item {
        NoteService.Item(id: id, kind: kind, title: title, preview: preview, charCount: 1200, showId: nil, showIds: nil,
                         likeCount: 3, publishedAt: date, updatedAt: nil,
                         author: .init(name: name, handle: handle, avatarUrl: nil), status: "published")
    }

    static let mine: [NoteService.Item] = [
        item("m1", "report", "初めての現地で泣いた話", "開演前の影ナレからもう駄目だった。1 曲目のイントロで…", "ふが", "fuga", "2026-11-30 21:10:00"),
        item("m2", "songs", "冬に聴きたい 5 曲", "寒くなると聴きたくなる曲を、思い出と一緒に並べました。", "ふが", "fuga", "2026-11-24 08:02:00"),
    ]

    static let latest: [NoteService.Item] = [
        item("e1", "oshi", "担当の好きなところを 10 個", "声の明るさ、MC の間、ダンスの細かい手の動き…", "みかん", "mikan_p", "2026-12-01 23:40:00"),
        item("e2", "ranking", "個人的ユニット曲ランキング", "迷いに迷って 10 曲。1 位は誰がなんと言おうと…", "しずく", nil, "2026-12-01 19:05:00"),
        mine[0],
        item("e3", "free", "遠征の持ち物メモ", "モバイルバッテリーは 2 個。ペンライトの電池は…", "とおる", "tooru", "2026-11-29 12:00:00"),
    ]
}
#endif
