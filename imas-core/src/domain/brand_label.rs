//! ブランドの呼び方 (画面に出す名前以外の綴り)。
//!
//! 画面に出す短い名前はマスタの `brands.short_name` が正本 (「シンデレラ」「ミリオン」
//! 「シャイニーカラーズ」)。ここに置くのはそれ以外の 2 つ:
//!
//! - **判子の字** ([`brand_stamp_text`]): 丸い判子の中に入る 2〜5 字。
//!   短い名前をそのまま入れると「シャイニーカラーズ」が枠に入らないので、別に持つ。
//!   公式ロゴは版権上使えないので、ブランドの色の輪にこの字を載せる。
//! - **通称** ([`brand_nicknames`]): 人が実際に使うが画面には出さない呼び方
//!   (「デレマス」「シャニマス」「ミリマス」)。検索・名前解決・画像フォルダ名の照合で、
//!   この綴りでもそのブランドに当てる。2026-12 に画面の名前を「デレマス」→「シンデレラ」
//!   のように変えたので、古い呼び方で探す人を取りこぼさないためにも要る。

use crate::domain::display_language::tr;

/// 判子の中に出す字。表に無いブランドは短い名前の頭 2 字。
pub fn brand_stamp_text(brand_id: &str, short_name: &str) -> String {
    let fixed = match brand_id {
        "765as" => "765",
        "961" => "961",
        "876" => "876",
        "cg" => tr("デレ"),
        "ml" => tr("ミリ"),
        "sidem" => "SideM",
        "sc" => tr("シャニ"),
        "gakuen" => tr("学マス"),
        "valv" => tr("ヴィ"),
        "imas" => tr("他"),
        // 「Other」を「アイマス他」と「カバー・外部」に分ける前のマスタでは、この区分が「他」。
        "other" if short_name == "Other" || short_name == tr("その他") => tr("他"),
        "other" => tr("外"),
        _ => return short_name.chars().take(2).collect(),
    };
    fixed.to_string()
}

/// 画面には出さないが、人がそのブランドを指して使う呼び方。
///
/// 短い名前 (`short_name`) と正式名 (`name`) は含めない (それらはマスタにある)。
pub fn brand_nicknames(brand_id: &str) -> &'static [&'static str] {
    match brand_id {
        "cg" => &["デレマス", "デレ", "シンデレラガールズ"],
        "ml" => &["ミリマス", "ミリ", "ミリオンライブ"],
        "sc" => &["シャニマス", "シャニ", "シャイニー"],
        "sidem" => &["サイドエム", "エムマス"],
        "876" => &["ディアリースターズ"],
        "gakuen" => &["学園アイドルマスター", "学園アイマス"],
        _ => &[],
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn stamp_text_is_short_even_when_short_name_is_long() {
        assert_eq!(brand_stamp_text("sc", "シャイニーカラーズ"), "シャニ");
        assert_eq!(brand_stamp_text("cg", "シンデレラ"), "デレ");
        assert_eq!(brand_stamp_text("765as", "765AS"), "765");
    }

    #[test]
    fn other_stamp_follows_the_split() {
        assert_eq!(brand_stamp_text("other", "Other"), "他");
        assert_eq!(brand_stamp_text("imas", "アイマス他"), "他");
        assert_eq!(brand_stamp_text("other", "カバー・外部"), "外");
    }

    #[test]
    fn unknown_brand_stamp_falls_back_to_first_two_chars() {
        assert_eq!(brand_stamp_text("xx", "ヴイアラ"), "ヴイ");
        assert_eq!(brand_stamp_text("xx", ""), "");
    }

    #[test]
    fn old_display_names_remain_as_nicknames() {
        assert!(brand_nicknames("cg").contains(&"デレマス"));
        assert!(brand_nicknames("sc").contains(&"シャニマス"));
        assert!(brand_nicknames("ml").contains(&"ミリマス"));
        assert!(brand_nicknames("765as").is_empty());
    }
}
