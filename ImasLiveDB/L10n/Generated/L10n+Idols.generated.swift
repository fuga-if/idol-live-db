// 生成物: i18n/catalog/idols.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/idols.json の文言 (表 Idols)
    enum Idols {
        /// 追加 — ギャラリーの見出し右の、画像を選んで足すボタン
        static var galleryActionAdd: LocalizedStringResource {
            LocalizedStringResource("idols.gallery.action.add", defaultValue: "追加", table: "Idols", bundle: L10n.bundle)
        }
        /// 削除 — ギャラリーの画像の長押しメニュー。画像を消す
        static var galleryActionDelete: LocalizedStringResource {
            LocalizedStringResource("idols.gallery.action.delete", defaultValue: "削除", table: "Idols", bundle: L10n.bundle)
        }
        /// {label}にする — 汎用ギャラリー (GallerySectionView、今はユニット詳細) の長押しメニュー。label は呼称 (既定は gallery.primary_badge =「アイコン」) — 引数: label (string)
        static func galleryActionSetPrimaryLabel(label: String) -> LocalizedStringResource {
            LocalizedStringResource("idols.gallery.action.set_primary_label", defaultValue: "\(label)にする", table: "Idols", bundle: L10n.bundle)
        }
        /// 画像を追加すると、先頭の1枚が{label}になります。 — 汎用ギャラリー (GallerySectionView) で画像が無いときの説明。label は呼称 (既定は「アイコン」) — 引数: label (string)
        static func galleryEmptyHintLabel(label: String) -> LocalizedStringResource {
            LocalizedStringResource("idols.gallery.empty_hint_label", defaultValue: "画像を追加すると、先頭の1枚が\(label)になります。", table: "Idols", bundle: L10n.bundle)
        }
        /// 画像を追加すると、先頭の1枚が{label}になります。ホーム画面ウィジェットにも使えます。 — アイドルのギャラリーで画像が無いときの説明。label は呼称 (既定は「アイコン」) — 引数: label (string)
        static func galleryEmptyHintWidgetLabel(label: String) -> LocalizedStringResource {
            LocalizedStringResource("idols.gallery.empty_hint_widget_label", defaultValue: "画像を追加すると、先頭の1枚が\(label)になります。ホーム画面ウィジェットにも使えます。", table: "Idols", bundle: L10n.bundle)
        }
        /// ギャラリー — 取り込んだ画像のギャラリーの節の見出し (右に枚数)
        static var galleryHeader: LocalizedStringResource {
            LocalizedStringResource("idols.gallery.header", defaultValue: "ギャラリー", table: "Idols", bundle: L10n.bundle)
        }
        /// 長押しで{label}に設定・削除できます。 — 汎用ギャラリー (GallerySectionView) の下の操作の案内。label は呼称 (既定は「アイコン」) — 引数: label (string)
        static func galleryLongPressHintLabel(label: String) -> LocalizedStringResource {
            LocalizedStringResource("idols.gallery.long_press_hint_label", defaultValue: "長押しで\(label)に設定・削除できます。", table: "Idols", bundle: L10n.bundle)
        }
        /// 長押しで{label}設定・ウィジェットのスライドショー対象を切り替えられます。 — アイドルのギャラリーの下の操作の案内 — 引数: label (string)
        static func galleryLongPressHintWidgetLabel(label: String) -> LocalizedStringResource {
            LocalizedStringResource("idols.gallery.long_press_hint_widget_label", defaultValue: "長押しで\(label)設定・ウィジェットのスライドショー対象を切り替えられます。", table: "Idols", bundle: L10n.bundle)
        }
        /// アイコン — ギャラリーの先頭の画像に付くバッジ (その画像がアイコンになる)。iOS の GallerySectionView では呼称 (entityLabel) の既定値にも使う
        static var galleryPrimaryBadge: LocalizedStringResource {
            LocalizedStringResource("idols.gallery.primary_badge", defaultValue: "アイコン", table: "Idols", bundle: L10n.bundle)
        }
        /// スライドショーに入れる — ギャラリーの画像の長押しメニュー。ウィジェットのスライドショーに出す
        static var gallerySlideshowAdd: LocalizedStringResource {
            LocalizedStringResource("idols.gallery.slideshow.add", defaultValue: "スライドショーに入れる", table: "Idols", bundle: L10n.bundle)
        }
        /// スライドショー対象外 — ギャラリーの画像の右下の印の読み上げ。ウィジェットのスライドショーに出さない画像
        static var gallerySlideshowExcludedA11y: LocalizedStringResource {
            LocalizedStringResource("idols.gallery.slideshow.excluded.a11y", defaultValue: "スライドショー対象外", table: "Idols", bundle: L10n.bundle)
        }
        /// スライドショーから外す — ギャラリーの画像の長押しメニュー。ウィジェットのスライドショーに出さない
        static var gallerySlideshowRemove: LocalizedStringResource {
            LocalizedStringResource("idols.gallery.slideshow.remove", defaultValue: "スライドショーから外す", table: "Idols", bundle: L10n.bundle)
        }
        /// アイドル — 一覧の上の切り替え (アイドル / ユニット)
        static var listTabIdols: LocalizedStringResource {
            LocalizedStringResource("idols.list.tab.idols", defaultValue: "アイドル", table: "Idols", bundle: L10n.bundle)
        }
        /// ユニット — 一覧の上の切り替え (アイドル / ユニット)
        static var listTabUnits: LocalizedStringResource {
            LocalizedStringResource("idols.list.tab.units", defaultValue: "ユニット", table: "Idols", bundle: L10n.bundle)
        }
    }
}
