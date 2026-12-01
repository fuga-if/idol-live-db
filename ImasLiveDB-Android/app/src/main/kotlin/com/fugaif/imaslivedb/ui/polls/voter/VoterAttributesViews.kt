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
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import com.fugaif.imaslivedb.data.local.VoterAttributesStore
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
import uniffi.imas_core.voterGenderOptions

/**
 * 投票に添える属性の欄 (性別・年代・P歴・担当ブランドを添えるか)。設定の画面とはじめての投票のシートで同じものを使う。
 * 選択肢の並びと文言はコア (`voterGenderOptions` / `ageBandOptions` / `careerYearOptions`)。iOS `VoterAttributesFields`。
 *
 * @param ageOnly 年代の見直しで開いたときは年代だけ出す。
 */
@Composable
fun VoterAttributesFields(attributes: VoterAttributes, onChange: (VoterAttributes) -> Unit, ageOnly: Boolean = false) {
    val genders = remember { voterGenderOptions() }
    val ages = remember { ageBandOptions() }
    val careers = remember { careerYearOptions(Calendar.getInstance().get(Calendar.YEAR).toUInt()) }
    ImasListSection(
        "あなたについて",
        footer = if (ageOnly) "年代は 1 年に 1 度だけ確かめます。"
        else "どれも答えなくても投票できます。締切のあとに「女性P の 1 位」「P歴 10 年以上の 1 位」のように分けた結果が出ます。10 人に満たない区分は出しません。"
    ) {
        if (!ageOnly) {
            ImasMenuRow(
                title = "性別", icon = Icons.Filled.Person,
                options = genders.indices.toList(),
                selection = genders.indexOfFirst { it.value == attributes.gender }.coerceAtLeast(0),
                onSelect = { onChange(attributes.copy(gender = genders[it].value)) },
                label = { genders[it].label }
            )
        }
        ImasMenuRow(
            title = "年代", icon = Icons.Filled.CalendarMonth,
            options = ages.indices.toList(),
            selection = ages.indexOfFirst { it.value == attributes.age }.coerceAtLeast(0),
            onSelect = { onChange(attributes.copy(age = ages[it].value)) },
            label = { ages[it].label }
        )
        if (!ageOnly) {
            ImasMenuRow(
                title = "Pになった年", icon = Icons.Filled.Star,
                options = careers.indices.toList(),
                selection = careers.indexOfFirst { it.value == attributes.careerStartYear }.coerceAtLeast(0),
                onSelect = { onChange(attributes.copy(careerStartYear = careers[it].value)) },
                label = { careers[it].label }
            )
            ImasToggleRow(
                title = "担当ブランドを添える", subtitle = "設定の担当ブランドのメインを添えます",
                icon = Icons.Filled.Favorite,
                isOn = attributes.shareBrands,
                onCheckedChange = { onChange(attributes.copy(shareBrands = it)) }
            )
        }
    }
}

/** 設定 → 投票に添える属性。動かしたらその場で保存する (設定の画面の決まり)。 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun VoterAttributesSettingsScreen(onBack: () -> Unit) {
    val context = LocalContext.current
    val saved by VoterAttributesStore.attributes(context).collectAsState()
    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text("投票に添える属性") },
                navigationIcon = {
                    IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = "戻る") }
                }
            )
        }
    ) { padding ->
        ImasFormBackdrop(Modifier.fillMaxSize().padding(padding)) {
            Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(bottom = DS.Space.section)) {
                VoterAttributesFields(attributes = saved, onChange = { next ->
                    VoterAttributesStore.save(context, voterAttributesAfterEdit(saved, next, System.currentTimeMillis() / 1000))
                })
            }
        }
    }
}

/**
 * 設定で動かしたあとの保存する値。聞いたことにして (`prompted`)、年代を答え直したらそこから 1 年は聞かない。
 * iOS `VoterAttributesSettingsView` の onChange と同じ。
 */
internal fun voterAttributesAfterEdit(before: VoterAttributes, next: VoterAttributes, nowEpoch: Long): VoterAttributes {
    var out = next.copy(prompted = true)
    if (next.age != before.age) {
        out = out.copy(ageConfirmedEpoch = if (next.age == null) null else nowEpoch)
    }
    return out
}

/**
 * 「記録する」「あとで」を押したあとに保存する値。どちらで閉じても聞いたことにする。年代があれば確かめた時刻を今にする。
 * iOS `VoterAttributesPromptSheet.finish` と同じ。
 */
internal fun voterAttributesAfterPrompt(saved: VoterAttributes, draft: VoterAttributes, record: Boolean, nowEpoch: Long): VoterAttributes {
    var next = (if (record) draft else saved).copy(prompted = true)
    if (next.age != null) next = next.copy(ageConfirmedEpoch = nowEpoch)
    return next
}

/**
 * はじめての投票 (と、年代の見直し) で 1 度だけ聞くシート (「あとで / 記録する」)。
 * どちらで閉じても (下に引いて閉じても) 聞いたことにして、呼び出し側の投票を続ける ([onFinish])。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun VoterAttributesPromptSheet(ageReview: Boolean, onFinish: () -> Unit) {
    val context = LocalContext.current
    val saved = remember { VoterAttributesStore.current(context) }
    var draft by remember { mutableStateOf(saved) }
    fun finish(record: Boolean) {
        VoterAttributesStore.save(context, voterAttributesAfterPrompt(saved, draft, record, System.currentTimeMillis() / 1000))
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
                    title = if (ageReview) "年代の確認" else "投票に添える属性"
                )
                VoterAttributesFields(attributes = draft, onChange = { draft = it }, ageOnly = ageReview)
            }
        }
    }
}
