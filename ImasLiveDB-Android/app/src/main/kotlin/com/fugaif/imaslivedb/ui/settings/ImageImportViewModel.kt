package com.fugaif.imaslivedb.ui.settings

import android.app.Application
import android.net.Uri
import androidx.lifecycle.AndroidViewModel
import com.fugaif.imaslivedb.data.image.BulkImageImporter
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.text
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** 一括インポート/型紙の対象。UI 文言・ファイル名・呼ぶ API がこれで決まる。 */
enum class ImageImportTarget(
    val templateFileName: String,
    /**
     * URL の欄にはじめから入れておく値 (CONTRIBUTING §2)。利用者が「インポート」を押すまでは読みに行かない。
     * iOS `BulkImageImporter.defaultIdolSourceURL` と同じ。ブランドとユニットは決まった URL が無い。
     */
    val defaultSourceUrl: String = "",
) {
    IDOL(
        "idol_images_template.json",
        defaultSourceUrl = "https://gist.githubusercontent.com/fuga-if/671b1c838f8f1e2fa6697d1852d6cca3/raw/idol_square_images.json",
    ),
    BRAND("brand_images_template.json"),
    UNIT("unit_images_template.json");

    val label: String
        get() = when (this) {
            IDOL -> L10n.Mypage.imageImportTargetIdol.text()
            BRAND -> L10n.Mypage.imageImportTargetBrand.text()
            UNIT -> L10n.Mypage.imageImportTargetUnit.text()
        }
}

/**
 * キャラクター画像の一括インポート・型紙の書き出し・全削除。
 *
 * 実行はアプリのスコープで行い、進捗は取り込み器 (アプリで 1 つ) が持つ。画面のスコープで
 * 走らせていたので、画面を離れると取り込みが途中で止まっていた。戻ってくれば進捗が見える。
 */
class ImageImportViewModel(app: Application) : AndroidViewModel(app) {

    private val module = AppModule.from(app)
    private val importer: BulkImageImporter = module.bulkImageImporter

    val state: StateFlow<BulkImageImporter.State> = importer.state

    private val banners = module.eventBannerStore

    /** ライブのバナーの取り込み状態 (件数・取り込み元・最後に読み込んだ時刻)。 */
    val bannerState: StateFlow<com.fugaif.imaslivedb.data.image.EventBannerStore.State> = banners.state

    /** ライブのバナーの JSON の URL を覚えて、すぐに読み込む。以後はアプリを開いたときに 1 日 1 回読み直す。 */
    fun setBannerSource(url: String) {
        module.appScope.launch { banners.setSource(url) }
    }

    fun import(target: ImageImportTarget, url: String) {
        module.appScope.launch {
            when (target) {
                ImageImportTarget.IDOL -> importer.importIdolImages(url)
                ImageImportTarget.BRAND -> importer.importBrandImages(url)
                ImageImportTarget.UNIT -> importer.importUnitImages(url)
            }
        }
    }

    /** 型紙 JSON (組み立てはコアが唯一の正) を SAF で選ばれた [uri] に書き出す。 */
    fun saveTemplate(target: ImageImportTarget, uri: Uri) {
        module.appScope.launch {
            val json = when (target) {
                ImageImportTarget.IDOL -> importer.idolTemplateJson()
                ImageImportTarget.BRAND -> importer.brandTemplateJson()
                ImageImportTarget.UNIT -> importer.unitTemplateJson()
            }
            withContext(Dispatchers.IO) {
                getApplication<Application>().contentResolver.openOutputStream(uri)?.use {
                    it.write(json.toByteArray(Charsets.UTF_8))
                }
            }
        }
    }

    fun clearAll() {
        module.appScope.launch {
            importer.clearAllImages()
            // ライブのバナーも消し、取り込み元の URL も外す (残すと次に開いたときに取り直す)。
            banners.clearAll()
        }
    }
}
