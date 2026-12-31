//! 曲ごとの「どういう曲か」の説明文 (全文検索用)。
//!
//! 曲名に当たらない語 (「アニメ」「OP」「周年」「ユニット」の名前の一部…) で曲を探すために、
//! 曲が持っている情報を 1 曲ぶんの文にまとめる。手で書く説明ではなく、DB の列から作る:
//!
//! - 曲名・読み・曲タイプ (ソロ曲 / ユニット曲 / 全体曲 / カバー / タイアップ)
//! - ブランド (名前・略称・愛称。合同曲は参加ブランド全部)
//! - シリーズ・CD 名・CD のタイトル
//! - ユニット (名前・読み・別名)・歌唱の表記・歌った人 (名前と読み)
//! - 作詞・作曲・編曲
//! - 補足と初出のメモ (「TVアニメ第14話 新OP」「ミリシタ 2 周年記念楽曲」)
//! - 曲の項目 (周年・アニメ・イベント・企画の名前・原曲の歌手など)
//!
//! 照合は文字の部分一致 (畳み込みは `imas-text-fold`)。何語当たったかで並べるのは
//! [`crate::domain::song_search::song_search`]。

use crate::domain::brand_label::brand_nicknames;
use crate::domain::cd_series_picker::cd_display_name;
use crate::domain::snapshot::Snapshot;
use crate::domain::song_facets::facets_of_song;
use crate::domain::text_search_index::TextSearchIndex;

/// 説明文の索引 (`songs` と同じ並び)。初めて呼んだときに作って持っておく。
pub fn profile_search(snap: &Snapshot) -> &[TextSearchIndex] {
    snap.song_profile_search.get_or_init(|| (0..snap.songs.len()).map(|i| TextSearchIndex::new(profile_texts(snap, i))).collect())
}

/// 1 曲ぶんの説明文 (欄ごと)。
pub fn profile_texts(snap: &Snapshot, i: usize) -> Vec<String> {
    let s = &snap.songs[i];
    let mut out: Vec<String> = Vec::new();
    let mut push = |v: Option<&str>| {
        if let Some(v) = v.map(str::trim).filter(|v| !v.is_empty()) {
            out.push(v.to_string());
        }
    };
    push(Some(&s.title));
    push(s.title_kana.as_deref());
    push(s.song_type.as_deref().map(type_words));
    for b in s.brand_ids() {
        if let Some(br) = snap.brands.iter().find(|br| br.id == b) {
            push(Some(&br.name));
            push(Some(&br.short_name));
        }
        for n in brand_nicknames(b) {
            push(Some(n));
        }
    }
    push(s.series_group.as_deref());
    push(s.cd_series.as_deref());
    push(s.cd_series.as_deref().map(cd_display_name).as_deref());
    push(s.cd_title.as_deref());
    push(s.unit_name.as_deref());
    if let Some(u) = s.unit_id.as_deref().and_then(|u| snap.unit_index_by_id.get(u)) {
        let u = &snap.units[*u as usize];
        push(u.name_kana.as_deref());
        push(u.name_alt.as_deref());
    }
    push(s.singer_label.as_deref());
    for link in &snap.artists_by_song[i] {
        let idol = &snap.idols[link.idol as usize];
        push(Some(&idol.name));
        push(idol.name_kana.as_deref());
    }
    push(s.lyricist.as_deref());
    push(s.composer.as_deref());
    push(s.arranger.as_deref());
    // 補足とメモは「ミリシタ 7 周年記念楽曲」のように数字の前後に空白があるので、空白を詰めた
    // 綴りも足す (打つ人は「7周年」と詰めて打つ。畳み込みは空白を詰めない)。
    for v in [s.note.as_deref(), s.first_appearance_note.as_deref()] {
        push(v);
        if let Some(v) = v.filter(|v| v.contains(char::is_whitespace)) {
            let packed: String = v.chars().filter(|c| !c.is_whitespace()).collect();
            push(Some(packed.as_str()));
        }
    }
    // 収録ゲームとゲームのタイプは値の種類が少なく、当たる曲が多すぎるので語では当てない
    // (条件として当てるのは `song_facet_search`)。
    for r in facets_of_song(snap, i as u32).filter(|r| r.facet != "game" && r.facet != "game_attr") {
        out.push(r.value.clone());
    }
    out
}

/// 曲タイプを、人が打つ言い方で。
fn type_words(t: &str) -> &'static str {
    match t {
        "solo" => "ソロ曲",
        "unit" => "ユニット曲",
        "all" => "全体曲",
        "cover" => "カバー曲",
        "tie_in" => "タイアップ曲",
        _ => "",
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::domain::text_search_index::FoldedNeedle;
    use crate::test_support::bundle_snapshot;

    fn hits(word: &str) -> Vec<&'static str> {
        let snap = bundle_snapshot();
        let n = FoldedNeedle::new(word);
        profile_search(snap)
            .iter()
            .enumerate()
            .filter(|(_, x)| x.matches(n.as_bytes()))
            .map(|(i, _)| snap.songs[i].title.as_str())
            .collect()
    }

    #[test]
    fn anime_notes_and_cd_names_are_searchable() {
        assert!(hits("新OP").contains(&"CHANGE!!!!"));
        assert!(hits("Team1st").contains(&"Star Impression"));
        assert!(hits("聖ミリオン女学園").contains(&"花びらメモリーズ"));
    }
}
