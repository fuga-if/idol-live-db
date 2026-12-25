import os
import PhotosUI
import SwiftUI

/// 歌詞を投稿するシート。CD の歌詞カードなどの一次ソースを見て入力した歌詞を送る。
///
/// 歌詞の無い曲なら送るとすぐ公開され、運営があとから確認する (`LyricSubmissionAPI`)。
/// 投稿ガイドラインに同意しないと送れない。入力元は書かせない (規約で縛る)。
/// 本文の整え方・上限・注意はコア (`lyricSubmissionCheck`) が決める。
struct LyricSubmissionSheet: View {
    let song: Song

    @Environment(\.dismiss) private var dismiss

    /// 入力は `LyricSubmissionDrafts` に置く (画面が組み直されても消えないように)。
    @State private var drafts = LyricSubmissionDrafts.shared
    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var confirmDiscard = false
    /// 送れたあとの知らせ (公開したか、直しの提案として預かったか)。
    @State private var sentMessage: String?
    @State private var showGuide = false
    @State private var showLineScanner = false
    @State private var photoPicks: [PhotosPickerItem] = []
    @State private var isReading = false
    @State private var ocrMessage: String?

    private var text: String { drafts.draft(for: song.id).text }
    private var agreed: Bool { drafts.draft(for: song.id).agreed }
    private var textBinding: Binding<String> {
        Binding(get: { drafts.draft(for: song.id).text },
                set: { new in drafts.setText(song.id, new) })
    }
    private var agreedBinding: Binding<Bool> {
        Binding(get: { drafts.draft(for: song.id).agreed },
                set: { new in drafts.update(song.id) { $0.agreed = new } })
    }

    private var rubies: [RubyMark] { drafts.draft(for: song.id).rubies }
    /// 送る形の本文 (読み仮名を記法で入れたもの)。画面には出さない。
    private var markup: String { lyricRubyJoin(plain: text, marks: rubies) }

    private var check: LyricSubmissionCheck {
        lyricSubmissionCheck(text: markup, agreedToGuideline: agreed)
    }

    private var isDirty: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            ImasFormPage {
                ImasFormCard {
                    ImasFormField(label: String(localized: L10n.Songs.song), imprint: "SONG", systemImage: "music.note") {
                        VStack(alignment: .leading, spacing: DS.Space.gapTight) {
                            Text(song.title)
                            if let singer = song.singerLabel, !singer.isEmpty {
                                Text(singer).font(.imasFootnote).foregroundStyle(DS.ink2)
                            }
                        }
                    }
                }

                ImasFormCard {
                    ImasFormLink(label: String(localized: L10n.Songs.lyricGuideline), imprint: "GUIDE", systemImage: "book",
                                 value: String(localized: L10n.Songs.lyricGuidelineDetail)) { showGuide = true }
                }

                ImasFormCard {
                    LyricsRubyEditor(text: textBinding) { start, end, reading in
                        let songId = song.id
                        if let mark = lyricRubyMarkAt(plain: text, start: UInt32(start), end: UInt32(end), reading: reading) {
                            drafts.update(songId) { $0.rubies.append(mark) }
                        }
                    }
                }
                rubySection
                ocrButtons
                issueNotes
                previewSection

                ImasFormCard {
                    ImasFormToggle(label: String(localized: L10n.Songs.lyricConfirm), imprint: "CHECK", title: String(localized: L10n.Songs.lyricConfirmLabel),
                                   isOn: agreedBinding)
                }

                Text(String(localized: L10n.Songs.lyricSubmitFooter))
                    .font(.imasFootnote)
                    .foregroundStyle(DS.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .navigationTitle(String(localized: L10n.Songs.lyricSubmitTitle))
            .navigationDestination(isPresented: $showGuide) { LyricSubmissionGuideView() }
            .navigationBarTitleDisplayMode(.inline)
            .imasSheetToolbar(.submit(
                canSubmit: check.canSubmit && !isSaving,
                isSubmitting: isSaving,
                onCancel: { isDirty ? (confirmDiscard = true) : dismiss() },
                onSubmit: { AppAnalytics.tap("lyric_submission.submit"); Task { await submit() } }
            ))
            .imasSavingOverlay(isSaving || isReading, label: isReading ? String(localized: L10n.Songs.lyricScanning) : String(localized: L10n.Common.statusSending))
            .onChange(of: photoPicks) { _, picks in
                guard !picks.isEmpty else { return }
                Task {
                    let images = await LyricsCardOCR.images(from: picks)
                    photoPicks = []
                    await read(images)
                }
            }
            .imasErrorAlert(String(localized: L10n.Songs.lyricScanFailed), message: $ocrMessage)
            .fullScreenCover(isPresented: $showLineScanner) {
                LyricLineScannerView { scanned in
                    let songId = song.id
                    drafts.setText(songId, lyricOcrAppend(draft: drafts.draft(for: songId).text, recognized: scanned))
                }
            }
            .imasErrorAlert(String(localized: L10n.Common.errorSendFailed), message: $errorMessage)
            .imasDiscardConfirmation(isPresented: $confirmDiscard) { drafts.clear(song.id); dismiss() }
            .interactiveDismissDisabled(isDirty)
            .alert(String(localized: L10n.Songs.lyricSent), isPresented: Binding(get: { sentMessage != nil }, set: { if !$0 { sentMessage = nil } })) {
                Button("OK") { dismiss() }
            } message: {
                Text(sentMessage ?? "")
            }
        }
        .trackScreen("lyric_submission")
    }

    /// 歌詞カードの読み取り。映った歌詞を押した順に、塊の中は改行・塊の間は空行で入れる
    /// (行の区切りを歌詞カードどおりに取り込める)。写真・スクリーンショットからも読める。
    /// 読んだ文字は入力欄に足すだけで、本人が見直してから送る。
    @ViewBuilder
    private var ocrButtons: some View {
        VStack(alignment: .leading, spacing: DS.Space.gapTight) {
            if LyricLineScannerView.isAvailable {
                Button {
                    AppAnalytics.tap("lyric_submission.line_scanner")
                    showLineScanner = true
                } label: {
                    Label(String(localized: L10n.Songs.lyricScanCamera), systemImage: "text.viewfinder")
                }
                .buttonStyle(.imas(.secondary, fillsWidth: true))
            }
            PhotosPicker(selection: $photoPicks, maxSelectionCount: 10, matching: .images) {
                Label(String(localized: L10n.Songs.lyricScanPhoto), systemImage: "photo.on.rectangle")
            }
            .buttonStyle(.imas(.secondary, fillsWidth: true))
            ImasStepList(steps: lyricOcrSteps(tapScanner: LyricLineScannerView.isAvailable)
                .map { .init(title: $0.title, detail: $0.detail) })
                .padding(.top, DS.Space.gapTight)
            Text(String(localized: L10n.Songs.lyricScanPrivacy))
                .font(.imasFootnote)
                .foregroundStyle(DS.ink3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .disabled(isSaving || isReading)
    }

    /// 写真の文字を読み、入力欄に足す。
    private func read(_ images: [UIImage]) async {
        guard !images.isEmpty else { return }
        isReading = true
        defer { isReading = false }
        let recognized = await LyricsCardOCR.read(images).text
        if recognized.isEmpty {
            ocrMessage = String(localized: L10n.Songs.lyricScanFailedHint)
        } else {
            let songId = song.id
            drafts.setText(songId, lyricOcrAppend(draft: drafts.draft(for: songId).text, recognized: recognized))
        }
    }

    /// 付けた読み仮名の一覧 (外せる)。記法は見せない。
    @ViewBuilder
    private var rubySection: some View {
        if !rubies.isEmpty {
            ImasFormCard {
                ImasFormField(label: String(localized: L10n.Songs.lyricRuby), imprint: "RUBY", systemImage: "character.textbox") {
                    VStack(alignment: .leading, spacing: DS.Space.gapTight) {
                        ForEach(Array(rubies.enumerated()), id: \.offset) { index, mark in
                            HStack(spacing: DS.Space.gap) {
                                Text("\(mark.base) → \(mark.reading)")
                                if !lyricRubyMarkFound(plain: text, mark: mark) {
                                    Text(String(localized: L10n.Songs.lyricRubyMissing))
                                        .font(.imasFootnote.weight(.semibold))
                                        .foregroundStyle(DS.danger)
                                }
                                Spacer(minLength: DS.Space.gap)
                                ImasIconButton(systemImage: "xmark", label: String(localized: L10n.Songs.lyricRubyRemoveA11y(text: mark.base)), size: .small) {
                                    let songId = song.id
                                    drafts.update(songId) { d in
                                        if d.rubies.indices.contains(index) { d.rubies.remove(at: index) }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    /// 送ったときの見た目の見本。全行を大きめの字で出し、写真から読んだ字の見間違いを送る前に見つけてもらう。
    @ViewBuilder
    private var previewSection: some View {
        if isDirty {
            ImasFormCard {
                ImasFormField(label: String(localized: L10n.Songs.lyricPreview), imprint: "PREVIEW", systemImage: "eye") {
                    VStack(alignment: .leading, spacing: DS.Space.note) {
                        ImasRubyPreview(text: markup)
                        Text(String(localized: L10n.Songs.lyricScanCheck))
                            .font(.imasFootnote)
                            .foregroundStyle(DS.ink3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    /// 行数・文字数と、コアが出した注意。送信を止める注意は朱で出す。
    private var issueNotes: some View {
        let check = check
        return VStack(alignment: .leading, spacing: DS.Space.gapTight) {
            if check.lineCount > 0 {
                Text(String(localized: L10n.Songs.lyricSize(lines: Int(check.lineCount), chars: Int(check.charCount), max: Int(lyricSubmissionMaxChars()))))
                    .font(.imasFootnote)
                    .foregroundStyle(DS.ink3)
            }
            ForEach(Array(check.issues.enumerated()), id: \.offset) { _, issue in
                if issue != .empty {
                    Text(lyricSubmissionIssueMessage(issue: issue))
                        .font(.imasFootnote.weight(.semibold))
                        .foregroundStyle(lyricSubmissionIssueBlocks(issue: issue) ? DS.danger : DS.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                    if case .rubyLikeLines = issue {
                        Button(String(localized: L10n.Songs.lyricRemoveLine)) {
                            AppAnalytics.tap("lyric_submission.remove_ruby_lines")
                            drafts.update(song.id) {
                                $0.text = lyricRemoveLines(text: $0.text, indices: lyricRubyLikeLines(text: $0.text))
                            }
                        }
                        .buttonStyle(.imas(.secondary, size: .small))
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func submit() async {
        let check = check
        guard check.canSubmit else { return }
        isSaving = true
        defer { isSaving = false }
        do {
            let published = try await LyricSubmissionAPI.shared.submit(songId: song.id, text: check.normalized)
            drafts.clear(song.id)
            Logger.database.notice("lyric_submitted song=\(song.id, privacy: .public)")
            sentMessage = published
                ? String(localized: L10n.Songs.lyricPublished)
                : String(localized: L10n.Songs.lyricProposed)
        } catch {
            errorMessage = String(localized: L10n.Common.errorTryLater(reason: error.localizedDescription))
        }
    }
}

/// 歌詞の入力欄と「選んだ字に読み仮名を付ける」。字を選んで下のボタンか、選んだときに出るメニューの「ルビ」から付ける。
/// 本文は書き換えず、選んだ範囲 (スカラーの位置) と読みを `onAdd` で返す。読み仮名は本文と分けて持つ。
private struct LyricsRubyEditor: View {
    @Binding var text: String
    let onAdd: (Int, Int, String) -> Void
    @State private var selection: Range<Int>?
    @State private var pending: Range<Int>?
    @State private var reading = ""

    var body: some View {
        ImasFormSelectableTextArea(label: String(localized: L10n.Songs.lyrics), imprint: "LYRICS", systemImage: "text.quote",
                                   text: $text, selection: $selection,
                                   prompt: String(localized: L10n.Songs.lyricPlaceholder),
                                   selectionActions: [
                                       ImasTextSelectionAction(title: String(localized: L10n.Songs.lyricRubyShort), systemImage: "character.textbox") { range in
                                           AppAnalytics.tap("lyric_submission.add_ruby_menu")
                                           ask(range)
                                       },
                                   ])
        ImasFormField(label: String(localized: L10n.Songs.lyricRubyAdd), imprint: "RUBY", systemImage: "character.textbox") {
            Button {
                AppAnalytics.tap("lyric_submission.add_ruby")
                if let selection { ask(selection) }
            } label: {
                Label(selection == nil ? String(localized: L10n.Songs.lyricRubySelectFirst) : String(localized: L10n.Songs.lyricRubyAddSelected), systemImage: "plus")
            }
            .buttonStyle(.imas(.secondary, size: .small))
            .disabled(selection == nil)
        }
        .alert(String(localized: L10n.Songs.lyricRuby), isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } })) {
            TextField(String(localized: L10n.Songs.lyricRubyPrompt), text: $reading)
            Button(String(localized: L10n.Songs.lyricRubyApply)) {
                if let range = pending { onAdd(range.lowerBound, range.upperBound, reading) }
                pending = nil
                selection = nil
            }
            Button(String(localized: L10n.Common.actionCancel), role: .cancel) { pending = nil }
        } message: {
            Text(String(localized: L10n.Songs.lyricRubyFooter))
        }
    }

    private func ask(_ range: Range<Int>) {
        reading = ""
        pending = range
    }
}
