package com.fugaif.imaslivedb.data.core

import android.util.Log
import com.google.mlkit.genai.common.FeatureStatus
import com.google.mlkit.genai.prompt.Generation
import com.google.mlkit.genai.prompt.GenerativeModel
import com.google.mlkit.genai.prompt.TextPart
import com.google.mlkit.genai.prompt.generateContentRequest
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import org.json.JSONArray
import org.json.JSONObject
import uniffi.imas_core.SongSearchAiShape

/**
 * 楽曲の検索欄の文を、端末の AI (Gemini Nano / ML Kit GenAI Prompt API) で **条件の形** にする。
 * iOS の Foundation Models (`@Generable`) の対。
 *
 * - 呼ぶのは規則 (コアの `songSearchView`) で拾い残しがあり、打つ手が止まったときだけ (呼び出し側が決める)。
 * - AI にはデータを渡さない。名前は文字のまま答えさせ、コアの名前解決に通す (引けない名前は
 *   コアが札に「見つからない」で残す)。
 * - 対応機種で、モデルが端末に入っているときだけ動く。それ以外は null を返して何もしない
 *   (ダウンロードはこちらからは始めない。検索欄の打鍵で数 GB の取得を始めない)。
 * - 文は端末の外に出さない。
 */
object SongSearchOnDeviceAi {
    private const val TAG = "SongSearchAi"

    private val lock = Mutex()
    private var model: GenerativeModel? = null
    /** 使えないと分かった端末では、打つたびに問い合わせない。 */
    private var unavailable = false

    /**
     * 文を条件の形にする。使えない端末・失敗・読めない答えは null。
     *
     * @param text コアの `songSearchAiPrompt` が組んだ文 (検索欄の文に、拾えなかった語の名前の候補を添えたもの)。
     */
    suspend fun shape(text: String): SongSearchAiShape? {
        if (unavailable || text.isBlank()) return null
        val client = lock.withLock { readyClient() } ?: return null
        return try {
            val request = generateContentRequest(TextPart(prompt(text))) {
                temperature = 0f
                topK = 1
                maxOutputTokens = 400
            }
            val answer = client.generateContent(request).candidates.firstOrNull()?.text ?: return null
            parse(answer)
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            Log.w(TAG, "generateContent failed", e)
            null
        }
    }

    private suspend fun readyClient(): GenerativeModel? {
        model?.let { return it }
        return try {
            val client = Generation.getClient()
            if (client.checkStatus() == FeatureStatus.AVAILABLE) {
                model = client
                client
            } else {
                // UNAVAILABLE (非対応機種) / DOWNLOADABLE / DOWNLOADING。後者 2 つも今回は使わない。
                client.close()
                unavailable = true
                null
            }
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            // AICore が無い端末などは例外になる。
            Log.i(TAG, "on-device model unavailable", e)
            unavailable = true
            null
        }
    }

    /**
     * AI への頼み方。答えの形は [SongSearchAiShape] (コアの定義) の鍵そのもの。
     * 値の語彙 (solo / available / performance …) もコアが受ける語に合わせる。
     * 「文:」の後ろはコアが組んだ文 (名前の候補が添えてあれば、その名前のまま答えさせる)。
     */
    private fun prompt(text: String): String = """
        あなたはアイドルの楽曲を探す検索欄の文を、条件の JSON に直す係です。
        文に書かれていることだけを入れ、推測で足さないでください。名前は文に書かれた文字のまま入れます。
        JSON だけを 1 つ答え、説明は書かないでください。鍵は次のとおりで、当てはまらない鍵は省きます。
        {
          "singers": [持ち歌として歌うアイドル・ユニットの名前],
          "performers": [ライブでその曲を歌った人の名前],
          "venues": [会場名],
          "lives": [ライブ名],
          "lyricists": [作詞者], "composers": [作曲者], "arrangers": [編曲者],
          "cdNames": [CD・CDシリーズの名前],
          "yearFrom": 西暦の数, "yearTo": 西暦の数,
          "yearIsPerformance": 年がライブで歌った年なら true、曲が出た年なら false,
          "joint": 合同ライブなら true,
          "firstTime": 初披露なら true,
          "songTypes": ["solo" | "unit" | "all" | "cover" | "tie_in"],
          "streaming": "available" (配信中) | "unreleased" (未解禁),
          "services": ["apple_music" | "spotify" | "youtube_music" | "amazon_music" | "line_music"],
          "collected": 現地で聴いた曲なら true、まだなら false,
          "favorite": お気に入りなら true,
          "sort": "performance" (よく歌われる順) | "release" (新しい順) | "kana" (五十音順) | "first_performance" (初披露順),
          "sortAscending": 昇順なら true,
          "titleWords": [曲名に含まれる語]
        }
    """.trimIndent() + "\n文: " + text

    /** 答えの JSON (前後に地の文や ``` が付いていてもよい) を形に読む。読めなければ null。 */
    internal fun parse(answer: String): SongSearchAiShape? {
        val start = answer.indexOf('{')
        val end = answer.lastIndexOf('}')
        if (start < 0 || end <= start) return null
        val o = try {
            JSONObject(answer.substring(start, end + 1))
        } catch (_: Exception) {
            return null
        }
        fun strings(key: String): List<String> {
            val a: JSONArray = o.optJSONArray(key) ?: return emptyList()
            return (0 until a.length()).mapNotNull { a.optString(it, "").trim().takeIf(String::isNotEmpty) }
        }
        fun int(key: String): Int? = if (o.has(key) && !o.isNull(key)) o.optInt(key).takeIf { it > 0 } else null
        fun bool(key: String): Boolean? = if (o.has(key) && !o.isNull(key)) o.optBoolean(key) else null
        fun string(key: String): String? = if (o.has(key) && !o.isNull(key)) o.optString(key).trim().ifEmpty { null } else null
        return SongSearchAiShape(
            singers = strings("singers"),
            performers = strings("performers"),
            venues = strings("venues"),
            lives = strings("lives"),
            lyricists = strings("lyricists"),
            composers = strings("composers"),
            arrangers = strings("arrangers"),
            cdNames = strings("cdNames"),
            yearFrom = int("yearFrom"),
            yearTo = int("yearTo"),
            yearIsPerformance = bool("yearIsPerformance") ?: false,
            joint = bool("joint") ?: false,
            firstTime = bool("firstTime") ?: false,
            songTypes = strings("songTypes"),
            streaming = string("streaming"),
            services = strings("services"),
            collected = bool("collected"),
            favorite = bool("favorite") ?: false,
            sort = string("sort"),
            sortAscending = bool("sortAscending"),
            titleWords = strings("titleWords")
        )
    }
}
