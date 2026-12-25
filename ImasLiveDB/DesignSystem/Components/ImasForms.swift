import SwiftUI

// =============================================================================
// 申込書 (編集シートの欄) (docs/DESIGN_SYSTEM.md §2.4・§7)
//
// ImasFormPage       編集シートの本体。地・左右の余白・欄のまとまりの間隔。キーボードは引いて閉じる。
// ImasFormCard       欄をまとめる 1 枚の紙。欄の間は切り取り線。
// ImasFormField      欄 1 つ。上に印字の見出し (「DATE · 日程」)、下に値。誤りは朱で。
// ImasFormTextField  1 行の入力の欄。
// ImasFormTextArea   複数行の入力の欄 (メモ・感想)。
// ImasFormToggle     オン・オフの欄。
// ImasFormLink       押して別のシート・選択へ行く欄 (会場・日程)。値と矢印。
// ImasFormAmount     金額の欄。「¥」と細長い数字。
// ImasChoiceCards    大きな札から 1 つ選ぶ (参加のしかた: 現地・配信・LV)。選んだ札に穴が開く。
//                    種類: `.grid` (横に並ぶ等幅の札、既定) / `.row` (縦に積む全幅の行、モード選択) /
//                    `.numeral` (大きな数字 + 単位、問題数・時間の選択)。
//
// OS の Form (灰の表) は設定画面だけ。ものを編集するシートはこの申込書で組む。
// =============================================================================

// MARK: - 本体

/// 編集シートの本体。地・左右の余白・欄のまとまりの間隔を持つ。中身は縦に並べる。
struct ImasFormPage<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.Space.gapLoose) {
                content
            }
            .padding(.horizontal, DS.Space.screen)
            .padding(.top, DS.Space.gap)
            .padding(.bottom, DS.Space.section)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(DS.bg)
        .environment(\.imasBackdrop, .grouped)
        .readableContentMargins()
    }
}

// MARK: - 欄のまとまり

/// 欄をまとめる 1 枚の紙。欄 (`ImasFormField` の仲間) を縦に並べる。欄の間は切り取り線。
struct ImasFormCard<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            // 欄はそれぞれ上に切り取り線を引く。1 つ目の欄の線 (紙の上端) だけを隠す。
            .mask { Rectangle().padding(.top, 2) }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(DS.surface, in: RoundedRectangle(cornerRadius: DS.rCard, style: .continuous))
            .imasSurfaceEdge(cornerRadius: DS.rCard)
    }
}

// MARK: - 欄

/// 欄 1 つ。上に印字の見出し、下に値。値は自由に組める (入力・文字・選択)。
struct ImasFormField<Content: View>: View {
    let label: String
    /// 見出しの前の英字 (「DATE」)。日本語の見出しの前に「DATE · 日程」と並ぶ。
    var imprint: String? = nil
    var systemImage: String? = nil
    /// 欄の下の誤り (「URL の形になっていません」)。
    var error: String? = nil
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                if let systemImage {
                    Image(systemName: systemImage).font(.imasScaled(11, weight: .semibold))
                }
                Text([imprint, label].compactMap { $0 }.joined(separator: " · "))
                    .imasText(.imprint)
            }
            .foregroundStyle(DS.ink2)
            .accessibilityHidden(true)
            content
                .font(.imasHeading(17, weight: .bold))
                .foregroundStyle(DS.ink)
                .accessibilityElement(children: .contain)
                .accessibilityLabel(label)
            if let error {
                Text(error)
                    .font(.imasFootnote.weight(.semibold))
                    .foregroundStyle(DS.danger)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .overlay(alignment: .top) {
            ImasPerforation(color: DS.perforation).padding(.leading, 16)
        }
    }
}

/// 1 行の入力の欄。
struct ImasFormTextField: View {
    let label: String
    var imprint: String? = nil
    var systemImage: String? = nil
    @Binding var text: String
    var prompt: String? = nil
    var error: String? = nil
    var keyboard: UIKeyboardType = .default
    /// 題の欄 (ライブ名など) は大きく組む。
    var isTitle: Bool = false

    var body: some View {
        ImasFormField(label: label, imprint: imprint, systemImage: systemImage, error: error) {
            TextField(prompt ?? label, text: $text, axis: isTitle ? .vertical : .horizontal)
                .font(isTitle ? .imasHeading(22, weight: .heavy) : .imasHeading(17, weight: .bold))
                .keyboardType(keyboard)
        }
    }
}

/// 複数行の入力の欄 (メモ・感想・説明)。
struct ImasFormTextArea: View {
    let label: String
    var imprint: String? = "MEMO"
    var systemImage: String? = "note.text"
    @Binding var text: String
    var prompt: String
    var limit: Int? = nil
    /// 開いたら自動でキーボードを出す (返信シートなど、すぐ打ち始めてほしい欄)。
    var autofocus: Bool = false

    @ScaledMetric(relativeTo: .body) private var minHeight: CGFloat = 88
    @FocusState private var focused: Bool

    var body: some View {
        ImasFormField(label: label, imprint: imprint, systemImage: systemImage) {
            VStack(alignment: .trailing, spacing: DS.Space.gapTight) {
                TextField(prompt, text: $text, axis: .vertical)
                    .font(.imasBody)
                    .lineLimit(3...)
                    .frame(minHeight: minHeight, alignment: .topLeading)
                    .focused($focused)
                if let limit {
                    Text("\(text.count) / \(limit)")
                        .font(.imasMono(11))
                        .foregroundStyle(text.count > limit ? DS.danger : DS.ink3)
                }
            }
        }
        .onAppear { if autofocus { focused = true } }
    }
}

/// 文字を選んだときのメニュー (コピー・貼り付けの並び) に足す項目。押すと選んでいる範囲 (スカラーの位置) を渡す。
struct ImasTextSelectionAction {
    let title: String
    var systemImage: String? = nil
    let handler: (Range<Int>) -> Void
}

/// 複数行の入力の欄で、選んでいる範囲を外から読め、文字の選択メニューに項目を足せる形
/// (歌詞の読み仮名を選んだ字に付けるなど)。見た目は `ImasFormTextArea` と同じ。
/// 範囲は Unicode スカラーの位置 (コアの位置の数え方) で渡す。
struct ImasFormSelectableTextArea: View {
    let label: String
    var imprint: String? = "MEMO"
    var systemImage: String? = "note.text"
    @Binding var text: String
    /// 選んでいる範囲。何も選んでいなければ nil。外から nil にすると選択を外す。
    @Binding var selection: Range<Int>?
    var prompt: String
    var selectionActions: [ImasTextSelectionAction] = []

    @ScaledMetric(relativeTo: .body) private var minHeight: CGFloat = 88

    var body: some View {
        ImasFormField(label: label, imprint: imprint, systemImage: systemImage) {
            SelectableTextView(text: $text, selection: $selection, label: label,
                               minHeight: minHeight, actions: selectionActions)
                .overlay(alignment: .topLeading) {
                    if text.isEmpty {
                        Text(prompt).font(.imasBody).foregroundStyle(DS.ink3)
                            .allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
        }
    }
}

/// `ImasFormSelectableTextArea` の中身。SwiftUI の入力欄は選択メニューに項目を足せないので UITextView で組む。
private struct SelectableTextView: UIViewRepresentable {
    @Binding var text: String
    @Binding var selection: Range<Int>?
    let label: String
    let minHeight: CGFloat
    let actions: [ImasTextSelectionAction]

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.delegate = context.coordinator
        view.backgroundColor = .clear
        view.isScrollEnabled = false
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        view.adjustsFontForContentSizeCategory = true
        view.accessibilityLabel = label
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.text = text
        view.inputAccessoryView = context.coordinator.makeAccessory()
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        context.coordinator.parent = self
        view.font = UIFontMetrics(forTextStyle: .body)
            .scaledFont(for: .systemFont(ofSize: 17 * Font.imasTextScale))
        view.textColor = UIColor(DS.ink)
        // 変換中 (下線の付いた入力) は書き戻さない。書き戻すと確定前の字が消える。
        if view.text != text, view.markedTextRange == nil {
            view.text = text
        }
        if selection == nil, view.selectedRange.length > 0, view.markedTextRange == nil {
            view.selectedRange = NSRange(location: view.selectedRange.upperBound, length: 0)
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextView, context: Context) -> CGSize? {
        let width = proposal.width ?? uiView.bounds.width
        let fitted = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        return CGSize(width: width, height: max(minHeight, fitted.height))
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: SelectableTextView
        private weak var textView: UITextView?
        private var accessoryItems: [UIBarButtonItem] = []
        init(_ parent: SelectableTextView) { self.parent = parent }

        /// キーボードのすぐ上の帯。足した項目を並べ、字を選んでいる間だけ押せる
        /// (入力欄が長くて画面の下の部品が見えなくても、選んだまま押せるように)。
        func makeAccessory() -> UIToolbar? {
            guard !parent.actions.isEmpty else { return nil }
            let bar = UIToolbar(frame: CGRect(x: 0, y: 0, width: 320, height: 44))
            accessoryItems = parent.actions.indices.map { index in
                let action = parent.actions[index]
                // 字だけで出す (記号だけだと iOS 26 の帯では何のボタンか分からない)。
                let item = UIBarButtonItem(primaryAction: UIAction(title: action.title) { [weak self] _ in
                    self?.runAccessory(index)
                })
                item.isEnabled = false
                return item
            }
            bar.items = accessoryItems + [.flexibleSpace()]
            bar.sizeToFit()
            return bar
        }

        private func runAccessory(_ index: Int) {
            guard let view = textView, index < parent.actions.count,
                  let scalars = Self.scalars(view.selectedRange, in: view.text) else { return }
            parent.actions[index].handler(scalars)
        }

        func textViewDidBeginEditing(_ view: UITextView) { textView = view }

        func textViewDidChange(_ view: UITextView) {
            if parent.text != view.text { parent.text = view.text }
            view.invalidateIntrinsicContentSize()
        }

        func textViewDidChangeSelection(_ view: UITextView) {
            textView = view
            let range = Self.scalars(view.selectedRange, in: view.text)
            accessoryItems.forEach { $0.isEnabled = range != nil }
            if parent.selection != range { parent.selection = range }
        }

        func textView(_ view: UITextView, editMenuForTextIn range: NSRange,
                      suggestedActions: [UIMenuElement]) -> UIMenu? {
            guard let scalars = Self.scalars(range, in: view.text), !parent.actions.isEmpty else { return nil }
            let added = parent.actions.map { action in
                UIAction(title: action.title, image: action.systemImage.flatMap { UIImage(systemName: $0) }) { _ in
                    action.handler(scalars)
                }
            }
            return UIMenu(children: added + suggestedActions)
        }

        /// UTF-16 の範囲をスカラーの位置に直す。空・外れた範囲は nil。
        static func scalars(_ range: NSRange, in text: String) -> Range<Int>? {
            guard range.length > 0, let r = Range(range, in: text) else { return nil }
            let start = text.unicodeScalars.distance(from: text.startIndex, to: r.lowerBound)
            let end = text.unicodeScalars.distance(from: text.startIndex, to: r.upperBound)
            return start..<end
        }
    }
}

/// オン・オフの欄。
struct ImasFormToggle: View {
    let label: String
    var imprint: String? = nil
    var systemImage: String? = nil
    /// 値の文言 (「開演 1 時間前に知らせる」)。
    let title: String
    @Binding var isOn: Bool

    var body: some View {
        ImasFormField(label: label, imprint: imprint, systemImage: systemImage) {
            Toggle(isOn: $isOn) {
                Text(title).font(.imasHeading(15, weight: .semibold))
            }
            .tint(DS.switchOn)
        }
    }
}

/// 押して選択・別のシートへ行く欄。値と矢印。値が無いときは灰色の誘い。
struct ImasFormLink: View {
    let label: String
    var imprint: String? = nil
    var systemImage: String? = nil
    let value: String?
    var placeholder: String = String(localized: L10n.Design.pick)
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ImasFormField(label: label, imprint: imprint, systemImage: systemImage) {
                HStack(spacing: DS.Space.gap) {
                    Text(value ?? placeholder)
                        .foregroundStyle(value == nil ? DS.ink3 : DS.ink)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: DS.Space.gap)
                    Image(systemName: "chevron.right")
                        .font(.imasScaled(13, weight: .semibold))
                        .foregroundStyle(DS.ink3)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(ImasRowButtonStyle())
    }
}

/// 金額の欄。「¥」と細長い数字。入力は数字のキーボード。
struct ImasFormAmount: View {
    let label: String
    var imprint: String? = "PRICE"
    var systemImage: String? = "ticket"
    @Binding var amount: Int?
    /// 右に添える補足 (「一般 指定席」)。
    var note: String? = nil

    @State private var text: String = ""
    @FocusState private var focused: Bool

    var body: some View {
        ImasFormField(label: label, imprint: imprint, systemImage: systemImage) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("¥")
                    .font(.imasHeading(18, weight: .bold))
                    .foregroundStyle(DS.ink2)
                TextField("0", text: $text)
                    .font(ImasNumeralSize.large.font)
                    .keyboardType(.numberPad)
                    .focused($focused)
                    .fixedSize()
                    .onChange(of: text) { _, new in
                        let digits = new.filter(\.isNumber)
                        amount = Int(digits)
                        let formatted = amount.map { $0.formatted(.number.grouping(.automatic)) } ?? ""
                        if formatted != new { text = formatted }
                    }
                Spacer(minLength: DS.Space.gap)
                if let note {
                    Text(note).font(.imasFootnote).foregroundStyle(DS.ink2).lineLimit(1)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { focused = true }
        }
        .onAppear { text = amount.map { $0.formatted(.number.grouping(.automatic)) } ?? "" }
        // 開いた直後 (子の onAppear が親より先に走ることがある) や、券種の選び直しなど
        // 外から amount が書き換わったときも欄を追わせる。自分の入力 (上の onChange(of: text))
        // で既に揃っているときは書き直さない。
        .onChange(of: amount) { _, new in
            let formatted = new.map { $0.formatted(.number.grouping(.automatic)) } ?? ""
            if formatted != text { text = formatted }
        }
    }
}

// MARK: - 大きな札から選ぶ

/// 大きな札から 1 つ選ぶ (参加のしかた・遊び方の種類)。選んだ札は墨の縁で囲み、角に穴が開く。
struct ImasChoiceCards<Option: Hashable>: View {
    enum Style {
        /// 横に並ぶ等幅の札 (2〜4 個)。
        case grid
        /// 縦に積む全幅の行 (4 個以上・説明が長いモード選択)。
        case row
        /// 大きな数字 + 単位だけの札 (問題数・時間の選択)。
        case numeral
    }

    struct Choice {
        let value: Option
        let title: String
        var systemImage: String? = nil
        var subtitle: String? = nil
    }

    let choices: [Choice]
    @Binding var selection: Option
    var style: Style = .grid

    @ScaledMetric(relativeTo: .body) private var height: CGFloat = 76
    @ScaledMetric(relativeTo: .body) private var rowHeight: CGFloat = 56

    var body: some View {
        Group {
            switch style {
            case .grid, .numeral:
                HStack(spacing: DS.Space.gap) {
                    ForEach(choices, id: \.value) { card($0, minHeight: height) }
                }
            case .row:
                VStack(spacing: DS.Space.gap) {
                    ForEach(choices, id: \.value) { card($0, minHeight: rowHeight) }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
    }

    private func card(_ choice: Choice, minHeight: CGFloat) -> some View {
        let on = choice.value == selection
        return Button {
            withAnimation(.imasStandard) { selection = choice.value }
        } label: {
            cardLabel(choice, on: on)
                .foregroundStyle(on ? DS.ink : DS.ink2)
                .frame(maxWidth: .infinity, minHeight: minHeight)
                .background(on ? DS.surface : Color.clear,
                            in: RoundedRectangle(cornerRadius: DS.rControl(minHeight) - 6, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: DS.rControl(minHeight) - 6, style: .continuous)
                        .strokeBorder(on ? DS.ink : DS.line, lineWidth: on ? 2 : 1.5)
                }
                .overlay(alignment: .topTrailing) {
                    if on {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.imasScaled(18))
                            .foregroundStyle(DS.ink)
                            .padding(8)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.imasPress)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    @ViewBuilder
    private func cardLabel(_ choice: Choice, on: Bool) -> some View {
        switch style {
        case .grid:
            VStack(spacing: 6) {
                if let systemImage = choice.systemImage {
                    Image(systemName: systemImage).font(.imasScaled(20, weight: .regular))
                }
                Text(choice.title).font(.imasHeading(14, weight: .heavy)).foregroundStyle(DS.ink)
                if let subtitle = choice.subtitle {
                    Text(subtitle).font(.imasCaption2).foregroundStyle(DS.ink2).lineLimit(1)
                }
            }
        case .numeral:
            VStack(spacing: 2) {
                Text(choice.title).font(ImasNumeralSize.medium.font)
                if let subtitle = choice.subtitle {
                    Text(subtitle).font(.imasCaption2.weight(.bold))
                }
            }
        case .row:
            HStack(spacing: DS.Space.rowGap) {
                if let systemImage = choice.systemImage {
                    ImasIconTile(systemImage: systemImage, size: .s36, tone: on ? .solid : .themed)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(choice.title).font(.imasHeading(15, weight: .bold))
                    if let subtitle = choice.subtitle {
                        Text(subtitle).font(.imasCaption).foregroundStyle(on ? DS.ink2 : DS.ink3).lineLimit(2)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, DS.Space.card)
        }
    }
}

// MARK: - 固定の見本

/// 編集シートの上に固定する見本。高さの決まった枠に、見本を本来の幅で組んでから縮めて収める。
/// 見本をスクロールの中に置くと、写真やリンクを足すたびに見本の背が変わって下の欄がずれる
/// (実機で「操作するたびにレイアウトがずれる」と指摘された)。枠の高さは変わらないので、欄は動かない。
/// 押すと原寸の見本をシートで開く。`.imasPinnedPreview { … }` で編集画面の上に付ける。
struct ImasPinnedPreview<Content: View>: View {
    @ViewBuilder var content: Content
    @ScaledMetric(relativeTo: .body) private var height: CGFloat = 230
    @State private var contentHeight: CGFloat = 1
    @State private var showsFull = false

    var body: some View {
        GeometryReader { geo in
            let scale = min(1, geo.size.height / max(contentHeight, 1))
            content
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: geo.size.width)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
                .scaleEffect(scale, anchor: .top)
                .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
        }
        .frame(height: height)
        .clipped()
        .transaction { $0.animation = nil }
        .contentShape(Rectangle())
        .onTapGesture { showsFull = true }
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(String(localized: L10n.Design.previewOpenA11y))
        .sheet(isPresented: $showsFull) {
            NavigationStack {
                ScrollView {
                    content
                        .padding(.horizontal, DS.Space.screen)
                        .padding(.vertical, DS.Space.gap)
                }
                .background(DS.bg)
                .navigationTitle(String(localized: L10n.Design.previewTitle))
                .navigationBarTitleDisplayMode(.inline)
                .imasSheetToolbar(.read(onClose: { showsFull = false }))
            }
        }
    }
}

extension View {
    /// 画面の上に見本を固定する (下の欄はその下でスクロールし、見本の背が変わっても動かない)。
    func imasPinnedPreview<Preview: View>(@ViewBuilder _ preview: () -> Preview) -> some View {
        safeAreaInset(edge: .top, spacing: 0) {
            VStack(spacing: 0) {
                ImasPinnedPreview { preview() }
                    .padding(.horizontal, DS.Space.screen)
                    .padding(.vertical, DS.Space.gap)
                ImasPerforation(color: DS.perforation)
            }
            .background(DS.bg)
        }
    }
}
