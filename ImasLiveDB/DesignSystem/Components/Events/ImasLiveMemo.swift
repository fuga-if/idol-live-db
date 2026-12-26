import SwiftUI

// =============================================================================
// ライブを見ながらセトリをメモする画面の部品 (運営だけ)。
//
// 見本 (2026-12-19 確定): 入口・メモ・反映する前の確認の 3 画面。
// 暗い会場で片手で押すので、押せるところは 44pt 以上・文字は大きめ・飾りは置かない。
// 色はアプリの配色 (`DS.*` と公演のテーマの差し色)。
// =============================================================================

/// セットリストのタブの入口 (セトリがまだ無い公演)。
struct ImasLiveMemoEntry: View {
    let title: String
    let message: String
    let buttonTitle: String
    let action: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            Text(title).imasQuiet(17, .semibold, color: DS.ink)
            Text(message)
                .imasQuiet(14, color: DS.ink2)
                .multilineTextAlignment(.center)
            ImasButton(title: buttonTitle, systemImage: "pencil.line", role: .primary, size: .large, action: action)
                .fixedSize()
                .padding(.top, 14)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 36)
        .padding(.horizontal, ImasQuiet.headInset)
    }
}

/// メモの頭の「✓ 保存済み」。
struct ImasLiveMemoSavedMark: View {
    let text: String

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "checkmark").font(.imasScaled(12, weight: .semibold))
            Text(text).font(.imasScaled(12))
        }
        .foregroundStyle(DS.ink3)
        .accessibilityElement(children: .combine)
    }
}

/// メモの 1 行。曲は番号と曲名 (下に決めた歌った人と補足。いちばん新しい行は差し色を薄く敷く)、
/// 区切り (MC・アンコール・告知・衣装替え) は線にはさんだ言葉。
struct ImasLiveMemoRow: View {
    let number: UInt32?
    let label: String
    var detail: String = ""
    var isDivider: Bool = false
    var isLatest: Bool = false

    @Environment(\.imasTheme) private var theme

    var body: some View {
        if isDivider {
            HStack(spacing: 10) {
                line
                Text(label).imasQuiet(12, .semibold, color: DS.ink2)
                line
            }
            .padding(.vertical, 10)
            .accessibilityLabel(String(localized: L10n.Design.memoSectionA11y(label: label)))
        } else {
            HStack(spacing: 12) {
                Text(number.map(String.init) ?? "")
                    .font(.imasScaled(13).monospacedDigit())
                    .foregroundStyle(DS.ink3)
                    .frame(width: 26, alignment: .trailing)
                VStack(alignment: .leading, spacing: 2) {
                    Text(label.isEmpty ? String(localized: L10n.Design.memoUnknownSong) : label)
                        .imasQuiet(16, .semibold, color: DS.ink)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    if !detail.isEmpty {
                        Text(detail).imasQuiet(12, color: DS.ink2).lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(minHeight: 46)
            .listRowBackground(isLatest ? theme.accent.opacity(0.10) : DS.bg)
        }
    }

    private var line: some View {
        Rectangle().fill(DS.sep).frame(height: ImasQuiet.hairline)
    }
}

/// メモの下の操作 (MC・アンコール・1つ戻す)。
struct ImasLiveMemoChip: View {
    let title: String
    var systemImage: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let systemImage { Image(systemName: systemImage).font(.imasScaled(13, weight: .semibold)) }
                Text(title).font(.imasScaled(14, weight: .semibold))
            }
            .foregroundStyle(DS.ink)
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background(DS.fill, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

/// 操作の丸いボタンを横に並べる (多いときは横に流す)。
struct ImasLiveMemoChipBar<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) { content }
                .padding(.horizontal, 16)
        }
        .padding(.bottom, 8)
    }
}

/// 候補・探した曲の 1 行。押すと次の番号で足す。
struct ImasLiveMemoCandidateRow: View {
    let title: String
    let action: () -> Void

    @Environment(\.imasTheme) private var theme

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Text(title)
                    .imasQuiet(16, .semibold, color: DS.ink)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "plus")
                    .font(.imasScaled(18, weight: .semibold))
                    .foregroundStyle(theme.accent)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 48)
            .contentShape(Rectangle())
            .overlay(alignment: .top) { Rectangle().fill(DS.sep).frame(height: ImasQuiet.hairline) }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(String(localized: L10n.Design.memoAddA11y(title: title)))
    }
}

/// 候補の見出し (`DAY1 で同じころに歌った曲`)。
struct ImasLiveMemoCaption: View {
    let text: String

    var body: some View {
        Text(text)
            .imasQuiet(12, .semibold, color: DS.ink3)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 4)
    }
}

/// 曲を探す欄。
struct ImasLiveMemoSearchField: View {
    let placeholder: String
    @Binding var text: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(DS.ink3)
            TextField(placeholder, text: $text)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(DS.ink3)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(String(localized: L10n.Design.memoClearA11y))
            }
        }
        .font(.imasBody)
        .padding(.horizontal, 12)
        .frame(minHeight: 44)
        .background(DS.fill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .padding(.horizontal, 16)
    }
}

/// メモの下の面 (操作・候補・探す欄をまとめて載せる)。
struct ImasLiveMemoPanel<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) { content }
            .padding(.top, 10)
            .padding(.bottom, 8)
            .background(DS.surface)
            .overlay(alignment: .top) { Rectangle().fill(DS.sep).frame(height: ImasQuiet.hairline) }
    }
}

/// 確認の 1 行: 番号・曲名・歌った人の 1 行 (誰もいなければ差し色で「歌った人を選ぶ」)・押せる印。
struct ImasLiveMemoReviewRow: View {
    let number: UInt32
    let title: String
    let singers: String
    let pickPrompt: String
    var note: String? = nil

    @Environment(\.imasTheme) private var theme

    var body: some View {
        HStack(spacing: 12) {
            Text("\(number)")
                .font(.imasScaled(13).monospacedDigit())
                .foregroundStyle(DS.ink3)
                .frame(width: 24, alignment: .trailing)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).imasQuiet(16, .semibold, color: DS.ink).lineLimit(1)
                if singers.isEmpty {
                    Text(pickPrompt).imasQuiet(13, .semibold, color: theme.accent)
                } else {
                    Text(singers).imasQuiet(13, color: DS.ink2).lineLimit(1)
                }
                if let note, !note.isEmpty {
                    Text(note).imasQuiet(12, color: DS.ink3).lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right")
                .font(.imasScaled(13, weight: .semibold))
                .foregroundStyle(DS.ink3)
        }
        .padding(.vertical, 9)
        .contentShape(Rectangle())
    }
}

/// 確認の区切り (`アンコール`)。
struct ImasLiveMemoReviewDivider: View {
    let label: String

    var body: some View {
        ImasLiveMemoRow(number: nil, label: label, isDivider: true)
    }
}
