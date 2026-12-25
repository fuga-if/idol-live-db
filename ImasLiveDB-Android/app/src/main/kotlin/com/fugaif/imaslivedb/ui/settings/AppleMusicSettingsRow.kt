package com.fugaif.imaslivedb.ui.settings

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.MusicNote
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.platform.LocalContext
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.player.AppleMusicState
import com.fugaif.imaslivedb.ui.designsystem.ImasNavRow

/**
 * 設定の「Apple Music」。サインインの入口と、いまフル尺で鳴らせるか。
 *
 * 曲の行の再生ボタンは、未サインインならサインインを出さずに試聴へ落とす
 * ([com.fugaif.imaslivedb.player.SongRowPlayback])。歌詞を開かないとサインインに気付けなかったので、ここにも置く。
 * iOS は端末の Apple Music を使うので、同じ欄で許可の状態を出す (`AppleMusicSettingsRow.swift`)。
 */
@Composable
fun AppleMusicSettingsRow() {
    val playback = AppModule.from(LocalContext.current).lyricsPlayback
    val state by playback.appleMusicState.collectAsState()
    when (state) {
        AppleMusicState.READY -> ImasNavRow(
            title = L10n.Mypage.appleMusicSignedIn.resolve(),
            subtitle = L10n.Mypage.appleMusicSignedInNote.resolve(),
            icon = Icons.Filled.MusicNote,
            showsChevron = false,
        )
        AppleMusicState.SIGNED_OUT -> ImasNavRow(
            title = L10n.Mypage.appleMusicSignIn.resolve(),
            subtitle = L10n.Mypage.appleMusicSignInNote.resolve(),
            icon = Icons.Filled.MusicNote,
            onClick = playback::signIn,
        )
        AppleMusicState.SIGNING_IN -> ImasNavRow(
            title = L10n.Mypage.appleMusicSigningIn.resolve(),
            subtitle = L10n.Mypage.appleMusicSigningInNote.resolve(),
            icon = Icons.Filled.MusicNote,
            onClick = playback::signIn,
        )
        AppleMusicState.UNAVAILABLE -> ImasNavRow(
            title = L10n.Mypage.appleMusicUnavailable.resolve(),
            subtitle = L10n.Mypage.appleMusicUnavailableNote.resolve(),
            icon = Icons.Filled.MusicNote,
            showsChevron = false,
        )
    }
}
