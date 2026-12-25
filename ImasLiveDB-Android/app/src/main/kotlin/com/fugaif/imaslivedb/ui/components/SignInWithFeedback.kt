package com.fugaif.imaslivedb.ui.components

import android.content.Context
import android.content.ContextWrapper
import android.widget.Toast
import androidx.activity.ComponentActivity
import androidx.credentials.exceptions.GetCredentialCancellationException
import androidx.lifecycle.lifecycleScope
import com.fugaif.imaslivedb.data.auth.AuthService
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.text
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch

/**
 * ログインして、失敗したら一言出す。ボタンから呼ぶ口はこれだけにする。
 *
 * [AuthService.signIn] は失敗を Result で返すだけなので、呼び元が捨てると
 * 「押しても何も起きない」になる (本番署名の鍵が Google 側に無いときなど)。
 * アカウント選択を自分で閉じたときは失敗ではないので黙る。
 */
suspend fun AuthService.signInWithFeedback(activityContext: Context) {
    signIn(activityContext).onFailure { e ->
        if (e is GetCredentialCancellationException) return@onFailure
        Toast.makeText(activityContext, L10n.Components.loginFailed.text(), Toast.LENGTH_LONG).show()
    }
}

/**
 * 押したらすぐ閉じる場所 (横メニュー・ダイアログ) からログインを始める口。
 *
 * その場所の `rememberCoroutineScope()` で始めると、閉じて画面から外れた時点でログインが
 * 取り消され、アカウント選択のシートが出る前に止まる (押しても何も起きない)。
 * Activity が生きている間は続くスコープで走らせる。
 */
fun AuthService.launchSignIn(activityContext: Context) {
    val scope = activityContext.findComponentActivity()?.lifecycleScope
        ?: AppModule.from(activityContext).appScope
    // 失敗の一言 (Toast) はメインスレッドで出す。
    scope.launch(Dispatchers.Main) { signInWithFeedback(activityContext) }
}

private tailrec fun Context.findComponentActivity(): ComponentActivity? = when (this) {
    is ComponentActivity -> this
    is ContextWrapper -> baseContext.findComponentActivity()
    else -> null
}
