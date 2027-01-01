package com.fugaif.imaslivedb.ui.designsystem

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.height
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.assertIsFocused
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.requestFocus
import androidx.compose.ui.unit.dp
import com.fugaif.imaslivedb.ui.theme.ImasLiveDBTheme
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

/**
 * [ImasFormPage] の「指で引いたらキーボードを閉じる」が、欄にフォーカスしたときの送り (bringIntoView) では
 * 働かないこと。送りも NestedScrollSource.UserInput で流れてくるので、見分けないとフォーカスが外れる。
 *
 * 題材は 2.12.0 の Android のお題の作成 (見本と種類・カテゴリの下に下がった題の欄に打てない、2026-12-12 の報告)。
 */
@RunWith(RobolectricTestRunner::class)
@Config(qualifiers = "ja-w400dp-h800dp")
class ImasFormPageKeyboardTest {
    @get:Rule
    val compose = createComposeRule()

    @Test
    fun focusingFieldBelowTheFoldKeepsFocus() {
        val scroll = androidx.compose.foundation.ScrollState(0)
        compose.setContent {
            ImasLiveDBTheme {
                Box(Modifier.height(300.dp)) {
                    ImasFormPage(scrollState = scroll) {
                        Spacer(Modifier.height(1200.dp))
                        ImasFormCard {
                            var title by remember { mutableStateOf("") }
                            ImasFormTextField(label = "タイトル", text = title, onTextChange = { title = it })
                        }
                    }
                }
            }
        }

        compose.onNodeWithContentDescription("タイトル").requestFocus()
        compose.waitForIdle()

        // 欄が見える所まで送られたうえで、フォーカスが残っている。
        assertTrue("scroll=${scroll.value}", scroll.value > 0)
        compose.onNodeWithContentDescription("タイトル").assertIsFocused()
    }
}
