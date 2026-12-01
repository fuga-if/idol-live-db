package com.fugaif.imaslivedb.ui.polls

import android.graphics.Color
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import com.fugaif.imaslivedb.data.community.PollCommentFailure
import com.fugaif.imaslivedb.data.community.PollCommenting
import com.fugaif.imaslivedb.data.local.PollCommentHideStoring
import com.fugaif.imaslivedb.ui.designsystem.ImasFullScreenDialog
import com.fugaif.imaslivedb.ui.designsystem.ImasPage
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasLiveDBTheme
import kotlinx.coroutines.delay
import uniffi.imas_core.PollCommentEntityName
import uniffi.imas_core.PollCommentLocalHides
import uniffi.imas_core.PollCommentRequest

/**
 * お題のひとこと (区画・書くシート・通報・一覧) を、見本のデータで見るための入口 (デバッグビルドだけ)。
 * 本番 API にはまだひとことの口が無いので、iOS `SamplePollCommenting` と同じ内容を返す口を差す。
 *
 * ```
 * adb shell am start -n site.fugaapp.imaslivedb/com.fugaif.imaslivedb.ui.polls.PollCommentsPreviewActivity \
 *     --es theme dark --es auto compose
 * ```
 * - `theme`: light / dark。無ければ端末の設定。
 * - `auto`: compose (書くシート。禁止語で断られたところ) / report (通報シート) / list (すべて見る)。無ければ区画だけ。
 */
@OptIn(ExperimentalMaterial3Api::class)
class PollCommentsPreviewActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val requestedTheme = intent.getStringExtra("theme")
        val auto = intent.getStringExtra("auto")
        setContent {
            val dark = when (requestedTheme) {
                "dark" -> true
                "light" -> false
                else -> isSystemInDarkTheme()
            }
            LaunchedEffect(dark) {
                val style = if (dark) SystemBarStyle.dark(Color.TRANSPARENT) else SystemBarStyle.light(Color.TRANSPARENT, Color.TRANSPARENT)
                enableEdgeToEdge(statusBarStyle = style, navigationBarStyle = style)
            }
            ImasLiveDBTheme(darkTheme = dark) {
                Scaffold(topBar = { TopAppBar(title = { Text("みんなの投票 見本") }) }) { padding ->
                    Preview(auto, Modifier.padding(padding))
                }
            }
        }
    }
}

private val sampleEntities = mapOf(
    "gakuen_ハッピーミルフィーユ" to PollCommentEntityInfo("ハッピーミルフィーユ", seed = "#E8354B"),
    "gakuen_roar" to PollCommentEntityInfo("Roar", seed = "#2681C8"),
    "gakuen_め" to PollCommentEntityInfo("めぐる", seed = "#F5A623")
)

@Composable
private fun Preview(auto: String?, modifier: Modifier) {
    val api = remember { SamplePollCommenting() }
    val store = remember { MemoryHides() }
    val vm = remember { PollCommentsViewModel("preview", api, store) }
    val listVm = remember { PollCommentsViewModel("preview", api, store) }
    var showsAll by remember { mutableStateOf(false) }
    val names = remember { sampleEntities.map { PollCommentEntityName(it.key, it.value.name) } }
    val entity: (String) -> PollCommentEntityInfo? = { sampleEntities[it] }
    LaunchedEffect(Unit) {
        vm.load(signedIn = true)
        delay(800)
        when (auto) {
            "compose" -> {
                vm.startCompose()
                vm.setDraft("秋はこれ一択。ほかの曲はにわか向け")
                delay(800)
                vm.send()
            }
            "report" -> vm.setReportTarget(vm.state.value.comments.getOrNull(1))
            "list" -> showsAll = true
        }
    }
    ImasPage(modifier) {
        Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
            Text("秋の夜長に聴きたい曲", color = DS.ink)
        }
        PollCommentsSection(
            vm = vm, signedIn = true, votedNames = names, entity = entity,
            onSignIn = {}, onSeeAll = { showsAll = true }
        )
    }
    PollCommentActions(vm, entity)
    if (showsAll) {
        ImasFullScreenDialog(onDismissRequest = { showsAll = false }) {
            PollCommentsListScreen(listVm, signedIn = true, votedNames = names, entity = entity, onBack = { showsAll = false })
        }
    }
}

private class MemoryHides : PollCommentHideStoring {
    private var hides = PollCommentLocalHides(emptyList(), emptyList())
    override fun load() = hides
    override fun save(hides: PollCommentLocalHides) {
        this.hides = hides
    }
}

/** 見た目確認用のひとこと。禁止語「にわか」を書くと 422 で断る。 */
private class SamplePollCommenting : PollCommenting {
    private fun comment(id: String, name: String, entity: String, body: String, likes: Int, minutes: Int, author: String, status: String = "published"): String {
        val at = System.currentTimeMillis() / 1000 - minutes * 60L
        return """{"id":"$id","body":"$body","entityId":"$entity","author":{"name":"$name","publicId":"$author"},"likeCount":$likes,"status":"$status","createdAt":$at,"edited":false}"""
    }

    override suspend fun send(request: PollCommentRequest): String {
        val path = request.path
        return when {
            request.method == "GET" && path.endsWith("/comments") -> {
                val list = listOf(
                    comment("c1", "はるかP", "gakuen_ハッピーミルフィーユ", "咲季の真っすぐな声にいちばん合う。サビで一気に景色が開ける", 31, 120, "u1"),
                    comment("c2", "しまむー推し", "gakuen_roar", "イントロだけで泣ける。ライブで聴いてほしい", 18, 300, "u2"),
                    comment("c3", "ななし", "gakuen_め", "（通報で隠れた）", 0, 400, "u3", status = "hidden"),
                    comment("c4", "みらい", "gakuen_め", "落ちサビの息づかいが好き", 9, 1500, "u4"),
                    comment("c5", "ことねのP", "gakuen_roar", "強い曲を咲季が歌うところが見たい", 4, 3000, "u5")
                )
                """{"comments":[${list.joinToString(",")}],"total":24,"nextOffset":null}"""
            }
            request.method == "GET" ->
                """{"comment":null,"likedIds":["c1"],"reportedIds":[],"votedEntityIds":["gakuen_ハッピーミルフィーユ"],"canWrite":"ok"}"""
            request.method == "PUT" && path.endsWith("/comment") -> {
                if (request.jsonBody?.contains("にわか") == true) {
                    throw PollCommentFailure(422, """{"error":"x","code":"ng_word","word":"にわか"}""")
                }
                """{"comment":${comment("me", "わたし", "gakuen_ハッピーミルフィーユ", "いい曲", 0, 0, "me", status = "pending")}}"""
            }
            request.method == "PUT" || request.method == "DELETE" -> """{"liked":true,"likeCount":32,"withdrawn":true}"""
            else -> """{"reported":true}"""
        }
    }
}
