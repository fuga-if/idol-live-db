import SwiftUI

/// 設定の「言語」の行。読めない言語になっても見つけられるよう、地球の印と「Language」を添える。
struct LanguageSettingsRow: View {
    private var language: AppLanguage { AppLanguage.shared }

    var body: some View {
        let shown = language.displayLocale.languageTag
        ImasRow(
            title: String(localized: L10n.Mypage.languageTitle),
            leading: .icon("globe", tone: .solid),
            trailing: .value(language.choice.map(DisplayLocale.nativeName) ?? String(localized: L10n.Mypage.languageDeviceShort)),
            density: .compact,
            titleLineLimit: 1,
            attributedTitle: shown == "en" ? nil : title,
            titleRole: .rowLabel
        ) { EmptyView() }
    }

    private var title: AttributedString {
        var note = AttributedString(" Language")
        note.font = ImasTextRole.rowSubtitle.font
        note.foregroundColor = DS.ink2
        return AttributedString(String(localized: L10n.Mypage.languageTitle)) + note
    }
}

/// 表示言語を選ぶ画面。押すとその場でアプリ全体が切り替わり、同じ画面のまま前の言語に戻せる。
struct LanguageSettingsView: View {
    private struct Undo {
        let choice: String?
        /// 切り替える前の言語で書いた「〇〇に戻す」。今の言語が読めなくても戻せるように。
        let title: String
    }

    @State private var undo: Undo?
    private var language: AppLanguage { AppLanguage.shared }

    var body: some View {
        // 切り替えたら全部の文字を引き直す。
        let shown = language.displayLocale.languageTag
        List {
            ImasListSection {
                option(nil, title: String(localized: L10n.Mypage.languageDevice),
                       subtitle: String(localized: L10n.Mypage.languageDeviceNow(
                        language: DisplayLocale.displayName(of: DisplayLocale.languageTag(choosing: nil)))))
            }
            ImasListSection(footer: String(localized: L10n.Mypage.languageNote)) {
                ForEach(AppLanguage.options, id: \.self) { tag in
                    option(tag, title: DisplayLocale.nativeName(of: tag),
                           subtitle: tag == shown ? nil : DisplayLocale.displayName(of: tag))
                }
            }
        }
        .listStyle(.insetGrouped)
        .imasForm()
        .navigationTitle(String(localized: L10n.Mypage.languageTitle))
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            if let undo {
                ImasUndoBar(label: String(localized: L10n.Mypage.languageChanged(language: DisplayLocale.displayName(of: shown))),
                            actionTitle: undo.title) { choose(undo.choice, offersUndo: false) }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .trackScreen("language_settings")
    }

    private func option(_ tag: String?, title: String, subtitle: String?) -> some View {
        let isOn = language.choice == tag
        return Button { choose(tag, offersUndo: true) } label: {
            ImasRow(title: title, subtitle: subtitle,
                    trailing: .custom(AnyView(
                        Image(systemName: "checkmark").font(.imasCallout.weight(.bold)).foregroundStyle(DS.stamp)
                            .opacity(isOn ? 1 : 0).accessibilityHidden(true))),
                    density: .compact, titleRole: .rowLabel)
        }
        .buttonStyle(.imasRow)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityIdentifier("language.\(tag ?? "device")")
    }

    private func choose(_ tag: String?, offersUndo: Bool) {
        let before = (choice: language.choice, tag: DisplayLocale.current.languageTag)
        guard tag != before.choice else { return }
        let back = String(localized: L10n.Mypage.languageBack(language: DisplayLocale.displayName(of: before.tag)))
        language.choose(tag)
        withAnimation {
            // 見た目の言語が変わらない選び方 (端末も日本語のときの「日本語」など) では出さない。
            undo = offersUndo && DisplayLocale.current.languageTag != before.tag ? Undo(choice: before.choice, title: back) : nil
        }
    }
}
