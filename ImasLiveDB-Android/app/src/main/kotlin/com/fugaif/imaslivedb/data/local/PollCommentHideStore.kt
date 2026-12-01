package com.fugaif.imaslivedb.data.local

import android.content.Context
import uniffi.imas_core.PollCommentLocalHides

/** ひとことの「非表示」を覚える場所。端末にだけ置き、サーバーには送らない (docs/POLL-COMMENTS.md)。 */
interface PollCommentHideStoring {
    fun load(): PollCommentLocalHides
    fun save(hides: PollCommentLocalHides)
}

/**
 * SharedPreferences に置く実装 (iOS `PollCommentHideStore`)。お題をまたいで同じ
 * (書き手ごとの非表示はどのお題にも効く)。
 */
class PollCommentHideStore(context: Context) : PollCommentHideStoring {
    private val prefs = context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    override fun load(): PollCommentLocalHides = PollCommentLocalHides(
        commentIds = read(COMMENTS_KEY),
        authorPublicIds = read(AUTHORS_KEY)
    )

    override fun save(hides: PollCommentLocalHides) {
        prefs.edit()
            .putString(COMMENTS_KEY, hides.commentIds.takeLast(CAP).joinToString(SEPARATOR))
            .putString(AUTHORS_KEY, hides.authorPublicIds.takeLast(CAP).joinToString(SEPARATOR))
            .apply()
    }

    private fun read(key: String): List<String> =
        prefs.getString(key, null)?.split(SEPARATOR)?.filter { it.isNotEmpty() } ?: emptyList()

    private companion object {
        const val PREFS_NAME = "imas_poll_comment_hides"
        const val COMMENTS_KEY = "poll_comment_hidden_ids_v1"
        const val AUTHORS_KEY = "poll_comment_hidden_authors_v1"

        /** 古いものから捨てる上限 (端末に溜め込みすぎない)。 */
        const val CAP = 2000

        /** id は英数字と - _ だけ (サーバーが振る) なので改行で区切る。 */
        const val SEPARATOR = "\n"
    }
}
