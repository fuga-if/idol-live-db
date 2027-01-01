package com.fugaif.imaslivedb.ui.settings

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Language
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.withStyle
import com.fugaif.imaslivedb.ImasLiveDBApplication
import com.fugaif.imaslivedb.i18n.AppLanguage
import com.fugaif.imaslivedb.i18n.DisplayLocale
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.designsystem.ImasFormBackdrop
import com.fugaif.imaslivedb.ui.designsystem.ImasIconTileTone
import com.fugaif.imaslivedb.ui.designsystem.ImasListSection
import com.fugaif.imaslivedb.ui.designsystem.ImasRow
import com.fugaif.imaslivedb.ui.designsystem.ImasRowChevron
import com.fugaif.imaslivedb.ui.designsystem.ImasRowDensity
import com.fugaif.imaslivedb.ui.designsystem.ImasRowLeading
import com.fugaif.imaslivedb.ui.designsystem.ImasRowTrailing
import com.fugaif.imaslivedb.ui.designsystem.ImasUndoBar
import com.fugaif.imaslivedb.ui.producercard.findActivity
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import com.fugaif.imaslivedb.ui.theme.imasRowPress
import kotlinx.coroutines.launch

/** 設定の「言語」の行。読めない言語になっても見つけられるよう、地球の印と「Language」を添える。iOS `LanguageSettingsRow`。 */
@Composable
fun LanguageSettingsRow(onClick: () -> Unit) {
    val context = LocalContext.current
    val shown = DisplayLocale.of(context).languageTag
    val title = L10n.Mypage.languageTitle.resolve()
    val value = AppLanguage.choice(context)?.let(AppLanguage::nativeName) ?: L10n.Mypage.languageDeviceShort.resolve()
    val note = ImasTextRole.ROW_SUBTITLE.style
    val noteColor = DS.ink2
    val attributed: AnnotatedString? = if (shown == "en") null else buildAnnotatedString {
        append(title)
        withStyle(SpanStyle(color = noteColor, fontSize = note.fontSize, fontWeight = note.fontWeight)) { append(" Language") }
    }
    ImasRow(
        title = title,
        modifier = Modifier.imasRowPress(onClick = onClick),
        attributedTitle = attributed,
        leading = ImasRowLeading.Icon(Icons.Filled.Language, tone = ImasIconTileTone.SOLID),
        trailing = ImasRowTrailing.Custom {
            Row(horizontalArrangement = Arrangement.spacedBy(DS.Space.gap), verticalAlignment = Alignment.CenterVertically) {
                Text(value, style = ImasTextRole.VALUE.style, color = DS.ink2, maxLines = 1)
                ImasRowChevron()
            }
        },
        density = ImasRowDensity.COMPACT,
        titleLineLimit = 1,
        titleRole = ImasTextRole.ROW_LABEL
    )
}

/**
 * 表示言語を選ぶ画面。押すとその場でアプリ全体が切り替わり、同じ画面のまま前の言語に戻せる。iOS `LanguageSettingsView`。
 *
 * 切り替えると Activity が作り直されるので、戻すための値は [rememberSaveable] で持ち越す。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun LanguageSettingsScreen(onBack: () -> Unit) {
    val context = LocalContext.current
    val activity = context.findActivity()
    val scope = rememberCoroutineScope()
    val shown = DisplayLocale.of(context).languageTag
    val choice = AppLanguage.choice(context)
    val options = remember { AppLanguage.options(context) }
    var switching by remember { mutableStateOf(false) }
    // 切り替える前の選択 ("" は端末の設定) と、そのときの言語で書いた「〇〇に戻す」。今の言語が読めなくても戻せるように。
    var undoChoice by rememberSaveable { mutableStateOf<String?>(null) }
    var undoTitle by rememberSaveable { mutableStateOf("") }

    fun choose(tag: String?, offersUndo: Boolean) {
        if (switching || tag == choice) return
        switching = true
        val next = AppLanguage.languageTag(context, tag)
        // 見た目の言語が変わらない選び方 (端末も日本語のときの「日本語」など) では、戻す帯を出さない。
        undoTitle = L10n.Mypage.languageBack(language = AppLanguage.displayName(shown, shown)).text()
        undoChoice = if (offersUndo && next != shown) choice.orEmpty() else null
        scope.launch {
            (context.applicationContext as ImasLiveDBApplication).switchLanguage(tag)
            switching = false
            // Android 13 以上で言語が変わったときは OS が作り直す。同じ言語のままなら作り直しは要らない。
            if (AppLanguage.needsManualRecreate && next != shown) activity?.recreate()
        }
    }

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(L10n.Mypage.languageTitle.resolve()) },
                navigationIcon = {
                    IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = L10n.Common.actionBack.resolve()) }
                }
            )
        }
    ) { padding ->
        Box(Modifier.fillMaxSize().padding(padding)) {
            ImasFormBackdrop(Modifier.fillMaxSize()) {
                Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(bottom = DS.Space.section)) {
                    ImasListSection {
                        LanguageOptionRow(
                            title = L10n.Mypage.languageDevice.resolve(),
                            subtitle = L10n.Mypage.languageDeviceNow(
                                language = AppLanguage.displayName(AppLanguage.languageTag(context, null), shown)
                            ).resolve(),
                            isOn = choice == null
                        ) { choose(null, offersUndo = true) }
                    }
                    ImasListSection(footer = L10n.Mypage.languageNote.resolve()) {
                        options.forEach { tag ->
                            LanguageOptionRow(
                                title = AppLanguage.nativeName(tag),
                                subtitle = if (tag == shown) null else AppLanguage.displayName(tag, shown),
                                isOn = choice == tag
                            ) { choose(tag, offersUndo = true) }
                        }
                    }
                }
            }
            undoChoice?.takeIf { !switching }?.let { before ->
                Box(Modifier.align(Alignment.BottomCenter)) {
                    ImasUndoBar(
                        label = L10n.Mypage.languageChanged(language = AppLanguage.displayName(shown, shown)).resolve(),
                        onUndo = { choose(before.ifEmpty { null }, offersUndo = false) },
                        actionTitle = undoTitle
                    )
                }
            }
        }
    }
}

@Composable
private fun LanguageOptionRow(title: String, subtitle: String?, isOn: Boolean, onClick: () -> Unit) {
    ImasRow(
        title = title,
        modifier = Modifier.imasRowPress(onClick = onClick).semantics { selected = isOn },
        subtitle = subtitle,
        trailing = if (isOn) ImasRowTrailing.Custom { Icon(Icons.Filled.Check, contentDescription = null, tint = DS.stamp) } else ImasRowTrailing.None,
        density = ImasRowDensity.COMPACT,
        titleRole = ImasTextRole.ROW_LABEL
    )
}
