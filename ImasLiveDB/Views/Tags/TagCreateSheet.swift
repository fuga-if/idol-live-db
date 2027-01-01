import SwiftUI

/// タグの作成先プール。曲タグ (tags)・アイドルタグ (idol_tag_master)・ユニットタグ
/// (unit_tag_master) は別マスタなので、UI は共通のままこのフラグで作成 API・カテゴリ候補だけ切り替える。
enum TagDomain {
    case song
    case idol
    case unit
}

/// タグカテゴリの候補。ドメインごとに語彙が異なる (曲=ムード/シーン等、アイドル=性格/魅力等) ので
/// tags/idol_tag_master/unit_tag_master 分離にあわせてここも分ける。
/// 語と並びはコアの vocabulary。
enum TagCategoryOptions {
    static var song: [(value: String, label: String)] { pairs(Vocab.table.songTagCategories) }
    static var idol: [(value: String, label: String)] { pairs(Vocab.table.idolTagCategories) }
    static var unit: [(value: String, label: String)] { pairs(Vocab.table.unitTagCategories) }

    private static func pairs(_ terms: [VocabularyTerm]) -> [(value: String, label: String)] {
        terms.map { ($0.value, $0.label) }
    }

    /// カテゴリの生値 → 言葉。語彙に無い値は生値のまま (消さずに出す)。
    static func label(for value: String, in domain: TagDomain) -> String {
        options(for: domain).first { $0.value == value }?.label ?? value
    }

    static func options(for domain: TagDomain) -> [(value: String, label: String)] {
        switch domain {
        case .song: return song
        case .idol: return idol
        case .unit: return unit
        }
    }
}

struct TagCreateSheet: View {
    @Environment(\.dismiss) private var dismiss
    var domain: TagDomain = .song
    var onCreated: ((CommunityTag) -> Void)?
    /// 呼び出し側で入力済みのタグ名を引き継ぐ (タグ追加シートの検索語など)。
    var initialName: String = ""

    @State private var name = ""
    @State private var description = ""
    @State private var selectedCategory = ""
    @State private var selectedColor = ""
    @State private var isCreating = false
    @State private var errorMessage: String?

    private var isNameValid: Bool { InputLimits.isAcceptable(.tagName, name) }

    var body: some View {
        NavigationStack {
            ImasFormPage {
                ImasFormCard {
                    ImasFormField(label: String(localized: L10n.Tags.formName), imprint: "NAME") {
                        VStack(alignment: .trailing, spacing: DS.Space.gapTight) {
                            TextField(String(localized: L10n.Tags.formNamePrompt), text: $name)
                                .autocorrectionDisabled()
                                .onAppear { if name.isEmpty { name = initialName } }
                                .onChange(of: name) { _, new in
                                    let clamped = InputLimits.clamp(.tagName, new)
                                    if clamped != new { name = clamped }
                                }
                            Text(InputLimits.displayCounter(.tagName, name))
                                .font(.imasCaption.monospacedDigit())
                                .foregroundStyle((!isNameValid && !name.isEmpty) ? DS.danger : DS.ink3)
                        }
                    }
                    ImasFormField(label: String(localized: L10n.Tags.formDescription), imprint: "DESCRIPTION", systemImage: "text.alignleft") {
                        VStack(alignment: .trailing, spacing: DS.Space.gapTight) {
                            TextField(String(localized: L10n.Tags.formDescriptionPrompt), text: $description, axis: .vertical)
                                .font(.imasBody)
                                .lineLimit(2...5)
                                .onChange(of: description) { _, new in
                                    let clamped = InputLimits.clamp(.tagDescription, new)
                                    if clamped != new { description = clamped }
                                }
                            Text(InputLimits.displayCounter(.tagDescription, description))
                                .font(.imasCaption.monospacedDigit())
                                .foregroundStyle(DS.ink3)
                        }
                    }
                    ImasFormField(label: String(localized: L10n.Tags.formCategory), imprint: "CATEGORY") {
                        ImasChipFlow {
                            categoryChip(value: "", label: Vocab.table.tagCategoryNoneLabel)
                            ForEach(TagCategoryOptions.options(for: domain), id: \.value) { cat in
                                categoryChip(value: cat.value, label: cat.label)
                            }
                        }
                    }
                    ImasFormField(label: String(localized: L10n.Tags.formColor), imprint: "COLOR") {
                        ImasColorPicker(selectedHex: $selectedColor)
                    }
                }

                if let errorMessage {
                    ImasNotice(kind: .error, message: errorMessage)
                }
            }
            .navigationTitle(String(localized: L10n.Tags.createTitle))
            .navigationBarTitleDisplayMode(.inline)
            .trackScreen("tag_create")
            .imasSheetToolbar(.edit(canSave: isNameValid && !isCreating, onCancel: { dismiss() }, onSave: {
                // タップ直後に同期的にガードを立てる (SongTagPicker.apply と同じ理由)。
                guard !isCreating else { return }
                AppAnalytics.tap("tag_create.submit")
                isCreating = true
                Task { await create() }
            }))
        }
    }

    // MARK: - Pieces

    private func categoryChip(value: String, label: String) -> some View {
        ImasFilterChip(text: label, isSelected: selectedCategory == value) {
            selectedCategory = value
        }
    }

    private func create() async {
        isCreating = true
        defer { isCreating = false }
        errorMessage = nil
        do {
            let trimmedName = name.trimmingCharacters(in: .whitespaces)
            let desc = description.isEmpty ? nil : description
            let cat = selectedCategory.isEmpty ? nil : selectedCategory
            let color = selectedColor.isEmpty ? nil : selectedColor
            let tag: CommunityTag
            let writing = AppContainer.shared.communityTagWriting
            switch domain {
            case .song:
                tag = try await writing.createTag(name: trimmedName, description: desc, category: cat, color: color)
            case .idol:
                tag = try await writing.createIdolTag(name: trimmedName, description: desc, category: cat, color: color)
            case .unit:
                tag = try await writing.createUnitTag(name: trimmedName, description: desc, category: cat, color: color)
            }
            onCreated?(tag)
            dismiss()
        } catch let error as CommunityAPIError {
            if case .rateLimited = error {
                errorMessage = String(localized: L10n.Tags.createLimit)
            } else {
                errorMessage = error.errorDescription ?? String(localized: L10n.Tags.createFailed)
            }
        } catch {
            errorMessage = String(localized: L10n.Tags.createFailedReason(reason: error.localizedDescription))
        }
    }
}
