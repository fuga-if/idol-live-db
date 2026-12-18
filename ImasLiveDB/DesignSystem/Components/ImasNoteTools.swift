import SwiftUI

// =============================================================================
// ブログの書く画面の道具 (docs/DESIGN_SYSTEM.md §2.1・ノートの紙面 NotePaper)
//
// NoteToolButton      キーボードの上の帯の記号のボタン (いま効いているものは墨で太く)。
// NoteFormatToggle    帯の「Aa」。押すとキーボードの代わりに書式のパネルを出す。開いている間は墨の地。
// NoteFormatPanel     書式のパネル (キーボードと同じ高さ)。段落の種類・太字・寄せ・区切り線・上下に動かす。
//                     いま使っている書式のキーは墨の地に紙の字。
// NoteSetlistRangeBar セトリの差し込みを選んでいる間の帯の頭。何曲目から何曲目かをメニューで替える。
// =============================================================================

/// キーボードの上の帯の記号のボタン。
struct NoteToolButton: View {
    let symbol: String
    let label: String
    var on = false
    var enabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(NotePaper.Font.tool(on: on))
                .foregroundStyle(!enabled ? NotePaper.sep : on ? NotePaper.ink : NotePaper.ink3)
                .frame(width: NotePaper.Space.toolWidth, height: NotePaper.Space.toolHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(label)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// 帯の「Aa」。書式のパネルを開く・閉じる。
struct NoteFormatToggle: View {
    let isOpen: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text("Aa")
                .font(NotePaper.Font.formatToggle)
                .foregroundStyle(isOpen ? NotePaper.bg : NotePaper.ink2)
                .frame(width: NotePaper.Space.toolWidth, height: NotePaper.Space.keyMin)
                .background(isOpen ? NotePaper.ink : .clear, in: RoundedRectangle(cornerRadius: NotePaper.Space.keyRadius))
                .frame(height: NotePaper.Space.toolHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("書式")
        .accessibilityHint(isOpen ? "キーボードに戻ります" : "キーボードの代わりに書式のパネルを出します")
        .accessibilityAddTraits(isOpen ? .isSelected : [])
    }
}

/// 書式のパネル。値は書く面の命令 (`p` / `h1` / `h` / `q` / `ul`、`""` / `center` / `right`)。
struct NoteFormatPanel: View {
    let block: String
    let align: String
    let bold: Bool
    let canMoveUp: Bool
    let canMoveDown: Bool
    let onBlock: (String) -> Void
    let onAlign: (String) -> Void
    let onBold: () -> Void
    let onRule: () -> Void
    let onMove: (Int) -> Void

    private var canAlign: Bool { ["p", "h1", "h"].contains(block) }

    var body: some View {
        VStack(spacing: NotePaper.Space.keyGap) {
            group {
                key("本文", on: block == "p") { onBlock("p") }
                key("大見出し", on: block == "h1") { onBlock("h1") }
                key("小見出し", on: block == "h") { onBlock("h") }
            }
            HStack(spacing: NotePaper.Space.keyGap) {
                group {
                    key("引用", symbol: "text.quote", on: block == "q") { onBlock("q") }
                    key("箇条書き", symbol: "list.bullet", on: block == "ul") { onBlock("ul") }
                }
                group { key("太字", symbol: "bold", on: bold, iconOnly: true, action: onBold) }
                    .frame(maxWidth: NotePaper.Space.keyNarrow)
            }
            HStack(spacing: NotePaper.Space.keyGap) {
                group {
                    key("左寄せ", symbol: "text.alignleft", on: canAlign && align.isEmpty, iconOnly: true, enabled: canAlign) { onAlign("") }
                    key("中央寄せ", symbol: "text.aligncenter", on: canAlign && align == "center", iconOnly: true, enabled: canAlign) { onAlign("center") }
                    key("右寄せ", symbol: "text.alignright", on: canAlign && align == "right", iconOnly: true, enabled: canAlign) { onAlign("right") }
                }
                group { key("区切り線", symbol: "minus", action: onRule) }
            }
            group {
                key("上へ", symbol: "arrow.up", enabled: canMoveUp) { onMove(-1) }
                key("下へ", symbol: "arrow.down", enabled: canMoveDown) { onMove(1) }
            }
        }
        .padding(.horizontal, NotePaper.Space.toolsH)
        .padding(.vertical, NotePaper.Space.panelV)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    /// 続いたキーを 1 つの角丸にまとめる (キーの間は紙の細い筋)。
    private func group(@ViewBuilder _ keys: () -> some View) -> some View {
        HStack(spacing: NotePaper.Space.keySeam) { keys() }
            .clipShape(RoundedRectangle(cornerRadius: NotePaper.Space.keyRadius))
    }

    private func key(_ label: String, symbol: String? = nil, on: Bool = false, iconOnly: Bool = false,
                     enabled: Bool = true, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: NotePaper.Space.keyInline) {
                if let symbol { Image(systemName: symbol) }
                if !iconOnly { Text(label).lineLimit(1) }
            }
            .font(NotePaper.Font.key(on: on))
            .foregroundStyle(on ? NotePaper.bg : enabled ? NotePaper.ink : NotePaper.ink3)
            .frame(maxWidth: .infinity, minHeight: NotePaper.Space.keyMin, maxHeight: NotePaper.Space.keyMax)
            .background(on ? NotePaper.ink : NotePaper.card)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(label)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// セトリの差し込みを選んでいる間の帯の頭。「M3 〜 M5」の両端をメニューで替える。
struct NoteSetlistRangeBar: View {
    struct Song: Identifiable {
        let no: Int
        let title: String
        var id: Int { no }
    }

    let from: Int
    let to: Int
    /// 公演のセトリ (読み込み中は空)。
    let songs: [Song]
    /// 始め (`false`) か終わり (`true`) を何曲目に替えるか。
    let onPick: (_ end: Bool, _ no: Int) -> Void

    var body: some View {
        HStack(spacing: NotePaper.Space.inline) {
            edge(end: false, value: from)
            Text("〜")
                .font(NotePaper.Font.body)
                .foregroundStyle(NotePaper.ink3)
            edge(end: true, value: to)
        }
        .disabled(songs.isEmpty)
        .padding(.leading, NotePaper.Space.inline)
    }

    private func edge(end: Bool, value: Int) -> some View {
        Menu {
            Picker(end ? "ここまで" : "ここから", selection: Binding(get: { value }, set: { onPick(end, $0) })) {
                ForEach(songs) { song in
                    Text("M\(song.no)  \(song.title)").tag(song.no)
                }
            }
        } label: {
            HStack(spacing: NotePaper.Space.inline) {
                Text("M\(value)").monospacedDigit()
                Image(systemName: "chevron.down").font(NotePaper.Font.chevron)
            }
            .font(NotePaper.Font.tool(on: true))
            .foregroundStyle(NotePaper.ink)
            .frame(height: NotePaper.Space.toolHeight)
            .padding(.horizontal, NotePaper.Space.inline)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(end ? "ここまで \(value) 曲目" : "ここから \(value) 曲目")
    }
}
