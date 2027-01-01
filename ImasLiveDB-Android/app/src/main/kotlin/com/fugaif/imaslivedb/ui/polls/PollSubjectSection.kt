package com.fugaif.imaslivedb.ui.polls

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.HowToVote
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.data.community.CommunityApi
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.ui.designsystem.ImasCardList
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyState
import com.fugaif.imaslivedb.ui.designsystem.ImasInlineLoading
import com.fugaif.imaslivedb.ui.designsystem.ImasRowPosition
import com.fugaif.imaslivedb.ui.designsystem.ImasSection
import com.fugaif.imaslivedb.ui.designsystem.ImasSectionHeaderStyle
import com.fugaif.imaslivedb.ui.designsystem.ImasSignInPrompt
import com.fugaif.imaslivedb.ui.theme.DS
import uniffi.imas_core.PollCardTarget
import uniffi.imas_core.pollListShows

/**
 * 主役の詳細 (アイドル・ユニット・曲・ライブ・公演) に置く「このお題」の区画。iOS `PollSubjectSection` の移植。
 *
 * その実体が主役のお題を開催中→終了の順に並べ (`GET /polls/subjects?status=all`)、見出しの右の「＋ お題」で
 * 主役を入れた状態の作成シートを開く。行を押すとお題の詳細を開く。
 *
 * @param subjects 引く主役 (ライブはライブ自身と各公演)。先頭が「作る」で入れる主役。
 * @param createTarget 作るときの種類の既定 (公演の披露で作るなど)。null なら作る画面の既定。
 */
@Composable
fun PollSubjectSection(
    subjects: List<CommunityApi.PollSubject>,
    onOpenPoll: (String) -> Unit,
    modifier: Modifier = Modifier,
    title: String = L10n.Polls.subjectTitle.resolve(),
    createTarget: PollCardTarget? = null
) {
    val context = LocalContext.current
    val module = remember { AppModule.from(context) }
    val authState by module.authService.state.collectAsState()
    var polls by remember { mutableStateOf<List<PollCard>>(emptyList()) }
    var didLoad by remember { mutableStateOf(false) }
    var showCreate by remember { mutableStateOf(false) }
    var needsSignIn by remember { mutableStateOf(false) }
    var reload by remember { mutableStateOf(0) }
    val resolver = remember { PollCandidateResolver(module) }

    LaunchedEffect(subjects.map { it.queryKey }, reload) {
        val found = runCatching { module.communityApi.pollsBySubjects(subjects.map { it.queryKey }, includeEnded = true) }.getOrNull()
        polls = found.orEmpty().filter { pollListShows(it.reportedByMe) }.map { PollCard(it, runCatching { it.topEntityId?.let { id -> resolver.resolve(listOf(id), it.target)[id]?.title } }.getOrNull()) }
        didLoad = true
    }

    ImasSection(
        title = title,
        modifier = modifier,
        count = if (polls.isEmpty()) null else L10n.Polls.subjectCount(count = polls.size).resolve(),
        style = ImasSectionHeaderStyle.LARGE,
        actionTitle = L10n.Polls.subjectActionCreate.resolve(),
        actionIcon = Icons.Filled.Add,
        onAction = { if (authState.isSignedIn) showCreate = true else needsSignIn = true }
    ) {
        Column {
            if (needsSignIn && !authState.isSignedIn) {
                ImasSignInPrompt(message = L10n.Polls.subjectSignIn.resolve(), modifier = Modifier.padding(bottom = DS.Space.gap))
            }
            if (!didLoad) {
                ImasInlineLoading()
            } else if (polls.isEmpty()) {
                ImasEmptyState(
                    Icons.Filled.HowToVote,
                    L10n.Polls.subjectEmptyTitle.resolve(),
                    L10n.Polls.subjectEmptyMessage.resolve()
                )
            } else {
                ImasCardList {
                    polls.forEachIndexed { index, card ->
                        PollRow(
                            card = card,
                            onClick = { onOpenPoll(card.poll.id) },
                            position = if (index == 0) ImasRowPosition.FIRST else ImasRowPosition.FOLLOWING,
                            showsShare = false
                        )
                    }
                }
            }
        }
    }

    if (showCreate) {
        PollCreateSheet(
            onDismiss = { showCreate = false },
            onCreated = { reload++ },
            initialSubject = subjects.firstOrNull(),
            initialTarget = createTarget
        )
    }
}
