package com.fugaif.imaslivedb.ui.designsystem

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.material3.Icon
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.role
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasText
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import com.fugaif.imaslivedb.ui.theme.imasPress

/**
 * 検索の条件の札 (種類の小さな字 + 名前 + 小さな添え字 + ×)。押すと外す。
 * 楽曲一覧の検索欄の下に 1 段で並べる。iOS `ImasSearchChipBar` の 1 枚ぶん。
 */
@Composable
fun ImasConditionChip(kind: String, name: String, detail: String?, onRemove: () -> Unit) {
    val shape = RoundedCornerShape(DS.rControl(DS.Size.chip))
    val spoken = L10n.Design.conditionRemoveNameA11y(
        name = listOf(kind, name, detail.orEmpty()).filter { it.isNotEmpty() }.joinToString(" ")
    ).resolve()
    Row(
        modifier = Modifier
            .clearAndSetSemantics {
                contentDescription = spoken
                role = Role.Button
                onClick { onRemove(); true }
            }
            .imasPress(onClick = onRemove)
            .heightIn(min = DS.Size.chip)
            .background(DS.fill, shape)
            .padding(horizontal = 10.dp),
        horizontalArrangement = Arrangement.spacedBy(6.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        if (kind.isNotEmpty()) ImasText(kind, ImasTextRole.EYEBROW, color = DS.ink3)
        ImasText(name, ImasTextRole.ROW_LABEL, maxLines = 1)
        if (!detail.isNullOrEmpty()) ImasText(detail, ImasTextRole.META, color = DS.ink3)
        Icon(
            Icons.Filled.Close,
            contentDescription = null,
            tint = DS.ink2,
            modifier = Modifier.size(with(LocalDensity.current) { 11.sp.toDp() })
        )
    }
}
