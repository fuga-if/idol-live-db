//! データの名前 (アイドル・声優・ユニット・曲・ライブ・公演・会場・衣装・作家など) を、表示する言語の表記に置き換える。
//!
//! 訳の表は `i18n/names/<言語>/<種類>.tsv` (検査は `tools/i18n/names.py`)。DB は日本語のままで、
//! スナップショットを組む直前の行だけを書き換える。だから画面ごとに訳を引く必要が無く、
//! 表に無い名前は日本語のまま出る。
//!
//! 元の表記が要る所のために、置き換えた行の原文を [`OriginalNames`] に残す:
//! - 検索。日本語の名前でも当たる ([`add_original_spellings`])
//! - Spotify などの外のサービスでの曲探し
//! - 編集画面。サーバーへ送るのは原文 (`SnapshotStore::original_name`)
//!
//! ⚠️ 作家 (`creators`) と曲のクレジット欄はここでは触らない。クレジットの文字列から人を引き当てる鍵なので、
//! 片方だけ変えると結び付きが切れる。画面に出す直前に [`display_name`] を通す。

use crate::domain::credit_names::{canonical_credit_key, split_credits};
use crate::domain::display_language::{self, parse, DisplayLanguage, LanguageFiles, Table};
use crate::domain::display_language_tables::LANGUAGES;
use crate::domain::snapshot::Snapshot;
use crate::domain::snapshot_build::RawTables;
use std::collections::HashMap;
use std::sync::OnceLock;

/// 名前の種類。
#[derive(uniffi::Enum, Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum NameKind {
    Idol,
    Cast,
    Brand,
    Unit,
    Song,
    Event,
    Show,
    Venue,
    Costume,
    Creator,
    /// チケットの受付と券種の名前。
    Ticket,
    /// アイドルの一人称・ほかの人の呼び方と、その場面。
    Call,
    /// 名前ではない短い文。プロフィールの値・紹介文・記念日・事務員・曲とセトリの注記・髪型。
    Profile,
}

struct Tables {
    language: &'static LanguageFiles,
    /// 詰めて書いた人の名前 → 姓と名。
    splits: HashMap<&'static str, (&'static str, &'static str)>,
    idol: Table,
    cast: Table,
    brand: Table,
    unit: Table,
    song: Table,
    event: Table,
    show: Table,
    venue: Table,
    /// 公演の会場欄の生文字列・ホール・改名前の名前・都道府県。
    place: Table,
    costume: Table,
    ticket: Table,
    call: Table,
    profile: Table,
    creator: Table,
}

/// 表示言語の名前の表。使う言語の表だけを、最初に使うときに読む。
fn tables(language: DisplayLanguage) -> Option<&'static Tables> {
    static TABLES: [OnceLock<Tables>; LANGUAGES.len()] = [const { OnceLock::new() }; LANGUAGES.len()];
    let files = language.files()?;
    Some(TABLES[language.index()?].get_or_init(|| Tables::new(files)))
}

impl Tables {
    fn new(language: &'static LanguageFiles) -> Self {
        let names = &language.names;
        let mut splits = HashMap::new();
        // 詰めて書く言語の人の名前は、表の空白で姓と名に分け、出すときは空白を取る。
        let mut people = |tsv: &'static str| -> Table {
            let mut table = parse(tsv);
            if language.joined_names {
                for to in table.values_mut() {
                    // ローマ字で書いた名前は空白を残す。
                    let split = to.split_once(' ').filter(|(f, g)| !f.ends_with(|c: char| c.is_ascii()) && !g.starts_with(|c: char| c.is_ascii()));
                    if let Some((family, given)) = split {
                        *to = Box::leak(format!("{family}{given}").into_boxed_str());
                        splits.insert(*to, (family, given));
                    }
                }
            }
            table
        };
        let (idol, cast, creator) = (people(names.idol), people(names.cast), people(names.creator));
        Tables {
            language,
            splits,
            idol,
            cast,
            creator,
            brand: parse(names.brand),
            unit: parse(names.unit),
            song: parse(names.song),
            event: parse(names.event),
            show: parse(names.show),
            venue: parse(names.venue),
            place: parse(names.place),
            costume: parse(names.costume),
            ticket: parse(names.ticket),
            call: parse(names.call),
            profile: parse(names.profile),
        }
    }

    /// 訳した人の名前を、名字と名前に分ける。
    fn name_parts(&self, name: &str) -> NameParts {
        let split = if let Some(&split) = self.splits.get(name) {
            Some(split)
        } else if self.language.given_first {
            name.rsplit_once(' ').map(|(given, family)| (family, given))
        } else {
            name.split_once(' ')
        };
        let (family_name, given_name) = match split {
            Some((family, given)) => (Some(family.to_string()), given.to_string()),
            None => (None, name.to_string()),
        };
        NameParts { name: name.to_string(), family_name, given_name }
    }

    fn of(&self, kind: NameKind) -> &Table {
        match kind {
            NameKind::Idol => &self.idol,
            NameKind::Cast => &self.cast,
            NameKind::Brand => &self.brand,
            NameKind::Unit => &self.unit,
            NameKind::Song => &self.song,
            NameKind::Event => &self.event,
            NameKind::Show => &self.show,
            NameKind::Venue => &self.venue,
            NameKind::Costume => &self.costume,
            NameKind::Ticket => &self.ticket,
            NameKind::Call => &self.call,
            NameKind::Profile => &self.profile,
            NameKind::Creator => &self.creator,
        }
    }

    /// 会場の表記 (会場マスタの名前か、公演の会場欄の生文字列)。
    fn place(&self, name: &str) -> Option<&'static str> {
        self.venue.get(name).or_else(|| self.place.get(name)).copied()
    }

    /// ユニット名の欄。複数のユニットをつないで書いた行 (「W＆神速一魂」「アンティーカ、シーズ」) は、
    /// 知っている名前だけを置き換え、読点も表示言語の区切りにする (名前の中に読点があるユニットは、表に訳がある)。
    fn unit_label(&self, name: &str) -> Option<String> {
        if let Some(to) = self.unit.get(name) {
            return Some(to.to_string());
        }
        let to = localize_punctuation(self.language, self.singers(name));
        (to != name).then_some(to)
    }

    /// 歌唱者の表記 (「ユニット名（A、B）」「A・B」)。知っている名前だけを置き換え、区切りはそのまま残す。
    /// 作家 1 人の表記。所属つき (「BNEI(佐藤貴文)」) は人の名前だけを置き換える。
    fn credit(&self, name: &str) -> String {
        if let Some(to) = self.creator.get(name) {
            return to.to_string();
        }
        let person = canonical_credit_key(name);
        match self.creator.get(person.as_str()) {
            Some(to) if name.contains(&person) => name.replace(&person, to),
            Some(to) => to.to_string(),
            None => name.to_string(),
        }
    }

    fn singers(&self, label: &str) -> String {
        let known = |name: &str| {
            self.unit.get(name).or_else(|| self.idol.get(name)).or_else(|| self.cast.get(name)).copied()
        };
        if let Some(to) = known(label) {
            return to.to_string();
        }
        // 中黒は名前の一部のことがある (「キャシー・グラハム」) ので、まずそれ以外の区切りで割って引く。
        split_keeping(label, &['（', '）', '(', ')', '、', '，', ',', '/', '／', '&', '＆', '×'])
            .into_iter()
            .map(|part| match known(part.trim()) {
                Some(to) => part.replace(part.trim(), to),
                None => split_keeping(part, &['・'])
                    .into_iter()
                    .map(|p| match known(p.trim()) {
                        Some(to) => p.replace(p.trim(), to),
                        None => p.to_string(),
                    })
                    .collect(),
            })
            .collect()
    }
}

/// 区切りの文字も 1 つの切れとして残したまま割る。
fn split_keeping<'a>(text: &'a str, separators: &[char]) -> Vec<&'a str> {
    let mut out = Vec::new();
    let mut start = 0;
    for (i, c) in text.char_indices().filter(|(_, c)| separators.contains(c)) {
        if start < i {
            out.push(&text[start..i]);
        }
        out.push(&text[i..i + c.len_utf8()]);
        start = i + c.len_utf8();
    }
    if start < text.len() {
        out.push(&text[start..]);
    }
    out
}

/// 置き換えた行の原文 (行の id → DB の表記)。置き換えていない行は入らない。
#[derive(Debug, Default, Clone)]
pub struct OriginalNames {
    /// 置き換えた先の言語。置き換えていなければ `None`。
    language: Option<DisplayLanguage>,
    by_kind: HashMap<NameKind, HashMap<String, String>>,
    /// 曲の id → `songs.unit_name` / `songs.singer_label` の原文。
    song_unit: HashMap<String, String>,
    song_singers: HashMap<String, String>,
    /// セトリの行の id → `setlist_items.unit_name` の原文。
    item_unit: HashMap<String, String>,
    /// 公演の id → 会場欄の原文。
    show_venue: HashMap<String, String>,
}

impl OriginalNames {
    pub fn get(&self, kind: NameKind, id: &str) -> Option<&str> {
        self.by_kind.get(&kind)?.get(id).map(String::as_str)
    }

    pub fn song_unit(&self, song_id: &str) -> Option<&str> {
        self.song_unit.get(song_id).map(String::as_str)
    }

    pub fn song_singers(&self, song_id: &str) -> Option<&str> {
        self.song_singers.get(song_id).map(String::as_str)
    }

    pub fn item_unit(&self, item_id: &str) -> Option<&str> {
        self.item_unit.get(item_id).map(String::as_str)
    }

    pub fn show_venue(&self, show_id: &str) -> Option<&str> {
        self.show_venue.get(show_id).map(String::as_str)
    }

    /// 表で置き換え、原文を残す。
    fn swap(&mut self, tables: &Tables, kind: NameKind, id: &str, name: &mut String) -> Option<String> {
        let to = tables.of(kind).get(name.as_str())?;
        let original = std::mem::replace(name, to.to_string());
        self.by_kind.entry(kind).or_default().insert(id.to_string(), original.clone());
        Some(original)
    }
}

/// 名前を置き換え、原文を返す。訳の表が無い言語 (日本語を含む) では何もしない。
pub fn translate_names(raw: &mut RawTables, language: &str) -> OriginalNames {
    let mut originals = OriginalNames::default();
    let language = DisplayLanguage::from_tag(language);
    let Some(t) = tables(language) else { return originals };
    originals.language = Some(language);

    for idol in &mut raw.idols {
        let Some(original) = originals.swap(t, NameKind::Idol, &idol.id, &mut idol.name) else { continue };
        let parts = t.name_parts(&idol.name);
        // アイコンの丸に入れる短い名前。日本語のあだ名は訳が無いので外し、名前だけにする。
        idol.nickname = None;
        idol.family_name = parts.family_name;
        idol.given_name = Some(parts.given_name);
        push_line(&mut idol.aliases, &original);
    }
    for actor in &mut raw.idol_voice_actors {
        replace(&t.cast, &mut actor.name);
    }
    for (_, _, performer) in &mut raw.show_cast_performers {
        replace(&t.cast, performer);
    }
    for brand in &mut raw.brands {
        replace(&t.brand, &mut brand.name);
        replace(&t.brand, &mut brand.short_name);
    }
    for unit in &mut raw.units {
        if let Some(original) = originals.swap(t, NameKind::Unit, &unit.id, &mut unit.name) {
            push_line(&mut unit.name_alt, &original);
        }
    }
    for song in &mut raw.songs {
        originals.swap(t, NameKind::Song, &song.id, &mut song.title);
        // 曲と披露は、ユニットを表記の文字列で持っている。ユニットの表と同じ訳にそろえる。
        if let Some(to) = song.unit_name.as_deref().and_then(|n| t.unit_label(n)) {
            let original = song.unit_name.replace(to).unwrap_or_default();
            originals.song_unit.insert(song.id.clone(), original);
        }
        if let Some(label) = &song.singer_label {
            let to = t.singers(label);
            if to != *label {
                let original = song.singer_label.replace(to).unwrap_or_default();
                originals.song_singers.insert(song.id.clone(), original);
            }
        }
    }
    for item in &mut raw.setlist_items {
        if let Some(to) = item.unit_name.as_deref().and_then(|n| t.unit_label(n)) {
            let original = item.unit_name.replace(to).unwrap_or_default();
            originals.item_unit.insert(item.id.clone(), original);
        }
    }
    for event in &mut raw.events {
        originals.swap(t, NameKind::Event, &event.id, &mut event.name);
    }
    for show in &mut raw.shows {
        // 公演名がライブ名そのもののこともあるので、公演の表に無ければライブの表を見る。
        if originals.swap(t, NameKind::Show, &show.id, &mut show.name).is_none() {
            if let Some(to) = t.event.get(show.name.as_str()) {
                let original = std::mem::replace(&mut show.name, to.to_string());
                originals.by_kind.entry(NameKind::Show).or_default().insert(show.id.clone(), original);
            }
        }
        if let Some(to) = show.venue.as_deref().and_then(|v| t.place(v)) {
            let original = show.venue.replace(to.to_string()).unwrap_or_default();
            originals.show_venue.insert(show.id.clone(), original);
        }
        translate_place(t, &mut show.hall);
    }
    for venue in &mut raw.venues {
        if let Some(original) = originals.swap(t, NameKind::Venue, &venue.id, &mut venue.name) {
            push_line(&mut venue.aliases, &original);
        }
        translate_place(t, &mut venue.prefecture);
    }
    for name in raw.venue_names.iter_mut().map(|v| &mut v.name).chain(raw.venue_halls.iter_mut().map(|h| &mut h.name)) {
        if let Some(to) = t.place(name) {
            *name = to.to_string();
        }
    }
    for costume in &mut raw.costumes {
        originals.swap(t, NameKind::Costume, &costume.id, &mut costume.name);
    }
    for sale in &mut raw.ticket_sales {
        originals.swap(t, NameKind::Ticket, &sale.id, &mut sale.name);
    }
    // 画面に出すだけの文。出身地・星座・血液型・髪型は、同じ値のアイドルを引く鍵なので原文のまま持ち、出すときに訳す。
    let texts = raw.idols.iter_mut().flat_map(|i| [&mut i.hobbies, &mut i.talents, &mut i.description])
        .chain(raw.songs.iter_mut().flat_map(|s| [&mut s.note, &mut s.first_appearance_note]))
        .chain(raw.setlist_items.iter_mut().map(|i| &mut i.notes))
        .chain(raw.staff.iter_mut().map(|s| &mut s.role));
    for text in texts.flatten() {
        replace(&t.profile, text);
    }
    for text in raw.anniversaries.iter_mut().map(|a| &mut a.label).chain(raw.staff.iter_mut().map(|s| &mut s.name)) {
        replace(&t.profile, text);
    }
    originals
}

fn translate_place(tables: &Tables, name: &mut Option<String>) {
    if let Some(to) = name.as_deref().and_then(|n| tables.place(n)) {
        *name = Some(to.to_string());
    }
}

/// 曲・ライブ・公演の会場欄の検索に、原文の綴りを足す (アイドル・ユニット・会場は別名の列に入っている)。
pub fn add_original_spellings(snap: &mut Snapshot, originals: OriginalNames) {
    for (song, index) in snap.songs.iter().zip(&mut snap.song_search) {
        if let Some(original) = originals.get(NameKind::Song, &song.id) {
            index.add(original);
        }
    }
    for (idol, index) in snap.idols.iter().zip(&mut snap.idol_search) {
        if let Some(original) = originals.get(NameKind::Idol, &idol.id) {
            index.add(original);
        }
    }
    for (event, index) in snap.events.iter().zip(&mut snap.event_search) {
        if let Some(original) = originals.get(NameKind::Event, &event.id) {
            index.add(original);
        }
    }
    for (show, index) in snap.shows.iter().zip(&mut snap.show_venue_search) {
        if let Some(original) = originals.show_venue(&show.id) {
            index.add(original);
        }
    }
    // 作家は原文のまま持つ (曲の欄から人を引く鍵なので)。訳した名前でも引けるよう、綴りにだけ足す。
    if let Some(t) = originals.language.and_then(tables) {
        for (creator, spellings) in snap.creators.iter().zip(&mut snap.creator_spellings) {
            if let Some(to) = t.creator.get(creator.name.as_str()) {
                spellings.push(to.to_string());
            }
        }
    }
    snap.original_names = originals;
}

/// アプリが DB から直に読んだ名前を、表示言語の表記にする (スナップショットを通らない所のため)。
pub fn display_name(kind: NameKind, name: &str) -> String {
    let found = tables(display_language::current()).and_then(|t| match kind {
        NameKind::Show => t.show.get(name).or_else(|| t.event.get(name)).copied(),
        NameKind::Venue => t.place(name),
        NameKind::Creator => return Some(t.credit(name)),
        NameKind::Unit => return t.unit_label(name),
        _ => t.of(kind).get(name).copied(),
    }
    .map(str::to_string));
    found.unwrap_or_else(|| name.to_string())
}

/// プロフィールの値 (出身地・趣味など) を、表示言語の表記にする。
pub fn display_profile(value: &str) -> String {
    display_name(NameKind::Profile, value)
}

/// 呼び方・一人称・その場面を、表示言語の表記にする。
pub fn display_call(value: String) -> String {
    display_name(NameKind::Call, &value)
}

/// クレジットの欄 (`songs.composer` など。複数人のこともある) を、表示言語の表記にする。
pub fn display_credits(field: &str) -> String {
    match tables(display_language::current()) {
        None => field.to_string(),
        Some(t) => split_credits(field).iter().map(|name| t.credit(name)).collect::<Vec<_>>().join(", "),
    }
}

/// 日本語の読点と全角の括弧を、表示言語の約物にする (中国語はそのまま使う)。
pub fn display_punctuation(text: String) -> String {
    match display_language::current().files() {
        Some(language) => localize_punctuation(language, text),
        None => text,
    }
}

fn localize_punctuation(language: &LanguageFiles, text: String) -> String {
    if language.cjk_punctuation {
        return text;
    }
    text.replace(" 、", "、").replace("、", ", ").replace('（', " (").replace('）', ")").replace("  ", " ")
}

/// 歌唱者の表記 (`songs.singer_label`) を、表示言語の表記にする。
pub fn display_singers(label: &str) -> String {
    tables(display_language::current()).map_or_else(|| label.to_string(), |t| t.singers(label))
}

/// 名字と名前。
#[derive(uniffi::Record, Clone, Debug, PartialEq, Eq)]
pub struct NameParts {
    pub name: String,
    pub family_name: Option<String>,
    pub given_name: String,
}

/// DB から直に読んだアイドルの名前。訳が無ければ (日本語で出すなら) `None` で、行の値をそのまま使う。
pub fn idol_name_parts(name: &str) -> Option<NameParts> {
    let t = tables(display_language::current())?;
    t.idol.get(name).map(|to| t.name_parts(to))
}

fn replace(table: &Table, name: &mut String) {
    if let Some(&to) = table.get(name.as_str()) {
        *name = to.to_string();
    }
}

/// 改行区切りの別名に足す。
fn push_line(aliases: &mut Option<String>, value: &str) {
    match aliases {
        Some(lines) if !lines.is_empty() => {
            lines.push('\n');
            lines.push_str(value);
        }
        _ => *aliases = Some(value.to_string()),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::domain::snapshot_build;
    use crate::outbound::sqlite_loader::load_raw_tables;
    use crate::test_support::bundle_path;

    #[test]
    fn 韓国語ではアイドルとユニットと声優の名前が置き換わる() {
        let mut raw = load_raw_tables(bundle_path()).unwrap();
        translate_names(&mut raw, "ko-KR");
        let snap = snapshot_build::build(raw);
        let kogane = &snap.idols[snap.idol_index_by_id["sc_月岡恋鐘"] as usize];
        assert_eq!(kogane.name, "츠키오카 코가네");
        assert_eq!(kogane.short_name(), "코가네");
        assert!(kogane.aliases.as_deref().unwrap().lines().any(|a| a == "月岡恋鐘"));
        let antica = snap.units.iter().find(|u| u.name == "안티카").expect("アンティーカ");
        assert!(antica.name_alt.as_deref().unwrap().contains("アンティーカ"));
        assert!(snap.idol_voice_actors.iter().any(|a| a.name == "이소베 카린"));
        assert!(snap.songs.iter().any(|s| s.unit_name.as_deref() == Some("안티카")));
        assert!(snap.brands.iter().any(|b| b.short_name == "샤이니 컬러즈"));
    }

    fn korean() -> Snapshot {
        let mut raw = load_raw_tables(bundle_path()).unwrap();
        let originals = translate_names(&mut raw, "ko");
        let mut snap = snapshot_build::build(raw);
        add_original_spellings(&mut snap, originals);
        snap
    }

    #[test]
    fn 韓国語で出した曲とライブは日本語の名前でも見つかる() {
        let snap = korean();
        let find = |index: &[crate::domain::text_search_index::TextSearchIndex], word: &str| {
            let needle = crate::domain::text_search_index::prepare_needle(word);
            index.iter().filter(|i| i.matches(&needle)).count()
        };
        assert!(snap.songs.iter().any(|s| s.title == "바벨 시티 그레이스"));
        assert_eq!(find(&snap.song_search, "バベルシティ・グレイス"), 1);
        assert_eq!(find(&snap.song_search, "바벨 시티 그레이스"), 1);
        assert!(find(&snap.show_venue_search, "日本武道館") > 0);
        assert!(find(&snap.show_venue_search, "일본 무도관") > 0);
    }

    #[test]
    fn 原文は行のidで引ける() {
        let raw = load_raw_tables(bundle_path()).unwrap();
        let snap = korean();
        for (before, after) in raw.songs.iter().zip(&snap.songs) {
            let title = snap.original_names.get(NameKind::Song, &after.id).unwrap_or(&after.title);
            assert_eq!(title, before.title);
            let unit = snap.original_names.song_unit(&after.id).or(after.unit_name.as_deref());
            assert_eq!(unit, before.unit_name.as_deref());
            let singers = snap.original_names.song_singers(&after.id).or(after.singer_label.as_deref());
            assert_eq!(singers, before.singer_label.as_deref());
        }
        for (before, after) in raw.shows.iter().zip(&snap.shows) {
            assert_eq!(snap.original_names.get(NameKind::Show, &after.id).unwrap_or(&after.name), before.name);
        }
    }

    #[test]
    fn 歌唱者の表記は知っている名前だけ置き換える() {
        let t = tables(DisplayLanguage::from_tag("ko")).unwrap();
        assert_eq!(t.singers("月岡恋鐘、だれか"), "츠키오카 코가네、だれか");
        assert_eq!(t.singers("アンティーカ（月岡恋鐘、田中摩美々）"), "안티카（츠키오카 코가네、타나카 마미미）");
    }

    /// 2 組で歌った行 (「アンティーカ、シーズ」) の読点が、韓国語のセトリに残っていた。
    #[test]
    fn 並べて書いたユニット名の読点は表示言語の区切りになる() {
        let t = tables(DisplayLanguage::from_tag("ko")).unwrap();
        let seas = t.unit_label("シーズ").unwrap();
        assert_eq!(t.unit_label("アンティーカ、シーズ").unwrap(), format!("안티카, {seas}"));
        // 綴りが変わらない名前だけの並びと、読点の前に空白がある行。
        assert_eq!(t.unit_label("FRAME、F-LAGS").as_deref(), Some("FRAME, F-LAGS"));
        assert_eq!(t.unit_label("FRAME 、F-LAGS").as_deref(), Some("FRAME, F-LAGS"));
        assert_eq!(t.unit_label("FRAME"), None);
        // 中国語は同じ読点を使う。
        let zh = tables(DisplayLanguage::from_tag("zh-Hans")).unwrap();
        assert!(zh.unit_label("アンティーカ、シーズ").unwrap().contains('、'));
    }

    #[test]
    fn 韓国語のセトリのユニット名に日本語の読点が残らない() {
        let has_comma = |name: Option<&str>| name.is_some_and(|n| n.contains('、'));
        // 日本語の行は読点で並べている。
        let raw = load_raw_tables(bundle_path()).unwrap();
        assert!(raw.setlist_items.iter().any(|i| has_comma(i.unit_name.as_deref())));
        assert!(raw.songs.iter().any(|s| has_comma(s.unit_name.as_deref())));
        let snap = korean();
        assert!(!snap.setlist_items.iter().any(|i| has_comma(i.unit_name.as_deref())));
        assert!(!snap.songs.iter().any(|s| has_comma(s.unit_name.as_deref())));
    }

    #[test]
    fn 姓と名の順と詰め方は言語の性質で決まる() {
        let parts = |given_first, joined_names, idol: &'static str, name: &str| {
            let ko = &LANGUAGES[0];
            let empty = "";
            let names = crate::domain::display_language::NameFiles {
                idol, cast: empty, brand: empty, unit: empty, song: empty, event: empty, show: empty,
                venue: empty, place: empty, creator: empty, costume: empty, ticket: empty, call: empty, profile: empty,
            };
            let files = Box::leak(Box::new(LanguageFiles { tag: "xx", given_first, joined_names, cjk_punctuation: false, core: ko.core, names }));
            let t = Tables::new(files);
            let p = t.name_parts(t.idol[name]);
            (p.name, p.family_name.unwrap(), p.given_name)
        };
        let own = |a: &str, b: &str, c: &str| (a.to_string(), b.to_string(), c.to_string());
        assert_eq!(parts(true, false, "ja\ten\n天海春香\tHaruka Amami", "天海春香"), own("Haruka Amami", "Amami", "Haruka"));
        assert_eq!(parts(false, true, "ja\tzh\n天海春香\t天海 春香", "天海春香"), own("天海春香", "天海", "春香"));
        assert_eq!(parts(false, true, "ja\tzh\nこだまさおり\tKodama Saori", "こだまさおり"), own("Kodama Saori", "Kodama", "Saori"));
    }

    #[test]
    fn 作家の名前は所属を残して置き換える() {
        use crate::domain::display_language::tests::in_korean;
        assert_eq!(display_credits("佐藤貴文、だれか"), "佐藤貴文、だれか");
        in_korean(|| {
            let sato = display_name(NameKind::Creator, "佐藤貴文");
            assert_ne!(sato, "佐藤貴文");
            assert_eq!(display_name(NameKind::Creator, "BNEI(佐藤貴文)"), format!("BNEI({sato})"));
            assert_eq!(display_credits("佐藤貴文、だれか"), format!("{sato}, だれか"));
            assert_eq!(display_punctuation("A、B（C）".into()), "A, B (C)");
        });
    }

    #[test]
    fn dbから直に読んだ名前も同じ表で置き換わる() {
        use crate::domain::display_language::tests::in_korean;
        assert_eq!(display_name(NameKind::Unit, "アンティーカ"), "アンティーカ");
        assert_eq!(idol_name_parts("月岡恋鐘"), None);
        in_korean(|| {
            assert_eq!(display_name(NameKind::Unit, "アンティーカ"), "안티카");
            let parts = idol_name_parts("月岡恋鐘").unwrap();
            assert_eq!((parts.family_name.as_deref(), parts.given_name.as_str()), (Some("츠키오카"), "코가네"));
        });
    }

    #[test]
    fn 日本語と訳の表が無い言語では変わらない() {
        let before = load_raw_tables(bundle_path()).unwrap();
        for language in ["ja", "xx", ""] {
            let mut raw = load_raw_tables(bundle_path()).unwrap();
            translate_names(&mut raw, language);
            assert!(raw.idols.iter().zip(&before.idols).all(|(a, b)| a.name == b.name && a.aliases == b.aliases));
            assert!(raw.units.iter().zip(&before.units).all(|(a, b)| a.name == b.name && a.name_alt == b.name_alt));
        }
    }
}
