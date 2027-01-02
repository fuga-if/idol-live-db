package com.fugaif.imaslivedb.ui.polls

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ConfirmationNumber
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.fugaif.imaslivedb.data.community.CommunityApi
import com.fugaif.imaslivedb.data.model.Event
import com.fugaif.imaslivedb.data.model.Idol
import com.fugaif.imaslivedb.data.model.ImasUnit
import com.fugaif.imaslivedb.data.model.Show
import com.fugaif.imaslivedb.data.model.Song
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.ui.components.creditLine
import com.fugaif.imaslivedb.ui.designsystem.ImasArtwork
import com.fugaif.imaslivedb.ui.designsystem.ImasAvatar
import com.fugaif.imaslivedb.ui.designsystem.ImasFaceMember
import com.fugaif.imaslivedb.ui.designsystem.ImasFaceStack
import com.fugaif.imaslivedb.ui.designsystem.ImasFaceStackShape
import com.fugaif.imaslivedb.ui.designsystem.ImasIconTile
import com.fugaif.imaslivedb.ui.designsystem.ImasIconTileSize
import com.fugaif.imaslivedb.data.image.GalleryKind
import com.fugaif.imaslivedb.ui.designsystem.ImasIconTileTone
import com.fugaif.imaslivedb.ui.designsystem.ImasPairAvatar
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.designsystem.ImasUnitFace
import com.fugaif.imaslivedb.ui.designsystem.ImasUnitMembersBox
import com.fugaif.imaslivedb.ui.designsystem.ImasUnitMembersLine
import com.fugaif.imaslivedb.ui.designsystem.rememberCustomImage
import com.fugaif.imaslivedb.ui.theme.AppPreferences
import java.util.concurrent.ConcurrentHashMap
import uniffi.imas_core.PollCardTarget
import uniffi.imas_core.PollSubjectKind
import uniffi.imas_core.pollFaceIds
import uniffi.imas_core.pollPairFlipsForBrand
import uniffi.imas_core.pollPairMembers
import uniffi.imas_core.pollPerformanceParts

/** 候補の顔の材料 (iOS `PollCandidate.Face`)。 */
sealed interface PollFace {
    data class SongFace(val song: Song) : PollFace
    data class IdolFace(val idol: Idol) : PollFace
    data class UnitFace(val unit: ImasUnit, val members: List<ImasFaceMember>) : PollFace
    data class PairFace(val a: Idol, val b: Idol) : PollFace
    data class EventFace(val event: Event, val date: String?) : PollFace
    data class ShowFace(val show: Show) : PollFace
    data class PerformanceFace(val song: Song, val show: Show) : PollFace
}

/** 候補を開く先 (iOS `DetailDestination`)。 */
sealed interface PollDestination {
    data class Idol(val id: String) : PollDestination
    data class Unit(val id: String) : PollDestination
    data class Song(val id: String) : PollDestination
    data class Event(val id: String) : PollDestination
    data class Show(val id: String) : PollDestination
}

/**
 * お題の候補 1 つを画面に出すための材料 (名前・副題・顔・開く先)。iOS `PollCandidate` の移植。
 *
 * 候補の id (entity_id) はサーバでは不透明なキー。ペア (`a|b`)・披露 (`show_id|song_id`) の読み方はコア
 * (`pollPairMembers` / `pollPerformanceParts`) が唯一の正で、ここはマスタから名前と顔を引くだけ。
 */
data class PollCandidate(
    val id: String,
    val title: String,
    val subtitle: String? = null,
    /** 候補のブランド (ブランド別の切り口と色)。 */
    val brandId: String? = null,
    val face: PollFace,
    val destination: PollDestination? = null
) {
    /** 旧来の呼び名 (候補指定の表示名)。 */
    val displayName: String get() = title
    val entityId: String get() = id

    /** ブランド別に数えるブランド。ペアは 2 人の分 (どこに数えるかはコアが決める)。 */
    val countedBrandIds: List<String>
        get() = if (face is PollFace.PairFace) listOf(face.a.brandId, face.b.brandId) else listOfNotNull(brandId)

    /** ブランド別に見せるときの候補。ペアはそのブランドの子を先にする (規則はコア)。 */
    fun ledBy(brandId: String?): PollCandidate {
        if (brandId == null || face !is PollFace.PairFace || !pollPairFlipsForBrand(face.a.brandId, face.b.brandId, brandId)) return this
        return pair(id, face.b, face.a, subtitle)
    }

    companion object {
        fun pair(id: String, a: Idol, b: Idol, subtitle: String?) = PollCandidate(
            id, "${a.name} × ${b.name}", subtitle = subtitle,
            brandId = if (a.brandId == b.brandId) a.brandId else null,
            face = PollFace.PairFace(a, b), destination = PollDestination.Idol(a.id)
        )
    }
}

/** 主役の種類を、同じ実体の候補の種類に読み替える (名前と顔を同じ道で引くため)。 */
val PollSubjectKind.candidateTarget: PollCardTarget
    get() = when (this) {
        PollSubjectKind.IDOL -> PollCardTarget.IDOL
        PollSubjectKind.UNIT -> PollCardTarget.UNIT
        PollSubjectKind.SONG -> PollCardTarget.SONG
        PollSubjectKind.EVENT -> PollCardTarget.EVENT
        PollSubjectKind.SHOW -> PollCardTarget.SHOW
    }

/** 披露の副題「2026.03.01 初星音楽祭 DAY2 · M18」。 */
internal fun performanceSubtitle(showDate: String, eventName: String?, showName: String, position: Int?): String {
    val head = listOfNotNull(showDate.replace("-", "."), eventName, showName).joinToString(" ")
    return if (position != null) "$head · M$position" else head
}

/** ペアの副題 (2 人に共通するユニットの先頭名。無ければ null)。 */
internal fun sharedUnitName(aUnits: List<ImasUnit>, bUnits: List<ImasUnit>): String? {
    val bIds = bUnits.mapTo(HashSet()) { it.id }
    return aUnits.firstOrNull { it.id in bIds }?.displayName
}

/** 候補の id をまとめて引く。引けなかった id は入らない (画面は id のまま出さず「(削除済み)」にする)。 */
class PollCandidateResolver(private val module: AppModule) {

    suspend fun resolve(ids: List<String>, target: PollCardTarget): Map<String, PollCandidate> {
        val unique = ids.distinct()
        if (unique.isEmpty()) return emptyMap()
        val out = LinkedHashMap<String, PollCandidate>()
        when (target) {
            PollCardTarget.SONG ->
                module.songRepository.fetchSongsByIds(unique).forEach { out[it.id] = songCandidate(it) }

            PollCardTarget.IDOL ->
                module.idolRepository.fetchIdolsByIds(unique).forEach {
                    out[it.id] = PollCandidate(it.id, it.name, brandId = it.brandId, face = PollFace.IdolFace(it), destination = PollDestination.Idol(it.id))
                }

            PollCardTarget.UNIT ->
                module.unitRepository.fetchUnitsByIds(unique).forEach { unit ->
                    out[unit.id] = PollCandidate(
                        unit.id, unit.displayName, brandId = unit.brandId,
                        face = PollFace.UnitFace(unit, unitMembers(unit.id)),
                        destination = PollDestination.Unit(unit.id)
                    )
                }

            PollCardTarget.PAIR -> {
                val membersByKey = unique.associateWith { pollPairMembers(it) }
                val idolIds = membersByKey.values.flatten().distinct()
                val idols = module.idolRepository.fetchIdolsByIds(idolIds).associateBy { it.id }
                val unitsByIdol = idolIds.associateWith {
                    runCatching { module.unitRepository.fetchUnitsForIdol(it) }.getOrDefault(emptyList())
                }
                for ((key, members) in membersByKey) {
                    if (members.size != 2) continue
                    val a = idols[members[0]] ?: continue
                    val b = idols[members[1]] ?: continue
                    // 2 人が同じユニットにいればユニット名を副題に (いくつもあれば先頭)。
                    out[key] = PollCandidate.pair(key, a, b, subtitle = sharedUnitName(unitsByIdol[a.id].orEmpty(), unitsByIdol[b.id].orEmpty()))
                }
            }

            PollCardTarget.EVENT ->
                module.eventRepository.fetchEventsWithDateByIds(unique).forEach { row ->
                    out[row.event.id] = PollCandidate(
                        row.event.id, AppPreferences.eventDisplayName(row.event.name),
                        subtitle = row.dateRange, brandId = row.event.brandId,
                        face = PollFace.EventFace(row.event, row.firstDate),
                        destination = PollDestination.Event(row.event.id)
                    )
                }

            PollCardTarget.SHOW ->
                for (id in unique) {
                    val show = module.eventRepository.fetchShowInfo(id)?.show ?: continue
                    val event = module.eventRepository.fetchEvent(show.eventId)
                    out[id] = PollCandidate(
                        id, show.name,
                        subtitle = event?.let { AppPreferences.eventDisplayName(it.name) },
                        brandId = event?.brandId, face = PollFace.ShowFace(show),
                        destination = PollDestination.Show(show.id)
                    )
                }

            PollCardTarget.PERFORMANCE -> {
                val setlists = HashMap<String, List<com.fugaif.imaslivedb.data.model.SetlistRow>>()
                for (key in unique) {
                    val parts = pollPerformanceParts(key) ?: continue
                    val song = module.songRepository.fetchSong(parts.songId) ?: continue
                    val show = module.eventRepository.fetchShowInfo(parts.showId)?.show ?: continue
                    val setlist = setlists.getOrPut(show.id) {
                        runCatching { module.eventRepository.fetchSetlist(show.id) }.getOrDefault(emptyList())
                    }
                    val event = module.eventRepository.fetchEvent(show.eventId)
                    val position = setlist.firstOrNull { it.songId == song.id }?.position
                    out[key] = PollCandidate(
                        key, song.title,
                        subtitle = performanceSubtitle(show.date, event?.let { AppPreferences.eventDisplayName(it.name) }, show.name, position),
                        brandId = song.brandId, face = PollFace.PerformanceFace(song, show),
                        destination = PollDestination.Song(song.id)
                    )
                }
            }
        }
        return out
    }

    /** 主役の名前と顔 (主役の種類を候補の種類に読み替えて引く)。 */
    suspend fun resolveSubject(subject: CommunityApi.PollSubject): PollCandidate? {
        val c = resolve(listOf(subject.id), subject.kind.candidateTarget)[subject.id] ?: return null
        // 公演は「DAY2」だけでは何の公演か分からないので、主役としてはライブ名を前に付ける。
        val event = c.subtitle
        if (c.face is PollFace.ShowFace && event != null) {
            return c.copy(title = "$event ${c.title}", subtitle = null)
        }
        return c
    }

    // MARK: 順位を伏せたお題の絵

    /**
     * 順位を伏せたお題の行に重ねる、選べる候補 3 つ。票の入った候補は見ない (順位の手がかりになるため)。
     * どの 3 つかはコア (`pollFaceIds`) がお題の id と候補の id だけで決めるので、開き直しても替わらない。
     */
    suspend fun choiceFaces(poll: CommunityApi.PollSummary): List<PollCandidate> {
        val faceTarget = poll.target.choiceFaceTarget ?: return emptyList()
        val ids = pollFaceIds(poll.id, poll.target, choicePool(poll, faceTarget))
        val found = resolve(ids, faceTarget)
        return ids.mapNotNull { found[it] }
    }

    /** 選べる候補の id。指定候補ならその候補、ほかはマスタ (ブランド限定ならそのブランドだけ)。 */
    private suspend fun choicePool(poll: CommunityApi.PollSummary, kind: PollCardTarget): List<String> {
        if (poll.candidateScope == CommunityApi.PollCandidateScope.MANUAL) return poll.scopeEntityIds
        val brandIds = if (poll.candidateScope == CommunityApi.PollCandidateScope.BRAND) poll.scopeBrandIds.toSet() else null
        // 一覧の行の数だけ引くことになるので、同じ範囲は 1 回だけ読む。
        val cacheKey = "$kind:${brandIds?.sorted()?.joinToString(",") ?: "all"}"
        choicePools[cacheKey]?.let { return it }
        val ids = when (kind) {
            PollCardTarget.IDOL -> module.idolRepository.fetchIdolsInBrands(brandIds.orEmpty()).map { it.id }
            PollCardTarget.UNIT -> module.unitRepository.fetchAllUnitsForList()
                .filter { brandIds == null || it.brandId in brandIds }.map { it.id }
            PollCardTarget.SONG -> {
                // カバーとリミックスは外す (iOS と同じ口。両方で同じ 3 つになる)。
                val brands = module.statsRepository.fetchBrands().map { it.id }.filter { brandIds == null || it in brandIds }
                module.snapshotStoreProvider.query { store ->
                    brands.flatMap { store.dailyPickSongIds(it, includeCovers = false, excludeRemixes = true) }
                }
            }
            else -> emptyList()
        }
        // 読み込む前 (0 件) は覚えない。
        if (ids.isNotEmpty()) choicePools[cacheKey] = ids
        return ids
    }

    private fun songCandidate(song: Song) = PollCandidate(
        song.id, song.title, subtitle = song.creditLine, brandId = song.brandId,
        face = PollFace.SongFace(song), destination = PollDestination.Song(song.id)
    )

    private suspend fun unitMembers(unitId: String): List<ImasFaceMember> =
        runCatching { module.unitRepository.fetchUnitMembers(unitId) }.getOrDefault(emptyList())
            .map { ImasFaceMember(label = it.shortName, color = it.color, entityId = it.id) }

    private companion object {
        val choicePools = ConcurrentHashMap<String, List<String>>()
    }
}

/** 順位を伏せたお題の絵に使う種類。ペアは人、披露は曲で見せる。ライブ・公演は顔が無いので出さない (記号のまま)。 */
private val PollCardTarget.choiceFaceTarget: PollCardTarget?
    get() = when (this) {
        PollCardTarget.IDOL, PollCardTarget.PAIR -> PollCardTarget.IDOL
        PollCardTarget.UNIT -> PollCardTarget.UNIT
        PollCardTarget.SONG, PollCardTarget.PERFORMANCE -> PollCardTarget.SONG
        PollCardTarget.EVENT, PollCardTarget.SHOW -> null
    }

/** 順位を伏せたお題の行の絵: 選べる候補を 3 つ重ねる。 */
@Composable
fun PollChoiceFaces(candidates: List<PollCandidate>, modifier: Modifier = Modifier) {
    val square = candidates.firstOrNull()?.face is PollFace.SongFace
    ImasFaceStack(candidates.size, modifier, if (square) ImasFaceStackShape.SQUARE else ImasFaceStackShape.ROUND) { index, size ->
        PollCandidateFace(candidates[index], size = size)
    }
}

/** 結果の表彰台の顔。ユニットは全員の顔を枠の中に並べ、ほかは [PollCandidateFace] (iOS `PollPodiumFace`)。 */
@Composable
fun PollPodiumFace(candidate: PollCandidate, size: Dp) {
    val face = candidate.face
    if (face is PollFace.UnitFace && face.members.isNotEmpty()) {
        ImasUnitMembersBox(face.unit.displayName, face.members, width = DS.Size.Face.podiumGroup, height = size)
    } else {
        PollCandidateFace(candidate, size = size)
    }
}

/**
 * 結果の行の先頭の顔。曲・披露はジャケなので null (行が自分で出す)。
 * 全員の顔を名前の下に並べるユニットは、端末にユニットの画像があるときだけ先頭にも出す。
 */
@Composable
fun PollCandidate.rowLeading(): (@Composable () -> Unit)? {
    val unit = (face as? PollFace.UnitFace)?.takeIf { it.members.isNotEmpty() }?.unit
    val unitImage = rememberCustomImage(unit?.id, GalleryKind.UNIT)
    return when (face) {
        is PollFace.SongFace, is PollFace.PerformanceFace -> null
        else -> if (unit != null && unitImage == null) null else ({ PollCandidateFace(this, size = DS.Size.Face.row) })
    }
}

/** 結果の行の名前の下に並べる、ユニット全員の顔。ユニットでなければ null。 */
fun PollCandidate.rowFaces(): (@Composable () -> Unit)? {
    val unit = (face as? PollFace.UnitFace)?.takeIf { it.members.isNotEmpty() } ?: return null
    return { ImasUnitMembersLine(unit.unit.displayName, unit.members) }
}

/**
 * 候補の顔 (行・表彰台・名札)。アイドルはいつも写真か判子、ペアは 2 人を重ね、ユニットは集合か縞、
 * 曲・披露はジャケ、ライブ・公演は記号のタイル。
 */
@Composable
fun PollCandidateFace(candidate: PollCandidate, modifier: Modifier = Modifier, size: Dp = DS.Size.Face.row) {
    when (val face = candidate.face) {
        is PollFace.SongFace -> SongArtwork(face.song, modifier, size)
        is PollFace.PerformanceFace -> SongArtwork(face.song, modifier, size)
        is PollFace.IdolFace -> ImasAvatar(
            label = face.idol.shortName, seed = face.idol.color, brand = face.idol.brandId, size = size,
            entityId = face.idol.id, modifier = modifier, reservesPickRing = false
        )
        is PollFace.UnitFace -> ImasUnitFace(face.unit, face.members, modifier, size)
        is PollFace.PairFace -> ImasPairAvatar(
            ImasFaceMember(face.a.shortName, face.a.color, entityId = face.a.id),
            ImasFaceMember(face.b.shortName, face.b.color, entityId = face.b.id),
            modifier, size
        )
        is PollFace.EventFace, is PollFace.ShowFace -> ImasIconTile(
            Icons.Filled.ConfirmationNumber, modifier,
            size = if (size >= ImasIconTileSize.S56.frame) ImasIconTileSize.S56 else ImasIconTileSize.S44,
            tone = ImasIconTileTone.THEMED, brand = candidate.brandId
        )
    }
}

@Composable
private fun SongArtwork(song: Song, modifier: Modifier, size: Dp) {
    ImasArtwork(title = song.title, brand = song.brandId, size = size, imageUrl = song.artworkUrl, modifier = modifier)
}
