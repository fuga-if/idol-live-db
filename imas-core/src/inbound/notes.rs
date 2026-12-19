//! ノートを書く側の FFI 面。規則は domain::notes (読み方は imas-article、通信の契約は routes/notes.ts)。

use crate::domain::notes::{self, NoteEmbedName, NoteEmbedRef, NoteKindOption, NoteImageTexts, NoteLyricRange, NoteLyricSourceLine, NoteModerationTexts, NoteReportReason, NoteSetlistPickSection, NoteSetlistRange, NoteSetlistSong, NoteShowCandidate, NoteSong, NoteShowSection};
use super::snapshot_store::{SnapshotError, SnapshotStore};

/// 書く種類 (選ぶ順)。
#[uniffi::export]
pub fn note_kinds() -> Vec<NoteKindOption> {
    notes::note_kinds()
}

/// 種類の名前 (知らない値は「自由に」)。
#[uniffi::export]
pub fn note_kind_label(wire: String) -> String {
    notes::note_kind_label(&wire)
}

/// 本文の差し込み (web を除く)。編集画面に渡す前に名前を引く。
#[uniffi::export]
pub fn note_embeds(markdown: String) -> Vec<NoteEmbedRef> {
    notes::note_embeds(&markdown)
}

/// 本文を編集画面に渡す JSON。`songs` は 1 曲だけの差し込みを曲のカードで見せるためのセトリ、
/// `cards` は曲の差し込みを曲のカードで見せる中身。
#[uniffi::export]
pub fn note_editor_json(markdown: String, names: Vec<NoteEmbedName>, songs: Vec<NoteSetlistSong>, cards: Vec<NoteSong>) -> String {
    notes::note_editor_json(&markdown, &names, &songs, &cards)
}

/// 本文の曲の差し込みの曲 id (読み込む前に曲のカードの中身を引く)。
#[uniffi::export]
pub fn note_embedded_song_ids(markdown: String) -> Vec<String> {
    notes::note_embedded_song_ids(&markdown)
}

/// 曲を 1 つ差し込むときに編集画面へ渡す JSON (曲のカード)。
#[uniffi::export]
pub fn note_song_block_json(song: NoteSong) -> String {
    notes::note_song_block_json(&song)
}

/// 本文のセトリの差し込みの公演 (セトリを読んで曲のカード・曲の行にする)。
#[uniffi::export]
pub fn note_setlist_song_shows(markdown: String) -> Vec<String> {
    notes::note_setlist_song_shows(&markdown)
}

/// 公演のセトリを、選ぶ画面と曲のカードの形で (歌った行だけを 1 から数える。読む側と同じ数え方)。
#[uniffi::export]
impl SnapshotStore {
    pub fn note_setlist_songs(&self, show_id: String) -> Result<Vec<NoteSetlistSong>, SnapshotError> {
        let snap = self.current()?;
        Ok(notes::note_setlist_songs(&snap, &show_id))
    }

    /// `show_ids` のうち参戦レポ・セトリの差し込みに選べる公演だけ (開催済みで歌った行のあるセトリがある)。
    pub fn note_reportable_show_ids(&self, show_ids: Vec<String>, today: String) -> Result<Vec<String>, SnapshotError> {
        let snap = self.current()?;
        Ok(notes::note_reportable_show_ids(&snap, &show_ids, &today))
    }

    /// 曲の差し込みを曲のカードの形で (見つからない曲は飛ばす)。
    pub fn note_songs(&self, song_ids: Vec<String>) -> Result<Vec<NoteSong>, SnapshotError> {
        let snap = self.current()?;
        Ok(notes::note_songs(&snap, &song_ids))
    }
}

/// 曲を選ぶ画面の並び (曲順・セクションごと)。
#[uniffi::export]
pub fn note_setlist_pick_sections(songs: Vec<NoteSetlistSong>) -> Vec<NoteSetlistPickSection> {
    notes::note_setlist_pick_sections(&songs)
}

/// 選んだ曲を書く画面に入れる JSON (1 曲 1 つの差し込みの配列)。
#[uniffi::export]
pub fn note_setlist_song_blocks_json(songs: Vec<NoteSetlistSong>, positions: Vec<u32>, show_name: String) -> String {
    notes::note_setlist_song_blocks_json(&songs, &positions, &show_name)
}

/// 差し込みを 1 つ足すときに編集画面へ渡す JSON (ブロック 1 つ)。
#[uniffi::export]
pub fn note_embed_block_json(kind: String, id: String, from: Option<u32>, to: Option<u32>, name: String) -> String {
    notes::note_embed_block_json(&kind, &id, from, to, &name)
}

/// 編集画面の JSON を保存する Markdown に。
#[uniffi::export]
pub fn note_markdown_from_editor_json(json: String) -> String {
    notes::note_markdown_from_editor_json(&json)
}

/// 本文の文字数 (書式と改行を除く)。
#[uniffi::export]
pub fn note_char_count(markdown: String) -> u32 {
    notes::note_char_count(&markdown)
}

/// 外のページの URL を確かめた結果。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct NoteWebUrlCheck {
    /// 使える URL (前後の空白を落としたもの)。だめなら None。
    pub url: Option<String>,
    /// だめな理由。
    pub problem: Option<String>,
    /// 画像として出るか (X・Imgur)。
    pub is_image: bool,
}

#[uniffi::export]
pub fn note_web_url_check(input: String) -> NoteWebUrlCheck {
    match notes::note_web_url(&input) {
        Ok(url) => NoteWebUrlCheck { is_image: notes::note_web_url_is_image(&url), url: Some(url), problem: None },
        Err(p) => NoteWebUrlCheck { url: None, problem: Some(p), is_image: false },
    }
}

/// 公開の前の確かめ (問題が無ければ None)。
#[uniffi::export]
pub fn note_publish_problem(title: String, markdown: String) -> Option<String> {
    notes::note_publish_problem(&title, &markdown)
}

/// サーバに断られたときの 1 行 (`status` 0 は届かなかった)。
#[uniffi::export]
pub fn note_rejection_message(status: u16, response_json: String) -> String {
    notes::note_rejection_message(status, &response_json)
}

/// 公開したノートの Web の URL。
#[uniffi::export]
pub fn note_web_url_for(id: String) -> String {
    notes::note_web_url_for(&id)
}

/// 公演を選ぶ一覧 (ライブごとの見出し + 公演の行。`groups` で「まとめて」の行も。`query` で絞る)。
#[uniffi::export]
pub fn note_show_sections(candidates: Vec<NoteShowCandidate>, groups: bool, query: String) -> Vec<NoteShowSection> {
    notes::note_show_sections(&candidates, groups, &query)
}

/// 選んだ公演の呼び名。
#[uniffi::export]
pub fn note_shows_label(selected: Vec<NoteShowCandidate>) -> String {
    notes::note_shows_label(&selected)
}

/// 付ける公演の並び (古い順・重なりなし・上限まで)。
#[uniffi::export]
pub fn note_show_ids_ordered(selected: Vec<NoteShowCandidate>) -> Vec<String> {
    notes::note_show_ids_ordered(&selected)
}

/// 題の文字数の上限。
#[uniffi::export]
pub fn note_max_title_chars() -> u32 {
    notes::NOTE_MAX_TITLE_CHARS
}

/// 通報の理由 (選ぶ順)。
#[uniffi::export]
pub fn note_report_reasons() -> Vec<NoteReportReason> {
    notes::note_report_reasons()
}

/// 消す・通報するの決まった言葉。
#[uniffi::export]
pub fn note_moderation_texts() -> NoteModerationTexts {
    notes::note_moderation_texts()
}

/// `POST /notes/:id/report` の本文。
#[uniffi::export]
pub fn note_report_body_json(reason: String, detail: String) -> String {
    notes::note_report_body_json(&reason, &detail)
}

/// 消す・通報するが断られたときの 1 行 (`status` 0 は届かなかった)。
#[uniffi::export]
pub fn note_moderation_rejection_message(status: u16, response_json: String) -> String {
    notes::note_moderation_rejection_message(status, &response_json)
}

/// 歌詞の引用で選べる行 (本文の行だけ、番号順、振り仮名の記号は外す)。
#[uniffi::export]
pub fn note_lyric_quote_lines(lines: Vec<NoteLyricSourceLine>) -> Vec<String> {
    notes::note_lyric_quote_lines(&lines)
}

/// 歌詞の行を押したときの選び方 (続いた行を上限まで)。
#[uniffi::export]
pub fn note_lyric_select(current: Option<NoteLyricRange>, tapped: u32) -> Option<NoteLyricRange> {
    notes::note_lyric_select(current, tapped)
}

/// 歌詞の差し込みを書く画面に入れる JSON (`lines` は見せるだけ)。
#[uniffi::export]
pub fn note_lyrics_block_json(song_id: String, range: NoteLyricRange, song_title: String, lines: Vec<String>) -> String {
    notes::note_lyrics_block_json(&song_id, range, &song_title, &lines)
}

/// 歌詞の引用で選べる行数の上限。
#[uniffi::export]
pub fn note_lyric_max_lines() -> u32 {
    notes::NOTE_LYRIC_MAX_LINES
}

/// 差し込みの名前を引く相手の種類 (セトリは公演、歌詞は曲。ほかはそのまま)。
#[uniffi::export]
pub fn note_embed_name_kind(kind: String) -> String {
    imas_article::embed_card_kind(&kind).to_string()
}

/// 画像の差し込みの決まった言葉。
#[uniffi::export]
pub fn note_image_texts() -> NoteImageTexts {
    notes::note_image_texts()
}

/// 画像を上げるのが断られたときの 1 行。
#[uniffi::export]
pub fn note_image_rejection_message(status: u16, response_json: String) -> String {
    notes::note_image_rejection_message(status, &response_json)
}

/// 上げる前に縮める長辺 (px)。
#[uniffi::export]
pub fn note_image_max_edge() -> u32 {
    notes::NOTE_IMAGE_MAX_EDGE
}

/// 縮めた JPEG の品質。
#[uniffi::export]
pub fn note_image_jpeg_quality() -> f64 {
    notes::NOTE_IMAGE_JPEG_QUALITY
}

/// セトリの差し込みの始め (`end` が false) か終わり (true) を `value` 曲目に替えた範囲 (1〜`count` に収める)。
#[uniffi::export]
pub fn note_setlist_range_pick(current: NoteSetlistRange, end: bool, value: u32, count: u32) -> NoteSetlistRange {
    notes::note_setlist_range_pick(current, end, value, count)
}

/// 範囲を替えたセトリの差し込みを書く画面に戻す JSON (伏せた印は持ち越す)。
#[uniffi::export]
pub fn note_setlist_range_block_json(songs: Vec<NoteSetlistSong>, show_id: String, range: NoteSetlistRange, hidden: bool, show_name: String) -> String {
    notes::note_setlist_range_block_json(&songs, &show_id, range, hidden, &show_name)
}
