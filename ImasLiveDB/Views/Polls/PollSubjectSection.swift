import SwiftUI

/// 主役の詳細 (アイドル・ユニット・曲・ライブ・公演) に置く「このお題」の区画。
///
/// その実体が主役のお題を開催中→終了の順に並べ (`GET /polls/subjects?status=all`)、見出しの右の「＋ お題」で
/// 主役を入れた状態の作成シートを開く。行を押すとお題の詳細をシートで開く。
struct PollSubjectSection: View {
    /// 引く主役 (ライブはライブ自身と各公演)。先頭が「作る」で入れる主役。
    let subjects: [PollSubject]
    var title: String = String(localized: L10n.Polls.subjectTitle)
    /// 作るときの種類の既定 (公演の披露で作るなど)。nil なら作る画面の既定。
    var createTarget: PollTargetType? = nil

    @Environment(AppDatabase.self) private var database
    @State private var polls: [Poll] = []
    @State private var didLoad = false
    @State private var openPoll: PollLink?
    @State private var showCreate = false
    @State private var showLogin = false

    private struct PollLink: Identifiable { let id: String }

    var body: some View {
        ImasSection(title, count: polls.isEmpty ? nil : String(localized: L10n.Polls.subjectCount(count: polls.count)), style: .large,
                    actionTitle: String(localized: L10n.Polls.subjectActionCreate), actionSystemImage: "plus", onAction: {
                        AppAnalytics.tap("poll_subject.create")
                        if AuthService.shared.isSignedIn { showCreate = true } else { showLogin = true }
                    }) {
            if !didLoad {
                ImasInlineLoading()
            } else if polls.isEmpty {
                ImasEmptyState(.empty, title: String(localized: L10n.Polls.subjectEmptyTitle),
                               message: String(localized: L10n.Polls.subjectEmptyMessage))
            } else {
                ImasCardList {
                    ForEach(polls) { poll in
                        if poll.id != polls.first?.id { ImasRowDivider(inset: DS.sp5) }
                        Button {
                            AppAnalytics.tap("poll_subject.open")
                            openPoll = PollLink(id: poll.id)
                        } label: {
                            PollRowView(poll: poll)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .task(id: subjects.map(\.queryKey).joined(separator: ",")) { await load() }
        .sheet(item: $openPoll, onDismiss: { Task { await load() } }) { link in
            NavigationStack {
                PollDetailView(pollId: link.id)
                    .environment(database)
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            ImasToolbarButton(systemImage: "xmark", label: String(localized: L10n.Common.actionClose)) { openPoll = nil }
                        }
                    }
            }
        }
        .sheet(isPresented: $showCreate) {
            PollCreateSheet(initialSubject: subjects.first, initialTarget: createTarget) { _ in
                Task { await load() }
            }
            .environment(database)
        }
        .sheet(isPresented: $showLogin) {
            LoginToEditSheet(onSignedIn: { showCreate = true })
        }
    }

    private func load() async {
        defer { didLoad = true }
        polls = (try? await AppContainer.shared.communityVoting.pollsBySubjects(
            keys: subjects.map(\.queryKey), includeEnded: true))?
            .filter { pollListShows(reportedByMe: $0.reportedByMe == true) } ?? []
    }
}
