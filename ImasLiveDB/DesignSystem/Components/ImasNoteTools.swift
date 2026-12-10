import SwiftUI

// =============================================================================
// ブログの書く画面の道具 (docs/DESIGN_SYSTEM.md §2.1・ノートの紙面 NotePaper)
//
// NoteStylePill   いまの段落の種類 (本文 / 大見出し / 小見出し…) と寄せを出す丸い札。
//                 見出しの中にいるときは墨で濃く。押すと書式の帯を開く。
// NoteStyleStrip  本文 / 大見出し / 小見出し と 左 / 中 / 右 の切り替え。
// =============================================================================

/// いまの段落の種類と寄せ。見出しの中にいるときは濃く出す。
struct NoteStylePill: View {
    /// 「大見出し · 中央」など。
    let title: String
    let isHeading: Bool
    let isOpen: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: NotePaper.Space.inline) {
                Text(title)
                    .lineLimit(1)
                    .fixedSize()
                Image(systemName: isOpen ? "chevron.up" : "chevron.down").font(NotePaper.Font.chevron)
            }
            .font(NotePaper.Font.tool(on: isHeading))
            .foregroundStyle(isHeading ? NotePaper.ink : NotePaper.ink2)
            .padding(.horizontal, NotePaper.Space.pillH)
            .frame(height: NotePaper.Space.pillHeight)
            .overlay(Capsule().stroke(isHeading ? NotePaper.ink : NotePaper.sep, lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .padding(.trailing, NotePaper.Space.pillTrailing)
        .accessibilityLabel("段落の種類 \(title)")
        .accessibilityHint("本文・大見出し・小見出しと寄せを切り替えます")
    }
}

/// 本文 / 大見出し / 小見出し と 左 / 中 / 右。値は書く面の命令 (`p` / `h1` / `h`、`""` / `center` / `right`)。
struct NoteStyleStrip: View {
    @Binding var block: String
    @Binding var align: String
    let canAlign: Bool

    var body: some View {
        HStack(spacing: NotePaper.Space.stripGap) {
            Picker("段落の種類", selection: $block) {
                Text("本文").tag("p")
                Text("大見出し").tag("h1")
                Text("小見出し").tag("h")
            }
            Picker("寄せ", selection: $align) {
                Image(systemName: "text.alignleft").accessibilityLabel("左寄せ").tag("")
                Image(systemName: "text.aligncenter").accessibilityLabel("中央寄せ").tag("center")
                Image(systemName: "text.alignright").accessibilityLabel("右寄せ").tag("right")
            }
            .frame(maxWidth: NotePaper.Space.alignPickerMax)
            .disabled(!canAlign)
        }
        .pickerStyle(.segmented)
        .padding(.bottom, NotePaper.Space.stripBottom)
    }
}
