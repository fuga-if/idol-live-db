package com.fugaif.imaslivedb.ui.games

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import com.fugaif.imaslivedb.data.gacha.GachaRepository
import com.fugaif.imaslivedb.data.model.ImasUnit
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaArt
import com.fugaif.imaslivedb.ui.designsystem.ImasGachaBand
import com.fugaif.imaslivedb.ui.designsystem.ImasStubDate
import com.fugaif.imaslivedb.ui.settings.SideMenuController
import com.fugaif.imaslivedb.ui.settings.SideMenuDestination
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import uniffi.imas_core.GachaEntry
import uniffi.imas_core.GachaItemKind

/** ガチャの画面と入口に並べる絵 (ジャケット・アイコン・初日の日付)。名簿は 1 回だけ読んで使い回す。iOS `GachaArtStore`。 */
object GachaArtStore {
    @Volatile private var units: Map<String, ImasUnit> = emptyMap()
    private val _entry = MutableStateFlow<List<GachaEntry>>(emptyList())
    /** 入口 (Pデスク・帯) に並べる絵。日ごとに変わる。 */
    val entry: StateFlow<List<GachaEntry>> = _entry.asStateFlow()
    private var entrySeed: UInt? = null

    /** 日付から作る、絵を選ぶ種 (`20261227`)。 */
    val seed: UInt get() = GachaRepository.today().filter { it.isDigit() }.toUIntOrNull() ?: 0u

    suspend fun load(module: AppModule) {
        if (units.isNotEmpty()) return
        units = runCatching { module.unitRepository.fetchAllUnitsForList() }.getOrDefault(emptyList()).associateBy { it.id }
    }

    suspend fun loadEntry(module: AppModule) {
        val today = seed
        if (entrySeed == today && _entry.value.isNotEmpty()) return
        load(module)
        val all = runCatching { module.snapshotStoreProvider.query { it.gachaTickets(emptyList(), today) } }.getOrNull()?.firstOrNull() ?: return
        _entry.value = all.art
        entrySeed = today
    }

    fun art(e: GachaEntry): ImasGachaArt = when (e.kind) {
        GachaItemKind.SONG -> ImasGachaArt.SongArt(e.title, e.brandId, e.artworkUrl)
        GachaItemKind.IDOL -> ImasGachaArt.IdolArt(e.id, e.title.take(2), e.color)
        GachaItemKind.UNIT -> ImasGachaArt.UnitArt(units[e.id])
        GachaItemKind.EVENT -> ImasGachaArt.EventArt(e.date?.let { ImasStubDate(it) })
    }
}

/**
 * アプリを開いたとき、タブバーの上に出す称号ガチャの帯 (iOS `GachaBandSlot`)。今日の無料の 10 連が残っている間だけ、1 日 1 回。
 * × で閉じるか、「引く」で移ると、その日はもう出さない。出すかどうかはコア (`gacha_shows_entry_band`)。
 */
@Composable
fun GachaBandSlot(modifier: Modifier = Modifier) {
    val context = LocalContext.current
    val repo = remember(context) { AppModule.from(context).gachaRepository }
    val points by repo.points.collectAsState()
    val closed by repo.bandClosedDay.collectAsState()
    val entry by GachaArtStore.entry.collectAsState()
    if (entry.isEmpty() || !repo.showsBand(points, closed)) return
    val art = remember(entry) {
        listOfNotNull(entry.firstOrNull { it.kind == GachaItemKind.IDOL }, entry.firstOrNull { it.kind == GachaItemKind.SONG }).map(GachaArtStore::art)
    }
    Box(modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
        ImasGachaBand(
            art = art,
            onDraw = { repo.closeBand(); SideMenuController.go(SideMenuDestination.GACHA) },
            onClose = repo::closeBand
        )
    }
}
