// 生成物: i18n/catalog/timeline.json → python3 tools/i18n/i18n.py generate。手で直さない。
package com.fugaif.imaslivedb.i18n.generated

import com.fugaif.imaslivedb.R
import com.fugaif.imaslivedb.i18n.DisplayText

/** i18n/catalog/timeline.json の文言。L10n.Timeline から引く (iOS の L10n.Timeline と同じ名前)。 */
object L10nTimeline {
    /** 全ブランド — 絞らない札 */
    val allBrands: DisplayText get() = DisplayText.Res(R.string.timeline_all_brands)
    /** このブランドにはまだライブ・楽曲の日付が登録されていません。 — 年表 */
    val emptyMessage: DisplayText get() = DisplayText.Res(R.string.timeline_empty_message)
    /** 年表を描けるデータがありません — 年表 */
    val emptyTitle: DisplayText get() = DisplayText.Res(R.string.timeline_empty_title)
    /** 今へ — 今日の位置へ動かす */
    val jumpNow: DisplayText get() = DisplayText.Res(R.string.timeline_jump_now)
    /** {brand}の年表 — 画面の題 — 引数: brand (string) */
    fun titleBrand(brand: String): DisplayText = DisplayText.Res(R.string.timeline_title_brand, listOf(brand))
    /** 表示倍率 — 読み上げ */
    val zoomA11y: DisplayText get() = DisplayText.Res(R.string.timeline_zoom_a11y)
    /** 標準 — 倍率のメニュー */
    val zoomDefault: DisplayText get() = DisplayText.Res(R.string.timeline_zoom_default)
    /** 全体を表示 — 倍率のメニュー */
    val zoomFit: DisplayText get() = DisplayText.Res(R.string.timeline_zoom_fit)
    /** 拡大 — 倍率のメニュー */
    val zoomIn: DisplayText get() = DisplayText.Res(R.string.timeline_zoom_in)
}
