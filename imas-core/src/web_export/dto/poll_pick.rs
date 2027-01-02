//! お題の候補ピッカーの索引 (`poll-pick/*.json`) の DTO。docs/WEB-POLLS.md「候補ピッカー」。

web_dto! {
    /// ピッカーの索引 1 本 (`poll-pick/<target>.json`)。お題の種類ごとに 1 本。
    ///
    /// **照合はブラウザ側の `row.f.includes(fold(query))` 1 行だけ** (検索索引 `SearchShard` と同じ)。
    /// 並びはコアが決めた順をそのまま保つ。ブランドで絞るお題 (`candidate_scope = brand`) は
    /// `b` で絞る (サーバは絞らない。アプリのピッカーと同じく選ぶ側で絞る)。
    #[derive(Eq)]
    pub struct PollPickIndex {
        pub schema_version: u32,
        /// API の target_type (`song` / `idol` / `unit` / `event` / `show`)。
        pub target: String,
        /// `f` のフィールドの区切り。
        pub sep: String,
        pub rows: Vec<PollPickRow>,
    }
}

web_dto! {
    /// 候補 1 件。
    #[derive(Eq)]
    pub struct PollPickRow {
        /// 生の id (API の entity_id にそのまま使う)。
        pub i: String,
        /// 表示名。
        pub n: String,
        /// 補助表記 (曲 = ユニット名 / アイドル・ユニット = ブランド名 / ライブ = 期間 / 公演 = 日付・ライブ名)。
        #[serde(default, skip_serializing_if = "Option::is_none")]
        pub s: Option<String>,
        /// ブランドの id。ブランドの無い候補は省く (ブランドで絞るお題には出ない)。
        #[serde(default, skip_serializing_if = "Option::is_none")]
        pub b: Option<String>,
        /// 畳み済みフィールドを `sep` で連結したもの。
        pub f: String,
    }
}

web_dto! {
    /// 披露 (公演 × 曲) のお題の 2 段目 (`poll-pick/performances.json`)。
    ///
    /// 1 段目で曲 (`poll-pick/song.json`) を選び、ここでその曲を歌った公演を選ぶ。
    /// `by_song[i]` は `song.json` の `rows[i]` の披露で、各要素は
    /// (`show.json` の `rows` の添字, 曲順)。並びは公演の新しい順。
    #[derive(Eq)]
    pub struct PollPickPerformances {
        pub schema_version: u32,
        pub by_song: Vec<Vec<(u32, u32)>>,
    }
}

web_dto! {
    /// ブランドの短い名前 (`poll-pick/brands.json`)。締切後の担当別の結果で区分の名前 (「ミリP」) に使う。
    #[derive(Eq)]
    pub struct PollPickBrands {
        pub schema_version: u32,
        pub brands: Vec<PollPickBrand>,
    }
}

web_dto! {
    #[derive(Eq)]
    pub struct PollPickBrand {
        pub brand_id: String,
        pub short_name: String,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        pub color: Option<String>,
    }
}

web_dto! {
    /// アイドルの判子の略称 (`poll-pick/idol-marks.json`)。お題のリンクの画像の表彰台に使う。
    #[derive(Eq)]
    pub struct PollIdolMarks {
        pub schema_version: u32,
        pub idols: Vec<PollIdolMark>,
    }
}

web_dto! {
    #[derive(Eq)]
    pub struct PollIdolMark {
        pub id: String,
        pub mark: String,
    }
}

web_dto! {
    /// お題のページで Web が使う決まった言葉 (`poll-pick/texts.json`)。アプリと同じ
    /// `domain::poll_comments::poll_comment_texts` から写す。Worker が静的アセットとして読む。
    #[derive(Eq)]
    pub struct PollWebTexts {
        pub schema_version: u32,
        /// コメントの節の見出し。
        pub comments_title: String,
        /// 通報が多くて隠したコメントの代わりに出す一行 (Web には本文が届かない)。
        pub comment_reported: String,
        pub comments_empty: String,
        /// 書く・通報するのはアプリから。
        pub comments_in_app: String,
    }
}

web_dto! {
    /// お題を作るページの選択肢と上限 (`poll-pick/create.json`)。アプリの作る画面と同じ
    /// コアの表 (種類の並び・カテゴリ・字数・選べるブランド) から写す。
    #[derive(Eq)]
    pub struct PollCreateForm {
        pub schema_version: u32,
        /// 1 人が 1 お題に入れられる票数 (案内の文に使う)。
        pub vote_limit: u32,
        /// 題の上限 (UTF-16 の単位。数え方はコアの wasm `poll_input_json`)。
        pub title_max: u32,
        pub description_max: u32,
        /// 募集期間の選択肢 (日)。
        pub days: Vec<u32>,
        pub default_days: u32,
        /// 指定候補の上限 (サーバの scope_entity_ids の上限)。
        pub manual_max: u32,
        /// 作る画面に並べる順。
        pub targets: Vec<PollCreateTarget>,
        /// 「ブランド限定」で選べるブランド (「その他」を除く)。
        pub scope_brands: Vec<PollCreateBrand>,
    }
}

web_dto! {
    #[derive(Eq)]
    pub struct PollCreateTarget {
        /// API の target_type。
        pub wire: String,
        pub label: String,
        /// 主役 (subject_type) にもなれる種類か (アイドル・ユニット・曲・ライブ・公演)。
        pub subject: bool,
        pub categories: Vec<PollCreateCategory>,
    }
}

web_dto! {
    #[derive(Eq)]
    pub struct PollCreateCategory {
        pub wire: String,
        pub label: String,
        /// 選択肢の下に添える例。
        pub hint: String,
    }
}

web_dto! {
    #[derive(Eq)]
    pub struct PollCreateBrand {
        pub brand_id: String,
        pub name: String,
    }
}

web_dto! {
    /// ライブの中の公演 1 つ (披露をライブから選ぶときの切り替え)。
    #[derive(Eq)]
    pub struct PollPickLiveShow {
        /// `show.json` の `rows` の添字 (`setlists.json` の `by_show` も同じ並び)。
        pub r: u32,
        /// 短い名前 (「DAY1」「昼公演」)。
        pub l: String,
        /// 添える日付 (「11/7（土）」。`l` が日付のときは空)。
        pub d: String,
    }
}

web_dto! {
    /// 披露 (公演 × 曲) のお題で、ライブから選ぶときの一覧 (`poll-pick/lives.json`)。
    ///
    /// 歌った曲の記録がある公演を持つライブだけ、新しい順 (コアの `poll_lives`。アプリと同じ)。
    /// `shows[i]` は `rows[i]` の公演。
    #[derive(Eq)]
    pub struct PollPickLives {
        pub schema_version: u32,
        pub sep: String,
        pub rows: Vec<PollPickRow>,
        pub shows: Vec<Vec<PollPickLiveShow>>,
    }
}

web_dto! {
    /// 公演ごとの歌った曲 (`poll-pick/setlists.json`)。お題を作るページで、主役が公演・種類が披露のときに
    /// そのセトリ全曲を指定候補に入れる (アプリの作る画面と同じ)。
    ///
    /// `by_show[i]` は `show.json` の `rows[i]` で歌った曲の `song.json` の行の添字。曲順で、同じ曲は 1 つ
    /// (コアの `Snapshot::sung_items_by_show`。音源再生の行は入らない)。
    #[derive(Eq)]
    pub struct PollPickSetlists {
        pub schema_version: u32,
        pub by_show: Vec<Vec<u32>>,
    }
}
