// 生成物: i18n/catalog/timeline.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/timeline.json の文言 (表 Timeline)
    enum Timeline {
        /// 全ブランド — 絞らない札
        static var allBrands: LocalizedStringResource {
            LocalizedStringResource("timeline.all_brands", defaultValue: "全ブランド", table: "Timeline", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// このブランドにはまだライブ・楽曲の日付が登録されていません。 — 年表
        static var emptyMessage: LocalizedStringResource {
            LocalizedStringResource("timeline.empty.message", defaultValue: "このブランドにはまだライブ・楽曲の日付が登録されていません。", table: "Timeline", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 年表を描けるデータがありません — 年表
        static var emptyTitle: LocalizedStringResource {
            LocalizedStringResource("timeline.empty.title", defaultValue: "年表を描けるデータがありません", table: "Timeline", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 今へ — 今日の位置へ動かす
        static var jumpNow: LocalizedStringResource {
            LocalizedStringResource("timeline.jump_now", defaultValue: "今へ", table: "Timeline", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {year}年{month}月 — 帯の始まりと終わり。読み上げ。month は月の数か名前 (monthLabel) — 引数: year (string), month (string)
        static func monthA11y(year: String, month: String) -> LocalizedStringResource {
            LocalizedStringResource("timeline.month.a11y", defaultValue: "\(year)年\(month)月", table: "Timeline", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {from}〜{to} — 帯の期間。読み上げ — 引数: from (string), to (string)
        static func periodA11y(from: String, to: String) -> LocalizedStringResource {
            LocalizedStringResource("timeline.period.a11y", defaultValue: "\(from)〜\(to)", table: "Timeline", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {brand}の年表 — 画面の題 — 引数: brand (string)
        static func titleBrand(brand: String) -> LocalizedStringResource {
            LocalizedStringResource("timeline.title_brand", defaultValue: "\(brand)の年表", table: "Timeline", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {from}年 〜 {to}年 — 年表 — 引数: from (int), to (int)
        static func yearRange(from: Int, to: Int) -> LocalizedStringResource {
            LocalizedStringResource("timeline.year_range", defaultValue: "\(String(from))年 〜 \(String(to))年", table: "Timeline", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 表示倍率 — 読み上げ
        static var zoomA11y: LocalizedStringResource {
            LocalizedStringResource("timeline.zoom.a11y", defaultValue: "表示倍率", table: "Timeline", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 標準 — 倍率のメニュー
        static var zoomDefault: LocalizedStringResource {
            LocalizedStringResource("timeline.zoom_default", defaultValue: "標準", table: "Timeline", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全体を表示 — 倍率のメニュー
        static var zoomFit: LocalizedStringResource {
            LocalizedStringResource("timeline.zoom_fit", defaultValue: "全体を表示", table: "Timeline", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 拡大 — 倍率のメニュー
        static var zoomIn: LocalizedStringResource {
            LocalizedStringResource("timeline.zoom_in", defaultValue: "拡大", table: "Timeline", locale: L10n.locale, bundle: L10n.bundle)
        }
    }
}
