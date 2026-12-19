package com.fugaif.imaslivedb.ui.notes

import android.annotation.SuppressLint
import android.os.Handler
import android.os.Looper
import android.util.Base64
import android.webkit.JavascriptInterface
import android.webkit.WebView
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.viewinterop.AndroidView
import com.fugaif.imaslivedb.ui.designsystem.NotePaper
import org.json.JSONArray
import org.json.JSONObject
import uniffi.imas_core.noteMarkdownFromEditorJson

/**
 * ノートの見たまま編集 (`note_editor.html`。iOS と同じ 1 枚) との行き来。JS への命令と、JS から届く状態を持つ。
 * iOS `NoteEditorBridge` と対。
 */
@Stable
class NoteEditorBridge {
    /** 選んでいる差し込み (押すと選ぶ。道具の帯が、動かす・セトリの範囲を替える・下に書くに替わる)。 */
    data class SelectedEmbed(val kind: String, val id: String, val from: Int?, val to: Int?, val hidden: Boolean)

    /** 今の本文 (編集画面の JSON)。 */
    var json by mutableStateOf("")
        private set
    var title by mutableStateOf("")
        private set
    /** カーソルのある段落の種類 (h1 = 大見出し / h = 小見出し / p / ul / q)。 */
    var block by mutableStateOf("p")
        private set
    /** カーソルのある段落の寄せ ("" = 左 / center / right)。 */
    var align by mutableStateOf("")
        private set
    var inLink by mutableStateOf(false)
        private set
    var bold by mutableStateOf(false)
        private set
    /** 戻せる・やり直せる手があるか (書く面の履歴)。 */
    var canUndo by mutableStateOf(false)
        private set
    var canRedo by mutableStateOf(false)
        private set
    /** 書いている所 ("body" / "title" / "")。道具は本文を書いているときだけ出す。 */
    var focused by mutableStateOf("")
        private set
    /** 書式のパネルを開いている (キーボードは下げてある)。 */
    var panel by mutableStateOf(false)
        private set
    var embed by mutableStateOf<SelectedEmbed?>(null)
        private set
    /** カーソルのある段 (選んだ差し込み) を上・下に動かせるか。 */
    var canMoveUp by mutableStateOf(false)
        private set
    var canMoveDown by mutableStateOf(false)
        private set
    /** リンクにする文字 (null = 選んでいない)。 */
    var linkRequest by mutableStateOf<String?>(null)
    /** 頭の小さな行 (種類・公演) を押した回数 (押されたら公演を選ばせる)。 */
    var metaTaps by mutableIntStateOf(0)
        private set
    /** 読み込んでから書き換えたか。 */
    var isDirty by mutableStateOf(false)
    /** 貼り付けで来て、上げている途中の画像の数 (書く面に仮の枠がある)。上がるまで公開させない。 */
    var pendingImages by mutableIntStateOf(0)
        private set
    /** 画像が貼られた (書く面が仮の枠 `id` を置いてある)。上げて [fillImage] か [cancelImage] を呼ぶ。 */
    var onPasteImage: ((id: String, data: ByteArray) -> Unit)? = null

    val markdown: String get() = noteMarkdownFromEditorJson(json)

    internal var webView: WebView? = null
    internal var colors: Map<String, Color> = emptyMap()
    private val pending = mutableListOf<String>()
    private var ready = false

    fun load(title: String, json: String) {
        this.title = title
        this.json = json
        isDirty = false
        run("editor.setTitle(${js(title)})")
        run("editor.load($json)")
    }

    fun setMeta(text: String) = run("editor.setMeta(${js(text)})")
    fun applyBlock(kind: String) = run("editor.setBlock(${js(kind)})")
    fun applyAlign(align: String) = run("editor.setAlign(${js(align)})")
    fun toggleBold() = run("editor.toggleBold()")
    fun undo() = run("editor.undo()")
    fun redo() = run("editor.redo()")
    fun insertRule() = run("editor.insertRule()")
    /** 書式のパネルを開く (キーボードを下げる)・閉じる (キーボードに戻す)。 */
    fun showPanel(on: Boolean) {
        run("editor.setPanel($on)")
        // 閉じたらキーボードに戻す (書く面が自分で当て直しても、Android は指の操作なしではキーボードを出さない)。
        if (!on) showKeyboard()
    }

    /** 書く面にキーボードを出す。 */
    private fun showKeyboard() {
        val web = webView ?: return
        web.post {
            web.requestFocus()
            (web.context.getSystemService(android.content.Context.INPUT_METHOD_SERVICE) as? android.view.inputmethod.InputMethodManager)
                ?.showSoftInput(web, 0)
        }
    }
    /** カーソルのある段・選んだ差し込みを上 (-1)・下 (1) に動かす。 */
    fun moveBlock(dir: Int) = run("editor.moveBlock(${if (dir < 0) -1 else 1})")
    /** 選んでいる差し込みの下で書き始める。 */
    fun writeBelow() = run("editor.writeBelow()")
    /** 選んでいる差し込みを置き換える (セトリの範囲を替えたとき。JSON は差し込み 1 つ)。 */
    fun replaceEmbed(json: String) = run("editor.replaceEmbed($json)")
    fun insertEmbed(json: String) = run("editor.insertEmbed($json)")
    /** 差し込みをまとめて入れる (セトリの曲を 1 曲ずつ。JSON は配列)。 */
    fun insertEmbeds(json: String) = run("editor.insertEmbeds($json)")
    /** 上がった画像を仮の枠の所に置く (JSON は差し込み 1 つ)。 */
    fun fillImage(id: String, json: String) {
        pendingImages = (pendingImages - 1).coerceAtLeast(0)
        run("editor.fillImage(${js(id)}, $json)")
    }
    /** 上げられなかった画像の仮の枠を外す。 */
    fun cancelImage(id: String) {
        pendingImages = (pendingImages - 1).coerceAtLeast(0)
        run("editor.cancelImage(${js(id)})")
    }
    fun beginLink() = run("editor.beginLink()")
    fun removeLink() = run("editor.removeLink()")
    fun dismissKeyboard() = run("editor.blur()")
    fun focusTitle() {
        run("editor.focusTitle()")
        showKeyboard()
    }
    /** 公開前のプレビュー (書けなくして、外す・案内を隠す)。 */
    fun setReadOnly(on: Boolean) = run("editor.setReadOnly($on)")
    fun insertLink(kind: String, id: String, text: String) = run("editor.insertLink(${js(kind)},${js(id)},${js(text)})")

    fun run(script: String) {
        val web = webView
        if (!ready || web == null) {
            pending += script
            return
        }
        web.evaluateJavascript(script, null)
    }

    /** 紙の色を渡す (ライト・ダークが替わったときも呼ぶ)。 */
    fun applyTheme() {
        val web = webView
        if (!ready || web == null) return
        val o = JSONObject()
        colors.forEach { (k, c) -> o.put(k, String.format("#%06X", 0xFFFFFF and c.toArgb())) }
        web.evaluateJavascript("editor.theme($o)", null)
    }

    fun receive(raw: String) {
        val body = runCatching { JSONObject(raw) }.getOrNull() ?: return
        when (body.optString("type")) {
            "ready" -> {
                ready = true
                applyTheme()
                val queued = pending.toList()
                pending.clear()
                queued.forEach(::run)
            }
            "change" -> body.optString("json").takeIf { it.isNotEmpty() && it != json }?.let {
                json = it
                isDirty = true
            }
            "title" -> body.optString("text").takeIf { it != title }?.let {
                title = it
                isDirty = true
            }
            "state" -> {
                block = body.optString("block", "p")
                align = body.optString("align", "")
                inLink = body.optBoolean("inLink", false)
                bold = body.optBoolean("bold", false)
                focused = body.optString("focused", "")
                canUndo = body.optBoolean("canUndo", false)
                canRedo = body.optBoolean("canRedo", false)
                panel = body.optBoolean("panel", false)
                embed = body.optJSONObject("embed")?.let { e ->
                    val kind = e.optString("kind")
                    val id = e.optString("id")
                    if (kind.isEmpty() || id.isEmpty()) null else SelectedEmbed(
                        kind, id,
                        from = if (e.isNull("from")) null else e.optInt("from"),
                        to = if (e.isNull("to")) null else e.optInt("to"),
                        hidden = e.optBoolean("hidden", false)
                    )
                }
                canMoveUp = body.optBoolean("canMoveUp", false)
                canMoveDown = body.optBoolean("canMoveDown", false)
            }
            "link" -> linkRequest = body.optString("text", "")
            "meta" -> metaTaps += 1
            "image" -> {
                // data URL (data:image/png;base64,…) で来る。
                val id = body.optString("id").ifEmpty { return }
                val url = body.optString("data")
                val data = url.substringAfter(',', "").takeIf { it.isNotEmpty() }
                    ?.let { runCatching { Base64.decode(it, Base64.DEFAULT) }.getOrNull() }
                pendingImages += 1
                val handler = onPasteImage
                if (data != null && handler != null) handler(id, data) else cancelImage(id)
            }
        }
    }

    /** JS の文字列にする (引用符・改行を逃がす)。 */
    private fun js(s: String): String = JSONArray(listOf(s)).toString().removePrefix("[").removeSuffix("]")
}

/** 書く面の WebView。紙の色はノートの紙面 ([NotePaper]) を渡す。 */
@SuppressLint("SetJavaScriptEnabled")
@Composable
fun NoteEditorWebView(bridge: NoteEditorBridge, modifier: Modifier = Modifier) {
    val colors = mapOf(
        "bg" to NotePaper.bg, "ink" to NotePaper.ink, "ink2" to NotePaper.ink2,
        "ink3" to NotePaper.ink3, "sep" to NotePaper.sep, "card" to NotePaper.card
    )
    if (bridge.colors != colors) {
        bridge.colors = colors
        bridge.applyTheme()
    }
    AndroidView(
        modifier = modifier,
        factory = { ctx ->
            val main = Handler(Looper.getMainLooper())
            WebView(ctx).apply {
                setBackgroundColor(android.graphics.Color.TRANSPARENT)
                settings.javaScriptEnabled = true
                settings.domStorageEnabled = true
                settings.allowFileAccess = false
                settings.allowContentAccess = false
                // 曲のカードの試聴 (Apple Music の埋め込み) を押してから鳴らせるように。
                settings.mediaPlaybackRequiresUserGesture = true
                addJavascriptInterface(object {
                    @JavascriptInterface
                    fun postMessage(message: String) {
                        main.post { bridge.receive(message) }
                    }
                }, "AndroidEditor")
                bridge.webView = this
                loadUrl("file:///android_asset/note_editor.html")
            }
        },
        onRelease = { web ->
            if (bridge.webView === web) bridge.webView = null
            web.removeJavascriptInterface("AndroidEditor")
            web.destroy()
        }
    )
}
