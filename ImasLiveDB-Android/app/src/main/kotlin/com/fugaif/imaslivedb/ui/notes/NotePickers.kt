package com.fugaif.imaslivedb.ui.notes

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.FormatListNumbered
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material.icons.filled.FormatQuote
import androidx.compose.material.icons.filled.WifiOff
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import com.fugaif.imaslivedb.data.lyrics.LyricsResult
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.ui.designsystem.ImasNameFilterField
import com.fugaif.imaslivedb.ui.designsystem.ImasActionRow
import com.fugaif.imaslivedb.ui.designsystem.ImasCardList
import com.fugaif.imaslivedb.ui.designsystem.ImasEmptyState
import com.fugaif.imaslivedb.ui.designsystem.ImasFormPage
import com.fugaif.imaslivedb.ui.designsystem.ImasListSection
import com.fugaif.imaslivedb.ui.designsystem.ImasLoadingState
import com.fugaif.imaslivedb.ui.designsystem.ImasNote
import com.fugaif.imaslivedb.ui.designsystem.ImasRow
import com.fugaif.imaslivedb.ui.designsystem.ImasRowLeading
import com.fugaif.imaslivedb.ui.designsystem.ImasRowTrailing
import com.fugaif.imaslivedb.ui.designsystem.ImasSectionHeader
import com.fugaif.imaslivedb.ui.designsystem.ImasSectionHeaderStyle
import com.fugaif.imaslivedb.ui.designsystem.ImasSelectableRow
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbar
import com.fugaif.imaslivedb.ui.designsystem.ImasSheetToolbarKind
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.imasRowPress
import uniffi.imas_core.NoteKindOption
import uniffi.imas_core.NoteLyricRange
import uniffi.imas_core.NoteLyricSourceLine
import uniffi.imas_core.noteLyricMaxLines
import uniffi.imas_core.noteLyricQuoteLines
import uniffi.imas_core.noteLyricSelect
import uniffi.imas_core.noteLyricsBlockJson
import uniffi.imas_core.NoteSetlistSong
import uniffi.imas_core.NoteShowCandidate
import uniffi.imas_core.NoteShowChoice
import uniffi.imas_core.noteKinds
import uniffi.imas_core.noteSetlistPickSections
import uniffi.imas_core.noteSetlistSongBlocksJson
import uniffi.imas_core.noteShowSections

/**
 * 参加した公演から選ぶシート (参戦レポの公演・セトリの差し込み)。iOS `NoteShowPicker` / `NoteShowList` と対。
 *
 * 参加を付けた公演のうち開催済みでセトリが入っているものだけを、ライブごとに見出しを立てて並べる。
 * [groups] のときは同じライブの公演をまとめた行 (「DAY1・DAY2」) も出す。並べ方・絞り込みはコアの `noteShowSections`。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun NoteShowPickerSheet(
    title: String,
    onDismiss: () -> Unit,
    onPick: (NoteShowChoice?) -> Unit,
    allowsNone: Boolean = false,
    groups: Boolean = false
) {
    val context = LocalContext.current
    var candidates by remember { mutableStateOf<List<NoteShowCandidate>?>(null) }
    var query by remember { mutableStateOf("") }
    LaunchedEffect(Unit) { candidates = NoteData.reportableAttended(AppModule.from(context)) }
    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = DS.bg
    ) {
        Column(Modifier.fillMaxWidth()) {
            ImasSheetToolbar(ImasSheetToolbarKind.Read(onClose = onDismiss), title = title)
            ImasNameFilterField(
                prompt = L10n.Notes.reportSearch.resolve(), text = query, onTextChange = { query = it },
                modifier = Modifier.fillMaxWidth().padding(horizontal = DS.Space.screen, vertical = DS.Space.gapTight)
            )
            val loaded = candidates
            LazyColumn(Modifier.padding(bottom = DS.Space.section)) {
                if (allowsNone) {
                    item(key = "none") {
                        ImasListSection { ImasActionRow(title = L10n.Notes.reportNoShow.resolve(), icon = Icons.Filled.Edit, onClick = { onPick(null) }) }
                    }
                }
                if (loaded != null && loaded.isEmpty()) {
                    item(key = "empty") {
                        ImasNote(
                            L10n.Notes.reportEmpty.resolve(),
                            modifier = Modifier.padding(horizontal = DS.Space.screen, vertical = DS.Space.gap)
                        )
                    }
                }
                items(noteShowSections(loaded.orEmpty(), groups, query)) { section ->
                    ImasListSection(section.title) {
                        section.rows.forEach { row ->
                            ImasRow(
                                title = row.title, subtitle = row.detail, trailing = ImasRowTrailing.Chevron,
                                modifier = Modifier.imasRowPress(onClick = { onPick(row.choice) })
                            )
                        }
                    }
                }
            }
        }
    }
}

/** 書きはじめる: 種類を選ぶ。参戦レポは続けて参加した公演を選ぶ (iOS `NoteStartSheet`)。 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun NoteStartSheet(onDismiss: () -> Unit, onStart: (NoteEditorRequest) -> Unit) {
    var pickingShowFor by remember { mutableStateOf<NoteKindOption?>(null) }
    val forShow = pickingShowFor
    if (forShow != null) {
        NoteShowPickerSheet(
            title = L10n.Notes.reportShowTitle.resolve(), allowsNone = true, groups = true,
            onDismiss = { pickingShowFor = null },
            onPick = { choice -> onStart(NoteEditorRequest(kind = forShow.wire, showIds = choice?.showIds.orEmpty())) }
        )
        return
    }
    ModalBottomSheet(onDismissRequest = onDismiss, containerColor = DS.bg) {
        Column(Modifier.fillMaxWidth().padding(bottom = DS.Space.section)) {
            ImasSheetToolbar(ImasSheetToolbarKind.Read(onClose = onDismiss), title = L10n.Notes.startTitle.resolve())
            ImasListSection {
                noteKinds().forEach { option ->
                    ImasRow(
                        title = option.label, subtitle = option.hint,
                        trailing = if (option.startsFromShow) ImasRowTrailing.Chevron else ImasRowTrailing.None,
                        modifier = Modifier.imasRowPress(onClick = {
                            if (option.startsFromShow) pickingShowFor = option else onStart(NoteEditorRequest(kind = option.wire))
                        })
                    )
                }
            }
        }
    }
}

/**
 * セトリの曲を選んで、1 曲ずつブログに差し込む (iOS `NoteSetlistSongPicker`)。
 * 選んだ曲は 1 曲 1 枚のカードで入る。並べ方・2 行目の書き方・差し込む JSON はコア (`notes.rs`)。
 *
 * @param onInsert 差し込みのブロックの配列 (JSON)。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun NoteSetlistSongPickerSheet(showId: String, showName: String, onDismiss: () -> Unit, onInsert: (String) -> Unit) {
    val context = LocalContext.current
    var songs by remember { mutableStateOf<List<NoteSetlistSong>?>(null) }
    var picked by remember { mutableStateOf<Set<UInt>>(emptySet()) }
    LaunchedEffect(showId) { songs = NoteData.setlistSongs(AppModule.from(context), showId) }
    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = DS.bg
    ) {
        Column(Modifier.fillMaxWidth()) {
            val loaded = songs
            ImasSheetToolbar(
                ImasSheetToolbarKind.Select(
                    canFinish = picked.isNotEmpty(), onCancel = onDismiss,
                    onFinish = {
                        onInsert(noteSetlistSongBlocksJson(loaded.orEmpty(), picked.toList(), showName))
                        onDismiss()
                    }
                ),
                title = L10n.Notes.setlistTitle.resolve()
            )
            when {
                loaded == null -> ImasLoadingState(title = L10n.Notes.setlistLoading.resolve())
                loaded.isEmpty() -> ImasEmptyState(
                    icon = Icons.Filled.FormatListNumbered, title = L10n.Notes.setlistEmptyTitle.resolve(),
                    message = L10n.Notes.setlistEmptyMessage.resolve()
                )
                else -> ImasFormPage(Modifier.weight(1f, fill = false)) {
                    val allPicked = picked.size == loaded.size
                    ImasSectionHeader(
                        title = if (picked.isEmpty()) showName else L10n.Notes.setlistPicked(count = picked.size).resolve(),
                        style = ImasSectionHeaderStyle.SMALL,
                        actionTitle = if (allPicked) L10n.Notes.setlistDeselectAll.resolve() else L10n.Notes.setlistSelectAll.resolve(),
                        onAction = { picked = if (allPicked) emptySet() else loaded.map { it.position }.toSet() }
                    )
                    noteSetlistPickSections(loaded).forEach { section ->
                        val positions = section.songs.map { it.position }.toSet()
                        val all = picked.containsAll(positions)
                        if (section.title.isNotEmpty()) {
                            ImasSectionHeader(
                                title = section.title, style = ImasSectionHeaderStyle.SMALL,
                                actionTitle = if (all) L10n.Notes.setlistDeselect.resolve() else L10n.Notes.setlistSelect.resolve(),
                                onAction = { picked = if (all) picked - positions else picked + positions }
                            )
                        }
                        ImasCardList {
                            section.songs.forEach { song ->
                                ImasSelectableRow(
                                    title = song.title, subtitle = song.sub.ifEmpty { null },
                                    leading = ImasRowLeading.Number("M${song.position}"),
                                    isSelected = song.position in picked,
                                    onClick = { picked = if (song.position in picked) picked - song.position else picked + song.position }
                                )
                            }
                        }
                    }
                    ImasNote(L10n.Notes.setlistNote.resolve())
                }
            }
        }
    }
}

/**
 * 歌詞の引用: 曲の歌詞から続いた行を選んで、ブログに差し込む (`::lyrics[曲id]{from to}`)。iOS `NoteLyricsQuoteSheet` と対。
 *
 * 歌詞はアプリの歌詞画面と同じ経路 (`LyricsApi`。1 曲ずつ・端末に残さない) で取る。ブログの本文には
 * 曲と行の範囲だけが入り、歌詞の文字は入らない。行の数え方・選び方・上限はコア (`notes.rs`)。
 *
 * @param onInsert 差し込みのブロック (JSON)。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun NoteLyricsQuoteSheet(songId: String, songTitle: String, onDismiss: () -> Unit, onInsert: (String) -> Unit) {
    val context = LocalContext.current
    val maxLines = remember { noteLyricMaxLines().toInt() }
    /** null = 読み込み中。 */
    var result by remember { mutableStateOf<LyricsResult?>(null) }
    var lines by remember { mutableStateOf<List<String>>(emptyList()) }
    var range by remember { mutableStateOf<NoteLyricRange?>(null) }
    LaunchedEffect(songId) {
        val loaded = AppModule.from(context).lyricsApi.lyrics(songId)
        if (loaded is LyricsResult.Loaded) {
            lines = noteLyricQuoteLines(loaded.lyrics.lines.map { NoteLyricSourceLine(it.kind.raw, it.text) })
        }
        result = loaded
    }
    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = DS.bg
    ) {
        Column(Modifier.fillMaxWidth()) {
            val picked = range
            ImasSheetToolbar(
                ImasSheetToolbarKind.Select(
                    canFinish = picked != null, onCancel = onDismiss,
                    onFinish = {
                        if (picked != null) {
                            onInsert(noteLyricsBlockJson(songId, picked, songTitle, lines.subList(picked.from.toInt() - 1, picked.to.toInt())))
                        }
                        onDismiss()
                    }
                ),
                title = songTitle
            )
            when (val loaded = result) {
                null -> ImasLoadingState(title = L10n.Notes.lyricsLoading.resolve())
                is LyricsResult.NeedsLogin -> ImasEmptyState(
                    icon = Icons.Filled.FormatQuote, title = L10n.Errors.transferUnauthorized.resolve(), message = L10n.Notes.lyricsSignIn.resolve()
                )
                is LyricsResult.Failed -> ImasEmptyState(
                    icon = Icons.Filled.WifiOff, title = L10n.Notes.lyricsFailedTitle.resolve(), message = L10n.Notes.lyricsFailedMessage.resolve()
                )
                else -> if (loaded !is LyricsResult.Loaded || lines.isEmpty()) {
                    ImasEmptyState(
                        icon = Icons.Filled.FormatQuote, title = L10n.Notes.lyricsEmptyTitle.resolve(),
                        message = L10n.Notes.lyricsEmptyMessage.resolve()
                    )
                } else {
                    ImasFormPage(Modifier.weight(1f, fill = false)) {
                        ImasSectionHeader(
                            title = picked?.let { L10n.Notes.lyricsPicked(lines = (it.to - it.from + 1u).toInt(), max = maxLines).resolve() } ?: L10n.Notes.lyricsPick.resolve(),
                            tight = true
                        )
                        ImasCardList {
                            lines.forEachIndexed { index, text ->
                                val number = (index + 1).toUInt()
                                ImasSelectableRow(
                                    title = text,
                                    isSelected = picked != null && number >= picked.from && number <= picked.to,
                                    onClick = { range = noteLyricSelect(range, number) }
                                )
                            }
                        }
                        ImasNote(L10n.Notes.lyricsNote(max = maxLines).resolve())
                    }
                }
            }
        }
    }
}
