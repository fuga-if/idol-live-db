package com.fugaif.imaslivedb.ui.navigation

import com.fugaif.imaslivedb.i18n.text
import uniffi.imas_core.AppDestination

sealed class NavRoutes(val route: String) {
    data object EventList : NavRoutes("event_list")
    data class EventDetail(val eventId: String) : NavRoutes("event_detail/{eventId}") {
        companion object {
            const val ROUTE = "event_detail/{eventId}"
            fun createRoute(eventId: String) = "event_detail/$eventId"
        }
    }
    data class Setlist(val showId: String) : NavRoutes("setlist/{showId}") {
        companion object {
            /** `predict=true` で予想タブから開く (省略時はセットリスト)。 */
            const val ROUTE = "setlist/{showId}?predict={predict}"
            fun createRoute(showId: String, predict: Boolean = false) =
                if (predict) "setlist/$showId?predict=true" else "setlist/$showId"
        }
    }
    data class CostumeShows(val costumeId: String) : NavRoutes("costume_shows/{costumeId}") {
        companion object {
            const val ROUTE = "costume_shows/{costumeId}"
            fun createRoute(costumeId: String) = "costume_shows/$costumeId"
        }
    }
    data object SongList : NavRoutes("song_list")
    data class SongDetail(val songId: String) : NavRoutes("song_detail/{songId}") {
        companion object {
            const val ROUTE = "song_detail/{songId}"
            fun createRoute(songId: String) = "song_detail/$songId"
        }
    }
    data object Schedule : NavRoutes("schedule")
    data object Produce : NavRoutes("produce")
    data object Polls : NavRoutes("polls")

    /** ブログ (みんな / 自分)。`mine` が true なら自分のブログから開く。 */
    data object Notes : NavRoutes("notes?mine={mine}") {
        fun createRoute(mine: Boolean) = "notes?mine=$mine"
    }
    data class PollDetail(val pollId: String) : NavRoutes("poll_detail/{pollId}") {
        companion object {
            const val ROUTE = "poll_detail/{pollId}"
            fun createRoute(pollId: String) = "poll_detail/$pollId"
        }
    }
    data object IdolList : NavRoutes("idol_list")
    data class IdolDetail(val idolId: String) : NavRoutes("idol_detail/{idolId}") {
        companion object {
            const val ROUTE = "idol_detail/{idolId}"
            fun createRoute(idolId: String) = "idol_detail/$idolId"
        }
    }
    /**
     * 誕生月 (1..12) で絞ったアイドル一覧。アイドル詳細の誕生日行から開く
     * (iOS の `DetailDestination.filteredIdols(.birthMonth)` に対応)。
     */
    data class IdolsByBirthMonth(val month: Int) : NavRoutes("idols_by_birth_month/{month}") {
        companion object {
            const val ROUTE = "idols_by_birth_month/{month}"
            fun createRoute(month: Int) = "idols_by_birth_month/$month"
        }
    }
    data class UnitDetail(val unitId: String) : NavRoutes("unit_detail/{unitId}") {
        companion object {
            const val ROUTE = "unit_detail/{unitId}"
            fun createRoute(unitId: String) = "unit_detail/$unitId"
        }
    }
    data object Stats : NavRoutes("stats")
    /** みんなのランキング (統計の「すべて見る」から)。 */
    data object CommunityRanking : NavRoutes("community_ranking")
    data object Mastery : NavRoutes("mastery")
    data object Ledger : NavRoutes("ledger")
    /** 自分の P名刺 (プロデュースの担当の入場証の下から)。 */
    data object ProducerCard : NavRoutes("producer_card")
    /** SNS に貼る P名刺の画像 (P名刺の「渡す・しまう」から)。 */
    data object ProducerCardImage : NavRoutes("producer_card_image")
    /** 名刺入れ (受け取った P名刺)。 */
    data object CardCase : NavRoutes("card_case")
    data class ReceivedCard(val cardId: String) : NavRoutes("received_card/{cardId}") {
        companion object {
            const val ROUTE = "received_card/{cardId}"
            fun createRoute(cardId: String) = "received_card/$cardId"
        }
    }
    data object Playlists : NavRoutes("playlists")
    data class PlaylistDetail(val playlistId: String) : NavRoutes("playlist_detail/{playlistId}") {
        companion object {
            const val ROUTE = "playlist_detail/{playlistId}"
            fun createRoute(playlistId: String) = "playlist_detail/$playlistId"
        }
    }
    data class CommunityPlaylistDetail(val playlistId: String) : NavRoutes("community_playlist_detail/{playlistId}") {
        companion object {
            const val ROUTE = "community_playlist_detail/{playlistId}"
            fun createRoute(playlistId: String) = "community_playlist_detail/$playlistId"
        }
    }
    data object Settings : NavRoutes("settings")
    data object TicketBoard : NavRoutes("ticket_board")

    data object Favorites : NavRoutes("favorites")
    data object AttendedEvents : NavRoutes("attended_events")
    /** 視聴したライブ / 円盤を持っているライブ ([MarkedEventsKind])。 */
    data object WatchedEvents : NavRoutes("watched_events")
    data object DiscOwnedEvents : NavRoutes("disc_owned_events")
    data object MyContributions : NavRoutes("my_contributions")
    data object MyVotes : NavRoutes("my_votes")
    data object EditHistory : NavRoutes("edit_history")
    data object TagList : NavRoutes("tag_list")
    data class TagDetail(val tagId: String) : NavRoutes("tag_detail/{tagId}") {
        companion object {
            const val ROUTE = "tag_detail/{tagId}"
            fun createRoute(tagId: String) = "tag_detail/$tagId"
        }
    }
    data class IdolTagDetail(val tagId: String) : NavRoutes("idol_tag_detail/{tagId}") {
        companion object {
            const val ROUTE = "idol_tag_detail/{tagId}"
            fun createRoute(tagId: String) = "idol_tag_detail/$tagId"
        }
    }
    data object TagActivity : NavRoutes("tag_activity")
    data object CallGuideDashboard : NavRoutes("call_guide_dashboard")
    data object LyricCoverage : NavRoutes("lyric_coverage")
    data object GamesHub : NavRoutes("games_hub")
    data object IntroDonHome : NavRoutes("introdon_home")
    data object IntroDonSetup : NavRoutes("introdon_setup")
    data class IntroDonGame(
        val mode: String,
        val brandIds: String,
        val questionCount: Int,
        val introDurationMs: Long,
        val rushTimeLimitSec: Int
    ) : NavRoutes("introdon_game/{mode}/{brandIds}/{questionCount}/{introDurationMs}/{rushTimeLimitSec}") {
        companion object {
            const val ROUTE = "introdon_game/{mode}/{brandIds}/{questionCount}/{introDurationMs}/{rushTimeLimitSec}"
            fun createRoute(mode: String, brandIds: String, questionCount: Int, introDurationMs: Long, rushTimeLimitSec: Int) =
                "introdon_game/$mode/$brandIds/$questionCount/$introDurationMs/$rushTimeLimitSec"
        }
    }
    data class IntroDonParty(
        val brandIds: String,
        val questionCount: Int,
        val introDurationMs: Long
    ) : NavRoutes("introdon_party/{brandIds}/{questionCount}/{introDurationMs}") {
        companion object {
            const val ROUTE = "introdon_party/{brandIds}/{questionCount}/{introDurationMs}"
            fun createRoute(brandIds: String, questionCount: Int, introDurationMs: Long) =
                "introdon_party/$brandIds/$questionCount/$introDurationMs"
        }
    }
    data object GamesColorMatch : NavRoutes("games_colormatch")
    /** subject: "song" / "idol" (`SortMakerSubject.key`)。 */
    data class GamesSortMakerSetup(val subject: String) : NavRoutes("games_sortmaker_setup/{subject}") {
        companion object {
            const val ROUTE = "games_sortmaker_setup/{subject}"
            fun createRoute(subject: String) = "games_sortmaker_setup/$subject"
        }
    }
    data class GamesSortMakerPlay(val subject: String) : NavRoutes("games_sortmaker_play/{subject}") {
        companion object {
            const val ROUTE = "games_sortmaker_play/{subject}"
            fun createRoute(subject: String) = "games_sortmaker_play/$subject"
        }
    }
    /** subject: "song" / "idol" (`SortMakerSubject.key`)。 */
    data class GamesTierListSetup(val subject: String) : NavRoutes("games_tierlist_setup/{subject}") {
        companion object {
            const val ROUTE = "games_tierlist_setup/{subject}"
            fun createRoute(subject: String) = "games_tierlist_setup/$subject"
        }
    }
    /** boardId: `TierListBoard.id` (UUID)。 */
    data class GamesTierListEdit(val boardId: String) : NavRoutes("games_tierlist_edit/{boardId}") {
        companion object {
            const val ROUTE = "games_tierlist_edit/{boardId}"
            fun createRoute(boardId: String) = "games_tierlist_edit/$boardId"
        }
    }
    data object GamesIdolQuizSetup : NavRoutes("games_idolquiz_setup")
    data class GamesIdolQuiz(val brandIds: String) : NavRoutes("games_idolquiz/{brandIds}/{mode}") {
        companion object {
            const val ROUTE = "games_idolquiz/{brandIds}/{mode}"
            fun createRoute(brandIds: Set<String>, mode: String) =
                "games_idolquiz/" + (if (brandIds.isEmpty()) "all" else brandIds.sorted().joinToString(",")) + "/" + mode
        }
    }
    // --- 絞り込み一覧 (iOS Views/Filtered/) ---
    //
    // 「このブランドのライブ」「この会場での公演」のように、詳細画面の 1 行から
    // 同じ条件の一覧へ抜ける導線。条件は種類ごとに違うので、1 本のルートに
    // 詰め込まず種類ごとに分ける (引数の意味がルート名から読める方を採る)。
    // 値は URL 経路に載るので、呼び出し側で必ず Uri.encode すること。
    data class FilteredSongs(val kind: String, val value: String) :
        NavRoutes("filtered_songs/{kind}/{value}") {
        companion object {
            const val ROUTE = "filtered_songs/{kind}/{value}"
            /** kind: cd_series / series_group / release_year / brand / creator / song_type */
            fun createRoute(kind: String, value: String) =
                "filtered_songs/$kind/${android.net.Uri.encode(value)}"
        }
    }
    data class FilteredEvents(val kind: String, val value: String) :
        NavRoutes("filtered_events/{kind}/{value}") {
        companion object {
            const val ROUTE = "filtered_events/{kind}/{value}"
            /** kind: brand / year */
            fun createRoute(kind: String, value: String) =
                "filtered_events/$kind/${android.net.Uri.encode(value)}"
        }
    }
    data class FilteredShows(val kind: String, val value: String) :
        NavRoutes("filtered_shows/{kind}/{value}") {
        companion object {
            const val ROUTE = "filtered_shows/{kind}/{value}"
            /** kind: venue / date */
            fun createRoute(kind: String, value: String) =
                "filtered_shows/$kind/${android.net.Uri.encode(value)}"
        }
    }
    data class FilteredIdols(val kind: String, val value: String) :
        NavRoutes("filtered_idols/{kind}/{value}") {
        companion object {
            const val ROUTE = "filtered_idols/{kind}/{value}"
            /** kind: brand / constellation / birth_place / blood_type */
            fun createRoute(kind: String, value: String) =
                "filtered_idols/$kind/${android.net.Uri.encode(value)}"
        }
    }

    /** 記事だけのページ (タグでない言葉など)。値は URL 経路に載るので Uri.encode する。 */
    data class Article(val targetType: String, val targetId: String) : NavRoutes("article/{targetType}/{targetId}") {
        companion object {
            const val ROUTE = "article/{targetType}/{targetId}?title={title}"
            fun createRoute(targetType: String, targetId: String, title: String) =
                "article/${android.net.Uri.encode(targetType)}/${android.net.Uri.encode(targetId)}?title=${android.net.Uri.encode(title)}"
        }
    }

    /** 用語辞典の索引。 */
    data object Glossary : NavRoutes("glossary")

    /** ユニットタグの詳細 (曲/アイドルのタグ詳細と同型)。 */
    data class UnitTagDetail(val tagId: String) : NavRoutes("unit_tag_detail/{tagId}") {
        companion object {
            const val ROUTE = "unit_tag_detail/{tagId}"
            fun createRoute(tagId: String) = "unit_tag_detail/$tagId"
        }
    }

    /** ブランドの年表 (iOS BrandTimelineView)。 */
    data class BrandTimeline(val brandId: String) : NavRoutes("brand_timeline/{brandId}") {
        companion object {
            const val ROUTE = "brand_timeline/{brandId}"
            fun createRoute(brandId: String) = "brand_timeline/$brandId"
        }
    }

    /** アイドル × 曲 の披露履歴 (iOS IdolSongHistoryView)。 */
    data class IdolSongHistory(val idolId: String, val songId: String) :
        NavRoutes("idol_song_history/{idolId}/{songId}") {
        companion object {
            const val ROUTE = "idol_song_history/{idolId}/{songId}"
            fun createRoute(idolId: String, songId: String) = "idol_song_history/$idolId/$songId"
        }
    }

    /** アイドルの呼び方の全員 (iOS IdolCallListView)。 */
    data class IdolCalls(val idolId: String) : NavRoutes("idol_calls/{idolId}") {
        companion object {
            const val ROUTE = "idol_calls/{idolId}"
            fun createRoute(idolId: String) = "idol_calls/$idolId"
        }
    }

    data object GamesSongQuizSetup : NavRoutes("games_songquiz_setup")
    data class GamesSongQuiz(val brandIds: String) : NavRoutes("games_songquiz/{brandIds}") {
        companion object {
            const val ROUTE = "games_songquiz/{brandIds}"
            fun createRoute(brandIds: Set<String>) =
                "games_songquiz/" + (if (brandIds.isEmpty()) "all" else brandIds.sorted().joinToString(","))
        }
    }
    /** ゲーム一覧の「つづきから」。途中経過は [com.fugaif.imaslivedb.data.games.QuizResumeStore] から引く。 */
    data class GamesResume(val kind: String) : NavRoutes("games_resume/{kind}") {
        companion object {
            const val ROUTE = "games_resume/{kind}"
            fun createRoute(kind: com.fugaif.imaslivedb.data.games.GameKind) = "games_resume/${kind.name}"
        }
    }
    data object GamesSongGuessSetup : NavRoutes("games_songguess_setup")
    /** 称号ガチャ (iOS `GachaView`)。演出と結果は同じ画面の上に全面で出す。 */
    data object GamesGacha : NavRoutes("games_gacha")
    data object GamesGachaTitles : NavRoutes("games_gacha_titles")
    /** そのガチャで出る称号 (iOS `GachaContentsView`)。 */
    data object GamesGachaContents : NavRoutes("games_gacha_contents/{brand}/{name}") {
        private const val ALL = "all"
        fun createRoute(brand: String?, name: String) = "games_gacha_contents/${brand ?: ALL}/${android.net.Uri.encode(name)}"
        fun brand(arg: String?): String? = arg?.takeIf { it != ALL }
    }
    /** P名刺に付ける称号を選ぶ (iOS `GachaTitlePickerView`)。 */
    data object GachaTitlePicker : NavRoutes("gacha_title_picker")
    data class GamesSongGuess(val brandIds: String, val mode: String) : NavRoutes("games_songguess/{brandIds}/{mode}") {
        companion object {
            const val ROUTE = "games_songguess/{brandIds}/{mode}"
            fun createRoute(brandIds: Set<String>, mode: String) =
                "games_songguess/" + (if (brandIds.isEmpty()) "all" else brandIds.sorted().joinToString(",")) + "/" + mode
        }
    }
    data object GamesLyricsQuizSetup : NavRoutes("games_lyricsquiz_setup")
    data class GamesLyricsQuiz(val brandIds: String) : NavRoutes("games_lyricsquiz/{brandIds}/{mode}") {
        companion object {
            const val ROUTE = "games_lyricsquiz/{brandIds}/{mode}"
            fun createRoute(brandIds: Set<String>, mode: String) =
                "games_lyricsquiz/" + (if (brandIds.isEmpty()) "all" else brandIds.sorted().joinToString(",")) + "/" + mode
        }
    }
    data object GamesSetlistQuizSetup : NavRoutes("games_setlistquiz_setup")
    data class GamesSetlistQuiz(val brandIds: String) : NavRoutes("games_setlistquiz/{brandIds}") {
        companion object {
            const val ROUTE = "games_setlistquiz/{brandIds}"
            fun createRoute(brandIds: Set<String>) =
                "games_setlistquiz/" + (if (brandIds.isEmpty()) "all" else brandIds.sorted().joinToString(","))
        }
    }
}

/** ゲームのブランド絞り込みをルート引数の1文字列にエンコード/デコードする ("all" = 未選択=全ブランド)。 */
fun decodeGameBrandIds(raw: String?): Set<String> =
    if (raw.isNullOrEmpty() || raw == "all") emptySet() else raw.split(",").filter { it.isNotEmpty() }.toSet()

// Top-level tab routes (iOS の確定 IA に合わせる: スケジュール/ライブ/楽曲/アイドル/プロデュース)
enum class TopLevelTab(val route: String) {
    Schedule("tab_schedule"),
    Events("tab_events"),
    Songs("tab_songs"),
    Idols("tab_idols"),
    Produce("tab_produce");

    /** 表示する名前 (下のタブバーと同じ)。 */
    val label: String get() = destination.displayLabel.text()

    /** タブとしての行き先 (並びと文言はコアの `appNavigationSections` が持つ)。 */
    val destination: AppDestination
        get() = when (this) {
            Schedule -> AppDestination.SCHEDULE
            Events -> AppDestination.EVENTS
            Songs -> AppDestination.SONGS
            Idols -> AppDestination.IDOLS
            Produce -> AppDestination.PRODUCE
        }

    companion object {
        /** 「他のタブに N 件」で押せる先。検索欄を持つ一覧だけ。 */
        val searchable = listOf(Events, Songs, Idols)
    }
}
