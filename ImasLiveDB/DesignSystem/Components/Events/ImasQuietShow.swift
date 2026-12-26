import SwiftUI
import UIKit

// 公演の画面 (公演とセトリを 1 つにまとめた画面) の部品。docs/DESIGN_SYSTEM.md「公演の画面 (静かな一覧)」。
//
// この画面は読む時間が長いので、飾りを置かずに文字の大きさ・太さ・行間・余白だけで組む。
// 寸法は確定した見本 (2026-12-18) の値をそのまま持つ。色はアプリの配色 (`DS.*` とテーマの差し色)。
// 画面の側はここの部品を並べるだけにし、寸法を書かない。

/// 静かな一覧の寸法。
enum ImasQuiet {
    /// 頭 (パンくず・公演名・会場・日の切り替え・タブ) の左右。
    static let headInset: CGFloat = 20
    /// 面 (角の丸い囲み) の左右。
    static let groupInset: CGFloat = 16
    /// 面の外に置く文字 (見出し・補足) の左右。
    static let captionInset: CGFloat = 32
    /// 面の角。
    static let groupRadius: CGFloat = 14
    /// 行の左右。
    static let cellInset: CGFloat = 16
    /// 細い線。
    static let hairline: CGFloat = 0.5
    /// セトリの行の線が始まる位置 (曲順とジャケットの右)。
    static let songDividerInset: CGFloat = 90
    /// 頭の上 (バーの下からパンくずまで)。
    static let headTop: CGFloat = 14
    /// パンくずと公演名の間。
    static let titleTop: CGFloat = 6
    /// 公演名と会場の行の間。
    static let metaTop: CGFloat = 4
    /// 会場の行と日の切り替えの間。
    static let daysTop: CGFloat = 14
    /// 日の切り替えとタブの間。
    static let tabsTop: CGFloat = 24
    /// タブと最初の面の間・見出しと面の間。
    static let groupTop: CGFloat = 20
    /// 見た記録の面の上。
    static let recordTop: CGFloat = 18
    /// 面と次の見出しの間。
    static let sectionTop: CGFloat = 26
    /// 見出しとセトリの面の間・面と補足の間。
    static let captionGap: CGFloat = 8
}

private struct ImasQuietType: ViewModifier {
    let size: CGFloat
    let weight: Font.Weight
    let lineHeight: CGFloat?
    let color: Color

    func body(content: Content) -> some View {
        // 行の高さは「字の自然な高さ」との差を行間と上下に割り振って合わせる。
        let extra = lineHeight.map { max(0, $0 - UIFont.systemFont(ofSize: size).lineHeight) } ?? 0
        content
            .font(.imasScaled(size, weight: weight))
            .foregroundStyle(color)
            .lineSpacing(extra)
            .padding(.vertical, extra / 2)
    }
}

extension View {
    /// 静かな一覧の文字 (大きさ・太さ・行の高さ・色)。
    func imasQuiet(_ size: CGFloat, _ weight: Font.Weight = .regular, lineHeight: CGFloat? = nil,
                   color: Color = DS.ink) -> some View {
        modifier(ImasQuietType(size: size, weight: weight, lineHeight: lineHeight, color: color))
    }

    /// 面を List の行に分けて 1 つの囲みに見せる (先頭の行だけ上、最後の行だけ下の角を丸める)。
    /// 長い囲みを 1 つの行に入れると、行ごとのメニューが囲み全体に掛かる (`imasSheetSegment` と同じ理由)。
    func imasQuietSegment(isFirst: Bool, isLast: Bool) -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .background(
                UnevenRoundedRectangle(
                    topLeadingRadius: isFirst ? ImasQuiet.groupRadius : 0,
                    bottomLeadingRadius: isLast ? ImasQuiet.groupRadius : 0,
                    bottomTrailingRadius: isLast ? ImasQuiet.groupRadius : 0,
                    topTrailingRadius: isFirst ? ImasQuiet.groupRadius : 0,
                    style: .continuous
                )
                .fill(DS.surface)
            )
            .padding(.horizontal, ImasQuiet.groupInset)
    }

    /// 行の頭に細い線を引く (面の中の区切り)。`leading` は線の始まる位置。
    func imasQuietDivider(_ shows: Bool = true, leading: CGFloat = 0) -> some View {
        overlay(alignment: .top) {
            if shows {
                Rectangle().fill(DS.sep).frame(height: ImasQuiet.hairline).padding(.leading, leading)
            }
        }
    }
}

// MARK: - 頭

/// パンくず (ブランド › ツアー)。押すと上の階層へ。
struct ImasQuietBreadcrumb: View {
    struct Crumb: Identifiable {
        let id: String
        let label: String
        let action: () -> Void
    }

    let crumbs: [Crumb]

    var body: some View {
        HStack(alignment: .center, spacing: 4) {
            ForEach(Array(crumbs.enumerated()), id: \.element.id) { index, crumb in
                if index > 0 {
                    Image(systemName: "chevron.right")
                        .font(.imasScaled(9, weight: .semibold))
                        .foregroundStyle(DS.ink3)
                        .accessibilityHidden(true)
                }
                Button(action: crumb.action) {
                    Text(crumb.label)
                        .underline(true, color: DS.sep)
                        .imasQuiet(13, lineHeight: 18, color: DS.ink2)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                .buttonStyle(.borderless)
                .layoutPriority(index == 0 ? 1 : 0)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(String(localized: L10n.Design.breadcrumbA11y))
    }
}

/// 公演名とお気に入りの星。
struct ImasQuietTitle: View {
    let title: String
    let isFavorite: Bool
    let onToggleFavorite: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Text(title)
                .imasQuiet(26, .bold, lineHeight: 32)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: onToggleFavorite) {
                Image(systemName: isFavorite ? "star.fill" : "star")
                    .font(.imasScaled(18))
                    .foregroundStyle(isFavorite ? DS.favorite : DS.ink2)
                    .frame(width: 36, height: 36)
                    .background(DS.fill, in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(.borderless)
            .sensoryFeedback(.selection, trigger: isFavorite)
            .accessibilityLabel(isFavorite ? String(localized: L10n.Design.favoriteOffA11y) : String(localized: L10n.Design.favoriteOnA11y))
        }
    }
}

/// 公演名の下の 1 行 (会場)。
struct ImasQuietMeta: View {
    let text: String

    var body: some View {
        Text(text)
            .imasQuiet(13, lineHeight: 18, color: DS.ink2)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// 会場の行の下に置く、公式ページへのリンク (「公式ページを開く ↗」)。押すとブラウザで開く。
struct ImasQuietLink: View {
    let title: String
    let url: URL

    var body: some View {
        Link(destination: url) {
            HStack(spacing: 4) {
                Text(title)
                    .imasQuiet(13, .semibold, lineHeight: 18, color: DS.stamp)
                Image(systemName: "arrow.up.right")
                    .font(.imasScaled(10, weight: .semibold))
                    .foregroundStyle(DS.stamp)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(DS.surface, in: Capsule())
            .overlay(Capsule().strokeBorder(DS.line, lineWidth: 1))
        }
        .buttonStyle(.borderless)
        .accessibilityHint(String(localized: L10n.Design.openBrowserA11y))
    }
}

/// 日の切り替え (DAY1 11/7（土）｜DAY2 11/8（日）)。多い催しは横に送る。
struct ImasQuietDays: View {
    struct Item: Identifiable, Hashable {
        let id: String
        let label: String
        let date: String
    }

    let items: [Item]
    @Binding var selection: String

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 0) {
                    ForEach(items) { item in
                        let on = item.id == selection
                        Button {
                            selection = item.id
                        } label: {
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Text(item.label).imasQuiet(13, .semibold, color: on ? DS.ink : DS.ink2)
                                if !item.date.isEmpty {
                                    Text(item.date).imasQuiet(11, .medium, color: on ? DS.ink2 : DS.ink3)
                                }
                            }
                            .lineLimit(1)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 5)
                            .background {
                                if on {
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .fill(DS.surface)
                                        .shadow(color: DS.ink.opacity(0.12), radius: 1, y: 1)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .id(item.id)
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                .padding(2)
                .background(DS.fill, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                .padding(.horizontal, ImasQuiet.headInset)
            }
            .onAppear { proxy.scrollTo(selection, anchor: .center) }
        }
        .sensoryFeedback(.selection, trigger: selection)
    }
}

/// タブ (セットリスト｜出演｜公演情報｜参加レポ)。下に細い線、選んでいるものに太い線。
struct ImasQuietTabs: View {
    let labels: [String]
    @Binding var selection: Int

    var body: some View {
        HStack(alignment: .bottom, spacing: 20) {
            ForEach(Array(labels.enumerated()), id: \.offset) { index, label in
                let on = index == selection
                Button {
                    selection = index
                } label: {
                    Text(label)
                        .imasQuiet(15, .semibold, color: on ? DS.ink : DS.ink3)
                        .lineLimit(1)
                        .fixedSize()
                        .padding(.bottom, 10)
                        .overlay(alignment: .bottom) {
                            if on {
                                RoundedRectangle(cornerRadius: 1).fill(DS.ink).frame(height: 2)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
            Spacer(minLength: 0)
        }
        .overlay(alignment: .bottom) {
            Rectangle().fill(DS.sep).frame(height: ImasQuiet.hairline)
        }
        .padding(.horizontal, ImasQuiet.headInset)
        .sensoryFeedback(.selection, trigger: selection)
    }
}

// MARK: - 見出し・補足

/// 面の上の見出し。右に小さな添え書き (件数・合計・ひとこと)。
struct ImasQuietSectionHeader: View {
    let title: String
    var trailing: Text? = nil
    /// 見出しの右の入口 (`1曲ずつ見る ›`)。`trailing` と同時には出さない (入口が優先)。
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    @Environment(\.imasTheme) private var theme

    init(_ title: String, trailing: Text? = nil, actionTitle: String? = nil, action: (() -> Void)? = nil) {
        self.title = title
        self.trailing = trailing
        self.actionTitle = actionTitle
        self.action = action
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title).imasQuiet(13, .semibold, color: DS.ink2)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            if let actionTitle, let action {
                Button(action: action) {
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text(actionTitle).imasQuiet(14, .medium, color: theme.accent)
                        Image(systemName: "chevron.right")
                            .font(.imasScaled(11, weight: .semibold))
                            .foregroundStyle(theme.accent)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
            } else if let trailing {
                trailing.imasQuiet(12, color: DS.ink3).lineLimit(1)
            }
        }
        .padding(.horizontal, ImasQuiet.captionInset)
    }
}

/// 面の下の補足の 1 行。
struct ImasQuietFootnote: View {
    let text: String

    var body: some View {
        Text(text)
            .imasQuiet(12, lineHeight: 17, color: DS.ink3)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, ImasQuiet.captionInset)
    }
}

/// 中身を 1 つの面に入れる。
struct ImasQuietGroup<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .imasQuietSegment(isFirst: true, isLast: true)
    }
}

// MARK: - セトリの行

/// セトリの 1 行: 曲順・ジャケット・曲名・歌唱者・Good の数。
struct ImasQuietSongRow: View {
    /// 行の 3 行目に並べる印 1 つ (`初披露` `初回収` `7か月ぶり`)。
    struct Mark: Identifiable {
        let text: String
        /// 強く出すか (初披露・初回収は差し色の太字、ほかは薄く)。
        var isStrong: Bool = false
        var id: String { text }
    }

    let number: String
    /// 担当が歌う行 (普通の行は曲順を差し色に、詳しい行は左に細い帯を置く)。
    var isPick: Bool = false
    let artwork: AnyView
    let title: String
    /// 曲名の右に小さく続ける添え書き (`Piano ver.`)。詳しい行だけ。
    var titleNote: String? = nil
    /// 歌唱者 (`ゆめぱしー（倉本千奈・篠澤広）` / `全員（13人）`)。
    let performers: String
    /// 備考 (`Piano ver.`)。歌唱者の後ろに薄く続ける (詳しい行では `・オリメン`)。
    var note: String? = nil
    /// 3 行目の印。空なら 2 行のまま。
    var marks: [Mark] = []
    /// 詳しい行 (案A): 上揃え・歌唱者は 1 行・担当は左の帯。
    var isDetailed: Bool = false
    var likeCount: Int = 0
    var isLiked: Bool = false
    var likeBusy: Bool = false
    /// Good を出すか (公演が決まっている行だけ)。
    var showsLike: Bool = true
    let onSelect: () -> Void
    let onLike: () -> Void

    @Environment(\.imasTheme) private var theme

    private var who: Text {
        let base = Text(performers).foregroundStyle(DS.ink2)
        guard let note, !note.isEmpty else { return base }
        return base + Text(performers.isEmpty ? note : "・\(note)").foregroundStyle(DS.ink3)
    }

    /// 曲順を差し色にするか (詳しい行は帯で示すので曲順は変えない)。
    private var tintsNumber: Bool { isPick && !isDetailed }

    var body: some View {
        HStack(alignment: isDetailed ? .top : .center, spacing: 12) {
            Text(number)
                .imasQuiet(13, tintsNumber ? .semibold : .regular, color: tintsNumber ? theme.accent : DS.ink3)
                .monospacedDigit()
                .frame(width: 22, alignment: .trailing)
                .padding(.top, isDetailed ? 2 : 0)
            artwork
            Button(action: onSelect) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(title)
                            .imasQuiet(16, .semibold, lineHeight: 21)
                            .lineLimit(1)
                        if let titleNote, !titleNote.isEmpty {
                            Text(titleNote)
                                .imasQuiet(12, color: DS.ink3)
                                .lineLimit(1)
                                .layoutPriority(-1)
                        }
                    }
                    if !performers.isEmpty || !(note ?? "").isEmpty {
                        who.font(.imasScaled(13))
                            .lineSpacing(2)
                            .lineLimit(isDetailed ? 1 : 2)
                            .multilineTextAlignment(.leading)
                    }
                    if !marks.isEmpty {
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            ForEach(marks) { mark in
                                Text(mark.text)
                                    .imasQuiet(12, mark.isStrong ? .semibold : .regular, lineHeight: 16,
                                               color: mark.isStrong ? theme.accent : DS.ink3)
                                    .monospacedDigit()
                                    .lineLimit(1)
                            }
                        }
                        .padding(.top, 1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if showsLike {
                Button(action: onLike) {
                    VStack(spacing: 2) {
                        Image(systemName: isLiked ? "hand.thumbsup.fill" : "hand.thumbsup")
                            .font(.imasScaled(15))
                        Text("\(likeCount)")
                            .font(.imasScaled(12))
                            .monospacedDigit()
                    }
                    .foregroundStyle(isLiked ? DS.pick : DS.ink3)
                    .frame(width: 34, height: 48)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .disabled(likeBusy)
                .sensoryFeedback(.impact(weight: .light), trigger: isLiked)
                .accessibilityLabel(isLiked ? String(localized: L10n.Design.goodOffA11y) : String(localized: L10n.Design.goodOnA11y))
                .accessibilityValue("\(likeCount)")
            }
        }
        .padding(.leading, 8)
        .padding(.trailing, 14)
        .padding(.vertical, isDetailed ? 12 : 10)
        .overlay(alignment: .leading) {
            // 担当が歌う行の印 (詳しい行だけ)。左の端に細い帯。
            if isPick && isDetailed {
                UnevenRoundedRectangle(bottomTrailingRadius: 2, topTrailingRadius: 2)
                    .fill(DS.pick)
                    .frame(width: 3)
                    .padding(.vertical, 12)
                    .accessibilityHidden(true)
            }
        }
    }
}

// MARK: - 参加レポ

/// 「このライブを見ましたか？」と 2 つの答え。
struct ImasQuietAsk: View {
    let question: String
    let first: String
    let second: String
    let onFirst: () -> Void
    let onSecond: () -> Void

    @Environment(\.imasTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(question).imasQuiet(15, .semibold)
            HStack(spacing: 10) {
                answer(first, action: onFirst)
                answer(second, action: onSecond)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 18)
        .padding(.bottom, 16)
    }

    private func answer(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .imasQuiet(15, .semibold, color: theme.accent)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(DS.fill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// 見た記録の行: 済みの印・記録の言葉・座席・「変更」。
struct ImasQuietRecordCell<MenuContent: View>: View {
    let title: String
    var subtitle: String? = nil
    let actionTitle: String
    @ViewBuilder var menu: MenuContent

    @Environment(\.imasTheme) private var theme

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: "checkmark")
                .font(.imasScaled(13, weight: .bold))
                .foregroundStyle(theme.onAccent)
                .frame(width: 28, height: 28)
                .background(theme.accent, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).imasQuiet(15, .semibold)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle).imasQuiet(13, color: DS.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Menu {
                menu
            } label: {
                Text(actionTitle)
                    .imasQuiet(15, color: theme.accent)
                    .frame(minHeight: 36)
                    .contentShape(Rectangle())
            }
        }
        .padding(.horizontal, ImasQuiet.cellInset)
        .padding(.vertical, 10)
    }
}

/// 押して先へ進む行 (記号・言葉・右向きの印)。
struct ImasQuietNavCell: View {
    var systemImage: String? = nil
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: 12) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.imasScaled(16))
                        .foregroundStyle(DS.ink2)
                        .frame(width: 18)
                }
                Text(title).imasQuiet(15)
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.imasScaled(12, weight: .semibold))
                    .foregroundStyle(DS.ink3)
            }
            .padding(.horizontal, ImasQuiet.cellInset)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// 面の最後の「すべて見る ›」「直す ›」(差し色の言葉と右向きの印)。
struct ImasQuietMoreCell: View {
    let title: String
    let action: () -> Void

    @Environment(\.imasTheme) private var theme

    var body: some View {
        Button(action: action) {
            HStack(alignment: .center) {
                Text(title).imasQuiet(15, color: theme.accent)
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.imasScaled(12, weight: .semibold))
                    .foregroundStyle(theme.accent)
            }
            .padding(.horizontal, ImasQuiet.cellInset)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// 曲ごとの本数の行: 曲順・曲名・−／数／＋。0 本の行は数字を薄くする。
struct ImasQuietStepperRow: View {
    let number: String
    let title: String
    let count: Int
    /// 本数の色 (折った棒の色。`0xRRGGBB`)。
    let rgb: UInt32
    /// 上限に届いているか (＋ を止める)。
    var isAtMax: Bool = false
    let onMinus: () -> Void
    let onPlus: () -> Void
    /// 長押し (色ごとに直す)。
    var onLongPress: (() -> Void)? = nil

    private var tint: Color {
        Color(red: Double((rgb >> 16) & 0xFF) / 255, green: Double((rgb >> 8) & 0xFF) / 255,
              blue: Double(rgb & 0xFF) / 255)
    }

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            Text(number)
                .imasQuiet(13, color: DS.ink3)
                .monospacedDigit()
                .frame(width: 22, alignment: .trailing)
            Text(title)
                .imasQuiet(15)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 0) {
                step("minus", label: String(localized: L10n.Design.penlightMinusA11y(title: title)), dimmed: count == 0, action: onMinus)
                    .disabled(count == 0)
                Text("\(count)")
                    .imasQuiet(15, .semibold, color: count == 0 ? DS.ink3 : tint)
                    .monospacedDigit()
                    .frame(minWidth: 24)
                step("plus", label: String(localized: L10n.Design.penlightPlusA11y(title: title)), dimmed: false, action: onPlus)
                    .disabled(isAtMax)
            }
            .frame(height: 32)
            .background(DS.fill, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .onLongPressGesture { onLongPress?() }
        }
        .padding(.leading, 16)
        .padding(.trailing, 12)
        .frame(minHeight: 48)
        .accessibilityElement(children: .contain)
        .accessibilityValue(String(localized: L10n.Design.penlightCountA11y(count: count)))
    }

    private func step(_ symbol: String, label: String, dimmed: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.imasScaled(13, weight: .medium))
                .foregroundStyle(dimmed ? DS.ink3.opacity(0.5) : DS.ink)
                .frame(width: 36, height: 32)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(label)
    }
}

/// 参戦レポのカード: 題・本文の冒頭 2 行・名前と日付と ♥。
struct ImasQuietNoteCard: View {
    let title: String
    var preview: String? = nil
    let meta: String

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .imasQuiet(15, .semibold, lineHeight: 20)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            if let preview, !preview.isEmpty {
                Text(preview)
                    .imasQuiet(13, lineHeight: 19, color: DS.ink2)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            Text(meta).imasQuiet(12, color: DS.ink3).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, ImasQuiet.cellInset)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }
}

// MARK: - 座席を聞くシート

/// 下から出る小さなシート: 見出しとキャンセル・座席の欄・補足・「記録する」。
struct ImasQuietSeatSheet: View {
    let title: String
    let cancelTitle: String
    let fieldLabel: String
    let help: String
    let submitTitle: String
    @Binding var seat: String
    let onCancel: () -> Void
    let onSubmit: () -> Void

    @Environment(\.imasTheme) private var theme
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                Text(title).imasQuiet(17, .semibold)
                Spacer(minLength: 8)
                Button(action: onCancel) {
                    Text(cancelTitle).imasQuiet(15, color: DS.ink2)
                        .frame(minHeight: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .frame(height: 36)

            Text(fieldLabel)
                .imasQuiet(13, .semibold, color: DS.ink2)
                .padding(.horizontal, 4)
                .padding(.top, 20)
                .padding(.bottom, 6)
            TextField("", text: $seat)
                .font(.imasScaled(16))
                .foregroundStyle(DS.ink)
                .tint(theme.accent)
                .focused($focused)
                .submitLabel(.done)
                .onSubmit(onSubmit)
                .padding(.horizontal, 14)
                .frame(height: 46)
                .background(DS.fill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .accessibilityLabel(fieldLabel)
            Text(help)
                .imasQuiet(12, color: DS.ink3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 4)
                .padding(.top, 6)

            Button(action: onSubmit) {
                Text(submitTitle)
                    .imasQuiet(16, .semibold, color: theme.onAccent)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(theme.accent, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.top, 24)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.top, 22)
        .presentationDetents([.height(272)])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(ImasQuiet.groupRadius)
        .presentationBackground(DS.surface)
        // シートが出きってからキーボードを出す (出る途中に当てると当たらない)。
        .task {
            try? await Task.sleep(for: .milliseconds(450))
            focused = true
        }
    }
}
