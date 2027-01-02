//! みんなの投票 v2 の FFI 面。規則は domain::poll_v2 (契約は docs/POLLS-V2.md)。

use crate::domain::poll_result_card::PollCardTarget;
use crate::domain::poll_v2::{
    self, AgeBand, AgeBandOption, BrandShortName, CareerYearOption, PerformanceKeyParts, PollBrandEntryInput,
    PollBrandSection, PollDeadline, PollSegmentEntryInput, PollSegmentView, PollSubjectKind, PollTargetMeta, PollVoteTray,
    UnitEmblemStyle, UnitFaceGrid, UnitGatherLayout, VoterAttributes, VoterAttributesAccountSync, VoterGender, VoterGenderOption,
};

/// お題の種類の名前・助数詞・印字・API の値。
#[uniffi::export]
pub fn poll_target_meta(target: PollCardTarget) -> PollTargetMeta {
    poll_v2::poll_target_meta(target)
}

/// 作る画面に並べる種類 (曲・アイドル・ユニット・ペア・ライブ・公演・披露)。
#[uniffi::export]
pub fn poll_targets_in_order() -> Vec<PollCardTarget> {
    poll_v2::POLL_TARGETS_IN_ORDER.to_vec()
}

/// API の target_type から種類。知らない値は None (古いアプリは一覧に出さない)。
#[uniffi::export]
pub fn poll_target_from_wire(wire: String) -> Option<PollCardTarget> {
    poll_v2::poll_target_from_wire(&wire)
}

/// ペアの候補 id (順番なし)。同じ人・空は None。
#[uniffi::export]
pub fn poll_pair_key(a: String, b: String) -> Option<String> {
    poll_v2::poll_pair_key(&a, &b)
}

/// ペアの候補 id から 2 人の idol id。形が違えば空。
#[uniffi::export]
pub fn poll_pair_members(key: String) -> Vec<String> {
    poll_v2::poll_pair_members(&key)
}

/// 披露の候補 id (`show_id|song_id`)。
#[uniffi::export]
pub fn poll_performance_key(show_id: String, song_id: String) -> String {
    poll_v2::poll_performance_key(&show_id, &song_id)
}

#[uniffi::export]
pub fn poll_performance_parts(key: String) -> Option<PerformanceKeyParts> {
    poll_v2::poll_performance_parts(&key)
}

#[uniffi::export]
pub fn poll_subject_wire(kind: PollSubjectKind) -> String {
    kind.wire().to_string()
}

#[uniffi::export]
pub fn poll_subject_from_wire(wire: String) -> Option<PollSubjectKind> {
    poll_v2::poll_subject_from_wire(&wire)
}

/// `/polls/subjects` の keys の 1 つ (`idol:ID`)。
#[uniffi::export]
pub fn poll_subject_query_key(kind: PollSubjectKind, id: String) -> String {
    poll_v2::poll_subject_query_key(kind, &id)
}

/// 「花海咲季のお題」。
#[uniffi::export]
pub fn poll_subject_heading(name: String) -> String {
    poll_v2::poll_subject_heading(&name)
}

/// 一覧の行の題の上の印字 (「SONG · 花海咲季のお題」)。
#[uniffi::export]
pub fn poll_row_imprint(target: PollCardTarget, subject_name: Option<String>) -> String {
    poll_v2::poll_row_imprint(target, subject_name.as_deref())
}

#[uniffi::export]
pub fn voter_attributes_to_json(attrs: VoterAttributes) -> String {
    poll_v2::voter_attributes_to_json(&attrs)
}

#[uniffi::export]
pub fn voter_attributes_from_json(json: String) -> VoterAttributes {
    poll_v2::voter_attributes_from_json(&json)
}

/// 投票に添える `attrs` の JSON。何も答えていなければ None (添えない)。
#[uniffi::export]
pub fn voter_attrs_payload(attrs: VoterAttributes, main_brand_ids: Vec<String>, current_year: u32) -> Option<String> {
    poll_v2::voter_attrs_payload(&attrs, &main_brand_ids, current_year)
}

/// 聞くシートを閉じたあと・設定で動かしたあとに保存する値 (どちらで閉じても聞いたことにする)。
#[uniffi::export]
pub fn voter_attributes_settled(saved: VoterAttributes, draft: VoterAttributes, record: bool) -> VoterAttributes {
    poll_v2::voter_attributes_settled(&saved, &draft, record)
}

/// アカウントに保存する本文 (PUT /users/me/voter-attributes)。
#[uniffi::export]
pub fn voter_attributes_account_body(attrs: VoterAttributes) -> String {
    poll_v2::voter_attributes_account_body(&attrs)
}

/// アカウントの応答から属性を読む。まだ保存していなければ None。
#[uniffi::export]
pub fn voter_attributes_from_account(body: String) -> Option<VoterAttributes> {
    poll_v2::voter_attributes_from_account(&body)
}

/// アカウントの値と、前の版が端末に保存した値から、使う・移す・空のどれかを決める。
#[uniffi::export]
pub fn voter_attributes_account_sync(account: Option<VoterAttributes>, legacy_json: String) -> VoterAttributesAccountSync {
    poll_v2::voter_attributes_account_sync(account, &legacy_json)
}

#[uniffi::export]
pub fn voter_gender_options() -> Vec<VoterGenderOption> {
    poll_v2::voter_gender_options()
}

#[uniffi::export]
pub fn age_band_options() -> Vec<AgeBandOption> {
    poll_v2::age_band_options()
}

#[uniffi::export]
pub fn career_year_options(current_year: u32) -> Vec<CareerYearOption> {
    poll_v2::career_year_options(current_year)
}

#[uniffi::export]
pub fn voter_gender_label(gender: Option<VoterGender>) -> String {
    poll_v2::voter_gender_label(gender)
}

#[uniffi::export]
pub fn age_band_label(age: Option<AgeBand>) -> String {
    poll_v2::age_band_label(age)
}

#[uniffi::export]
pub fn career_year_label(year: Option<u32>) -> String {
    poll_v2::career_year_label(year)
}

/// 締切後の切り口のタブ。`segments_json` はサーバの `/polls/:id/segments` の応答そのまま。
#[uniffi::export]
pub fn poll_segment_view(
    segments_json: String,
    overall: Vec<PollSegmentEntryInput>,
    brand_names: Vec<BrandShortName>,
) -> Option<PollSegmentView> {
    poll_v2::poll_segment_view(&segments_json, &overall, &brand_names)
}

/// 候補のブランド別。
#[uniffi::export]
pub fn poll_brand_breakdown(entries: Vec<PollBrandEntryInput>, brand_order: Vec<String>) -> Vec<PollBrandSection> {
    poll_v2::poll_brand_breakdown(&entries, &brand_order)
}

/// ブランド別に見せるとき、ペアの 2 人を入れ替えるか (そのブランドの子を先に出す)。
#[uniffi::export]
pub fn poll_pair_flips_for_brand(first_brand_id: String, second_brand_id: String, brand_id: String) -> bool {
    poll_v2::poll_pair_flips_for_brand(&first_brand_id, &second_brand_id, &brand_id)
}

/// ブランド別タブの頭の断り書き (またぐペアがあるときだけ)。
#[uniffi::export]
pub fn poll_brand_overlap_note(entries: Vec<PollBrandEntryInput>) -> Option<String> {
    poll_v2::poll_brand_overlap_note(&entries)
}

#[uniffi::export]
pub fn unit_emblem_style(size_pt: f64) -> UnitEmblemStyle {
    poll_v2::unit_emblem_style(size_pt)
}

#[uniffi::export]
pub fn unit_gather_layout(member_count: u32) -> UnitGatherLayout {
    poll_v2::unit_gather_layout(member_count)
}

/// 全員の顔を枠の中に並べる表 (お題の結果の画面とシェア画像)。
#[uniffi::export]
pub fn unit_face_grid(count: u32, width: f64, height: f64) -> UnitFaceGrid {
    poll_v2::unit_face_grid(count, width, height)
}

/// 行の中に全員の顔を並べるときの大きさ (pt)。
#[uniffi::export]
pub fn unit_face_line_size(count: u32) -> f64 {
    poll_v2::unit_face_line_size(count)
}

#[uniffi::export]
pub fn unit_stripe_colors(member_colors: Vec<Option<String>>) -> Vec<String> {
    poll_v2::unit_stripe_colors(&member_colors)
}

/// 投票券の帯の中身。
#[uniffi::export]
pub fn poll_vote_tray(my_vote_count: u32, is_manual_scope: bool) -> PollVoteTray {
    poll_v2::poll_vote_tray(my_vote_count, is_manual_scope)
}

/// お題の状態の札 (一覧は日単位、詳細は分まで)。
#[uniffi::export]
pub fn poll_status_label(is_active: bool, ends_at_ms: i64, now_ms: i64, precise: bool) -> String {
    poll_v2::poll_status_label(is_active, ends_at_ms, now_ms, precise)
}

/// 作る画面の見本に出す締切 (`days` 日後の、次の日本時間の朝 4 時)。
#[uniffi::export]
pub fn poll_ends_at_ms(days: u32, now_ms: i64) -> i64 {
    poll_v2::poll_ends_at_ms(days, now_ms)
}

/// 締切の日付と時刻 (端末の暦)。
#[uniffi::export]
pub fn poll_deadline(ends_at_ms: i64, tz_offset_seconds: i32) -> PollDeadline {
    poll_v2::poll_deadline(ends_at_ms, tz_offset_seconds)
}
