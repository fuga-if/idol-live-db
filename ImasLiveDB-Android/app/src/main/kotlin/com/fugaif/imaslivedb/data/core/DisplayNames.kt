package com.fugaif.imaslivedb.data.core

import com.fugaif.imaslivedb.data.db.dao.LedgerShowOptionRow
import com.fugaif.imaslivedb.data.db.dao.ProducerCardShowRow
import com.fugaif.imaslivedb.data.model.AllPerformerRow
import com.fugaif.imaslivedb.data.model.Brand
import com.fugaif.imaslivedb.data.model.Idol
import com.fugaif.imaslivedb.data.model.ImasUnit
import com.fugaif.imaslivedb.data.model.SetlistRow
import com.fugaif.imaslivedb.data.model.Show
import com.fugaif.imaslivedb.data.model.Song
import uniffi.imas_core.NameKind
import uniffi.imas_core.displaySingerLabels
import uniffi.imas_core.idolNameParts
import uniffi.imas_core.displayNames as coreDisplayNames

// Room から直に読んだ行の名前を、表示言語の表記にする (iOS `DisplayNames.swift` と対)。
// コア (スナップショット) から来る行は置き換え済みなので、通す必要は無い (通しても変わらない)。
//
// ⚠️ 置き換えた行を DB やサーバーへ書き戻さない。直す画面は DAO の `master…` で DB の行を読む。

/** 名前を置き換えるか。日本語で出している間は FFI を呼ばない。起動時と言語の切り替えで決まる。 */
object NameDisplay {
    @Volatile
    var isTranslated: Boolean = false
}

private fun displayNames(kind: NameKind, names: List<String?>): List<String> =
    coreDisplayNames(kind, names.map { it.orEmpty() })

/** 作詞・作曲・編曲の 1 人の表記。絞り込みの行き先には原文を渡し、画面に出すときだけ通す。 */
fun creatorDisplayName(name: String): String =
    if (NameDisplay.isTranslated) coreDisplayNames(NameKind.CREATOR, listOf(name)).first() else name

@JvmName("songsWithDisplayNames")
fun List<Song>.withDisplayNames(): List<Song> {
    if (!NameDisplay.isTranslated || isEmpty()) return this
    val titles = displayNames(NameKind.SONG, map { it.title })
    val units = displayNames(NameKind.UNIT, map { it.unitName })
    val singers = displaySingerLabels(map { it.singerLabel.orEmpty() })
    return mapIndexed { i, song ->
        song.copy(
            title = titles[i],
            unitName = song.unitName?.let { units[i] },
            singerLabel = song.singerLabel?.let { singers[i] }
        )
    }
}

@JvmName("idolsWithDisplayNames")
fun List<Idol>.withDisplayNames(): List<Idol> {
    if (!NameDisplay.isTranslated || isEmpty()) return this
    return zip(idolNameParts(map { it.name })) { idol, parts ->
        if (parts == null) idol
        else idol.copy(name = parts.name, familyName = parts.familyName, givenName = parts.givenName, nickname = null)
    }
}

@JvmName("brandsWithDisplayNames")
fun List<Brand>.withDisplayNames(): List<Brand> {
    if (!NameDisplay.isTranslated || isEmpty()) return this
    val names = displayNames(NameKind.BRAND, map { it.name })
    val shortNames = displayNames(NameKind.BRAND, map { it.shortName })
    return mapIndexed { i, brand -> brand.copy(name = names[i], shortName = shortNames[i]) }
}

@JvmName("unitsWithDisplayNames")
fun List<ImasUnit>.withDisplayNames(): List<ImasUnit> {
    if (!NameDisplay.isTranslated || isEmpty()) return this
    val names = displayNames(NameKind.UNIT, map { it.name })
    return mapIndexed { i, unit -> unit.copy(name = names[i]) }
}

@JvmName("showsWithDisplayNames")
fun List<Show>.withDisplayNames(): List<Show> {
    if (!NameDisplay.isTranslated || isEmpty()) return this
    val names = displayNames(NameKind.SHOW, map { it.name })
    val venues = displayNames(NameKind.VENUE, map { it.venue })
    return mapIndexed { i, show -> show.copy(name = names[i], venue = show.venue?.let { venues[i] }) }
}

@JvmName("setlistWithDisplayNames")
fun List<SetlistRow>.withDisplayNames(): List<SetlistRow> {
    if (!NameDisplay.isTranslated || isEmpty()) return this
    val titles = displayNames(NameKind.SONG, map { it.songTitle })
    val units = displayNames(NameKind.UNIT, map { it.unitName })
    return mapIndexed { i, row -> row.copy(songTitle = titles[i], unitName = row.unitName?.let { units[i] }) }
}

@JvmName("performersWithDisplayNames")
fun List<AllPerformerRow>.withDisplayNames(): List<AllPerformerRow> {
    if (!NameDisplay.isTranslated || isEmpty()) return this
    val names = displayNames(NameKind.IDOL, map { it.name })
    val idolNames = displayNames(NameKind.IDOL, map { it.idolName })
    return mapIndexed { i, row -> row.copy(name = names[i], idolName = row.idolName?.let { idolNames[i] }) }
}

@JvmName("ledgerShowsWithDisplayNames")
fun List<LedgerShowOptionRow>.withDisplayNames(): List<LedgerShowOptionRow> {
    if (!NameDisplay.isTranslated || isEmpty()) return this
    val events = displayNames(NameKind.EVENT, map { it.eventName })
    val shows = displayNames(NameKind.SHOW, map { it.showName })
    return mapIndexed { i, row ->
        row.copy(eventName = row.eventName?.let { events[i] }, showName = row.showName?.let { shows[i] })
    }
}

@JvmName("cardShowsWithDisplayNames")
fun List<ProducerCardShowRow>.withDisplayNames(): List<ProducerCardShowRow> {
    if (!NameDisplay.isTranslated || isEmpty()) return this
    val events = displayNames(NameKind.EVENT, map { it.eventName })
    val shows = displayNames(NameKind.SHOW, map { it.showName })
    val venues = displayNames(NameKind.VENUE, map { it.venue })
    return mapIndexed { i, row ->
        row.copy(
            eventName = row.eventName?.let { events[i] },
            showName = row.showName?.let { shows[i] },
            venue = row.venue?.let { venues[i] }
        )
    }
}
