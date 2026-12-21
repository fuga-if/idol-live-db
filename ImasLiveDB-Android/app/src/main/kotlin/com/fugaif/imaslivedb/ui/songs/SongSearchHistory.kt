package com.fugaif.imaslivedb.ui.songs

import android.content.Context
import org.json.JSONArray

/**
 * 楽曲の検索欄で確定した文の履歴 (端末の中だけ)。新しい順に最大 [LIMIT] 件。同じ文は先頭に寄せる。
 */
object SongSearchHistory {
    private const val PREFS = "song_search_history"
    private const val KEY = "texts"
    private const val LIMIT = 5

    fun load(context: Context): List<String> {
        val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY, null) ?: return emptyList()
        return runCatching {
            val array = JSONArray(raw)
            (0 until array.length()).map { array.getString(it) }
        }.getOrDefault(emptyList())
    }

    /** 文を先頭に足して保存し、新しい履歴を返す。空の文は足さない。 */
    fun add(context: Context, text: String): List<String> {
        val trimmed = text.trim()
        val current = load(context)
        if (trimmed.isEmpty()) return current
        val next = (listOf(trimmed) + current.filter { it != trimmed }).take(LIMIT)
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY, JSONArray(next).toString())
            .apply()
        return next
    }
}
