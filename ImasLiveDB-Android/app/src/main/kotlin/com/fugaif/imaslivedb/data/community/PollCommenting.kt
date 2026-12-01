package com.fugaif.imaslivedb.data.community

import uniffi.imas_core.PollCommentRequest

/**
 * お題のひとこと (公開コメント) の口。iOS `Domain/Ports/PollCommenting.swift` の移植。
 *
 * 送る中身 (メソッド・パス・問い合わせ・本文) はコアの `pollCommentRequest` が決め、応答の JSON もコアが読む。
 * ここは 1 回ぶんを運ぶだけ。断られたときは [PollCommentFailure] (番号と本文) を投げる
 * (どの断りかを読むのはコアの `pollCommentRejection`)。
 */
interface PollCommenting {
    /** 送って、応答の本文 (JSON) を返す。 */
    suspend fun send(request: PollCommentRequest): String
}

/** サーバーに断られた (2xx でない)。[status] 0 は届かなかった (通信の失敗)。 */
class PollCommentFailure(val status: Int, val body: String) : Exception("poll comment failed: HTTP $status")
