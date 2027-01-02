//! 共有文言・共有 URL の FFI 面。ロジックは domain::share_text。
//!
//! 共有シート / X アプリの起動と画像カードの描画は各 OS のまま。ここを通るのは
//! 「どの文字列を渡すか」だけで、呼び出し側は組み立てを一切持たない。
//!
//! 1 ユーザー操作 = 1 呼び出し: 共有ボタンを出す時点で `*_payload` を 1 回、
//! 「X にポスト」/「その他でシェア」を押した時点で `share_payload_*` を 1 回呼ぶ。

use crate::domain::poll_v2::BrandShortName;
use crate::domain::quiz_generation::QuizGrade;
use crate::domain::share_text::{
    self, IntroDonShareInput, LyricShareEnd, PollShareRank, SetlistShareInput, SharePayload,
};

// -- 共有 URL (Universal Links) ---------------------------------------------

/// イベント詳細への共有 URL。
#[uniffi::export]
pub fn share_event_url(id: String) -> String {
    share_text::event_url(&id)
}

/// 公演セトリへの共有 URL。
#[uniffi::export]
pub fn share_show_url(id: String) -> String {
    share_text::show_url(&id)
}

/// みんなの投票のお題への共有 URL。
#[uniffi::export]
pub fn share_poll_url(id: String) -> String {
    share_text::poll_url(&id)
}

/// お題の共有画像 (投稿に付ける縦長) の URL。アプリの「その他でシェア」が読んで本文と一緒に渡す。
#[uniffi::export]
pub fn share_poll_image_url(id: String) -> String {
    share_text::poll_share_image_url(&id)
}

/// 共有 URL (公開サイトの形・旧い API ドメインの形・`imaslivedb://polls/{id}`) からお題の id を取り出す。対象外は `None`。
#[uniffi::export]
pub fn share_poll_id_from_url(url: String) -> Option<String> {
    share_text::poll_id_from_url(&url)
}

/// 歌詞の一部への共有リンク (公開サイトの曲ページ + `#lyric-…`)。端は `lines` の 0 始まりの添字。
#[uniffi::export]
pub fn share_lyric_url(song_id: String, from: LyricShareEnd, to: LyricShareEnd) -> String {
    share_text::lyric_share_url(&song_id, from, to)
}

/// 選んだ歌詞の行の言い方 (「12行目」「12〜14行目」)。番号は本文のある行で数える。
#[uniffi::export]
pub fn share_lyric_lines_label(line_texts: Vec<String>, from_line: u32, to_line: u32) -> String {
    share_text::lyric_share_lines_label(&line_texts, from_line, to_line)
}

// -- ペイロードの消費 --------------------------------------------------------

/// 標準シェアシートに渡すプレーンテキスト (本文 + 改行 + URL)。
#[uniffi::export]
pub fn share_payload_plain_text(payload: SharePayload) -> String {
    payload.plain_text()
}

/// 「X にポスト」で開く投稿画面 URL。本文と URL を別パラメータで渡すのでリンクカードが出る。
#[uniffi::export]
pub fn share_payload_x_post_url(payload: SharePayload) -> String {
    payload.x_post_url()
}

/// 「X にポスト」でまず試す X アプリの投稿画面 URL。開けなければ `share_payload_x_post_url` へ。
#[uniffi::export]
pub fn share_payload_x_app_post_url(payload: SharePayload) -> String {
    payload.x_app_post_url()
}

// -- 画面ごとの共有文 --------------------------------------------------------

/// ブランド限定のお題の注釈 (「シャイニーカラーズ限定」「学マス以外」)。シェアの文の後ろに付ける。付けないお題は `None`。
/// `scope_brand_ids` はブランド限定のお題の候補ブランド (それ以外のお題は空)、`brands` は全ブランド (並び順)。
#[uniffi::export]
pub fn share_poll_scope_note(title: String, scope_brand_ids: Vec<String>, brands: Vec<BrandShortName>) -> Option<String> {
    share_text::poll_scope_note(&title, &scope_brand_ids, &brands)
}

/// みんなの投票の結果画像に添える本文。`scope_note` は [`share_poll_scope_note`] の値。`description` はお題を立てた人の説明文 (無ければ `None`)。
/// `subject_name` は主役の名前、`ranks` は 1〜3 位の名前 (順位の順)、`is_active` は締切前か。
#[uniffi::export(default(subject_name = None, ranks = [], is_active = false))]
pub fn share_poll_result_text(
    title: String,
    description: Option<String>,
    scope_note: Option<String>,
    subject_name: Option<String>,
    ranks: Vec<PollShareRank>,
    is_active: bool,
) -> String {
    share_text::poll_result_share_text(&share_text::PollResultTextInput {
        title: &title,
        description: description.as_deref(),
        scope_note: scope_note.as_deref(),
        subject_name: subject_name.as_deref(),
        ranks: &ranks,
        is_active,
    })
}

/// イベント詳細のシェア文 (イベント名 + Universal Link)。
#[uniffi::export]
pub fn share_event_text(event_id: String, event_name: String) -> String {
    share_text::event_share_text(&event_id, &event_name)
}

/// 公演セトリのシェア文 (公演名 + 日付/会場 + 曲目 + Universal Link)。
#[uniffi::export]
pub fn share_setlist_text(input: SetlistShareInput) -> String {
    share_text::setlist_share_text(&input)
}

/// セトリ予想の「〇〇に投票しました！」。`song_titles` が空なら共有導線ごと隠す前提。
#[uniffi::export]
pub fn share_prediction_votes_payload(
    show_id: String,
    show_name: String,
    song_titles: Vec<String>,
) -> SharePayload {
    share_text::prediction_votes_payload(&show_id, &show_name, &song_titles)
}

/// みんなの投票の「〇〇に投票しました！」。`subject_name` は主役の名前。
#[uniffi::export(default(subject_name = None))]
pub fn share_poll_votes_payload(
    poll_id: String,
    poll_title: String,
    entity_names: Vec<String>,
    subject_name: Option<String>,
) -> SharePayload {
    share_text::poll_votes_payload(&poll_id, &poll_title, &entity_names, subject_name.as_deref())
}

/// お題そのもののシェア (まだ投票していない人への誘い)。
///
/// `ends_at_epoch_ms` はお題の締切、`tz_offset_seconds` は **その締切時点での**
/// 端末 TZ の UTC オフセット秒 (iOS `TimeZone.current.secondsFromGMT(for:)`)。
/// 締切は `is_active == true` のときだけ文面に載る。
/// `scope_note` は [`share_poll_scope_note`] の値で、終了済みの「結果が出ました」の後ろにだけ付く。
/// `description` はお題を立てた人の説明文 (無ければ `None`)。`subject_name` は主役の名前。
#[uniffi::export(default(subject_name = None))]
#[allow(clippy::too_many_arguments)]
pub fn share_poll_invite_payload(
    poll_id: String,
    title: String,
    description: Option<String>,
    ends_at_epoch_ms: Option<i64>,
    is_active: bool,
    tz_offset_seconds: i32,
    scope_note: Option<String>,
    subject_name: Option<String>,
) -> SharePayload {
    share_text::poll_invite_payload(
        &poll_id,
        &title,
        description.as_deref(),
        ends_at_epoch_ms,
        is_active,
        tz_offset_seconds,
        scope_note.as_deref(),
        subject_name.as_deref(),
    )
}

/// クイズ結果のシェア文。`game_display_name` は `GameKind.displayName`。
#[uniffi::export]
pub fn share_quiz_result_text(
    game_display_name: String,
    points: u32,
    max_points: u32,
    grade: QuizGrade,
    correct: u32,
    questions: u32,
) -> String {
    share_text::quiz_result_share_text(
        &game_display_name,
        points,
        max_points,
        grade,
        correct,
        questions,
    )
}

/// イントロドン結果のシェア文。
#[uniffi::export]
pub fn share_intro_don_text(input: IntroDonShareInput) -> String {
    share_text::intro_don_share_text(&input)
}
