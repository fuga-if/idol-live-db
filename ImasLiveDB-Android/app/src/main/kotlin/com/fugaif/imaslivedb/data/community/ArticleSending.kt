package com.fugaif.imaslivedb.data.community

import uniffi.imas_core.ArticleRequest

/**
 * 記事 (用語辞典) の口。iOS `Domain/Ports/ArticleSending.swift` の移植。
 *
 * 送る中身 (メソッド・パス・問い合わせ・本文) はコアの `articleRequest` が決め、応答の JSON もコアが読む。
 * ここは 1 回ぶんを運ぶだけ。断られたときは [ArticleFailure] (番号と本文) を投げる
 * (保存の断り・食い違いを読むのはコアの `articleSaveOutcome`)。
 */
interface ArticleSending {
    /** 送って、応答の本文 (JSON) を返す。 */
    suspend fun send(request: ArticleRequest): String
}

/** サーバーに断られた (2xx でない)。[status] 0 は届かなかった (通信の失敗)。 */
class ArticleFailure(val status: Int, val body: String) : Exception("article failed: HTTP $status")
