import SwiftUI

// =============================================================================
// 曲当ての判定の印と、1 項目の内訳行。盤面 (SongGuessBoard) の行を開いたときに使う。
//
// 判定は色だけに頼らず、印の形と柄でも分ける (色覚に依らず読めるように):
//   一致     … 墨で塗った四角に ✓
//   一部一致 … 斜線の柄の四角に △ (重なった名前には ✓ を付けて太字)
//   外れ     … 線だけの四角に ✕
//   情報なし … 点線の四角に −
// =============================================================================

/// 判定の印 (項目の左端の四角)。
struct SongGuessMark: View {
    let verdict: SongGuessVerdict
    var size: CGFloat = 30

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 6, style: .continuous) }

    var body: some View {
        ZStack {
            switch verdict {
            case .match:
                shape.fill(QS.paperInk)
                glyph("checkmark", color: QS.paper)
            case .partial:
                SongGuessHatch().clipShape(shape)
                shape.strokeBorder(QS.paperInk, lineWidth: 1.5)
                glyph("triangle", color: QS.paperInk)
                    .padding(3)
                    .background(QS.paper, in: Circle())
            case .miss:
                shape.strokeBorder(QS.paperDash, lineWidth: 1.5)
                glyph("xmark", color: QS.paperMuted)
            case .unknown:
                shape.strokeBorder(QS.paperDash, style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                glyph("minus", color: QS.paperMuted)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private func glyph(_ name: String, color: Color) -> some View {
        Image(systemName: name).font(.system(size: size * 0.42, weight: .black)).foregroundStyle(color)
    }
}

/// 一部一致の斜線の柄。
struct SongGuessHatch: View {
    var color: Color = QS.paperInk

    var body: some View {
        Canvas { ctx, size in
            var path = Path()
            let step: CGFloat = 5
            var x: CGFloat = -size.height
            while x < size.width {
                path.move(to: CGPoint(x: x, y: size.height))
                path.addLine(to: CGPoint(x: x + size.height, y: 0))
                x += step
            }
            ctx.stroke(path, with: .color(color.opacity(0.45)), lineWidth: 1.5)
        }
    }
}

extension SongGuessClueKind {
    var label: String {
        switch self {
        case .brand: "ブランド"
        case .singers: "歌唱"
        case .year: "初出年"
        case .composer: "作曲"
        case .lyricist: "作詞"
        }
    }
}

extension SongGuessVerdict {
    var spokenLabel: String {
        switch self {
        case .match: "一致"
        case .partial: "一部一致"
        case .miss: "不一致"
        case .unknown: "情報なし"
        }
    }
}

/// 1 項目の行 (印 + 項目名 + 回答した曲の値)。
struct SongGuessClueRow: View {
    let clue: SongGuessClue

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            SongGuessMark(verdict: clue.verdict)
            VStack(alignment: .leading, spacing: 2) {
                Text(clue.kind.label).font(QS.text(11, weight: .bold)).foregroundStyle(QS.paperSub)
                Text(tokens).font(QS.text(15, weight: .bold))
                    .fixedSize(horizontal: false, vertical: true)
                if let direction = clue.direction {
                    Label(direction == .later ? "正解はもっと後" : "正解はもっと前",
                          systemImage: direction == .later ? "arrow.up" : "arrow.down")
                        .labelStyle(QuizTightLabelStyle())
                        .font(QS.text(12, weight: .black))
                        .foregroundStyle(QS.stamp)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 7)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    /// 値を読点で並べる。正解と重なった名前は ✓ を付けて墨の太字、それ以外は灰。
    private var tokens: AttributedString {
        var out = AttributedString()
        for (i, token) in clue.tokens.enumerated() {
            if i > 0 {
                var sep = AttributedString("、")
                sep.foregroundColor = QS.paperMuted
                out += sep
            }
            let shared = token.isShared && clue.verdict == .partial
            var part = AttributedString((shared ? "✓" : "") + token.label)
            part.foregroundColor = clue.verdict == .match || shared ? QS.paperInk : QS.paperSub
            if shared { part.font = QS.text(15, weight: .black) }
            out += part
        }
        return out
    }

    private var accessibilityText: String {
        var text = "\(clue.kind.label) \(clue.verdict.spokenLabel) \(clue.tokens.map(\.label).joined(separator: "、"))"
        if let direction = clue.direction { text += direction == .later ? " 正解はもっと後" : " 正解はもっと前" }
        return text
    }
}
