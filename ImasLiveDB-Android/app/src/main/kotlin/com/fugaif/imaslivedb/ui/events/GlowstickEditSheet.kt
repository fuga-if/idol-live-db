package com.fugaif.imaslivedb.ui.events

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.runtime.Composable
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.ui.designsystem.ImasFormCard
import com.fugaif.imaslivedb.ui.designsystem.ImasFormField
import com.fugaif.imaslivedb.ui.designsystem.ImasFormPage
import com.fugaif.imaslivedb.ui.designsystem.ImasFullScreenDialog
import com.fugaif.imaslivedb.ui.designsystem.ImasMetric
import com.fugaif.imaslivedb.ui.designsystem.ImasNote
import com.fugaif.imaslivedb.ui.designsystem.ImasPenlightFill
import com.fugaif.imaslivedb.ui.designsystem.ImasPenlightStick
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbar
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbarKind
import com.fugaif.imaslivedb.ui.designsystem.ImasStepper
import com.fugaif.imaslivedb.ui.designsystem.PenlightLook
import com.fugaif.imaslivedb.ui.theme.DS
import uniffi.imas_core.GlowstickCount
import uniffi.imas_core.glowstickHeading
import uniffi.imas_core.glowstickKinds
import uniffi.imas_core.glowstickMaxPerKind

/**
 * セトリ 1 行で折ったサイリウムの本数を、色ごとに直すシート (iOS `GlowstickEditSheet`)。
 * 色の並び・呼び名・上限はコア。保存はまとめて ✓ で、変わった色だけ [onSave] に渡す。
 */
@Composable
fun GlowstickEditSheet(
    songTitle: String,
    current: List<GlowstickCount>,
    onSave: (Map<String, Int>) -> Unit,
    onDismiss: () -> Unit
) {
    val kinds = remember { glowstickKinds() }
    val maxCount = remember { glowstickMaxPerKind().toInt() }
    val initial = remember(current) { current.associate { it.kind.key to it.count.toInt() } }
    val counts = remember(current) { mutableStateMapOf<String, Int>().apply { putAll(initial) } }
    val changed = kinds.map { it.key }.filter { (counts[it] ?: 0) != (initial[it] ?: 0) }

    ImasFullScreenDialog(onDismissRequest = onDismiss) {
        Column {
            ImasSheetToolbar(
                ImasSheetToolbarKind.Edit(
                    canSave = changed.isNotEmpty(),
                    onCancel = onDismiss,
                    onSave = { onSave(changed.associateWith { counts[it] ?: 0 }) }
                ),
                title = glowstickHeading()
            )
            ImasFormPage {
                ImasFormCard {
                    kinds.forEach { kind ->
                        val value = counts[kind.key] ?: 0
                        ImasFormField(
                            label = kind.name,
                            imprint = kind.shortLabel.takeIf { label -> label.all { it.code < 128 } }
                        ) {
                            Row(
                                horizontalArrangement = Arrangement.spacedBy(DS.Space.gap),
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                ImasPenlightStick(ImasPenlightFill.Solid(PenlightLook.rgbColor(kind.rgb)), height = 22.dp)
                                Spacer(Modifier.weight(1f))
                                ImasMetric("$value", unit = L10n.Events.glowstickUnit.resolve(), emphasized = value > 0)
                                ImasStepper(kind.name, value, { counts[kind.key] = it }, 0..maxCount)
                            }
                        }
                    }
                }
                ImasNote(L10n.Events.glowstickFooter(title = songTitle).resolve())
            }
        }
    }
}
