import SwiftUI
import UIKit

// =============================================================================
// コメント (公開コメント) の部品 (docs/DESIGN_SYSTEM.md §6.22)
//
// ImasCommentRow           コメント 1 件。行頭の帯 = 投票先の色、名前・投票先の札・相対時刻、本文、右下に ♥ と数。
//                          ♥ はタップ (行のダブルタップでも付く) で手応えを返す。長押しのコピーは付けない。
// ImasCommentCollapsedRow  畳んだコメント (「通報が多いため隠しています　表示」「非表示にしたコメント　戻す」)。
// ImasCommentEntry         書く入口 (✎ + 「◯◯ に入れた理由をコメント」)。書けないときは理由だけを灰で出す。
// ImasCommentField         書く欄。字数 (22/140) と、断られた語に朱の下線を引く。
// .imasCommentSegment      List の 1 行を、コメントの紙の 1 行ぶんとして描く (紙・区切り・余白)。
// =============================================================================

// MARK: - 1 件

struct ImasCommentRow: View {
    let author: String
    /// 投票先の名前 (札)。順位を伏せるお題の開催中は nil (札を出さない)。
    var entityName: String? = nil
    /// 帯の色の手がかり。nil なら墨。
    var seed: String? = nil
    var brand: String? = nil
    let time: String
    let text: String
    /// 名前の横の札 (自分の確認中など)。
    var badge: String? = nil
    let likeCount: Int
    var liked: Bool = false
    /// ♥ を押せるか。押せないときは数だけ出す。
    var canLike: Bool = false
    var onLike: (() -> Void)? = nil
    /// Bad ボタン (♥ の左)。nil なら出さない (自分のコメント・押せないとき)。
    var onBad: (() -> Void)? = nil
    var badLabel: String = "Bad"
    var badAccessibilityLabel: String = "Bad"

    var body: some View {
        HStack(alignment: .top, spacing: DS.Space.rowGap) {
            Group {
                if seed == nil, brand == nil {
                    RoundedRectangle(cornerRadius: DS.Size.leadBar / 2, style: .continuous)
                        .fill(DS.ink)
                        .frame(width: DS.Size.leadBar)
                        .accessibilityHidden(true)
                } else {
                    ImasLeadBar(seed: seed, brand: brand)
                }
            }
            VStack(alignment: .leading, spacing: DS.Space.gapTight) {
                FlowLayout(spacing: DS.Space.gap, lineSpacing: DS.Space.gapTight) {
                    Text(author).imasText(.rowTitle).lineLimit(1)
                    if let entityName { ImasBadge(text: entityName, kind: .neutral) }
                    Text(time).imasText(.meta)
                    if let badge { ImasBadge(text: badge, kind: .attention) }
                }
                Text(text)
                    .imasText(.value, color: DS.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: DS.Space.gap) {
                    Spacer(minLength: 0)
                    if let onBad { badButton(onBad) }
                    likeButton
                }
            }
        }
        .padding(.horizontal, DS.Space.rowH)
        .padding(.vertical, DS.Space.rowVCompact)
        .contentShape(Rectangle())
        .onTapGesture(count: 2) {
            if canLike, !liked { onLike?() }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAction(named: liked ? String(localized: L10n.Design.likeRemoveA11y) : String(localized: L10n.Design.likeAddA11y)) {
            if canLike { onLike?() }
        }
    }

    /// お題の Bad と同じ親指の記号と字。押すと畳まれるので、付けた状態の見た目は持たない。
    private func badButton(_ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: DS.Space.gapTight) {
                Image(systemName: "hand.thumbsdown")
                Text(badLabel)
            }
            .imasText(.chip, color: DS.ink3)
            .frame(minWidth: DS.Size.touch, minHeight: DS.Size.chip, alignment: .trailing)
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(badAccessibilityLabel)
    }

    private var likeButton: some View {
        Button {
            onLike?()
        } label: {
            HStack(spacing: DS.Space.gapTight) {
                Image(systemName: liked ? "heart.fill" : "heart")
                    .font(ImasTextRole.rowLabel.font)
                    .foregroundStyle(liked ? DS.pick : DS.ink3)
                ImasMetric(value: "\(likeCount)", size: .small, emphasized: likeCount > 0)
            }
            .frame(minWidth: DS.Size.touch, minHeight: DS.Size.chip, alignment: .trailing)
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .disabled(!canLike)
        .sensoryFeedback(.impact(weight: .light), trigger: liked)
        .accessibilityLabel(liked ? String(localized: L10n.Design.likeRemoveCountA11y(number: likeCount)) : "♥ \(likeCount)")
    }
}

// MARK: - 畳んだ 1 件

struct ImasCommentCollapsedRow: View {
    let text: String
    let actionTitle: String
    let action: () -> Void

    var body: some View {
        HStack(spacing: DS.Space.gap) {
            Text(text).imasText(.rowSubtitle)
            Spacer(minLength: DS.Space.gap)
            Button(actionTitle, action: action)
                .buttonStyle(.borderless)
                .font(ImasTextRole.rowLabel.font.weight(.semibold))
                .foregroundStyle(DS.ink)
                .frame(minHeight: DS.Size.touch)
        }
        .padding(.horizontal, DS.Space.rowH)
    }
}

// MARK: - 書く入口

struct ImasCommentEntry: View {
    let text: String
    /// 押せる (書く・直す・サインイン)。false なら理由を灰で出すだけ。
    var isEnabled: Bool = true
    var systemImage: String = "pencil"
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: DS.Space.rowGap) {
                Image(systemName: isEnabled ? systemImage : "lock")
                    .font(ImasTextRole.rowLabel.font.weight(.semibold))
                    .foregroundStyle(isEnabled ? DS.onSys : DS.ink3)
                    .frame(width: DS.Size.chip, height: DS.Size.chip)
                    .background(isEnabled ? DS.sys : DS.fill,
                                in: RoundedRectangle(cornerRadius: DS.rControl(DS.Size.chip), style: .continuous))
                Text(text)
                    .imasText(.rowLabel, color: isEnabled ? DS.ink2 : DS.ink3)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, DS.Space.rowH)
            .padding(.vertical, DS.Space.rowVCompact)
            .frame(maxWidth: .infinity, minHeight: DS.Size.touch, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.imasRow)
        .disabled(!isEnabled)
    }
}

// MARK: - 書く欄

/// コメントを書く欄。断られた語 (`highlights`、Unicode スカラーの位置) に朱の下線を引き、右下に字数を出す。
/// SwiftUI の入力欄は字の一部に下線を引けないので UITextView で組む。
struct ImasCommentField: View {
    @Binding var text: String
    var prompt: String
    var highlights: [Range<Int>] = []
    /// 「22/140」。
    var counter: String
    var isOver: Bool = false
    /// 欄の下に出す朱の言葉。
    var message: String? = nil
    var autofocus: Bool = true
    /// 行の真下に開く欄の×と✓。nil なら字数だけ (書くシートでは送るのはツールバー)。
    var actions: Actions? = nil

    struct Actions {
        var canSend: Bool
        var isSending: Bool = false
        let onClose: () -> Void
        let onSend: () -> Void
    }

    @ScaledMetric(relativeTo: .body) private var sheetMinHeight: CGFloat = 108
    @ScaledMetric(relativeTo: .body) private var inlineMinHeight: CGFloat = 56

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.gap) {
            VStack(alignment: .trailing, spacing: DS.Space.gapTight) {
                CommentTextView(text: $text, highlights: highlights,
                                minHeight: actions == nil ? sheetMinHeight : inlineMinHeight, autofocus: autofocus)
                    .overlay(alignment: .topLeading) {
                        if text.isEmpty {
                            Text(prompt).imasText(.body, color: DS.ink3)
                                .allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                HStack(spacing: DS.Space.gap) {
                    if actions != nil {
                        counterText
                        Spacer(minLength: 0)
                    } else {
                        Spacer(minLength: 0)
                        counterText
                    }
                    if let actions {
                        ImasIconButton(systemImage: "xmark", label: String(localized: L10n.Common.actionClose), size: .small, style: .plain,
                                       action: actions.onClose)
                        ImasIconButton(systemImage: "checkmark", label: String(localized: L10n.Design.chatSendA11y), size: .small, style: .filled,
                                       isLoading: actions.isSending, action: actions.onSend)
                            .disabled(!actions.canSend || actions.isSending)
                    }
                }
            }
            .padding(DS.Space.gapLoose)
            .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.rInner, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: DS.rInner, style: .continuous).strokeBorder(DS.sep, lineWidth: 1)
            }
            if let message {
                Label {
                    Text(message)
                } icon: {
                    Image(systemName: "exclamationmark.circle")
                }
                .imasText(.note, color: DS.danger)
                .accessibilityAddTraits(.updatesFrequently)
            }
        }
    }
}

extension ImasCommentField {
    fileprivate var counterText: some View {
        Text(counter)
            .font(ImasNumeralSize.small.font)
            .foregroundStyle(isOver ? DS.danger : DS.ink3)
            .accessibilityLabel(String(localized: L10n.Design.charCountA11y(counter: counter)))
    }
}

private struct CommentTextView: UIViewRepresentable {
    @Binding var text: String
    let highlights: [Range<Int>]
    let minHeight: CGFloat
    let autofocus: Bool

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.delegate = context.coordinator
        view.backgroundColor = .clear
        view.isScrollEnabled = false
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        view.adjustsFontForContentSizeCategory = true
        view.accessibilityLabel = String(localized: L10n.Design.commentA11y)
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.text = text
        if autofocus {
            DispatchQueue.main.async { view.becomeFirstResponder() }
        }
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        context.coordinator.parent = self
        // 変換中 (下線の付いた入力) は触らない。触ると確定前の字が消える。
        guard view.markedTextRange == nil else { return }
        if view.text != text { view.text = text }
        Self.style(view, highlights: highlights)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextView, context: Context) -> CGSize? {
        let width = proposal.width ?? uiView.bounds.width
        let fitted = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        return CGSize(width: width, height: max(minHeight, fitted.height))
    }

    /// 字の見た目を付け直す。字そのものは替えないのでカーソルは動かない。
    static func style(_ view: UITextView, highlights: [Range<Int>]) {
        let font = Font.imasScaledUIFont(17)
        let storage = view.textStorage
        let whole = NSRange(location: 0, length: storage.length)
        storage.beginEditing()
        storage.setAttributes([.font: font, .foregroundColor: UIColor(DS.ink)], range: whole)
        for range in highlights {
            guard let ns = nsRange(range, in: view.text), NSMaxRange(ns) <= storage.length else { continue }
            storage.addAttributes([
                .underlineStyle: NSUnderlineStyle.thick.rawValue,
                .underlineColor: UIColor(DS.danger),
                .foregroundColor: UIColor(DS.danger),
            ], range: ns)
        }
        storage.endEditing()
        view.typingAttributes = [.font: font, .foregroundColor: UIColor(DS.ink)]
    }

    /// スカラーの位置を UTF-16 の範囲に直す。
    static func nsRange(_ range: Range<Int>, in text: String) -> NSRange? {
        let scalars = text.unicodeScalars
        guard range.lowerBound >= 0, range.upperBound <= scalars.count else { return nil }
        let lower = scalars.index(scalars.startIndex, offsetBy: range.lowerBound)
        let upper = scalars.index(scalars.startIndex, offsetBy: range.upperBound)
        return NSRange(lower..<upper, in: text)
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: CommentTextView
        init(_ parent: CommentTextView) { self.parent = parent }

        func textViewDidChange(_ view: UITextView) {
            if parent.text != view.text { parent.text = view.text }
            if view.markedTextRange == nil { CommentTextView.style(view, highlights: parent.highlights) }
            view.invalidateIntrinsicContentSize()
        }
    }
}

// MARK: - List の 1 行ぶん

extension View {
    /// List の 1 行を、コメントの紙の 1 行ぶんとして描く。2 行目からは頭に区切り (切り取り線) を引く。
    func imasCommentSegment(isFirst: Bool, isLast: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if !isFirst { ImasRowDivider(inset: DS.Space.rowH) }
            self
        }
        // 行が List の最小の高さより低くても、紙をセルいっぱいに敷く (紙の間に隙間を作らない)。
        .frame(maxHeight: .infinity, alignment: .top)
        .imasSheetSegment(isFirst: isFirst, isLast: isLast)
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: 0, leading: DS.Space.screen,
                                  bottom: isLast ? DS.Space.gapLoose : 0, trailing: DS.Space.screen))
        .listRowSeparator(.hidden)
    }
}

// MARK: - ランキングの行の真下

/// ランキングの行の真下に置くコメントの位置。行の顔の列 (順位の右) に揃える。
enum ImasInlineComment {
    @MainActor static var leading: CGFloat { DS.Space.rowH + ImasRankNumber.width + DS.Space.rowGap }
}

extension View {
    /// ランキングの行の真下に置くコメント 1 件 (List の 1 行)。顔の列に揃え、一段沈めた地に置く。
    /// 上の行と 1 つに見えるよう上の区切り線は引かない。`isLast` でなければ下の区切り線も引かない。
    func imasInlineCommentRow(isLast: Bool) -> some View {
        self
            .background(DS.sunk, in: RoundedRectangle(cornerRadius: DS.rInner, style: .continuous))
            .listRowInsets(EdgeInsets(top: 0, leading: ImasInlineComment.leading,
                                      bottom: isLast ? DS.Space.rowVCompact : DS.Space.gapTight, trailing: DS.Space.rowH))
            .listRowSeparator(.hidden, edges: .top)
            .listRowSeparator(isLast ? .automatic : .hidden, edges: .bottom)
            .listRowBackground(DS.paper)
    }
}

/// ランキングの行の真下の「ほか2件 ›」。押すとその投票先だけの一覧を開く。
struct ImasInlineCommentMore: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: DS.Space.gapTight) {
                Text(title).imasText(.rowSubtitle, color: DS.ink)
                ImasRowChevron()
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowInsets(EdgeInsets(top: 0, leading: ImasInlineComment.leading + DS.Space.rowH,
                                  bottom: DS.Space.rowVCompact, trailing: DS.Space.rowH))
        .listRowSeparator(.hidden, edges: .top)
        .listRowBackground(DS.paper)
    }
}
