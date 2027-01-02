//! みんなの投票の結果を 1 枚の画像 (表彰台のポスター) にするときの中身。
//!
//! 画像の組み (表彰台・2 列) と描画は各 OS。ここが決めるのは「何を載せるか」:
//! 見出しの文言、締切前か後かの言い分け、順位の付け方 (同票は同順位)、
//! 表彰台に上げる数と下に並べる数。iOS と Android で同じ画像になるように一本化する。

use std::collections::{BTreeMap, HashMap};

use chrono::{DateTime, Datelike, FixedOffset};

use crate::domain::display_language::{tr, trf};
use crate::domain::poll_v2::{brand_groups_are_same, brand_overlap_note, counted_brands};
use crate::domain::share_text::{poll_scope, PollScope};

/// 表彰台に上げる数 (1〜3 位の 3 つ)。
const PODIUM_COUNT: usize = 3;
/// 画像に載せる上限 (表彰台 + 下の 2 列で 10)。
const CARD_LIMIT: usize = 10;
/// コメントを載せるときの上限。下の 2 列を 1 段 (2 件) に詰め、空いたところにコメントを置く
/// (題が 2 行のお題でもコメントが 3 行ほど読めるように)。
const CARD_LIMIT_WITH_COMMENT: usize = 5;

/// お題の対象。助数詞 (曲 / 人 / 組 …) を決めるのに使う。名前・印字は poll_v2::poll_target_meta。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq)]
pub enum PollCardTarget {
    Song,
    Idol,
    Unit,
    /// アイドル 2 人の組 (v2)。
    Pair,
    /// ライブ (v2)。
    Event,
    /// 公演 (v2)。
    Show,
    /// 披露 = 公演 × 曲 (v2)。
    Performance,
}

impl PollCardTarget {
    fn counter(self) -> String {
        crate::domain::poll_v2::poll_target_meta(self).count_unit
    }
}

/// サーバから来たランキングの 1 行 (票の多い順)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollCardEntryInput {
    pub entity_id: String,
    pub vote_count: u32,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollResultCardInput {
    pub title: String,
    pub target: PollCardTarget,
    /// 締切前 (投票受付中) か。締切前は「途中経過」としてその時点の日付を刷る。
    pub is_active: bool,
    pub ends_at_epoch_ms: i64,
    /// 画像を作った時刻 (締切前の「時点」に使う)。
    pub now_epoch_ms: i64,
    /// 端末の時刻帯の UTC からのずれ (秒)。日付を端末の暦で読む。
    pub tz_offset_seconds: i32,
    /// サーバの総票数。古いサーバで無いときは各行の票を足す。
    pub total_votes: Option<u32>,
    /// 票の多い順。
    pub entries: Vec<PollCardEntryInput>,
}

/// 画像に載せる 1 行。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollCardRow {
    /// 同票は同じ順位 (1, 2, 2, 4)。
    pub rank: u32,
    pub entity_id: String,
    pub vote_count: u32,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollResultCard {
    /// 見出しの前の印字 (「みんなの投票」)。
    pub kicker: String,
    /// 見出しの右の英字の印字 (`FINAL RESULT` / `INTERIM RESULT`)。
    pub imprint: String,
    /// 大見出し (お題)。
    pub title: String,
    /// 見出しの下の 1 行 (「18曲に412票 ・ 2026.10.06 締切」)。
    pub subtitle: String,
    /// 先頭の 3 件。大きく見せるのは順位が 3 までの行なので、同票で 4 件目以降も 3 位なら `rest` にも入る。
    pub podium: Vec<PollCardRow>,
    /// 続きの行 (4 件目以降、合わせて 10 件まで。コメントを載せるときは 5 件まで)。
    pub rest: Vec<PollCardRow>,
    /// 下に刷るコメント (お題に付いた公開コメント)。載せないときは None。
    pub comment: Option<PollCardComment>,
}

/// 結果画像に刷るコメント 1 件。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollCardComment {
    pub body: String,
    pub author_name: String,
    /// 書いた人の投票先 (札にする)。順位を伏せるお題の開催中は None (札を出さない)。
    pub entity_id: Option<String>,
}

/// 票の多い順の票数から順位を付ける (同票は同順位、次は飛ぶ: 1, 2, 2, 4)。
pub fn competition_ranks(votes: &[u32]) -> Vec<u32> {
    let mut ranks = Vec::with_capacity(votes.len());
    for (i, v) in votes.iter().enumerate() {
        let rank = if i > 0 && votes[i - 1] == *v { ranks[i - 1] } else { i as u32 + 1 };
        ranks.push(rank);
    }
    ranks
}

/// epoch ミリ秒を端末の暦で `YYYY.MM.DD` にする (印刷物の日付の書き方)。
fn dotted_date(epoch_ms: i64, tz_offset_seconds: i32) -> String {
    let utc = DateTime::from_timestamp_millis(epoch_ms).unwrap_or(DateTime::UNIX_EPOCH);
    let Some(offset) = FixedOffset::east_opt(tz_offset_seconds) else {
        return String::new();
    };
    let d = utc.with_timezone(&offset);
    format!("{}.{:02}.{:02}", d.year(), d.month(), d.day())
}

pub fn poll_result_card(input: &PollResultCardInput) -> PollResultCard {
    poll_result_card_with(input, None)
}

fn poll_result_card_with(input: &PollResultCardInput, comment: Option<PollCardComment>) -> PollResultCard {
    let limit = if comment.is_some() { CARD_LIMIT_WITH_COMMENT } else { CARD_LIMIT };
    let votes: Vec<u32> = input.entries.iter().map(|e| e.vote_count).collect();
    let ranks = competition_ranks(&votes);
    let rows: Vec<PollCardRow> = input
        .entries
        .iter()
        .zip(ranks)
        .take(limit)
        .map(|(e, rank)| PollCardRow { rank, entity_id: e.entity_id.clone(), vote_count: e.vote_count })
        .collect();
    let (podium, rest) = rows.split_at(rows.len().min(PODIUM_COUNT));

    let total = input.total_votes.unwrap_or_else(|| votes.iter().sum());
    let counts = trf("{n}{unit}に{votes}票", &[("n", &input.entries.len()), ("unit", &input.target.counter()), ("votes", &total)]);
    let (imprint, when) = if input.is_active {
        ("INTERIM RESULT", trf("{date} 時点の途中経過", &[("date", &dotted_date(input.now_epoch_ms, input.tz_offset_seconds))]))
    } else {
        ("FINAL RESULT", trf("{date} 締切", &[("date", &dotted_date(input.ends_at_epoch_ms, input.tz_offset_seconds))]))
    };

    PollResultCard {
        kicker: tr("みんなの投票").to_string(),
        imprint: imprint.to_string(),
        title: input.title.clone(),
        subtitle: format!("{counts}{}{when}", tr(" ・ ")),
        podium: podium.to_vec(),
        rest: rest.to_vec(),
        comment,
    }
}

// ---------------------------------------------------------------------------
// シェアの画像の組 (全体 + ブランド別)
// ---------------------------------------------------------------------------

/// X アプリの共有の受け口が受け取る画像の数。X の投稿そのものは 20 枚まで載るが、OS の共有シートから
/// 渡すときは 4 枚まで (5 枚以上を渡すと共有先に X が出ない、2026-12-07 に実機で確認)。
pub const X_IMAGE_LIMIT: u32 = 4;

/// 候補のブランド (結果の行と entity_id で突き合わせる)。ペアは 2 人のブランドをそのまま渡す。分からなければ空。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollEntryBrand {
    pub entity_id: String,
    pub brand_ids: Vec<String>,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollShareSetInput {
    /// 全体の画像の中身 (entries は票の多い順の全件)。
    pub card: PollResultCardInput,
    pub entry_brands: Vec<PollEntryBrand>,
    /// ブランドの並び (ブランド別タブと同じ)。ここに無いブランドは後ろ。
    pub brand_order: Vec<String>,
    pub brand_names: Vec<crate::domain::poll_v2::BrandShortName>,
    /// ブランド限定のお題の候補ブランド (お題の並び順)。全ブランド・候補指定のお題は空。
    /// 全体の画像の題の下の行の後ろに「シャイニーカラーズ限定」「学マス以外」と注釈を付ける。
    pub scope_brand_ids: Vec<String>,
    /// 全体の画像に刷るコメント (シートで選んだもの)。載せないときは None。
    #[uniffi(default = None)]
    pub comment: Option<PollCardComment>,
    /// コメントだけの画像に載せるもの ([`poll_share_comments`])。無ければその画像を出さない。
    #[uniffi(default = None)]
    pub comments: Option<PollShareComments>,
}

/// コメントだけの画像に載せるコメント。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollShareComments {
    /// 載せる順 (♥ の多い順)。
    pub items: Vec<PollCardComment>,
    /// 公開中のコメントの総数 (載せきれなかった分も数える)。
    pub total: u32,
}

/// シェアのシートに並べる画像 1 枚。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollShareImage {
    /// 選んだ状態を覚える鍵 (全体は `all`、ブランドはその id)。
    pub key: String,
    /// 画像の下の札 (「全体」・ブランドの略称)。
    pub label: String,
    /// ブランドの画像ならそのブランド (差し色に使う)。全体は None。
    pub brand_id: Option<String>,
    pub card: PollResultCard,
    /// ブランド別のまとめ (1 枚にブランドごとの上位を並べる) のときだけ。全体・各ブランドは None
    /// (見出しは `card` の kicker / title / subtitle を使い、表彰台と行は空)。
    pub digest: Option<Vec<PollDigestBrand>>,
    /// ブランド別 1 位 (各ブランドの 1 位だけをアイコンつきで並べる) のときだけ。外側が段 (上から)、
    /// 内側が左からの並び。見出しは `card` を使い、表彰台と行は空。
    pub brand_tops: Option<Vec<Vec<PollBrandTop>>>,
    /// コメントだけの画像のとき、載せるコメント。見出しは `card` を使い、表彰台と行は空。
    pub comments: Option<Vec<PollCardComment>>,
    /// 開いたときに ✓ を付けておくか。
    pub selected_by_default: bool,
}

/// ブランド別のまとめの 1 ブランド分。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollDigestBrand {
    pub brand_id: String,
    pub label: String,
    /// そのブランドの中の上位 (同票は同順位、3 件まで)。
    pub rows: Vec<PollCardRow>,
}

/// ブランド別 1 位の 1 ブランド分。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollBrandTop {
    pub brand_id: String,
    pub label: String,
    /// 1 位の票数。
    pub vote_count: u32,
    /// 1 位の候補。同票なら 2 つまで (絵を並べて描く)。
    pub entity_ids: Vec<String>,
    /// 同票が 3 つ以上のとき、1 つ目の名前の下に添える残りの数 (「ほか2人」)。2 つまでなら None。
    pub more_label: Option<String>,
}

/// ブランド別 1 位を 1 段に並べる数。超えたら 2 段に分ける。
const BRAND_TOP_ROW: usize = 3;
/// 同票の 1 位を絵と名前で出す数。
const BRAND_TOP_TIES: usize = 2;

/// ブランドごとの行 (票の多い順、0 票は含まない) から 1 位を取り、段に分ける。
/// 3 つまでは 1 段、それより多ければ 2 段で、割り切れないときは上の段を 1 つ多くする。
fn brand_top_rows(brands: &[PollShareImage], groups: &[Vec<PollCardEntryInput>], target: PollCardTarget) -> Vec<Vec<PollBrandTop>> {
    let tops: Vec<PollBrandTop> = brands
        .iter()
        .zip(groups)
        .filter_map(|(image, entries)| {
            let vote_count = entries.first()?.vote_count;
            let tied: Vec<&str> =
                entries.iter().take_while(|e| e.vote_count == vote_count).map(|e| e.entity_id.as_str()).collect();
            Some(PollBrandTop {
                brand_id: image.key.clone(),
                label: image.label.clone(),
                vote_count,
                entity_ids: tied.iter().take(BRAND_TOP_TIES).map(|id| id.to_string()).collect(),
                more_label: (tied.len() > BRAND_TOP_TIES)
                    .then(|| trf("ほか{n}{unit}", &[("n", &(tied.len() - 1)), ("unit", &target.counter())])),
            })
        })
        .collect();
    let per_row = if tops.len() <= BRAND_TOP_ROW { tops.len().max(1) } else { tops.len().div_ceil(2) };
    tops.chunks(per_row).map(<[PollBrandTop]>::to_vec).collect()
}

/// まとめの 1 ブランドに載せる数。
const DIGEST_ROWS: usize = 3;

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollShareSet {
    /// 全体が先頭、続けてブランドの並び順。票が無いときは空。
    pub images: Vec<PollShareImage>,
}

/// 全体とブランド別の結果画像を一度に組む。ブランドが 1 つしか無いお題は全体と同じ絵になるので
/// ブランド別を作らない。コメントがあれば、コメントだけの画像をまとめの次に足す。
/// ✓ は全体・ブランド別 1 位・ブランド別まとめ・コメントに付けておく (X に渡せる 4 枚と同じ)。
pub fn poll_share_set(input: &PollShareSetInput) -> PollShareSet {
    if input.card.entries.iter().all(|e| e.vote_count == 0) {
        return PollShareSet { images: vec![] };
    }
    let brands_of: HashMap<&str, Vec<&str>> =
        input.entry_brands.iter().map(|b| (b.entity_id.as_str(), counted_brands(&b.brand_ids))).collect();
    let order: HashMap<&str, usize> =
        input.brand_order.iter().enumerate().map(|(i, b)| (b.as_str(), i)).collect();
    let names: HashMap<&str, &str> =
        input.brand_names.iter().map(|b| (b.brand_id.as_str(), b.short_name.as_str())).collect();

    // 票の入った候補をブランドごとに (票の多い順は保ったまま)。
    // またぐペアは両方に入るので、ブランドごとの票を足すと総票数を超える。
    let mut groups: BTreeMap<(usize, String), Vec<PollCardEntryInput>> = BTreeMap::new();
    let mut overlaps = false;
    for e in input.card.entries.iter().filter(|e| e.vote_count > 0) {
        let brands = brands_of.get(e.entity_id.as_str()).map(Vec::as_slice).unwrap_or_default();
        overlaps |= brands.len() > 1;
        for brand in brands {
            let pos = order.get(brand).copied().unwrap_or(usize::MAX);
            groups.entry((pos, brand.to_string())).or_default().push(e.clone());
        }
    }

    let mut all_card = poll_result_card_with(&input.card, input.comment.clone());
    // 注釈のブランドはブランド別タブと同じ並びにする。
    let mut brands = input.brand_names.clone();
    brands.sort_by_key(|b| order.get(b.brand_id.as_str()).copied().unwrap_or(usize::MAX));
    if let Some(scope) = poll_scope(&input.card.title, &input.scope_brand_ids, &brands) {
        let note = match scope {
            PollScope::Only(names) => trf("{names}限定", &[("names", &names)]),
            PollScope::Except(names) => trf("{names}以外", &[("names", &names)]),
        };
        all_card.subtitle = format!("{}{}{note}", all_card.subtitle, tr(" ・ "));
    }
    let mut images = vec![PollShareImage {
        key: "all".to_string(),
        label: tr("全体").to_string(),
        brand_id: None,
        card: all_card,
        digest: None,
        brand_tops: None,
        comments: None,
        selected_by_default: true,
    }];
    let comment_image = poll_comment_image(input);
    if groups.len() < 2 || brand_groups_are_same(groups.values()) {
        images.extend(comment_image);
        return PollShareSet { images };
    }

    let group_entries: Vec<Vec<PollCardEntryInput>> = groups.values().cloned().collect();
    let brand_images: Vec<PollShareImage> = groups
        .into_iter()
        .map(|((_, brand_id), entries)| {
            let name = names.get(brand_id.as_str()).copied().unwrap_or(brand_id.as_str()).to_string();
            let total: u32 = entries.iter().map(|e| e.vote_count).sum();
            let mut card = poll_result_card(&PollResultCardInput {
                total_votes: Some(total),
                entries,
                ..input.card.clone()
            });
            card.kicker = trf("みんなの投票 ・ {name}", &[("name", &name)]);
            // またぐペアがあるお題は「そのブランドの票」と読めないように書く。
            card.subtitle = if overlaps {
                trf("{name}が入る{subtitle}", &[("name", &name), ("subtitle", &card.subtitle)])
            } else {
                trf("{name}の{subtitle}", &[("name", &name), ("subtitle", &card.subtitle)])
            };
            PollShareImage {
                key: brand_id.clone(),
                label: name,
                brand_id: Some(brand_id),
                card,
                digest: None,
                brand_tops: None,
                comments: None,
                selected_by_default: false,
            }
        })
        .collect();

    // 2 枚目はブランドごとの 1 位、3 枚目は上位を 1 枚に詰めたまとめ。全体とこの 2 枚に ✓ を付けておく
    // (ブランドごとの画像は X に渡せる 4 枚を超えやすいので、選びたい人だけ足す)。
    let tops = brand_top_rows(&brand_images, &group_entries, input.card.target);
    let digest: Vec<PollDigestBrand> = brand_images
        .iter()
        .map(|image| PollDigestBrand {
            brand_id: image.key.clone(),
            label: image.label.clone(),
            rows: image.card.podium.iter().chain(image.card.rest.iter()).take(DIGEST_ROWS).cloned().collect(),
        })
        .collect();
    let mut digest_card = poll_result_card(&PollResultCardInput { entries: vec![], ..input.card.clone() });
    let when = digest_card.subtitle.split(tr(" ・ ")).last().unwrap_or("").to_string();
    let mut tops_card = digest_card.clone();
    tops_card.kicker = tr("みんなの投票 ・ ブランド別 1位").to_string();
    tops_card.subtitle = trf("{n}ブランドの1位 ・ {when}", &[("n", &digest.len()), ("when", &when)]);
    if overlaps {
        tops_card.subtitle = format!("{}{}{}", tops_card.subtitle, tr(" ・ "), brand_overlap_note());
    }
    images.push(PollShareImage {
        key: "brand_tops".to_string(),
        label: tr("ブランド別 1位").to_string(),
        brand_id: None,
        card: tops_card,
        digest: None,
        brand_tops: Some(tops),
        comments: None,
        selected_by_default: true,
    });
    digest_card.kicker = tr("みんなの投票 ・ ブランド別").to_string();
    digest_card.subtitle = trf("{n}ブランドの上位 ・ {when}", &[("n", &digest.len()), ("when", &when)]);
    if overlaps {
        digest_card.subtitle = format!("{}{}{}", digest_card.subtitle, tr(" ・ "), brand_overlap_note());
    }
    images.push(PollShareImage {
        key: "brands".to_string(),
        label: tr("ブランド別まとめ").to_string(),
        brand_id: None,
        card: digest_card,
        digest: Some(digest),
        brand_tops: None,
        comments: None,
        selected_by_default: true,
    });
    images.extend(comment_image);
    images.extend(brand_images);
    PollShareSet { images }
}

/// コメントだけの画像。載せるコメントが無ければ None。
fn poll_comment_image(input: &PollShareSetInput) -> Option<PollShareImage> {
    let comments = input.comments.as_ref().filter(|c| !c.items.is_empty())?;
    let mut card = poll_result_card(&PollResultCardInput { entries: vec![], ..input.card.clone() });
    let when = card.subtitle.split(tr(" ・ ")).last().unwrap_or("").to_string();
    let shown = comments.items.len() as u32;
    card.kicker = tr("みんなのコメント").to_string();
    card.subtitle = if comments.total > shown {
        trf("{total}件のコメントから{n}件 ・ {when}", &[("total", &comments.total), ("n", &shown), ("when", &when)])
    } else {
        trf("{n}件のコメント ・ {when}", &[("n", &shown), ("when", &when)])
    };
    Some(PollShareImage {
        key: "comments".to_string(),
        label: tr("コメント").to_string(),
        brand_id: None,
        card,
        digest: None,
        brand_tops: None,
        comments: Some(comments.items.clone()),
        selected_by_default: true,
    })
}

/// シェアのボタンの文言 (選んだ枚数で変わる)。
pub fn poll_share_button_label(selected_count: u32) -> String {
    if selected_count == 0 {
        tr("本文だけシェア").to_string()
    } else {
        trf("{n} 枚をシェア", &[("n", &selected_count)])
    }
}

/// 選んだ枚数への添え書き。X に渡せる数を超えたときだけ出す。
pub fn poll_share_note(selected_count: u32) -> Option<String> {
    (selected_count > X_IMAGE_LIMIT)
        .then(|| trf(
            "Xへの共有は{limit}枚までです。{over}枚超えているため、共有先にXが表示されません。",
            &[("limit", &X_IMAGE_LIMIT), ("over", &(selected_count - X_IMAGE_LIMIT))],
        ))
}

// ---------------------------------------------------------------------------
// 結果画像に載せるコメント (♥ の多い上位 1 件)
// ---------------------------------------------------------------------------

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollShareCommentInput {
    /// 読み込んだコメント (並びは問わない)。
    pub comments: Vec<crate::domain::poll_comments::PollComment>,
    /// 端末で隠したコメント・書き手 (画像にも載せない)。
    pub hides: crate::domain::poll_comments::PollCommentLocalHides,
}

/// シェアのシートの「コメントを載せる」の 1 行。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollShareCommentPick {
    /// 全体の画像に刷る中身。
    pub comment: PollCardComment,
    /// 行の言葉 (「上位のコメントを載せる」)。
    pub label: String,
    /// 行の添え (「♥ 12」)。♥ が無ければ空。
    pub caption: String,
    /// 開いたときに載せておくか。
    pub selected_by_default: bool,
}

/// コメントだけの画像に載せる数の上限。
const COMMENT_CARD_LIMIT: usize = 5;
/// コメントだけの画像の 1 行に入る字数 (いちばん小さい字のとき、全角) と、全部で使える行数。
/// 行数は、題と主役の名前がどちらも 2 行のお題で残る高さ。名前の行と間もコメント 1 件につき 2 行と数える。
/// 文は途中で切らないので、入らないコメントは件数を減らして外す。
const COMMENT_LINE_CHARS: usize = 27;
const COMMENT_CARD_LINES: usize = 19;

/// コメントだけの画像で、1 件が使う行数の見積もり。
fn comment_card_lines(body: &str) -> usize {
    body.lines().map(|l| (crate::domain::share_text::x_weight(l)).div_ceil(COMMENT_LINE_CHARS * 2).max(1)).sum::<usize>() + 2
}

/// 結果のシェアの、コメントだけの画像に載せるコメント。公開中のものを ♥ の多い順に 5 件まで。
/// 長くて入りきらないときは、入るところまでにする (先頭の 1 件は必ず載せる)。
/// `total` はサーバーの数える公開中の総数。載せられるものが無ければ None。
pub fn poll_share_comments(input: &PollShareCommentInput, total: u32) -> Option<PollShareComments> {
    let ranked = publishable_comments(input);
    let mut room = COMMENT_CARD_LINES;
    let mut items: Vec<PollCardComment> = Vec::new();
    for c in ranked.iter().take(COMMENT_CARD_LIMIT) {
        let lines = comment_card_lines(c.body.trim());
        if lines > room && !items.is_empty() {
            break;
        }
        room = room.saturating_sub(lines);
        items.push(card_comment(c));
    }
    (!items.is_empty()).then(|| PollShareComments { total: total.max(items.len() as u32), items })
}

fn card_comment(c: &crate::domain::poll_comments::PollComment) -> PollCardComment {
    PollCardComment {
        body: c.body.trim().to_string(),
        author_name: c.author_name.clone(),
        entity_id: c.entity_id.clone(),
    }
}

/// 画像に載せてよいコメントを ♥ の多い順 (同じ数なら先に書かれた方から) に並べる。
/// 確認中・隠されたもの、端末で隠したもの・書き手は載せない。
fn publishable_comments(input: &PollShareCommentInput) -> Vec<&crate::domain::poll_comments::PollComment> {
    use crate::domain::poll_comments::PollCommentStatus;
    let hidden_ids: std::collections::HashSet<&str> = input.hides.comment_ids.iter().map(String::as_str).collect();
    let hidden_authors: std::collections::HashSet<&str> =
        input.hides.author_public_ids.iter().map(String::as_str).collect();
    let mut out: Vec<_> = input
        .comments
        .iter()
        .filter(|c| {
            c.status == PollCommentStatus::Published
                && !c.body.trim().is_empty()
                && !hidden_ids.contains(c.id.as_str())
                && !c.author_public_id.as_deref().is_some_and(|a| hidden_authors.contains(a))
        })
        .collect();
    out.sort_by(|a, b| b.like_count.cmp(&a.like_count).then(a.created_at.cmp(&b.created_at)));
    out
}

/// 結果のシェアで全体の画像に載せるコメント。公開中で ♥ の多いもの 1 件 (同じ数なら先に書かれた方)。
/// 載せられるものが無ければ None。
pub fn poll_share_comment(input: &PollShareCommentInput) -> Option<PollShareCommentPick> {
    let top = publishable_comments(input).into_iter().next()?;
    Some(PollShareCommentPick {
        comment: card_comment(top),
        label: tr("上位のコメントを載せる").to_string(),
        caption: if top.like_count > 0 { format!("♥ {}", top.like_count) } else { String::new() },
        selected_by_default: true,
    })
}

// ---------------------------------------------------------------------------
// 自分の投票の画像 (「私の投票」)
// ---------------------------------------------------------------------------

/// 「私の投票」の画像に並べる上限。1 人の票の上限 (3) と同じ。上限を超えて入れていた古い票は
/// 順位の高い方から載せる。
const VOTE_CARD_LIMIT: usize = crate::domain::community_limits::VOTE_LIMIT_PER_TARGET as usize;

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollVoteCardInput {
    pub title: String,
    pub target: PollCardTarget,
    pub is_active: bool,
    /// 締切。分からなければ None (締切の日付を刷らない)。
    pub ends_at_epoch_ms: Option<i64>,
    /// 端末の時刻帯の UTC からのずれ (秒)。**締切時点の**ずれを渡す。
    pub tz_offset_seconds: i32,
    /// 自分が票を入れた候補。
    pub my_entity_ids: Vec<String>,
    /// サーバのランキング (票の多い順)。自分の票の「いま何位か」に使う。
    pub entries: Vec<PollCardEntryInput>,
}

/// 「私の投票」に載せる 1 つ。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollVotePick {
    pub entity_id: String,
    /// ランキングでの順位 (同票は同順位)。ランキングに見当たらなければ None。
    pub rank: Option<u32>,
    pub vote_count: u32,
    /// 名前の下に刷る順位 (開催中「いま 2位」/ 締切後「2位」)。順位が無ければ空。
    pub rank_label: String,
}

#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct PollVoteCard {
    /// 見出しの前の印字 (「みんなの投票」)。
    pub kicker: String,
    /// 見出しの右の英字の印字 (`MY VOTE`)。
    pub imprint: String,
    /// 大見出し (お題)。
    pub title: String,
    /// 見出しの下の 1 行 (「3曲に投票しました ・ 2026.11.30 締切」)。
    pub subtitle: String,
    /// 帯の見出し (「わたしの投票」)。
    pub section_label: String,
    /// 自分の票 (順位の高い順、最大 3)。
    pub picks: Vec<PollVotePick>,
    /// 下の帯に刷る誘い (開催中だけ「あなたも投票しよう ・ 11月30日まで」)。締切後は None。
    pub call_to_action: Option<String>,
}

pub fn poll_vote_card(input: &PollVoteCardInput) -> PollVoteCard {
    let votes: Vec<u32> = input.entries.iter().map(|e| e.vote_count).collect();
    let ranks = competition_ranks(&votes);
    let mut picks: Vec<PollVotePick> = input
        .my_entity_ids
        .iter()
        .map(|id| {
            let found = input.entries.iter().position(|e| &e.entity_id == id);
            let rank = found.map(|i| ranks[i]);
            let vote_count = found.map(|i| input.entries[i].vote_count).unwrap_or(0);
            let rank_label = match rank {
                Some(r) if input.is_active => trf("いま {r}位", &[("r", &r)]),
                Some(r) => trf("{r}位", &[("r", &r)]),
                None => String::new(),
            };
            PollVotePick { entity_id: id.clone(), rank, vote_count, rank_label }
        })
        .collect();
    // 順位の高い順 (順位の無いものは後ろ)。同順位は渡された順のまま。
    picks.sort_by_key(|p| p.rank.unwrap_or(u32::MAX));
    let count = picks.len();
    picks.truncate(VOTE_CARD_LIMIT);

    let tz = input.tz_offset_seconds;
    let deadline = input
        .ends_at_epoch_ms
        .map(|ms| trf(" ・ {date} 締切", &[("date", &dotted_date(ms, tz))]))
        .unwrap_or_default();
    let call_to_action = input.is_active.then(|| match input.ends_at_epoch_ms {
        Some(ms) => trf("あなたも投票しよう ・ {date}まで", &[("date", &crate::domain::share_text::month_day_label(ms, tz))]),
        None => tr("あなたも投票しよう").to_string(),
    });

    PollVoteCard {
        kicker: tr("みんなの投票").to_string(),
        imprint: "MY VOTE".to_string(),
        title: input.title.clone(),
        subtitle: trf("{n}{unit}に投票しました{deadline}", &[("n", &count), ("unit", &input.target.counter()), ("deadline", &deadline)]),
        section_label: tr("わたしの投票").to_string(),
        picks,
        call_to_action,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const JST: i32 = 9 * 3600;
    // 2026-10-06 00:00 JST (= 10-05 15:00 UTC)
    const OCT6_JST: i64 = 1_791_212_400_000;

    fn input(votes: &[u32], is_active: bool) -> PollResultCardInput {
        PollResultCardInput {
            title: "秋の夜に聴きたい曲".into(),
            target: PollCardTarget::Song,
            is_active,
            ends_at_epoch_ms: OCT6_JST,
            now_epoch_ms: OCT6_JST - 86_400_000,
            tz_offset_seconds: JST,
            total_votes: None,
            entries: votes
                .iter()
                .enumerate()
                .map(|(i, v)| PollCardEntryInput { entity_id: format!("s{i}"), vote_count: *v })
                .collect(),
        }
    }

    #[test]
    fn ties_share_a_rank_and_the_next_rank_skips() {
        assert_eq!(competition_ranks(&[9, 7, 7, 5, 5, 5, 1]), vec![1, 2, 2, 4, 4, 4, 7]);
        assert_eq!(competition_ranks(&[]), Vec::<u32>::new());
    }

    #[test]
    fn podium_takes_three_and_rest_fills_up_to_ten() {
        let card = poll_result_card(&input(&[12, 11, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1], false));
        assert_eq!(card.podium.iter().map(|r| r.rank).collect::<Vec<_>>(), vec![1, 2, 3]);
        assert_eq!(card.rest.len(), 7);
        assert_eq!(card.rest.last().unwrap().rank, 10);
    }

    #[test]
    fn fewer_than_three_entries_have_no_rest() {
        let card = poll_result_card(&input(&[3, 1], false));
        assert_eq!(card.podium.len(), 2);
        assert!(card.rest.is_empty());
    }

    #[test]
    fn ended_poll_prints_deadline() {
        let card = poll_result_card(&input(&[3, 2, 1], false));
        assert_eq!(card.imprint, "FINAL RESULT");
        assert_eq!(card.subtitle, "3曲に6票 ・ 2026.10.06 締切");
    }

    fn vote_input(mine: &[&str], is_active: bool) -> PollVoteCardInput {
        let base = input(&[9, 7, 7, 5], is_active);
        PollVoteCardInput {
            title: base.title,
            target: PollCardTarget::Song,
            is_active,
            ends_at_epoch_ms: Some(OCT6_JST),
            tz_offset_seconds: JST,
            my_entity_ids: mine.iter().map(|s| s.to_string()).collect(),
            entries: base.entries,
        }
    }

    #[test]
    fn vote_card_orders_by_rank_and_labels_interim() {
        let card = poll_vote_card(&vote_input(&["s3", "s0", "s2"], true));
        assert_eq!(card.imprint, "MY VOTE");
        assert_eq!(card.picks.iter().map(|p| p.entity_id.as_str()).collect::<Vec<_>>(), vec!["s0", "s2", "s3"]);
        assert_eq!(card.picks.iter().map(|p| p.rank_label.as_str()).collect::<Vec<_>>(), vec!["いま 1位", "いま 2位", "いま 4位"]);
        assert_eq!(card.subtitle, "3曲に投票しました ・ 2026.10.06 締切");
        assert_eq!(card.call_to_action.as_deref(), Some("あなたも投票しよう ・ 10月6日まで"));
    }

    #[test]
    fn vote_card_after_deadline_has_final_rank_and_no_invite() {
        let card = poll_vote_card(&vote_input(&["s1"], false));
        assert_eq!(card.picks[0].rank_label, "2位");
        assert_eq!(card.picks[0].vote_count, 7);
        assert!(card.call_to_action.is_none());
    }

    #[test]
    fn vote_card_caps_at_vote_limit_and_keeps_unknown_last() {
        let card = poll_vote_card(&vote_input(&["zz", "s3", "s0", "s1"], true));
        assert_eq!(card.picks.len(), 3);
        assert_eq!(card.subtitle, "4曲に投票しました ・ 2026.10.06 締切");
        assert!(card.picks.iter().all(|p| p.entity_id != "zz"));
    }

    #[test]
    fn vote_card_without_deadline_skips_the_date() {
        let mut i = vote_input(&["s0"], true);
        i.ends_at_epoch_ms = None;
        let card = poll_vote_card(&i);
        assert_eq!(card.subtitle, "1曲に投票しました");
        assert_eq!(card.call_to_action.as_deref(), Some("あなたも投票しよう"));
    }

    #[test]
    fn active_poll_prints_as_of_today() {
        let mut i = input(&[3, 2, 1], true);
        i.target = PollCardTarget::Idol;
        i.total_votes = Some(40);
        let card = poll_result_card(&i);
        assert_eq!(card.imprint, "INTERIM RESULT");
        assert_eq!(card.subtitle, "3人に40票 ・ 2026.10.05 時点の途中経過");
    }

    fn share_input(entries: &[(&str, u32, &str)]) -> PollShareSetInput {
        let mut card = input(&[], false);
        card.entries = entries
            .iter()
            .map(|(id, v, _)| PollCardEntryInput { entity_id: id.to_string(), vote_count: *v })
            .collect();
        PollShareSetInput {
            card,
            entry_brands: entries
                .iter()
                .map(|(id, _, b)| PollEntryBrand { entity_id: id.to_string(), brand_ids: b.split('|').map(str::to_string).collect() })
                .collect(),
            brand_order: ["765as", "cg", "ml", "sidem", "sc"].iter().map(|s| s.to_string()).collect(),
            brand_names: [("765as", "765AS"), ("cg", "シンデレラ"), ("ml", "ミリオン")]
                .iter()
                .map(|(id, n)| crate::domain::poll_v2::BrandShortName { brand_id: id.to_string(), short_name: n.to_string() })
                .collect(),
            scope_brand_ids: vec![],
            comment: None,
            comments: None,
        }
    }

    /// ブランド限定のお題は全体の画像の題の下の行の後ろに注釈が付く。小見出しは変えない。
    #[test]
    fn share_set_notes_scope_brands_after_overall_subtitle() {
        let mut one = share_input(&[("a", 3, "ml"), ("b", 1, "ml")]);
        one.scope_brand_ids = vec!["ml".into()];
        let card = &poll_share_set(&one).images[0].card;
        assert_eq!(card.kicker, "みんなの投票");
        assert!(card.subtitle.ends_with("締切 ・ ミリオン限定"), "{}", card.subtitle);

        let mut two = share_input(&[("a", 3, "ml"), ("b", 1, "cg")]);
        two.scope_brand_ids = vec!["ml".into(), "cg".into()];
        let set = poll_share_set(&two);
        assert_eq!(set.images[0].card.kicker, "みんなの投票");
        assert!(set.images[0].card.subtitle.ends_with("締切 ・ 765AS以外"), "{}", set.images[0].card.subtitle);
        // ブランド別の画像には付けない (並んだブランドを見れば分かる)。
        assert!(set.images[1..].iter().all(|i| !i.card.subtitle.contains("以外")));
        assert_eq!(set.images[1].card.kicker, "みんなの投票 ・ ブランド別 1位");
        assert_eq!(set.images[2].card.kicker, "みんなの投票 ・ ブランド別");

        // 全ブランドのお題は今のまま。
        let all = poll_share_set(&share_input(&[("a", 3, "ml")]));
        assert_eq!(all.images[0].card.kicker, "みんなの投票");
        assert!(all.images[0].card.subtitle.ends_with("締切"));
    }

    #[test]
    fn share_set_splits_by_brand_in_brand_order() {
        let set = poll_share_set(&share_input(&[
            ("a", 9, "ml"), ("b", 7, "cg"), ("c", 5, "ml"), ("d", 3, "765as"), ("e", 2, "sc"), ("f", 1, "sidem"), ("g", 0, "cg"),
        ]));
        let keys: Vec<&str> = set.images.iter().map(|i| i.key.as_str()).collect();
        assert_eq!(keys, vec!["all", "brand_tops", "brands", "765as", "cg", "ml", "sidem", "sc"]);
        let ml = &set.images[5];
        assert_eq!(ml.card.kicker, "みんなの投票 ・ ミリオン");
        assert_eq!(ml.card.subtitle, "ミリオンの2曲に14票 ・ 2026.10.06 締切");
        assert_eq!(ml.card.podium.iter().map(|r| (r.entity_id.as_str(), r.rank)).collect::<Vec<_>>(), vec![("a", 1), ("c", 2)]);
        // 名前の分からないブランドは id のまま。
        assert_eq!(set.images[7].label, "sc");
        // ✓ は全体・ブランド別 1 位・まとめの 3 枚。
        let picked: Vec<&str> = set.images.iter().filter(|i| i.selected_by_default).map(|i| i.key.as_str()).collect();
        assert_eq!(picked, vec!["all", "brand_tops", "brands"]);
        // まとめはブランドの並び順で、各ブランドの上位。
        let digest = set.images[2].digest.as_ref().unwrap();
        assert_eq!(digest.iter().map(|b| b.brand_id.as_str()).collect::<Vec<_>>(), vec!["765as", "cg", "ml", "sidem", "sc"]);
        assert_eq!(digest[2].rows.iter().map(|r| (r.entity_id.as_str(), r.rank)).collect::<Vec<_>>(), vec![("a", 1), ("c", 2)]);
        assert_eq!(set.images[2].card.subtitle, "5ブランドの上位 ・ 2026.10.06 締切");
        assert!(set.images[2].card.podium.is_empty());
    }

    /// ブランド別 1 位はブランドの並び順に 1 位だけ。4 つ以上は 2 段で、上の段を多くする。
    #[test]
    fn share_set_brand_tops_take_the_winner_of_each_brand() {
        let set = poll_share_set(&share_input(&[
            ("a", 9, "ml"), ("b", 7, "cg"), ("c", 5, "ml"), ("d", 3, "765as"), ("e", 2, "sc"), ("f", 1, "sidem"), ("g", 0, "cg"),
        ]));
        let image = &set.images[1];
        assert_eq!(image.label, "ブランド別 1位");
        assert_eq!(image.card.subtitle, "5ブランドの1位 ・ 2026.10.06 締切");
        assert!(image.card.podium.is_empty() && image.digest.is_none());
        let rows: Vec<Vec<(&str, &str, u32)>> = image
            .brand_tops
            .as_ref()
            .unwrap()
            .iter()
            .map(|row| row.iter().map(|t| (t.brand_id.as_str(), t.entity_ids[0].as_str(), t.vote_count)).collect())
            .collect();
        assert_eq!(rows, vec![vec![("765as", "d", 3), ("cg", "b", 7), ("ml", "a", 9)], vec![("sidem", "f", 1), ("sc", "e", 2)]]);
        // ほかの画像には付かない。
        assert!(set.images.iter().filter(|i| i.key != "brand_tops").all(|i| i.brand_tops.is_none()));
    }

    /// 同票の 1 位は 2 つまで並べ、3 つ以上は残りの数を添える。
    #[test]
    fn share_set_brand_tops_show_ties() {
        let set = poll_share_set(&share_input(&[
            ("a", 4, "ml"), ("b", 4, "ml"), ("c", 2, "ml"), ("d", 1, "cg"), ("e", 1, "cg"), ("f", 1, "cg"),
        ]));
        let rows = set.images[1].brand_tops.as_ref().unwrap();
        assert_eq!(rows.len(), 1);
        assert_eq!(rows[0][0].entity_ids, vec!["d", "e"]);
        assert_eq!(rows[0][0].more_label.as_deref(), Some("ほか2曲"));
        assert_eq!(rows[0][1].entity_ids, vec!["a", "b"]);
        assert_eq!(rows[0][1].more_label, None);
    }

    /// ブランドをまたぐペアは両方のブランドに入り、断り書きと票の書き方が変わる。
    #[test]
    fn share_set_counts_a_cross_brand_pair_in_both() {
        let mut input = share_input(&[("a", 9, "ml|cg"), ("b", 7, "cg|cg"), ("c", 5, "ml|sc")]);
        input.card.target = PollCardTarget::Pair;
        let set = poll_share_set(&input);
        let keys: Vec<&str> = set.images.iter().map(|i| i.key.as_str()).collect();
        assert_eq!(keys, vec!["all", "brand_tops", "brands", "cg", "ml", "sc"]);
        // 全体の票は二重に数えない。
        assert_eq!(set.images[0].card.subtitle, "3組に21票 ・ 2026.10.06 締切");
        assert_eq!(set.images[1].card.subtitle, "3ブランドの1位 ・ 2026.10.06 締切 ・ ブランドをまたぐペアは両方に入ります");
        assert_eq!(set.images[2].card.subtitle, "3ブランドの上位 ・ 2026.10.06 締切 ・ ブランドをまたぐペアは両方に入ります");
        assert_eq!(set.images[3].card.subtitle, "シンデレラが入る2組に16票 ・ 2026.10.06 締切");
        assert_eq!(set.images[4].card.subtitle, "ミリオンが入る2組に14票 ・ 2026.10.06 締切");
        let tops = set.images[1].brand_tops.as_ref().unwrap().concat();
        assert_eq!(tops.iter().map(|t| t.entity_ids[0].as_str()).collect::<Vec<_>>(), vec!["a", "a", "c"]);
    }

    /// 全部のペアが同じ 2 ブランドをまたぐお題は、ブランド別が全体と同じになるので全体だけ。
    #[test]
    fn share_set_skips_brands_when_every_brand_is_the_same() {
        let set = poll_share_set(&share_input(&[("a", 9, "ml|cg"), ("b", 7, "cg|ml")]));
        assert_eq!(set.images.len(), 1);
    }

    #[test]
    fn share_set_with_one_brand_is_overall_only() {
        let set = poll_share_set(&share_input(&[("a", 3, "ml"), ("b", 1, "ml"), ("c", 1, "")]));
        assert_eq!(set.images.len(), 1);
        assert_eq!(set.images[0].label, "全体");
    }

    #[test]
    fn share_set_without_votes_is_empty() {
        assert!(poll_share_set(&share_input(&[("a", 0, "ml")])).images.is_empty());
        assert!(poll_share_set(&share_input(&[])).images.is_empty());
    }

    #[test]
    fn share_labels_follow_the_count() {
        assert_eq!(poll_share_button_label(0), "本文だけシェア");
        assert_eq!(poll_share_button_label(3), "3 枚をシェア");
        assert!(poll_share_note(4).is_none());
        assert_eq!(poll_share_note(5).unwrap(), "Xへの共有は4枚までです。1枚超えているため、共有先にXが表示されません。");
        assert!(poll_share_note(7).unwrap().contains("3枚超えている"));
    }

    fn comment(id: &str, likes: u32, at: i64, status: crate::domain::poll_comments::PollCommentStatus) -> crate::domain::poll_comments::PollComment {
        crate::domain::poll_comments::PollComment {
            id: id.into(),
            body: format!(" {id} の本文 "),
            entity_id: Some("s0".into()),
            author_name: format!("{id}さん"),
            author_public_id: Some(format!("u-{id}")),
            like_count: likes,
            status,
            created_at: at,
            edited: false,
        }
    }

    #[test]
    fn share_comment_picks_most_liked_published_one() {
        use crate::domain::poll_comments::{PollCommentLocalHides, PollCommentStatus::*};
        let comments = vec![
            comment("a", 3, 10, Published),
            comment("b", 9, 20, Pending),
            comment("c", 5, 30, Published),
            comment("d", 5, 5, Published),
            comment("e", 99, 1, Hidden),
        ];
        let pick = poll_share_comment(&PollShareCommentInput { comments: comments.clone(), hides: PollCommentLocalHides::default() }).unwrap();
        assert_eq!(pick.comment.body, "d の本文");
        assert_eq!(pick.caption, "♥ 5");
        assert!(pick.selected_by_default);

        // 端末で隠した書き手は載せない。
        let hides = PollCommentLocalHides { comment_ids: vec!["c".into()], author_public_ids: vec!["u-d".into()] };
        let pick = poll_share_comment(&PollShareCommentInput { comments, hides }).unwrap();
        assert_eq!(pick.comment.author_name, "aさん");

        assert!(poll_share_comment(&PollShareCommentInput { comments: vec![], hides: PollCommentLocalHides::default() }).is_none());
    }

    /// コメントだけの画像は、まとめの次・ブランドごとの前。✓ は 4 枚 (X に渡せる数) に付く。
    #[test]
    fn share_set_puts_the_comment_image_fourth() {
        let item = PollCardComment { body: "よき".into(), author_name: "P".into(), entity_id: Some("a".into()) };
        let mut input = share_input(&[("a", 3, "ml"), ("b", 1, "cg")]);
        input.comments = Some(PollShareComments { items: vec![item.clone()], total: 1 });
        let set = poll_share_set(&input);
        let keys: Vec<&str> = set.images.iter().map(|i| i.key.as_str()).collect();
        assert_eq!(keys, vec!["all", "brand_tops", "brands", "comments", "cg", "ml"]);
        assert_eq!(set.images.iter().filter(|i| i.selected_by_default).count() as u32, X_IMAGE_LIMIT);
        let image = &set.images[3];
        assert_eq!((image.label.as_str(), image.card.kicker.as_str()), ("コメント", "みんなのコメント"));
        assert_eq!(image.card.subtitle, "1件のコメント ・ 2026.10.06 締切");
        assert_eq!(image.comments.as_deref(), Some(&[item.clone()][..]));
        assert!(set.images.iter().filter(|i| i.key != "comments").all(|i| i.comments.is_none() && i.card.comment.is_none()));

        // 載せきれなかった分があれば総数も書く。1 ブランドのお題では全体の次。
        let mut one = share_input(&[("a", 3, "ml"), ("b", 1, "ml")]);
        one.comments = Some(PollShareComments { items: vec![item], total: 24 });
        let set = poll_share_set(&one);
        assert_eq!(set.images.iter().map(|i| i.key.as_str()).collect::<Vec<_>>(), vec!["all", "comments"]);
        assert_eq!(set.images[1].card.subtitle, "24件のコメントから1件 ・ 2026.10.06 締切");

        // 0 件なら出さない。
        one.comments = Some(PollShareComments { items: vec![], total: 0 });
        assert_eq!(poll_share_set(&one).images.len(), 1);
    }

    #[test]
    fn share_comments_take_up_to_five_and_never_cut_the_text() {
        use crate::domain::poll_comments::{PollCommentLocalHides, PollCommentStatus::*};
        let hides = PollCommentLocalHides::default;
        let many: Vec<_> = (0..7).map(|i| comment(&format!("c{i}"), i, 10, Published)).collect();
        let got = poll_share_comments(&PollShareCommentInput { comments: many, hides: hides() }, 30).unwrap();
        assert_eq!(got.total, 30);
        assert_eq!(got.items.len(), 5);
        assert_eq!(got.items[0].body, "c6 の本文");

        // 上限 (140 字) の長文は 2 件まで。文は切らない。
        let long = |id: &str, likes| {
            let mut c = comment(id, likes, 10, Published);
            c.body = "あ".repeat(140);
            c
        };
        let input = PollShareCommentInput { comments: vec![long("a", 3), long("b", 2), long("c", 1)], hides: hides() };
        let got = poll_share_comments(&input, 3).unwrap();
        assert_eq!(got.items.len(), 2);
        assert!(got.items.iter().all(|c| c.body.chars().count() == 140));

        // 公開中のものが無ければ None。
        let pending = PollShareCommentInput { comments: vec![comment("a", 3, 1, Pending)], hides: hides() };
        assert!(poll_share_comments(&pending, 1).is_none());
    }

    #[test]
    fn share_set_with_comment_trims_rest_on_overall_only() {
        let entries: Vec<(String, u32, &str)> = (0..12).map(|i| (format!("s{i}"), 20 - i as u32, if i % 2 == 0 { "cg" } else { "ml" })).collect();
        let refs: Vec<(&str, u32, &str)> = entries.iter().map(|(a, b, c)| (a.as_str(), *b, *c)).collect();
        let mut input = share_input(&refs);
        let without = poll_share_set(&input);
        assert_eq!(without.images[0].card.rest.len(), 7);
        assert!(without.images[0].card.comment.is_none());

        input.comment = Some(PollCardComment { body: "よき".into(), author_name: "P".into(), entity_id: None });
        let with = poll_share_set(&input);
        assert_eq!(with.images[0].card.rest.len(), 2);
        assert_eq!(with.images[0].card.comment.as_ref().unwrap().body, "よき");
        assert!(with.images.iter().skip(1).all(|i| i.card.comment.is_none()));
    }
}
