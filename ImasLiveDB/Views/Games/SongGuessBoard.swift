import SwiftUI

// =============================================================================
// 曲当ての盤面と推理メモ。
//
// 盤面は会場の電光掲示板: 1 回答 = 1 行、5 項目は横並びのマスで、新しい行はマスが
// 1 枚ずつパタパタめくれて点く。10 回分が 1 画面に収まるよう詰め、名前の内訳は
// 行をタップしたときだけ開く。
//
// 推理メモは「答えの曲」の札。これまでの回答から分かったことをコア (`song_guess_notes`)
// がまとめたものを、項目ごとに 1 行で出す。
//
// マスの見せ方は色に頼らず形でも分ける:
//   一致 = 生成りで塗る / 一部一致 = 斜線 / 外れ = 暗いまま / 情報なし = 点線の枠
// =============================================================================

/// 盤面の 1 マス。
struct SongGuessBoardTile: View {
    let clue: SongGuessClue
    /// 出たときにめくれて点くまでの待ち (行の中で左から順に)。
    let delay: Double

    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 6, style: .continuous) }

    var body: some View {
        HStack(spacing: 2) {
            Text(clue.summary)
                .font(QS.text(12, weight: clue.verdict == .match || clue.verdict == .partial ? .black : .bold))
                .lineLimit(1).minimumScaleFactor(0.55)
            if let direction = clue.direction {
                Image(systemName: direction == .later ? "arrow.up" : "arrow.down")
                    .font(.system(size: 10, weight: .black))
            }
        }
        .foregroundStyle(textColor)
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity, minHeight: 40)
        .background { face }
        .rotation3DEffect(.degrees(shown ? 0 : -90), axis: (x: 1, y: 0, z: 0), anchor: .top, perspective: 0.6)
        .opacity(shown ? 1 : 0)
        .onAppear {
            guard !shown else { return }
            if reduceMotion { shown = true; return }
            withAnimation(.spring(response: 0.38, dampingFraction: 0.7).delay(delay)) { shown = true }
        }
    }

    private var textColor: Color {
        switch clue.verdict {
        case .match: QS.bg
        case .partial: QS.ink
        case .miss, .unknown: QS.faint
        }
    }

    @ViewBuilder
    private var face: some View {
        switch clue.verdict {
        case .match:
            shape.fill(QS.ink)
        case .partial:
            ZStack {
                shape.fill(QS.raised)
                SongGuessHatch(color: QS.ink).opacity(0.55).clipShape(shape)
                shape.strokeBorder(QS.ink, lineWidth: 1.5)
            }
        case .miss:
            shape.fill(QS.missFill)
        case .unknown:
            shape.strokeBorder(QS.line, style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
        }
    }
}

/// 盤面の 1 行 (番号・ジャケ・曲名 + 5 マス)。タップで名前の内訳を開く。
struct SongGuessBoardRow: View {
    let row: SongGuessRow
    /// 「03」「00」。
    let number: String
    let isOpen: Bool
    let onToggle: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button(action: onToggle) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Text(number).font(QS.mono(11)).foregroundStyle(QS.faint).frame(width: 20, alignment: .leading)
                        ImasArtwork(title: row.title, size: 24, imageURL: row.artworkUrl.flatMap { URL(string: $0) })
                        Text(row.title).font(QS.text(14, weight: .bold)).foregroundStyle(QS.ink).lineLimit(1)
                        Spacer(minLength: 4)
                        if row.isCorrect {
                            Text("正解")
                                .font(QS.text(11, weight: .black)).foregroundStyle(QS.bg)
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(QS.ink, in: RoundedRectangle(cornerRadius: 4))
                        }
                        Image(systemName: "chevron.down")
                            .font(.system(size: 11, weight: .bold)).foregroundStyle(QS.faint)
                            .rotationEffect(.degrees(isOpen ? 180 : 0))
                    }
                    HStack(spacing: 4) {
                        ForEach(Array(row.clues.enumerated()), id: \.offset) { i, clue in
                            SongGuessBoardTile(clue: clue, delay: Double(i) * 0.09)
                        }
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.imasPress)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityText)
            .accessibilityHint(isOpen ? "内訳を閉じる" : "内訳を開く")

            if isOpen {
                VStack(spacing: 0) {
                    ForEach(Array(row.clues.enumerated()), id: \.offset) { i, clue in
                        if i > 0 { Rectangle().fill(QS.paperLine).frame(height: 1) }
                        SongGuessClueRow(clue: clue)
                    }
                }
                .padding(.horizontal, 12).padding(.vertical, 4)
                .foregroundStyle(QS.paperInk)
                .environment(\.colorScheme, .light)
                .background(QS.paper, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.vertical, 8)
    }

    private var accessibilityText: String {
        let clues = row.clues.map { "\($0.kind.label) \($0.verdict.spokenLabel) \($0.summary)" }.joined(separator: "、")
        return "\(row.title)\(row.isCorrect ? " 正解" : "")。\(clues)"
    }
}

/// 盤面 (列の見出し + 行)。行は新しい順で、最後に 0 曲目。
struct SongGuessBoard: View {
    let rows: [SongGuessRow]
    let opening: SongGuessRow?
    @Binding var openId: String?

    private static let columns = ["ブランド", "歌唱", "初出年", "作曲", "作詞"]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                ForEach(Self.columns, id: \.self) { title in
                    Text(title).font(QS.text(10, weight: .bold)).foregroundStyle(QS.dim)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.bottom, 2)
            .accessibilityHidden(true)
            ForEach(Array(rows.enumerated().reversed()), id: \.element.songId) { i, row in
                line(row, number: String(format: "%02d", i + 1), divider: i < rows.count - 1)
            }
            if let opening {
                line(opening, number: "00", divider: !rows.isEmpty)
                    .opacity(0.85)
            }
        }
        .padding(.horizontal, 12).padding(.top, 12).padding(.bottom, 4)
        .background(QS.panel, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    @ViewBuilder
    private func line(_ row: SongGuessRow, number: String, divider: Bool) -> some View {
        VStack(spacing: 0) {
            if divider { Rectangle().fill(QS.rowLine).frame(height: 1) }
            SongGuessBoardRow(row: row, number: number, isOpen: openId == row.songId) {
                withAnimation(.spring(response: 0.32, dampingFraction: 0.85)) {
                    openId = openId == row.songId ? nil : row.songId
                }
            }
        }
        .transition(.move(edge: .top).combined(with: .opacity))
    }
}

/// 推理メモ (答えの曲の札)。分かったことを項目ごとに 1 行で。
struct SongGuessNotesCard: View {
    let notes: [SongGuessNote]
    /// まだ答えの候補として残っている曲の数 (数えている間は nil)。
    let remaining: Int?

    var body: some View {
        QuizTicket {
            HStack(alignment: .center, spacing: 14) {
                QuizTicketHeading(label: "MEMO", question: "答えの曲は…")
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 0) {
                    Text("残り").font(QS.mono(11)).tracking(1.2).foregroundStyle(QS.paperSub)
                    HStack(alignment: .lastTextBaseline, spacing: 3) {
                        Text(remaining.map { $0.formatted() } ?? "—")
                            .font(QS.num(30)).foregroundStyle(QS.paperInk)
                            .contentTransition(.numericText(countsDown: true))
                        Text("曲").font(QS.text(12, weight: .bold)).foregroundStyle(QS.paperSub)
                    }
                }
                .padding(.trailing, 18)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(remaining.map { "候補は残り\($0)曲" } ?? "候補を数えています")
                .animation(.spring(response: 0.5, dampingFraction: 0.8), value: remaining)
            }
            QuizTicketNotch()
            VStack(spacing: 0) {
                ForEach(Array(notes.enumerated()), id: \.offset) { i, note in
                    if i > 0 { Rectangle().fill(QS.paperLine).frame(height: 1) }
                    noteRow(note)
                }
            }
            .padding(.horizontal, 18).padding(.bottom, 8)
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: notes.map(\.value))
    }

    private func noteRow(_ note: SongGuessNote) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(note.kind.label).font(QS.text(12, weight: .bold)).foregroundStyle(QS.paperSub)
                .frame(width: 56, alignment: .leading)
            Text(note.value)
                .font(QS.text(15, weight: note.state == .confirmed ? .black : .bold))
                .foregroundStyle(note.state == .unknown ? QS.paperMuted : QS.paperInk)
                .fixedSize(horizontal: false, vertical: true)
                .contentTransition(.opacity)
            Spacer(minLength: 0)
            if note.state == .confirmed {
                SongGuessMark(verdict: .match, size: 20).alignmentGuide(.firstTextBaseline) { $0[.bottom] - 4 }
            } else if note.state == .narrowed {
                SongGuessMark(verdict: .partial, size: 20).alignmentGuide(.firstTextBaseline) { $0[.bottom] - 4 }
            }
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(note.kind.label) \(note.value)")
    }
}
