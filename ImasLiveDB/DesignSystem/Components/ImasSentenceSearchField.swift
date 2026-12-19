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

    @Environment(\.colorScheme) private var scheme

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
                onSubmit: onSubmit)
            // 出し入れすると IME の未確定文字が確定されるので、常に置いて見た目だけ消す
            // (`ImasSearchField` と同じ理由)。
            Button { text = "" } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.imasScaled(14))
                    .foregroundStyle(DS.ink3)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("入力を消す")
            .opacity(text.isEmpty ? 0 : 1)
            .disabled(text.isEmpty)
            .accessibilityHidden(text.isEmpty)
        }
        .padding(.horizontal, DS.sp4)
        // `ImasSearchField` と同じく、理想幅を大きく返してナビバーの中央いっぱいに広げる。
        .frame(idealWidth: 10_000, maxWidth: .infinity, minHeight: imasSearchFieldHeight)
        .background(DS.fill, in: Capsule())
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}

/// 部分的に背景色を敷ける 1 行の入力欄。
private struct HighlightingTextField: UIViewRepresentable {
    let prompt: String
    @Binding var text: String
    var highlights: [TextSpan]
    var highlightColor: UIColor
    var textColor: UIColor
    var onSubmit: () -> Void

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
                        .accessibilityLabel("\(item.kind) \(item.name)を外す")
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
