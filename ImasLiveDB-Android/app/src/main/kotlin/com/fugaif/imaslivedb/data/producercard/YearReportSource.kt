package com.fugaif.imaslivedb.data.producercard

import android.content.Context
import com.fugaif.imaslivedb.data.model.JstDay
import com.fugaif.imaslivedb.data.model.UserMark
import com.fugaif.imaslivedb.data.repository.CollectionAttendance
import com.fugaif.imaslivedb.di.AppModule
import uniffi.imas_core.ExpenseEntry
import uniffi.imas_core.YearReport
import uniffi.imas_core.YearReportInput
import uniffi.imas_core.yearReportOfferYear

/**
 * 今年の P 活動報告の材料を引く (iOS `YearReportSource`)。参加マーク・担当・帳簿・サイリウム・名刺は端末、
 * 集計はコア (`yearReport`)。画像に焼く絵 (ジャケット・写真) は画面側 (`YearReportShareAssets`) で読む。
 */
object YearReportSource {
    /** 報告 1 年分と、色 (先頭の担当の色)。 */
    data class Loaded(
        val report: YearReport,
        /** 参加した公演のある年 (新しい順)。 */
        val years: List<Int>,
        val accentSeed: String?,
        val accentBrand: String?
    )

    /** 入口に出す年 (12 月は今年・1 月は去年。その年に参加が無ければ出さない)。 */
    suspend fun offerYear(context: Context): Int? {
        val year = yearReportOfferYear(JstDay.today())?.toInt() ?: return null
        return year.takeIf { it in years(context) }
    }

    /** 参加した公演のある年 (新しい順)。 */
    suspend fun years(context: Context): List<Int> {
        val module = AppModule.from(context)
        val db = module.database
        val showMarks = CollectionAttendance.marks(db, UserMark.SHOW)
        val eventMarks = CollectionAttendance.marks(db, UserMark.EVENT)
        return runCatching {
            module.snapshotStoreProvider.query { it.yearReportYears(showMarks, eventMarks, JstDay.today()) }
        }.getOrDefault(emptyList()).map { it.toInt() }
    }

    suspend fun load(context: Context, year: Int): Loaded? {
        val module = AppModule.from(context)
        val db = module.database
        val marks = module.userMarkRepository
        val showMarks = CollectionAttendance.marks(db, UserMark.SHOW)
        val eventMarks = CollectionAttendance.marks(db, UserMark.EVENT)
        val oshiIds = marks.pickedIdolIdList()
        val expenses = module.expenseRepository.getAll().map {
            ExpenseEntry(
                id = it.id, date = it.date, category = it.categoryValue, amount = it.amount,
                showId = it.showId, eventId = it.eventId, showLabel = null, note = it.note
            )
        }
        val name = module.producerCardRepository.myCard()?.name.orEmpty()
        val meetings = module.producerCardRepository.meetings().map { it.record }
        val input = YearReportInput(
            year = year.toUShort(), today = JstDay.today(), name = name, showMarks = showMarks, eventMarks = eventMarks,
            oshiIdolIds = oshiIds, collectionIncludesStream = marks.includeStreamInCollection,
            usesLedger = expenses.isNotEmpty(), expenses = expenses,
            glowstickMarks = marks.glowstickMarks(), cardMeetings = meetings
        )
        val report = runCatching { module.snapshotStoreProvider.query { it.yearReport(input) } }.getOrNull() ?: return null
        val lead = oshiIds.firstOrNull()?.let { module.idolRepository.fetchIdol(it) }
        return Loaded(
            report = report, years = years(context),
            accentSeed = lead?.color, accentBrand = lead?.brandId
        )
    }
}
