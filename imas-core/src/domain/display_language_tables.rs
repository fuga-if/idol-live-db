// 生成物: i18n/config.json・tools/i18n/languages.py → python3 tools/i18n/i18n.py generate。手で直さない。

use super::display_language::{LanguageFiles, NameFiles};

// Web は日本語だけで出す。訳の表は 1 言語で 1MB あるので、ブラウザに配る wasm には入れない。
#[cfg(target_family = "wasm")]
pub(super) static LANGUAGES: [LanguageFiles; 0] = [];

#[cfg(not(target_family = "wasm"))]
pub(super) static LANGUAGES: [LanguageFiles; 2] = [
    LanguageFiles {
        tag: "en",
        given_first: true,
        joined_names: false,
        month_names: true,
        cjk_punctuation: false,
        core: include_str!("../../../i18n/core/en.tsv"),
        names: NameFiles {
            idol: include_str!("../../../i18n/names/en/idol.tsv"),
            cast: include_str!("../../../i18n/names/en/cast.tsv"),
            brand: include_str!("../../../i18n/names/en/brand.tsv"),
            unit: include_str!("../../../i18n/names/en/unit.tsv"),
            song: include_str!("../../../i18n/names/en/song.tsv"),
            event: include_str!("../../../i18n/names/en/event.tsv"),
            show: include_str!("../../../i18n/names/en/show.tsv"),
            venue: include_str!("../../../i18n/names/en/venue.tsv"),
            place: include_str!("../../../i18n/names/en/place.tsv"),
            creator: include_str!("../../../i18n/names/en/creator.tsv"),
            costume: include_str!("../../../i18n/names/en/costume.tsv"),
            ticket: include_str!("../../../i18n/names/en/ticket.tsv"),
            call: include_str!("../../../i18n/names/en/call.tsv"),
            profile: include_str!("../../../i18n/names/en/profile.tsv"),
        },
    },
    LanguageFiles {
        tag: "ko",
        given_first: false,
        joined_names: false,
        month_names: false,
        cjk_punctuation: false,
        core: include_str!("../../../i18n/core/ko.tsv"),
        names: NameFiles {
            idol: include_str!("../../../i18n/names/ko/idol.tsv"),
            cast: include_str!("../../../i18n/names/ko/cast.tsv"),
            brand: include_str!("../../../i18n/names/ko/brand.tsv"),
            unit: include_str!("../../../i18n/names/ko/unit.tsv"),
            song: include_str!("../../../i18n/names/ko/song.tsv"),
            event: include_str!("../../../i18n/names/ko/event.tsv"),
            show: include_str!("../../../i18n/names/ko/show.tsv"),
            venue: include_str!("../../../i18n/names/ko/venue.tsv"),
            place: include_str!("../../../i18n/names/ko/place.tsv"),
            creator: include_str!("../../../i18n/names/ko/creator.tsv"),
            costume: include_str!("../../../i18n/names/ko/costume.tsv"),
            ticket: include_str!("../../../i18n/names/ko/ticket.tsv"),
            call: include_str!("../../../i18n/names/ko/call.tsv"),
            profile: include_str!("../../../i18n/names/ko/profile.tsv"),
        },
    },
];
