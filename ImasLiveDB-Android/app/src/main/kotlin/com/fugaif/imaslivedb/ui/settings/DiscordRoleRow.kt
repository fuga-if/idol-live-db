package com.fugaif.imaslivedb.ui.settings

import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalUriHandler
import com.fugaif.imaslivedb.data.community.DiscordLinkService
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.ui.designsystem.ImasErrorAlert
import com.fugaif.imaslivedb.ui.designsystem.ImasNavRow
import kotlinx.coroutines.launch

/**
 * 編集の協力者に Discord のロールを渡す行 (「自分」の画面のアカウント。iOS `DiscordRoleRow`)。
 * セッションで本人を確かめるのでログイン中だけ置く。Worker から 1 回限りの認可 URL をもらってブラウザで開く
 * (ロール付与の結果は Worker のページが出すので、ここは開くところまで)。
 */
@Composable
internal fun DiscordRoleRow() {
    val context = LocalContext.current
    val service = remember { AppModule.from(context).discordLinkService }
    val uriHandler = LocalUriHandler.current
    val scope = rememberCoroutineScope()
    var isLinking by remember { mutableStateOf(false) }
    var errorMessage by remember { mutableStateOf<String?>(null) }

    ImasNavRow(
        title = if (isLinking) L10n.Produce.discordLinking.resolve() else L10n.Produce.discordLink.resolve(),
        subtitle = L10n.Produce.discordLinkDetail.resolve(),
        showsChevron = false
    ) {
        if (isLinking) return@ImasNavRow
        isLinking = true
        scope.launch {
            try {
                val url = service.authorizeUrl()
                runCatching { uriHandler.openUri(url) }
            } catch (e: DiscordLinkService.LinkException) {
                errorMessage = e.message
            } finally {
                isLinking = false
            }
        }
    }
    ImasErrorAlert(message = errorMessage, onDismiss = { errorMessage = null }, title = L10n.Produce.discordLinkFailed.resolve())
}
