package com.fugaif.imaslivedb.ui.share

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.IntentSender
import android.os.Build
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.platform.LocalContext
import androidx.core.content.ContextCompat
import androidx.core.content.IntentCompat

private const val ACTION_SHARE_TARGET_CHOSEN = "com.fugaif.imaslivedb.SHARE_TARGET_CHOSEN"

/**
 * 共有シートで X が選ばれたら [onX] を呼ぶ宛先。共有シートを開く関数の onChosen に渡す。
 *
 * Android が知らせるのは「どのアプリを選んだか」だけで、X の中で投稿したか・やめたかは分からない
 * (iOS は X の投稿画面でやめると呼ばれない)。画面を離れたら受け取りをやめる。
 */
@Composable
fun rememberXShareSender(enabled: Boolean, onX: () -> Unit): IntentSender? {
    if (!enabled) return null
    val context = LocalContext.current.applicationContext
    val currentOnX by rememberUpdatedState(onX)
    DisposableEffect(context) {
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) {
                val chosen = IntentCompat.getParcelableExtra(intent, Intent.EXTRA_CHOSEN_COMPONENT, ComponentName::class.java)
                if (SocialShare.isX(chosen?.packageName)) currentOnX()
            }
        }
        ContextCompat.registerReceiver(
            context, receiver, IntentFilter(ACTION_SHARE_TARGET_CHOSEN), ContextCompat.RECEIVER_NOT_EXPORTED
        )
        onDispose { context.unregisterReceiver(receiver) }
    }
    return remember(context) {
        // 選ばれたアプリは OS が後から書き足すので、書き換えられる形にする。宛先はこのアプリだけ。
        val mutable = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_MUTABLE else 0
        PendingIntent.getBroadcast(
            context, 0,
            Intent(ACTION_SHARE_TARGET_CHOSEN).setPackage(context.packageName),
            PendingIntent.FLAG_UPDATE_CURRENT or mutable
        ).intentSender
    }
}
