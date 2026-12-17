package com.fugaif.imaslivedb.data.applink

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.browser.customtabs.CustomTabsClient
import androidx.browser.customtabs.CustomTabsIntent

/**
 * アプリで開けなかった公開サイトのページを、ブラウザで開く (iOS の `SafariSheet` と対)。
 *
 * 公開サイトのページは App Links でこのアプリが受けるので、ふつうに VIEW の Intent を投げると
 * またアプリに戻ってくる。ブラウザのパッケージを名指しして、アプリと行き来し続けないようにする。
 */
object WebPageFallback {
    fun open(context: Context, url: String) {
        val uri = Uri.parse(url)
        val browser = CustomTabsClient.getPackageName(context, emptyList())
        if (browser != null) {
            val tab = CustomTabsIntent.Builder().setShowTitle(true).build()
            tab.intent.setPackage(browser)
            if (context !is android.app.Activity) tab.intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            runCatching { tab.launchUrl(context, uri) }.onSuccess { return }
        }
        // Custom Tabs を持つブラウザが無い端末は、既定のブラウザを選んで渡す。
        val intent = Intent(Intent.ACTION_VIEW, uri).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        // setSelector は戻り値が無い (Unit) ので連ねずに置く。
        intent.selector = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_APP_BROWSER)
        try {
            context.startActivity(intent)
        } catch (_: ActivityNotFoundException) {
            // ブラウザが 1 つも無い端末。開けるものが無いので何もしない。
        }
    }
}
