import SwiftUI

// =============================================================================
// 曲当ての判定の印と、1 項目の内訳行。盤面 (ImasStageGuessBoard) の行を開いたときに使う。
//
// 判定は色だけに頼らず、印の形と柄でも分ける (色覚に依らず読めるように):
//   一致     … 墨で塗った四角に ✓
//   一部一致 … 斜線の柄の四角に △ (重なった名前には ✓ を付けて太字)
//   外れ     … 線だけの四角に ✕
//   情報なし … 点線の四角に −
// =============================================================================

/// 判定の印 (項目の左端の四角)。
struct ImasStageGuessMark: View {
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
                ImasStageHatch().clipShape(shape)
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
struct ImasStageHatch: View {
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
        case .brand: String(localized: L10n.Design.guessBrand)
        case .singers: String(localized: L10n.Design.guessSingers)
        case .year: String(localized: L10n.Design.guessYear)
        case .composer: String(localized: L10n.Design.guessComposer)
        case .lyricist: String(localized: L10n.Design.guessLyricist)
        }
    }
}

extension SongGuessVerdict {
    var spokenLabel: String {
        switch self {
        case .match: String(localized: L10n.Design.guessMatchA11y)
        case .partial: String(localized: L10n.Design.guessPartialA11y)
        case .miss: String(localized: L10n.Design.guessMissA11y)
        case .unknown: String(localized: L10n.Design.guessUnknownA11y)
        }
    }
}

/// 1 項目の行 (印 + 項目名 + 回答した曲の値)。
struct ImasStageGuessClueRow: View {
    let clue: SongGuessClue

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ImasStageGuessMark(verdict: clue.verdict)
            VStack(alignment: .leading, spacing: 2) {
                Text(clue.kind.label).font(QS.text(11, weight: .bold)).foregroundStyle(QS.paperSub)
                Text(tokens).font(QS.text(15, weight: .bold))
                    .fixedSize(horizontal: false, vertical: true)
                if let direction = clue.direction {
                    Label(direction == .later ? String(localized: L10n.Design.guessLater) : String(localized: L10n.Design.guessEarlier),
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
        if let direction = clue.direction { text += " " + (direction == .later ? String(localized: L10n.Design.guessLater) : String(localized: L10n.Design.guessEarlier)) }
        return text
    }
}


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
struct ImasStageGuessTile: View {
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
                ImasStageHatch(color: QS.ink).opacity(0.55).clipShape(shape)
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
struct ImasStageGuessRow: View {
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
                            Text(String(localized: L10n.Design.guessCorrect))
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
                            ImasStageGuessTile(clue: clue, delay: Double(i) * 0.09)
                        }
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.imasPress)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityText)
            .accessibilityHint(isOpen ? String(localized: L10n.Design.guessCloseCluesA11y) : String(localized: L10n.Design.guessOpenCluesA11y))

            if isOpen {
                VStack(spacing: 0) {
                    ForEach(Array(row.clues.enumerated()), id: \.offset) { i, clue in
                        if i > 0 { Rectangle().fill(QS.paperLine).frame(height: 1) }
                        ImasStageGuessClueRow(clue: clue)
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
        let title = row.isCorrect ? String(localized: L10n.Design.guessCorrectTitleA11y(title: row.title)) : row.title
        return "\(title)。\(clues)"
    }
}

/// 盤面 (列の見出し + 行)。行は新しい順で、最後に 0 曲目。
struct ImasStageGuessBoard: View {
    let rows: [SongGuessRow]
    let opening: SongGuessRow?
    @Binding var openId: String?

    private static var columns: [String] {
        [SongGuessClueKind.brand, .singers, .year, .composer, .lyricist].map(\.label)
    }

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
            ImasStageGuessRow(row: row, number: number, isOpen: openId == row.songId) {
                withAnimation(.spring(response: 0.32, dampingFraction: 0.85)) {
                    openId = openId == row.songId ? nil : row.songId
                }
            }
        }
        .transition(.move(edge: .top).combined(with: .opacity))
    }
}

/// 推理メモ (答えの曲の札)。分かったことを項目ごとに 1 行で。
struct ImasStageGuessMemo: View {
    let notes: [SongGuessNote]
    /// まだ答えの候補として残っている曲の数 (数えている間は nil)。
    let remaining: Int?

    var body: some View {
        QuizTicket {
            HStack(alignment: .center, spacing: 14) {
                QuizTicketHeading(label: "MEMO", question: String(localized: L10n.Design.guessAnswerIs))
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 0) {
                    Text(String(localized: L10n.Design.guessRemaining)).font(QS.mono(11)).tracking(1.2).foregroundStyle(QS.paperSub)
                    HStack(alignment: .lastTextBaseline, spacing: 3) {
                        Text(remaining.map { $0.formatted() } ?? "—")
                            .font(QS.num(30)).foregroundStyle(QS.paperInk)
                            .contentTransition(.numericText(countsDown: true))
                        Text(String(localized: L10n.Design.unitSongs)).font(QS.text(12, weight: .bold)).foregroundStyle(QS.paperSub)
                    }
                }
                .padding(.trailing, 18)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(remaining.map { String(localized: L10n.Design.guessRemainingA11y(number: $0)) } ?? String(localized: L10n.Design.guessCountingA11y))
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
                ImasStageGuessMark(verdict: .match, size: 20).alignmentGuide(.firstTextBaseline) { $0[.bottom] - 4 }
            } else if note.state == .narrowed {
                ImasStageGuessMark(verdict: .partial, size: 20).alignmentGuide(.firstTextBaseline) { $0[.bottom] - 4 }
            }
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(note.kind.label) \(note.value)")
    }
}

// =============================================================================
// 曲名で答えるゲームの入力まわりと結果の部品 (曲当てが最初の使い手)。
//
// ImasStageTurnMeter     残り回数のペンライト + 「あと N 回」+ 持ち時間
// ImasStageSearchField   ステージの検索欄 (記号・消す・判定中のくるくる)
// ImasStageCandidateList 検索欄の候補 (ジャケ + 題 + 補足)
// ImasStageDock          画面の下に固定する欄の器 (上に細い線)
// ImasStageHoldButton    長押しで実行する枠だけのボタン (降参など押し間違えたくない操作)
// ImasStageRevealTicket  答えを明かすチケット (ジャケ・題・補足・試聴・下の行の操作)
// ImasStageStatValue     ImasStageStatTile に入れる「大きな数字 + 単位」
// ImasStageShareButton   ナビゲーションバーの丸い共有ボタン (文だけを共有)
// ImasStageCaption       ステージ上の小さな見出し
// =============================================================================

/// 残り回数 (ペンライト) と持ち時間。`total` が nil なら回数の上限なし。
struct ImasStageTurnMeter: View {
    let used: Int
    let total: Int?
    var secondsLeft: Int? = nil
    var timeLimit: Int? = nil

    private var urgent: Bool { (secondsLeft ?? .max) <= 10 }

    var body: some View {
        VStack(spacing: DS.sp3) {
            if let total {
                QuizPenlightRow(slots: (0..<total).map { i -> QuizPenlight in
                    if i < used { return .miss }
                    return i == used ? .now : .next
                })
            }
            HStack {
                Text(caption)
                Spacer()
                if let secondsLeft, timeLimit != nil {
                    HStack(spacing: DS.sp2) {
                        Image(systemName: "timer")
                        Text("\(secondsLeft)").font(QS.num(15)).contentTransition(.numericText())
                        Text(String(localized: L10n.Design.unitSeconds))
                    }
                    .foregroundStyle(urgent ? QS.stamp : QS.dim)
                }
            }
            .font(QS.text(12, weight: .bold)).foregroundStyle(QS.dim)
            if let secondsLeft, let timeLimit {
                ImasStageProgressBar(fraction: Double(secondsLeft) / Double(timeLimit), isUrgent: urgent)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var caption: String {
        if let total { return String(localized: L10n.Design.guessTurnsLeft(count: max(0, total - used))) }
        return used == 0 ? String(localized: L10n.Design.guessNoLimit) : String(localized: L10n.Design.guessAnswered(count: used))
    }
}

/// ステージの検索欄。
struct ImasStageSearchField: View {
    @Binding var text: String
    let prompt: String
    var isFocused: FocusState<Bool>.Binding
    var isBusy = false
    let onSubmit: () -> Void

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 14, style: .continuous) }

    var body: some View {
        HStack(spacing: DS.sp3) {
            Image(systemName: "magnifyingglass").font(.system(size: 16, weight: .bold)).foregroundStyle(QS.dim)
            TextField("", text: $text, prompt: Text(prompt).foregroundColor(QS.faint))
                .font(QS.text(17, weight: .bold))
                .foregroundStyle(QS.ink)
                .focused(isFocused)
                .submitLabel(.done)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .onSubmit(onSubmit)
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(QS.faint)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(String(localized: L10n.Design.clearInputA11y))
            }
            if isBusy { ProgressView().tint(QS.dim) }
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 52)
        .background(QS.raised, in: shape)
        .overlay(shape.strokeBorder(isFocused.wrappedValue ? QS.ink : QS.line, lineWidth: isFocused.wrappedValue ? 2 : 1))
    }
}

/// 検索欄の候補 1 件。
struct ImasStageCandidate: Identifiable {
    let id: String
    let title: String
    let detail: String
    let artworkURL: URL?
}

/// 検索欄の候補 (上から最大 `limit` 件)。
struct ImasStageCandidateList: View {
    let items: [ImasStageCandidate]
    var limit = 5
    let onPick: (ImasStageCandidate) -> Void

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(items.prefix(limit).enumerated()), id: \.element.id) { i, item in
                Button { onPick(item) } label: {
                    HStack(spacing: 12) {
                        ImasArtwork(title: item.title, size: 40, imageURL: item.artworkURL)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(item.title).font(QS.text(15, weight: .bold)).foregroundStyle(QS.ink).lineLimit(1)
                            Text(item.detail).font(QS.text(11)).foregroundStyle(QS.dim).lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 12)
                    .frame(minHeight: 54)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.imasPress)
                .overlay(alignment: .top) {
                    if i > 0 { Rectangle().fill(QS.rowLine).frame(height: 1) }
                }
            }
        }
        .background(QS.panel, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .transition(.opacity)
    }
}

/// 画面の下に固定する欄の器 (`safeAreaInset(edge: .bottom)` に入れる)。
struct ImasStageDock<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 8) { content }
            .padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 8)
            .background(QS.bg)
            .overlay(alignment: .top) { Rectangle().fill(QS.rowLine).frame(height: 1) }
    }
}

/// 長押しで実行する枠だけのボタン (押し間違えたくない操作)。
struct ImasStageHoldButton: View {
    let title: String
    let systemImage: String
    /// 読み上げで使う、操作そのものの名前 (「降参する」)。
    let accessibilityTitle: String
    let onHold: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: systemImage)
            Text(title)
        }
        .font(QS.text(14, weight: .bold))
        .foregroundStyle(QS.dim)
        .frame(maxWidth: .infinity, minHeight: 50)
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(QS.line, lineWidth: 1))
        .contentShape(Rectangle())
        .onLongPressGesture(minimumDuration: 0.7) {
            UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
            onHold()
        }
        .padding(.top, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityTitle)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { onHold() }
    }
}

/// 答えを明かすチケット。
struct ImasStageRevealTicket: View {
    /// 上の印字 (「3 曲目で正解」「正解は…」)。
    let caption: String
    /// 印字を朱にする (当たったとき)。
    let captionHighlighted: Bool
    let title: String
    let detail: String
    let artworkURL: URL?
    var previewURL: URL? = nil
    var isPreviewing = false
    var onPreview: (() -> Void)? = nil
    var appeared = true
    /// 切り取り線の下の行 (「曲の詳細を見る」)。nil なら出さない。
    var actionTitle: String? = nil
    var onAction: (() -> Void)? = nil

    var body: some View {
        QuizTicket {
            VStack(alignment: .leading, spacing: 12) {
                Text(caption)
                    .font(QS.mono(12)).tracking(1.2).foregroundStyle(captionHighlighted ? QS.stamp : QS.paperSub)
                HStack(spacing: 14) {
                    ImasArtwork(title: title, size: 84, imageURL: artworkURL,
                                previewURL: previewURL, isPreviewing: isPreviewing, onPreview: onPreview)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(title).font(QS.text(22, weight: .black))
                            .lineLimit(3).minimumScaleFactor(0.7)
                            .fixedSize(horizontal: false, vertical: true)
                        if !detail.isEmpty {
                            Text(detail).font(QS.text(12, weight: .bold)).foregroundStyle(QS.paperSub).lineLimit(2)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .scaleEffect(appeared ? 1 : 0.94)
                .opacity(appeared ? 1 : 0)
            }
            .padding(.horizontal, 18).padding(.top, 16).padding(.bottom, 14)
            if let actionTitle, let onAction {
                QuizTicketNotch()
                Button(action: onAction) {
                    HStack {
                        Text(actionTitle).font(QS.text(15, weight: .bold))
                        Spacer()
                        Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold))
                    }
                    .foregroundStyle(QS.paperInk)
                    .padding(.horizontal, 18)
                    .frame(minHeight: 48)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.imasPress)
            }
        }
    }
}

/// `ImasStageStatTile` に入れる「大きな数字 + 単位」。
struct ImasStageStatValue: View {
    let number: String
    let unit: String

    var body: some View {
        HStack(alignment: .lastTextBaseline, spacing: 4) {
            Text(number).font(QS.num(36))
            Text(unit).font(QS.text(12, weight: .bold)).foregroundStyle(QS.dim)
        }
    }
}

/// ナビゲーションバーの丸い共有ボタン (文だけを共有)。見た目は `QuizStageRoundButton` と同じ。
struct ImasStageShareButton: View {
    let text: String

    var body: some View {
        ShareLink(item: text) {
            Image(systemName: "square.and.arrow.up")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(QS.ink)
                .frame(width: 40, height: 40)
                .background(QS.raised, in: Circle())
        }
        .accessibilityLabel(String(localized: L10n.Design.guessShareA11y))
    }
}

/// ステージ上の小さな見出し。
struct ImasStageCaption: View {
    let text: String

    var body: some View {
        Text(text).font(QS.text(12, weight: .bold)).foregroundStyle(QS.dim)
    }
}
