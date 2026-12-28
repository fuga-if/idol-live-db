package com.fugaif.imaslivedb.ui.polls

import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.List
import androidx.compose.material.icons.filled.CalendarMonth
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.ConfirmationNumber
import androidx.compose.material.icons.filled.Groups
import androidx.compose.material.icons.filled.Mic
import androidx.compose.material.icons.filled.MusicNote
import androidx.compose.material.icons.filled.People
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.filled.Sell
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import uniffi.imas_core.PollCardTarget
import com.fugaif.imaslivedb.data.community.CommunityApi
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.ui.designsystem.ImasBadge
import com.fugaif.imaslivedb.ui.designsystem.ImasBadgeKind
import com.fugaif.imaslivedb.ui.theme.DS
import uniffi.imas_core.pollMyVoteBadge
import uniffi.imas_core.pollXPostedBadge

/** お題の候補スコープ (ブランド限定 / 指定候補) を示す小さな札。 `all` の時は何も出さない。 */
@Composable
fun ScopeBadge(detail: CommunityApi.PollDetail, modifier: Modifier = Modifier) =
    ScopeBadge(detail.candidateScope, detail.scopeBrandIds.size, detail.scopeEntityIds.size, modifier)

/** 一覧の行 (要約だけを持つ) 用。 */
@Composable
fun ScopeBadge(poll: CommunityApi.PollSummary, modifier: Modifier = Modifier) =
    ScopeBadge(poll.candidateScope, poll.scopeBrandIds.size, poll.scopeEntityIds.size, modifier)

@Composable
private fun ScopeBadge(scope: CommunityApi.PollCandidateScope, brandCount: Int, entityCount: Int, modifier: Modifier = Modifier) {
    val (icon, label) = when (scope) {
        CommunityApi.PollCandidateScope.ALL -> return
        CommunityApi.PollCandidateScope.BRAND ->
            Icons.Filled.Sell to if (brandCount <= 1) L10n.Polls.scopeBrand.resolve() else L10n.Polls.scopeBrands(count = brandCount).resolve()
        CommunityApi.PollCandidateScope.MANUAL ->
            Icons.AutoMirrored.Filled.List to L10n.Polls.scopeManual(count = entityCount).resolve()
    }
    ImasBadge(text = label, icon = icon, kind = ImasBadgeKind.NEUTRAL, modifier = modifier.padding(start = DS.Space.gapTight))
}


/**
 * 自分が入れたお題の札 (開催中は「投票済 2/3」、終了は「投票済」)。まだ入れていなければ何も出さない。
 * 票数はサインインして読んだ一覧にだけ入る (匿名は 0 = 投票できないので札なし)。文言はコア (`pollMyVoteBadge`)。
 * iOS PollRowView の先頭の札と対。
 */
@Composable
fun MyVoteBadge(poll: CommunityApi.PollSummary, modifier: Modifier = Modifier) {
    val text = pollMyVoteBadge(poll.myVoteCount.coerceAtLeast(0).toUInt(), poll.isActive) ?: return
    ImasBadge(text = text, icon = Icons.Filled.Check, kind = ImasBadgeKind.POSITIVE, modifier = modifier.padding(end = DS.Space.gap))
}

/** 結果を公式の X に投稿したお題の札 (「X投稿 12/28」)。日時は運営にだけ返るので、ほかの人には出ない。 */
@Composable
fun XPostedBadge(poll: CommunityApi.PollSummary, modifier: Modifier = Modifier) {
    val postedAtMs = poll.xPostedAtMs?.takeIf { !poll.isActive } ?: return
    ImasBadge(text = pollXPostedBadge(postedAtMs), kind = ImasBadgeKind.PLANNED, modifier = modifier.padding(end = DS.Space.gap))
}

/** 種類を表す記号 (作る画面の札・主役も 1 位も無い行の顔)。iOS `PollTargetType.systemImage`。 */
fun pollTargetIcon(target: PollCardTarget): ImageVector = when (target) {
    PollCardTarget.SONG -> Icons.Filled.MusicNote
    PollCardTarget.IDOL -> Icons.Filled.Person
    PollCardTarget.UNIT -> Icons.Filled.Groups
    PollCardTarget.PAIR -> Icons.Filled.People
    PollCardTarget.EVENT -> Icons.Filled.ConfirmationNumber
    PollCardTarget.SHOW -> Icons.Filled.CalendarMonth
    PollCardTarget.PERFORMANCE -> Icons.Filled.Mic
}
