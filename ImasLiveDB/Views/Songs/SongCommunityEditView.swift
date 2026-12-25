import os
import SwiftUI

// MARK: - Sheet 駆動ターゲット (新規 / 既存編集)

/// 参考動画の投稿・編集シートを `.sheet(item:)` で駆動するための識別子。
/// `.create` は新規投稿、`.edit(model)` は既存編集。`Identifiable` 準拠で sheet を出す。
enum SongCommunityEditTarget<Model: Identifiable>: Identifiable where Model.ID == String {
    case create
    case edit(Model)

    var id: String {
        switch self {
        case .create: return "create"
        case .edit(let m): return "edit_\(m.id)"
        }
    }

    var editing: Model? {
        if case .edit(let m) = self { return m }
        return nil
    }
}

// MARK: - SongVideo (参考動画) 編集 / 投稿フォーム
//
// 確定契約 §4: 参考動画 (SongVideo) をオープン編集に復活する。
// 旧 YouTubeReferenceFormView は削除済みなので、EditService 経由の
// 軽量フォームを新設する。ログイン済み全ユーザーが投稿/編集できる (DetailSheet から導線)。
//
// サーバ (master_validators.ts FIELD_RULES) と厳密一致させるフィールド (CKRecordMapper 既存名):
//   SongVideo : songId(required), youtubeUrl(required, YouTube URL), videoTitle(任意 max300),
//               note(任意 max1000)
// recordName 採番はサーバ (create で省略 → ytref_<uuid>)。createdAt はサーバ権威。

/// 参考動画 (YouTube) 投稿 / 編集フォーム。
struct VideoEditView: View {
    let songId: String
    let mode: EditMode<SongVideo>
    var onSaved: () -> Void = {}

    @Environment(AppDatabase.self) private var database
    @Environment(\.dismiss) private var dismiss

    @State private var youtubeUrl: String
    @State private var videoTitle: String
    @State private var note: String
    @State private var isSaving = false
    @State private var errorMessage: String?

    /// 下書き保持: バックグラウンド/終了されても新規投稿の入力を失わない (songId 照合で復元)。
    @SceneStorage("draft.songVideo.create") private var draftStore: String = ""

    private static let maxTitle = 300
    private static let maxNote = 1000

    init(songId: String, onSaved: @escaping () -> Void = {}) {
        self.songId = songId
        self.mode = .create
        self.onSaved = onSaved
        _youtubeUrl = State(initialValue: "")
        _videoTitle = State(initialValue: "")
        _note = State(initialValue: "")
    }

    init(video: SongVideo, onSaved: @escaping () -> Void = {}) {
        self.songId = video.songId
        self.mode = .update(original: video)
        self.onSaved = onSaved
        _youtubeUrl = State(initialValue: video.youtubeUrl)
        _videoTitle = State(initialValue: video.videoTitle ?? "")
        _note = State(initialValue: video.note ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                ImasListSection(String(localized: L10n.Songs.videoUrl), footer: String(localized: L10n.Songs.videoUrlFooter)) {
                    ImasTextFieldRow(title: "YouTube URL", text: $youtubeUrl, keyboard: .URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }

                ImasListSection(String(localized: L10n.Songs.note), footer: String(localized: L10n.Songs.videoNoteFooter(count: note.count, max: Self.maxNote))) {
                    ImasTextFieldRow(title: String(localized: L10n.Songs.videoTitle), text: $videoTitle, prompt: String(localized: L10n.Common.optional))
                    ImasTextAreaRow(text: $note, prompt: String(localized: L10n.Songs.videoNote), limit: Self.maxNote)
                }
            }
            .imasForm()
            .navigationTitle(mode.isCreate ? String(localized: L10n.Songs.videoPost) : String(localized: L10n.Songs.videoEdit))
            .navigationBarTitleDisplayMode(.inline)
            .imasSheetToolbar(.edit(
                canSave: !isSaving && isValid,
                onCancel: { clearDraft(); dismiss() },
                onSave: { AppAnalytics.tap("video_edit.save"); Task { await save() } }
            ))
            .imasSavingOverlay(isSaving, label: String(localized: L10n.Common.statusSaving))
            .imasErrorAlert(String(localized: L10n.Common.errorTitle), message: $errorMessage)
            .trackScreen("video_edit")
        }
        .onAppear { restoreDraft() }
        .onChange(of: youtubeUrl) { persistDraft() }
        .onChange(of: videoTitle) { persistDraft() }
        .onChange(of: note) { persistDraft() }
    }

    // MARK: - Draft 退避 (新規投稿のみ)

    private struct Draft: Codable {
        var songId: String; var youtubeUrl: String; var videoTitle: String; var note: String
    }

    private func persistDraft() {
        guard mode.isCreate else { return }
        let draft = Draft(songId: songId, youtubeUrl: youtubeUrl, videoTitle: videoTitle, note: note)
        if let data = try? JSONEncoder().encode(draft) {
            draftStore = String(decoding: data, as: UTF8.self)
        }
    }

    private func restoreDraft() {
        guard mode.isCreate, !draftStore.isEmpty,
              let data = draftStore.data(using: .utf8),
              let draft = try? JSONDecoder().decode(Draft.self, from: data),
              draft.songId == songId else { return }
        if youtubeUrl.isEmpty { youtubeUrl = draft.youtubeUrl }
        if videoTitle.isEmpty { videoTitle = draft.videoTitle }
        if note.isEmpty { note = draft.note }
    }

    private func clearDraft() { draftStore = "" }

    private var trimmedUrl: String { youtubeUrl.trimmingCharacters(in: .whitespaces) }
    private var trimmedTitle: String { videoTitle.trimmingCharacters(in: .whitespaces) }
    private var trimmedNote: String { note.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var isValid: Bool {
        Self.isYouTubeURL(trimmedUrl)
            && trimmedTitle.count <= Self.maxTitle
            && trimmedNote.count <= Self.maxNote
    }

    /// 投稿してよい YouTube の URL か (判定はコアの `youtube_is_upload_url`)。
    static func isYouTubeURL(_ s: String) -> Bool {
        youtubeIsUploadUrl(url: s)
    }

    private func save() async {
        guard Self.isYouTubeURL(trimmedUrl) else {
            errorMessage = String(localized: L10n.Songs.videoNeedUrl)
            return
        }
        guard trimmedTitle.count <= Self.maxTitle else {
            errorMessage = String(localized: L10n.Songs.videoTitleTooLong(max: Self.maxTitle))
            return
        }
        guard trimmedNote.count <= Self.maxNote else {
            errorMessage = String(localized: L10n.Songs.videoNoteTooLong(max: Self.maxNote))
            return
        }

        // 保存ボタンが無効になる前の連打で 2 本目の保存が走らないように (create だとサーバに 2 件できる)。
        guard !isSaving else { return }
        isSaving = true
        defer { isSaving = false }

        var fields: [String: AnyEncodable] = [
            "songId": AnyEncodable(songId),
            "youtubeUrl": AnyEncodable(trimmedUrl),
        ]
        // update はサーバ側マージ (未送信 = 現状維持)。空にした場合は null 明示送信でクリア。
        fields["videoTitle"] = AnyEncodable.clearable(trimmedTitle, original: mode.original?.videoTitle)
        fields["note"] = AnyEncodable.clearable(trimmedNote, original: mode.original?.note)

        let op = EditService.EditOperation(
            op: mode.isCreate ? .create : .update,
            recordType: "SongVideo",
            recordName: mode.original?.id,
            fields: fields
        )

        do {
            let resp = try await EditService.shared.submit(
                ops: [op],
                summary: mode.isCreate ? String(localized: L10n.Songs.videoAdd) : String(localized: L10n.Songs.videoEdit)
            )
            let resolvedId = resp.primaryRecordName(fallback: mode.original?.id)
                ?? "ytref_\(UUID().uuidString.lowercased())"
            let saved = SongVideo(
                id: resolvedId,
                songId: songId,
                youtubeUrl: trimmedUrl,
                videoTitle: trimmedTitle.isEmpty ? nil : trimmedTitle,
                note: trimmedNote.isEmpty ? nil : trimmedNote,
                createdAt: mode.original?.createdAt ?? ISO8601DateFormatter.shared.string(from: Date()),
                authorDisplayName: mode.original?.authorDisplayName ?? AuthService.shared.userName
            )
            try await AppContainer.shared.songWriting.upsertSongVideos([saved])
            Logger.database.notice("song_video_\(mode.isCreate ? "created" : "edited", privacy: .public)")
            clearDraft()
            onSaved()
            dismiss()
        } catch {
            errorMessage = friendlyEditError(error)
        }
    }
}

// MARK: - Shared helpers

/// EditService.submit の throw を日本語の短文へ変換する。
private func friendlyEditError(_ error: Error) -> String {
    switch error {
    case APIClientError.notAuthorized:
        return String(localized: L10n.Common.errorSessionExpired)
    case APIClientError.rateLimited:
        return String(localized: L10n.Common.errorTooManyPosts)
    default:
        return String(localized: L10n.Common.errorSaveFailed(reason: error.localizedDescription))
    }
}
