// 生成物: i18n/catalog/nav.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/nav.json の文言 (表 Nav)
    enum Nav {
        /// コールガイド — 下のタブ・行き先の名前。imas-core の AppDestination::label と同じ文言にする (テストが見る)
        static var destinationCallGuide: LocalizedStringResource {
            LocalizedStringResource("nav.destination.call_guide", defaultValue: "コールガイド", table: "Nav", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// チャット — 下のタブ・行き先の名前。imas-core の AppDestination::label と同じ文言にする (テストが見る)
        static var destinationChat: LocalizedStringResource {
            LocalizedStringResource("nav.destination.chat", defaultValue: "チャット", table: "Nav", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// みんなの動き — 下のタブ・行き先の名前。imas-core の AppDestination::label と同じ文言にする (テストが見る)
        static var destinationCommunityActivity: LocalizedStringResource {
            LocalizedStringResource("nav.destination.community_activity", defaultValue: "みんなの動き", table: "Nav", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブ — 下のタブ・行き先の名前。imas-core の AppDestination::label と同じ文言にする (テストが見る)
        static var destinationEvents: LocalizedStringResource {
            LocalizedStringResource("nav.destination.events", defaultValue: "ライブ", table: "Nav", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// クイズ・ゲーム — 下のタブ・行き先の名前。imas-core の AppDestination::label と同じ文言にする (テストが見る)
        static var destinationGames: LocalizedStringResource {
            LocalizedStringResource("nav.destination.games", defaultValue: "クイズ・ゲーム", table: "Nav", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドル — 下のタブ・行き先の名前。imas-core の AppDestination::label と同じ文言にする (テストが見る)
        static var destinationIdols: LocalizedStringResource {
            LocalizedStringResource("nav.destination.idols", defaultValue: "アイドル", table: "Nav", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// みんなの投票 — 下のタブ・行き先の名前。imas-core の AppDestination::label と同じ文言にする (テストが見る)
        static var destinationPolls: LocalizedStringResource {
            LocalizedStringResource("nav.destination.polls", defaultValue: "みんなの投票", table: "Nav", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Pデスク — 下のタブ・行き先の名前。imas-core の AppDestination::label と同じ文言にする (テストが見る)。P = プロデューサー
        static var destinationProduce: LocalizedStringResource {
            LocalizedStringResource("nav.destination.produce", defaultValue: "Pデスク", table: "Nav", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// スケジュール — 下のタブ・行き先の名前。imas-core の AppDestination::label と同じ文言にする (テストが見る)
        static var destinationSchedule: LocalizedStringResource {
            LocalizedStringResource("nav.destination.schedule", defaultValue: "スケジュール", table: "Nav", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 楽曲 — 下のタブ・行き先の名前。imas-core の AppDestination::label と同じ文言にする (テストが見る)
        static var destinationSongs: LocalizedStringResource {
            LocalizedStringResource("nav.destination.songs", defaultValue: "楽曲", table: "Nav", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 調べる — 下のタブ・行き先の名前。imas-core の AppDestination::label と同じ文言にする (テストが見る)
        static var destinationStats: LocalizedStringResource {
            LocalizedStringResource("nav.destination.stats", defaultValue: "調べる", table: "Nav", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグの動き — 下のタブ・行き先の名前。imas-core の AppDestination::label と同じ文言にする (テストが見る)
        static var destinationTagActivity: LocalizedStringResource {
            LocalizedStringResource("nav.destination.tag_activity", defaultValue: "タグの動き", table: "Nav", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 年表 — 下のタブ・行き先の名前。imas-core の AppDestination::label と同じ文言にする (テストが見る)
        static var destinationTimeline: LocalizedStringResource {
            LocalizedStringResource("nav.destination.timeline", defaultValue: "年表", table: "Nav", locale: L10n.locale, bundle: L10n.bundle)
        }
    }
}
