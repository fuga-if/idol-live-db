//! 楽曲の検索欄に打った文 → 楽曲の検索クエリ (`SongSearchQuery`)。
//!
//! 「千早が武道館で歌った曲」「去年の合同ライブで初披露された曲」のような文から、
//! **名前** (アイドル・ユニット・会場・ライブ・作家・CD・シリーズ・ブランド) と
//! **決まった言葉** (年・合同・初披露・ソロ・配信中・回収した・多い順…) を拾って条件にし、
//! 残った語は曲名で探す。端末の中だけで、打つたびに動く。
//!
//! ## 照合の規則はここに書かない
//!
//! 名前に当たるかは `text_search_index` (畳み込み・索引) と `entity_resolution`
//! (当たり方の強さ) が決める。ここが決めるのは「文のどこを名前として切り出すか」だけ。
//! 規則を書き足すと、画面の検索と当たる語が食い違う。
//!
//! ## 切り出し方
//!
//! 1. 文全体が曲名の一部なら、文のまま曲名で探す (`GO MY WAY！！`)
//! 2. 決まった言葉を畳んだ文の上で探して切り出す (`去年` `合同ライブ` `初披露` `歌った`)
//! 3. 残った切れ端ごとに: 切れ端そのものが名前ならそれ。曲名の一部ならそのまま曲名で探す。
//!    どちらでもなければ、左から「名前に当たる最も長い切れ」を取っていく
//! 4. 名前にも決まった言葉にもならなかった所は、端の助詞を落として曲名の語にする
//!
//! 名前の切れは、どれか 1 種類の中で**完全一致**するか、**1 件だけに当たる** (2 文字以上) ときに取る。
//! 「千早」は 如月千早 1 人にしか当たらないので取り、「10th」はライブが多すぎるので取らない。

use crate::domain::name_translations::{display_name, NameKind};
use crate::domain::cd_series_picker::cd_display_name;
use crate::domain::display_language::{self, tr, trf, DisplayLanguage};
use crate::domain::phonetic::{PhoneticName, PhoneticNeedle};
use crate::domain::event_naming::event_short_name;
use crate::domain::name_spellings;
use crate::domain::search_slang;
use crate::domain::snapshot::Snapshot;
use crate::domain::song_facet_search::{
    facet_chip, find_phrases, game_is_facet, range_label, Phrase, PhraseHit, RangeUnit, SongFacetCondition,
};
use crate::domain::song_search::{
    CreatorCondition, CreatorRole, DateRange, PerformedCondition, SearchChip, SingerCondition, SingerRole,
    SongSearchQuery, SongTypeFilter, SortCondition, StreamingService, StreamingState,
};
use crate::domain::text_search_index::{FoldedNeedle, MatchTier, TextSearchIndex};
use std::collections::HashSet;

/// 文の中の範囲 (UTF-16 の位置。Swift の `NSRange`・Kotlin・JS の文字位置にそのまま使える)。
#[derive(uniffi::Record, Clone, Copy, Debug, PartialEq, Eq)]
pub struct TextSpan {
    pub start: u32,
    pub end: u32,
}

/// 文を読んだ結果。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Default)]
pub struct SongSentence {
    /// 文から組んだ条件 (絞り込みシートの条件とは別。合わせるのは `SongSearchQuery::merged`)。
    pub query: SongSearchQuery,
    /// 拾ったものの札。`from_text` が真。
    pub chips: Vec<SearchChip>,
    /// 検索欄の中で色を付ける範囲。
    pub highlights: Vec<TextSpan>,
    /// 曲名の語のうち、どの曲名にも当たらないもの (拾い残し)。
    /// 空でなければ、端末の AI や ChatGPT に回す手がかりになる。
    pub unmatched_words: Vec<String>,
}

// ---------------------------------------------------------------------------
// 決まった言葉
// ---------------------------------------------------------------------------

#[derive(Clone, Debug, PartialEq)]
enum Fixed {
    /// 歌った・披露など (札にしない。披露の条件にする合図)。
    Sung,
    /// 曲・ライブ・された など (札にしない。語として残さない)。
    Filler,
    Year(i32),
    Joint,
    FirstTime,
    Type(SongTypeFilter),
    Streaming(StreamingState),
    Service(StreamingService),
    Collected(bool),
    Favorite,
    Note,
    MyPick,
    Sort(&'static str, bool, &'static str),
    /// 作詞・作曲・編曲 (文にある作家の役割。作家の名前が無ければ曲名の語のまま)。
    Role(CreatorRole),
    /// 「歌詞 にじいろ」「歌詞に〜」: 後ろの文を歌詞で探す。
    Lyrics(String),
    /// 「歌詞のある」「歌詞あり」: 歌詞が公開されている曲。
    HasLyrics,
    /// ゲームの名前 (「ミリシタ」「デレステ」)。中はそのゲームのブランド。
    ///
    /// 名前の引き当てに回すと、英字の名前の略し方に偶然当たる (「デレステ」→ `DRAMATIC STARS`)。
    /// ほかに語があれば (「ミリシタ 周年曲」) その語と一緒に曲の説明文で探す語にする
    /// (補足に「ミリシタ 7 周年記念楽曲」とある曲)。ほかに語が無ければ (「ミリシタのソロ曲」)
    /// そのブランドの曲。曲の項目で当てられるなら (`game_is_facet`)、どちらでもなくその条件。
    Game(&'static str, &'static str),
}

/// ゲームの名前と、そのゲームのブランド。ブランドの愛称 (`brand_nicknames`) に無いものだけ。
const GAME_NAMES: [(&str, &str); 8] = [
    ("ミリシタ", "ml"),
    ("グリマス", "ml"),
    ("デレステ", "cg"),
    ("モバマス", "cg"),
    ("シャニソン", "sc"),
    ("サイスタ", "sidem"),
    ("エムステ", "sidem"),
    ("アケマス", "765as"),
];

/// 決まった言葉の表。畳んだ文の上で探すので、全角・カタカナ・空白の揺れは気にしなくてよい。
/// 長いものを先に当てる (`まだ回収してない` を `回収` より先に)。
fn fixed_phrases(year: i32) -> Vec<(&'static str, Fixed)> {
    use Fixed::*;
    let mut v: Vec<(&'static str, Fixed)> = vec![
        ("去年", Year(year - 1)),
        ("昨年", Year(year - 1)),
        ("今年", Year(year)),
        ("一昨年", Year(year - 2)),
        ("おととし", Year(year - 2)),
        ("合同ライブ", Joint),
        ("合同", Joint),
        ("初披露", FirstTime),
        ("ソロ曲", Type(SongTypeFilter::Solo)),
        ("ソロ", Type(SongTypeFilter::Solo)),
        ("ユニット曲", Type(SongTypeFilter::Unit)),
        ("全体曲", Type(SongTypeFilter::All)),
        ("カバー曲", Type(SongTypeFilter::Cover)),
        ("カバー", Type(SongTypeFilter::Cover)),
        ("タイアップ", Type(SongTypeFilter::TieIn)),
        ("配信中", Streaming(StreamingState::Available)),
        ("配信されている", Streaming(StreamingState::Available)),
        ("サブスク解禁", Streaming(StreamingState::Available)),
        ("解禁済み", Streaming(StreamingState::Available)),
        ("未解禁", Streaming(StreamingState::Unreleased)),
        ("配信されていない", Streaming(StreamingState::Unreleased)),
        ("配信されてない", Streaming(StreamingState::Unreleased)),
        ("配信していない", Streaming(StreamingState::Unreleased)),
        ("配信してない", Streaming(StreamingState::Unreleased)),
        ("サブスク未解禁", Streaming(StreamingState::Unreleased)),
        ("サブスクにない", Streaming(StreamingState::Unreleased)),
        ("サブスクで聴けない", Streaming(StreamingState::Unreleased)),
        ("サブスクにある", Streaming(StreamingState::Available)),
        ("サブスクで聴ける", Streaming(StreamingState::Available)),
        ("Apple Music", Service(StreamingService::AppleMusic)),
        ("アップルミュージック", Service(StreamingService::AppleMusic)),
        ("Spotify", Service(StreamingService::Spotify)),
        ("スポティファイ", Service(StreamingService::Spotify)),
        ("YouTube Music", Service(StreamingService::YoutubeMusic)),
        ("ユーチューブミュージック", Service(StreamingService::YoutubeMusic)),
        ("Amazon Music", Service(StreamingService::AmazonMusic)),
        ("アマゾンミュージック", Service(StreamingService::AmazonMusic)),
        ("LINE MUSIC", Service(StreamingService::LineMusic)),
        ("ラインミュージック", Service(StreamingService::LineMusic)),
        ("まだ回収してない", Collected(false)),
        ("まだ回収していない", Collected(false)),
        ("回収してない", Collected(false)),
        ("回収していない", Collected(false)),
        ("未回収", Collected(false)),
        ("回収した", Collected(true)),
        ("回収済み", Collected(true)),
        ("お気に入り", Favorite),
        ("メモした", Note),
        ("メモあり", Note),
        ("担当の", MyPick),
        ("多い順", Sort("performance", false, "多い順")),
        ("よく歌われる", Sort("performance", false, "よく歌われる順")),
        ("よく歌われてる", Sort("performance", false, "よく歌われる順")),
        ("よく歌われている", Sort("performance", false, "よく歌われる順")),
        ("一番歌われてる", Sort("performance", false, "よく歌われる順")),
        ("一番歌われている", Sort("performance", false, "よく歌われる順")),
        ("人気順", Sort("performance", false, "よく歌われる順")),
        ("人気", Sort("performance", false, "よく歌われる順")),
        ("定番", Sort("performance", false, "よく歌われる順")),
        ("披露回数順", Sort("performance", false, "披露回数順")),
        ("少ない順", Sort("performance", true, "少ない順")),
        ("新しい順", Sort("release", false, "新しい順")),
        ("新曲", Sort("release", false, "新しい順")),
        ("新しい曲", Sort("release", false, "新しい順")),
        ("最新曲", Sort("release", false, "新しい順")),
        ("最新", Sort("release", false, "新しい順")),
        ("最近", Sort("release", false, "新しい順")),
        ("古い順", Sort("release", true, "古い順")),
        ("五十音順", Sort("kana", true, "五十音順")),
        ("作詞した", Role(CreatorRole::Lyricist)),
        ("作詞", Role(CreatorRole::Lyricist)),
        ("作曲した", Role(CreatorRole::Composer)),
        ("作曲", Role(CreatorRole::Composer)),
        ("編曲した", Role(CreatorRole::Arranger)),
        ("編曲", Role(CreatorRole::Arranger)),
        ("歌われた", Sung),
        ("歌った", Sung),
        ("歌ってる", Sung),
        ("歌っている", Sung),
        ("歌って", Sung),
        ("披露された", Sung),
        ("披露した", Sung),
        ("披露", Sung),
        ("セトリ", Sung),
        ("された", Filler),
        ("されてる", Filler),
        ("ライブ", Filler),
        ("公演", Filler),
        ("楽曲", Filler),
        ("曲", Filler),
    ];
    v.extend(GAME_NAMES.iter().map(|(name, brand)| (*name, Game(*name, *brand))));
    // 長いもの (畳んだ長さ) から当てる。
    v.sort_by_key(|(p, _)| std::cmp::Reverse(imas_text_fold::fold(p).len()));
    v
}

/// 名前の種類を言う語 (「ミリオン アニメ**シリーズ**」「〜の**CD**」)。名前の後ろに残っても
/// 曲名の語にしない (曲名に「シリーズ」を含む曲を探しているのではない)。
const KIND_WORDS: [&str; 9] = ["シリーズ", "CD", "アルバム", "シングル", "ユニット", "ブランド", "アイドル", "会場", "作品"];

/// 語の後ろの、名前の種類を言う語を落とした長さ (語そのものが種類の語なら 0)。
fn strip_kind_word(word: &str) -> &str {
    let folded = imas_text_fold::fold(word);
    for k in KIND_WORDS {
        let fk = imas_text_fold::fold(k);
        if folded == fk {
            return "";
        }
        if folded.ends_with(&fk) {
            // 元の語の後ろから、畳んで同じになるだけ落とす。
            let mut cut = word.len();
            while cut > 0 {
                cut = word[..cut].char_indices().next_back().map_or(0, |(i, _)| i);
                if imas_text_fold::fold(&word[..cut]) == folded[..folded.len() - fk.len()] {
                    return word[..cut].trim_end();
                }
            }
        }
    }
    word
}

/// 名前の種類を言う語で始まるか (「アニメ|シリーズ」の切れ目)。
fn starts_with_kind_word(text: &str) -> bool {
    let folded = imas_text_fold::fold(text);
    KIND_WORDS.iter().any(|k| folded.starts_with(&imas_text_fold::fold(k)))
}

/// 切れ端の端から落とす助詞。
const PARTICLES: [&str; 17] =
    ["から", "まで", "より", "って", "という", "が", "の", "で", "を", "に", "と", "は", "も", "へ", "や", "ね", "な"];

// ---------------------------------------------------------------------------
// 名前
// ---------------------------------------------------------------------------

#[derive(Clone, Debug, PartialEq)]
enum Name {
    Idol(u32),
    Unit(u32),
    Venue(u32),
    Event(u32),
    Creator(u32),
    Brand(u32),
    Cd(String),
    Series(String),
}

impl Name {
    /// 同じ強さで迷ったときの優先 (よく訊かれる順)。
    fn rank(&self) -> u8 {
        match self {
            Name::Idol(_) => 0,
            Name::Unit(_) => 1,
            Name::Venue(_) => 2,
            Name::Brand(_) => 3,
            Name::Series(_) => 4,
            Name::Creator(_) => 5,
            Name::Event(_) => 6,
            Name::Cd(_) => 7,
        }
    }
}

/// CD とシリーズの綴り (読み込み時に組む索引が無いので、文を読むたびに 1 回だけ組む)。
struct CdCatalog {
    cds: Vec<String>,
    /// CD の名前として当てる綴り (名前・文字に戻した綴り・シリーズの読み + 残り)。
    cd_spellings: Vec<Vec<String>>,
    /// シリーズの名前として当てる綴り (名前・文字に戻した綴り・読み・略称)。
    series_spellings: Vec<Vec<String>>,
    cd_search: Vec<TextSearchIndex>,
    series: Vec<String>,
    series_search: Vec<TextSearchIndex>,
    /// カナで打った英字の名前を当てる音の骨組み (CD は作品名を落とした名前で)。
    cd_sounds: Vec<PhoneticName>,
    series_sounds: Vec<PhoneticName>,
}

impl CdCatalog {
    fn new(snap: &Snapshot) -> Self {
        let mut seen_cd = HashSet::new();
        let mut seen_series = HashSet::new();
        let mut cds = Vec::new();
        let mut cd_groups: Vec<Option<String>> = Vec::new();
        let mut series = Vec::new();
        for s in &snap.songs {
            if let Some(c) = s.cd_series.as_deref().filter(|c| !c.trim().is_empty()) {
                if seen_cd.insert(c) {
                    cds.push(c.to_string());
                    cd_groups.push(s.series_group.clone().filter(|g| !g.trim().is_empty()));
                }
            }
            if let Some(g) = s.series_group.as_deref().filter(|g| !g.trim().is_empty()) {
                if seen_series.insert(g) {
                    series.push(g.to_string());
                }
            }
        }
        let cd_spellings: Vec<Vec<String>> = cds
            .iter()
            .zip(&cd_groups)
            .map(|(c, g)| {
                let mut v = name_spellings::cd_spellings(c, g.as_deref());
                v.push(cd_display_name(c));
                v
            })
            .collect();
        let series_spellings: Vec<Vec<String>> = series
            .iter()
            .map(|g| name_spellings::series_spellings(g))
            .collect();
        let cd_search = cd_spellings.iter().map(TextSearchIndex::new).collect();
        let series_search = series_spellings.iter().map(TextSearchIndex::new).collect();
        let cd_sounds = cds.iter().map(|c| PhoneticName::new(&cd_display_name(c))).collect();
        let series_sounds = series.iter().map(|g| PhoneticName::new(g)).collect();
        Self { cds, cd_spellings, cd_search, series, series_spellings, series_search, cd_sounds, series_sounds }
    }
}

/// 切れ (span) が名前に当たるか。当たる候補の数で、取るかどうかを決める。
struct Lookup<'a> {
    snap: &'a Snapshot,
    cds: CdCatalog,
    unit_sounds: Vec<PhoneticName>,
    event_sounds: Vec<PhoneticName>,
    brand_sounds: Vec<PhoneticName>,
}

/// 切れ 1 つの照らし方 (文字と、カナだけなら音の骨組み)。
struct Needle {
    text: FoldedNeedle,
    sound: PhoneticNeedle,
}

impl Needle {
    fn new(span: &str) -> Self {
        Self { text: FoldedNeedle::new(span), sound: PhoneticNeedle::new(span) }
    }

    /// 文字だけで照らす (語の途中を切り出した切れ。「ふわふわしたやつ」の「したやつ」を
    /// 音の骨組みで英字の名前に当てない)。
    fn text_only(span: &str) -> Self {
        Self { text: FoldedNeedle::new(span), sound: PhoneticNeedle::new("") }
    }

    /// 音の骨組みで当たるか。
    fn sounds_like(&self, name: &PhoneticName) -> bool {
        self.sound.is_some() && name.tier(&self.sound).is_some()
    }
}

/// 1 種類ぶんの当たり (件数が多すぎれば打ち切る)。
struct KindHits {
    names: Vec<Name>,
    exact: Vec<Name>,
    /// 名前の頭から当たったもの (完全一致を含む)。打ちかけの読み (「りふら」) を取るときに使う。
    prefix: Vec<Name>,
}

const HIT_CAP: usize = 8;

impl<'a> Lookup<'a> {
    fn new(snap: &'a Snapshot) -> Self {
        Self {
            snap,
            cds: CdCatalog::new(snap),
            unit_sounds: snap.units.iter().map(|u| PhoneticName::new(&u.name)).collect(),
            event_sounds: snap.events.iter().map(|e| PhoneticName::new(event_short_name(&e.name))).collect(),
            brand_sounds: snap.brands.iter().map(|b| PhoneticName::new(&b.name)).collect(),
        }
    }

    /// 切れに当たる名前があるか (伸ばしていくときの打ち切り判定。何も当たらなければ、
    /// それより長い切れも当たらない)。
    fn any(&self, n: &Needle) -> bool {
        let needle = &n.text;
        let b = needle.as_bytes();
        let s = self.snap;
        if n.sound.is_some()
            && (self.cds.series_sounds.iter().chain(&self.cds.cd_sounds).chain(&self.unit_sounds).chain(&self.event_sounds).chain(&self.brand_sounds))
                .any(|p| n.sounds_like(p))
        {
            return true;
        }
        s.idol_picker_search.iter().any(|i| i.matches(b))
            || s.unit_search.iter().any(|i| i.matches(b))
            || s.venue_search.iter().any(|i| i.matches(b))
            || s.show_venue_search.iter().any(|i| i.matches(b))
            || s.event_search.iter().any(|i| i.matches(b))
            || s.brand_search.iter().any(|i| i.matches(b))
            || s.creator_spellings.iter().any(|sp| sp.iter().any(|x| needle.matches(x)))
            || self.cds.cd_search.iter().any(|i| i.matches(b))
            || self.cds.series_search.iter().any(|i| i.matches(b))
    }

    /// 種類ごとの当たり。
    fn kinds(&self, n: &Needle) -> Vec<KindHits> {
        let needle = &n.text;
        let s = self.snap;
        // 音の骨組みで当たったら、その強さ (読み切れば完全一致、語の頭からなら前方一致) も見る。
        let sound = |p: &PhoneticName, t: MatchTier| match n.sound.is_some().then(|| p.tier(&n.sound)).flatten() {
            Some(pt) => t.min(pt),
            None => t,
        };
        let b = needle.as_bytes();
        let collect = |n: usize, hit: &dyn Fn(usize) -> bool, tier_of: &dyn Fn(usize) -> MatchTier, make: &dyn Fn(usize) -> Name| {
            let mut out = KindHits { names: Vec::new(), exact: Vec::new(), prefix: Vec::new() };
            for i in (0..n).filter(|&i| hit(i)) {
                let t = tier_of(i);
                if t == MatchTier::Exact {
                    out.exact.push(make(i));
                }
                if t != MatchTier::Substring && out.prefix.len() <= HIT_CAP {
                    out.prefix.push(make(i));
                }
                if out.names.len() <= HIT_CAP {
                    out.names.push(make(i));
                }
            }
            out
        };
        let tier = |sp: &[Option<&str>]| needle.tier(sp);
        // シリーズ・CD・ライブの名前は、中の語の頭から当たっても頭から当たったと見る
        // (「REF」→ `PJ: REFRAC7IONS`)。完全一致にはしない。
        let words_tier = |name: &str, t: MatchTier| {
            if t != MatchTier::Substring {
                return t;
            }
            let starts = name_spellings::word_starts(name);
            needle.tier(&starts.iter().map(|x| Some(x.as_str())).collect::<Vec<_>>()).max(MatchTier::Prefix)
        };
        let mut kinds = vec![
            collect(
                s.idols.len(),
                &|i| s.idol_picker_search[i].matches(b),
                &|i| {
                    let d = &s.idols[i];
                    let mut sp = vec![Some(d.name.as_str()), d.name_kana.as_deref(), d.given_name.as_deref(), d.nickname.as_deref()];
                    sp.extend(search_slang::idol_slang(&d.name).into_iter().map(Some));
                    tier(&sp)
                },
                &|i| Name::Idol(i as u32),
            ),
            collect(
                s.units.len(),
                &|i| s.unit_search[i].matches(b) || n.sounds_like(&self.unit_sounds[i]),
                &|i| {
                    let u = &s.units[i];
                    let letters = name_spellings::letter_spelling(&u.name);
                    let mut sp = vec![Some(u.name.as_str()), u.name_kana.as_deref(), u.name_alt.as_deref(), letters.as_deref()];
                    sp.extend(search_slang::unit_slang(&u.name).into_iter().map(Some));
                    sound(&self.unit_sounds[i], tier(&sp))
                },
                &|i| Name::Unit(i as u32),
            ),
            collect(
                s.venues.len(),
                &|i| s.venue_search[i].matches(b),
                &|i| {
                    let v = &s.venues[i];
                    let mut aliases: Vec<Option<&str>> = v.aliases.as_deref().map(|a| a.lines().map(Some).collect()).unwrap_or_default();
                    aliases.extend(search_slang::venue_slang(&v.name).into_iter().map(Some));
                    tier(&[Some(&v.name), v.name_kana.as_deref()]).min(tier(&aliases))
                },
                &|i| Name::Venue(i as u32),
            ),
            collect(
                s.brands.len(),
                &|i| s.brand_search[i].matches(b) || n.sounds_like(&self.brand_sounds[i]),
                &|i| {
                    let br = &s.brands[i];
                    let mut sp = vec![Some(br.id.as_str()), Some(br.name.as_str()), Some(br.short_name.as_str())];
                    sp.extend(crate::domain::brand_label::brand_nicknames(&br.id).iter().map(|n| Some(*n)));
                    sound(&self.brand_sounds[i], tier(&sp))
                },
                &|i| Name::Brand(i as u32),
            ),
            collect(
                self.cds.series.len(),
                &|i| self.cds.series_search[i].matches(b) || n.sounds_like(&self.cds.series_sounds[i]),
                &|i| {
                    let t = tier(&self.cds.series_spellings[i].iter().map(|s| Some(s.as_str())).collect::<Vec<_>>());
                    sound(&self.cds.series_sounds[i], words_tier(&self.cds.series[i], t))
                },
                &|i| Name::Series(self.cds.series[i].clone()),
            ),
            collect(
                s.creators.len(),
                &|i| s.creator_spellings[i].iter().any(|x| needle.matches(x)),
                &|i| tier(&[Some(&s.creators[i].name), Some(&s.creators[i].name_kana)]),
                &|i| Name::Creator(i as u32),
            ),
            collect(
                s.events.len(),
                &|i| s.event_search[i].matches(b) || n.sounds_like(&self.event_sounds[i]),
                &|i| {
                    let e = &s.events[i];
                    let original = s.original_names.get(NameKind::Event, &e.id);
                    let t = tier(&[Some(&e.name), e.name_kana.as_deref(), Some(event_short_name(&e.name)), original, original.map(event_short_name)]);
                    sound(&self.event_sounds[i], words_tier(event_short_name(&e.name), t))
                },
                &|i| Name::Event(i as u32),
            ),
            collect(
                self.cds.cds.len(),
                &|i| self.cds.cd_search[i].matches(b) || n.sounds_like(&self.cds.cd_sounds[i]),
                &|i| {
                    let t = tier(&self.cds.cd_spellings[i].iter().map(|s| Some(s.as_str())).collect::<Vec<_>>());
                    sound(&self.cds.cd_sounds[i], words_tier(&cd_display_name(&self.cds.cds[i]), t))
                },
                &|i| Name::Cd(self.cds.cds[i].clone()),
            ),
        ];
        // 同じ強さで当たったユニットに、曲のあるものと無いものがあれば、曲のあるほう
        // (「キャンディアイランド」は表記違いが 2 つあり、曲は `CANDY ISLAND` に付いている)。
        let sings = |n: &Name| matches!(n, Name::Unit(u) if !s.songs_by_unit[*u as usize].is_empty());
        for list in kinds.iter_mut().flat_map(|k| [&mut k.names, &mut k.exact, &mut k.prefix]) {
            if list.iter().any(sings) {
                list.retain(sings);
            }
        }
        kinds
    }

    /// 読みの後ろだけをひらがなで打った名前 (「はるか」→ 天海春香、「ぶどうかん」→ 日本武道館)。
    ///
    /// 名の読みだけの列は無いので、読みの終わりと照らす。1 つに決まるときだけ。
    fn reading_tail(&self, span: &str) -> Option<Name> {
        if !span.chars().all(is_hiragana) {
            return None;
        }
        let folded = imas_text_fold::fold(span);
        let chars = folded.chars().count();
        if chars < 3 {
            return None;
        }
        let n = Needle::text_only(span);
        let b = n.text.as_bytes();
        let s = self.snap;
        let ends = |kana: Option<&str>| kana.is_some_and(|k| imas_text_fold::fold(k).ends_with(&folded));
        let mut hits = (0..s.idols.len())
            .filter(|&i| s.idol_picker_search[i].matches(b) && ends(s.idols[i].name_kana.as_deref()))
            .map(|i| Name::Idol(i as u32));
        match (hits.next(), hits.next()) {
            (Some(one), None) => return Some(one),
            (Some(_), Some(_)) => return None,
            _ => {}
        }
        if chars < 4 {
            return None;
        }
        let mut hits = (0..s.venues.len())
            .filter(|&i| s.venue_search[i].matches(b) && ends(s.venues[i].name_kana.as_deref()))
            .map(|i| Name::Venue(i as u32));
        match (hits.next(), hits.next()) {
            (Some(one), None) => Some(one),
            _ => None,
        }
    }

    /// その名前と言える綴り (当たり方の強さを見るため)。
    fn spellings(&self, n: &Name) -> Vec<String> {
        let s = self.snap;
        match n {
            Name::Event(e) => {
                let e = &s.events[*e as usize];
                [Some(e.name.clone()), e.name_kana.clone(), Some(event_short_name(&e.name).to_string())]
                    .into_iter()
                    .flatten()
                    .collect()
            }
            Name::Cd(c) => self.cds.cds.iter().position(|x| x == c).map(|i| self.cds.cd_spellings[i].clone()).unwrap_or_default(),
            Name::Series(g) => self.cds.series.iter().position(|x| x == g).map(|i| self.cds.series_spellings[i].clone()).unwrap_or_default(),
            _ => Vec::new(),
        }
    }

    /// 名前の途中の語の頭から打ったか (`refractions` → `PJ: REFRAC7IONS`)。
    fn starts_at_a_word(&self, n: &Name, needle: &FoldedNeedle) -> bool {
        let name = match n {
            Name::Event(e) => event_short_name(&self.snap.events[*e as usize].name).to_string(),
            Name::Cd(c) => cd_display_name(c),
            Name::Series(g) => g.clone(),
            _ => return false,
        };
        let starts = name_spellings::word_starts(&name);
        needle.tier(&starts.iter().map(|s| Some(s.as_str())).collect::<Vec<_>>()) != MatchTier::Substring
    }

    /// 切れがちょうど名前 (完全一致) なら、その名前。
    fn exact(&self, span: &str) -> Option<Name> {
        self.exact_needle(Needle::new(span))
    }

    /// [`Self::exact`] を文字だけで見る版 (助詞まで含めた切れを、音の骨組みで英字の名前に当てない。
    /// 「ミリオンの」は `MILLION ARMOR` ではない)。
    fn exact_text(&self, span: &str) -> Option<Name> {
        self.exact_needle(Needle::text_only(span))
    }

    fn exact_needle(&self, n: Needle) -> Option<Name> {
        if n.text.is_empty() || !self.any(&n) {
            return None;
        }
        let kinds = self.kinds(&n);
        let mut exact: Vec<&Name> = kinds.iter().filter_map(|k| k.exact.first()).collect();
        exact.sort_by_key(|n| n.rank());
        exact.first().map(|n| (*n).clone())
    }

    /// 切れを名前として取るか。取るなら名前 (複数は同じ強さで同じ種類のもの)。
    ///
    /// - どれか 1 種類で完全一致 → それ (種類は優先順)
    /// - 1 件だけに当たる (2 文字以上。ライブ・CD は 4 文字以上) → それ
    fn accept(&self, span: &str) -> Option<Name> {
        self.accept_needle(span, Needle::new(span))
    }

    /// [`Self::accept`] の照らし方を決めて渡す版。
    fn accept_needle(&self, span: &str, n: Needle) -> Option<Name> {
        let needle = &n.text;
        let folded_chars = imas_text_fold::fold(span).chars().count();
        if folded_chars == 0 || !self.any(&n) {
            return None;
        }
        let kinds = self.kinds(&n);
        let mut exact: Vec<&Name> = kinds.iter().filter_map(|k| k.exact.first()).collect();
        exact.sort_by_key(|n| n.rank());
        if let Some(n) = exact.first() {
            return Some((*n).clone());
        }
        // ひらがなだけの切れは完全一致のときだけ (「やつ」が作家の読みの一部に当たる、のような
        // 偶然の一致を取らない)。
        let folded = imas_text_fold::fold(span);
        // ただし名前 (読み) の頭から 3 文字以上打っていて、優先順で最初に当たった種類で 1 件に
        // 決まるなら取る (打ちかけの「りふら」「リフラクション」→ PJ: REFRAC7IONS)。
        if folded.chars().all(|c| ('\u{3041}'..='\u{30FC}').contains(&c)) {
            // 曲名の一部でもあるなら曲名で探す (「ふわふわ」は曲。同じ名前のシングルの CD に取らない)。
            if folded_chars < 3 || is_title_fragment(self.snap, span) {
                return None;
            }
            let mut ordered: Vec<&KindHits> = kinds.iter().filter(|k| !k.prefix.is_empty()).collect();
            ordered.sort_by_key(|k| k.prefix[0].rank());
            return match ordered.first() {
                Some(k) if k.prefix.len() == 1 => Some(k.prefix[0].clone()),
                _ => None,
            };
        }
        // 英数字だけの短い切れも同じ (「WAY」がローマ字の kuwayama に当たる)。
        if folded.is_ascii() && folded_chars < 5 {
            return None;
        }
        // 優先順に見て、最初に当たった種類で 1 件だけならそれ。2 件以上なら決めない
        // (「武道館」は会場 1 件。ライブ名の「…武道館単独公演」にも当たるが、会場が先)。
        let mut ordered: Vec<&KindHits> = kinds.iter().filter(|k| !k.names.is_empty()).collect();
        ordered.sort_by_key(|k| k.names[0].rank());
        let first = ordered.first()?;
        if first.names.len() != 1 {
            return None;
        }
        let only = first.names[0].clone();
        match &only {
            // ライブ・CD・シリーズの名前は長く、途中の語 (「春香とやよい」) に偶然当たりやすい。
            // 名前の頭から打ったときだけ取る。
            Name::Event(_) | Name::Cd(_) | Name::Series(_) => {
                (folded_chars >= 4 && needle.tier(&self.spellings(&only).iter().map(|s| Some(s.as_str())).collect::<Vec<_>>()) != MatchTier::Substring
                    || folded_chars >= 4 && self.starts_at_a_word(&only, needle))
                    .then_some(only)
            }
            _ => (folded_chars >= 2).then_some(only),
        }
    }
}

// ---------------------------------------------------------------------------
// 文を読む
// ---------------------------------------------------------------------------

/// 切り出した 1 つ。
#[derive(Clone, Debug)]
enum Piece {
    Fixed(Fixed),
    /// 何本かのライブをまとめて言う言い方 (「MOIW」「ミリ10th」)。どれかで披露された曲。
    Lives(Vec<u32>),
    Name(Name),
    Phrase(Phrase),
}

#[derive(Clone, Debug)]
struct Found {
    /// 元の文のバイト位置。
    start: usize,
    end: usize,
    piece: Piece,
}

/// 文を読む。`dismissed` は札を外した鍵 (その語は拾わない)。`today` は `YYYY-MM-DD`。
pub fn parse_song_sentence(snap: &Snapshot, text: &str, dismissed: &[String], today: &str) -> SongSentence {
    if imas_text_fold::fold(text).is_empty() {
        return SongSentence::default();
    }
    let lookup = Lookup::new(snap);
    // 1. 文全体が曲名の一部なら、そのまま曲名で探す。ただし文全体がちょうど名前
    //    (「如月千早」) なら名前を取る (その名前の入った曲名より、その人の曲を探している)。
    //    曲名そのもの (「蒼い鳥」) と同じなら曲名。
    let whole_name = lookup.exact(text.trim()).filter(|_| !is_exact_title(snap, text));
    // 条件の言葉だけの文 (「OP」「コラボ」) は、略し方や音で当たった名前より先に取る。
    let mut phrases = song_phrases(snap, &lookup, text);
    let whole_name = whole_name.filter(|_| !is_phrase_not_title(snap, text, &phrases));
    if whole_name.is_some() {
        phrases.clear();
    }
    let lives = if whole_name.is_some() || is_exact_title(snap, text) { Vec::new() } else { live_phrases(snap, text) };
    phrases.retain(|p| !lives.iter().any(|l| l.start < p.end && p.start < l.end));
    if whole_name.is_none() && lives.is_empty() && is_title_fragment(snap, text) && !is_phrase_not_title(snap, text, &phrases) {
        return SongSentence {
            query: SongSearchQuery { words: vec![text.trim().to_string()], ..SongSearchQuery::default() },
            ..SongSentence::default()
        };
    }
    let year: i32 = today.get(..4).and_then(|y| y.parse().ok()).unwrap_or(2026);
    let phrases = phrases.into_iter().map(|h| Found { start: h.start, end: h.end, piece: Piece::Phrase(h.phrase) });
    let mut found = find_fixed(text, year, phrases.chain(lives).collect());
    let mut words: Vec<String> = Vec::new();
    for (start, end) in uncovered_runs(text, &found) {
        read_run(snap, &lookup, text, start, end, &mut found, &mut words);
    }
    found.sort_by_key(|f| f.start);
    build(snap, text, &found, words, dismissed)
}

/// 何本かのライブをまとめて言う言い方を拾う: 何回も開かれるライブの呼び方 (「MOIW」「MOIW2023」) と、
/// ブランドと何回目か (「ミリ10th」「シャニの7thライブ」)。ブランドが無い「10th」は、
/// 「10thで歌った曲」のように披露を訊いている文だけ (曲名やシリーズの「10th」と分ける)。
fn live_phrases(snap: &Snapshot, text: &str) -> Vec<Found> {
    let (folded, starts, ends) = imas_text_fold::fold_with_offsets(text);
    let limit = imas_text_fold::find(&folded, "歌詞".as_bytes()).unwrap_or(folded.len());
    let sung = ["歌った", "歌って", "歌われた", "披露"].iter().any(|w| text.contains(w));
    let fold_all = |words: Vec<&str>| {
        let mut v: Vec<String> = words.into_iter().map(imas_text_fold::fold).filter(|w| !w.is_empty()).collect();
        v.sort_by_key(|w| std::cmp::Reverse(w.len()));
        v
    };
    let series = fold_all(search_slang::event_series_words().collect());
    let brands = fold_all(
        snap.brands
            .iter()
            .flat_map(|b| {
                [b.name.as_str(), b.short_name.as_str()]
                    .into_iter()
                    .chain(crate::domain::brand_label::brand_nicknames(&b.id).iter().copied())
            })
            .collect(),
    );
    let live_words = fold_all(vec!["ライブ", "LIVE", "公演", "ツアー", "TOUR", "STAGE"]);
    let digit = |i: usize| folded.get(i).is_some_and(u8::is_ascii_digit);
    let letter = |i: usize| folded.get(i).is_some_and(u8::is_ascii_alphabetic);
    // 空白などを挟まずに英字が続くか (「3rdLIFE」)。
    let glued = |i: usize| letter(i) && starts[i] == ends[i - 1];
    // `i` から始まる何回目か (「10th」) の終わり。
    let ordinal = |i: usize| {
        let n = (i..).take_while(|&j| digit(j)).count();
        let suffix = [&b"st"[..], b"nd", b"rd", b"th"].iter().any(|o| folded[i + n..].starts_with(o));
        ((1..=2).contains(&n) && suffix).then_some(i + n + 2)
    };
    let katakana = |c: char| ('\u{30A1}'..='\u{30FC}').contains(&c);
    let mut out: Vec<Found> = Vec::new();
    let mut at = 0;
    while at < limit {
        // (始まり, 終わり, ライブの検索に渡す語)。
        let hit = series
            .iter()
            .find(|w| folded[at..].starts_with(w.as_bytes()))
            .filter(|w| {
                // カタカナ・英字のもっと長い語の途中ではない (後ろの数字は年か何回目か)。
                let (from, to) = (starts[at], ends[at + w.len() - 1]);
                let said_in_katakana = text[from..to].chars().all(katakana);
                !inside_ascii_word(text, from)
                    && !glued(at + w.len())
                    && !(said_in_katakana
                        && (text[..from].chars().next_back().is_some_and(katakana)
                            || text[to..].chars().next().is_some_and(katakana)))
            })
            .map(|w| {
                // 後ろに続く年 (「MOIW2023」) か何回目か (「バンナムフェス2nd」)。
                let end = at + w.len();
                let year = (end..end + 4).all(digit) && !digit(end + 4) && folded[end..].starts_with(b"20");
                match year.then_some(end + 4).or_else(|| ordinal(end)) {
                    Some(tail) => (at, tail, format!("{w} {}", &text[starts[end]..ends[tail - 1]])),
                    None => (at, end, w.clone()),
                }
            })
            .or_else(|| {
                if !digit(at) || at > 0 && (digit(at - 1) || letter(at - 1)) && !brands.iter().any(|b| folded[..at].ends_with(b.as_bytes())) {
                    return None;
                }
                let mut end = ordinal(at)?;
                let mut number = text[starts[at]..ends[end - 1]].to_string();
                // 「3rd ANNIVERSARY」「2nd Single」はシリーズ・CD の名前。
                if [&b"anniv"[..], b"single", b"album"].iter().any(|w| folded[end..].starts_with(w)) {
                    return None;
                }
                while let Some(w) = live_words.iter().find(|w| folded[end..].starts_with(w.as_bytes())) {
                    end += w.len();
                }
                // 「Act-4」まで言っていれば、そのライブだけ。
                if folded[end..].starts_with(b"act") && digit(end + 3) {
                    number = format!("{number} {}", &text[starts[end]..ends[end + 3]]);
                    end += 4;
                }
                if glued(end) {
                    return None;
                }
                let lead = folded[..at].strip_suffix("の".as_bytes()).map_or(at, <[u8]>::len);
                let brand = brands.iter().find(|b| {
                    folded[..lead].ends_with(b.as_bytes()) && !inside_ascii_word(text, starts[lead - b.len()])
                });
                match brand {
                    Some(b) => Some((lead - b.len(), end, format!("{b} {number}"))),
                    None if sung => Some((at, end, number)),
                    None => None,
                }
            });
        if let Some((a, b, query)) = hit {
            let lives = crate::domain::event_list_queries::event_indexes_matching_search(snap, &query);
            if !lives.is_empty() {
                out.push(Found { start: starts[a], end: ends[b - 1], piece: Piece::Lives(lives) });
                at = b;
                continue;
            }
        }
        at += 1;
    }
    out
}

/// 曲の項目・テンポ・人数などの言葉を拾う (`song_facet_search`)。
fn song_phrases(snap: &Snapshot, lookup: &Lookup, text: &str) -> Vec<PhraseHit> {
    // 「歌詞 〜」の後ろは歌詞の検索語なので見ない。
    let limit = text.find("歌詞").unwrap_or(text.len());
    let game_at: Vec<(usize, usize)> = find_fixed(text, 2026, Vec::new())
        .iter()
        .filter(|f| matches!(f.piece, Piece::Fixed(Fixed::Game(..))))
        .map(|f| (f.start, f.end))
        .collect();
    find_phrases(snap, text, limit, !game_at.is_empty(), &game_at, &|a, b| in_longer_name(snap, lookup, text, a, b, &game_at))
}

/// [a, b) の言葉が、もっと長い名前か曲名の一部として書かれているか (「ミリオン アニメ|シリーズ」)。
/// 前後の空白で区切った語を 1 つ前・1 つ後ろまで広げて、名前になるかを見る。言葉そのものと同じ
/// 名前 (「OP」と略す CD のシリーズなど) は見ない: 条件の言葉のほうを先に取る。
fn in_longer_name(snap: &Snapshot, lookup: &Lookup, text: &str, a: usize, b: usize, game_at: &[(usize, usize)]) -> bool {
    // ゲームの名前をまたいだ所は名前にしない (カナの名前は、英字の名前の略し方に偶然当たる)。
    let has_game = |s: usize, e: usize| game_at.iter().any(|(x, y)| s < *y && *x < e);
    let word_start = |at: usize| text[..at].char_indices().rev().find(|(_, c)| c.is_whitespace()).map_or(0, |(i, c)| i + c.len_utf8());
    let word_end = |at: usize| text[at..].char_indices().find(|(_, c)| c.is_whitespace()).map_or(text.len(), |(i, _)| at + i);
    let s1 = word_start(a);
    let s2 = word_start(text[..s1].trim_end().len());
    let e1 = word_end(b);
    let e2 = word_end(e1 + (text[e1..].len() - text[e1..].trim_start().len()));
    for start in [a, s1, s2] {
        for end in [b, e1, e2] {
            if (start, end) != (a, b) && !has_game(start, end) && lookup.accept(text[start..end].trim()).is_some() {
                return true;
            }
        }
    }
    // 語の一部が曲名の一部 (「映画館で」)。「曲」を付けただけの語は見ない。
    let word = &text[s1..e1];
    let (lead, tail) = (&text[s1..a], &text[b..e1]);
    !(is_only_particles(lead) && is_only_particles(tail.trim_start_matches("曲"))) && is_title_fragment(snap, word)
}

/// 文が条件の言葉だけでできていて、曲名としては探していないか。
///
/// 「アニメ OP」「周年」は条件。ただし曲名に語としてその言葉があれば曲名を優先する
/// (英字は語の切れ目で見る。「OP」は `STOP!` を探しているのではない)。
fn is_phrase_not_title(snap: &Snapshot, text: &str, phrases: &[PhraseHit]) -> bool {
    let covered: usize = phrases.iter().map(|p| p.end - p.start).sum();
    if phrases.is_empty() || covered < text.trim().len() {
        return false;
    }
    let needle = text.trim().to_lowercase();
    let ascii = needle.is_ascii();
    !snap.songs.iter().any(|s| {
        let title = s.title.to_lowercase();
        if !ascii {
            return FoldedNeedle::new(text).matches(&s.title);
        }
        let hit = title.match_indices(&needle).any(|(at, _)| {
            !title[..at].chars().next_back().is_some_and(|c| c.is_ascii_alphanumeric())
                && !title[at + needle.len()..].chars().next().is_some_and(|c| c.is_ascii_alphanumeric())
        });
        hit
    })
}

/// 曲名・読みそのものか (畳んだうえで)。
fn is_exact_title(snap: &Snapshot, text: &str) -> bool {
    let needle = FoldedNeedle::new(text);
    snap.songs.iter().any(|s| {
        let original = snap.original_names.get(NameKind::Song, &s.id);
        needle.tier(&[Some(&s.title), s.title_kana.as_deref(), original]) == MatchTier::Exact
    })
}

/// 曲名・読みの一部か (畳んだうえで)。
fn is_title_fragment(snap: &Snapshot, text: &str) -> bool {
    let needle = FoldedNeedle::new(text);
    if needle.is_empty() {
        return false;
    }
    snap.song_search.iter().any(|i| i.matches(needle.as_bytes()))
}

/// どれかの曲の説明文 (`song_profile`) に当たる語か。
fn is_profile_word(snap: &Snapshot, text: &str) -> bool {
    let needle = FoldedNeedle::new(text);
    !needle.is_empty() && crate::domain::song_profile::profile_search(snap).iter().any(|i| i.matches(needle.as_bytes()))
}

/// 決まった言葉を探す (畳んだ文の上で。年の数字もここで拾う)。`before` はもう拾った所 (重ねて拾わない)。
fn find_fixed(text: &str, year: i32, before: Vec<Found>) -> Vec<Found> {
    let (folded, starts, ends) = imas_text_fold::fold_with_offsets(text);
    let mut taken: Vec<bool> = starts.iter().map(|&s| before.iter().any(|f| f.start <= s && s < f.end)).collect();
    let mut out = before;
    let take = |a: usize, b: usize, piece: Piece, taken: &mut Vec<bool>, out: &mut Vec<Found>| {
        if taken[a..b].iter().any(|t| *t) {
            return;
        }
        taken[a..b].iter_mut().for_each(|t| *t = true);
        out.push(Found { start: starts[a], end: ends[b - 1], piece });
    };
    // 年の数字 (19xx / 20xx。後ろの「年」も含める)。
    let mut i = 0;
    while i + 4 <= folded.len() {
        let w = &folded[i..i + 4];
        let digits = w.iter().all(u8::is_ascii_digit);
        let before = i > 0 && folded[i - 1].is_ascii_digit();
        let after = folded.get(i + 4).is_some_and(u8::is_ascii_digit);
        if digits && !before && !after && (w.starts_with(b"19") || w.starts_with(b"20")) {
            let n: i32 = std::str::from_utf8(w).unwrap_or("0").parse().unwrap_or(0);
            let tail = "年".as_bytes();
            let end = if folded[i + 4..].starts_with(tail) { i + 4 + tail.len() } else { i + 4 };
            take(i, end, Piece::Fixed(Fixed::Year(n)), &mut taken, &mut out);
            i = end;
        } else {
            i += 1;
        }
    }
    // 「歌詞」の後ろは全部、歌詞の検索語 (「歌詞 にじいろの空」「歌詞に"また明日"」)。
    if let Some(at) = imas_text_fold::find(&folded, "歌詞".as_bytes()) {
        let tail_start = ends[at + "歌詞".len() - 1];
        let rest = text[tail_start..]
            .trim_start_matches(|c: char| c.is_whitespace() || "にがで:：「『\"“".contains(c))
            .trim_end_matches(|c: char| c.is_whitespace() || "」』\"”".contains(c));
        let has = ["のある", "がある", "あり", "付き"].iter().find(|p| text[tail_start..].trim_start().starts_with(*p));
        if let Some(p) = has {
            let lead = text[tail_start..].len() - text[tail_start..].trim_start().len();
            let end = tail_start + lead + p.len();
            let fa = folded_index_of(&starts, starts[at]);
            let fb = ends.iter().rposition(|&e| e <= end).map_or(folded.len(), |i| i + 1);
            taken[fa..fb].iter_mut().for_each(|t| *t = true);
            out.push(Found { start: starts[at], end, piece: Piece::Fixed(Fixed::HasLyrics) });
        } else if !imas_text_fold::fold(rest).is_empty() {
            taken[at..].iter_mut().for_each(|t| *t = true);
            out.push(Found { start: starts[at], end: text.len(), piece: Piece::Fixed(Fixed::Lyrics(rest.to_string())) });
        }
    }
    // 左から、その位置で当たる最も長い言葉を取る (「初披露された」は「初披露」+「された」。
    // 長い順に全体から当てると「披露された」が先に取られて「初」が残る)。
    let phrases: Vec<(String, Fixed)> =
        fixed_phrases(year).into_iter().map(|(p, f)| (imas_text_fold::fold(p), f)).collect();
    let mut at = 0;
    while at < folded.len() {
        let hit = phrases.iter().find(|(p, _)| !p.is_empty() && folded[at..].starts_with(p.as_bytes()));
        match hit {
            // カタカナ・英字の語の一部になっている「ライブ」「セトリ」は取らない
            // (「ライブシアターハーモニー」「ミリオンライブ」は名前の一部)。
            Some((p, fixed))
                if matches!(fixed, Fixed::Filler | Fixed::Sung)
                    && p.chars().all(|c| ('\u{3041}'..='\u{309F}').contains(&c) || c == 'ー')
                    && inside_katakana_word(text, starts[at], ends[at + p.len() - 1]) =>
            {
                at += 1;
            }
            Some((p, fixed)) if !taken[at..at + p.len()].iter().any(|t| *t) => {
                let end = at + p.len();
                take(at, end, Piece::Fixed(fixed.clone()), &mut taken, &mut out);
                at = end;
            }
            _ => at += 1,
        }
    }
    out
}

/// 元の文のバイト位置から、畳んだ文のその位置 (最初のバイト)。
fn folded_index_of(starts: &[usize], original: usize) -> usize {
    starts.iter().position(|&s| s >= original).unwrap_or(starts.len())
}

/// 元の文の [start, end) の前後が、カタカナ (長音を含む) か英数字に続いているか。
fn inside_katakana_word(text: &str, start: usize, end: usize) -> bool {
    let word = |c: char| ('\u{30A1}'..='\u{30FC}').contains(&c) || c.is_ascii_alphanumeric();
    let original = &text[start..end];
    // 元がひらがなで書かれていれば (「らいぶ」)、語の一部とは見ない。
    if !original.chars().any(|c| ('\u{30A1}'..='\u{30FC}').contains(&c)) {
        return false;
    }
    text[..start].chars().next_back().is_some_and(word) || text[end..].chars().next().is_some_and(word)
}

/// まだ何も切り出していない所 (空白でも区切る)。元の文のバイト位置。
fn uncovered_runs(text: &str, found: &[Found]) -> Vec<(usize, usize)> {
    let covered = |b: usize| found.iter().any(|f| f.start <= b && b < f.end);
    let mut runs = Vec::new();
    let mut start: Option<usize> = None;
    for (b, ch) in text.char_indices() {
        // 空白では割らない (「765PRO ALLSTARS」は 1 つの名前)。語に分けるのは残りを曲名の語にするとき。
        let _ = ch;
        let free = !covered(b);
        match (free, start) {
            (true, None) => start = Some(b),
            (false, Some(s)) => {
                runs.push((s, b));
                start = None;
            }
            _ => {}
        }
    }
    if let Some(s) = start {
        runs.push((s, text.len()));
    }
    runs
}

/// 端の助詞を落とした範囲。頭の助詞は、前に何か続いているときだけ落とす
/// (文の頭や空白の後ろの「はるか」の「は」は助詞ではない)。
fn trim_particles(text: &str, mut start: usize, mut end: usize) -> (usize, usize) {
    let follows = text[..start].chars().next_back().is_some_and(|c| !c.is_whitespace())
        && !text[start..].starts_with(char::is_whitespace);
    loop {
        let s = &text[start..end];
        let t = s.trim_start();
        if t.len() != s.len() {
            start += s.len() - t.len();
            continue;
        }
        let t = s.trim_end();
        if t.len() != s.len() {
            end -= s.len() - t.len();
            continue;
        }
        if let Some(p) = PARTICLES.iter().find(|p| follows && s.starts_with(*p) && s.len() > p.len()) {
            start += p.len();
            continue;
        }
        if let Some(p) = PARTICLES.iter().find(|p| s.ends_with(*p) && s.len() > p.len()) {
            end -= p.len();
            continue;
        }
        return (start, end);
    }
}

/// 端の空白だけを落とした範囲。
fn trim_spaces(text: &str, start: usize, end: usize) -> (usize, usize) {
    let s = &text[start..end];
    let a = start + (s.len() - s.trim_start().len());
    (a, a + s.trim().len())
}

fn is_hiragana(c: char) -> bool {
    ('\u{3041}'..='\u{309F}').contains(&c) || c == 'ー'
}

/// ひらがなで打った切れが、前後のひらがなと続いた 1 つの語の途中ではないか (「はるかぜ」の「はるか」)。
fn stands_alone(text: &str, from: usize, to: usize) -> bool {
    let (before, after) = (&text[..from], &text[to..]);
    let starts = !before.chars().next_back().is_some_and(is_hiragana) || PARTICLES.iter().any(|p| before.ends_with(p));
    let ends = !after.chars().next().is_some_and(is_hiragana)
        || PARTICLES.iter().chain(&search_slang::HONORIFICS).any(|p| after.starts_with(p));
    starts && ends
}

fn is_only_particles(s: &str) -> bool {
    let mut rest = s;
    while !rest.is_empty() {
        match PARTICLES.iter().find(|p| rest.starts_with(*p)) {
            Some(p) => rest = &rest[p.len()..],
            None => return imas_text_fold::fold(rest).is_empty(),
        }
    }
    true
}

/// 切れ端 1 つを読む (名前か、曲名の語か、左から名前を取っていくか)。
fn read_run(
    snap: &Snapshot,
    lookup: &Lookup,
    text: &str,
    start: usize,
    end: usize,
    found: &mut Vec<Found>,
    words: &mut Vec<String>,
) {
    // 助詞に見える字で終わる名前 (「ことね」「ちはや」) を先に見る。
    let (ws, we) = trim_spaces(text, start, end);
    let mut upto = we;
    loop {
        let span = &text[ws..upto];
        if let Some(name) = lookup.exact_text(span).filter(|_| span.chars().count() > 1).or_else(|| lookup.reading_tail(span)) {
            found.push(Found { start: ws, end: upto, piece: Piece::Name(name) });
            return;
        }
        match PARTICLES.iter().find(|p| span.ends_with(*p) && span.len() > p.len()) {
            Some(p) => upto -= p.len(),
            None => break,
        }
    }
    let (s, e) = trim_particles(text, start, end);
    let run = &text[s..e];
    if run.is_empty() || is_only_particles(run) {
        return;
    }
    // 切れ端そのものが名前。
    if let Some(name) = lookup.accept(run) {
        found.push(Found { start: s, end: e, piece: Piece::Name(name) });
        return;
    }
    // 曲名の一部。
    if is_title_fragment(snap, run) {
        push_words(snap, text, s, e, words);
        return;
    }
    // 左から、名前に当たる最も長い切れを取っていく (端の助詞は名前の一部かもしれないので、落とす前から)。
    let (s, e) = (ws, we);
    let chars: Vec<(usize, char)> = text[s..e].char_indices().map(|(b, c)| (b + s, c)).collect();
    let mut i = 0;
    let mut rest_start: Option<usize> = None;
    let flush = |rest_start: &mut Option<usize>, upto: usize, words: &mut Vec<String>| {
        if let Some(rs) = rest_start.take() {
            push_words(snap, text, rs, upto, words);
        }
    };
    while i < chars.len() {
        let from = chars[i].0;
        // 前の名前や言葉にすぐ続く助詞 (「シャニマス|の新」) からは、ちょうどの名前だけを取る。
        let after = text[..from].chars().next_back().is_some_and(|c| !c.is_whitespace())
            && (i == 0 || found.last().is_some_and(|f| f.end == from))
            && PARTICLES.iter().any(|p| text[from..e].starts_with(p));
        let mut best: Option<(usize, Name)> = None;
        for j in i + 1..=chars.len() {
            let to = if j == chars.len() { e } else { chars[j].0 };
            if inside_ascii_word(text, from) {
                break;
            }
            if inside_ascii_word(text, to) {
                continue;
            }
            let span = &text[from..to];
            // 音の骨組みで照らすのは、前後がカナでない (語として切れている) カタカナの語だけ。
            let make = || if is_katakana_word(text, from, to) { Needle::new(span) } else { Needle::text_only(span) };
            // 伸ばし続けるかは、語の途中でも骨組みで見る (「ミリオン ア」の先に「ミリオン アニメ」がある)。
            let needle = Needle::new(span);
            if needle.text.is_empty() {
                continue;
            }
            if !lookup.any(&needle) {
                break;
            }
            let name = if after { lookup.exact_text(span) } else { lookup.accept_needle(span, make()) };
            if let Some(name) = name.or_else(|| lookup.reading_tail(span).filter(|_| stands_alone(text, from, to))) {
                best = Some((j, name));
            }
        }
        match best {
            Some((j, name)) => {
                flush(&mut rest_start, from, words);
                let mut to = if j == chars.len() { e } else { chars[j].0 };
                // 「楓さん」の敬称は名前の一部として読む。
                if matches!(name, Name::Idol(_)) {
                    let rest = &text[to..e];
                    to += search_slang::HONORIFICS.iter().find(|h| rest.starts_with(*h)).map_or(0, |h| h.len());
                }
                found.push(Found { start: from, end: to, piece: Piece::Name(name) });
                i = chars.iter().position(|c| c.0 >= to).unwrap_or(chars.len());
            }
            None => {
                rest_start.get_or_insert(from);
                i += 1;
            }
        }
    }
    flush(&mut rest_start, e, words);
}

/// 名前にならなかった所を曲名の語にする。まとめて曲名の一部ならまとめて 1 語、
/// そうでなければ空白で分けた語 (全部当たる曲)。
fn push_words(snap: &Snapshot, text: &str, start: usize, end: usize, words: &mut Vec<String>) {
    let (a, b) = trim_particles(text, start, end);
    let w = &text[a..b];
    if w.is_empty() || is_only_particles(w) {
        return;
    }
    if is_title_fragment(snap, w) {
        words.push(w.to_string());
        return;
    }
    for part in w.split_whitespace() {
        let len = part.len();
        let at = part.as_ptr() as usize - text.as_ptr() as usize;
        let (a, b) = trim_particles(text, at, at + len);
        if a < b && !is_only_particles(&text[a..b]) {
            let word = &text[a..b];
            let kept = if is_title_fragment(snap, word) { word } else { strip_kind_word(word) };
            if !kept.is_empty() {
                words.push(kept.to_string());
            }
        }
    }
}

/// 元の文の [from, to) が、前後をカタカナ以外で区切られたカタカナ (と長音) の語か
/// (間の空白はよい。「ミリオン アニメ」)。
fn is_katakana_word(text: &str, from: usize, to: usize) -> bool {
    let katakana = |c: char| ('\u{30A1}'..='\u{30FF}').contains(&c);
    let span = &text[from..to];
    !span.is_empty()
        && span.chars().all(|c| katakana(c) || c.is_whitespace())
        && !span.starts_with(char::is_whitespace)
        && !span.ends_with(char::is_whitespace)
        && !text[..from].chars().next_back().is_some_and(katakana)
        && (!text[to..].chars().next().is_some_and(katakana) || starts_with_kind_word(&text[to..]))
}

/// 英数字の語の途中か (`MOIW` を `MOI` + `W` に割らない)。
fn inside_ascii_word(text: &str, at: usize) -> bool {
    let before = text[..at].chars().next_back();
    let after = text[at..].chars().next();
    matches!((before, after), (Some(a), Some(b)) if a.is_ascii_alphanumeric() && b.is_ascii_alphanumeric())
}

/// 元の文のバイト位置 → UTF-16 の位置。
fn utf16_at(text: &str, byte: usize) -> u32 {
    text[..byte].encode_utf16().count() as u32
}

/// 切り出したものから条件・札・色の範囲を組む。
fn build(snap: &Snapshot, text: &str, found: &[Found], mut words: Vec<String>, dismissed: &[String]) -> SongSentence {
    // 作家の名前が無い「作曲」は、今までどおり曲名の語。
    if !found.iter().any(|f| matches!(f.piece, Piece::Name(Name::Creator(_)))) {
        words.extend(
            found
                .iter()
                .filter(|f| matches!(f.piece, Piece::Fixed(Fixed::Role(_))))
                .map(|f| text[f.start..f.end].to_string()),
        );
    }
    let dismissed: HashSet<&str> = dismissed.iter().map(String::as_str).collect();
    let mut out = SongSentence::default();
    // ゲームの名前は、ほかに語があればその語と一緒に探す語、無ければそのブランド。
    let games_as_words = !words.is_empty();
    let mut game_words: Vec<String> = Vec::new();
    // 札を外していない項目の条件 (ゲームの名前をどう読むかが、これで決まる)。
    let conditions: Vec<SongFacetCondition> = found
        .iter()
        .filter_map(|f| match &f.piece {
            Piece::Phrase(Phrase::Facet(c)) if !dismissed.contains(facet_key(c).as_str()) => Some(c.clone()),
            _ => None,
        })
        .collect();
    let mut year_range: (Option<i32>, Option<i32>) = (None, None);
    let sung = found.iter().any(|f| matches!(f.piece, Piece::Fixed(Fixed::Sung)));
    let mut idols: Vec<(String, String)> = Vec::new();
    let mut perf = PerformedCondition::default();
    let mut years: Vec<i32> = Vec::new();
    // 札は文の順に並べる。
    for (at, f) in found.iter().enumerate() {
        let span = TextSpan { start: utf16_at(text, f.start), end: utf16_at(text, f.end) };
        // ゲームの名前は、項目で当てられるならその条件に読み替える。
        let as_facet;
        let piece = match &f.piece {
            Piece::Fixed(Fixed::Game(name, _)) if game_is_facet(snap, name, &conditions) => {
                as_facet = Piece::Phrase(Phrase::Facet(SongFacetCondition::new("game", name)));
                &as_facet
            }
            Piece::Fixed(Fixed::Game(..)) if games_as_words => {
                game_words.push(text[f.start..f.end].to_string());
                continue;
            }
            p => p,
        };
        // 「アニメの挿入歌」の「アニメ」は「挿入歌」の条件に含まれる (色だけ付ける)。
        if let Piece::Phrase(Phrase::Facet(c)) = piece {
            if c.value.is_empty() && conditions.iter().any(|o| o.facet == c.facet && !o.value.is_empty()) {
                out.highlights.push(span);
                continue;
            }
        }
        let (key, kind, name): (String, &'static str, String) = match piece {
            Piece::Phrase(Phrase::Facet(c)) => {
                let (kind, name) = facet_chip(c);
                (facet_key(c), kind, name)
            }
            Piece::Phrase(Phrase::Bpm(r)) => ("text:bpm".into(), "BPM", range_label(r, RangeUnit::Plain)),
            Piece::Phrase(Phrase::Singers(r)) => ("text:singer_count".into(), "歌唱人数", range_label(r, RangeUnit::People)),
            Piece::Phrase(Phrase::Performed(r)) => {
                let label = if r.max == Some(0) { tr("なし").to_string() } else { range_label(r, RangeUnit::Times) };
                ("text:performed_count".into(), "披露", label)
            }
            Piece::Phrase(Phrase::Years(from, to)) => {
                let year = |y: &Option<i32>| y.map(|y| y.to_string());
                let range = DateRange { from: year(from), to: year(to) };
                (format!("text:year:{}", range.label()), "年", range.label())
            }
            Piece::Fixed(Fixed::Sung | Fixed::Filler | Fixed::Role(_)) => continue,
            Piece::Lives(_) => {
                let said = text[f.start..f.end].trim();
                (format!("text:lives:{}", imas_text_fold::fold(said)), "ライブ", said.to_string())
            }
            Piece::Name(n @ Name::Creator(_)) => {
                let (key, _, name) = name_chip(snap, n);
                (key, creator_role(found, at).label(), name)
            }
            Piece::Fixed(Fixed::Game(_, b)) => match snap.brands.iter().position(|x| x.id == *b) {
                Some(i) => name_chip(snap, &Name::Brand(i as u32)),
                None => continue,
            },
            Piece::Fixed(Fixed::Year(y)) => (format!("text:year:{y}"), "年", y.to_string()),
            Piece::Fixed(Fixed::Joint) => ("text:joint".into(), "ライブ", tr("合同").into()),
            Piece::Fixed(Fixed::FirstTime) => ("text:first_time".into(), "", tr("初披露").into()),
            Piece::Fixed(Fixed::Type(t)) => (format!("text:type:{}", t.key()), "曲タイプ", t.label().into()),
            Piece::Fixed(Fixed::Streaming(st)) => ("text:streaming".into(), "サブスク", st.label().into()),
            Piece::Fixed(Fixed::Service(sv)) => (format!("text:service:{}", sv.key()), "サービス", sv.label().into()),
            Piece::Fixed(Fixed::Collected(c)) => {
                ("text:collected".into(), "マイマーク", tr(if *c { "回収済み" } else { "未回収" }).into())
            }
            Piece::Fixed(Fixed::Favorite) => ("text:favorite".into(), "マイマーク", tr("お気に入り").into()),
            Piece::Fixed(Fixed::Note) => ("text:note".into(), "マイマーク", tr("メモあり").into()),
            Piece::Fixed(Fixed::MyPick) => ("text:my_pick".into(), "マイマーク", tr("担当").into()),
            Piece::Fixed(Fixed::Sort(_, _, label)) => ("text:sort".into(), "並び順", tr(label).into()),
            Piece::Fixed(Fixed::Lyrics(l)) => ("text:lyrics".into(), "歌詞", l.clone()),
            Piece::Fixed(Fixed::HasLyrics) => ("text:has_lyrics".into(), "あり", tr("歌詞").into()),
            Piece::Name(n) => name_chip(snap, n),
        };
        if dismissed.contains(key.as_str()) || out.chips.iter().any(|c| c.key == key) {
            continue;
        }
        let q = &mut out.query;
        match piece {
            Piece::Phrase(Phrase::Facet(c)) => q.facets.push(c.clone()),
            Piece::Phrase(Phrase::Bpm(r)) => q.bpm = Some(r.clone()),
            Piece::Phrase(Phrase::Singers(r)) => q.singer_count = Some(r.clone()),
            Piece::Phrase(Phrase::Performed(r)) => q.performed_count = Some(r.clone()),
            Piece::Phrase(Phrase::Years(from, to)) => year_range = (from.or(year_range.0), to.or(year_range.1)),
            Piece::Fixed(Fixed::Year(y)) => years.push(*y),
            Piece::Fixed(Fixed::Joint) => perf.joint = true,
            Piece::Fixed(Fixed::FirstTime) => perf.first_time = true,
            Piece::Fixed(Fixed::Type(t)) => q.song_types.push(*t),
            Piece::Fixed(Fixed::Streaming(st)) => q.streaming.state = *st,
            Piece::Fixed(Fixed::Service(sv)) => q.streaming.services.push(*sv),
            Piece::Fixed(Fixed::Collected(c)) => q.mine.collected = Some(*c),
            Piece::Fixed(Fixed::Favorite) => q.mine.favorite = true,
            Piece::Fixed(Fixed::Note) => q.mine.note = true,
            Piece::Fixed(Fixed::MyPick) => q.mine.my_pick = true,
            Piece::Fixed(Fixed::Sort(k, asc, _)) => q.sort = SortCondition { key: (*k).into(), ascending: Some(*asc) },
            Piece::Fixed(Fixed::Lyrics(l)) => q.lyrics = Some(l.clone()),
            Piece::Fixed(Fixed::HasLyrics) => q.has.lyrics = true,
            Piece::Name(Name::Idol(i)) => idols.push((snap.idols[*i as usize].id.clone(), key.clone())),
            Piece::Name(Name::Unit(u)) => q.singers.push(SingerCondition { id: snap.units[*u as usize].id.clone(), role: SingerRole::Original }),
            Piece::Name(Name::Venue(v)) => perf.venues.push(snap.venues[*v as usize].name.clone()),
            Piece::Name(Name::Event(e)) => perf.lives.push(snap.events[*e as usize].id.clone()),
            Piece::Name(Name::Creator(c)) => {
                q.creators.push(CreatorCondition { name: snap.creators[*c as usize].name.clone(), role: creator_role(found, at) })
            }
            Piece::Name(Name::Brand(b)) => q.brands.push(snap.brands[*b as usize].id.clone()),
            Piece::Fixed(Fixed::Game(_, b)) => q.brands.push((*b).to_string()),
            Piece::Name(Name::Cd(c)) => q.cd_series.push(c.clone()),
            Piece::Name(Name::Series(g)) => q.series_groups.push(g.clone()),
            Piece::Lives(events) => perf.lives.extend(events.iter().map(|&e| snap.events[e as usize].id.clone())),
            Piece::Fixed(Fixed::Sung | Fixed::Filler | Fixed::Role(_)) => {}
        }
        out.highlights.push(span);
        let mut chip = SearchChip::new(key, kind, name);
        chip.from_text = true;
        out.chips.push(chip);
    }
    // 年は、披露を訊いている文ならいつ歌ったか、そうでなければいつ出たか。
    let about_performance = sung || perf.joint || perf.first_time || !perf.venues.is_empty() || !perf.lives.is_empty();
    // 「2018年から2020年」は両方を合わせた幅。「2020年以降」だけなら片側は開けておく。
    let lo = years.iter().copied().chain(year_range.0).min().filter(|_| year_range.0.is_some() || year_range.1.is_none());
    let hi = years.iter().copied().chain(year_range.1).max().filter(|_| year_range.1.is_some() || !years.is_empty());
    if lo.is_some() || hi.is_some() {
        let range = DateRange { from: lo.map(|y| y.to_string()), to: hi.map(|y| y.to_string()) };
        if about_performance {
            perf.when = Some(range);
        } else {
            out.query.released = Some(range);
            for c in out.chips.iter_mut().filter(|c| c.key.starts_with("text:year:")) {
                c.kind = tr("リリース").into();
            }
        }
    }
    // アイドルは、披露の条件と一緒に「歌った」なら披露した人、「歌った」だけなら歌ったことのある曲、
    // どちらでもなければ持ち歌。
    let has_perf_detail = !perf.is_empty();
    for (id, _) in idols {
        if sung && has_perf_detail {
            perf.by.push(id);
        } else {
            let role = if sung { SingerRole::Any } else { SingerRole::Original };
            out.query.singers.push(SingerCondition { id, role });
        }
    }
    if !perf.is_empty() {
        out.query.performed.push(perf);
    }
    // 曲名にも曲の説明文 (補足の「周年記念楽曲」など) にも当たらない語だけを拾い残しにする
    // (説明文に当たる語は一覧で曲が出るので、端末の AI に読み直させない)。
    out.unmatched_words =
        words.iter().filter(|w| !is_title_fragment(snap, w) && !is_profile_word(snap, w)).cloned().collect();
    // ゲームの名前は曲名の語ではない (曲の説明文に当てる) ので、拾い残しには数えない。
    let mut all_words = game_words;
    all_words.extend(words);
    out.query.words = all_words;
    out
}

/// `found[at]` の作家の役割。すぐ後ろに書いた役割 (「佐藤貴文が作曲した」)、無ければ前に書いた役割
/// (「作曲 佐藤貴文」)。違う役割が並ぶ (「作詞作曲」) か書いていなければ、どれでも。
fn creator_role(found: &[Found], at: usize) -> CreatorRole {
    let is_creator = |f: &&Found| matches!(f.piece, Piece::Name(Name::Creator(_)));
    let role = |f: &Found| match f.piece {
        Piece::Fixed(Fixed::Role(r)) => Some(r),
        _ => None,
    };
    let mut roles: Vec<CreatorRole> = found[at + 1..].iter().take_while(|f| !is_creator(f)).filter_map(role).collect();
    if roles.is_empty() {
        roles = found[..at].iter().rev().take_while(|f| !is_creator(f)).filter_map(role).collect();
    }
    roles.dedup();
    match roles.as_slice() {
        [one] => *one,
        _ => CreatorRole::Any,
    }
}

/// 項目の条件の札の鍵。
fn facet_key(c: &SongFacetCondition) -> String {
    format!("text:facet:{}:{}", c.facet, c.value)
}

fn name_chip(snap: &Snapshot, n: &Name) -> (String, &'static str, String) {
    match n {
        Name::Idol(i) => {
            let d = &snap.idols[*i as usize];
            (format!("text:idol:{}", d.id), "歌唱", d.name.clone())
        }
        Name::Unit(u) => {
            let d = &snap.units[*u as usize];
            (format!("text:unit:{}", d.id), "歌唱", d.name.clone())
        }
        Name::Venue(v) => {
            let d = &snap.venues[*v as usize];
            (format!("text:venue:{}", d.id), "会場", d.name.clone())
        }
        Name::Event(e) => {
            let d = &snap.events[*e as usize];
            (format!("text:live:{}", d.id), "ライブ", event_short_name(&d.name).to_string())
        }
        Name::Creator(c) => {
            let d = &snap.creators[*c as usize];
            (format!("text:creator:{}", d.id), "作家", display_name(NameKind::Creator, &d.name))
        }
        Name::Brand(b) => {
            let d = &snap.brands[*b as usize];
            (format!("text:brand:{}", d.id), "ブランド", d.short_name.clone())
        }
        Name::Cd(c) => (format!("text:cd:{c}"), "CD", cd_display_name(c)),
        Name::Series(g) => (format!("text:series:{g}"), "シリーズ", g.clone()),
    }
}

// ---------------------------------------------------------------------------
// 端末の AI の答え → クエリ
// ---------------------------------------------------------------------------

/// 端末の AI (iOS の Foundation Models / Android の Gemini Nano) に答えさせる**形**。
///
/// AI にはデータを渡さない。名前は文字のまま答えさせ、ここで [`Lookup`] (文を読むときと
/// 同じ名前の引き当て) に通す。引けなかった名前は札に「見つからない」で残す
/// (黙って捨てると、AI が拾ったのに条件が消えたことに気付けない)。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Default)]
pub struct SongSearchAiShape {
    /// 持ち歌の歌い手 (アイドル・ユニット)。
    pub singers: Vec<String>,
    /// その披露で歌った人。
    pub performers: Vec<String>,
    pub venues: Vec<String>,
    pub lives: Vec<String>,
    pub lyricists: Vec<String>,
    pub composers: Vec<String>,
    pub arrangers: Vec<String>,
    pub cd_names: Vec<String>,
    pub year_from: Option<i32>,
    pub year_to: Option<i32>,
    /// 年が披露の年か (偽ならリリースの年)。
    pub year_is_performance: bool,
    pub joint: bool,
    pub first_time: bool,
    /// `solo` `unit` `all` `cover` `tie_in`。
    pub song_types: Vec<String>,
    /// `available` / `unreleased`。
    pub streaming: Option<String>,
    /// `apple_music` など。
    pub services: Vec<String>,
    pub collected: Option<bool>,
    pub favorite: bool,
    /// `performance` / `release` / `kana` / `first_performance`。
    pub sort: Option<String>,
    pub sort_ascending: Option<bool>,
    pub title_words: Vec<String>,
}

/// 札を 1 枚積む (積めたら真。外した札・同じ札は積まない)。
type ChipPush<'a> = dyn FnMut(&mut SongSentence, String, &'static str, String, Option<&'static str>) -> bool + 'a;

/// AI の答えを条件と札にする。`dismissed` は札を外した鍵。`picked` は規則が文から拾った札で、
/// 同じ名前 (鍵の `text:` が `ai:` になっただけのもの) は札にも条件にも足さない
/// (足すと札が二重に並び、同じ人・会場の条件が別々に掛かって曲が減る)。
pub fn song_sentence_from_ai(snap: &Snapshot, ai: &SongSearchAiShape, dismissed: &[String], picked: &[SearchChip]) -> SongSentence {
    let dismissed: HashSet<&str> = dismissed.iter().map(String::as_str).collect();
    let picked: HashSet<String> = picked.iter().map(|c| c.key.replacen("text:", "ai:", 1)).collect();
    let lookup = Lookup::new(snap);
    let mut out = SongSentence::default();
    let mut perf = PerformedCondition::default();
    let mut push = |out: &mut SongSentence, key: String, kind: &'static str, name: String, detail: Option<&'static str>| -> bool {
        if dismissed.contains(key.as_str()) || picked.contains(&key) || out.chips.iter().any(|c| c.key == key) {
            return false;
        }
        let mut chip = SearchChip::new(key, kind, name);
        chip.from_text = true;
        chip.detail = detail.map(|d| tr(d).to_string());
        out.chips.push(chip);
        true
    };
    let missing = |out: &mut SongSentence, kind: &'static str, raw: &str, push: &mut ChipPush| {
        push(out, format!("ai:missing:{kind}:{raw}"), kind, raw.to_string(), Some("見つからない"));
    };

    for (raw, performer) in ai.singers.iter().map(|s| (s, false)).chain(ai.performers.iter().map(|s| (s, true))) {
        match lookup.accept(raw) {
            Some(Name::Idol(i)) => {
                let (key, kind, name) = name_chip(snap, &Name::Idol(i));
                if push(&mut out, key.replacen("text:", "ai:", 1), kind, name, None) {
                    let id = snap.idols[i as usize].id.clone();
                    if performer {
                        perf.by.push(id);
                    } else {
                        out.query.singers.push(SingerCondition { id, role: SingerRole::Original });
                    }
                }
            }
            Some(Name::Unit(u)) => {
                let (key, kind, name) = name_chip(snap, &Name::Unit(u));
                if push(&mut out, key.replacen("text:", "ai:", 1), kind, name, None) {
                    out.query.singers.push(SingerCondition { id: snap.units[u as usize].id.clone(), role: SingerRole::Original });
                }
            }
            _ => missing(&mut out, "歌唱", raw, &mut push),
        }
    }
    for raw in &ai.venues {
        match lookup.accept(raw) {
            Some(Name::Venue(v)) => {
                let (key, kind, name) = name_chip(snap, &Name::Venue(v));
                if push(&mut out, key.replacen("text:", "ai:", 1), kind, name, None) {
                    perf.venues.push(snap.venues[v as usize].name.clone());
                }
            }
            _ => missing(&mut out, "会場", raw, &mut push),
        }
    }
    for raw in &ai.lives {
        match lookup.accept(raw) {
            Some(Name::Event(e)) => {
                let (key, kind, name) = name_chip(snap, &Name::Event(e));
                if push(&mut out, key.replacen("text:", "ai:", 1), kind, name, None) {
                    perf.lives.push(snap.events[e as usize].id.clone());
                }
            }
            _ => missing(&mut out, "ライブ", raw, &mut push),
        }
    }
    for (list, role) in [(&ai.lyricists, CreatorRole::Lyricist), (&ai.composers, CreatorRole::Composer), (&ai.arrangers, CreatorRole::Arranger)] {
        for raw in list {
            match lookup.accept(raw) {
                Some(Name::Creator(c)) => {
                    let name = snap.creators[c as usize].name.clone();
                    if push(&mut out, format!("ai:creator:{}:{name}", role.label()), role.label(), name.clone(), None) {
                        out.query.creators.push(CreatorCondition { name, role });
                    }
                }
                _ => missing(&mut out, role.label(), raw, &mut push),
            }
        }
    }
    for raw in &ai.cd_names {
        match lookup.accept(raw) {
            Some(n @ (Name::Cd(_) | Name::Series(_))) => {
                let (key, kind, name) = name_chip(snap, &n);
                if push(&mut out, key.replacen("text:", "ai:", 1), kind, name, None) {
                    match n {
                        Name::Cd(c) => out.query.cd_series.push(c),
                        Name::Series(g) => out.query.series_groups.push(g),
                        _ => {}
                    }
                }
            }
            _ => missing(&mut out, "CD", raw, &mut push),
        }
    }
    if ai.year_from.is_some() || ai.year_to.is_some() {
        let range = DateRange { from: ai.year_from.map(|y| y.to_string()), to: ai.year_to.map(|y| y.to_string()) };
        let kind = if ai.year_is_performance { "年" } else { "リリース" };
        if push(&mut out, "ai:year".into(), kind, range.label(), None) {
            if ai.year_is_performance {
                perf.when = Some(range);
            } else {
                out.query.released = Some(range);
            }
        }
    }
    if ai.joint && push(&mut out, "ai:joint".into(), "ライブ", tr("合同").into(), None) {
        perf.joint = true;
    }
    if ai.first_time && push(&mut out, "ai:first_time".into(), "", tr("初披露").into(), None) {
        perf.first_time = true;
    }
    for t in ai.song_types.iter().filter_map(|t| SongTypeFilter::from_key(t)) {
        if push(&mut out, format!("ai:type:{}", t.key()), "曲タイプ", t.label().into(), None) {
            out.query.song_types.push(t);
        }
    }
    let state = match ai.streaming.as_deref() {
        Some("available") => Some(StreamingState::Available),
        Some("unreleased") => Some(StreamingState::Unreleased),
        _ => None,
    };
    if let Some(st) = state {
        if push(&mut out, "ai:streaming".into(), "サブスク", st.label().into(), None) {
            out.query.streaming.state = st;
        }
    }
    for sv in ai.services.iter().filter_map(|k| StreamingService::ALL.into_iter().find(|s| s.key() == k)) {
        if push(&mut out, format!("ai:service:{}", sv.key()), "サービス", sv.label().into(), None) {
            out.query.streaming.services.push(sv);
        }
    }
    if let Some(c) = ai.collected {
        if push(&mut out, "ai:collected".into(), "マイマーク", tr(if c { "回収済み" } else { "未回収" }).into(), None) {
            out.query.mine.collected = Some(c);
        }
    }
    if ai.favorite && push(&mut out, "ai:favorite".into(), "マイマーク", tr("お気に入り").into(), None) {
        out.query.mine.favorite = true;
    }
    if let Some(sort) = ai.sort.as_deref().and_then(crate::domain::song_search::SongSearchSort::from_key) {
        if push(&mut out, "ai:sort".into(), "並び順", sort.label().into(), None) {
            out.query.sort = SortCondition { key: sort.key().into(), ascending: ai.sort_ascending };
        }
    }
    if !perf.is_empty() {
        out.query.performed.push(perf);
    }
    out.query.words = ai.title_words.iter().filter(|w| !imas_text_fold::fold(w).is_empty()).cloned().collect();
    out.unmatched_words = out.query.words.iter().filter(|w| !is_title_fragment(snap, w)).cloned().collect();
    out
}

// ---------------------------------------------------------------------------
// 画面に渡す 1 つ
// ---------------------------------------------------------------------------

/// 検索欄の下に出すもの一式。
#[derive(uniffi::Record, Clone, Debug, PartialEq)]
pub struct SongSearchView {
    /// 一覧を引くクエリ (絞り込みシート + 検索欄の文 + AI の答え)。
    pub query: SongSearchQuery,
    /// 札 (文から拾ったもの → AI が拾ったもの → 絞り込みシートのもの)。
    pub chips: Vec<SearchChip>,
    pub highlights: Vec<TextSpan>,
    /// 曲名の語のうち、どの曲名にも当たらないもの。
    pub unmatched_words: Vec<String>,
    /// 規則で拾い残しがあり、まだ AI に訊いていない (打つ手が止まったら訊く)。
    pub needs_ai: bool,
}

/// 検索欄の文・外した札・絞り込みシートの条件・AI の答えから、一覧を引くクエリと札を組む。
pub fn song_search_view(
    snap: &Snapshot,
    text: &str,
    dismissed: &[String],
    sheet: &SongSearchQuery,
    ai: Option<&SongSearchAiShape>,
    today: &str,
) -> SongSearchView {
    let sentence = parse_song_sentence(snap, text, dismissed, today);
    let mut query = sheet.merged(&sentence.query);
    let mut chips = sentence.chips;
    let mut unmatched = sentence.unmatched_words;
    if let Some(ai) = ai {
        // 端末の AI は文に無い「回収した / していない」を答えることがある (実機で「しっとりした曲」に
        // 未回収を付けた)。マイマークで黙って曲が減るので、文が回収・現地で聴いたことを言っているときだけ使う。
        let trusted;
        let ai = if ai.collected.is_some() && !mentions_collected(text) {
            trusted = SongSearchAiShape { collected: None, ..ai.clone() };
            &trusted
        } else {
            ai
        };
        let from_ai = song_sentence_from_ai(snap, ai, dismissed, &chips);
        // AI が答えたなら、規則が曲名の語にした拾い残しは AI の答え (曲名の語を含む) に置き換える。
        query.words.retain(|w| !unmatched.contains(w));
        query = query.merged(&SongSearchQuery { words: Vec::new(), ..from_ai.query.clone() });
        query.words.extend(from_ai.query.words.iter().filter(|w| !query.words.contains(w)).cloned().collect::<Vec<_>>());
        chips.extend(from_ai.chips);
        unmatched = from_ai.unmatched_words;
    }
    chips.extend(crate::domain::song_search::query_chips(snap, sheet));
    SongSearchView {
        needs_ai: ai.is_none() && !unmatched.is_empty(),
        query,
        chips,
        highlights: sentence.highlights,
        unmatched_words: unmatched,
    }
}

/// 文が「回収した / していない」(現地で聴いたかどうか) を言っているか。
fn mentions_collected(text: &str) -> bool {
    ["回収", "現地", "生で", "聴いた", "聞いた", "聴いてない", "聞いてない", "聴いていない", "聞いていない"]
        .iter()
        .any(|w| text.contains(w))
}

// ---------------------------------------------------------------------------
// 打っている途中の候補・例の文
// ---------------------------------------------------------------------------

/// 打っている途中の候補 1 つ (検索欄の下に出す行)。
#[derive(uniffi::Record, Clone, Debug, PartialEq)]
pub struct SongSearchSuggestion {
    /// 種類 (`シリーズ` `ライブ` `アイドル` `ユニット` `CD` `会場` `ブランド` `作家`)。
    pub kind: String,
    pub name: String,
    /// 添える一言 (`21曲` `2026.12.19` `ミリオン`)。無ければ空。
    pub detail: String,
    /// `name` の中の、打った語に当たった所 (UTF-16)。読みで当たったときは無い。
    pub highlight: Option<TextSpan>,
    /// 選んだら、打った文の `replace` の所を `name` に置き換えた `text` にする。
    pub replace: TextSpan,
    pub text: String,
}

/// 何件まで候補を出すか。
const SUGGEST_LIMIT: usize = 8;
/// 頭から当たる候補があるときに、名前の途中で当たっただけの候補を何件まで添えるか。
const SUGGEST_MIDDLE_LIMIT: usize = 2;

/// 打っている途中の語の候補。打っている語は、文の最後の名前 (札) が文末まで続いていれば
/// それ、そうでなければ最後の名前より後ろ (助詞を落とす)。
pub fn song_search_suggest(snap: &Snapshot, text: &str, today: &str) -> Vec<SongSearchSuggestion> {
    suggestions(snap, text, today).into_iter().map(|(_, suggestion)| suggestion).collect()
}

/// [`song_search_suggest`] の候補と、その種類の日本語 (AI に渡す文は表示言語によらず日本語で書く)。
fn suggestions(snap: &Snapshot, text: &str, today: &str) -> Vec<(&'static str, SongSearchSuggestion)> {
    let Some((start, end)) = typing_span(snap, text, today) else { return Vec::new() };
    let token = &text[start..end];
    let lookup = Lookup::new(snap);
    let needle = Needle::new(token);
    if needle.text.is_empty() || !lookup.any(&needle) {
        return Vec::new();
    }
    // (当たり方, 種類の優先, 名前)。
    let mut found: Vec<(u8, u8, Name)> = Vec::new();
    for k in lookup.kinds(&needle) {
        for n in &k.names {
            let tier = if k.exact.contains(n) {
                0
            } else if k.prefix.contains(n) {
                1
            } else {
                2
            };
            found.push((tier, n.rank(), n.clone()));
        }
    }
    found.sort_by_key(|(t, r, _)| (*t, *r));
    // 頭から当たる候補があれば、名前の途中で当たっただけの候補 (「REF」→ 所属の
    // 「Arte Refact」で当たる作家) は 2 件まで。
    if found.iter().any(|(t, _, _)| *t < 2) {
        let mut middle = 0;
        found.retain(|(t, _, _)| *t < 2 || {
            middle += 1;
            middle <= SUGGEST_MIDDLE_LIMIT
        });
    }
    let replace = TextSpan { start: utf16_at(text, start), end: utf16_at(text, end) };
    found
        .into_iter()
        .take(SUGGEST_LIMIT)
        .map(|(_, _, n)| {
            let (_, chip_kind, name) = name_chip(snap, &n);
            let kind = match n {
                Name::Idol(_) => "アイドル",
                Name::Unit(_) => "ユニット",
                _ => chip_kind,
            };
            let highlight = crate::domain::text_search_index::match_range(&name, token)
                .map(|(a, b)| TextSpan { start: utf16_at(&name, a as usize), end: utf16_at(&name, b as usize) });
            let replaced = format!("{}{}{}", &text[..start], name, &text[end..]);
            let suggestion = SongSearchSuggestion {
                kind: tr(kind).to_string(),
                detail: suggestion_detail(snap, &n),
                name,
                highlight,
                replace,
                text: replaced,
            };
            (kind, suggestion)
        })
        .collect()
}

/// 打っている途中の語の範囲 (元の文のバイト位置)。
fn typing_span(snap: &Snapshot, text: &str, today: &str) -> Option<(usize, usize)> {
    let end = text.trim_end().len();
    if end == 0 {
        return None;
    }
    let read = parse_song_sentence(snap, &text[..end], &[], today);
    let byte_at = |u: u32| -> usize {
        let mut n = 0u32;
        for (b, c) in text.char_indices() {
            if n >= u {
                return b;
            }
            n += c.len_utf16() as u32;
        }
        text.len()
    };
    let last = read.highlights.iter().max_by_key(|h| h.end);
    let start = match last {
        Some(h) if byte_at(h.end) >= end => byte_at(h.start),
        Some(h) => byte_at(h.end),
        None => 0,
    };
    let (s, e) = trim_particles(text, start, end);
    // 決まった言葉 (「の曲」「歌った」) だけが残ったら候補は無い。
    let token = &text[s..e];
    if token.is_empty() || is_only_particles(token) || find_fixed(token, 2026, Vec::new()).iter().any(|f| f.start == 0 && f.end == token.len()) {
        return None;
    }
    Some((s, e))
}

/// 候補に添える一言。
fn suggestion_detail(snap: &Snapshot, n: &Name) -> String {
    let songs = |f: &dyn Fn(&crate::domain::snapshot::Song) -> bool| trf("{n}曲", &[("n", &snap.songs.iter().filter(|s| f(s)).count())]);
    match n {
        Name::Series(g) => songs(&|s| s.series_group.as_deref() == Some(g)),
        Name::Cd(c) => songs(&|s| s.cd_series.as_deref() == Some(c)),
        Name::Unit(u) => {
            let id = &snap.units[*u as usize].id;
            songs(&|s| s.unit_id.as_deref() == Some(id.as_str()))
        }
        Name::Idol(i) => {
            let b = snap.idols[*i as usize].brand_id.as_deref();
            snap.brands.iter().find(|br| Some(br.id.as_str()) == b).map(|br| br.short_name.clone()).unwrap_or_default()
        }
        Name::Event(e) => snap
            .shows
            .iter()
            .filter(|sh| sh.event == *e)
            .map(|sh| sh.date.as_str())
            .min()
            .map(crate::domain::song_search::display_date)
            .unwrap_or_default(),
        _ => String::new(),
    }
}

/// 端末の AI に渡す文。規則で拾えなかった語ごとに名前の候補を添え、言い方がその中の
/// どれかを指していればその名前のまま答えさせる (AI はデータを知らないので、名前を当てる
/// 手がかりをこちらから渡す)。候補が無ければ文だけ。
pub fn song_search_ai_prompt(snap: &Snapshot, text: &str, dismissed: &[String], today: &str) -> String {
    let read = parse_song_sentence(snap, text, dismissed, today);
    let mut lines: Vec<String> = Vec::new();
    for word in &read.unmatched_words {
        let names: Vec<String> = suggestions(snap, word, today)
            .into_iter()
            .take(5)
            .map(|(kind, g)| format!("{kind} {}", g.name))
            .collect();
        if !names.is_empty() {
            lines.push(format!("- 「{word}」: {}", names.join(" / ")));
        }
    }
    if lines.is_empty() {
        return text.to_string();
    }
    format!(
        "{text}\n\n(名前の候補。文の言い方がこの中のどれかを指していれば、その名前を書かれたとおりに答えてください)\n{}",
        lines.join("\n")
    )
}

/// 検索欄の例の文 (プレースホルダで入れ替えて見せ、押せばその文で探す)。どれも
/// 収録データで曲が当たる (テストで確かめる。回収はその人の記録しだい)。
/// 文を読めるのは日本語だけなので、ほかの言語では名前だけの例にする。
pub fn song_search_examples() -> Vec<String> {
    if display_language::current() != DisplayLanguage::JAPANESE {
        return vec![
            display_name(NameKind::Unit, "アンティーカ"),
            display_name(NameKind::Idol, "如月千早"),
            "REFRAC7IONS".to_string(),
        ];
    }
    [
        "千早が武道館で歌った曲",
        "REFRAC7IONSの曲",
        "去年の初披露",
        "武道館で歌われた曲",
        "ミリオンのソロ曲",
        "回収していない全体曲",
    ]
    .iter()
    .map(|s| s.to_string())
    .collect()
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::domain::song_search::{song_search, SongSearchContext};
    use crate::test_support::bundle_snapshot;

    const TODAY: &str = "2026-12-20";

    fn read(text: &str) -> SongSentence {
        parse_song_sentence(bundle_snapshot(), text, &[], TODAY)
    }

    fn count(q: &SongSearchQuery) -> usize {
        song_search(bundle_snapshot(), q, &SongSearchContext::default()).len()
    }

    fn chips(s: &SongSentence) -> Vec<String> {
        s.chips.iter().map(|c| format!("{} {}", c.kind, c.name).trim().to_string()).collect()
    }

    fn marked(text: &str, s: &SongSentence) -> Vec<String> {
        let u: Vec<u16> = text.encode_utf16().collect();
        s.highlights.iter().map(|h| String::from_utf16(&u[h.start as usize..h.end as usize]).unwrap()).collect()
    }

    #[test]
    fn chihaya_sang_at_budokan() {
        let text = "千早が武道館で歌った曲";
        let s = read(text);
        assert_eq!(chips(&s), ["歌唱 如月千早", "会場 日本武道館"]);
        assert_eq!(marked(text, &s), ["千早", "武道館"]);
        assert!(s.query.words.is_empty(), "{:?}", s.query.words);
        assert_eq!(s.query.performed.len(), 1);
        assert_eq!(s.query.performed[0].by, ["765as_如月千早"]);
        assert_eq!(count(&s.query), 40);
    }

    #[test]
    fn first_time_at_joint_live_last_year() {
        let text = "去年の合同ライブで初披露された曲";
        let s = read(text);
        assert_eq!(chips(&s), ["年 2025", "ライブ 合同", "初披露"]);
        assert_eq!(marked(text, &s), ["去年", "合同ライブ", "初披露"]);
        assert!(s.query.words.is_empty(), "{:?}", s.query.words);
        let hits = song_search(bundle_snapshot(), &s.query, &SongSearchContext::default());
        let notes: Vec<_> = hits.iter().map(|h| h.note.clone().unwrap_or_default()).collect();
        assert_eq!(hits.len(), 7, "{notes:?}");
        assert!(notes.iter().all(|n| n.starts_with("初披露 2025.")), "{notes:?}");
    }

    /// 人が呼ぶときの通称・略称 (`search_slang`)。
    #[test]
    fn names_people_actually_use() {
        for (text, chip) in [
            ("しぶりんの曲", "歌唱 渋谷凛"),
            ("しまむーの曲", "歌唱 島村卯月"),
            ("みくにゃんの曲", "歌唱 前川みく"),
            ("ことねの曲", "歌唱 藤田ことね"),
            ("はるかの曲", "歌唱 天海春香"),
            ("楓さんの曲", "歌唱 高垣楓"),
            ("放クラの曲", "歌唱 放課後クライマックスガールズ"),
            ("ストレイの曲", "歌唱 ストレイライト"),
            ("ニュージェネの曲", "歌唱 new generations"),
            ("キャンディアイランド", "歌唱 CANDY ISLAND"),
            ("さいアリで歌った曲", "会場 さいたまスーパーアリーナ"),
            ("SSAで歌われた曲", "会場 さいたまスーパーアリーナ"),
            ("ぶどうかんで歌った曲", "会場 日本武道館"),
        ] {
            let s = read(text);
            assert_eq!(chips(&s), [chip], "{text}: {:?}", s.query.words);
            assert!(s.query.words.is_empty(), "{text}: {:?}", s.query.words);
            assert!(count(&s.query) > 0, "{text}");
        }
        let s = read("はるかとちはやの曲");
        assert_eq!(chips(&s), ["歌唱 天海春香", "歌唱 如月千早"]);
    }

    /// 「新曲」を、名前に「の新」が入ったアイドルに取らない。
    #[test]
    fn new_songs_are_an_order_not_a_name() {
        let s = read("シャニマスの新曲");
        assert_eq!(chips(&s), ["ブランド シャイニーカラーズ", "並び順 新しい順"]);
        assert!(count(&s.query) > 100);
        let s = read("今年の新曲");
        assert_eq!(chips(&s), ["リリース 2026", "並び順 新しい順"]);
        for text in ["配信されてない曲", "サブスクにない曲"] {
            assert_eq!(chips(&read(text)), chips(&read("未解禁の曲")), "{text}");
        }
        assert_eq!(chips(&read("一番歌われてる曲")), ["並び順 よく歌われる順"]);
    }

    /// 何本かのライブをまとめて言う言い方。
    #[test]
    fn lives_named_by_brand_and_number_or_series() {
        let s = read("ミリ10thで歌った曲");
        assert_eq!(chips(&s), ["ライブ ミリ10th"]);
        assert_eq!(s.query.performed[0].lives.len(), 5);
        assert!(s.query.brands.is_empty() && s.query.words.is_empty());
        assert!(count(&s.query) > 50);
        let s = read("MOIW2023で歌った曲");
        assert_eq!(chips(&s), ["ライブ MOIW2023"]);
        assert_eq!(s.query.performed[0].lives.len(), 1);
        assert!(count(&s.query) > 20);
        for (text, chip, lives) in [
            ("アニサマ2024で歌った曲", "ライブ アニサマ2024", 1),
            ("バンナムフェス2ndの曲", "ライブ バンナムフェス2nd", 1),
            ("ミリ 10th Act-4で歌った曲", "ライブ ミリ 10th Act-4", 1),
            ("シャニの7thライブで歌われた曲", "ライブ シャニの7thライブ", 5),
        ] {
            let s = read(text);
            assert_eq!(chips(&s), [chip], "{text}: {:?}", s.query.words);
            assert_eq!(s.query.performed[0].lives.len(), lives, "{text}");
            assert!(s.query.words.is_empty(), "{text}: {:?}", s.query.words);
        }
        // 曲名・シリーズの「10th」「3rd ANNIVERSARY」はそのまま。
        assert!(read("3rd ANNIVERSARY").query.performed.is_empty());
        assert!(read("GO MY WAY！！").query.performed.is_empty());
    }

    #[test]
    fn creator_roles() {
        let role = |text: &str| read(text).query.creators.iter().map(|c| c.role).collect::<Vec<_>>();
        assert_eq!(role("佐藤貴文が作曲した曲"), [CreatorRole::Composer]);
        assert_eq!(role("烏屋茶房作詞"), [CreatorRole::Lyricist]);
        assert_eq!(role("佐藤貴文の曲"), [CreatorRole::Any]);
        assert!(read("佐藤貴文が作曲した曲").query.words.is_empty());
    }

    #[test]
    fn title_fragments_stay_titles() {
        for text in ["GO MY WAY！！", "お願い!シンデレラ", "idolm@ster"] {
            let s = read(text);
            assert!(s.chips.is_empty(), "{text}: {:?}", chips(&s));
            assert_eq!(s.query.words, [text.to_string()]);
            assert!(s.unmatched_words.is_empty());
        }
    }

    #[test]
    fn fixed_words() {
        let s = read("配信中のソロ曲 新しい順");
        assert_eq!(chips(&s), ["サブスク 配信中", "曲タイプ ソロ", "並び順 新しい順"]);
        let s = read("Spotify でまだ回収してない曲");
        assert_eq!(chips(&s), ["サービス Spotify", "マイマーク 未回収"]);
        assert_eq!(s.query.mine.collected, Some(false));
        let s = read("2025年の曲");
        assert_eq!(chips(&s), ["リリース 2025"]);
        assert!(s.query.released.is_some() && s.query.performed.is_empty());
        let s = read("千早の曲 歌詞 青い鳥");
        assert_eq!(chips(&s), ["歌唱 如月千早", "歌詞 青い鳥"]);
        assert_eq!(s.query.lyrics.as_deref(), Some("青い鳥"));
        let s = read("歌詞のあるソロ曲");
        assert_eq!(chips(&s), ["あり 歌詞", "曲タイプ ソロ"]);
        assert!(s.query.has.lyrics && s.query.lyrics.is_none());
        let s = read("歌詞に「また明日」");
        assert_eq!(s.query.lyrics.as_deref(), Some("また明日"));
        let s = read("2025年に歌った曲");
        assert!(s.query.released.is_none());
        assert_eq!(s.query.performed[0].when, Some(DateRange::year(2025)));
    }

    #[test]
    fn readings_and_letters_written_as_digits_find_the_series() {
        for text in ["リフラクションズの曲", "りふらくしょんずの曲", "refractionsの曲", "REFRAC7IONSの曲"] {
            let s = read(text);
            assert_eq!(chips(&s), ["シリーズ PJ: REFRAC7IONS"], "{text}");
            assert!(count(&s.query) > 0, "{text}");
        }
        // 打ちかけの読み (名前の頭から)。
        for text in ["リフラクション", "りふら", "リフラクションの曲"] {
            let s = read(text);
            assert_eq!(chips(&s), ["シリーズ PJ: REFRAC7IONS"], "{text}");
            assert!(count(&s.query) > 0, "{text}");
        }
        let s = read("きさらぎち");
        assert_eq!(chips(&s), ["歌唱 如月千早"]);
        let s = read("スターライトマスターの曲");
        assert_eq!(chips(&s), ["シリーズ STARLIGHT MASTER"]);
        let s = read("ライブシアターハーモニーの曲");
        assert_eq!(chips(&s), ["シリーズ LIVE THE@TER HARMONY"]);
        let s = read("ミリオンライブのソロ曲");
        assert_eq!(chips(&s), ["ブランド ミリオン", "曲タイプ ソロ"]);
        // 表を持たずに、読みと略し方で当てる。
        for (text, chip) in [
            ("シンマスの曲", "シリーズ CINDERELLA MASTER"),
            ("千早のリフラクション", "シリーズ PJ: REFRAC7IONS"),
            ("LTPの曲", "シリーズ LIVE THE@TER PERFORMANCE"),
        ] {
            let s = read(text);
            assert!(chips(&s).iter().any(|c| c == chip), "{text}: {:?}", chips(&s));
        }
    }

    #[test]
    fn suggestions_while_typing() {
        let got = song_search_suggest(bundle_snapshot(), "refrac", TODAY);
        let first = &got[0];
        assert_eq!((first.kind.as_str(), first.name.as_str(), first.detail.as_str()), ("シリーズ", "PJ: REFRAC7IONS", "21曲"), "{got:?}");
        assert_eq!(first.highlight, Some(TextSpan { start: 4, end: 10 }));
        assert_eq!(first.text, "PJ: REFRAC7IONS");
        assert!(got.iter().any(|g| g.kind == "ライブ" && g.name.contains("REFRAC7IONS")), "{got:?}");
        let got = song_search_suggest(bundle_snapshot(), "REF", TODAY);
        assert_eq!(got[0].name, "PJ: REFRAC7IONS", "{got:?}");
        assert!(got.iter().filter(|g| g.kind == "作家").count() <= SUGGEST_MIDDLE_LIMIT, "{got:?}");
        // 読みで打っても、前の札はそのまま後ろの語だけ置き換える。
        let got = song_search_suggest(bundle_snapshot(), "千早のりふら", TODAY);
        assert!(got.iter().any(|g| g.name == "PJ: REFRAC7IONS" && g.text == "千早のPJ: REFRAC7IONS"), "{got:?}");
        assert!(song_search_suggest(bundle_snapshot(), "千早の曲", TODAY).is_empty());
        assert!(song_search_suggest(bundle_snapshot(), "", TODAY).is_empty());
    }

    #[test]
    fn ai_prompt_lists_name_candidates_for_leftover_words() {
        let p = song_search_ai_prompt(bundle_snapshot(), "千早のりふらくしょ的な曲", &[], TODAY);
        assert!(p.starts_with("千早のりふらくしょ的な曲"), "{p}");
        let p = song_search_ai_prompt(bundle_snapshot(), "千早の曲", &[], TODAY);
        assert_eq!(p, "千早の曲");
    }

    #[test]
    fn examples_find_songs() {
        for text in song_search_examples() {
            let s = read(&text);
            assert!(!s.chips.is_empty(), "{text}");
            if s.query.uses_user_marks() {
                continue;
            }
            assert!(count(&s.query) > 0, "{text}: {:?}", chips(&s));
        }
    }

    #[test]
    fn kind_words_after_a_name_are_not_title_words() {
        let s = read("ミリオン アニメシリーズ");
        assert!(s.query.words.is_empty(), "{:?} {:?}", chips(&s), s.query.words);
        let hits = song_search(bundle_snapshot(), &s.query, &SongSearchContext::default());
        let titles: Vec<&str> = hits.iter().map(|h| bundle_snapshot().songs[h.song as usize].title.as_str()).collect();
        assert!(titles.contains(&"Star Impression"), "{:?} {titles:?}", chips(&s));
    }

    #[test]
    fn idol_without_verb_is_her_own_songs() {
        let s = read("千早の曲");
        assert_eq!(s.query.singers, [SingerCondition { id: "765as_如月千早".into(), role: SingerRole::Original }]);
        let s = read("千早が歌った曲");
        assert_eq!(s.query.singers[0].role, SingerRole::Any);
    }

    #[test]
    fn dismissed_chip_is_not_picked_again() {
        let s = parse_song_sentence(bundle_snapshot(), "千早が武道館で歌った曲", &["text:venue:venue_日本武道館".into()], TODAY);
        assert_eq!(chips(&s), ["歌唱 如月千早"]);
        assert!(s.query.performed.is_empty());
        assert_eq!(s.query.singers[0].role, SingerRole::Any);
    }

    #[test]
    fn game_name_with_kind_word_finds_songs_by_their_notes() {
        // 曲の項目の行が無い DB (古い同梱 DB) での読み方。項目があるときは下の facet のテスト。
        let bundle_snapshot = || with_facets(&[]);
        let read = |text: &str| parse_song_sentence(bundle_snapshot(), text, &[], TODAY);
        // 「ミリシタ」を英字の名前の略し方で EMBER LAST に当てない。補足に「ミリシタ N 周年記念楽曲」
        // とある曲を、ゲームの名前と「周年」の両方で探す。
        let text = "ミリシタ 周年曲";
        let s = read(text);
        assert!(s.chips.is_empty(), "{:?}", chips(&s));
        assert!(s.query.singers.is_empty() && s.query.brands.is_empty());
        assert_eq!(s.query.words, ["ミリシタ", "周年"]);
        assert!(s.unmatched_words.is_empty(), "{:?}", s.unmatched_words);
        let hits = song_search(bundle_snapshot(), &s.query, &SongSearchContext::default());
        let mut titles: Vec<&str> = hits.iter().map(|h| bundle_snapshot().songs[h.song as usize].title.as_str()).collect();
        titles.sort_unstable();
        let mut want = vec!["UNION!!", "Flyers!!!", "Glow Map", "Harmony 4 You", "夢にかけるRainbow", "グッドサイン", "7Days A Week!!", "蝶々むすび", "ドレスコード:最上級"];
        want.sort_unstable();
        assert_eq!(titles, want);
        assert!(hits.iter().all(|h| !h.near));
        // 何周年かまで打っても (補足は「7 周年」と空白入り)。
        let s = read("ミリシタ 7周年曲");
        let hits = song_search(bundle_snapshot(), &s.query, &SongSearchContext::default());
        let titles: Vec<&str> = hits.iter().map(|h| bundle_snapshot().songs[h.song as usize].title.as_str()).collect();
        assert_eq!(titles, ["7Days A Week!!"]);
        // ほかのゲームの名前も名前の引き当てに回さない (「デレステ」を DRAMATIC STARS にしない)。
        for text in ["デレステ 周年曲", "シャニソン 周年曲", "エムステ 周年曲"] {
            let s = read(text);
            assert!(s.chips.is_empty(), "{text}: {:?}", chips(&s));
        }
        // ほかに語が無ければ、そのゲームのブランドの曲。
        let text = "ミリシタのソロ曲";
        let s = read(text);
        assert_eq!(chips(&s), ["ブランド ミリオン", "曲タイプ ソロ"]);
        assert_eq!(marked(text, &s), ["ミリシタ", "ソロ曲"]);
        assert!(s.query.words.is_empty(), "{:?}", s.query.words);
    }

    /// 実データに、決まった項目の行だけを載せたスナップショット (中身の入れ替わりに左右されない)。
    fn with_facets(rows: &'static [(&str, &str, &str)]) -> &'static Snapshot {
        static EMPTY: std::sync::OnceLock<Snapshot> = std::sync::OnceLock::new();
        static FULL: std::sync::OnceLock<Snapshot> = std::sync::OnceLock::new();
        (if rows.is_empty() { &EMPTY } else { &FULL }).get_or_init(|| {
            let mut raw = crate::outbound::sqlite_loader::load_raw_tables(crate::test_support::bundle_path()).unwrap();
            raw.song_facets = rows
                .iter()
                .map(|(song, facet, value)| crate::domain::snapshot::SongFacetRow {
                    id: format!("{song}|{facet}|{value}"),
                    song: raw.songs.iter().position(|s| s.id == *song).unwrap_or_else(|| panic!("{song} が無い")) as u32,
                    facet: (*facet).into(),
                    value: (*value).into(),
                    ..Default::default()
                })
                .collect();
            for s in raw.songs.iter_mut() {
                s.bpm = match s.id.as_str() {
                    _ if rows.is_empty() => None,
                    "ml_union" => Some(r#"[{"bpm":172}]"#.into()),
                    "cg_snow_wings" => Some(r#"[{"bpm":160},{"bpm":182}]"#.into()),
                    "ml_flyers" => Some(r#"[{"min":130,"max":172}]"#.into()),
                    _ => None,
                };
            }
            crate::domain::snapshot_build::build(raw)
        })
    }

    const FACETS: &[(&str, &str, &str)] = &[
        ("ml_union", "game", "ミリシタ"),
        ("ml_union", "game_attr", "ミリシタ 全タイプ"),
        ("ml_union", "anniversary", "ミリシタ 1周年"),
        ("ml_flyers", "anniversary", "ミリシタ 2周年"),
        ("ml_flyers", "game", "ミリシタ"),
        ("ml_brand_new_theater", "game", "ミリシタ"),
        ("ml_brand_new_theater", "theme", "ミリシタ テーマソング"),
        ("gakuen_標", "theme", "学マス 初星学園の校歌"),
        ("cg_everafter", "anniversary", "デレステ 10周年"),
        ("cg_beyond_the_starlight", "anniversary", "デレステ 1周年"),
        ("cg_tulip", "game", "デレステ"),
        ("cg_tulip", "game_attr", "デレステ クール"),
        ("cg_tulip", "game_event", "デレステ LIVE Groove「Tulip」"),
        ("cg_snow_wings", "game", "デレステ"),
        ("cg_star", "anime", "デレアニ OP"),
        ("765as_ready", "anime", "アニマス OP"),
        ("765as_change", "anime", "アニマス OP"),
        ("765as_私はアイドル", "anime", "アニマス 挿入歌"),
        ("cg_夢をのぞいたら", "project", "第8回シンデレラガール総選挙"),
        ("cg_were_the_friends", "project", "第3回シンデレラガール総選挙"),
        ("ml_クルリウタ", "project", "THE@TER CHALLENGE!!（投票企画）"),
        ("765as_赤いスイートピー", "original", "松田聖子"),
        ("sidem_幻想のutopia", "media", "朗読劇『超常事変〜対立スル正義〜』 主題歌"),
        ("ml_union", "genre", "ロック"),
        ("cg_tulip", "genre", "ダンス"),
        ("cg_star", "genre", "ロック"),
        ("ml_flyers", "subject", "青春"),
        ("765as_夏のbang", "subject", "夏"),
    ];

    /// 項目の行がある DB で文を読み、(札, 当たった曲の id) を返す。
    fn find(text: &str) -> (Vec<String>, Vec<String>) {
        let snap = with_facets(FACETS);
        let s = parse_song_sentence(snap, text, &[], TODAY);
        assert!(s.query.words.is_empty(), "{text}: 語が残った {:?}", s.query.words);
        let mut ids: Vec<String> = song_search(snap, &s.query, &SongSearchContext::default())
            .iter()
            .map(|h| snap.songs[h.song as usize].id.clone())
            .collect();
        ids.sort_unstable();
        (chips(&s), ids)
    }

    #[test]
    fn facet_words_find_songs_by_their_rows() {
        // (文, 札, 当たる曲)。
        let cases: [(&str, &[&str], &[&str]); 22] = [
            ("OP", &["アニメ OP"], &["765as_change", "765as_ready", "cg_star"]),
            ("デレステのグルーヴ曲", &["ゲーム デレステ", "イベント LIVE Groove"], &["cg_tulip"]),
            ("ミリシタ 周年曲", &["ゲーム ミリシタ", "周年曲"], &["ml_flyers", "ml_union"]),
            ("ミリシタの1周年の曲", &["ゲーム ミリシタ", "記念 1周年"], &["ml_union"]),
            ("1周年曲", &["記念 1周年"], &["cg_beyond_the_starlight", "ml_union"]),
            ("ミリオンの周年曲", &["ブランド ミリオン", "周年曲"], &["ml_flyers", "ml_union"]),
            ("ミリシタのテーマソング", &["ゲーム ミリシタ", "テーマソング"], &["ml_brand_new_theater"]),
            ("デレステのイベント曲", &["ゲーム デレステ", "イベント曲"], &["cg_tulip"]),
            ("デレステのクール曲", &["ゲーム デレステ", "タイプ クール"], &["cg_tulip"]),
            ("アニメのOP", &["アニメ OP"], &["765as_change", "765as_ready", "cg_star"]),
            ("アニマスのOP", &["アニメ アニマス", "アニメ OP"], &["765as_change", "765as_ready"]),
            ("アニマス 主題歌", &["アニメ アニマス", "アニメ 主題歌"], &["765as_change", "765as_ready"]),
            ("アニメの挿入歌", &["アニメ 挿入歌"], &["765as_私はアイドル"]),
            ("総選挙の曲", &["企画 総選挙"], &["cg_were_the_friends", "cg_夢をのぞいたら"]),
            ("第8回総選挙", &["企画 第8回", "企画 総選挙"], &["cg_夢をのぞいたら"]),
            ("投票で選ばれた曲", &["企画 投票"], &["ml_クルリウタ"]),
            ("デレステのLIVE Groove", &["ゲーム デレステ", "イベント LIVE Groove"], &["cg_tulip"]),
            ("松田聖子のカバー", &["原曲 松田聖子", "曲タイプ カバー"], &["765as_赤いスイートピー"]),
            ("朗読劇の主題歌", &["作品 朗読劇", "作品 主題歌"], &["sidem_幻想のutopia"]),
            ("BPM180以上の曲", &["BPM 180以上"], &["cg_snow_wings"]),
            ("BPM170〜175", &["BPM 170〜175"], &["ml_flyers", "ml_union"]),
            ("デレステ BPM160", &["ゲーム デレステ", "BPM 160"], &["cg_snow_wings"]),
        ];
        for (text, want_chips, want) in cases {
            let (got_chips, got) = find(text);
            assert_eq!(got_chips, want_chips, "{text}");
            assert_eq!(got, want, "{text}");
        }
    }

    #[test]
    fn moods_genres_and_subjects_are_read_from_a_sentence() {
        let cases: [(&str, &[&str], &[&str]); 5] = [
            ("ロックな曲", &["ジャンル ロック"], &["cg_star", "ml_union"]),
            ("ミリオンのロックナンバー", &["ブランド ミリオン", "ジャンル ロック"], &["ml_union"]),
            ("ミリシタのロック", &["ゲーム ミリシタ", "ジャンル ロック"], &["ml_union"]),
            ("ダンス曲", &["ジャンル ダンス"], &["cg_tulip"]),
            ("青春ソングのロック", &["季節・題材 青春", "ジャンル ロック"], &[]),
        ];
        for (text, want_chips, want) in cases {
            let (got_chips, got) = find(text);
            assert_eq!(got_chips, want_chips, "{text}");
            assert_eq!(got, want, "{text}");
        }
        // 季節・題材は、行のある曲と、曲名にその言葉がある曲の両方。
        let snap = with_facets(FACETS);
        for (text, chip, row, word) in [
            ("青春の曲", "季節・題材 青春", "ml_flyers", "青春"),
            ("青春っぽい歌", "季節・題材 青春", "ml_flyers", "青春"),
            ("桜の曲", "季節・題材 桜", "", "桜"),
        ] {
            let (got_chips, got) = find(text);
            assert_eq!(got_chips, [chip], "{text}");
            let titled = |id: &String| snap.song(id).is_some_and(|s| s.title.contains(word));
            assert!(got.iter().any(titled), "{text}: {got:?}");
            assert!(got.iter().all(|id| titled(id) || id == row), "{text}: {got:?}");
            assert!(row.is_empty() || got.iter().any(|id| id == row), "{text}: {got:?}");
        }
        assert_eq!(find("冬のロック").0, ["季節・題材 冬", "ジャンル ロック"]);
    }

    #[test]
    fn moods_come_from_tags_given_by_two_or_more_people() {
        use crate::domain::song_topics::{needed_tag_ids, SongTagVotes};
        let snap = with_facets(FACETS);
        let search = |text: &str, votes: Option<&[(&str, &str, i64)]>| -> Vec<String> {
            let q = parse_song_sentence(snap, text, &[], TODAY).query;
            assert!(q.words.is_empty(), "{text}: {:?}", q.words);
            let ctx = SongSearchContext {
                tag_votes: votes.map(|v| {
                    v.iter()
                        .map(|(tag, song, votes)| SongTagVotes { tag_id: (*tag).into(), song_id: (*song).into(), votes: *votes })
                        .collect()
                }),
                ..SongSearchContext::default()
            };
            let mut ids: Vec<String> =
                song_search(snap, &q, &ctx).iter().map(|h| snap.songs[h.song as usize].id.clone()).collect();
            ids.sort_unstable();
            ids
        };
        let (fresh, bright, rock) = ("tag_54i944KE44GL", "tag_5piO44KL44GE", "tag_44Ot44OD44Kv");
        let votes: &[(&str, &str, i64)] =
            &[(fresh, "ml_union", 3), (fresh, "ml_flyers", 1), (fresh, "cg_star", 2), (bright, "cg_star", 2), (rock, "ml_flyers", 2)];
        assert_eq!(chips(&parse_song_sentence(snap, "爽やかな曲", &[], TODAY)), ["雰囲気 爽やか"]);
        assert_eq!(search("爽やかな曲", Some(votes)), ["cg_star", "ml_union"], "1 人だけの曲は出さない");
        assert_eq!(search("明るくて爽やかな曲", Some(votes)), ["cg_star"], "両方に当たる曲");
        // ジャンルは、出どころのある行とタグのどちらでも当たる。
        assert_eq!(search("ロックな曲", Some(votes)), ["cg_star", "ml_flyers", "ml_union"]);
        assert_eq!(search("爽やかなロック", Some(votes)), ["cg_star", "ml_union"]);
        // タグを引けないとき: 行だけで当てる。行も無い雰囲気は絞らない (空の一覧にしない)。
        assert_eq!(search("ロックな曲", None), ["cg_star", "ml_union"]);
        assert_eq!(search("爽やかな曲", None).len(), count(&SongSearchQuery::default()));
        // OS に聞くタグ。
        let q = parse_song_sentence(snap, "爽やかなロック", &[], TODAY).query;
        assert_eq!(needed_tag_ids(&q), [fresh, rock]);
    }

    #[test]
    fn topic_words_inside_names_are_left_alone() {
        let snap = with_facets(FACETS);
        let read = |t: &str| parse_song_sentence(snap, t, &[], TODAY).query;
        for text in ["春香の曲", "夏葉の曲", "七海の曲", "桜守歌織の曲", "夏のBang", "クリスマスのライブで歌われた曲", "ハウス"] {
            assert!(read(text).facets.is_empty(), "{text}: {:?}", read(text).facets);
        }
        // 値の言い方だけを打ったら、その語が曲名に付く曲と、それを題材にした曲の両方。
        let q = read("青春");
        assert!(q.facets.is_empty());
        let hits = song_search(snap, &q, &SongSearchContext::default());
        let titles: Vec<&str> = hits.iter().map(|h| snap.songs[h.song as usize].title.as_str()).collect();
        assert!(titles.contains(&"Flyers!!!") && titles.iter().any(|t| t.contains("青春")), "{titles:?}");
    }

    #[test]
    fn a_role_name_is_found_next_to_titles_with_the_same_word() {
        let snap = with_facets(FACETS);
        let titles = |text: &str| -> Vec<&str> {
            let q = parse_song_sentence(snap, text, &[], TODAY).query;
            let hits = song_search(snap, &q, &SongSearchContext::default());
            assert!(hits.iter().all(|h| !h.near), "{text}");
            hits.iter().map(|h| snap.songs[h.song as usize].title.as_str()).collect()
        };
        // 曲名に「校歌」と付く曲と、校歌の曲の両方。
        let got = titles("校歌");
        assert!(got.contains(&"標") && got.contains(&"聖ミリオン女学園校歌"), "{got:?}");
        assert_eq!(titles("学マスの校歌"), ["標"]);
        // 役目の名前の一部では当てない (「ソング」で全部のテーマソングを出さない)。
        assert!(!titles("ソング").contains(&"Brand New Theater!"));
    }

    #[test]
    fn facet_words_inside_names_are_left_alone() {
        let snap = with_facets(FACETS);
        let read = |t: &str| parse_song_sentence(snap, t, &[], TODAY).query.facets;
        assert!(read("アニメロサマーライブで歌った曲").is_empty());
        assert!(read("ミリオン アニメシリーズ").is_empty());
        assert!(read("10周年ライブで歌った曲").is_empty(), "ライブのこと");
        assert!(read("クールな曲").is_empty(), "曲調のこと");
        assert!(read("STOP").is_empty());
        // 外した札の言葉は拾わない。
        let s = parse_song_sentence(snap, "アニメのOP", &["text:facet:anime:OP".into()], TODAY);
        assert_eq!(chips(&s), ["アニメの曲"]);
    }

    #[test]
    fn numbers_in_a_sentence_become_ranges() {
        let snap = with_facets(FACETS);
        let read = |t: &str| parse_song_sentence(snap, t, &[], TODAY);
        assert_eq!(chips(&read("ミリオンの3人曲")), ["ブランド ミリオン", "歌唱人数 3人"]);
        assert_eq!(chips(&read("シャニマスのデュエット曲")), ["ブランド シャイニーカラーズ", "歌唱人数 2人"]);
        assert_eq!(chips(&read("まだ歌われていない曲")), ["披露 なし"]);
        assert_eq!(chips(&read("50回以上歌われた曲")), ["披露 50 回以上"]);
        assert_eq!(chips(&read("2020年以降のソロ曲")), ["リリース 2020〜", "曲タイプ ソロ"]);
        let q = read("2018年から2020年の曲").query;
        assert_eq!(q.released, Some(DateRange { from: Some("2018".into()), to: Some("2020".into()) }));
        for text in ["シャニマスのデュエット曲", "まだ歌われていない曲", "50回以上歌われた曲"] {
            let n = song_search(snap, &read(text).query, &SongSearchContext::default()).len();
            assert!(n > 0 && n < snap.songs.len() / 2, "{text}: {n}");
        }
    }

    #[test]
    fn leftover_words_are_reported() {
        let s = read("千早のふわふわしたやつ");
        assert_eq!(chips(&s), ["歌唱 如月千早"]);
        assert_eq!(s.unmatched_words, ["ふわふわしたやつ"]);
    }

    #[test]
    fn ai_shape_resolves_names_and_keeps_missing_ones() {
        let ai = SongSearchAiShape {
            performers: vec!["如月千早".into(), "存在しない人".into()],
            venues: vec!["武道館".into()],
            ..SongSearchAiShape::default()
        };
        let s = song_sentence_from_ai(bundle_snapshot(), &ai, &[], &[]);
        let got: Vec<String> = s.chips.iter().map(|c| format!("{} {} {:?}", c.kind, c.name, c.detail)).collect();
        assert_eq!(got, ["歌唱 如月千早 None", "歌唱 存在しない人 Some(\"見つからない\")", "会場 日本武道館 None"]);
        assert_eq!(count(&s.query), 40);
    }

    #[test]
    fn view_merges_sheet_and_text() {
        let sheet = SongSearchQuery { song_types: vec![SongTypeFilter::Solo], ..SongSearchQuery::default() };
        let v = song_search_view(bundle_snapshot(), "千早の曲", &[], &sheet, None, TODAY);
        let labels: Vec<String> = v.chips.iter().map(|c| format!("{} {} {}", c.kind, c.name, c.from_text)).collect();
        assert_eq!(labels, ["歌唱 如月千早 true", "曲タイプ ソロ false"]);
        assert!(!v.needs_ai);
        assert_eq!(v.query.song_types, [SongTypeFilter::Solo]);
        let v = song_search_view(bundle_snapshot(), "千早のふわふわしたやつ", &[], &sheet, None, TODAY);
        assert!(v.needs_ai);
    }

    #[test]
    fn view_does_not_repeat_names_the_rules_already_picked() {
        // 規則が「千早」「武道館」を拾った文に、端末の AI が同じ名前を答えても札は 1 枚ずつ。
        let ai = SongSearchAiShape {
            singers: vec!["如月千早".into()],
            venues: vec!["日本武道館".into()],
            ..SongSearchAiShape::default()
        };
        let text = "千早が武道館で歌ったしみじみした曲";
        let rules = song_search_view(bundle_snapshot(), text, &[], &SongSearchQuery::default(), None, TODAY);
        let v = song_search_view(bundle_snapshot(), text, &[], &SongSearchQuery::default(), Some(&ai), TODAY);
        let labels: Vec<String> = v.chips.iter().map(|c| format!("{} {}", c.kind, c.name)).collect();
        assert_eq!(labels, ["歌唱 如月千早", "会場 日本武道館"]);
        assert_eq!(v.query.singers, rules.query.singers);
        assert_eq!(v.query.performed, rules.query.performed);
    }

    #[test]
    fn ai_collected_is_used_only_when_the_sentence_says_so() {
        let ai = SongSearchAiShape { collected: Some(false), ..SongSearchAiShape::default() };
        let none = SongSearchQuery::default();
        let v = song_search_view(bundle_snapshot(), "千早のしみじみした曲", &[], &none, Some(&ai), TODAY);
        assert!(v.chips.iter().all(|c| c.key != "ai:collected"));
        assert_eq!(v.query.mine.collected, None);
        let v = song_search_view(bundle_snapshot(), "千早のまだ現地で聴いてないしみじみした曲", &[], &none, Some(&ai), TODAY);
        assert_eq!(v.query.mine.collected, Some(false));
    }

    #[test]
    fn reading_a_sentence_is_fast_enough() {
        let snap = bundle_snapshot();
        let _ = parse_song_sentence(snap, "千早", &[], TODAY);
        let started = std::time::Instant::now();
        for text in ["千早が武道館で歌った曲", "去年の合同ライブで初披露された曲", "春香とやよいがドームで歌った全体曲"] {
            let _ = parse_song_sentence(snap, text, &[], TODAY);
        }
        let ms = started.elapsed().as_millis();
        // デバッグビルドでの目安。リリースビルドはこの 10 分の 1 程度。
        assert!(ms < 3000, "{ms}ms");
    }
}
