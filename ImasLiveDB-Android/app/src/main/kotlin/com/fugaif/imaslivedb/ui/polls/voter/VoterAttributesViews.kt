package com.fugaif.imaslivedb.ui.polls.voter

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.CalendarMonth
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.filled.Star
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import com.fugaif.imaslivedb.data.local.VoterAttributesStore
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.ui.designsystem.ImasFormBackdrop
import com.fugaif.imaslivedb.ui.designsystem.ImasListSection
import com.fugaif.imaslivedb.ui.designsystem.ImasMenuRow
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbar
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbarKind
import com.fugaif.imaslivedb.ui.designsystem.ImasToggleRow
import com.fugaif.imaslivedb.ui.theme.DS
import java.util.Calendar
import uniffi.imas_core.VoterAttributes
import uniffi.imas_core.ageBandOptions
import uniffi.imas_core.careerYearOptions
import uniffi.imas_core.voterAttributesSettled
import uniffi.imas_core.voterGenderOptions

/**
 * 投票に添える属性の欄 (性別・年代・P歴・担当ブランドを添えるか)。アカウントの画面とはじめての投票のシートで同じものを使う。
 * 選択肢の並びと文言はコア (`voterGenderOptions` / `ageBandOptions` / `careerYearOptions`)。iOS `VoterAttributesFields`。
 */
@Composable
fun VoterAttributesFields(attributes: VoterAttributes, onChange: (VoterAttributes) -> Unit) {
    val genders = remember { voterGenderOptions() }
    val ages = remember { ageBandOptions() }
    val careers = remember { careerYearOptions(Calendar.getInstance().get(Calendar.YEAR).toUInt()) }
    ImasListSection(
        L10n.Polls.voterSection.resolve(),
        footer = L10n.Polls.voterFooter.resolve()
    ) {
        ImasMenuRow(
            title = L10n.Polls.voterGender.resolve(), icon = Icons.Filled.Person,
            options = genders.indices.toList(),
            selection = genders.indexOfFirst { it.value == attributes.gender }.coerceAtLeast(0),
            onSelect = { onChange(attributes.copy(gender = genders[it].value)) },
            label = { genders[it].label }
        )
        ImasMenuRow(
            title = L10n.Polls.voterAge.resolve(), icon = Icons.Filled.CalendarMonth,
            options = ages.indices.toList(),
            selection = ages.indexOfFirst { it.value == attributes.age }.coerceAtLeast(0),
            onSelect = { onChange(attributes.copy(age = ages[it].value)) },
            label = { ages[it].label }
        )
        ImasMenuRow(
            title = L10n.Polls.voterCareer.resolve(), icon = Icons.Filled.Star,
            options = careers.indices.toList(),
            selection = careers.indexOfFirst { it.value == attributes.careerStartYear }.coerceAtLeast(0),
            onSelect = { onChange(attributes.copy(careerStartYear = careers[it].value)) },
            label = { careers[it].label }
        )
        ImasToggleRow(
            title = L10n.Polls.voterShareBrands.resolve(), subtitle = L10n.Polls.voterShareBrandsNote.resolve(),
            icon = Icons.Filled.Favorite,
            isOn = attributes.shareBrands,
            onCheckedChange = { onChange(attributes.copy(shareBrands = it)) }
        )
    }
}

/** 設定 → アカウント → 投票に添える属性。動かすたびにアカウントへ保存する (設定の画面の決まり)。 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun VoterAttributesSettingsScreen(onBack: () -> Unit) {
    val context = LocalContext.current
    val saved by VoterAttributesStore.attributes(context).collectAsState()
    LaunchedEffect(Unit) { VoterAttributesStore.ensureLoaded(context) }
    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(L10n.Polls.voterTitle.resolve()) },
                navigationIcon = {
                    IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = L10n.Common.actionBack.resolve()) }
                }
            )
        }
    ) { padding ->
        ImasFormBackdrop(Modifier.fillMaxSize().padding(padding)) {
            Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(bottom = DS.Space.section)) {
                VoterAttributesFields(attributes = saved, onChange = { next ->
                    VoterAttributesStore.save(context, voterAttributesSettled(saved, next, true))
                })
            }
        }
    }
}

/**
 * はじめての投票で 1 度だけ聞くシート (「あとで / 記録する」)。iOS `VoterAttributesPromptSheet`。
 * どちらで閉じても (下に引いて閉じても) 聞いたことにして (以後は聞かない)、呼び出し側の投票を続ける ([onFinish])。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun VoterAttributesPromptSheet(onFinish: () -> Unit) {
    val context = LocalContext.current
    val saved = remember { VoterAttributesStore.current(context) }
    var draft by remember { mutableStateOf(saved) }
    fun finish(record: Boolean) {
        VoterAttributesStore.save(context, voterAttributesSettled(saved, draft, record))
        onFinish()
    }
    ModalBottomSheet(
        onDismissRequest = { finish(record = false) },
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = DS.bg
    ) {
        ImasFormBackdrop {
            Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(bottom = DS.Space.section)) {
                ImasSheetToolbar(
                    kind = ImasSheetToolbarKind.Prompt(onLater = { finish(record = false) }, onRecord = { finish(record = true) }),
                    title = L10n.Polls.voterTitle.resolve()
                )
                VoterAttributesFields(attributes = draft, onChange = { draft = it })
            }
        }
    }
}
