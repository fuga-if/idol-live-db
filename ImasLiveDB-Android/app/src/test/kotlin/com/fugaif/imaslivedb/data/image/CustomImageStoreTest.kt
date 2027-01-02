package com.fugaif.imaslivedb.data.image

import android.graphics.Bitmap
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment

/** 自分で入れた画像と、一括インポートで入れた画像の見分け (iOS testIdolImportKeepsOwnImages と対)。 */
@RunWith(RobolectricTestRunner::class)
class CustomImageStoreTest {

    private val context get() = RuntimeEnvironment.getApplication()
    private val bitmap: Bitmap get() = Bitmap.createBitmap(4, 4, Bitmap.Config.ARGB_8888)

    @Test
    fun importedImageIsNotOwn() = runBlocking {
        val store = CustomImageStore(context)
        assertFalse(store.hasOwnImage("idol_none"))

        store.saveImage(bitmap, "idol_imported")
        assertFalse(store.hasOwnImage("idol_imported"))

        store.addImage(bitmap, "idol_own")
        assertTrue(store.hasOwnImage("idol_own"))

        // 取り込んだ画像に自分の画像を足したら、自分の画像があるものとして残す。
        store.addImage(bitmap, "idol_imported")
        assertTrue(store.hasOwnImage("idol_imported"))
    }

    /** 取り込み直しても 1 枚のまま。印はファイルに付くので、アプリを開き直しても見分けられる。 */
    @Test
    fun markSurvivesReopen() = runBlocking {
        val store = CustomImageStore(context)
        store.saveImage(bitmap, "idol_imported")
        store.saveImage(bitmap, "idol_imported")

        val reopened = CustomImageStore(context)
        assertEquals(1, reopened.imageFiles("idol_imported").size)
        assertFalse(reopened.hasOwnImage("idol_imported"))
    }
}
