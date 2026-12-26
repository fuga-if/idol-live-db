package com.fugaif.imaslivedb.ui.components

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import com.fugaif.imaslivedb.data.lyrics.JASRACLicense
import com.fugaif.imaslivedb.data.lyrics.NexToneLicense
import com.fugaif.imaslivedb.ui.theme.ImasText
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import com.fugaif.imaslivedb.ui.theme.DS

/** 原本のマークの下に、この Android 版の許諾番号を表示する。 */
@Composable
fun LyricsLicenseNotice() {
    Column(
        Modifier.fillMaxWidth().padding(vertical = DS.sp5),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(DS.sp2)
    ) {
        androidx.compose.foundation.Image(
            painter = androidx.compose.ui.res.painterResource(id = com.fugaif.imaslivedb.R.drawable.jasrac_mark),
            contentDescription = null,
            modifier = Modifier.height(28.dp).width(28.dp)
        )
        ImasText(JASRACLicense.NOTICE, ImasTextRole.META)
        androidx.compose.foundation.Image(
            painter = androidx.compose.ui.res.painterResource(id = com.fugaif.imaslivedb.R.drawable.nextone_mark),
            contentDescription = null,
            modifier = Modifier.height(28.dp).width(28.dp)
        )
        ImasText(NexToneLicense.NOTICE, ImasTextRole.META)
    }
}

/**
 * 情報画面に 1 件として出す掲示 (iOS `JASRACLicenseNotice(placement: .about)`)。
 * 許諾条件が「トップページ等の見やすい位置に表示」なので、歌詞の画面だけでなく設定の情報にも置く。
 * マークは各団体から届いた原本をそのまま使う (色を変えない・作り直さない)。
 */
@Composable
fun LyricsLicenseAboutNotice(modifier: Modifier = Modifier) {
    Column(
        modifier.fillMaxWidth().padding(horizontal = DS.Space.rowH, vertical = DS.Space.gap),
        verticalArrangement = Arrangement.spacedBy(DS.Space.gap)
    ) {
        listOf(
            com.fugaif.imaslivedb.R.drawable.jasrac_mark to JASRACLicense.NOTICE,
            com.fugaif.imaslivedb.R.drawable.nextone_mark to NexToneLicense.NOTICE
        ).forEach { (mark, notice) ->
            androidx.compose.foundation.layout.Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(DS.Space.card)
            ) {
                androidx.compose.foundation.Image(
                    painter = androidx.compose.ui.res.painterResource(id = mark),
                    contentDescription = null,
                    modifier = Modifier.height(40.dp).width(40.dp)
                )
                ImasText(notice, ImasTextRole.VALUE)
            }
        }
        ImasText("歌詞は JASRAC・NexTone の許諾を受けて掲載しています。", ImasTextRole.META)
    }
}
