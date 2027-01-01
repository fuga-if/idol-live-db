//! 人が呼ぶときの通称・略称のうち、名前の綴りからは作れないもの (検索で名前を引き当てるための綴り)。
//!
//! 「しぶりん」「放クラ」「さいアリ」「MOIW」は、名前・読み・音の骨組み
//! ([`crate::domain::phonetic`]) のどれとも綴りが合わない。ここに呼び方 → 名前を並べ、読み込み時に
//! 検索の索引へ綴りとして足す。**画面には出さない** (出すのは名前のほう)。
//!
//! - 呼び方は 1 つの名前だけを指すものに限る (2 人に使う「ゆいゆい」のような呼び方は入れない)。
//! - 曲名の一部になっている呼び方も入れない (「きらりん」は曲名で探す)。
//! - ブランドの呼び方は [`crate::domain::brand_label::brand_nicknames`]、ゲームの呼び方は曲の文を読む側が持つ。

/// アイドルの呼び方。
const IDOLS: &[(&str, &str)] = &[
    // 765AS
    ("はるるん", "天海春香"),
    ("ゆきぽ", "萩原雪歩"),
    ("まこちん", "菊地真"),
    ("まこりん", "菊地真"),
    ("いおりん", "水瀬伊織"),
    ("でこちゃん", "水瀬伊織"),
    ("りっちゃん", "秋月律子"),
    ("律っちゃん", "秋月律子"),
    ("ひびきん", "我那覇響"),
    ("お姫ちん", "四条貴音"),
    ("ピヨちゃん", "音無小鳥"),
    // シンデレラ
    ("しまむー", "島村卯月"),
    ("しぶりん", "渋谷凛"),
    ("ちゃんみお", "本田未央"),
    ("みくにゃん", "前川みく"),
    ("だりーな", "多田李衣菜"),
    ("なつきち", "木村夏樹"),
    ("かみやん", "神谷奈緒"),
    ("ふみふみ", "鷺沢文香"),
    ("アーニャ", "アナスタシア"),
    ("ミナミィ", "新田美波"),
    ("とときん", "十時愛梨"),
    ("ウサミン", "安部菜々"),
    ("しゅがは", "佐藤心"),
    ("ゆっこ", "堀裕子"),
    ("たくみん", "向井拓海"),
    ("ユッキ", "姫川友紀"),
    ("しゅーこ", "塩見周子"),
    ("フレちゃん", "宮本フレデリカ"),
    ("しきにゃん", "一ノ瀬志希"),
    ("ちえりん", "緒方智絵里"),
    ("よしのん", "依田芳乃"),
    // ミリオン
    ("もがみん", "最上静香"),
    ("しほりん", "北沢志保"),
    ("みなりん", "佐竹美奈子"),
    ("このみん", "馬場このみ"),
    ("うみみ", "高坂海美"),
    ("みずきん", "真壁瑞希"),
    ("まつり姫", "徳川まつり"),
    ("つむりん", "白石紬"),
    ("ありりん", "松田亜利沙"),
    ("すばるん", "永吉昴"),
    // シャイニーカラーズ
    ("まみみん", "田中摩美々"),
    ("きりりん", "幽谷霧子"),
    ("チョコ先輩", "園田智代子"),
];

/// ユニットの呼び方 (名前の表記はマスタどおり)。
const UNITS: &[(&str, &str)] = &[
    ("ニュージェネ", "new generations"),
    ("ニュージェネレーション", "new generations"),
    ("ニュージェネレーションズ", "new generations"),
    ("トラプリ", "Triad Primus"),
    ("イルミネ", "イルミネーションスターズ"),
    ("アルスト", "アルストロメリア"),
    ("ストレイ", "ストレイライト"),
    ("放クラ", "放課後クライマックスガールズ"),
    ("SHHis", "シーズ"),
    ("もふえん", "もふもふえん"),
    ("ヴィアラ", "#ヴイアラ"),
    ("キャンディアイランド", "CANDY ISLAND"),
];

/// 会場の呼び方。
const VENUES: &[(&str, &str)] = &[
    ("さいアリ", "さいたまスーパーアリーナ"),
    ("たまアリ", "さいたまスーパーアリーナ"),
    ("SSA", "さいたまスーパーアリーナ"),
    ("横アリ", "横浜アリーナ"),
    ("Kアリ", "Kアリーナ横浜"),
    ("有アリ", "有明アリーナ"),
    ("ぴあアリ", "ぴあアリーナMM"),
    ("城ホ", "大阪城ホール"),
    ("ガイシ", "日本ガイシホール"),
    ("ガーデンシアター", "東京ガーデンシアター"),
    ("西武ドーム", "ベルーナドーム"),
    ("メットライフドーム", "ベルーナドーム"),
    ("スカイエキスポ", "Aichi Sky Expo"),
];

/// ライブの呼び方と、そのライブの名前に入っている言葉 (何回も開かれるので、名前ではなく言葉で結ぶ)。
const EVENTS: &[(&str, &str)] = &[
    ("MOIW", "M@STERS OF IDOL WORLD"),
    ("モイワ", "M@STERS OF IDOL WORLD"),
    ("バンナムフェス", "バンダイナムコエンターテインメントフェスティバル"),
    ("アニサマ", "Animelo Summer Live"),
    ("オケコン", "ORCHESTRA CONCERT"),
    ("プロミ", "PRODUCER MEETING"),
    ("プロデューサーミーティング", "PRODUCER MEETING"),
    ("ツアー", "TOUR"),
];

fn of(table: &'static [(&'static str, &'static str)], name: &str) -> Vec<&'static str> {
    table.iter().filter(|(_, n)| *n == name).map(|(slang, _)| *slang).collect()
}

/// そのアイドルの呼び方。
pub fn idol_slang(name: &str) -> Vec<&'static str> {
    of(IDOLS, name)
}

/// そのユニットの呼び方。
pub fn unit_slang(name: &str) -> Vec<&'static str> {
    of(UNITS, name)
}

/// その会場の呼び方。
pub fn venue_slang(name: &str) -> Vec<&'static str> {
    of(VENUES, name)
}

/// そのライブの呼び方 (名前にその言葉が入っているもの全部)。
pub fn event_slang(name: &str) -> Vec<&'static str> {
    let folded = imas_text_fold::fold(name);
    EVENTS.iter().filter(|(_, part)| folded.contains(&imas_text_fold::fold(part))).map(|(slang, _)| *slang).collect()
}

/// 何回も開かれるライブの呼び方 (曲を探す文で「MOIWで歌った曲」を読むため)。「ツアー」は
/// どのライブのことか決まらないので入れない。
pub fn event_series_words() -> impl Iterator<Item = &'static str> {
    EVENTS.iter().map(|(slang, _)| *slang).filter(|w| *w != "ツアー")
}

/// 名前の後ろの敬称を落とした残り (「楓さん」→「楓」)。敬称が無いか、残りが無ければ `None`。
pub fn without_honorific(text: &str) -> Option<&str> {
    let text = text.trim();
    HONORIFICS.iter().find_map(|h| text.strip_suffix(h)).map(str::trim_end).filter(|rest| !rest.is_empty())
}

/// 名前の後ろに付ける敬称。
pub const HONORIFICS: [&str; 7] = ["さん", "ちゃん", "くん", "さま", "様", "君", "先輩"];

#[cfg(test)]
mod tests {
    use super::*;
    use crate::test_support::bundle_snapshot;
    use std::collections::HashMap;

    /// 行き先の名前がマスタにちょうどある (改名やタイプミスで効かなくなったら気付く)。
    #[test]
    fn every_name_is_in_the_master() {
        let s = bundle_snapshot();
        for (slang, name) in IDOLS {
            assert!(s.idols.iter().any(|i| i.name == *name), "{slang} → {name}");
        }
        for (slang, name) in UNITS {
            assert!(s.units.iter().any(|u| u.name == *name), "{slang} → {name}");
        }
        for (slang, name) in VENUES {
            assert!(s.venues.iter().any(|v| v.name == *name), "{slang} → {name}");
        }
        for (slang, _) in EVENTS {
            assert!(s.events.iter().any(|e| event_slang(&e.name).contains(slang)), "{slang}");
        }
    }

    #[test]
    fn honorifics_are_dropped_only_after_a_name() {
        assert_eq!(without_honorific("楓さん"), Some("楓"));
        assert_eq!(without_honorific("ことねちゃん"), Some("ことね"));
        assert_eq!(without_honorific("さん"), None);
        assert_eq!(without_honorific("如月千早"), None);
    }

    /// 1 つの呼び方は 1 つの名前だけ。アイドルの呼び方は曲名の一部ではない。
    #[test]
    fn one_slang_means_one_name() {
        let s = bundle_snapshot();
        for table in [IDOLS, UNITS, VENUES] {
            let mut seen: HashMap<String, &str> = HashMap::new();
            for (slang, name) in table {
                let other = seen.insert(imas_text_fold::fold(slang), name);
                assert!(other.is_none(), "{slang}: {other:?} / {name}");
            }
        }
        let bad: Vec<&str> = IDOLS
            .iter()
            .map(|(slang, _)| *slang)
            .filter(|slang| {
                let folded = imas_text_fold::fold(slang);
                s.song_search.iter().any(|i| i.matches(folded.as_bytes()))
            })
            .collect();
        assert!(bad.is_empty(), "{bad:?}");
    }
}
