//! データの名前 (アイドル・声優・ユニット・ブランド) を、表示する言語の表記に置き換える。
//!
//! 訳の表は `i18n/names/<言語>/<種類>.tsv` (検査は `tools/i18n/names.py`)。DB は日本語のままで、
//! スナップショットを組む直前の行だけを書き換える。だから画面ごとに訳を引く必要が無く、
//! 表に無い名前は日本語のまま出る。
//!
//! 日本語の名前でも検索できるように、元の表記は別名の列に残す (`Idol::aliases`・`Unit::name_alt`)。
//!
//! ⚠️ 作家 (`creators`) と曲のクレジット欄は触らない。クレジットの文字列から人を引き当てる鍵なので、
//! 片方だけ変えると結び付きが切れる。

use crate::domain::snapshot_build::RawTables;
use std::collections::HashMap;

/// 原文 → 訳。
type Table = HashMap<&'static str, &'static str>;

struct Tables {
    idol: Table,
    cast: Table,
    brand: Table,
    unit: Table,
}

fn tables(language: &str) -> Option<Tables> {
    // 言語タグの先頭だけで選ぶ (`ko-KR` も `ko`)。
    match language.split(['-', '_']).next()? {
        "ko" => Some(Tables {
            idol: parse(include_str!("../../../i18n/names/ko/idol.tsv")),
            cast: parse(include_str!("../../../i18n/names/ko/cast.tsv")),
            brand: parse(include_str!("../../../i18n/names/ko/brand.tsv")),
            unit: parse(include_str!("../../../i18n/names/ko/unit.tsv")),
        }),
        _ => None,
    }
}

/// 1 行目は見出し。列は 原文・訳・状態・読み・メモ。
fn parse(tsv: &'static str) -> Table {
    tsv.lines()
        .skip(1)
        .filter_map(|line| {
            let mut cells = line.split('\t');
            let (from, to) = (cells.next()?, cells.next()?);
            (!from.is_empty() && !to.is_empty()).then_some((from, to))
        })
        .collect()
}

/// 名前を置き換える。訳の表が無い言語 (日本語を含む) では何もしない。
pub fn translate_names(raw: &mut RawTables, language: &str) {
    let Some(tables) = tables(language) else { return };

    for idol in &mut raw.idols {
        let Some(&name) = tables.idol.get(idol.name.as_str()) else { continue };
        let original = std::mem::replace(&mut idol.name, name.to_string());
        // アイコンの丸に入れる短い名前。日本語のあだ名は訳が無いので外し、名前だけにする。
        idol.nickname = None;
        if let Some((family, given)) = name.split_once(' ') {
            idol.family_name = Some(family.to_string());
            idol.given_name = Some(given.to_string());
        } else {
            idol.family_name = None;
            idol.given_name = Some(name.to_string());
        }
        push_line(&mut idol.aliases, &original);
    }
    for actor in &mut raw.idol_voice_actors {
        replace(&tables.cast, &mut actor.name);
    }
    for (_, _, performer) in &mut raw.show_cast_performers {
        replace(&tables.cast, performer);
    }
    for brand in &mut raw.brands {
        replace(&tables.brand, &mut brand.name);
        replace(&tables.brand, &mut brand.short_name);
    }
    for unit in &mut raw.units {
        let original = unit.name.clone();
        if replace(&tables.unit, &mut unit.name) {
            push_line(&mut unit.name_alt, &original);
        }
    }
    // 曲と披露は、ユニットを表記の文字列で持っている。ユニットの表と同じ訳にそろえる。
    let song_units = raw.songs.iter_mut().map(|s| &mut s.unit_name);
    let sung_units = raw.setlist_items.iter_mut().map(|i| &mut i.unit_name);
    for name in song_units.chain(sung_units).flatten() {
        replace(&tables.unit, name);
    }
}

fn replace(table: &Table, name: &mut String) -> bool {
    match table.get(name.as_str()) {
        Some(&to) => {
            *name = to.to_string();
            true
        }
        None => false,
    }
}

/// 改行区切りの別名に足す。
fn push_line(aliases: &mut Option<String>, value: &str) {
    match aliases {
        Some(lines) if !lines.is_empty() => {
            lines.push('\n');
            lines.push_str(value);
        }
        _ => *aliases = Some(value.to_string()),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::domain::snapshot_build;
    use crate::outbound::sqlite_loader::load_raw_tables;
    use crate::test_support::bundle_path;

    #[test]
    fn 韓国語ではアイドルとユニットと声優の名前が置き換わる() {
        let mut raw = load_raw_tables(bundle_path()).unwrap();
        translate_names(&mut raw, "ko-KR");
        let snap = snapshot_build::build(raw);
        let kogane = &snap.idols[snap.idol_index_by_id["sc_月岡恋鐘"] as usize];
        assert_eq!(kogane.name, "츠키오카 코가네");
        assert_eq!(kogane.short_name(), "코가네");
        assert!(kogane.aliases.as_deref().unwrap().lines().any(|a| a == "月岡恋鐘"));
        let antica = snap.units.iter().find(|u| u.name == "안티카").expect("アンティーカ");
        assert!(antica.name_alt.as_deref().unwrap().contains("アンティーカ"));
        assert!(snap.idol_voice_actors.iter().any(|a| a.name == "이소베 카린"));
        assert!(snap.songs.iter().any(|s| s.unit_name.as_deref() == Some("안티카")));
        assert!(snap.brands.iter().any(|b| b.short_name == "샤이니 컬러즈"));
    }

    #[test]
    fn 日本語と訳の表が無い言語では変わらない() {
        let before = load_raw_tables(bundle_path()).unwrap();
        for language in ["ja", "en", ""] {
            let mut raw = load_raw_tables(bundle_path()).unwrap();
            translate_names(&mut raw, language);
            assert!(raw.idols.iter().zip(&before.idols).all(|(a, b)| a.name == b.name && a.aliases == b.aliases));
            assert!(raw.units.iter().zip(&before.units).all(|(a, b)| a.name == b.name && a.name_alt == b.name_alt));
        }
    }
}
