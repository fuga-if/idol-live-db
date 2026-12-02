//! バックアップ (引き継ぎコード / ファイルエクスポート) の**組み立て規則と整合判定**。
//!
//! 対象は「担当・お気に入り・メモ・参加 (user_marks)」「マイタグ (personal_tags)」
//! 「投票履歴 (poll votes)」の 3 つ。いずれも**クラウドにもサーバにも無い端末唯一データ**で、
//! 取り込み規則を 1bit でも間違えるとユーザーの担当/お気に入りが壊れる。
//! そのため「どのバイト列を作るか」「何を弾き何を取り込むか」「重複をどう解決するか」を
//! ここに集約し、境界 (空・未知バージョン・重複 id・不正 JSON) をテストで固定する。
//!
//! # 責務の線引き (docs/SHARED_CORE_STUDY.md §4-B1 と同じ流儀)
//!
//! ファイル IO・iCloud KVS (`UserMarkBackup`)・SharedPreferences・SQLite への書き込みは
//! 各 OS に残す。ここが扱うのは **文字列 ↔ 値** の純粋な変換と判定だけ:
//!
//! - 書き出し: 射影 ([`BackupExportInput`]) → payload JSON + checksum + envelope JSON
//! - 読み込み: envelope JSON → 検証済みの「入れるべき行」([`BackupImportPlan`])
//!
//! 現在時刻・端末 ID・アプリバージョンは引数で受け取る (OS 時刻を直接取らない規約)。
//!
//! # なぜ checksum まで Rust で計算するか
//!
//! checksum は **envelope に埋め込まれた payload 文字列そのもの**に対する SHA-256 で、
//! 「どうシリアライズしたか」と「何をハッシュしたか」が 1bit でもズレると自分が書いた
//! ファイルを自分で読めなくなる。両者を同じ関数の中で作れば、そのズレが原理的に起きない。
//! 外部 crate を足さずに済ませるため SHA-256 は本ファイル内に持つ (FIPS 180-4 の
//! テストベクタで固定してある)。
//!
//! # JSON のバイト規則
//!
//! payload はキー昇順 (Swift `JSONEncoder` の `.sortedKeys` と同じ並び)・区切り空白なし。
//! 文字列のエスケープは [`crate::domain::image_template_json::json_string_literal`] を
//! 再利用する (Darwin の `JSONSerialization` 流儀 = `/` を `\/` にする等)。
//! envelope は同じくキー昇順で、Darwin の `.prettyPrinted` に合わせた 2 スペース字下げ・
//! `" : "` 区切り。envelope 自体は checksum の対象外なので、この体裁が変わっても
//! 過去のファイルの検証結果には影響しない。
//!
//! # 意図的な原本との差分 (divergence)
//!
//! `userMarks` / `pollVotes` / `personalTags` の配列に**オブジェクトでない要素**が
//! 混ざっていたときの扱いだけ、iOS 原本と一致しない。iOS は
//! `topLevel["userMarks"] as? [[String: Any]]` で受けるので、1 要素でもオブジェクトで
//! なければ**配列ごと nil** になり、その項目は 0 件・skipped 0 のまま静かに素通りする
//! (Swift 6.3 実測)。ここは Android の org.json 実装 (`getJSONObject` が throw →
//! `skippedMarks++`) と同じく**要素ごとに**読み、健全な要素は取り込んで壊れた要素だけ
//! skipped に積む (上の例なら added 1 / skipped 1)。
//!
//! 両原本が食い違っている以上どちらかを選ぶしかなく、Android 側に寄せた理由は 3 つ:
//! (1) 取り込みが増える方向なので既存データを消さない (非破壊マージという本モジュールの
//! 大前提と同じ向き)、(2) 自前の書き出し器は非オブジェクト要素を作らないうえ、手で壊された
//! ファイルは checksum 検証で先に弾かれるので、この差が出る入力は実質存在しない、
//! (3) 「壊れた要素があった」ことを skipped として画面に出せる (iOS 原本は無言で 0 件)。
//! 挙動は `mixed_arrays_are_read_element_wise_unlike_ios` で固定してある。

use crate::domain::image_template_json::json_string_literal;
use crate::domain::sha256::sha256_hex;
use std::collections::{HashMap, HashSet};

/// このコアが書き出す payload の schemaVersion。
/// iOS `BackupExportImportService.currentSchemaVersion` / Android `CURRENT_SCHEMA_VERSION` と同値。
pub const BACKUP_SCHEMA_VERSION: i64 = 1;

/// envelope の版。両 OS とも読み取り時に値を検査していないので、書き出し専用の定数。
pub const BACKUP_ENVELOPE_VERSION: i64 = 1;

// MARK: - 射影 (FFI 境界を渡る値)

/// バックアップ 1 行分の user_mark。
///
/// `kind` の表記は [`BackupKindDialect`] で指定した方言。Rust の内部処理と JSON は
/// 常に canonical (iOS 表記) に正規化される。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct BackupUserMarkRecord {
    pub entity_type: String,
    pub entity_id: String,
    pub kind: String,
    pub bool_value: bool,
    /// メモ本文。`None` のときは JSON からキーごと落とす (両 OS の既存挙動)。
    pub text_value: Option<String>,
    pub updated_at: String,
}

/// 1 お題ぶんの投票履歴。`entity_ids` は「そのお題で自分が選んだ entity」の集合。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct BackupPollVoteRecord {
    pub poll_id: String,
    pub entity_ids: Vec<String>,
}

/// マイタグ 1 行分 (端末ローカル専用・サーバー非送信)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct BackupPersonalTagRecord {
    pub entity_type: String,
    pub entity_id: String,
    pub tag_name: String,
    pub created_at: String,
}

/// `kind` 列の表記ゆれ。
///
/// iOS は `UserMarkKind.rawValue` (`myPick` / `note` / `favorite` / `attended` / …) を
/// そのまま DB にも JSON にも書く。Android は DB 側が `pick` / `memo` なので、
/// JSON との境界で読み替える必要がある。呼び出し側に読み替えを任せると
/// 「ローカルの既存キー」と「バックアップの kind」で表記が食い違って重複判定が壊れるので、
/// 方言をここに渡してもらい、正規化も逆変換もこのモジュールの中で閉じる。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq)]
pub enum BackupKindDialect {
    /// iOS 表記。JSON の canonical 表記でもある。
    Canonical,
    /// Android の `user_marks.kind` 表記。
    Android,
}

/// 収支 1 件 (家計簿)。`expenses` 表の行をそのまま運ぶ。
///
/// 費目は**英字キー** (`domain::ledger::expense_category_key`) で持つ。
/// ラベルで持つと、費目の呼び方を変えた版で取り込んだときに迷子になる。
/// 知らないキーは取り込み側で「その他」に落ちるので、金額は消えない。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct BackupExpenseRecord {
    pub id: String,
    /// `YYYY-MM-DD`。
    pub date: String,
    pub category: String,
    pub amount: i64,
    pub show_id: Option<String>,
    pub event_id: Option<String>,
    pub note: Option<String>,
    /// チケット代を記録したときの券の形態 (`expenses.ticket_kind`)。古いバックアップには無い。
    pub ticket_kind: Option<String>,
    pub updated_at: String,
}

/// プレイリスト 1 つ (`playlists` + `playlist_items`)。曲は id の並びだけ。
///
/// 同一性は id (UUID)。取り込みは「ローカルに無い id のプレイリストを足すだけ」で、
/// 既にあるプレイリストの曲を足したり並べ替えたりはしない (非破壊)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct BackupPlaylistRecord {
    pub id: String,
    pub name: String,
    pub created_at: String,
    pub updated_at: String,
    /// 並び順の曲の id。
    pub song_ids: Vec<String>,
}

/// 受け取った P名刺 1 枚 (`received_producer_cards`)。名刺の中身は `#` の後ろのまま運ぶ。
///
/// 同一性は id (UUID)。写真・担当の画像は運ばない (アイドルの画像と同じく端末の中だけ)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct BackupProducerCardRecord {
    pub id: String,
    pub payload: String,
    /// `"app"` (アプリの QR・名刺ファイル) / `"paper"` (紙の名刺を取り込んだもの)。
    pub source: String,
    pub show_id: Option<String>,
    pub show_date: Option<String>,
    pub memo: Option<String>,
    pub received_at: String,
    pub updated_at: String,
    /// 最後に会ったときの受け取り方の保存のキー (`card_receive_via_key`)。None は不明 (足す前の版)。
    #[uniffi(default = None)]
    pub via: Option<String>,
    /// 会った記録 (古い順でなくてよい)。足す前の版のバックアップは空で、取り込むときに名刺の行から
    /// 1 回目の記録を作る (`card_first_meeting_id`)。
    #[uniffi(default)]
    pub meetings: Vec<BackupCardMeetingRecord>,
}

/// 受け取った名刺の会った記録 1 つ (`received_card_meetings`)。同一性は id。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct BackupCardMeetingRecord {
    pub id: String,
    /// 受け取った名刺の id。
    pub card_id: String,
    pub show_id: Option<String>,
    pub show_date: Option<String>,
    pub via: Option<String>,
    pub met_at: String,
    /// そのとき受け取った名刺の中身 (足す前の版は None)。
    #[uniffi(default = None)]
    pub payload: Option<String>,
}

/// 自分の P名刺の書いた中身 (`my_producer_card`)。担当や記録の数はアプリの記録から
/// 毎回作るので運ばない。リンクは保存の形の JSON (`card_links_to_json`) のまま。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct BackupMyProducerCardRecord {
    pub id: String,
    pub name: String,
    pub message: String,
    pub since_year: Option<i64>,
    pub links_json: String,
    /// 名刺から外した項目のキー (カンマ区切り)。
    pub hidden_fields: String,
    pub updated_at: String,
    /// 名刺のデザインのキー (`card_design_key`)。空は既定のデザイン。書体を選んでいた頃の
    /// 書体のキーが入っていることもある (`card_design_from_key` が近いデザインに読み替える)。
    #[uniffi(default = "")]
    pub design: String,
    /// 自分の QR の URL。
    #[uniffi(default = None)]
    pub qr_url: Option<String>,
    /// P名刺の画像の中身 (`profile_sheet_to_json`)。空はまだ作っていない。
    #[uniffi(default = "")]
    pub profile_json: String,
    /// 名刺に載せる担当の選択 (`card_oshi_choice_to_json`)。None はまだ選んでいない
    /// (足す前のバックアップもこれ。自動の選び方で載る)。
    #[uniffi(default = None)]
    pub card_oshi_json: Option<String>,
    /// 自分の名刺 id (`producer_card_new_id`)。機種変更しても同じ人として届くよう運ぶ。
    #[uniffi(default = None)]
    pub card_id: Option<String>,
    /// 名刺の刷る色のキー (`card_ink_key`)。None は先頭の担当の色 (足す前のバックアップもこれ)。
    #[uniffi(default = None)]
    pub ink: Option<String>,
}

/// 書き出しの入力。時刻・端末 ID・アプリ版は OS から受け取る。
#[derive(uniffi::Record, Clone, Debug)]
pub struct BackupExportInput {
    /// ISO8601 文字列。iOS は `ISO8601DateFormatter`、Android は `Instant.now().toString()`。
    pub exported_at: String,
    /// `"ios"` / `"android"`。
    pub platform: String,
    pub app_version: String,
    pub device_id: String,
    pub user_marks: Vec<BackupUserMarkRecord>,
    pub poll_votes: Vec<BackupPollVoteRecord>,
    pub personal_tags: Vec<BackupPersonalTagRecord>,
    pub expenses: Vec<BackupExpenseRecord>,
    #[uniffi(default)]
    pub playlists: Vec<BackupPlaylistRecord>,
    #[uniffi(default)]
    pub producer_cards: Vec<BackupProducerCardRecord>,
    #[uniffi(default)]
    pub my_producer_cards: Vec<BackupMyProducerCardRecord>,
    /// 担当ブランドの設定 (アプリ全体の設定の保存の形 `brand_roles_to_json`)。空はまだ決めていない
    /// (キーごと出さない)。
    #[uniffi(default = "")]
    pub brand_roles_json: String,
    /// 投票に添える属性 (保存の形 `voter_attributes_to_json`)。何も答えていなければキーごと出さない。
    #[uniffi(default = "")]
    pub voter_attributes_json: String,
}

/// 書き出し結果。`envelope_json` をそのままファイル/引き継ぎコードにすればよい。
///
/// `payload_json` と `checksum` も返すのは、サーバー経由の引き継ぎコードのように
/// envelope を組み直す経路が checksum を計算し直さずに済むようにするため。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct BackupEnvelopeDocument {
    pub payload_json: String,
    /// `"sha256:" + 小文字16進` 形式。
    pub checksum: String,
    pub envelope_json: String,
}

/// ローカルに既にある user_mark の同一性キー。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct BackupMarkKey {
    pub entity_type: String,
    pub entity_id: String,
    /// [`BackupKindDialect`] で指定した方言のまま渡してよい。
    pub kind: String,
}

/// ローカルに既にあるマイタグの同一性キー。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct BackupTagKey {
    pub entity_type: String,
    pub entity_id: String,
    pub tag_name: String,
}

/// 取り込み先の現状 (射影)。ここに無いものだけが「追加すべき行」になる。
#[derive(uniffi::Record, Clone, Debug, Default)]
pub struct BackupLocalState {
    pub mark_keys: Vec<BackupMarkKey>,
    pub tag_keys: Vec<BackupTagKey>,
    pub poll_votes: Vec<BackupPollVoteRecord>,
    /// 既にある収支の id。同じ id は入れ直さない (二重計上を防ぐ)。
    pub expense_ids: Vec<String>,
    /// 既にあるプレイリストの id。
    #[uniffi(default)]
    pub playlist_ids: Vec<String>,
    /// 既にある受け取った名刺の id。
    #[uniffi(default)]
    pub producer_card_ids: Vec<String>,
    /// 既にある自分の名刺の id。自分の名刺は 1 枚なので、あれば取り込まない。
    #[uniffi(default)]
    pub my_producer_card_ids: Vec<String>,
    /// 既にある受け取った名刺の id と中身。中身が同じ別 id の名刺は入れず、その会った記録を
    /// 既にある名刺に付け替える。
    #[uniffi(default)]
    pub producer_cards: Vec<crate::domain::card_meetings::CardStoredRef>,
    /// 既にある会った記録。同じ id は入れ直さない。付け替えた記録は、既にある名刺の同じ機会の記録があれば入れない。
    #[uniffi(default)]
    pub card_meetings: Vec<BackupCardMeetingRecord>,
    /// 端末の担当ブランドの設定 (保存の形のまま。空はまだ決めていない)。担当・メインが 1 つでもあれば取り込まない
    /// (決め直した設定を戻さない)。全部「なし」なら運んできた設定で埋める (新しい端末で、記録が無いまま
    /// はじめの案内を閉じた人の設定は何も言っていない)。
    #[uniffi(default = "")]
    pub brand_roles_json: String,
    /// 端末の投票に添える属性 (保存の形のまま)。何か 1 つでも答えていれば取り込まない。
    #[uniffi(default = "")]
    pub voter_attributes_json: String,
}

/// envelope を検証して取り出したメタ情報 (取り込み前のプレビュー用)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct BackupEnvelopeInfo {
    /// envelope に載っていなければ `None` (両 OS とも値を使っていないので拒否理由にしない)。
    pub envelope_version: Option<i64>,
    pub schema_version: i64,
    pub exported_at: String,
    pub platform: String,
    pub app_version: String,
    /// 空文字なら端末 ID の復元はできない。
    pub device_id: String,
    pub mark_count: i64,
    pub vote_count: i64,
    pub personal_tag_count: i64,
    pub expense_count: i64,
    pub playlist_count: i64,
    pub producer_card_count: i64,
    /// 形式不正で捨てた要素数 (marks / votes / personalTags の合計)。
    /// `backup_import_summary` の `skipped_marks` に渡す値。
    pub skipped_entries: i64,
}

/// 取り込み計画。実際の書き込み (SQLite / SharedPreferences / UserDefaults) は OS 側。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct BackupImportPlan {
    pub info: BackupEnvelopeInfo,
    /// ローカルに無いので挿入すべき user_mark (kind は要求された方言)。
    pub marks_to_insert: Vec<BackupUserMarkRecord>,
    /// お題ごとの「まだ持っていない entity_id」だけ。空になったお題は落とす。
    pub poll_votes_to_add: Vec<BackupPollVoteRecord>,
    pub personal_tags_to_insert: Vec<BackupPersonalTagRecord>,
    pub expenses_to_insert: Vec<BackupExpenseRecord>,
    pub playlists_to_insert: Vec<BackupPlaylistRecord>,
    pub producer_cards_to_insert: Vec<BackupProducerCardRecord>,
    pub my_producer_cards_to_insert: Vec<BackupMyProducerCardRecord>,
    /// 足す会った記録 (名刺が端末に無いものは端末が飛ばす)。
    pub card_meetings_to_insert: Vec<BackupCardMeetingRecord>,
    /// 端末に書く担当ブランドの設定 (空なら書かない)。
    pub brand_roles_json_to_restore: String,
    /// 端末に書く投票に添える属性 (空なら書かない)。
    pub voter_attributes_json_to_restore: String,
    pub added_marks: i64,
    pub added_votes: i64,
    pub added_personal_tags: i64,
    pub added_expenses: i64,
    pub added_playlists: i64,
    pub added_producer_cards: i64,
    /// 端末 ID を復元してよいか (要求されていて、かつ payload の deviceId が非空)。
    pub restore_device_id: bool,
}

/// 取り込みを中断する理由。要素単位の不正はここに来ず `skipped_entries` に積まれる。
#[derive(Debug, Clone, PartialEq, Eq, thiserror::Error, uniffi::Error)]
pub enum BackupImportError {
    #[error("ファイルの形式が正しくありません")]
    MalformedFile,
    #[error("データが破損しています")]
    ChecksumMismatch,
    #[error("対応していないバックアップ形式です (schemaVersion: {found})")]
    UnsupportedSchemaVersion { found: i64 },
}

// MARK: - kind の方言変換

/// canonical (iOS 表記) → Android の `user_marks.kind`。
///
/// Android が知らない kind (`collected` / `seat` / `owned` 等) は素通しする。
/// `user_marks.kind` に CHECK 制約は無く、既存クエリは kind を明示指定して絞るので
/// 未知の行が混ざっても無害。素通しさせておけば次に iOS へ書き戻すときそのまま戻る
/// (静かなデータ消失を防ぐ)。
pub fn backup_kind_to_android(canonical: &str) -> String {
    match canonical {
        "myPick" => "pick".to_string(),
        "note" => "memo".to_string(),
        other => other.to_string(),
    }
}

/// Android の `user_marks.kind` → canonical (iOS 表記)。
pub fn backup_kind_to_canonical(android: &str) -> String {
    match android {
        "pick" => "myPick".to_string(),
        "memo" => "note".to_string(),
        other => other.to_string(),
    }
}

/// 方言 → canonical。
fn to_canonical(kind: &str, dialect: BackupKindDialect) -> String {
    match dialect {
        BackupKindDialect::Canonical => kind.to_string(),
        BackupKindDialect::Android => backup_kind_to_canonical(kind),
    }
}

/// canonical → 方言。
fn from_canonical(kind: &str, dialect: BackupKindDialect) -> String {
    match dialect {
        BackupKindDialect::Canonical => kind.to_string(),
        BackupKindDialect::Android => backup_kind_to_android(kind),
    }
}

// MARK: - 書き出し

/// payload / checksum / envelope を一括で組み立てる。
///
/// - `poll_votes` は poll_id 昇順、`entity_ids` も昇順に並べ替える。iOS は Dictionary を
///   そのまま並べていて実行ごとに順が変わっていた (= 同じデータから違うバイト列が出ていた)。
///   checksum は自分で計算した文字列に対して付くので互換性には影響せず、決定性だけが増える。
/// - `user_marks` / `personal_tags` は渡された順を保つ (両 OS とも `SELECT *` の行順)。
pub fn build_backup_envelope(
    input: &BackupExportInput,
    dialect: BackupKindDialect,
) -> BackupEnvelopeDocument {
    let payload_json = build_payload_json(input, dialect);
    let checksum = format!("sha256:{}", sha256_hex(&payload_json));
    let envelope_json = format!(
        "{{\n  \"checksum\" : {},\n  \"envelopeVersion\" : {},\n  \"payload\" : {}\n}}",
        json_string_literal(&checksum),
        BACKUP_ENVELOPE_VERSION,
        json_string_literal(&payload_json),
    );
    BackupEnvelopeDocument {
        payload_json,
        checksum,
        envelope_json,
    }
}

/// payload だけを組み立てる (キー昇順・空白なし)。
fn build_payload_json(input: &BackupExportInput, dialect: BackupKindDialect) -> String {
    let mut votes = input.poll_votes.clone();
    for vote in &mut votes {
        vote.entity_ids.sort();
    }
    votes.sort_by(|a, b| a.poll_id.cmp(&b.poll_id));

    let marks = input
        .user_marks
        .iter()
        .map(|mark| {
            // textValue は None のときキーごと落とす (Swift の synthesized Codable が
            // encodeIfPresent を使うのと、Android が非 null のときだけ put するのに合わせる)。
            let text = match &mark.text_value {
                Some(value) => format!(",\"textValue\":{}", json_string_literal(value)),
                None => String::new(),
            };
            format!(
                "{{\"boolValue\":{},\"entityId\":{},\"entityType\":{},\"kind\":{}{},\"updatedAt\":{}}}",
                mark.bool_value,
                json_string_literal(&mark.entity_id),
                json_string_literal(&mark.entity_type),
                json_string_literal(&to_canonical(&mark.kind, dialect)),
                text,
                json_string_literal(&mark.updated_at),
            )
        })
        .collect::<Vec<_>>()
        .join(",");

    let vote_items = votes
        .iter()
        .map(|vote| {
            let ids = vote
                .entity_ids
                .iter()
                .map(|id| json_string_literal(id))
                .collect::<Vec<_>>()
                .join(",");
            format!(
                "{{\"entityIds\":[{}],\"pollId\":{}}}",
                ids,
                json_string_literal(&vote.poll_id)
            )
        })
        .collect::<Vec<_>>()
        .join(",");

    let tags = input
        .personal_tags
        .iter()
        .map(|tag| {
            format!(
                "{{\"createdAt\":{},\"entityId\":{},\"entityType\":{},\"tagName\":{}}}",
                json_string_literal(&tag.created_at),
                json_string_literal(&tag.entity_id),
                json_string_literal(&tag.entity_type),
                json_string_literal(&tag.tag_name),
            )
        })
        .collect::<Vec<_>>()
        .join(",");

    // 任意の列はキーごと落とす (personalTags と同じ扱い)。
    let expenses = input
        .expenses
        .iter()
        .map(|e| {
            let optional = [
                ("eventId", &e.event_id),
                ("note", &e.note),
                ("showId", &e.show_id),
                ("ticketKind", &e.ticket_kind),
            ]
            .into_iter()
            .filter_map(|(key, value)| {
                value
                    .as_ref()
                    .map(|v| format!(",\"{key}\":{}", json_string_literal(v)))
            })
            .collect::<String>();
            format!(
                "{{\"amount\":{},\"category\":{},\"date\":{},\"id\":{}{},\"updatedAt\":{}}}",
                e.amount,
                json_string_literal(&e.category),
                json_string_literal(&e.date),
                json_string_literal(&e.id),
                optional,
                json_string_literal(&e.updated_at),
            )
        })
        .collect::<Vec<_>>()
        .join(",");

    let playlists = input
        .playlists
        .iter()
        .map(|p| {
            let songs = p
                .song_ids
                .iter()
                .map(|id| json_string_literal(id))
                .collect::<Vec<_>>()
                .join(",");
            format!(
                "{{\"createdAt\":{},\"id\":{},\"name\":{},\"songIds\":[{}],\"updatedAt\":{}}}",
                json_string_literal(&p.created_at),
                json_string_literal(&p.id),
                json_string_literal(&p.name),
                songs,
                json_string_literal(&p.updated_at),
            )
        })
        .collect::<Vec<_>>()
        .join(",");

    // P名刺も無ければキーごと出さない (名刺を知らない版と同じ payload のまま)。
    let producer_cards_field = if input.producer_cards.is_empty() {
        String::new()
    } else {
        let items = input
            .producer_cards
            .iter()
            .map(|c| {
                let optional = [
                    ("memo", &c.memo),
                    ("showDate", &c.show_date),
                    ("showId", &c.show_id),
                ]
                .into_iter()
                .filter_map(|(key, value)| {
                    value
                        .as_ref()
                        .map(|v| format!(",\"{key}\":{}", json_string_literal(v)))
                })
                .collect::<String>();
                // 会った記録・受け取り方は足す前の版と同じ payload になるよう、あるときだけ出す。
                let meetings = if c.meetings.is_empty() {
                    String::new()
                } else {
                    let items = c
                        .meetings
                        .iter()
                        .map(|m| {
                            let optional = [
                                ("payload", &m.payload),
                                ("showDate", &m.show_date),
                                ("showId", &m.show_id),
                                ("via", &m.via),
                            ]
                            .into_iter()
                            .filter_map(|(key, value)| {
                                value
                                    .as_ref()
                                    .map(|v| format!(",\"{key}\":{}", json_string_literal(v)))
                            })
                            .collect::<String>();
                            format!(
                                "{{\"cardId\":{},\"id\":{},\"metAt\":{}{}}}",
                                json_string_literal(&m.card_id),
                                json_string_literal(&m.id),
                                json_string_literal(&m.met_at),
                                optional,
                            )
                        })
                        .collect::<Vec<_>>()
                        .join(",");
                    format!(",\"meetings\":[{items}]")
                };
                let via = c
                    .via
                    .as_deref()
                    .map(|v| format!(",\"via\":{}", json_string_literal(v)))
                    .unwrap_or_default();
                format!(
                    "{{\"id\":{}{}{},\"payload\":{},\"receivedAt\":{},\"source\":{},\"updatedAt\":{}{}}}",
                    json_string_literal(&c.id),
                    meetings,
                    optional,
                    json_string_literal(&c.payload),
                    json_string_literal(&c.received_at),
                    json_string_literal(&c.source),
                    json_string_literal(&c.updated_at),
                    via,
                )
            })
            .collect::<Vec<_>>()
            .join(",");
        format!(",\"producerCards\":[{items}]")
    };
    let my_producer_cards_field = if input.my_producer_cards.is_empty() {
        String::new()
    } else {
        let items = input
            .my_producer_cards
            .iter()
            .map(|c| {
                let since = c
                    .since_year
                    .map(|y| format!(",\"sinceYear\":{y}"))
                    .unwrap_or_default();
                // デザイン・自分の QR は足す前の版と同じ payload になるよう、あるときだけ出す。
                let design = if c.design.is_empty() {
                    String::new()
                } else {
                    format!("\"design\":{},", json_string_literal(&c.design))
                };
                let qr_url = c
                    .qr_url
                    .as_deref()
                    .map(|u| format!(",\"qrUrl\":{}", json_string_literal(u)))
                    .unwrap_or_default();
                let profile = if c.profile_json.is_empty() {
                    String::new()
                } else {
                    format!(",\"profileJson\":{}", json_string_literal(&c.profile_json))
                };
                let card_oshi = c
                    .card_oshi_json
                    .as_deref()
                    .map(|j| format!("\"cardOshiJson\":{},", json_string_literal(j)))
                    .unwrap_or_default();
                let card_id = c
                    .card_id
                    .as_deref()
                    .map(|j| format!("\"cardId\":{},", json_string_literal(j)))
                    .unwrap_or_default();
                let ink = c
                    .ink
                    .as_deref()
                    .filter(|k| !k.is_empty())
                    .map(|k| format!(",\"ink\":{}", json_string_literal(k)))
                    .unwrap_or_default();
                format!(
                    "{{{}{}{}\"hiddenFields\":{},\"id\":{}{},\"linksJson\":{},\"message\":{},\"name\":{}{}{}{},\"updatedAt\":{}}}",
                    card_id,
                    card_oshi,
                    design,
                    json_string_literal(&c.hidden_fields),
                    json_string_literal(&c.id),
                    ink,
                    json_string_literal(&c.links_json),
                    json_string_literal(&c.message),
                    json_string_literal(&c.name),
                    profile,
                    qr_url,
                    since,
                    json_string_literal(&c.updated_at),
                )
            })
            .collect::<Vec<_>>()
            .join(",");
        format!(",\"myProducerCards\":[{items}]")
    };

    // 担当ブランドもまだ決めていなければキーごと出さない。中身は保存の形の文字列のまま運ぶ。
    let brand_roles_field =
        if crate::domain::brand_role::brand_roles_configured(&input.brand_roles_json) {
            format!(
                ",\"brandRoles\":{}",
                json_string_literal(&input.brand_roles_json)
            )
        } else {
            String::new()
        };

    // 投票に添える属性も何も答えていなければキーごと出さない。
    let voter_attributes_field =
        if crate::domain::poll_v2::voter_attributes_answered(&input.voter_attributes_json) {
            format!(",\"voterAttributes\":{}", json_string_literal(&input.voter_attributes_json))
        } else {
            String::new()
        };

    // プレイリストが無ければキーごと出さない (プレイリストを知らない版と同じ payload のまま)。
    let playlists_field = if input.playlists.is_empty() {
        String::new()
    } else {
        format!(",\"playlists\":[{playlists}]")
    };

    format!(
        "{{\"appVersion\":{}{},\"deviceId\":{},\"expenses\":[{}],\"exportedAt\":{}{},\"personalTags\":[{}],\"platform\":{}{},\"pollVotes\":[{}]{},\"schemaVersion\":{},\"userMarks\":[{}]{}}}",
        json_string_literal(&input.app_version),
        brand_roles_field,
        json_string_literal(&input.device_id),
        expenses,
        json_string_literal(&input.exported_at),
        my_producer_cards_field,
        tags,
        json_string_literal(&input.platform),
        playlists_field,
        vote_items,
        producer_cards_field,
        BACKUP_SCHEMA_VERSION,
        marks,
        voter_attributes_field,
    )
}

// MARK: - 読み込み (整合判定)

// MARK: - iCloud KVS のミラー (iOS)

/// iCloud KVS のミラーに載せる価値のある行か。
///
/// 復元はどの経路も「ローカルに無いキーの行を足すだけ」(`restoreUserMarksIfAbsent` /
/// [`plan_backup_import`]) で、既存の行を上書きも削除もしない。そのため**解除済みの行**
/// (bool が false で、文字も空か空白だけ) は、入れても何も変わらない — 担当・お気に入り・
/// 参加・回収は bool が true の行だけを、メモ・座席・習熟度は文字のある行だけを読む。
/// 習熟度 (`mastery`) は bool を false のまま `text_value` に段階を入れるので、
/// bool だけで判定すると記録を落とす。
///
/// 載せないことで変わるのは 1 点だけ: 解除済みの行を先に復元した端末では、その行が
/// 「既にあるキー」になって、後で別の端末で付け直したマークが届かなかった。
/// 載せなければそれが届く (復元が増える向きなので、非破壊の大前提は崩れない)。
pub fn is_meaningful_mark(mark: &BackupUserMarkRecord) -> bool {
    mark.bool_value || crate::domain::display_join::non_empty(&mark.text_value).is_some()
}

/// [`is_meaningful_mark`] を満たす行の添字 (入力順)。KVS に書く前に 1 回呼ぶ。
pub fn meaningful_mark_indices(marks: &[BackupUserMarkRecord]) -> Vec<u32> {
    marks
        .iter()
        .enumerate()
        .filter(|(_, mark)| is_meaningful_mark(mark))
        .map(|(i, _)| i as u32)
        .collect()
}

/// 中断理由を判定して payload の中身まで取り出した結果。
struct ParsedBackup {
    info: BackupEnvelopeInfo,
    marks: Vec<BackupUserMarkRecord>,
    votes: Vec<BackupPollVoteRecord>,
    tags: Vec<BackupPersonalTagRecord>,
    expenses: Vec<BackupExpenseRecord>,
    playlists: Vec<BackupPlaylistRecord>,
    producer_cards: Vec<BackupProducerCardRecord>,
    my_producer_cards: Vec<BackupMyProducerCardRecord>,
    /// 担当ブランドの設定 (読めなければ空)。
    brand_roles_json: String,
    /// 投票に添える属性 (読めなければ空)。
    voter_attributes_json: String,
}

/// envelope を検証し、中身の件数とメタ情報だけを返す (書き込み前のプレビュー用)。
pub fn inspect_backup_envelope(
    envelope_json: &str,
) -> Result<BackupEnvelopeInfo, BackupImportError> {
    Ok(parse_backup(envelope_json)?.info)
}

/// envelope を検証し、ローカルの現状と突き合わせて「入れるべき行」を決める。
///
/// 非破壊マージ: ローカルにあるものは一切上書き・削除しない。
/// 同じキーがバックアップの中に 2 回出てきた場合も 1 回しか数えない (iOS が
/// 1 件ごとに存在確認しながら挿入するのと同じ。Android は既存キーを最初に
/// スナップショットしてしまうので二重に数えていた ≒ 件数の水増しバグ)。
pub fn plan_backup_import(
    envelope_json: &str,
    local: &BackupLocalState,
    restore_device_id: bool,
    dialect: BackupKindDialect,
) -> Result<BackupImportPlan, BackupImportError> {
    let parsed = parse_backup(envelope_json)?;

    // 既存キーは方言のまま来るので canonical に揃えてから比較する。
    let mut seen_marks: HashSet<(String, String, String)> = local
        .mark_keys
        .iter()
        .map(|k| {
            (
                k.entity_type.clone(),
                k.entity_id.clone(),
                to_canonical(&k.kind, dialect),
            )
        })
        .collect();
    let mut marks_to_insert = Vec::new();
    for mark in parsed.marks {
        let key = (
            mark.entity_type.clone(),
            mark.entity_id.clone(),
            mark.kind.clone(),
        );
        // insert が true = 既存にも計画済みにも無い。
        if seen_marks.insert(key) {
            let kind = from_canonical(&mark.kind, dialect);
            marks_to_insert.push(BackupUserMarkRecord { kind, ..mark });
        }
    }

    let mut seen_tags: HashSet<(String, String, String)> = local
        .tag_keys
        .iter()
        .map(|k| {
            (
                k.entity_type.clone(),
                k.entity_id.clone(),
                k.tag_name.clone(),
            )
        })
        .collect();
    let mut personal_tags_to_insert = Vec::new();
    for tag in parsed.tags {
        let key = (
            tag.entity_type.clone(),
            tag.entity_id.clone(),
            tag.tag_name.clone(),
        );
        if seen_tags.insert(key) {
            personal_tags_to_insert.push(tag);
        }
    }

    let mut owned: HashMap<String, HashSet<String>> = HashMap::new();
    for vote in &local.poll_votes {
        owned
            .entry(vote.poll_id.clone())
            .or_default()
            .extend(vote.entity_ids.iter().cloned());
    }
    // 同じ poll_id が複数エントリに分かれていても 1 つにまとめる (初出順を保つ)。
    let mut order: Vec<String> = Vec::new();
    let mut delta: HashMap<String, Vec<String>> = HashMap::new();
    for vote in &parsed.votes {
        let current = owned.entry(vote.poll_id.clone()).or_default();
        let missing: Vec<String> = vote
            .entity_ids
            .iter()
            .filter(|id| current.insert((*id).clone()))
            .cloned()
            .collect();
        if missing.is_empty() {
            continue;
        }
        match delta.get_mut(&vote.poll_id) {
            Some(existing) => existing.extend(missing),
            None => {
                order.push(vote.poll_id.clone());
                delta.insert(vote.poll_id.clone(), missing);
            }
        }
    }
    let poll_votes_to_add: Vec<BackupPollVoteRecord> = order
        .into_iter()
        .map(|poll_id| {
            let entity_ids = delta.remove(&poll_id).unwrap_or_default();
            BackupPollVoteRecord {
                poll_id,
                entity_ids,
            }
        })
        .collect();

    // 収支は id (UUID) で同一性を見る。同じ id を 2 回入れると金額が倍になる。
    let mut seen_expenses: HashSet<String> = local.expense_ids.iter().cloned().collect();
    let mut expenses_to_insert = Vec::new();
    for expense in parsed.expenses {
        if seen_expenses.insert(expense.id.clone()) {
            expenses_to_insert.push(expense);
        }
    }

    // プレイリストも id で見る。既にあるプレイリストの中身には触らない。
    let mut seen_playlists: HashSet<String> = local.playlist_ids.iter().cloned().collect();
    let mut playlists_to_insert = Vec::new();
    for playlist in parsed.playlists {
        if seen_playlists.insert(playlist.id.clone()) {
            playlists_to_insert.push(playlist);
        }
    }

    // 受け取った名刺も id で見る。メモを書き足した名刺を古いメモで上書きしない。
    // 中身が同じ別 id の名刺 (機種変の前後で同じ相手から受け取っていた) は入れず、その会った記録を
    // 端末にある名刺に付け替える (同じ機会の記録が端末の名刺にあれば入れない)。
    let mut seen_cards: HashSet<String> = local.producer_card_ids.iter().cloned().collect();
    seen_cards.extend(local.producer_cards.iter().map(|c| c.id.clone()));
    let mut card_by_payload: HashMap<String, String> = local
        .producer_cards
        .iter()
        .map(|c| (c.payload.clone(), c.id.clone()))
        .collect();
    let mut producer_cards_to_insert = Vec::new();
    // 会った記録は無い id のものだけ足す (端末にある名刺にも、後で会った記録を足せるように)。
    // 記録の無い名刺 (足す前の版のバックアップ) は名刺の行から 1 回目の記録を作る。
    let mut seen_meetings: HashSet<String> =
        local.card_meetings.iter().map(|m| m.id.clone()).collect();
    let mut known_meetings: Vec<crate::domain::card_meetings::CardMeetingRecord> = local
        .card_meetings
        .iter()
        .map(backup_meeting_record)
        .collect();
    let mut card_meetings_to_insert = Vec::new();
    for card in parsed.producer_cards {
        let meetings = if card.meetings.is_empty() {
            vec![BackupCardMeetingRecord {
                id: crate::domain::card_meetings::card_first_meeting_id(&card.id),
                card_id: card.id.clone(),
                show_id: card.show_id.clone(),
                show_date: card.show_date.clone(),
                via: card.via.clone(),
                met_at: card.received_at.clone(),
                payload: Some(card.payload.clone()),
            }]
        } else {
            card.meetings.clone()
        };
        let target = match card_by_payload.get(&card.payload) {
            Some(local_id) if *local_id != card.id => Some(local_id.clone()),
            _ => None,
        };
        for meeting in meetings {
            if meeting.card_id != card.id || seen_meetings.contains(&meeting.id) {
                continue;
            }
            let meeting = match &target {
                Some(local_id) => {
                    let duplicate = known_meetings.iter().any(|m| {
                        m.card_id == *local_id
                            && crate::domain::card_meetings::same_occasion(
                                m,
                                meeting.show_id.as_deref(),
                                &meeting.met_at,
                            )
                    });
                    if duplicate {
                        continue;
                    }
                    BackupCardMeetingRecord {
                        card_id: local_id.clone(),
                        ..meeting
                    }
                }
                None => meeting,
            };
            seen_meetings.insert(meeting.id.clone());
            known_meetings.push(backup_meeting_record(&meeting));
            card_meetings_to_insert.push(meeting);
        }
        if target.is_none() && seen_cards.insert(card.id.clone()) {
            card_by_payload
                .entry(card.payload.clone())
                .or_insert_with(|| card.id.clone());
            producer_cards_to_insert.push(card);
        }
    }
    // 自分の名刺は 1 枚。端末に既にあれば何も入れない (書き直した名刺を戻さない)。
    let mut my_producer_cards_to_insert = Vec::new();
    if local.my_producer_card_ids.is_empty() {
        let mut seen_mine: HashSet<String> = HashSet::new();
        for card in parsed.my_producer_cards {
            if seen_mine.insert(card.id.clone()) {
                my_producer_cards_to_insert.push(card);
            }
        }
    }

    // 担当ブランドは端末でまだ決めていないときだけ入れる (決め直した設定を古い設定で戻さない)。
    let brand_roles_json_to_restore =
        if crate::domain::brand_role::brand_roles_has_any(&local.brand_roles_json) {
            String::new()
        } else {
            parsed.brand_roles_json
        };

    // 投票に添える属性も、端末でまだ何も答えていないときだけ入れる。
    let voter_attributes_json_to_restore =
        if crate::domain::poll_v2::voter_attributes_answered(&local.voter_attributes_json) {
            String::new()
        } else {
            parsed.voter_attributes_json
        };

    let added_marks = marks_to_insert.len() as i64;
    let added_personal_tags = personal_tags_to_insert.len() as i64;
    let added_votes: i64 = poll_votes_to_add
        .iter()
        .map(|v| v.entity_ids.len() as i64)
        .sum();
    let added_expenses = expenses_to_insert.len() as i64;
    let added_playlists = playlists_to_insert.len() as i64;
    let added_producer_cards = producer_cards_to_insert.len() as i64;
    let restore_device_id = restore_device_id && !parsed.info.device_id.is_empty();

    Ok(BackupImportPlan {
        info: parsed.info,
        marks_to_insert,
        poll_votes_to_add,
        personal_tags_to_insert,
        expenses_to_insert,
        playlists_to_insert,
        producer_cards_to_insert,
        my_producer_cards_to_insert,
        card_meetings_to_insert,
        brand_roles_json_to_restore,
        voter_attributes_json_to_restore,
        added_marks,
        added_votes,
        added_personal_tags,
        added_expenses,
        added_playlists,
        added_producer_cards,
        restore_device_id,
    })
}

/// envelope → checksum 検証 → payload → 要素ごとの型チェック。
fn parse_backup(envelope_json: &str) -> Result<ParsedBackup, BackupImportError> {
    let envelope: serde_json::Value =
        serde_json::from_str(envelope_json).map_err(|_| BackupImportError::MalformedFile)?;
    let envelope = envelope
        .as_object()
        .ok_or(BackupImportError::MalformedFile)?;

    let payload_text =
        non_empty_string(envelope.get("payload")).ok_or(BackupImportError::MalformedFile)?;
    let checksum =
        non_empty_string(envelope.get("checksum")).ok_or(BackupImportError::MalformedFile)?;
    // envelopeVersion は両 OS とも値を見ていない。無い/型違いを中断理由にすると
    // 検証できるはずのファイルを弾くだけなので、読めたときだけ持ち回る。
    let envelope_version = envelope.get("envelopeVersion").and_then(integral_number);

    if checksum != format!("sha256:{}", sha256_hex(payload_text)) {
        return Err(BackupImportError::ChecksumMismatch);
    }

    let payload: serde_json::Value =
        serde_json::from_str(payload_text).map_err(|_| BackupImportError::MalformedFile)?;
    let payload = payload
        .as_object()
        .ok_or(BackupImportError::MalformedFile)?;

    let schema_version = payload
        .get("schemaVersion")
        .and_then(integral_number)
        .ok_or(BackupImportError::MalformedFile)?;
    // 「未来の版で作られたファイル」だけを弾く。古い版 (= 項目が少ない) は読める。
    if schema_version > BACKUP_SCHEMA_VERSION {
        return Err(BackupImportError::UnsupportedSchemaVersion {
            found: schema_version,
        });
    }

    let mut skipped: i64 = 0;
    let marks = parse_array(payload.get("userMarks"), &mut skipped, parse_mark);
    let votes = parse_array(payload.get("pollVotes"), &mut skipped, parse_vote);
    // personalTags は schemaVersion 1 の途中で足した項目なので、無いときは空扱い。
    let tags = parse_array(payload.get("personalTags"), &mut skipped, parse_tag);
    // expenses も同じ。**版は上げない**ので、収支を知らない版のアプリでも
    // このキーを黙って無視して残りを取り込める (逆向きも同じ)。
    let expenses = parse_array(payload.get("expenses"), &mut skipped, parse_expense);
    // playlists も版を上げずに足した項目。無ければ空。
    let playlists = parse_array(payload.get("playlists"), &mut skipped, parse_playlist);
    // P名刺も版を上げずに足した項目。無ければ空。
    let producer_cards = parse_array(
        payload.get("producerCards"),
        &mut skipped,
        parse_producer_card,
    );
    let my_producer_cards = parse_array(
        payload.get("myProducerCards"),
        &mut skipped,
        parse_my_producer_card,
    );

    Ok(ParsedBackup {
        info: BackupEnvelopeInfo {
            envelope_version,
            schema_version,
            exported_at: optional_string(payload.get("exportedAt")),
            platform: optional_string(payload.get("platform")),
            app_version: optional_string(payload.get("appVersion")),
            device_id: optional_string(payload.get("deviceId")),
            mark_count: marks.len() as i64,
            vote_count: votes.len() as i64,
            personal_tag_count: tags.len() as i64,
            expense_count: expenses.len() as i64,
            playlist_count: playlists.len() as i64,
            producer_card_count: producer_cards.len() as i64,
            skipped_entries: skipped,
        },
        marks,
        votes,
        tags,
        expenses,
        playlists,
        producer_cards,
        my_producer_cards,
        // 担当ブランドも版を上げずに足した項目。読める保存の形のときだけ持ち回る。
        brand_roles_json: payload
            .get("brandRoles")
            .and_then(|v| v.as_str())
            .filter(|j| crate::domain::brand_role::brand_roles_configured(j))
            .map(str::to_string)
            .unwrap_or_default(),
        voter_attributes_json: payload
            .get("voterAttributes")
            .and_then(|v| v.as_str())
            .filter(|j| crate::domain::poll_v2::voter_attributes_answered(j))
            .map(str::to_string)
            .unwrap_or_default(),
    })
}

/// 配列を要素ごとに読む。配列でなければ空 (件数も数えない = 数えようがない)。
/// 要素が読めなければその 1 件だけ捨てて数える (残りは取り込む)。
///
/// 非オブジェクト要素が混ざったときに「配列ごと捨てる」iOS 原本ではなく
/// 「要素ごとに捨てる」Android 原本に寄せてある。理由はモジュール冒頭の
/// 「意図的な原本との差分」を参照。
fn parse_array<T>(
    value: Option<&serde_json::Value>,
    skipped: &mut i64,
    parse: fn(&serde_json::Value) -> Option<T>,
) -> Vec<T> {
    let Some(items) = value.and_then(|v| v.as_array()) else {
        return Vec::new();
    };
    let mut out = Vec::with_capacity(items.len());
    for item in items {
        match parse(item) {
            Some(parsed) => out.push(parsed),
            None => *skipped += 1,
        }
    }
    out
}

fn parse_mark(value: &serde_json::Value) -> Option<BackupUserMarkRecord> {
    let object = value.as_object()?;
    let text_value = match object.get("textValue") {
        None | Some(serde_json::Value::Null) => None,
        Some(serde_json::Value::String(text)) => Some(text.clone()),
        // 型違いは iOS の JSONDecoder が落とすので、行ごと捨てる側に倒す。
        Some(_) => return None,
    };
    Some(BackupUserMarkRecord {
        entity_type: string_field(object, "entityType")?,
        entity_id: string_field(object, "entityId")?,
        kind: string_field(object, "kind")?,
        bool_value: object.get("boolValue")?.as_bool()?,
        text_value,
        updated_at: string_field(object, "updatedAt")?,
    })
}

fn parse_vote(value: &serde_json::Value) -> Option<BackupPollVoteRecord> {
    let object = value.as_object()?;
    let poll_id = string_field(object, "pollId")?;
    let mut entity_ids = Vec::new();
    for item in object.get("entityIds")?.as_array()? {
        entity_ids.push(item.as_str()?.to_string());
    }
    Some(BackupPollVoteRecord {
        poll_id,
        entity_ids,
    })
}

fn parse_tag(value: &serde_json::Value) -> Option<BackupPersonalTagRecord> {
    let object = value.as_object()?;
    Some(BackupPersonalTagRecord {
        entity_type: string_field(object, "entityType")?,
        entity_id: string_field(object, "entityId")?,
        tag_name: string_field(object, "tagName")?,
        created_at: string_field(object, "createdAt")?,
    })
}

fn parse_expense(value: &serde_json::Value) -> Option<BackupExpenseRecord> {
    let object = value.as_object()?;
    // 金額は整数だけ受ける。小数や文字列が来たらその 1 件を捨てる
    // (丸めて取り込むと、直した覚えのない額が帳簿に載る)。
    let amount = object.get("amount").and_then(integral_number)?;
    Some(BackupExpenseRecord {
        id: string_field(object, "id")?,
        date: string_field(object, "date")?,
        category: string_field(object, "category")?,
        amount,
        show_id: optional_field(object, "showId"),
        event_id: optional_field(object, "eventId"),
        note: optional_field(object, "note"),
        ticket_kind: optional_field(object, "ticketKind"),
        updated_at: string_field(object, "updatedAt")?,
    })
}

fn parse_playlist(value: &serde_json::Value) -> Option<BackupPlaylistRecord> {
    let object = value.as_object()?;
    let mut song_ids = Vec::new();
    for item in object.get("songIds")?.as_array()? {
        song_ids.push(item.as_str()?.to_string());
    }
    Some(BackupPlaylistRecord {
        id: string_field(object, "id")?,
        name: string_field(object, "name")?,
        created_at: string_field(object, "createdAt")?,
        updated_at: string_field(object, "updatedAt")?,
        song_ids,
    })
}

fn parse_producer_card(value: &serde_json::Value) -> Option<BackupProducerCardRecord> {
    let object = value.as_object()?;
    Some(BackupProducerCardRecord {
        id: string_field(object, "id")?,
        payload: string_field(object, "payload")?,
        source: string_field(object, "source")?,
        show_id: optional_field(object, "showId"),
        show_date: optional_field(object, "showDate"),
        memo: optional_field(object, "memo"),
        received_at: string_field(object, "receivedAt")?,
        updated_at: string_field(object, "updatedAt")?,
        via: optional_field(object, "via"),
        meetings: object
            .get("meetings")
            .and_then(|v| v.as_array())
            .map(|items| items.iter().filter_map(parse_card_meeting).collect())
            .unwrap_or_default(),
    })
}

fn backup_meeting_record(
    m: &BackupCardMeetingRecord,
) -> crate::domain::card_meetings::CardMeetingRecord {
    crate::domain::card_meetings::CardMeetingRecord {
        id: m.id.clone(),
        card_id: m.card_id.clone(),
        show_id: m.show_id.clone(),
        show_date: m.show_date.clone(),
        via: m.via.clone(),
        met_at: m.met_at.clone(),
        payload: m.payload.clone(),
    }
}

fn parse_card_meeting(value: &serde_json::Value) -> Option<BackupCardMeetingRecord> {
    let object = value.as_object()?;
    Some(BackupCardMeetingRecord {
        id: string_field(object, "id")?,
        card_id: string_field(object, "cardId")?,
        show_id: optional_field(object, "showId"),
        show_date: optional_field(object, "showDate"),
        via: optional_field(object, "via"),
        met_at: string_field(object, "metAt")?,
        payload: optional_field(object, "payload"),
    })
}

fn parse_my_producer_card(value: &serde_json::Value) -> Option<BackupMyProducerCardRecord> {
    let object = value.as_object()?;
    Some(BackupMyProducerCardRecord {
        id: string_field(object, "id")?,
        name: string_field(object, "name")?,
        message: string_field(object, "message")?,
        since_year: object.get("sinceYear").and_then(integral_number),
        links_json: string_field(object, "linksJson")?,
        hidden_fields: string_field(object, "hiddenFields")?,
        updated_at: string_field(object, "updatedAt")?,
        // 書体を選んでいた頃のバックアップは `nameFont` に書体のキーを持つ (読み替えは読む側)。
        design: optional_field(object, "design")
            .or_else(|| optional_field(object, "nameFont"))
            .unwrap_or_default(),
        qr_url: optional_field(object, "qrUrl"),
        profile_json: optional_field(object, "profileJson").unwrap_or_default(),
        card_oshi_json: optional_field(object, "cardOshiJson"),
        card_id: optional_field(object, "cardId"),
        ink: optional_field(object, "ink"),
    })
}

/// 任意の文字列列。無い/null は None、型違いも None (行は捨てない)。
fn optional_field(
    object: &serde_json::Map<String, serde_json::Value>,
    key: &str,
) -> Option<String> {
    object.get(key)?.as_str().map(|s| s.to_string())
}

fn string_field(object: &serde_json::Map<String, serde_json::Value>, key: &str) -> Option<String> {
    object.get(key)?.as_str().map(|s| s.to_string())
}

/// メタ情報用。文字列でなければ空文字 (deviceId が空 = 復元しない、に自然に落ちる)。
fn optional_string(value: Option<&serde_json::Value>) -> String {
    value.and_then(|v| v.as_str()).unwrap_or("").to_string()
}

fn non_empty_string(value: Option<&serde_json::Value>) -> Option<&str> {
    match value?.as_str()? {
        "" => None,
        text => Some(text),
    }
}

/// 整数として読める数値だけを受ける。
/// `1.0` を通すのは iOS の `NSNumber as? Int` が通していたため。文字列は通さない
/// (Android の `getInt` は `"1"` も通すが、書き出し側が数値しか作らないので合わせない)。
fn integral_number(value: &serde_json::Value) -> Option<i64> {
    if let Some(int) = value.as_i64() {
        return Some(int);
    }
    let float = value.as_f64()?;
    if float.fract() == 0.0 && float >= i64::MIN as f64 && float <= i64::MAX as f64 {
        Some(float as i64)
    } else {
        None
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn mark(entity_id: &str, kind: &str) -> BackupUserMarkRecord {
        BackupUserMarkRecord {
            entity_type: "idol".to_string(),
            entity_id: entity_id.to_string(),
            kind: kind.to_string(),
            bool_value: true,
            text_value: None,
            updated_at: "2026-01-02T03:04:05Z".to_string(),
        }
    }

    fn tag(entity_id: &str, name: &str) -> BackupPersonalTagRecord {
        BackupPersonalTagRecord {
            entity_type: "song".to_string(),
            entity_id: entity_id.to_string(),
            tag_name: name.to_string(),
            created_at: "2026-01-02T03:04:05Z".to_string(),
        }
    }

    fn vote(poll_id: &str, ids: &[&str]) -> BackupPollVoteRecord {
        BackupPollVoteRecord {
            poll_id: poll_id.to_string(),
            entity_ids: ids.iter().map(|s| s.to_string()).collect(),
        }
    }

    #[test]
    fn kvs_mirror_keeps_only_rows_that_change_something_on_restore() {
        let unset = |kind: &str, text: Option<&str>| BackupUserMarkRecord {
            bool_value: false,
            text_value: text.map(str::to_string),
            ..mark("x", kind)
        };
        let marks = vec![
            mark("a", "myPick"),     // 0 付いている
            unset("myPick", None),   // 1 外した担当
            unset("attended", None), // 2 取り消した参加
            BackupUserMarkRecord {
                text_value: Some("live".into()),
                ..mark("b", "attended")
            }, // 3
            unset("mastery", Some("3")), // 4 習熟度は bool が false
            unset("mastery", None),  // 5 未設定に戻した習熟度
            unset("note", Some("")), // 6 消したメモ
            unset("note", Some("  ")), // 7 空白だけのメモ
            unset("seat", Some("アリーナ A3")), // 8
        ];
        assert_eq!(meaningful_mark_indices(&marks), vec![0, 3, 4, 8]);
        assert!(meaningful_mark_indices(&[]).is_empty());
    }

    fn export_input() -> BackupExportInput {
        BackupExportInput {
            exported_at: "2026-08-25T00:00:00Z".to_string(),
            platform: "ios".to_string(),
            app_version: "1.7.0".to_string(),
            device_id: "device-1".to_string(),
            user_marks: vec![mark("idol_1", "myPick")],
            poll_votes: vec![vote("poll_1", &["b", "a"])],
            personal_tags: vec![tag("song_1", "神曲")],
            expenses: vec![expense("exp_1", 9_000)],
            playlists: vec![],
            producer_cards: vec![],
            my_producer_cards: vec![],
            brand_roles_json: String::new(),
            voter_attributes_json: String::new(),
        }
    }

    fn producer_card(id: &str, memo: Option<&str>) -> BackupProducerCardRecord {
        BackupProducerCardRecord {
            id: id.to_string(),
            payload: format!("AQ_{id}"),
            source: "app".to_string(),
            show_id: Some("show_1".to_string()),
            show_date: Some("2026-10-05".to_string()),
            memo: memo.map(|m| m.to_string()),
            received_at: "2026-10-05T21:00:00Z".to_string(),
            updated_at: "2026-10-05T21:00:00Z".to_string(),
            via: None,
            meetings: vec![],
        }
    }

    /// 会った記録・受け取り方・自分の名刺 id も運ぶ。記録の無い古いバックアップは名刺の行から
    /// 1 回目の記録を作り、端末にある記録は入れ直さない。
    #[test]
    fn card_meetings_and_card_id_round_trip() {
        let mut input = export_input();
        let plain = build_backup_envelope(&input, BackupKindDialect::Canonical);
        assert!(!plain.payload_json.contains("meetings"));

        let mut card = producer_card("c1", None);
        card.via = Some("nearby".to_string());
        card.meetings = vec![
            BackupCardMeetingRecord {
                id: "m_c1".to_string(),
                card_id: "c1".to_string(),
                show_id: Some("show_1".to_string()),
                show_date: Some("2026-10-05".to_string()),
                via: Some("camera_qr".to_string()),
                met_at: "2026-10-05T21:00:00Z".to_string(),
                payload: Some("AQ_c1_old".to_string()),
            },
            BackupCardMeetingRecord {
                id: "m2".to_string(),
                card_id: "c1".to_string(),
                show_id: None,
                show_date: None,
                via: Some("nearby".to_string()),
                met_at: "2026-12-01T21:00:00Z".to_string(),
                payload: None,
            },
        ];
        let mut mine = my_card("ふがP");
        mine.card_id = Some("AAAAAAAAAAA".to_string());
        input.producer_cards = vec![card.clone(), producer_card("c_old", None)];
        input.my_producer_cards = vec![mine.clone()];
        let doc = build_backup_envelope(&input, BackupKindDialect::Canonical);
        let plan = plan_backup_import(
            &doc.envelope_json,
            &BackupLocalState::default(),
            false,
            BackupKindDialect::Canonical,
        )
        .expect("読める");
        assert_eq!(plan.producer_cards_to_insert[0], card);
        assert_eq!(plan.my_producer_cards_to_insert, vec![mine]);
        let ids: Vec<&str> = plan
            .card_meetings_to_insert
            .iter()
            .map(|m| m.id.as_str())
            .collect();
        assert_eq!(
            ids,
            vec!["m_c1", "m2", "m_c_old"],
            "古い名刺は名刺の行から 1 回目の記録を作る"
        );
        assert_eq!(
            plan.card_meetings_to_insert[2].met_at,
            "2026-10-05T21:00:00Z"
        );
        assert_eq!(
            plan.card_meetings_to_insert[2].payload.as_deref(),
            Some("AQ_c_old"),
            "1 回目の記録は名刺の中身を持つ"
        );
        assert_eq!(
            plan.card_meetings_to_insert[0].payload.as_deref(),
            Some("AQ_c1_old"),
            "記録の中身も運ぶ"
        );

        // 端末に名刺も 1 回目の記録もあれば、足すのは新しい記録だけ。
        let local = BackupLocalState {
            producer_card_ids: vec!["c1".to_string(), "c_old".to_string()],
            card_meetings: vec![
                meeting_rec("m_c1", "c1", Some("show_1"), "2026-10-05T21:00:00Z"),
                meeting_rec("m_c_old", "c_old", Some("show_1"), "2026-10-05T21:00:00Z"),
            ],
            ..BackupLocalState::default()
        };
        let plan = plan_backup_import(
            &doc.envelope_json,
            &local,
            false,
            BackupKindDialect::Canonical,
        )
        .expect("読める");
        assert!(plan.producer_cards_to_insert.is_empty());
        let ids: Vec<&str> = plan
            .card_meetings_to_insert
            .iter()
            .map(|m| m.id.as_str())
            .collect();
        assert_eq!(ids, vec!["m2"]);
    }

    fn meeting_rec(id: &str, card: &str, show: Option<&str>, at: &str) -> BackupCardMeetingRecord {
        BackupCardMeetingRecord {
            id: id.to_string(),
            card_id: card.to_string(),
            show_id: show.map(str::to_string),
            show_date: show.map(|_| "2026-10-05".to_string()),
            via: None,
            met_at: at.to_string(),
            payload: None,
        }
    }

    /// 中身が同じ別 id の名刺は入れず、その会った記録を端末にある名刺に付け替える (同じ機会の記録は入れない)。
    #[test]
    fn meetings_of_a_skipped_duplicate_card_move_to_the_local_card() {
        let mut input = export_input();
        let mut card = producer_card("backup_c", None);
        card.payload = "AQ_same".to_string();
        card.meetings = vec![
            meeting_rec("bm1", "backup_c", Some("show_1"), "2026-10-05T21:00:00Z"),
            meeting_rec("bm2", "backup_c", Some("show_2"), "2026-12-01T21:00:00Z"),
        ];
        // 足す前の版のバックアップ (記録が無い) も、名刺の行から作った 1 回目を付け替える。
        let mut legacy = producer_card("backup_old", None);
        legacy.payload = "AQ_legacy".to_string();
        legacy.show_id = Some("show_9".to_string());
        legacy.received_at = "2026-03-01T10:00:00Z".to_string();
        input.producer_cards = vec![card, legacy];
        let doc = build_backup_envelope(&input, BackupKindDialect::Canonical);
        let local = BackupLocalState {
            producer_card_ids: vec!["local_c".to_string(), "local_old".to_string()],
            producer_cards: vec![
                crate::domain::card_meetings::CardStoredRef {
                    id: "local_c".into(),
                    payload: "AQ_same".into(),
                },
                crate::domain::card_meetings::CardStoredRef {
                    id: "local_old".into(),
                    payload: "AQ_legacy".into(),
                },
            ],
            card_meetings: vec![
                meeting_rec("lm1", "local_c", Some("show_1"), "2026-10-05T20:00:00Z"),
                meeting_rec("m_local_old", "local_old", None, "2026-05-01T10:00:00Z"),
            ],
            ..BackupLocalState::default()
        };
        let plan = plan_backup_import(
            &doc.envelope_json,
            &local,
            false,
            BackupKindDialect::Canonical,
        )
        .expect("読める");
        assert!(
            plan.producer_cards_to_insert.is_empty(),
            "中身が同じ名刺は入れない"
        );
        let moved: Vec<(&str, &str)> = plan
            .card_meetings_to_insert
            .iter()
            .map(|m| (m.id.as_str(), m.card_id.as_str()))
            .collect();
        assert_eq!(
            moved,
            vec![("bm2", "local_c"), ("m_backup_old", "local_old")],
            "同じ公演の記録 (bm1) は端末の記録と重ねない"
        );
    }

    fn my_card(name: &str) -> BackupMyProducerCardRecord {
        BackupMyProducerCardRecord {
            id: "me".to_string(),
            name: name.to_string(),
            message: "現地派".to_string(),
            since_year: Some(2014),
            links_json: r#"[{"kind":"x","value":"fuga_p"}]"#.to_string(),
            hidden_fields: "attended".to_string(),
            updated_at: "2026-10-05T21:00:00Z".to_string(),
            design: String::new(),
            qr_url: None,
            profile_json: String::new(),
            card_oshi_json: None,
            card_id: None,
            ink: None,
        }
    }

    /// 受け取った名刺は id で重複を見る。自分の名刺は端末にあれば入れない。
    #[test]
    fn producer_cards_round_trip_and_skip_existing() {
        let mut input = export_input();
        input.producer_cards = vec![
            producer_card("c1", Some("物販列で隣")),
            producer_card("c2", None),
        ];
        input.my_producer_cards = vec![my_card("ふがP")];
        let doc = build_backup_envelope(&input, BackupKindDialect::Canonical);
        let local = BackupLocalState {
            producer_card_ids: vec!["c2".to_string()],
            ..BackupLocalState::default()
        };
        let plan = plan_backup_import(
            &doc.envelope_json,
            &local,
            false,
            BackupKindDialect::Canonical,
        )
        .expect("読める");
        assert_eq!(plan.info.producer_card_count, 2);
        assert_eq!(plan.added_producer_cards, 1);
        assert_eq!(
            plan.producer_cards_to_insert,
            vec![producer_card("c1", Some("物販列で隣"))]
        );
        assert_eq!(plan.my_producer_cards_to_insert, vec![my_card("ふがP")]);

        let has_mine = BackupLocalState {
            my_producer_card_ids: vec!["me".to_string()],
            ..BackupLocalState::default()
        };
        let plan = plan_backup_import(
            &doc.envelope_json,
            &has_mine,
            false,
            BackupKindDialect::Canonical,
        )
        .expect("読める");
        assert!(plan.my_producer_cards_to_insert.is_empty());
        assert_eq!(plan.added_producer_cards, 2);
    }

    /// デザイン・自分の QR・P名刺の画像も運ぶ。無ければキーを出さない (足す前の版と同じ payload)。
    #[test]
    fn my_card_design_and_qr_round_trip() {
        let mut input = export_input();
        input.my_producer_cards = vec![my_card("ふがP")];
        let plain = build_backup_envelope(&input, BackupKindDialect::Canonical);
        assert!(!plain.payload_json.contains("design"));
        assert!(!plain.payload_json.contains("qrUrl"));
        assert!(!plain.payload_json.contains("profileJson"));
        assert!(!plain.payload_json.contains("cardOshiJson"));
        assert!(!plain.payload_json.contains("\"ink\""));

        let mut card = my_card("ふがP");
        card.design = "formal".to_string();
        card.ink = Some("oshi:765as_星井美希".to_string());
        card.qr_url = Some("https://lit.link/fuga".to_string());
        card.profile_json =
            r#"{"style":"career","answers":[{"q":"message","text":"よろしく"}]}"#.to_string();
        card.card_oshi_json = Some(r#"["765as_星井美希"]"#.to_string());
        input.my_producer_cards = vec![card.clone()];
        let doc = build_backup_envelope(&input, BackupKindDialect::Canonical);
        let plan = plan_backup_import(
            &doc.envelope_json,
            &BackupLocalState::default(),
            false,
            BackupKindDialect::Canonical,
        )
        .expect("読める");
        assert_eq!(plan.my_producer_cards_to_insert, vec![card]);
    }

    /// 書体を選んでいた頃のバックアップ (`nameFont`) も読む。
    #[test]
    fn my_card_old_name_font_is_read_as_design() {
        let old = serde_json::json!({
            "hiddenFields": "", "id": "me", "linksJson": "[]", "message": "",
            "name": "ふがP", "nameFont": "mincho", "updatedAt": "2026-10-05T21:00:00Z",
        });
        assert_eq!(parse_my_producer_card(&old).unwrap().design, "mincho");
        // 担当の選択を足す前のバックアップは「まだ選んでいない」。
        assert_eq!(parse_my_producer_card(&old).unwrap().card_oshi_json, None);
        let new = serde_json::json!({
            "design": "pop", "hiddenFields": "", "id": "me", "linksJson": "[]", "message": "",
            "name": "ふがP", "nameFont": "mincho", "updatedAt": "2026-10-05T21:00:00Z",
        });
        assert_eq!(parse_my_producer_card(&new).unwrap().design, "pop");
    }

    /// 投票に添える属性を運ぶ。何も答えていなければキーを出さず、端末で答えていれば取り込まない。
    #[test]
    fn voter_attributes_round_trip_only_into_an_unanswered_device() {
        let plain = build_backup_envelope(&export_input(), BackupKindDialect::Canonical);
        assert!(!plain.payload_json.contains("voterAttributes"));

        let mut input = export_input();
        input.voter_attributes_json = r#"{"gender":"female","career_start_year":2018}"#.to_string();
        let doc = build_backup_envelope(&input, BackupKindDialect::Canonical);
        assert!(doc.payload_json.contains("voterAttributes"));
        let plan = plan_backup_import(&doc.envelope_json, &BackupLocalState::default(), false, BackupKindDialect::Canonical)
            .expect("読める");
        assert_eq!(plan.voter_attributes_json_to_restore, input.voter_attributes_json);

        // 端末で 1 つでも答えていれば戻さない。
        let answered = BackupLocalState {
            voter_attributes_json: r#"{"age":"20s"}"#.to_string(),
            ..BackupLocalState::default()
        };
        let plan = plan_backup_import(&doc.envelope_json, &answered, false, BackupKindDialect::Canonical).expect("読める");
        assert_eq!(plan.voter_attributes_json_to_restore, "");

        // 何も答えていない (聞いただけ) の属性は運ばない。
        input.voter_attributes_json = r#"{"prompted":true}"#.to_string();
        let doc = build_backup_envelope(&input, BackupKindDialect::Canonical);
        assert!(!doc.payload_json.contains("voterAttributes"));
    }

    /// 担当ブランドの設定を運ぶ。決めていなければキーを出さず、端末で決めていれば取り込まない。
    #[test]
    fn brand_roles_round_trip_only_into_an_unset_device() {
        let plain = build_backup_envelope(&export_input(), BackupKindDialect::Canonical);
        assert!(!plain.payload_json.contains("brandRoles"));
        let none = plan_backup_import(
            &plain.envelope_json,
            &BackupLocalState::default(),
            false,
            BackupKindDialect::Canonical,
        )
        .expect("読める");
        assert_eq!(none.brand_roles_json_to_restore, "");

        let mut input = export_input();
        input.brand_roles_json = r#"{"main":["765","ml"],"oshi":["cg"]}"#.to_string();
        let doc = build_backup_envelope(&input, BackupKindDialect::Canonical);
        let plan = plan_backup_import(
            &doc.envelope_json,
            &BackupLocalState::default(),
            false,
            BackupKindDialect::Canonical,
        )
        .expect("読める");
        assert_eq!(plan.brand_roles_json_to_restore, input.brand_roles_json);

        let set = BackupLocalState {
            brand_roles_json: r#"{"main":["sc"]}"#.to_string(),
            ..BackupLocalState::default()
        };
        let plan = plan_backup_import(
            &doc.envelope_json,
            &set,
            false,
            BackupKindDialect::Canonical,
        )
        .expect("読める");
        assert_eq!(plan.brand_roles_json_to_restore, "");
        // 端末の設定が全部「なし」なら、運んできた設定で埋める。
        let all_none = BackupLocalState {
            brand_roles_json: r#"{"main":[],"oshi":[]}"#.to_string(),
            ..BackupLocalState::default()
        };
        let plan = plan_backup_import(
            &doc.envelope_json,
            &all_none,
            false,
            BackupKindDialect::Canonical,
        )
        .expect("読める");
        assert_eq!(plan.brand_roles_json_to_restore, input.brand_roles_json);

        // 全部なしで決めた設定も「決めた」として運ぶ。壊れた文字列は運ばない。
        input.brand_roles_json = r#"{"main":[],"oshi":[]}"#.to_string();
        let doc = build_backup_envelope(&input, BackupKindDialect::Canonical);
        assert!(doc.payload_json.contains("brandRoles"));
        input.brand_roles_json = "{".to_string();
        let doc = build_backup_envelope(&input, BackupKindDialect::Canonical);
        assert!(!doc.payload_json.contains("brandRoles"));
    }

    /// 名刺が無ければ payload にキーを出さない。
    #[test]
    fn empty_producer_cards_are_omitted_from_payload() {
        let doc = build_backup_envelope(&export_input(), BackupKindDialect::Canonical);
        assert!(!doc.payload_json.contains("producerCards"));
        assert!(!doc.payload_json.contains("myProducerCards"));
    }

    fn playlist(id: &str, songs: &[&str]) -> BackupPlaylistRecord {
        BackupPlaylistRecord {
            id: id.to_string(),
            name: "遠征の行き".to_string(),
            created_at: "2026-10-03T00:00:00Z".to_string(),
            updated_at: "2026-10-03T00:00:00Z".to_string(),
            song_ids: songs.iter().map(|s| s.to_string()).collect(),
        }
    }

    /// プレイリストは id で重複を見て、ローカルに無いものだけ足す。曲の並びは保つ。
    #[test]
    fn playlists_round_trip_and_skip_existing_ids() {
        let mut input = export_input();
        input.playlists = vec![playlist("pl_1", &["b", "a"]), playlist("pl_2", &["c"])];
        let doc = build_backup_envelope(&input, BackupKindDialect::Canonical);
        let local = BackupLocalState {
            playlist_ids: vec!["pl_2".to_string()],
            ..BackupLocalState::default()
        };
        let plan = plan_backup_import(
            &doc.envelope_json,
            &local,
            false,
            BackupKindDialect::Canonical,
        )
        .expect("読める");
        assert_eq!(plan.info.playlist_count, 2);
        assert_eq!(plan.added_playlists, 1);
        assert_eq!(
            plan.playlists_to_insert,
            vec![playlist("pl_1", &["b", "a"])]
        );
    }

    /// プレイリストが無ければ payload にキーを出さない (知らない版と同じ中身のまま)。
    #[test]
    fn empty_playlists_are_omitted_from_payload() {
        let doc = build_backup_envelope(&export_input(), BackupKindDialect::Canonical);
        assert!(!doc.payload_json.contains("playlists"));
    }

    fn expense(id: &str, amount: i64) -> BackupExpenseRecord {
        BackupExpenseRecord {
            id: id.to_string(),
            date: "2026-09-19".to_string(),
            category: "ticket".to_string(),
            amount,
            show_id: Some("show_1".to_string()),
            event_id: Some("event_1".to_string()),
            note: None,
            ticket_kind: None,
            updated_at: "2026-09-19T12:00:00Z".to_string(),
        }
    }

    /// envelope を組んで自分で読み直せる (checksum も schemaVersion も通る)。
    #[test]
    fn round_trips_own_envelope() {
        let doc = build_backup_envelope(&export_input(), BackupKindDialect::Canonical);
        let plan = plan_backup_import(
            &doc.envelope_json,
            &BackupLocalState::default(),
            true,
            BackupKindDialect::Canonical,
        )
        .expect("自分で書いた envelope は必ず読める");
        assert_eq!(plan.added_marks, 1);
        assert_eq!(plan.added_votes, 2);
        assert_eq!(plan.added_personal_tags, 1);
        assert!(plan.restore_device_id);
        assert_eq!(plan.info.device_id, "device-1");
        assert_eq!(plan.info.platform, "ios");
        assert_eq!(plan.info.schema_version, 1);
        assert_eq!(plan.info.envelope_version, Some(1));
        assert_eq!(plan.info.skipped_entries, 0);
    }

    // MARK: 書き出しのバイト規則

    /// payload はキー昇順・空白なし。textValue が None ならキーごと落ちる。
    #[test]
    fn payload_keys_are_sorted_and_compact() {
        let doc = build_backup_envelope(&export_input(), BackupKindDialect::Canonical);
        assert_eq!(
            doc.payload_json,
            concat!(
                r#"{"appVersion":"1.7.0","deviceId":"device-1","#,
                r#""expenses":[{"amount":9000,"category":"ticket","date":"2026-09-19","id":"exp_1","#,
                r#""eventId":"event_1","showId":"show_1","updatedAt":"2026-09-19T12:00:00Z"}],"#,
                r#""exportedAt":"2026-08-25T00:00:00Z","#,
                r#""personalTags":[{"createdAt":"2026-01-02T03:04:05Z","entityId":"song_1","entityType":"song","tagName":"神曲"}],"#,
                r#""platform":"ios","pollVotes":[{"entityIds":["a","b"],"pollId":"poll_1"}],"schemaVersion":1,"#,
                r#""userMarks":[{"boolValue":true,"entityId":"idol_1","entityType":"idol","kind":"myPick","updatedAt":"2026-01-02T03:04:05Z"}]}"#
            )
        );
    }

    /// 収支は id で重複を弾き、ローカルに無いものだけ入れる計画になる。
    #[test]
    fn expenses_are_planned_by_id() {
        let mut input = export_input();
        let mut with_kind = expense("exp_2", 12_000);
        with_kind.ticket_kind = Some("stream".to_string());
        input.expenses = vec![expense("exp_1", 9_000), with_kind];
        let doc = build_backup_envelope(&input, BackupKindDialect::Canonical);

        let local = BackupLocalState {
            expense_ids: vec!["exp_1".to_string()],
            ..BackupLocalState::default()
        };
        let plan = plan_backup_import(
            &doc.envelope_json,
            &local,
            false,
            BackupKindDialect::Canonical,
        )
        .expect("読める");

        assert_eq!(plan.info.expense_count, 2);
        assert_eq!(plan.added_expenses, 1);
        assert_eq!(plan.expenses_to_insert.len(), 1);
        assert_eq!(plan.expenses_to_insert[0].id, "exp_2");
        assert_eq!(plan.expenses_to_insert[0].amount, 12_000);
        assert_eq!(
            plan.expenses_to_insert[0].show_id.as_deref(),
            Some("show_1")
        );
        // 券の形態 (形態ごとの二重計上の判定に使う) も持ち越す。
        assert_eq!(
            plan.expenses_to_insert[0].ticket_kind.as_deref(),
            Some("stream")
        );
    }

    /// 収支を知らない版が書いたファイル (expenses キーが無い) も、そのまま取り込める。
    #[test]
    fn older_backup_without_expenses_still_imports() {
        let mut input = export_input();
        input.expenses = vec![];
        let doc = build_backup_envelope(&input, BackupKindDialect::Canonical);
        let stripped = doc.payload_json.replace("\"expenses\":[],", "");
        let checksum = format!("sha256:{}", sha256_hex(&stripped));
        let envelope = format!(
            "{{\"checksum\":{},\"envelopeVersion\":1,\"payload\":{}}}",
            json_string_literal(&checksum),
            json_string_literal(&stripped),
        );

        let plan = plan_backup_import(
            &envelope,
            &BackupLocalState::default(),
            false,
            BackupKindDialect::Canonical,
        )
        .expect("読める");
        assert_eq!(plan.info.expense_count, 0);
        assert_eq!(plan.added_expenses, 0);
        assert_eq!(plan.added_marks, 1);
        assert_eq!(plan.info.skipped_entries, 0);
    }

    /// checksum を外部の SHA-256 実装 (`shasum -a 256`) で計算した値に固定する。
    /// 自前ハッシュと payload バイト列の両方が同時にズレていないことを 1 本で押さえる。
    #[test]
    fn checksum_is_pinned_to_an_external_sha256() {
        let doc = build_backup_envelope(&export_input(), BackupKindDialect::Canonical);
        assert_eq!(
            doc.checksum,
            "sha256:c68eccaca9f998fb7d76029a3ba067d9818275eb0e6f541a1bfb945cc3647e0a"
        );
    }

    /// textValue があるときだけ kind と updatedAt の間 (昇順の位置) に入る。
    #[test]
    fn text_value_appears_in_sorted_position() {
        let mut input = export_input();
        input.user_marks = vec![BackupUserMarkRecord {
            text_value: Some("最高\n だった".to_string()),
            ..mark("event_1", "note")
        }];
        let doc = build_backup_envelope(&input, BackupKindDialect::Canonical);
        assert!(doc.payload_json.contains(
            r#"{"boolValue":true,"entityId":"event_1","entityType":"idol","kind":"note","textValue":"最高\n だった","updatedAt":"2026-01-02T03:04:05Z"}"#
        ));
    }

    /// エクスポートは決定的: poll は poll_id 昇順、entity_ids も昇順に整列される。
    #[test]
    fn export_sorts_poll_votes_deterministically() {
        let mut input = export_input();
        input.poll_votes = vec![vote("z", &["c", "a"]), vote("a", &["b"])];
        let first = build_backup_envelope(&input, BackupKindDialect::Canonical);
        input.poll_votes = vec![vote("a", &["b"]), vote("z", &["a", "c"])];
        let second = build_backup_envelope(&input, BackupKindDialect::Canonical);
        assert_eq!(first.envelope_json, second.envelope_json);
        assert!(first.payload_json.contains(
            r#""pollVotes":[{"entityIds":["b"],"pollId":"a"},{"entityIds":["a","c"],"pollId":"z"}]"#
        ));
    }

    /// envelope はキー昇順・2 スペース字下げ・`" : "` 区切り (Darwin の prettyPrinted 流儀)。
    #[test]
    fn envelope_layout_is_stable() {
        let doc = build_backup_envelope(&export_input(), BackupKindDialect::Canonical);
        let lines: Vec<&str> = doc.envelope_json.lines().collect();
        assert_eq!(lines[0], "{");
        assert!(lines[1].starts_with("  \"checksum\" : \"sha256:"));
        assert_eq!(lines[2], "  \"envelopeVersion\" : 1,");
        assert!(lines[3].starts_with("  \"payload\" : \"{"));
        assert_eq!(lines[4], "}");
    }

    /// `/` は `\/` にエスケープする (Darwin の JSONSerialization 流儀を踏襲)。
    #[test]
    fn escapes_forward_slash_like_darwin() {
        let mut input = export_input();
        input.app_version = "1.0/beta".to_string();
        let doc = build_backup_envelope(&input, BackupKindDialect::Canonical);
        assert!(doc.payload_json.contains(r#""appVersion":"1.0\/beta""#));
        // エスケープしても読み戻しは通る (checksum は書いた文字列に対して付くため)。
        assert!(plan_backup_import(
            &doc.envelope_json,
            &BackupLocalState::default(),
            false,
            BackupKindDialect::Canonical
        )
        .is_ok());
    }

    // MARK: kind の方言

    /// Android が知らない kind は素通しする (次に iOS へ戻したとき復元できる)。
    #[test]
    fn unknown_kinds_pass_through_both_ways() {
        for kind in ["collected", "seat", "owned", "attended"] {
            assert_eq!(backup_kind_to_android(kind), kind);
            assert_eq!(backup_kind_to_canonical(kind), kind);
        }
        assert_eq!(backup_kind_to_android("myPick"), "pick");
        assert_eq!(backup_kind_to_canonical("pick"), "myPick");
        assert_eq!(backup_kind_to_android("note"), "memo");
        assert_eq!(backup_kind_to_canonical("memo"), "note");
    }

    /// Android 方言で取り込むと、既存キーも取り込み結果も Android 表記で揃う。
    #[test]
    fn android_dialect_normalizes_both_sides() {
        let mut input = export_input();
        input.user_marks = vec![mark("i1", "myPick"), mark("i2", "note")];
        let doc = build_backup_envelope(&input, BackupKindDialect::Canonical);

        let local = BackupLocalState {
            // ローカルは Android 表記。canonical の myPick と同じものとして弾かれる。
            mark_keys: vec![BackupMarkKey {
                entity_type: "idol".to_string(),
                entity_id: "i1".to_string(),
                kind: "pick".to_string(),
            }],
            ..Default::default()
        };
        let plan = plan_backup_import(
            &doc.envelope_json,
            &local,
            false,
            BackupKindDialect::Android,
        )
        .expect("読める");
        assert_eq!(plan.added_marks, 1);
        assert_eq!(plan.marks_to_insert[0].entity_id, "i2");
        assert_eq!(plan.marks_to_insert[0].kind, "memo");
    }

    // MARK: 整合判定 (中断する条件)

    #[test]
    fn rejects_non_json() {
        assert_eq!(
            plan_backup_import(
                "これはJSONではない",
                &BackupLocalState::default(),
                false,
                BackupKindDialect::Canonical
            ),
            Err(BackupImportError::MalformedFile)
        );
    }

    #[test]
    fn rejects_envelope_without_payload_or_checksum() {
        for json in [
            r#"{"envelopeVersion":1,"checksum":"sha256:x"}"#,
            r#"{"envelopeVersion":1,"payload":"{}"}"#,
            r#"{"envelopeVersion":1,"checksum":"","payload":"{}"}"#,
            r#"{"envelopeVersion":1,"checksum":"sha256:x","payload":""}"#,
            r#"{"envelopeVersion":1,"checksum":123,"payload":"{}"}"#,
            "[]",
        ] {
            assert_eq!(
                inspect_backup_envelope(json),
                Err(BackupImportError::MalformedFile),
                "{json} は弾かれるべき"
            );
        }
    }

    /// envelopeVersion は無くても中断しない (両 OS とも値を使っていない)。
    #[test]
    fn missing_envelope_version_is_tolerated() {
        let doc = build_backup_envelope(&export_input(), BackupKindDialect::Canonical);
        let stripped = format!(
            "{{\"checksum\":{},\"payload\":{}}}",
            json_string_literal(&doc.checksum),
            json_string_literal(&doc.payload_json)
        );
        let info = inspect_backup_envelope(&stripped).expect("envelopeVersion 無しでも読める");
        assert_eq!(info.envelope_version, None);
        assert_eq!(info.mark_count, 1);
    }

    /// payload を 1 文字でも書き換えたら checksum 不一致で中断する。
    #[test]
    fn detects_tampered_payload() {
        let doc = build_backup_envelope(&export_input(), BackupKindDialect::Canonical);
        let tampered = doc.payload_json.replace("device-1", "device-2");
        let json = format!(
            "{{\"checksum\":{},\"envelopeVersion\":1,\"payload\":{}}}",
            json_string_literal(&doc.checksum),
            json_string_literal(&tampered)
        );
        assert_eq!(
            inspect_backup_envelope(&json),
            Err(BackupImportError::ChecksumMismatch)
        );
    }

    /// checksum が合っていても payload が JSON でなければ形式エラー。
    #[test]
    fn rejects_payload_that_is_not_json_object() {
        for payload in ["not json", "[]", "\"text\"", "{}"] {
            let json = format!(
                "{{\"checksum\":\"sha256:{}\",\"envelopeVersion\":1,\"payload\":{}}}",
                sha256_hex(payload),
                json_string_literal(payload)
            );
            assert_eq!(
                inspect_backup_envelope(&json),
                Err(BackupImportError::MalformedFile),
                "payload={payload} は弾かれるべき"
            );
        }
    }

    /// schemaVersion が現行より新しければ中断 (値をそのままユーザーに見せる)。
    #[test]
    fn rejects_future_schema_version() {
        let json = envelope_of(r#"{"schemaVersion":2}"#);
        assert_eq!(
            inspect_backup_envelope(&json),
            Err(BackupImportError::UnsupportedSchemaVersion { found: 2 })
        );
        let json = envelope_of(r#"{"schemaVersion":99}"#);
        assert_eq!(
            inspect_backup_envelope(&json),
            Err(BackupImportError::UnsupportedSchemaVersion { found: 99 })
        );
    }

    /// 現行以下の schemaVersion は読む (0 や負も含む。古い版を弾く理由がない)。
    #[test]
    fn accepts_current_and_older_schema_versions() {
        for version in [-1, 0, 1] {
            let json = envelope_of(&format!(r#"{{"schemaVersion":{version}}}"#));
            let info = inspect_backup_envelope(&json).expect("現行以下は読める");
            assert_eq!(info.schema_version, version);
            // 項目が丸ごと無い古い payload は空扱い (personalTags 追加前のファイル)。
            assert_eq!(
                (info.mark_count, info.vote_count, info.personal_tag_count),
                (0, 0, 0)
            );
        }
    }

    /// 整数値の 1.0 は通す (iOS の NSNumber as? Int 相当)。文字列や小数は形式エラー。
    #[test]
    fn schema_version_must_be_an_integral_number() {
        assert_eq!(
            inspect_backup_envelope(&envelope_of(r#"{"schemaVersion":1.0}"#))
                .unwrap()
                .schema_version,
            1
        );
        for payload in [
            r#"{"schemaVersion":"1"}"#,
            r#"{"schemaVersion":1.5}"#,
            r#"{"schemaVersion":null}"#,
            "{}",
        ] {
            assert_eq!(
                inspect_backup_envelope(&envelope_of(payload)),
                Err(BackupImportError::MalformedFile),
                "{payload} は弾かれるべき"
            );
        }
    }

    // MARK: 要素単位のスキップ

    /// 壊れた要素だけを捨てて、健全な要素は取り込む。件数は 3 種の合計。
    #[test]
    fn skips_only_broken_entries() {
        let payload = concat!(
            r#"{"schemaVersion":1,"userMarks":["#,
            r#"{"entityType":"idol","entityId":"ok","kind":"myPick","boolValue":true,"updatedAt":"t"},"#,
            r#"{"entityType":"idol","entityId":"no_kind","boolValue":true,"updatedAt":"t"},"#,
            r#"{"entityType":"idol","entityId":"bool_as_number","kind":"myPick","boolValue":1,"updatedAt":"t"},"#,
            r#""文字列要素""#,
            r#"],"pollVotes":[{"pollId":"p","entityIds":["a"]},{"pollId":"p2","entityIds":[1]},{"entityIds":["x"]}],"#,
            r#""personalTags":[{"entityType":"song","entityId":"s","tagName":"n","createdAt":"c"},{"entityType":"song"}]}"#
        );
        let plan = plan_backup_import(
            &envelope_of(payload),
            &BackupLocalState::default(),
            false,
            BackupKindDialect::Canonical,
        )
        .expect("全体は中断しない");
        assert_eq!(plan.added_marks, 1);
        assert_eq!(plan.marks_to_insert[0].entity_id, "ok");
        assert_eq!(plan.added_votes, 1);
        assert_eq!(plan.added_personal_tags, 1);
        // marks 3 + votes 2 + tags 1
        assert_eq!(plan.info.skipped_entries, 6);
    }

    /// textValue は null / 未指定なら None、文字列ならそのまま、型違いなら行ごとスキップ。
    #[test]
    fn text_value_typing_matches_ios_decoder() {
        let payload = concat!(
            r#"{"schemaVersion":1,"userMarks":["#,
            r#"{"entityType":"e","entityId":"null","kind":"note","boolValue":false,"textValue":null,"updatedAt":"t"},"#,
            r#"{"entityType":"e","entityId":"text","kind":"note","boolValue":false,"textValue":"メモ","updatedAt":"t"},"#,
            r#"{"entityType":"e","entityId":"number","kind":"note","boolValue":false,"textValue":5,"updatedAt":"t"}"#,
            "]}"
        );
        let plan = plan_backup_import(
            &envelope_of(payload),
            &BackupLocalState::default(),
            false,
            BackupKindDialect::Canonical,
        )
        .unwrap();
        assert_eq!(plan.added_marks, 2);
        assert_eq!(plan.marks_to_insert[0].text_value, None);
        assert_eq!(plan.marks_to_insert[1].text_value, Some("メモ".to_string()));
        assert_eq!(plan.info.skipped_entries, 1);
    }

    /// 非オブジェクト要素が混ざっても、健全な要素は取り込み、壊れた要素だけ数える。
    /// iOS 原本は `as? [[String: Any]]` が配列ごと nil になり 0 件・skipped 0 で素通りする。
    /// ここは Android (org.json) 側に寄せた意図的な差分なので、その差分ごとピン留めする。
    #[test]
    fn mixed_arrays_are_read_element_wise_unlike_ios() {
        let payload = concat!(
            r#"{"schemaVersion":1,"userMarks":["#,
            r#"{"entityType":"idol","entityId":"ok","kind":"myPick","boolValue":true,"updatedAt":"t"},"#,
            r#"42"#,
            r#"],"pollVotes":[{"pollId":"p","entityIds":["a"]},null],"#,
            r#""personalTags":[{"entityType":"song","entityId":"s","tagName":"n","createdAt":"c"},["x"]]}"#
        );
        let plan = plan_backup_import(
            &envelope_of(payload),
            &BackupLocalState::default(),
            false,
            BackupKindDialect::Canonical,
        )
        .expect("壊れた要素があっても全体は中断しない");
        // iOS 原本ならこの 3 項目はすべて 0 件になっていた。
        assert_eq!(
            (plan.added_marks, plan.added_votes, plan.added_personal_tags),
            (1, 1, 1)
        );
        assert_eq!(plan.marks_to_insert[0].entity_id, "ok");
        assert_eq!(plan.personal_tags_to_insert[0].tag_name, "n");
        assert_eq!(plan.poll_votes_to_add[0].entity_ids, vec!["a".to_string()]);
        // 3 項目それぞれ 1 要素ずつ壊れている (iOS 原本は 0)。
        assert_eq!(plan.info.skipped_entries, 3);
        // 下見の件数も「読めた分」を返す。
        assert_eq!(
            (
                plan.info.mark_count,
                plan.info.vote_count,
                plan.info.personal_tag_count
            ),
            (1, 1, 1)
        );
    }

    /// 配列であるべき所が配列でなければ、その項目は空扱い (数えようがないので skip も 0)。
    #[test]
    fn non_array_sections_are_treated_as_empty() {
        let payload = r#"{"schemaVersion":1,"userMarks":{},"pollVotes":"x","personalTags":3}"#;
        let info = inspect_backup_envelope(&envelope_of(payload)).unwrap();
        assert_eq!(
            (info.mark_count, info.vote_count, info.personal_tag_count),
            (0, 0, 0)
        );
        assert_eq!(info.skipped_entries, 0);
    }

    // MARK: 重複・衝突の解決

    /// ローカルに同じ (entityType, entityId, kind) があれば足さない (非破壊マージ)。
    #[test]
    fn existing_marks_are_never_overwritten() {
        let mut input = export_input();
        input.user_marks = vec![mark("i1", "myPick"), mark("i2", "favorite")];
        let doc = build_backup_envelope(&input, BackupKindDialect::Canonical);
        let local = BackupLocalState {
            mark_keys: vec![BackupMarkKey {
                entity_type: "idol".to_string(),
                entity_id: "i1".to_string(),
                kind: "myPick".to_string(),
            }],
            ..Default::default()
        };
        let plan = plan_backup_import(
            &doc.envelope_json,
            &local,
            false,
            BackupKindDialect::Canonical,
        )
        .unwrap();
        assert_eq!(plan.added_marks, 1);
        assert_eq!(plan.marks_to_insert[0].entity_id, "i2");
    }

    /// バックアップの中に同じキーが 2 回あっても 1 件しか数えない (件数の水増しを防ぐ)。
    #[test]
    fn duplicate_keys_inside_backup_count_once() {
        let mut input = export_input();
        input.user_marks = vec![
            mark("i1", "myPick"),
            BackupUserMarkRecord {
                updated_at: "9999".to_string(),
                ..mark("i1", "myPick")
            },
        ];
        input.personal_tags = vec![tag("s1", "神曲"), tag("s1", "神曲")];
        let doc = build_backup_envelope(&input, BackupKindDialect::Canonical);
        let plan = plan_backup_import(
            &doc.envelope_json,
            &BackupLocalState::default(),
            false,
            BackupKindDialect::Canonical,
        )
        .unwrap();
        assert_eq!(plan.added_marks, 1);
        // 先勝ち: 後から来た同キーの行は捨てる。
        assert_eq!(plan.marks_to_insert[0].updated_at, "2026-01-02T03:04:05Z");
        assert_eq!(plan.added_personal_tags, 1);
    }

    /// マイタグは (entityType, entityId, tagName) が一致したら足さない。
    #[test]
    fn existing_personal_tags_are_skipped() {
        let mut input = export_input();
        input.personal_tags = vec![tag("s1", "神曲"), tag("s1", "泣ける"), tag("s2", "神曲")];
        let doc = build_backup_envelope(&input, BackupKindDialect::Canonical);
        let local = BackupLocalState {
            tag_keys: vec![BackupTagKey {
                entity_type: "song".to_string(),
                entity_id: "s1".to_string(),
                tag_name: "神曲".to_string(),
            }],
            ..Default::default()
        };
        let plan = plan_backup_import(
            &doc.envelope_json,
            &local,
            false,
            BackupKindDialect::Canonical,
        )
        .unwrap();
        assert_eq!(plan.added_personal_tags, 2);
    }

    /// 投票履歴はお題ごとの集合の差分だけ返す。全部持っていればそのお題は消える。
    #[test]
    fn poll_votes_merge_as_set_difference() {
        let mut input = export_input();
        input.poll_votes = vec![vote("p1", &["a", "b", "c"]), vote("p2", &["x"])];
        let doc = build_backup_envelope(&input, BackupKindDialect::Canonical);
        let local = BackupLocalState {
            poll_votes: vec![vote("p1", &["a"]), vote("p2", &["x"])],
            ..Default::default()
        };
        let plan = plan_backup_import(
            &doc.envelope_json,
            &local,
            false,
            BackupKindDialect::Canonical,
        )
        .unwrap();
        assert_eq!(plan.added_votes, 2);
        assert_eq!(plan.poll_votes_to_add, vec![vote("p1", &["b", "c"])]);
    }

    /// 同じ poll_id が複数エントリに割れていても 1 つにまとめ、重複は 1 回しか数えない。
    #[test]
    fn duplicate_poll_ids_are_unioned() {
        let payload = concat!(
            r#"{"schemaVersion":1,"pollVotes":["#,
            r#"{"pollId":"p","entityIds":["a","b"]},"#,
            r#"{"pollId":"p","entityIds":["b","c"]}"#,
            "]}"
        );
        let plan = plan_backup_import(
            &envelope_of(payload),
            &BackupLocalState::default(),
            false,
            BackupKindDialect::Canonical,
        )
        .unwrap();
        assert_eq!(plan.added_votes, 3);
        assert_eq!(plan.poll_votes_to_add, vec![vote("p", &["a", "b", "c"])]);
    }

    // MARK: 端末 ID

    /// deviceId が空・非文字列なら、要求されていても復元しない。
    #[test]
    fn device_id_is_restored_only_when_present_and_requested() {
        let with_id = envelope_of(r#"{"schemaVersion":1,"deviceId":"abc"}"#);
        let empty_id = envelope_of(r#"{"schemaVersion":1,"deviceId":""}"#);
        let no_id = envelope_of(r#"{"schemaVersion":1}"#);
        let numeric_id = envelope_of(r#"{"schemaVersion":1,"deviceId":42}"#);
        let plan = |json: &str, restore: bool| {
            plan_backup_import(
                json,
                &BackupLocalState::default(),
                restore,
                BackupKindDialect::Canonical,
            )
            .unwrap()
            .restore_device_id
        };
        assert!(plan(&with_id, true));
        assert!(!plan(&with_id, false));
        assert!(!plan(&empty_id, true));
        assert!(!plan(&no_id, true));
        assert!(!plan(&numeric_id, true));
    }

    // MARK: SHA-256

    /// FIPS 180-4 / NIST の既知テストベクタ。
    #[test]
    fn sha256_matches_known_vectors() {
        assert_eq!(
            sha256_hex(""),
            "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
        );
        assert_eq!(
            sha256_hex("abc"),
            "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
        );
        assert_eq!(
            sha256_hex("abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq"),
            "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1"
        );
        // 2 ブロック超え + 長さフィールドの繰り上がり。
        assert_eq!(
            sha256_hex(
                "abcdefghbcdefghicdefghijdefghijkefghijklfghijklmghijklmnhijklmnoijklmnopjklmnopqklmnopqrlmnopqrsmnopqrstnopqrstu"
            ),
            "cf5b16a778af8380036ce59e7b0492370b249b11e8f07a51afac45037afee9d1"
        );
        // 非 ASCII は UTF-8 バイト列としてハッシュする (日本語メモが入るため重要)。
        assert_eq!(
            sha256_hex("日本語"),
            "77710aedc74ecfa33685e33a6c7df5cc83004da1bdcef7fb280f5c2b2e97e0a5"
        );
    }

    /// テスト用: 任意の payload 文字列を正しい checksum つき envelope に包む。
    fn envelope_of(payload: &str) -> String {
        format!(
            "{{\"checksum\":\"sha256:{}\",\"envelopeVersion\":1,\"payload\":{}}}",
            sha256_hex(payload),
            json_string_literal(payload)
        )
    }
}
