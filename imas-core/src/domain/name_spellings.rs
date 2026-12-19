//! 名前の別の綴り (検索で名前を引き当てるときに足す綴り)。
//!
//! アイマスの名前は英字の中に記号や数字を文字の代わりに書く (`M@STER` `THE@TER`
//! `REFRAC7IONS`)。人は `master` `theater` `refractions` と打つし、カタカナで
//! 「リフラクションズ」とも打つ。畳み込み (`imas-text-fold`) は記号を落とすだけなので
//! (`M@STER` → `mster`)、そのままでは当たらない。
//!
//! ここは**綴りを足すだけ**で、照合の規則は書かない。足した綴りは索引 (`TextSearchIndex`) と
//! 名前の当たり方の強さ (`FoldedNeedle::tier`) にそのまま渡す。
//!
//! - [`letter_spelling`]: 英字の間の `@` と数字を文字に戻した綴り (`REFRAC7IONS` → `REFRACTIONS`)
//! - [`series_readings`]: シリーズ (`series_group`) の読み。CD 名には [`cd_readings`] で
//!   シリーズの読み + 残りの名前を作る
//!
//! ユニットの読みはデータの `units.name_kana` にある (まだ多くは空。埋めるのはデータの仕事)。

/// 英字の間に挟まった `@` と数字を、形の似た文字に戻した綴り。変わらなければ `None`。
///
/// 両隣が英字のときだけ戻す (`765PRO` `SideM 10th` `SPARKLE2` は数字のまま)。
pub fn letter_spelling(name: &str) -> Option<String> {
    let chars: Vec<char> = name.chars().collect();
    let mut changed = false;
    let out: String = chars
        .iter()
        .enumerate()
        .map(|(i, &c)| {
            let between = i > 0
                && i + 1 < chars.len()
                && chars[i - 1].is_ascii_alphabetic()
                && chars[i + 1].is_ascii_alphabetic();
            let letter = match c {
                '@' | '＠' => Some('A'),
                '0' => Some('O'),
                '1' => Some('I'),
                '3' => Some('E'),
                '4' => Some('A'),
                '5' => Some('S'),
                '7' => Some('T'),
                _ => None,
            };
            match letter {
                Some(l) if between => {
                    changed = true;
                    // 前の文字が小文字なら小文字で (`St@rry` → `Starry`)。
                    if chars[i - 1].is_ascii_lowercase() { l.to_ascii_lowercase() } else { l }
                }
                _ => c,
            }
        })
        .collect();
    changed.then_some(out)
}

/// シリーズ (`series_group` の値) の読み。人がカタカナで打ったときに当てる。
///
/// 英字のシリーズ名だけを持つ (日本語の名前は読みが要らない)。略称は `SERIES_ALIASES`。
pub fn series_readings(series: &str) -> &'static [&'static str] {
    match series {
        "-28 colors- COLLECTION" => &["トゥエンティエイトカラーズコレクション"],
        "1st Single" => &["ファーストシングル"],
        "2nd Single" => &["セカンドシングル"],
        "3rd Single" => &["サードシングル"],
        "2nd ANNIVERSARY" => &["セカンドアニバーサリー"],
        "3rd ANNIVERSARY" => &["サードアニバーサリー"],
        "4th ANNIVERSARY" => &["フォースアニバーサリー"],
        "5th ANNIVERSARY" => &["フィフスアニバーサリー"],
        "283 Production MUSICAL Performance" => &["ニーハチサンプロダクションミュージカルパフォーマンス"],
        "315 St@rry Collaboration" => &["サイコープロスターリーコラボレーション", "スターリーコラボレーション"],
        "346Pro IDOL selection" => &["ミシロプロアイドルセレクション", "アイドルセレクション"],
        "49 ELEMENTS" => &["フォーティナインエレメンツ"],
        "765PRO ALLSTARS+ GRE@TEST BEST" => &["グレイテストベスト"],
        "765PRO MASTERPIECE" => &["マスターピース"],
        "ANIM@TION MASTER" | "ANIMATION MASTER" => &["アニメーションマスター"],
        "ANIMATION PROJECT" => &["アニメーションプロジェクト"],
        "BRILLI@NT WING" => &["ブリリアントウイング"],
        "CANVAS" => &["キャンバス"],
        "CINDERELLA MASTER" => &["シンデレラマスター"],
        "CINDERELLA PARTY" => &["シンデレラパーティー"],
        "CIRCLE OF DELIGHT" => &["サークルオブディライト"],
        "COLORFUL FE@THERS" => &["カラフルフェザーズ"],
        "DREAM SYMPHONY" => &["ドリームシンフォニー"],
        "Echoes" => &["エコーズ"],
        "F@NTASTIC COMBINATION" => &["ファンタスティックコンビネーション"],
        "FR@GMENT WING" => &["フラグメントウイング"],
        "GR@DATE WING" => &["グラデイトウイング"],
        "GROWING SIGN@L" => &["グローイングシグナル"],
        "HOPEFUL FE@THERS" => &["ホープフルフェザーズ"],
        "Happy Surprise Trick!" => &["ハッピーサプライズトリック"],
        "L@YERED WING" => &["レイヤードウイング"],
        "LITTLE STARS!" => &["リトルスターズ"],
        "LITTLE STARS EXTRA!" => &["リトルスターズエクストラ"],
        "LIVE THE@TER BEST" => &["ライブシアターベスト"],
        "LIVE THE@TER COLLECTION" => &["ライブシアターコレクション"],
        "LIVE THE@TER DREAMERS" => &["ライブシアタードリーマーズ"],
        "LIVE THE@TER FORWARD" => &["ライブシアターフォワード"],
        "LIVE THE@TER HARMONY" => &["ライブシアターハーモニー"],
        "LIVE THE@TER HARMONY Remix" => &["ライブシアターハーモニーリミックス"],
        "LIVE THE@TER PERFORMANCE" => &["ライブシアターパフォーマンス"],
        "LIVE THE@TER PERFORMANCE Remix" => &["ライブシアターパフォーマンスリミックス"],
        "LIVE THE@TER SOLO COLLECTION" => &["ライブシアターソロコレクション"],
        "M@STER SPARKLE" => &["マスタースパークル"],
        "M@STER SPARKLE2" => &["マスタースパークル2"],
        "MASTER ARTIST" => &["マスターアーティスト"],
        "MASTER LIVE" => &["マスターライブ"],
        "MASTER PRIMAL" => &["マスタープライマル"],
        "MASTER SEASONS" => &["マスターシーズンズ"],
        "MASTER SPECIAL" => &["マスタースペシャル"],
        "MILLION ANIMATION THE@TER" => &["ミリオンアニメーションシアター"],
        "MILLION ARMOR" => &["ミリオンアーマー"],
        "MILLION BATTLE OF THE@TER" => &["ミリオンバトルオブシアター"],
        "MILLION C@STING" => &["ミリオンキャスティング"],
        "MILLION MOVEMENT OF ASTROLOGIA" => &["ミリオンムーブメントオブアストロロギア"],
        "MILLION MOVEMENT OF STARDOM ROAD" => &["ミリオンムーブメントオブスターダムロード"],
        "MILLION THE@TER" => &["ミリオンシアター"],
        "MILLION THE@TER BEST" => &["ミリオンシアターベスト"],
        "MILLION THE@TER GENERATION" => &["ミリオンシアタージェネレーション"],
        "MILLION THE@TER VARIETY" => &["ミリオンシアターバラエティ"],
        "MILLION THE@TER WAVE" => &["ミリオンシアターウェーブ"],
        "NEW STAGE" => &["ニューステージ"],
        "ORIGIN@L PIECES" => &["オリジナルピーシーズ"],
        "Over the prism" => &["オーバーザプリズム"],
        "P@SSION CHALLENGE MONTHLY THEME SONG" => &["パッションチャレンジ"],
        "PANOR@MA WING" => &["パノラマウイング"],
        "PERFECT IDOL" => &["パーフェクトアイドル"],
        "PETIT IDOLM@STER" => &["ぷちますたー", "プチアイドルマスター"],
        "PJ: REFRAC7IONS" => &["プロジェクトリフラクションズ", "リフラクションズ", "REFRAC7IONS"],
        "PLATINUM MASTER" => &["プラチナマスター"],
        "Remixes Collection TO D@NCE TO" => &["リミックスコレクション"],
        "SPECIAL SOLO RECORDS" => &["スペシャルソロレコーズ"],
        "ST@RTING LINE" => &["スターティングライン"],
        "STARLIGHT MASTER" => &["スターライトマスター"],
        "STARLIGHT MASTER GOLD RUSH!" => &["スターライトマスターゴールドラッシュ"],
        "STARLIGHT MASTER PLATINUM NUMBER" => &["スターライトマスタープラチナナンバー"],
        "STARLIGHT MASTER R" => &["スターライトマスターアール"],
        "STARLIT SEASON" => &["スターリットシーズン"],
        "STELLA MASTER" => &["ステラマスター"],
        "Season Solo Collection" => &["シーズンソロコレクション"],
        "SideM 10th ANNIVERSARY P@SSION" => &["サイドエムテンスアニバーサリーパッション"],
        "Song for Prism" => &["ソングフォープリズム"],
        "Synthe-Side" => &["シンセサイド"],
        "THE IDOLM@STER Eternal Prism" => &["エターナルプリズム"],
        "THE IDOLM@STER RADIO" => &["アイドルマスターラジオ"],
        "THE IDOLM@STER STATION" => &["アイドルマスターステーション"],
        "THE@TER ACTIVITIES" => &["シアターアクティビティーズ"],
        "THE@TER BOOST" => &["シアターブースト"],
        "THE@TER CHALLENGE" => &["シアターチャレンジ"],
        "TRANSCENDENT T@LES" => &["トランセンデントテイルズ"],
        "Unit Single" => &["ユニットシングル"],
        "WING COLLECTION" => &["ウイングコレクション"],
        "WORLD TRE@SURE" => &["ワールドトレジャー"],
        "WakeMini! MUSIC COLLECTION" => &["ウェイクミニミュージックコレクション"],
        "XENOGLOSSIA" => &["ゼノグラシア"],
        "Jupiter" => &["ジュピター"],
        _ => &[],
    }
}

/// シリーズ名・CD 名として当てる綴り全部 (名前そのもの + 文字に戻した綴り + 読み)。
pub fn series_spellings(series: &str) -> Vec<String> {
    let mut out = vec![series.to_string()];
    out.extend(letter_spelling(series));
    for r in series_readings(series) {
        out.push(r.to_string());
        out.extend(letter_spelling(r));
    }
    out
}

/// CD (`cd_series` の値) の読み。CD 名がシリーズの名前を含むなら、そこを読みに置き換えた綴り
/// (`STARLIGHT MASTER 30 ガールズ・イン・ザ・フロンティア` → `スターライトマスター 30 ガールズ…`)。
pub fn cd_readings(cd: &str, series: Option<&str>) -> Vec<String> {
    let Some(series) = series else { return Vec::new() };
    let Some(at) = cd.find(series) else { return Vec::new() };
    let rest = &cd[at + series.len()..];
    series_readings(series).iter().map(|r| format!("{r}{rest}")).collect()
}

/// CD 名として当てる綴り全部 (名前そのもの + 文字に戻した綴り + 読み)。
pub fn cd_spellings(cd: &str, series: Option<&str>) -> Vec<String> {
    let mut out = vec![cd.to_string()];
    out.extend(letter_spelling(cd));
    out.extend(cd_readings(cd, series));
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn letters_written_as_symbols_or_digits() {
        assert_eq!(letter_spelling("PJ: REFRAC7IONS").as_deref(), Some("PJ: REFRACTIONS"));
        assert_eq!(letter_spelling("M@STER SPARKLE").as_deref(), Some("MASTER SPARKLE"));
        assert_eq!(letter_spelling("LIVE THE@TER").as_deref(), Some("LIVE THEATER"));
        assert_eq!(letter_spelling("315 St@rry").as_deref(), Some("315 Starry"));
        // 数字そのもの (両隣が英字でない) は戻さない。
        assert_eq!(letter_spelling("765PRO ALLSTARS"), None);
        assert_eq!(letter_spelling("SideM 10th"), None);
        assert_eq!(letter_spelling("M@STER SPARKLE2").as_deref(), Some("MASTER SPARKLE2"));
        assert_eq!(letter_spelling("蒼い鳥"), None);
    }

    #[test]
    fn cd_names_get_the_series_reading() {
        let r = cd_readings("THE IDOLM@STER CINDERELLA GIRLS STARLIGHT MASTER 30 X", Some("STARLIGHT MASTER"));
        assert_eq!(r, ["スターライトマスター 30 X"]);
        assert!(cd_readings("X", None).is_empty());
    }
}
