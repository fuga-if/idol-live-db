package com.fugaif.imaslivedb.ui.settings

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.KeyboardArrowDown
import androidx.compose.material.icons.filled.KeyboardArrowUp
import androidx.compose.material.icons.filled.Remove
import androidx.compose.material.icons.filled.Restore
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import com.fugaif.imaslivedb.ui.designsystem.ImasActionRow
import com.fugaif.imaslivedb.ui.designsystem.ImasIconTileTone
import com.fugaif.imaslivedb.ui.designsystem.ImasListSection
import com.fugaif.imaslivedb.ui.designsystem.ImasRow
import com.fugaif.imaslivedb.ui.designsystem.ImasRowDensity
import com.fugaif.imaslivedb.ui.designsystem.ImasRowLeading
import com.fugaif.imaslivedb.ui.designsystem.ImasRowTrailing
import com.fugaif.imaslivedb.ui.navigation.icon
import com.fugaif.imaslivedb.ui.theme.AppPreferences
import com.fugaif.imaslivedb.ui.theme.DS
import uniffi.imas_core.AppDestination
import uniffi.imas_core.maxTabBarCount
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.platform.LocalContext
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.ui.navigation.displayLabel
import uniffi.imas_core.normalizeTabBarKeys
import uniffi.imas_core.tabBarChoices

/**
 * 設定の「タブバー」(iOS `TabBarSettingsView`)。載せる画面を選び、↑↓ で並べ替える。
 * 整え方 (プロデュースは必ず載る・上限・出せない行き先を落とす) はコア。
 */
@Composable
fun TabBarSettingsSection() {
    // チャットは ChatGPT とつないだ人にだけ選べる (出すかどうかはコア)。
    val chatState by AppModule.from(LocalContext.current).chatGptPlanService.state.collectAsState()
    val chatConnected = chatState.canUsePlan
    val choices = remember(chatConnected) { tabBarChoices(lyricsAvailable = com.fugaif.imaslivedb.data.lyrics.LyricsFeature.isAvailable, chatConnected = chatConnected) }
    val max = remember { maxTabBarCount().toInt() }
    val tabs = normalizeTabBarKeys(lyricsAvailable = com.fugaif.imaslivedb.data.lyrics.LyricsFeature.isAvailable, chatConnected = chatConnected, tabKeys = AppPreferences.tabBarKeys)
    fun save(keys: List<String>) =
        AppPreferences.setTabBarKeys(normalizeTabBarKeys(lyricsAvailable = com.fugaif.imaslivedb.data.lyrics.LyricsFeature.isAvailable, chatConnected = chatConnected, tabKeys = keys))
    fun item(key: String) = choices.firstOrNull { it.analyticsKey == key }

    Column {
        ImasListSection(
            L10n.AppShell.tabBarTitle.resolve(),
            count = "${tabs.size} / $max",
            footer = L10n.AppShell.tabBarFooterProduce.resolve()
        ) {
            tabs.forEachIndexed { index, key ->
                val nav = item(key) ?: return@forEachIndexed
                val label = nav.destination.displayLabel.resolve()
                ImasRow(
                    title = label,
                    leading = ImasRowLeading.Icon(nav.destination.icon, tone = ImasIconTileTone.NEUTRAL),
                    density = ImasRowDensity.COMPACT,
                    trailing = ImasRowTrailing.Custom {
                        Row {
                            IconButton(onClick = { save(tabs.toMutableList().apply { add(index - 1, removeAt(index)) }) }, enabled = index > 0) {
                                Icon(Icons.Filled.KeyboardArrowUp, contentDescription = L10n.AppShell.tabBarMoveLeftA11y(name = label).resolve(), tint = DS.ink2)
                            }
                            IconButton(onClick = { save(tabs.toMutableList().apply { add(index + 1, removeAt(index)) }) }, enabled = index < tabs.lastIndex) {
                                Icon(Icons.Filled.KeyboardArrowDown, contentDescription = L10n.AppShell.tabBarMoveRightA11y(name = label).resolve(), tint = DS.ink2)
                            }
                            if (nav.destination != AppDestination.PRODUCE) {
                                IconButton(onClick = { save(tabs - key) }) {
                                    Icon(Icons.Filled.Remove, contentDescription = L10n.AppShell.tabBarRemoveA11y(name = label).resolve(), tint = DS.danger)
                                }
                            }
                        }
                    }
                )
            }
        }

        val rest = choices.filter { it.analyticsKey !in tabs }
        if (rest.isNotEmpty()) {
            val full = tabs.size >= max
            ImasListSection(
                L10n.AppShell.tabBarAddable.resolve(),
                footer = if (full) L10n.AppShell.tabBarFull(max = max).resolve() else null
            ) {
                rest.forEach { nav ->
                    val label = nav.destination.displayLabel.resolve()
                    ImasRow(
                        title = label,
                        modifier = Modifier.alpha(if (full) 0.45f else 1f),
                        leading = ImasRowLeading.Icon(nav.destination.icon, tone = ImasIconTileTone.NEUTRAL),
                        density = ImasRowDensity.COMPACT,
                        trailing = ImasRowTrailing.Custom {
                            IconButton(onClick = { save(tabs + nav.analyticsKey) }, enabled = !full) {
                                Icon(Icons.Filled.Add, contentDescription = L10n.AppShell.tabBarAddA11y(name = label).resolve(), tint = DS.ink2)
                            }
                        }
                    )
                }
            }
        }

        ImasListSection {
            ImasActionRow(title = L10n.AppShell.tabBarReset.resolve(), onClick = { AppPreferences.setTabBarKeys(emptyList()) }, icon = Icons.Filled.Restore)
        }
    }
}
