package com.fugaif.imaslivedb.data.community

import com.fugaif.imaslivedb.data.net.WorkerHttpClient
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONObject
import uniffi.imas_core.CollectionShareLink
import uniffi.imas_core.collectionShareParseLink
import uniffi.imas_core.collectionShareParseLinks
import java.io.IOException

/**
 * 回収率と未回収の一覧のシェアのリンク (`imas-live-api/src/routes/collection_shares.ts`)。
 * 送る中身と応答の読み方はコア (`collection_share.rs`)。iOS `CollectionShareAPI` と対。
 */
class CollectionShareApi(private val http: WorkerHttpClient) {
    /** 置ける数がいっぱい。 */
    class FullException : IOException("too many shares")

    suspend fun create(json: String): CollectionShareLink = withContext(Dispatchers.IO) {
        val res = http.request("POST", PATH, JSONObject(json))
        if (res.code == 409) throw FullException()
        if (!res.isSuccess) throw IOException("HTTP ${res.code}")
        collectionShareParseLink(res.body.orEmpty()) ?: throw IOException("unreadable link")
    }

    suspend fun mine(): List<CollectionShareLink> = withContext(Dispatchers.IO) {
        val res = http.request("GET", PATH)
        if (!res.isSuccess) throw IOException("HTTP ${res.code}")
        collectionShareParseLinks(res.body.orEmpty()) ?: throw IOException("unreadable links")
    }

    suspend fun delete(id: String): Unit = withContext(Dispatchers.IO) {
        val res = http.request("DELETE", "$PATH/$id")
        // 404 はもう消えている。
        if (!res.isSuccess && res.code != 404) throw IOException("HTTP ${res.code}")
    }

    private companion object {
        const val PATH = "/me/collection-shares"
    }
}
