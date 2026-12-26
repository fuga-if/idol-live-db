package com.fugaif.imaslivedb.data.chatgpt

import com.fugaif.imaslivedb.data.core.SnapshotStoreProvider
import com.fugaif.imaslivedb.data.model.JstDay
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.text
import uniffi.imas_core.NaturalSearchAnswer
import uniffi.imas_core.NaturalSearchTurn

/** 自然文検索 1 回ぶん。往復は [ChatGptPlanTaskRunner]、判断はコア (`agent::tools::natural_search`)。iOS `NaturalSearchRunner`。 */
class NaturalSearchRunner(
    private val tasks: ChatGptPlanTaskRunner,
    private val snapshots: SnapshotStoreProvider,
) {
    /**
     * @param history 前のやり取り (古い順)。続けて聞くとき、コアが先に積む。
     * @param onProgress いま何を調べているかの一言 (コアの文言)。
     */
    suspend fun run(
        query: String,
        history: List<NaturalSearchTurn> = emptyList(),
        onProgress: (String) -> Unit,
    ): NaturalSearchAnswer {
        val today = JstDay.today()
        val request = snapshots.query { store -> store.naturalSearchChatRequest(query, history, today) }
            ?: throw ChatGptPlanTaskException(L10n.Errors.chatgptSearchLength.text())
        return tasks.run(request, onProgress) { input, items, text ->
            val step = snapshots.query { store -> store.naturalSearchStep(input, items, text, today) }
            step.answer?.let { ChatGptPlanTaskRunner.Outcome.Finished(it) }
                ?: ChatGptPlanTaskRunner.Outcome.Next(step.nextInput)
        }
    }
}
