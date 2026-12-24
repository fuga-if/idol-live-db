package com.fugaif.imaslivedb.data.db

import android.content.Context
import androidx.room.Room
import androidx.room.testing.MigrationTestHelper
import androidx.sqlite.db.SupportSQLiteDatabase
import androidx.sqlite.db.framework.FrameworkSQLiteOpenHelperFactory
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

/**
 * Room の移行 ([AppDatabase.ALL_MIGRATIONS]) を、配布済みの旧版の DB から最新版まで流して確かめる。
 *
 * 旧版の DB は `app/schemas` の JSON (= その版で Room が作った形) から組み立てる。
 * 確かめることは 2 つ。
 *  - 移行後の形が最新版の宣言 (`@Entity`) と厳密に一致する。Room 2.6.1 は列も索引も
 *    厳密に照合するので、ずれた端末は起動のたびに落ち、データ消去でしか抜けられない。
 *  - 端末ローカルにしかない表 (user_marks / personal_tags / expenses) の行が残る。
 *
 * 照合は 2 通りで行う。[MigrationTestHelper.runMigrationsAndValidate] (最新版の JSON と照合) と、
 * 本番と同じ `Room.databaseBuilder` で開く経路 (生成された `AppDatabase_Impl` の照合)。
 */
@RunWith(RobolectricTestRunner::class)
class AppDatabaseMigrationTest {

    @get:Rule
    val helper = MigrationTestHelper(
        InstrumentationRegistry.getInstrumentation(),
        AppDatabase::class.java,
        emptyList(),
        FrameworkSQLiteOpenHelperFactory()
    )

    private val context: Context get() = InstrumentationRegistry.getInstrumentation().targetContext

    /** 配布済みの Room 4 / 7 の端末は、この版を通って上がってくる (MIGRATION_9_10 が索引を作る)。 */
    @Test fun migrates9ToLatest() = assertMigrates(from = 9)

    /** 配布済みの版 (11 / 12)。 */
    @Test fun migrates11ToLatest() = assertMigrates(from = 11)

    @Test fun migrates12ToLatest() = assertMigrates(from = 12)

    @Test fun migrates13ToLatest() = assertMigrates(from = 13)

    @Test fun migrates15ToLatest() = assertMigrates(from = 15)

    /** v10〜v18 を新規に作った端末には索引が無い。MIGRATION_18_19 が作る。 */
    @Test fun migrates18ToLatest() = assertMigrates(from = 18)

    @Test fun migrates19ToLatest() = assertMigrates(from = 19)

    @Test fun migrates21ToLatest() = assertMigrates(from = 21)

    /** P名刺の 2 表 (MIGRATION_26_27) を足しても、端末ローカルの行は残る。 */
    @Test fun migrates26ToLatest() = assertMigrates(from = 26)

    /** P名刺の書体と自分の QR の列 (MIGRATION_27_28) を足しても、端末ローカルの行は残る。 */
    @Test fun migrates27ToLatest() = assertMigrates(from = 27)

    /** プロフィール帳の列 (MIGRATION_28_29) を足しても、端末ローカルの行は残る。 */
    @Test fun migrates28ToLatest() = assertMigrates(from = 28)

    /** 直前の版。書体の列をデザインに改める (MIGRATION_29_30) ときも、端末ローカルの行は残る。 */
    @Test fun migrates29ToLatest() = assertMigrates(from = 29)

    /** 会った記録の表 (MIGRATION_34_35) を足しても、端末ローカルの行は残る。 */
    @Test fun migrates34ToLatest() = assertMigrates(from = 34)

    /** 会った記録の中身の列 (MIGRATION_35_36) を足しても、端末ローカルの行は残る。 */
    @Test fun migrates35ToLatest() = assertMigrates(from = 35)

    /** 公演の演者の表 (MIGRATION_36_37) を足しても、端末ローカルの行は残る。 */
    @Test fun migrates36ToLatest() = assertMigrates(from = 36)

    /** アイドルのサブ属性の列 (MIGRATION_37_38) を足しても、端末ローカルの行は残る。 */
    @Test fun migrates37ToLatest() = assertMigrates(from = 37)

    /** アイドルの項目・髪型の表 (MIGRATION_38_39) を足しても、端末ローカルの行は残る。 */
    @Test fun migrates38ToLatest() = assertMigrates(from = 38)

    /** 直前の版。曲の項目の表 (MIGRATION_43_44) を足しても、端末ローカルの行は残る。 */
    @Test fun migrates43ToLatest() = assertMigrates(from = 43)

    /**
     * 会った記録に中身 (v36) を足す前の記録は、名刺の行の中身で埋める (iOS
     * testCardMeetingPayloadIsBackfilledFromCardRow と対)。
     */
    @Test
    fun migrating35To36BackfillsPayloadFromCardRow() {
        val name = "card_meeting_payload_35.sqlite"
        helper.createDatabase(name, 35).use {
            it.execSQL(
                "INSERT INTO received_producer_cards (id, payload, source, show_id, show_date, memo, received_at, updated_at) " +
                    "VALUES ('c1', 'AQ_now', 'app', NULL, NULL, NULL, '2026-10-05T12:00:00Z', '2026-10-05T12:00:00Z')"
            )
            it.execSQL(
                "INSERT INTO received_card_meetings (id, card_id, show_id, show_date, via, met_at) " +
                    "VALUES ('x1', 'c1', NULL, NULL, 'nearby', '2026-12-01T12:00:00Z')"
            )
        }
        helper.runMigrationsAndValidate(name, 36, true, AppDatabase.MIGRATION_35_36).use { db ->
            db.query("SELECT payload FROM received_card_meetings ORDER BY id").use { c ->
                val rows = buildList { while (c.moveToNext()) add(c.getString(0)) }
                assertEquals(listOf("AQ_now"), rows)
            }
        }
    }

    /**
     * 会った記録 (v35) を足す前に受け取った名刺は、名刺の行から 1 回目の記録を作る (受け取り方は不明、紙の名刺は紙)。
     * 自分の名刺には名刺 id が入る (iOS testCardMeetingsAreBackfilledFromOldRows と対)。
     */
    @Test
    fun migrating34To35BackfillsMeetings() {
        val name = "producer_card_meetings_34.sqlite"
        helper.createDatabase(name, 34).use {
            it.execSQL(
                "INSERT INTO my_producer_card (id, name, message, links_json, hidden_fields, updated_at) " +
                    "VALUES ('me', 'ふがP', '', '[]', '', '2026-10-06T00:00:00Z')"
            )
            it.execSQL(
                "INSERT INTO received_producer_cards (id, payload, source, show_id, show_date, memo, received_at, updated_at) " +
                    "VALUES ('c1', 'AQ_a', 'app', 'sh_1', '2026-10-05', NULL, '2026-10-05T12:00:00Z', '2026-10-05T12:00:00Z'), " +
                    "('c2', 'AQ_b', 'paper', NULL, NULL, NULL, '2026-10-06T12:00:00Z', '2026-10-06T12:00:00Z')"
            )
        }
        helper.runMigrationsAndValidate(name, 35, true, AppDatabase.MIGRATION_34_35).use { db ->
            db.query("SELECT id, show_id, via, met_at FROM received_card_meetings ORDER BY id").use { c ->
                c.moveToFirst()
                assertEquals(uniffi.imas_core.cardFirstMeetingId("c1"), c.getString(0))
                assertEquals("sh_1", c.getString(1))
                assertTrue("古い行は受け取り方が不明", c.isNull(2))
                assertEquals("2026-10-05T12:00:00Z", c.getString(3))
                c.moveToNext()
                assertEquals(uniffi.imas_core.cardFirstMeetingId("c2"), c.getString(0))
                assertEquals("paper", c.getString(2))
            }
            db.query("SELECT card_id FROM my_producer_card").use { c ->
                c.moveToFirst()
                assertTrue(uniffi.imas_core.producerCardIdIsValid(c.getString(0)))
            }
        }
    }

    /** 直前の版。担当の選択の列 (MIGRATION_33_34) を足しても、端末ローカルの行は残る。 */
    @Test fun migrates33ToLatest() = assertMigrates(from = 33)

    /**
     * 担当の選択 (v34) を足す前の自分の名刺は「まだ選んでいない」として読む
     * (iOS testOldMyCardRowReadsOshiChoiceAsUnchosen と対)。
     */
    @Test
    fun migrating33To34ReadsOshiChoiceAsUnchosen() {
        val name = "producer_card_oshi_33.sqlite"
        helper.createDatabase(name, 33).use {
            it.execSQL(
                "INSERT INTO my_producer_card (id, name, message, links_json, hidden_fields, updated_at) " +
                    "VALUES ('me', 'ふがP', 'よろしく', '[]', '', '2026-10-06T00:00:00Z')"
            )
        }
        helper.runMigrationsAndValidate(name, 34, true, AppDatabase.MIGRATION_33_34).use { db ->
            db.query("SELECT name, card_oshi_json FROM my_producer_card").use { c ->
                c.moveToFirst()
                assertEquals("ふがP", c.getString(0))
                assertTrue(c.isNull(1))
            }
        }
        assertEquals(null, com.fugaif.imaslivedb.data.model.MyProducerCard.empty().cardOshiChoice)
    }

    /**
     * 名前の書体 (v28) を選んでいた自分の名刺は、デザイン (v30) に上げても選んだもの (書体のキー) と
     * ほかの中身が残り、近いデザインに読み替わる (iOS testNameFontColumnBecomesDesign と対)。
     */
    @Test
    fun migrating29To30RenamesNameFontToDesign() {
        val name = "producer_card_design_29.sqlite"
        helper.createDatabase(name, 29).use {
            it.execSQL(
                "INSERT INTO my_producer_card (id, name, message, since_year, links_json, hidden_fields, updated_at, " +
                    "name_font, qr_url, profile_json) VALUES ('me', 'ふがP', 'よろしく', 2014, '[]', 'next', " +
                    "'2026-10-06T00:00:00Z', 'mincho', 'https://example.com/p', '{}')"
            )
        }
        helper.runMigrationsAndValidate(name, 30, true, AppDatabase.MIGRATION_29_30).use { db ->
            db.query(
                "SELECT name, message, since_year, hidden_fields, design, qr_url, profile_json FROM my_producer_card"
            ).use { c ->
                c.moveToFirst()
                assertEquals(
                    listOf("ふがP", "よろしく", "2014", "next", "mincho", "https://example.com/p", "{}"),
                    (0..6).map { c.getString(it) }
                )
            }
        }
        val mine = com.fugaif.imaslivedb.data.model.MyProducerCard.empty().copy(design = "mincho")
        assertEquals(uniffi.imas_core.CardDesign.FORMAL, mine.cardDesign)
    }

    /** v29 で足した列は、上がってきた端末の自分の名刺を変えない (プロフィール帳はまだ作っていない = 空)。 */
    @Test
    fun migrating28To29KeepsMyCardAndAddsProfile() {
        val name = "producer_card_profile_28.sqlite"
        helper.createDatabase(name, 28).use {
            it.execSQL(
                "INSERT INTO my_producer_card (id, name, message, links_json, hidden_fields, updated_at, name_font, qr_url) " +
                    "VALUES ('me', 'ふがP', 'よろしく', '[]', 'next', '2026-10-06T00:00:00Z', 'mincho', 'https://example.com/p')"
            )
        }
        helper.runMigrationsAndValidate(name, 29, true, AppDatabase.MIGRATION_28_29).use { db ->
            db.query("SELECT name, name_font, qr_url, profile_json FROM my_producer_card").use { c ->
                c.moveToFirst()
                assertEquals(
                    listOf("ふがP", "mincho", "https://example.com/p", ""),
                    (0..3).map { c.getString(it) }
                )
            }
        }
    }

    /** v28 で足した列は、上がってきた端末の自分の名刺を変えない (書体は既定 = 空、自分の QR は無し)。 */
    @Test
    fun migrating27To28KeepsMyCardAndAddsFontAndQr() {
        val name = "producer_card_font_27.sqlite"
        helper.createDatabase(name, 27).use {
            it.execSQL(
                "INSERT INTO my_producer_card (id, name, message, links_json, hidden_fields, updated_at) " +
                    "VALUES ('me', 'ふがP', 'よろしく', '[]', 'next', '2026-10-06T00:00:00Z')"
            )
        }
        helper.runMigrationsAndValidate(name, 28, true, AppDatabase.MIGRATION_27_28).use { db ->
            db.query("SELECT name, message, hidden_fields, name_font, qr_url FROM my_producer_card").use { c ->
                c.moveToFirst()
                assertEquals(listOf("ふがP", "よろしく", "next", ""), (0..3).map { c.getString(it) })
                assertTrue("自分の QR は無し", c.isNull(4))
            }
        }
    }

    /** v27 で足した P名刺の表は、上がってきた端末で空のまま読み書きできる (索引も作られる)。 */
    @Test
    fun migrating26To27CreatesProducerCardTables() {
        val name = "producer_cards_26.sqlite"
        helper.createDatabase(name, 26).close()
        helper.runMigrationsAndValidate(name, 27, true, AppDatabase.MIGRATION_26_27).use { db ->
            db.execSQL(
                "INSERT INTO received_producer_cards (id, payload, received_at, updated_at) " +
                    "VALUES ('c1', 'AQ', '2026-10-06T00:00:00Z', '2026-10-06T00:00:00Z')"
            )
            db.execSQL("INSERT INTO my_producer_card (id, name, updated_at) VALUES ('me', 'ふがP', '2026-10-06T00:00:00Z')")
            db.query("SELECT source FROM received_producer_cards").use { c ->
                c.moveToFirst()
                assertEquals("既定は app", "app", c.getString(0))
            }
            db.query("SELECT message, links_json, hidden_fields FROM my_producer_card").use { c ->
                c.moveToFirst()
                assertEquals(listOf("", "[]", ""), listOf(c.getString(0), c.getString(1), c.getString(2)))
            }
            db.query("SELECT name FROM sqlite_master WHERE type = 'index' AND name = 'idx_received_producer_cards_payload'")
                .use { assertEquals(1, it.count) }
        }
    }

    /**
     * v20 で足した声優の表は、上がってきた端末では空。最後に取り込んだ seed の指紋を消して、
     * 次の起動で同梱の seed から入れ直させる (版番号は残す)。
     */
    @Test
    fun migrating19To20ForcesTheNextReseed() {
        val name = "reseed_19.sqlite"
        helper.createDatabase(name, 19).use {
            it.execSQL("INSERT INTO meta (key, value) VALUES ('data_version', '88'), ('content_hash', 'abc')")
        }
        helper.runMigrationsAndValidate(name, 20, true, AppDatabase.MIGRATION_19_20).use { db ->
            db.query("SELECT key, value FROM meta ORDER BY key").use { c ->
                val rows = buildList { while (c.moveToNext()) add(c.getString(0) to c.getString(1)) }
                assertEquals(listOf("data_version" to "88"), rows)
            }
            assertEquals(0, count(db, "idol_voice_actors"))
        }
    }

    private fun assertMigrates(from: Int) {
        val validated = "validated_$from.sqlite"
        helper.createDatabase(validated, from).use { insertLocalOnlyRows(it, from) }
        helper.runMigrationsAndValidate(validated, LATEST, true, *AppDatabase.ALL_MIGRATIONS)
            .use { assertLocalOnlyRowsSurvive(it, from) }

        // 本番の起動と同じ経路 (onUpgrade → 生成コードの照合) でも落ちないこと。
        val opened = "opened_$from.sqlite"
        helper.createDatabase(opened, from).use { insertLocalOnlyRows(it, from) }
        val room = Room.databaseBuilder(context, AppDatabase::class.java, opened)
            .addMigrations(*AppDatabase.ALL_MIGRATIONS)
            .allowMainThreadQueries()
            .build()
        try {
            assertLocalOnlyRowsSurvive(room.openHelper.writableDatabase, from)
        } finally {
            room.close()
        }
    }

    private fun insertLocalOnlyRows(db: SupportSQLiteDatabase, version: Int) {
        db.execSQL(
            "INSERT INTO user_marks (entity_type, entity_id, kind, bool_value, text_value, updated_at) " +
                "VALUES ('idol', 'ml_miki', 'pick', 1, NULL, '2026-01-01T00:00:00Z')"
        )
        db.execSQL(
            "INSERT INTO personal_tags (entity_type, entity_id, tag_name, created_at) " +
                "VALUES ('song', 'as_ready', '推し曲', '2026-01-01T00:00:00Z')"
        )
        if (version >= EXPENSES_SINCE) {
            db.execSQL(
                "INSERT INTO expenses (id, date, category, amount, show_id, event_id, note, updated_at) " +
                    "VALUES ('e1', '2026-01-01', 'ticket', 12000, NULL, NULL, NULL, '2026-01-01T00:00:00Z')"
            )
        }
    }

    private fun assertLocalOnlyRowsSurvive(db: SupportSQLiteDatabase, from: Int) {
        assertEquals("user_marks が消えた", 1, count(db, "user_marks"))
        assertEquals("personal_tags が消えた", 1, count(db, "personal_tags"))
        assertEquals("expenses が消えた", if (from >= EXPENSES_SINCE) 1 else 0, count(db, "expenses"))
    }

    private fun count(db: SupportSQLiteDatabase, table: String): Int =
        db.query("SELECT COUNT(*) FROM $table").use { it.moveToFirst(); it.getInt(0) }

    private companion object {
        /** `@Database(version = …)` と同じ値。版を上げたらここも上げる。 */
        const val LATEST = 44

        /** 家計簿 (expenses) を作った版 (MIGRATION_16_17)。 */
        const val EXPENSES_SINCE = 17
    }
}
