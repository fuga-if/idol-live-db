import SwiftUI
import UIKit

/// ノートの紙の色。ノートの画面だけはアプリのほかの画面 (会場とチケット) と質感を分け、
/// 静かな紙面にする (2026-12-02 ユーザー「ブログページだけは見た目の質感全然別でいい」)。
/// 色・文字・余白はここ 1 か所に置き、画面には書かない (DS の外の数字を画面に書かないため。docs/DESIGN_SYSTEM.md §15)。
enum NotePaper {
    static let bg = Color(uiColor: dynamic(light: 0xFBF9F4, dark: 0x1B1A1E))
    static let ink = Color(uiColor: dynamic(light: 0x2A272E, dark: 0xE8E4DC))
    static let ink2 = Color(uiColor: dynamic(light: 0x6A6470, dark: 0xB3ADA6))
    static let ink3 = Color(uiColor: dynamic(light: 0xA8A29E, dark: 0x77727A))
    static let sep = Color(uiColor: dynamic(light: 0xE8E2D6, dark: 0x34323A))
    /// 紙の上に置く面 (セトリの曲のカード)。
    static let card = Color(uiColor: dynamic(light: 0xF2EEE5, dark: 0x26252A))

    /// 文字。ノートの紙面は細め・小さめで静かに組む (アプリの `imasText` とは別の書体の段)。
    enum Font {
        /// 種類と日付・保存の状態 (11pt)。
        static let eyebrow = SwiftUI.Font.system(size: 11)
        /// 区切りの見出し・書いた人 (12pt)。
        static let label = SwiftUI.Font.system(size: 12)
        /// 公開した知らせ・URL (13pt)。
        static let small = SwiftUI.Font.system(size: 13)
        /// 本文の抜き出し・空のときの一行・種類のメニュー (14pt)。
        static let body = SwiftUI.Font.system(size: 14)
        /// 言葉のボタン (15pt)。
        static let action = SwiftUI.Font.system(size: 15)
        /// 一覧の題 (19pt 細)。
        static let title = SwiftUI.Font.system(size: 19, weight: .light)
        /// 公開したときの題 (24pt 細)。
        static let display = SwiftUI.Font.system(size: 24, weight: .light)
        /// メニューの下向きの印 (9pt)。
        static let chevron = SwiftUI.Font.system(size: 9, weight: .semibold)
        /// 書く道具の記号 (16pt、選んでいる間は太く)。
        static func tool(on: Bool) -> SwiftUI.Font { .system(size: 16, weight: on ? .semibold : .regular) }
        /// 書式のパネルのキー (15pt、いま使っている書式は太く)。
        static func key(on: Bool) -> SwiftUI.Font { .system(size: 15, weight: on ? .semibold : .regular) }
        /// 帯の「Aa」(17pt)。
        static let formatToggle = SwiftUI.Font.system(size: 17, weight: .medium)
    }

    /// 余白。ノートの紙面の間合い。
    enum Space {
        /// 頭の 2 段の間。
        static let stack: CGFloat = 1
        /// 言葉と下向きの印の間。
        static let inline: CGFloat = 3
        /// 一覧の行の段の間。
        static let rowGap: CGFloat = 6
        /// 一覧の行の上下。
        static let row: CGFloat = 16
        /// 区切りの見出しの上。
        static let sectionTop: CGFloat = 18
        /// 空のときの一行の上下。
        static let quiet: CGFloat = 40
        /// 書く道具の帯の左右・上下。
        static let toolsH: CGFloat = 12
        static let toolsV: CGFloat = 4
        /// 帯の記号のボタンの幅・高さ。
        static let toolWidth: CGFloat = 40
        static let toolHeight: CGFloat = 40
        /// 書式のパネル (NoteFormatPanel): 上下・まとまりの間・キーの間の筋・角・記号と字の間。
        static let panelV: CGFloat = 10
        static let keyGap: CGFloat = 8
        static let keySeam: CGFloat = 1
        static let keyRadius: CGFloat = 8
        static let keyInline: CGFloat = 6
        /// キーの高さ (パネルの高さに合わせて伸びる幅)・太字だけのまとまりの幅。
        static let keyMin: CGFloat = 32
        static let keyMax: CGFloat = 64
        static let keyNarrow: CGFloat = 88
        /// キーボードの高さがまだ分からないときのパネルの高さ。
        static let panelFallback: CGFloat = 260
        /// 公開した画面: 知らせの下・題の下・URL の下・ボタンの間・左右・上。
        static let doneNote: CGFloat = 18
        static let doneTitle: CGFloat = 10
        static let doneURL: CGFloat = 36
        static let doneActions: CGFloat = 28
        static let doneSide: CGFloat = 28
        static let doneTop: CGFloat = 48
    }

    private static func dynamic(light: UInt32, dark: UInt32) -> UIColor {
        UIColor { $0.userInterfaceStyle == .dark ? rgb(dark) : rgb(light) }
    }

    private static func rgb(_ v: UInt32) -> UIColor {
        UIColor(red: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
                blue: CGFloat(v & 0xFF) / 255, alpha: 1)
    }
}
