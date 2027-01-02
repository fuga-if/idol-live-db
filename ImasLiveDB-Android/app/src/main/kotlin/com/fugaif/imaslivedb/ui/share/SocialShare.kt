package com.fugaif.imaslivedb.ui.share

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.IntentSender
import android.graphics.BitmapFactory
import android.net.Uri
import android.util.Log
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.Send
import androidx.compose.material.icons.filled.Share
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.fugaif.imaslivedb.data.model.Brand
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.ui.designsystem.ImasIconButton
import com.fugaif.imaslivedb.ui.designsystem.ImasIconButtonStyle
import com.fugaif.imaslivedb.ui.theme.DS
import uniffi.imas_core.BrandShortName
import uniffi.imas_core.SharePayload
import uniffi.imas_core.sharePayloadPlainText
import uniffi.imas_core.sharePayloadXPostUrl
import uniffi.imas_core.sharePollInvitePayload
import uniffi.imas_core.sharePollScopeNote
import uniffi.imas_core.sharePollVotesPayload
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import uniffi.imas_core.sharePollImageUrl
import java.net.HttpURLConnection
import java.net.URL
import java.util.TimeZone

// =============================================================================
// テキストシェア (X 投稿 / 標準シェアシート)。
//
// 文面と URL (本文・着地先・X の投稿画面の URL・シェアシートに渡す本文) はコア
// (share_text) が作る (iOS と同じ文面)。ここは Android のシェアシートと X の起動だけ。
// =============================================================================

object SocialShare {
    /** X アプリのパッケージ名。 */
    private const val X_PACKAGE = "com.twitter.android"

    /** 共有シートで選ばれたアプリが X か。 */
    fun isX(packageName: String?): Boolean = packageName == X_PACKAGE

    /**
     * X の投稿画面を開く。X アプリへ本文を直接渡し (ログイン中のアカウントで投稿できる)、
     * アプリが無いときだけブラウザの投稿画面へ落とす。intent URL を先に開くとブラウザに着地しうる。
     */
    fun postToX(context: Context, payload: SharePayload) {
        val app = Intent(Intent.ACTION_SEND).apply {
            type = "text/plain"
            putExtra(Intent.EXTRA_TEXT, sharePayloadPlainText(payload))
            setPackage(X_PACKAGE)
        }
        try {
            context.startActivity(app)
        } catch (e: ActivityNotFoundException) {
            context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(sharePayloadXPostUrl(payload))))
        }
    }

    /** 標準シェアシートで本文 + URL を渡す。 */
    fun shareSheet(context: Context, payload: SharePayload) = shareText(context, sharePayloadPlainText(payload))

    /** お題の共有画像 (サーバが描く縦長の PNG) の URL。 */
    fun pollImageUrl(pollId: String): String = sharePollImageUrl(pollId)

    /**
     * サーバが描いた画像を取ってきて、本文と一緒に標準シェアシートへ渡す (お題の誘い)。
     * 取れなかったとき (圏外・タイムアウト・200 以外) は本文だけで開く。
     */
    suspend fun shareSheetWithRemoteImage(context: Context, payload: SharePayload, imageUrl: String) {
        val text = sharePayloadPlainText(payload)
        val bitmap = withContext(Dispatchers.IO) {
            runCatching {
                val conn = (URL(imageUrl).openConnection() as HttpURLConnection).apply {
                    connectTimeout = IMAGE_TIMEOUT_MS
                    readTimeout = IMAGE_TIMEOUT_MS
                }
                try {
                    if (conn.responseCode != 200) null
                    else conn.inputStream.use { BitmapFactory.decodeStream(it) }
                } finally {
                    conn.disconnect()
                }
            }.onFailure { Log.w(TAG, "share_image_fetch_failed", it) }.getOrNull()
        }
        if (bitmap == null || !ShareCardFiles.share(context, bitmap, "poll_invite", text)) {
            shareText(context, text)
        }
    }

    private const val IMAGE_TIMEOUT_MS = 8_000
    private const val TAG = "social_share"

    /** 標準シェアシートで本文だけを渡す (文面をコアが作り終えているもの)。[onChosen] は [rememberXShareSender]。 */
    fun shareText(context: Context, text: String, onChosen: IntentSender? = null) {
        val intent = Intent(Intent.ACTION_SEND).apply {
            type = "text/plain"
            putExtra(Intent.EXTRA_TEXT, text)
        }
        context.startActivity(Intent.createChooser(intent, null, onChosen))
    }
}

/** 投票系のシェアの材料をコアに渡す口。一覧と詳細で同じ文面・同じリンクになる。 */
object ShareMessage {
    /**
     * お題そのもののシェア。開催中は誘い (締切つき)、終了後は結果が出たことの知らせ (文面はコア)。
     * 締切を「何月何日」に直すための端末の TZ のずれは、締切の時点のものを渡す (iOS と同じ)。
     * [description] はお題を立てた人の説明文で、題の下に添える (無ければ null)。
     * [scopeNote] はブランド限定のお題の注釈 ([pollScopeNote]) で、終了後の文面の後ろに付く。
     */
    fun pollInvitePayload(
        id: String,
        title: String,
        description: String?,
        endsAtMs: Long?,
        isActive: Boolean,
        scopeNote: String? = null
    ): SharePayload {
        // 締切が未知の値 (Long.MAX_VALUE) は「締切なし」として渡す。
        val endsAt = endsAtMs?.takeIf { it != Long.MAX_VALUE }
        val tzOffsetSeconds = TimeZone.getDefault().getOffset(endsAt ?: System.currentTimeMillis()) / 1000
        return sharePollInvitePayload(id, title, description, endsAt, isActive, tzOffsetSeconds, scopeNote)
    }

    /**
     * ブランド限定のお題のシェア文の後ろに付ける注釈 (「シャイニーカラーズ限定」「学マス以外」)。言い方はコア。
     * [scopeBrandIds] はブランド限定のお題の候補ブランド (それ以外のお題は空)、[brands] は全ブランド。
     */
    fun pollScopeNote(title: String, scopeBrandIds: List<String>, brands: List<Brand>): String? =
        sharePollScopeNote(title, scopeBrandIds, brands.sortedBy { it.sortOrder }.map { BrandShortName(it.id, it.shortName) })

    /** みんなの投票で「〇〇に投票しました！」。 */
    fun pollVotesPayload(pollId: String, pollTitle: String, entityNames: List<String>): SharePayload =
        sharePollVotesPayload(pollId, pollTitle, entityNames)
}

/**
 * 「X にポスト」/「その他でシェア」のドロップダウンを開くトリガー。
 * iOS の `SocialShareMenu<MenuLabel>` と同じく、開閉の配線はここ 1 箇所に持ち、
 * 見た目 (アイコン/チップ) だけ呼び出し側が差し替える。
 */
@Composable
fun SocialShareMenu(
    payload: SharePayload,
    /** あれば「その他でシェア」でこの画像を本文に添える (お題の誘い)。 */
    imageUrl: String? = null,
    /** X/その他の上に足す項目 (例: 結果を画像でシェア)。受け取った close でメニューを閉じる。 */
    leadingItems: @Composable ColumnScope.(close: () -> Unit) -> Unit = {},
    trigger: @Composable (onClick: () -> Unit) -> Unit
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var expanded by remember { mutableStateOf(false) }
    Box {
        trigger { expanded = true }
        DropdownMenu(expanded = expanded, onDismissRequest = { expanded = false }) {
            leadingItems { expanded = false }
            DropdownMenuItem(
                text = { Text(L10n.Events.sharePostToX.resolve()) },
                leadingIcon = { Icon(Icons.AutoMirrored.Filled.Send, contentDescription = null) },
                onClick = {
                    expanded = false
                    SocialShare.postToX(context, payload)
                }
            )
            DropdownMenuItem(
                text = { Text(L10n.Events.shareOther.resolve()) },
                leadingIcon = { Icon(Icons.Filled.Share, contentDescription = null) },
                onClick = {
                    expanded = false
                    if (imageUrl == null) SocialShare.shareSheet(context, payload)
                    else scope.launch { SocialShare.shareSheetWithRemoteImage(context, payload, imageUrl) }
                }
            )
        }
    }
}

/** アイコンボタン版のトリガー (ツールバー・カード右上用)。 */
@Composable
fun SocialShareIconButton(
    payload: SharePayload,
    contentDescription: String = L10n.Events.shareButtonA11y.resolve(),
    style: ImasIconButtonStyle = ImasIconButtonStyle.PLAIN,
    imageUrl: String? = null,
    leadingItems: @Composable ColumnScope.(close: () -> Unit) -> Unit = {}
) {
    SocialShareMenu(payload, imageUrl, leadingItems) { onClick ->
        ImasIconButton(icon = Icons.Filled.Share, label = contentDescription, onClick = onClick, style = style)
    }
}

/** チップ (淡い塗りのカプセル) 版のトリガー。行末に置く投票シェア用。 */
@Composable
fun SocialShareChip(
    title: String,
    payload: SharePayload,
    accent: Color = DS.pick,
    /** X/その他の上に足す項目 (例: 画像でシェア)。 */
    leadingItems: @Composable ColumnScope.(close: () -> Unit) -> Unit = {}
) {
    SocialShareMenu(payload, leadingItems = leadingItems) { onClick ->
        Row(
            verticalAlignment = Alignment.CenterVertically,
            modifier = Modifier
                .clip(RoundedCornerShape(50))
                .background(accent.copy(alpha = 0.12f))
                .clickable(onClick = onClick)
                .padding(horizontal = 12.dp, vertical = 7.dp)
        ) {
            Icon(Icons.Filled.Share, contentDescription = null, tint = accent, modifier = Modifier.size(14.dp))
            Text(
                title,
                fontSize = 13.sp,
                fontWeight = FontWeight.SemiBold,
                color = accent,
                modifier = Modifier.padding(start = 5.dp)
            )
        }
    }
}
