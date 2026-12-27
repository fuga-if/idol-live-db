import SwiftUI
import UIKit

/// 文のまま打てる検索欄 (楽曲一覧)。文のまま打て、拾った語 (名前・決まった言葉) に欄の中で色を敷く。
///
/// 見た目は `ImasSearchField` (ナビバーに入れるカプセル) と同じ。中身だけ UIKit の
/// `UITextField` にしているのは、SwiftUI の `TextField` が入力中の文字に部分的な背景色を
/// 敷けないから (iOS 17 対応)。
///
/// 色の範囲はコアの `songSearchView` が返す (`highlights`。UTF-16 の位置)。
/// **日本語の変換中 (未確定の文字がある間) は色を塗り直さない** — `attributedText` を
/// 差し替えると未確定の文字が確定されてしまう。確定してから塗る。
struct ImasSentenceSearchField: View {
    let prompt: String
    @Binding var text: String
    /// 色を敷く範囲と、それを計算した時点の文字列 (打ち進めて文字列が変わっていたら敷かない)。
    var highlights: [TextSpan]
    var highlightsText: String
    var onSubmit: () -> Void = {}
    /// 押して打ち始めたとき (楽曲一覧はここで検索モードに切り替える)。欄の枠 (window の座標) を渡す。
    var onBeginEditing: ((CGRect) -> Void)? = nil

    @Environment(\.colorScheme) private var scheme
    @State private var frameReader = WindowFrameReader()

    var body: some View {
        HStack(spacing: DS.sp2) {
            Image(systemName: "magnifyingglass")
                .font(.imasScaled(13, weight: .semibold))
                .foregroundStyle(DS.ink3)
            HighlightingTextField(
                prompt: prompt,
                text: $text,
                highlights: highlightsText == text ? highlights : [],
                highlightColor: UIColor(ImasTheme.derive(seed: nil, scheme: scheme).accent.opacity(0.42)),
                textColor: UIColor(DS.ink),
                onSubmit: onSubmit,
                onBeginEditing: onBeginEditing.map { begin in { begin(frameReader.frame) } })
            // 出し入れすると IME の未確定文字が確定されるので、常に置いて見た目だけ消す
            // (`ImasSearchField` と同じ理由)。
            Button { text = "" } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.imasScaled(14))
                    .foregroundStyle(DS.ink3)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(localized: L10n.Design.clearInputA11y))
            .opacity(text.isEmpty ? 0 : 1)
            .disabled(text.isEmpty)
            .accessibilityHidden(text.isEmpty)
        }
        .padding(.horizontal, DS.sp4)
        // `ImasSearchField` と同じく、理想幅を大きく返してナビバーの中央いっぱいに広げる。
        .frame(idealWidth: 10_000, maxWidth: .infinity, minHeight: imasSearchFieldHeight)
        .background(DS.fill, in: Capsule())
        .background(WindowFrameProbe(reader: frameReader))
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}

/// 欄の枠を、押した時にだけ window の座標で読む (枠が変わるたびに画面を組み直さない)。
@MainActor
private final class WindowFrameReader {
    weak var view: UIView?
    var frame: CGRect { view.map { $0.convert($0.bounds, to: nil) } ?? .zero }
}

private struct WindowFrameProbe: UIViewRepresentable {
    let reader: WindowFrameReader

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        reader.view = view
        return view
    }

    func updateUIView(_ view: UIView, context: Context) { reader.view = view }
}

/// 部分的に背景色を敷ける 1 行の入力欄。
private struct HighlightingTextField: UIViewRepresentable {
    let prompt: String
    @Binding var text: String
    var highlights: [TextSpan]
    var highlightColor: UIColor
    var textColor: UIColor
    var onSubmit: () -> Void
    var onBeginEditing: (() -> Void)?

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UITextField {
        let field = UITextField()
        field.placeholder = prompt
        field.font = Self.font
        field.adjustsFontForContentSizeCategory = true
        field.textColor = textColor
        field.returnKeyType = .search
        field.autocorrectionType = .no
        field.spellCheckingType = .no
        field.clearButtonMode = .never
        field.delegate = context.coordinator
        field.addTarget(context.coordinator, action: #selector(Coordinator.editingChanged(_:)), for: .editingChanged)
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.accessibilityLabel = prompt
        return field
    }

    func updateUIView(_ field: UITextField, context: Context) {
        context.coordinator.parent = self
        // プレースホルダは入れ替わる (例の文)。
        if field.placeholder != prompt {
            field.placeholder = prompt
            field.accessibilityLabel = prompt
        }
        // 変換中は触らない (未確定の文字が確定されてしまう)。
        guard field.markedTextRange == nil else { return }
        if field.text != text {
            field.text = text
        }
        paint(field)
    }

    /// 色を塗り直す。中身が同じなら何もしない (カーソルが跳ねないように)。
    func paint(_ field: UITextField) {
        let current = field.text ?? ""
        let base: [NSAttributedString.Key: Any] = [.font: Self.font, .foregroundColor: textColor]
        let painted = NSMutableAttributedString(string: current, attributes: base)
        let length = (current as NSString).length
        for span in highlights {
            let range = NSRange(location: Int(span.start), length: Int(span.end) - Int(span.start))
            guard range.length > 0, range.location + range.length <= length else { continue }
            painted.addAttribute(.backgroundColor, value: highlightColor, range: range)
        }
        if let existing = field.attributedText, existing.isEqual(to: painted) { return }
        let selection = field.selectedTextRange
        field.attributedText = painted
        field.selectedTextRange = selection
        field.typingAttributes = base
    }

    private static var font: UIFont {
        UIFontMetrics(forTextStyle: .subheadline).scaledFont(for: .systemFont(ofSize: 15))
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: HighlightingTextField

        init(_ parent: HighlightingTextField) { self.parent = parent }

        @objc func editingChanged(_ field: UITextField) {
            // 変換中も文字列は上に渡す (一覧は確定前の文字でも引ける)。色は確定後に塗る。
            let value = field.text ?? ""
            if parent.text != value { parent.text = value }
        }

        func textFieldShouldReturn(_ field: UITextField) -> Bool {
            parent.onSubmit()
            field.resignFirstResponder()
            return true
        }

        func textFieldShouldBeginEditing(_ field: UITextField) -> Bool {
            // 検索モードに切り替える画面では、この欄では打たせない (大きな欄に移る)。
            guard let begin = parent.onBeginEditing else { return true }
            begin()
            return false
        }
    }
}

/// 検索欄の下に 1 段で並べる札 (種類の小さな字 + 名前 + ×)。横に流す。
struct ImasSearchChipBar: View {
    struct Item: Identifiable {
        let id: String
        let kind: String
        let name: String
        var detail: String?
        let remove: () -> Void
    }

    let items: [Item]

    var body: some View {
        if !items.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: DS.sp2) {
                    ForEach(items) { item in
                        Button(action: item.remove) {
                            HStack(spacing: 6) {
                                if !item.kind.isEmpty {
                                    Text(item.kind)
                                        .font(.imasScaled(11, weight: .semibold))
                                        .foregroundStyle(DS.ink2)
                                }
                                Text(item.name)
                                    .font(.imasScaled(14, weight: .semibold))
                                    .foregroundStyle(DS.ink)
                                    .lineLimit(1)
                                if let detail = item.detail {
                                    Text(detail)
                                        .font(.imasScaled(11))
                                        .foregroundStyle(DS.ink2)
                                }
                                Image(systemName: "xmark")
                                    .font(.imasScaled(10, weight: .bold))
                                    .foregroundStyle(DS.ink2)
                            }
                            .padding(.horizontal, 10)
                            .frame(minHeight: 32)
                            .background(DS.fill, in: RoundedRectangle(cornerRadius: 8))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(String(localized: L10n.Design.conditionRemoveA11y(kind: item.kind, name: item.name)))
                    }
                }
                .padding(.horizontal, DS.Space.screen)
            }
            .padding(.vertical, DS.Space.gapTight)
        }
    }
}


/// ピッカーの行 (名前と、その下に小さな字。押すと進む行は › 付き)。CD・ライブの選び方で使う。
struct ImasPickerRow: View {
    let title: String
    let subtitle: String
    var showsChevron = false

    var body: some View {
        HStack(spacing: DS.Space.rowGap) {
            VStack(alignment: .leading, spacing: DS.Space.gapTight) {
                Text(title).imasText(.rowTitle).lineLimit(2)
                if !subtitle.isEmpty {
                    Text(subtitle).imasText(.meta, color: DS.ink2)
                }
            }
            Spacer(minLength: DS.Space.gap)
            if showsChevron { ImasRowChevron() }
        }
        .padding(.vertical, DS.Space.rowVCompact)
        .frame(minHeight: DS.Size.touch)
        .contentShape(Rectangle())
    }
}

/// 日付 (`12.19`) を頭に置いたピッカーの行。選ばれていれば ✓。
struct ImasDatedPickerRow: View {
    let date: String
    let title: String
    let subtitle: String
    var isSelected = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: DS.Space.rowGap) {
            Text(date)
                .font(.imasScaled(13, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(DS.ink)
                .frame(width: 44, alignment: .leading)
            ImasPickerRow(title: title, subtitle: subtitle)
            if isSelected {
                Image(systemName: "checkmark").foregroundStyle(.tint)
            }
        }
    }
}


// =============================================================================
// 検索モード (楽曲一覧の検索欄を押したあと)
//
// 構成  押した欄がその場から広がった欄 (薄い面だけ・文字 19pt・2 行まで折り返す・拾った語に色) と
//       右に「キャンセル」。欄が空なら「最近」と「こんな探し方も」の行、打ち始めたら候補の行。
// =============================================================================

/// 検索モードの欄。文字が大きく、2 行まで折り返す。拾った語に色を敷く (範囲はコア)。
/// 改行は打てず、Return で確定する。
///
/// `progress` が 0 のとき一覧の検索欄 (`source`) とぴったり重なり、1 で自分の枠いっぱいに広がる。
/// 動くのは面の形と中身の拡大率だけで、欄の大きさは最初から決まっている (動きの間に文字を組み直さない)。
struct ImasLargeSentenceField: View {
    let prompt: String
    @Binding var text: String
    var highlights: [TextSpan]
    var highlightsText: String
    /// 押した欄の枠。この欄の左上を原点にした座標。
    var source: CGRect
    var progress: CGFloat
    /// 打てる状態か。真になるのと同時にキーボードを出し、偽で下げる。
    var isFocused: Bool
    var onSubmit: () -> Void

    @Environment(\.colorScheme) private var scheme

    /// 一覧の検索欄の文字 (15pt) と、この欄の文字 (19pt) の比。
    private static let sourceScale: CGFloat = 15 / 19

    var body: some View {
        let shape = ImasExpandingFieldShape(source: source, progress: progress)
        HStack(alignment: .top, spacing: DS.Space.gap) {
            HStack(alignment: .top, spacing: DS.Space.gap) {
                Image(systemName: "magnifyingglass")
                    .font(.imasScaled(17, weight: .semibold))
                    .foregroundStyle(DS.ink3)
                    .padding(.top, 2)
                HighlightingTextView(
                    prompt: prompt,
                    text: $text,
                    highlights: highlightsText == text ? highlights : [],
                    highlightColor: UIColor(ImasTheme.derive(seed: nil, scheme: scheme).accent.opacity(0.42)),
                    textColor: UIColor(DS.ink),
                    placeholderColor: UIColor(DS.ink3),
                    isFocused: isFocused,
                    onSubmit: onSubmit)
            }
            .scaleEffect(Self.sourceScale + (1 - Self.sourceScale) * progress, anchor: .topLeading)
            .offset(x: (source.minX + DS.sp4 - DS.Space.card) * (1 - progress),
                    y: source.minY * (1 - progress))
            Button { text = "" } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.imasScaled(18))
                    .foregroundStyle(DS.ink3)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(localized: L10n.Design.clearInputA11y))
            .opacity(text.isEmpty ? 0 : progress)
            .disabled(text.isEmpty)
            .accessibilityHidden(text.isEmpty)
        }
        .padding(.leading, DS.Space.card)
        .padding(.trailing, DS.Space.gapLoose)
        .padding(.vertical, DS.Space.gapLoose)
        .clipShape(shape)
        // 下に残っている一覧の検索欄が透けて二重に見えないよう、紙の色を敷いてから面を塗る。
        .background { shape.fill(DS.bg).overlay { shape.fill(DS.fill) } }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}

/// 一覧の検索欄の枠 (`source`) から、自分の枠まで広がる角丸。
struct ImasExpandingFieldShape: Shape {
    var source: CGRect
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        func mix(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + (b - a) * progress }
        let frame = CGRect(x: mix(source.minX, rect.minX), y: mix(source.minY, rect.minY),
                           width: max(0, mix(source.width, rect.width)), height: max(0, mix(source.height, rect.height)))
        let radius = min(mix(source.height / 2, 16), min(frame.width, frame.height) / 2)
        return Path(roundedRect: frame, cornerRadius: max(0, radius), style: .continuous)
    }
}

/// 部分的に背景色を敷ける、折り返す入力欄 (2 行まで見せ、それ以上は中で送る)。
private struct HighlightingTextView: UIViewRepresentable {
    let prompt: String
    @Binding var text: String
    var highlights: [TextSpan]
    var highlightColor: UIColor
    var textColor: UIColor
    var placeholderColor: UIColor
    var isFocused: Bool
    var onSubmit: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> FocusingTextView {
        let view = FocusingTextView()
        view.font = Self.font
        view.adjustsFontForContentSizeCategory = true
        view.textColor = textColor
        view.backgroundColor = .clear
        view.returnKeyType = .search
        view.autocorrectionType = .no
        view.spellCheckingType = .no
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        view.isScrollEnabled = true
        view.delegate = context.coordinator
        view.accessibilityLabel = prompt
        let placeholder = UILabel()
        placeholder.font = Self.font
        placeholder.adjustsFontForContentSizeCategory = true
        placeholder.textColor = placeholderColor
        placeholder.numberOfLines = 2
        placeholder.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(placeholder)
        NSLayoutConstraint.activate([
            placeholder.topAnchor.constraint(equalTo: view.topAnchor),
            placeholder.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            placeholder.widthAnchor.constraint(equalTo: view.widthAnchor),
        ])
        context.coordinator.placeholder = placeholder
        return view
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: FocusingTextView, context: Context) -> CGSize? {
        // 2 行ぶんの高さ。それより長い文は中で送る。
        let width = proposal.width ?? 300
        let lines = min(2, max(1, Int(ceil(uiView.sizeThatFits(CGSize(width: width, height: .infinity)).height / Self.font.lineHeight))))
        return CGSize(width: width, height: CGFloat(max(lines, 2)) * Self.font.lineHeight)
    }

    func updateUIView(_ view: FocusingTextView, context: Context) {
        context.coordinator.parent = self
        view.wantsFocus = isFocused
        context.coordinator.placeholder?.text = prompt
        context.coordinator.placeholder?.isHidden = !text.isEmpty
        guard view.markedTextRange == nil else { return }
        if view.text != text { view.text = text }
        paint(view)
    }

    func paint(_ view: UITextView) {
        let current = view.text ?? ""
        let base: [NSAttributedString.Key: Any] = [.font: Self.font, .foregroundColor: textColor]
        let painted = NSMutableAttributedString(string: current, attributes: base)
        let length = (current as NSString).length
        for span in highlights {
            let range = NSRange(location: Int(span.start), length: Int(span.end) - Int(span.start))
            guard range.length > 0, range.location + range.length <= length else { continue }
            painted.addAttribute(.backgroundColor, value: highlightColor, range: range)
        }
        if view.attributedText.isEqual(to: painted) { return }
        let selection = view.selectedRange
        view.attributedText = painted
        view.selectedRange = selection
        view.typingAttributes = base
    }

    private static var font: UIFont {
        UIFontMetrics(forTextStyle: .title3).scaledFont(for: .systemFont(ofSize: 19))
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: HighlightingTextView
        weak var placeholder: UILabel?

        init(_ parent: HighlightingTextView) { self.parent = parent }

        func textViewDidChange(_ view: UITextView) {
            // 閉じるときにキーボードが確定した変換中の文字は、決めた文・元の文に混ぜない。
            guard parent.isFocused else { return }
            let value = view.text ?? ""
            placeholder?.isHidden = !value.isEmpty
            if parent.text != value { parent.text = value }
        }

        func textView(_ view: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String) -> Bool {
            // Return は改行ではなく確定。貼り付けた改行は空白にする。
            if text == "\n" {
                parent.onSubmit()
                return false
            }
            if text.contains("\n") {
                let flat = text.replacingOccurrences(of: "\n", with: " ")
                if let r = Range(range, in: view.text ?? "") {
                    view.text = (view.text ?? "").replacingCharacters(in: r, with: flat)
                    textViewDidChange(view)
                }
                return false
            }
            return true
        }
    }
}

/// 画面に載った時点でキーボードを出す入力欄。次のコマまで待つと、欄の動きとキーボードがずれる。
private final class FocusingTextView: UITextView {
    var wantsFocus = false {
        didSet { if wantsFocus != oldValue { applyFocus() } }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        applyFocus()
    }

    private func applyFocus() {
        guard window != nil else { return }
        if wantsFocus {
            if !isFirstResponder { becomeFirstResponder() }
        } else if isFirstResponder {
            resignFirstResponder()
        }
    }
}

/// 打っている途中の候補の行 (左に種類の小さな枠、名前 (打った語に当たった所に色)、下に小さな字)。
struct ImasSuggestionRow: View {
    let kind: String
    let name: String
    /// `name` の中の当たった所 (UTF-16)。
    var highlight: TextSpan?
    var detail: String = ""

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: DS.Space.gapLoose) {
            Text(kind)
                .imasText(.badge, color: DS.ink2)
                .padding(.horizontal, 6)
                .frame(minHeight: 20)
                .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(DS.line))
            VStack(alignment: .leading, spacing: 2) {
                Text(highlighted).imasText(.rowTitle).lineLimit(1)
                if !detail.isEmpty { Text(detail).imasText(.meta, color: DS.ink2) }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, DS.Space.rowVCompact)
        .frame(minHeight: 56)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var highlighted: AttributedString {
        var out = AttributedString(name)
        guard let h = highlight else { return out }
        let utf16 = Array(name.utf16)
        guard Int(h.end) <= utf16.count, h.start < h.end else { return out }
        let a = String(decoding: utf16[..<Int(h.start)], as: UTF16.self)
        let b = String(decoding: utf16[..<Int(h.end)], as: UTF16.self)
        let lower = out.index(out.startIndex, offsetByCharacters: a.count)
        let upper = out.index(out.startIndex, offsetByCharacters: b.count)
        out[lower..<upper].backgroundColor = ImasTheme.derive(seed: nil, scheme: scheme).accent.opacity(0.42)
        return out
    }
}

/// 1 行の押せる行 (検索の履歴・例の文)。
struct ImasPlainTextRow: View {
    let text: String

    var body: some View {
        HStack {
            Text(text).imasText(.rowLabel).lineLimit(1)
            Spacer(minLength: 0)
        }
        .frame(minHeight: 48)
        .contentShape(Rectangle())
    }
}

/// 入れ替わる例のうち、いまどれかを示す小さな点。
struct ImasPageDots: View {
    let count: Int
    let index: Int

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<count, id: \.self) { i in
                Circle()
                    .fill(i == index ? DS.ink : DS.line)
                    .frame(width: 5, height: 5)
            }
        }
        .accessibilityHidden(true)
    }
}
