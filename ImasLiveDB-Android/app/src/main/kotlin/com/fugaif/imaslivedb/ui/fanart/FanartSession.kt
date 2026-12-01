package com.fugaif.imaslivedb.ui.fanart

import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.platform.LocalContext
import com.fugaif.imaslivedb.BuildConfig
import com.fugaif.imaslivedb.data.auth.AuthService
import com.fugaif.imaslivedb.data.fanart.Fanart
import com.fugaif.imaslivedb.data.fanart.FanartArtist
import com.fugaif.imaslivedb.data.fanart.FanartDebug
import com.fugaif.imaslivedb.data.fanart.FanartGallery
import com.fugaif.imaslivedb.data.fanart.FanartMyArtist
import com.fugaif.imaslivedb.data.fanart.FanartScope
import com.fugaif.imaslivedb.di.AppModule
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import uniffi.imas_core.FanartTileInput

/**
 * ファンアートの画面が共有する手元の状態 (♡ を付けた絵・見ない作者・自分の作者登録)。iOS `FanartSession` の移植。
 *
 * どれもログインした人だけのもの。画面を開くたびに取り直さないよう、ログイン中の利用者ごとに 1 回読む。
 * 見ない作者の絵を一覧から外すのはコア (`fanartBoardLayout` / `fanartVisibleIndices`) で、ここは id を渡すだけ。
 */
class FanartSession(
    private val gallery: FanartGallery,
    private val auth: AuthService
) {
    private val _likedIds = MutableStateFlow<Set<String>>(emptySet())
    val likedIds: StateFlow<Set<String>> = _likedIds.asStateFlow()

    private val _blockedArtists = MutableStateFlow<List<FanartArtist>>(emptyList())
    val blockedArtists: StateFlow<List<FanartArtist>> = _blockedArtists.asStateFlow()

    private val _myArtist = MutableStateFlow<FanartMyArtist?>(null)
    val myArtist: StateFlow<FanartMyArtist?> = _myArtist.asStateFlow()

    private var loadedForSignedIn = false
    private val loadLock = Mutex()

    /** ログインしているか (DEBUG の見本 `FAKE_FANART` はログイン済みとして扱う)。 */
    val isSignedIn: Boolean get() = (BuildConfig.DEBUG && FanartDebug.fake) || auth.state.value.isSignedIn

    /**
     * ログインしていれば、♡・見ない作者・作者登録を 1 回読む (読めなくても画面は止めない)。
     * 3 つとも読めたときだけ「読んだ」にする (圏外で失敗したら次に開いたときに読み直す)。
     * ログアウトでは手元を空にする (アカウントの切り替えもログアウトを通る)。
     */
    suspend fun refreshIfNeeded() = loadLock.withLock {
        if (!isSignedIn) {
            if (loadedForSignedIn || _likedIds.value.isNotEmpty() || _myArtist.value != null) reset()
            return@withLock
        }
        if (loadedForSignedIn) return@withLock
        try {
            coroutineScopeIo {
                val likes = async { gallery.myLikes() }
                val blocks = async { gallery.blockedArtists() }
                val artist = async { gallery.myArtist() }
                val (l, b, a) = Triple(likes.await(), blocks.await(), artist.await())
                // 待っている間にログアウトしていたら、前の人の結果は捨てる。
                if (!isSignedIn) return@coroutineScopeIo
                _likedIds.value = l
                _blockedArtists.value = b
                _myArtist.value = a
                loadedForSignedIn = true
            }
        } catch (e: Exception) {
            // 読めなかった。次の呼び出しで読み直す。
        }
    }

    // MARK: - 手元の投稿・削除 (一覧はエッジに 2 分残るので、手元で先に足し引きする)

    private val _postedHere = MutableStateFlow<List<Fanart>>(emptyList())

    /** このセッションで投稿した絵 (新しい順)。 */
    val postedHere: StateFlow<List<Fanart>> = _postedHere.asStateFlow()

    private val _deletedHere = MutableStateFlow<Set<String>>(emptySet())

    /** このセッションで消した絵。 */
    val deletedHere: StateFlow<Set<String>> = _deletedHere.asStateFlow()

    fun didPost(fanart: Fanart) {
        _postedHere.value = listOf(fanart) + _postedHere.value
    }

    fun didDelete(id: String) {
        _deletedHere.value = _deletedHere.value + id
        _postedHere.value = _postedHere.value.filter { it.id != id }
    }

    /** 読んだ一覧に、手元で投稿した絵 (その絞り方に当たり公開中のもの) を頭に足し、消した絵を外す。 */
    fun merged(items: List<Fanart>, scope: FanartScope?): List<Fanart> {
        val known = items.map { it.id }.toSet()
        val added = _postedHere.value.filter { f ->
            if (f.id in known || (f.status ?: "published") != "published") return@filter false
            when (scope) {
                is FanartScope.Idol -> scope.value in f.idolIds
                is FanartScope.Song -> scope.value in f.songIds
                is FanartScope.Show -> scope.value in f.showIds
                is FanartScope.Artist -> f.artist?.id == scope.value
                null -> true
            }
        }
        val deleted = _deletedHere.value
        return (added + items).filter { it.id !in deleted }
    }

    /** 作者登録を読み直す (投稿の前)。読めなければ投げる。 */
    suspend fun reloadArtist(): FanartMyArtist? {
        val a = gallery.myArtist()
        _myArtist.value = a
        return a
    }

    fun setArtist(artist: FanartMyArtist) {
        _myArtist.value = artist
    }

    /** 自分の絵か (作者登録の id と作品の作者の id が同じ)。 */
    fun isMine(fanart: Fanart): Boolean {
        val mine = _myArtist.value?.id ?: return false
        val theirs = fanart.artist?.id ?: return false
        return mine == theirs
    }

    /** ♡ を付け外しして、今の数を返す。先に手元を切り替え、失敗したら戻す。 */
    suspend fun toggleLike(id: String): Int {
        val liked = id !in _likedIds.value
        _likedIds.value = if (liked) _likedIds.value + id else _likedIds.value - id
        try {
            return gallery.setLiked(id, liked)
        } catch (e: Exception) {
            _likedIds.value = if (liked) _likedIds.value - id else _likedIds.value + id
            throw e
        }
    }

    suspend fun setBlocked(artist: FanartArtist, blocked: Boolean) {
        gallery.setBlocked(artist.id, blocked)
        _blockedArtists.value = _blockedArtists.value.filter { it.id != artist.id } +
            if (blocked) listOf(FanartArtist(artist.id, artist.name)) else emptyList()
    }

    fun isBlocked(artistId: String?): Boolean = artistId != null && _blockedArtists.value.any { it.id == artistId }

    /** ログアウトで前の人の値を捨てる。 */
    fun reset() {
        _likedIds.value = emptySet()
        _blockedArtists.value = emptyList()
        _myArtist.value = null
        _postedHere.value = emptyList()
        _deletedHere.value = emptySet()
        loadedForSignedIn = false
    }

    private suspend fun <T> coroutineScopeIo(block: suspend CoroutineScope.() -> T): T =
        withContext(Dispatchers.IO) { kotlinx.coroutines.coroutineScope(block) }
}

/** 一覧を開く先 (どこから開いたか・題・投稿に最初から入れるタグ)。 */
data class FanartListTarget(
    val scope: FanartScope,
    /** 「天海春香のファンアート」。 */
    val title: String
) {
    /** 投稿の画面に最初から入れるタグ (開いていたアイドル・曲・公演)。 */
    val prefill: FanartPrefill
        get() = when (scope) {
            is FanartScope.Idol -> FanartPrefill(idolIds = listOf(scope.value))
            is FanartScope.Song -> FanartPrefill(songIds = listOf(scope.value))
            is FanartScope.Show -> FanartPrefill(showIds = listOf(scope.value))
            is FanartScope.Artist -> FanartPrefill()
        }
}

/** 投稿の画面に最初から入れるタグ。 */
data class FanartPrefill(
    val idolIds: List<String> = emptyList(),
    val songIds: List<String> = emptyList(),
    val showIds: List<String> = emptyList()
)

/** 見ない作者の判定とならべ方をコアに渡す形。 */
fun Fanart.tileInput(): FanartTileInput =
    FanartTileInput(artist?.id, thumbWidth.coerceAtLeast(0).toUInt(), thumbHeight.coerceAtLeast(0).toUInt())

/** ファンアートの ♡・通報・見ない作者などで要るログイン済みか (ログインの変化に追従する)。 */
@Composable
fun rememberFanartSignedIn(): Boolean {
    val context = LocalContext.current
    val auth = remember(context) { AppModule.from(context).authService }
    val state by auth.state.collectAsState()
    return (BuildConfig.DEBUG && FanartDebug.fake) || state.isSignedIn
}
