// 生成物: i18n/catalog/songs.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/songs.json の文言 (表 Songs)
    enum Songs {
        /// 曲を追加 — 楽曲の画面
        static var add: LocalizedStringResource {
            LocalizedStringResource("songs.add", defaultValue: "曲を追加", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 編曲 — 楽曲の画面
        static var arranger: LocalizedStringResource {
            LocalizedStringResource("songs.arranger", defaultValue: "編曲", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コールを追加 — 曲の詳細
        static var callAdd: LocalizedStringResource {
            LocalizedStringResource("songs.call.add", defaultValue: "コールを追加", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 行末にコールを追加 — 曲の詳細
        static var callAddLineEnd: LocalizedStringResource {
            LocalizedStringResource("songs.call.add_line_end", defaultValue: "行末にコールを追加", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アンカー — コールを付ける歌詞の範囲
        static var callAnchor: LocalizedStringResource {
            LocalizedStringResource("songs.call.anchor", defaultValue: "アンカー", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 手拍子を指定 — 読み上げ
        static var callClapSetA11y: LocalizedStringResource {
            LocalizedStringResource("songs.call.clap_set.a11y", defaultValue: "手拍子を指定", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 色 — ペンライトの色
        static var callColor: LocalizedStringResource {
            LocalizedStringResource("songs.call.color", defaultValue: "色", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// このコールを削除 — 曲の詳細
        static var callDelete: LocalizedStringResource {
            LocalizedStringResource("songs.call.delete", defaultValue: "このコールを削除", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コールを編集 — 曲の詳細
        static var callEdit: LocalizedStringResource {
            LocalizedStringResource("songs.call.edit", defaultValue: "コールを編集", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 編集を終了 — 曲の詳細
        static var callFinish: LocalizedStringResource {
            LocalizedStringResource("songs.call.finish", defaultValue: "編集を終了", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コール表の画像から下書き — ファンが作ったコール表の画像を読む
        static var callFromImage: LocalizedStringResource {
            LocalizedStringResource("songs.call.from_image", defaultValue: "コール表の画像から下書き", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// クラップ — パレットの群の名前
        static var callGroupClap: LocalizedStringResource {
            LocalizedStringResource("songs.call.group_clap", defaultValue: "クラップ", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// カウント — パレットの群の名前
        static var callGroupCount: LocalizedStringResource {
            LocalizedStringResource("songs.call.group_count", defaultValue: "カウント", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// オーイング / 警報 — パレットの群の名前。「オー…ハイ!」と長く伸ばすコール
        static var callGroupOh: LocalizedStringResource {
            LocalizedStringResource("songs.call.group_oh", defaultValue: "オーイング / 警報", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セクション — パレットの群の名前。前奏・間奏など
        static var callGroupSection: LocalizedStringResource {
            LocalizedStringResource("songs.call.group_section", defaultValue: "セクション", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 発声 — パレットの群の名前
        static var callGroupVoice: LocalizedStringResource {
            LocalizedStringResource("songs.call.group_voice", defaultValue: "発声", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞の語をタップすると、その語に被せるコールを付けられます。行末の ＋ は追っかけ、行頭の記号は手拍子。語をまたぐ範囲は長押しからなぞって選びます。 — 曲の詳細
        static var callHint: LocalizedStringResource {
            LocalizedStringResource("songs.call.hint", defaultValue: "歌詞の語をタップすると、その語に被せるコールを付けられます。行末の ＋ は追っかけ、行頭の記号は手拍子。語をまたぐ範囲は長押しからなぞって選びます。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {summary}。保存する前に、場所と文言を確かめてください。 — summary は読み取りの結果 (コアの文) — 引数: summary (core)
        static func callImported(summary: String) -> LocalizedStringResource {
            LocalizedStringResource("songs.call.imported", defaultValue: "\(summary)。保存する前に、場所と文言を確かめてください。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 入れる — 預かっているコールを歌詞に入れる
        static var callInsert: LocalizedStringResource {
            LocalizedStringResource("songs.call.insert", defaultValue: "入れる", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コール表から読んだコール {count} 件を預かっています。 — 曲の詳細 — 引数: count (count)
        static func callKept(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("songs.call.kept", defaultValue: "コール表から読んだコール \(count) 件を預かっています。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コールの種類 — 曲の詳細
        static var callKind: LocalizedStringResource {
            LocalizedStringResource("songs.call.kind", defaultValue: "コールの種類", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// みんなで入れる基本のコール。 — 曲の詳細
        static var callKindNormal: LocalizedStringResource {
            LocalizedStringResource("songs.call.kind_normal", defaultValue: "みんなで入れる基本のコール。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// おこのみで（緑）。入れても入れなくてもよいコール。 — 曲の詳細
        static var callKindOptional: LocalizedStringResource {
            LocalizedStringResource("songs.call.kind_optional", defaultValue: "おこのみで（緑）。入れても入れなくてもよいコール。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 演者要望（赤）。演者から明示的に求められたもの。 — 曲の詳細
        static var callKindRequested: LocalizedStringResource {
            LocalizedStringResource("songs.call.kind_requested", defaultValue: "演者要望（赤）。演者から明示的に求められたもの。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {place}のコール: {call}。{kind} — place は同時・追っかけ・行末、kind はコールの種類。読み上げ — 引数: place (string), call (string), kind (string)
        static func callLabelA11y(place: String, call: String, kind: String) -> LocalizedStringResource {
            LocalizedStringResource("songs.call.label.a11y", defaultValue: "\(place)のコール: \(call)。\(kind)", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 行末 — 行の終わりに付いたコールの札
        static var callLineEnd: LocalizedStringResource {
            LocalizedStringResource("songs.call.line_end", defaultValue: "行末", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 行末（追っかけ）— 歌詞に被せず、この行の後で返すコール — 曲の詳細
        static var callLineEndNote: LocalizedStringResource {
            LocalizedStringResource("songs.call.line_end_note", defaultValue: "行末（追っかけ）— 歌詞に被せず、この行の後で返すコール", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 語をタップすると、その語に被せるコールを付けられます。長押しからなぞると語をまたいだ範囲を選べます — 読み上げ
        static var callLineHintA11y: LocalizedStringResource {
            LocalizedStringResource("songs.call.line_hint.a11y", defaultValue: "語をタップすると、その語に被せるコールを付けられます。長押しからなぞると語をまたいだ範囲を選べます", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当色 — ペンライトを自分の担当の色にする
        static var callMyPickColor: LocalizedStringResource {
            LocalizedStringResource("songs.call.my_pick_color", defaultValue: "担当色", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// （なし） — 曲の詳細
        static var callNoAnchor: LocalizedStringResource {
            LocalizedStringResource("songs.call.no_anchor", defaultValue: "（なし）", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 元のアンカー: {text} — 曲の詳細 — 引数: text (string)
        static func callOldAnchor(text: String) -> LocalizedStringResource {
            LocalizedStringResource("songs.call.old_anchor", defaultValue: "元のアンカー: \(text)", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌に被せる — 凡例。「同時」のコールの説明
        static var callOverLegend: LocalizedStringResource {
            LocalizedStringResource("songs.call.over_legend", defaultValue: "歌に被せる", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// パレット（タップで末尾に追加） — よく使うコールの一覧
        static var callPalette: LocalizedStringResource {
            LocalizedStringResource("songs.call.palette", defaultValue: "パレット（タップで末尾に追加）", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞コール — 選んだ歌詞をそのまま叫ぶコール
        static var callPaletteLyric: LocalizedStringResource {
            LocalizedStringResource("songs.call.palette_lyric", defaultValue: "歌詞コール", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ペンライト — 曲の詳細
        static var callPenlight: LocalizedStringResource {
            LocalizedStringResource("songs.call.penlight", defaultValue: "ペンライト", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ペンライトを追加 — 曲の詳細
        static var callPenlightAdd: LocalizedStringResource {
            LocalizedStringResource("songs.call.penlight_add", defaultValue: "ペンライトを追加", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// このペンライトを削除 — 曲の詳細
        static var callPenlightDelete: LocalizedStringResource {
            LocalizedStringResource("songs.call.penlight_delete", defaultValue: "このペンライトを削除", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ペンライトを編集 — 曲の詳細
        static var callPenlightEdit: LocalizedStringResource {
            LocalizedStringResource("songs.call.penlight_edit", defaultValue: "ペンライトを編集", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 2本持ち・サビ頭で一斉に など — 曲の詳細
        static var callPenlightExample: LocalizedStringResource {
            LocalizedStringResource("songs.call.penlight_example", defaultValue: "2本持ち・サビ頭で一斉に など", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 語を選んで付けるとそのフレーズの指示、行末の ＋ から付けると歌い終わってからの指示になります。 — 曲の詳細
        static var callPenlightNote: LocalizedStringResource {
            LocalizedStringResource("songs.call.penlight_note", defaultValue: "語を選んで付けるとそのフレーズの指示、行末の ＋ から付けると歌い終わってからの指示になります。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 選び直す — 曲の詳細
        static var callReanchor: LocalizedStringResource {
            LocalizedStringResource("songs.call.reanchor", defaultValue: "選び直す", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「{call}」の掛かる範囲を選び直しています。語をタップ、または長押しからなぞる。 — 曲の詳細 — 引数: call (string)
        static func callReanchorHint(call: String) -> LocalizedStringResource {
            LocalizedStringResource("songs.call.reanchor_hint", defaultValue: "「\(call)」の掛かる範囲を選び直しています。語をタップ、または長押しからなぞる。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// やめる — 曲の詳細
        static var callReanchorStop: LocalizedStringResource {
            LocalizedStringResource("songs.call.reanchor_stop", defaultValue: "やめる", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アンカーがズレたコール（{count} 件） — 曲の詳細 — 引数: count (count)
        static func callStale(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("songs.call.stale", defaultValue: "アンカーがズレたコール（\(count) 件）", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ズレ — 歌詞が変わって掛かる場所がずれたコールの札
        static var callStaleBadge: LocalizedStringResource {
            LocalizedStringResource("songs.call.stale_badge", defaultValue: "ズレ", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コールを付ける — 曲の詳細
        static var callStart: LocalizedStringResource {
            LocalizedStringResource("songs.call.start", defaultValue: "コールを付ける", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コール文言 — 曲の詳細
        static var callText: LocalizedStringResource {
            LocalizedStringResource("songs.call.text", defaultValue: "コール文言", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// (Hi!) など — 曲の詳細
        static var callTextExample: LocalizedStringResource {
            LocalizedStringResource("songs.call.text_example", defaultValue: "(Hi!) など", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 繰り返しは「× 26」のように文言へ直接書く。 — 曲の詳細
        static var callTextNote: LocalizedStringResource {
            LocalizedStringResource("songs.call.text_note", defaultValue: "繰り返しは「× 26」のように文言へ直接書く。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タイミング — 同時か追っかけか
        static var callTiming: LocalizedStringResource {
            LocalizedStringResource("songs.call.timing", defaultValue: "タイミング", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コール — 曲の詳細
        static var callTitle: LocalizedStringResource {
            LocalizedStringResource("songs.call.title", defaultValue: "コール", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 場所が決まらなかったコール — 曲の詳細
        static var callUnplaced: LocalizedStringResource {
            LocalizedStringResource("songs.call.unplaced", defaultValue: "場所が決まらなかったコール", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 指定なし — 手拍子・ペンライトの色を指定しない
        static var callUnspecified: LocalizedStringResource {
            LocalizedStringResource("songs.call.unspecified", defaultValue: "指定なし", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {rate}% / {total}回 — 楽曲の画面 — 引数: rate (int), total (int)
        static func collectRate(rate: Int, total: Int) -> LocalizedStringResource {
            LocalizedStringResource("songs.collect_rate", defaultValue: "\(String(rate))% / \(String(total))回", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞サイトや他のサービスから写した歌詞は、公開後でも削除します。 — 曲の詳細
        static var colophonNote: LocalizedStringResource {
            LocalizedStringResource("songs.colophon.note", defaultValue: "歌詞サイトや他のサービスから写した歌詞は、公開後でも削除します。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公開する — 曲の詳細
        static var colophonPublish: LocalizedStringResource {
            LocalizedStringResource("songs.colophon.publish", defaultValue: "公開する", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この歌詞を報告 — 曲の詳細
        static var colophonReport: LocalizedStringResource {
            LocalizedStringResource("songs.colophon.report", defaultValue: "この歌詞を報告", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 運営が確認し、必要なら非公開にします。 — 曲の詳細
        static var colophonReportMessage: LocalizedStringResource {
            LocalizedStringResource("songs.colophon.report_message", defaultValue: "運営が確認し、必要なら非公開にします。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 1 つ前の版に戻す — 曲の詳細
        static var colophonRestore: LocalizedStringResource {
            LocalizedStringResource("songs.colophon.restore", defaultValue: "1 つ前の版に戻す", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 送れませんでした — 失敗の見出し
        static var colophonSendFailed: LocalizedStringResource {
            LocalizedStringResource("songs.colophon.send_failed", defaultValue: "送れませんでした", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 報告を送りました — 曲の詳細
        static var colophonSent: LocalizedStringResource {
            LocalizedStringResource("songs.colophon.sent", defaultValue: "報告を送りました", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ありがとうございます。運営が確認します。 — 曲の詳細
        static var colophonSentMessage: LocalizedStringResource {
            LocalizedStringResource("songs.colophon.sent_message", defaultValue: "ありがとうございます。運営が確認します。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 非公開にする — 曲の詳細
        static var colophonUnpublish: LocalizedStringResource {
            LocalizedStringResource("songs.colophon.unpublish", defaultValue: "非公開にする", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグ・動画・投票にはログインが必要です — 曲の詳細
        static var communitySignIn: LocalizedStringResource {
            LocalizedStringResource("songs.community.sign_in", defaultValue: "タグ・動画・投票にはログインが必要です", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// つけられたタグが似ている楽曲 — 曲の詳細
        static var communitySimilarCaption: LocalizedStringResource {
            LocalizedStringResource("songs.community.similar_caption", defaultValue: "つけられたタグが似ている楽曲", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この曲が好きな人にはこれも — 曲の詳細
        static var communitySimilarTitle: LocalizedStringResource {
            LocalizedStringResource("songs.community.similar_title", defaultValue: "この曲が好きな人にはこれも", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグの記事を読む — 曲の詳細
        static var communityTagArticle: LocalizedStringResource {
            LocalizedStringResource("songs.community.tag_article", defaultValue: "タグの記事を読む", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「{tag}」の記事を読む — 読み上げ — 引数: tag (string)
        static func communityTagArticleA11y(tag: String) -> LocalizedStringResource {
            LocalizedStringResource("songs.community.tag_article.a11y", defaultValue: "「\(tag)」の記事を読む", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この曲を一言で表すタグを付けてみませんか？ — 曲の詳細
        static var communityTagsEmpty: LocalizedStringResource {
            LocalizedStringResource("songs.community.tags_empty", defaultValue: "この曲を一言で表すタグを付けてみませんか？", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 票を外す — タグに入れた自分の票を消す
        static var communityUnvote: LocalizedStringResource {
            LocalizedStringResource("songs.community.unvote", defaultValue: "票を外す", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「{tag}」の票を外しますか？ — 曲の詳細 — 引数: tag (string)
        static func communityUnvoteConfirm(tag: String) -> LocalizedStringResource {
            LocalizedStringResource("songs.community.unvote_confirm", defaultValue: "「\(tag)」の票を外しますか？", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 押すと自分の票を外します — 読み上げ
        static var communityUnvoteHintA11y: LocalizedStringResource {
            LocalizedStringResource("songs.community.unvote_hint.a11y", defaultValue: "押すと自分の票を外します", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 押すとこのタグに 1 票入れます — 読み上げ
        static var communityVoteHintA11y: LocalizedStringResource {
            LocalizedStringResource("songs.community.vote_hint.a11y", defaultValue: "押すとこのタグに 1 票入れます", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 作曲 — 楽曲の画面
        static var composer: LocalizedStringResource {
            LocalizedStringResource("songs.composer", defaultValue: "作曲", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}曲 — 楽曲の画面 — 引数: count (count)
        static func count(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("songs.count", defaultValue: "\(count)曲", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ブランド別の掲載率 — 曲の詳細
        static var coverageByBrand: LocalizedStringResource {
            LocalizedStringResource("songs.coverage.by_brand", defaultValue: "ブランド別の掲載率", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞のある曲 / 投稿できる曲。ブランドを押すと、歌詞のある曲の一覧が開きます。 — 曲の詳細
        static var coverageByBrandNote: LocalizedStringResource {
            LocalizedStringResource("songs.coverage.by_brand_note", defaultValue: "歌詞のある曲 / 投稿できる曲。ブランドを押すと、歌詞のある曲の一覧が開きます。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 投稿できる曲 — 曲の詳細
        static var coverageEligible: LocalizedStringResource {
            LocalizedStringResource("songs.coverage.eligible", defaultValue: "投稿できる曲", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞の投稿状況を取得できませんでした。 — 曲の詳細
        static var coverageFailed: LocalizedStringResource {
            LocalizedStringResource("songs.coverage.failed", defaultValue: "歌詞の投稿状況を取得できませんでした。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 投稿できるのはアイドルマスターシリーズのオリジナル曲です (カバー曲と別バージョンは数えていません)。公開の反映は 30 分ほど遅れることがあります。 — 曲の詳細
        static var coverageNoteEligible: LocalizedStringResource {
            LocalizedStringResource("songs.coverage.note_eligible", defaultValue: "投稿できるのはアイドルマスターシリーズのオリジナル曲です (カバー曲と別バージョンは数えていません)。公開の反映は 30 分ほど遅れることがあります。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞はみんなの投稿で増えています。曲の歌詞タブから、CD の歌詞カードなどを見て投稿できます。 — 曲の詳細
        static var coverageNotePost: LocalizedStringResource {
            LocalizedStringResource("songs.coverage.note_post", defaultValue: "歌詞はみんなの投稿で増えています。曲の歌詞タブから、CD の歌詞カードなどを見て投稿できます。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 掲載率 — 投稿できる曲のうち歌詞のある曲の割合
        static var coverageRate: LocalizedStringResource {
            LocalizedStringResource("songs.coverage.rate", defaultValue: "掲載率", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公開された歌詞の内訳 — 曲の詳細
        static var coverageShare: LocalizedStringResource {
            LocalizedStringResource("songs.coverage.share", defaultValue: "公開された歌詞の内訳", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞のある {total} 曲のうち、そのブランドの曲の割合 — 曲の詳細 — 引数: total (int)
        static func coverageShareNote(total: Int) -> LocalizedStringResource {
            LocalizedStringResource("songs.coverage.share_note", defaultValue: "歌詞のある \(String(total)) 曲のうち、そのブランドの曲の割合", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞のある曲 — 一覧の題
        static var coverageSongs: LocalizedStringResource {
            LocalizedStringResource("songs.coverage.songs", defaultValue: "歌詞のある曲", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞のある曲（{brand}） — 一覧の題 — 引数: brand (string)
        static func coverageSongsBrand(brand: String) -> LocalizedStringResource {
            LocalizedStringResource("songs.coverage.songs_brand", defaultValue: "歌詞のある曲（\(brand)）", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞の投稿状況 — 画面の題
        static var coverageTitle: LocalizedStringResource {
            LocalizedStringResource("songs.coverage.title", defaultValue: "歌詞の投稿状況", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞あり — 曲の詳細
        static var coverageWithLyrics: LocalizedStringResource {
            LocalizedStringResource("songs.coverage.with_lyrics", defaultValue: "歌詞あり", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// カード所持 — KAMISABI のカードを持っている印。幅が狭い
        static var detailCard: LocalizedStringResource {
            LocalizedStringResource("songs.detail.card", defaultValue: "カード所持", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// カード所持を記録 — 読み上げ
        static var detailCardAddA11y: LocalizedStringResource {
            LocalizedStringResource("songs.detail.card_add.a11y", defaultValue: "カード所持を記録", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// カード所持済み — 読み上げ
        static var detailCardOwnedA11y: LocalizedStringResource {
            LocalizedStringResource("songs.detail.card_owned.a11y", defaultValue: "カード所持済み", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌唱者をコピー — 曲の詳細
        static var detailCopySingers: LocalizedStringResource {
            LocalizedStringResource("songs.detail.copy_singers", defaultValue: "歌唱者をコピー", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲名をコピー — 曲の詳細
        static var detailCopyTitle: LocalizedStringResource {
            LocalizedStringResource("songs.detail.copy_title", defaultValue: "曲名をコピー", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この楽曲を編集 — 曲の詳細
        static var detailEdit: LocalizedStringResource {
            LocalizedStringResource("songs.detail.edit", defaultValue: "この楽曲を編集", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Apple Musicで開く — 曲の詳細
        static var detailOpenAppleMusic: LocalizedStringResource {
            LocalizedStringResource("songs.detail.open_apple_music", defaultValue: "Apple Musicで開く", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Spotifyで開く — 曲の詳細
        static var detailOpenSpotify: LocalizedStringResource {
            LocalizedStringResource("songs.detail.open_spotify", defaultValue: "Spotifyで開く", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 試聴 {preview} 回 ・ フル {full} 回 — 再生された回数。数は書式済み — 引数: preview (string), full (string)
        static func detailPlayCounts(preview: String, full: String) -> LocalizedStringResource {
            LocalizedStringResource("songs.detail.play_counts", defaultValue: "試聴 \(preview) 回 ・ フル \(full) 回", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {artist}、歌唱アイドル {count} 人を見る — artist は歌唱者の表記。読み上げ — 引数: artist (string), count (count)
        static func detailSingersA11y(artist: String, count: Int) -> LocalizedStringResource {
            LocalizedStringResource("songs.detail.singers.a11y", defaultValue: "\(artist)、歌唱アイドル \(count) 人を見る", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Spotifyで開けませんでした — 曲の詳細
        static var detailSpotifyFailed: LocalizedStringResource {
            LocalizedStringResource("songs.detail.spotify_failed", defaultValue: "Spotifyで開けませんでした", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Spotify でこの曲が見つかりませんでした。 — 曲の詳細
        static var detailSpotifyNotFound: LocalizedStringResource {
            LocalizedStringResource("songs.detail.spotify_not_found", defaultValue: "Spotify でこの曲が見つかりませんでした。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 情報・歌唱 — 曲詳細のタブ
        static var detailTabInfo: LocalizedStringResource {
            LocalizedStringResource("songs.detail.tab_info", defaultValue: "情報・歌唱", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {label}は YYYY-MM-DD 形式で入力してください — label は項目の名前 — 引数: label (string)
        static func editBadDate(label: String) -> LocalizedStringResource {
            LocalizedStringResource("songs.edit.bad_date", defaultValue: "\(label)は YYYY-MM-DD 形式で入力してください", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 再生時間は秒数 (整数) で入力してください — 楽曲の画面
        static var editBadDuration: LocalizedStringResource {
            LocalizedStringResource("songs.edit.bad_duration", defaultValue: "再生時間は秒数 (整数) で入力してください", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 基本情報 — 楽曲の画面
        static var editBasic: LocalizedStringResource {
            LocalizedStringResource("songs.edit.basic", defaultValue: "基本情報", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// CD 発売日 — 楽曲の画面
        static var editCdDate: LocalizedStringResource {
            LocalizedStringResource("songs.edit.cd_date", defaultValue: "CD 発売日", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// CD / その他 — 楽曲の画面
        static var editCdOther: LocalizedStringResource {
            LocalizedStringResource("songs.edit.cd_other", defaultValue: "CD / その他", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Apple Music 関連を全て空にする — 楽曲の画面
        static var editClearApple: LocalizedStringResource {
            LocalizedStringResource("songs.edit.clear_apple", defaultValue: "Apple Music 関連を全て空にする", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 誤紐付けで他の曲が再生されるときに使う。サブスク未配信の曲はクリアすべき。 — 楽曲の画面
        static var editClearAppleFooter: LocalizedStringResource {
            LocalizedStringResource("songs.edit.clear_apple_footer", defaultValue: "誤紐付けで他の曲が再生されるときに使う。サブスク未配信の曲はクリアすべき。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 制作情報 — 楽曲の画面
        static var editCredits: LocalizedStringResource {
            LocalizedStringResource("songs.edit.credits", defaultValue: "制作情報", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 再生時間 (秒) — 楽曲の画面
        static var editDuration: LocalizedStringResource {
            LocalizedStringResource("songs.edit.duration", defaultValue: "再生時間 (秒)", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 初出 — 楽曲の画面
        static var editFirstAppearance: LocalizedStringResource {
            LocalizedStringResource("songs.edit.first_appearance", defaultValue: "初出", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 例: TVアニメ第14話 新OP — 楽曲の画面
        static var editFirstAppearanceExample: LocalizedStringResource {
            LocalizedStringResource("songs.edit.first_appearance_example", defaultValue: "例: TVアニメ第14話 新OP", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 初出の補足 — 楽曲の画面
        static var editFirstAppearanceNote: LocalizedStringResource {
            LocalizedStringResource("songs.edit.first_appearance_note", defaultValue: "初出の補足", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞 URL — 楽曲の画面
        static var editLyricsUrl: LocalizedStringResource {
            LocalizedStringResource("songs.edit.lyrics_url", defaultValue: "歌詞 URL", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Apple Music ID を設定する場合は artwork URL も必須です (一覧のジャケ写表示に使います) — 楽曲の画面
        static var editNeedArtwork: LocalizedStringResource {
            LocalizedStringResource("songs.edit.need_artwork", defaultValue: "Apple Music ID を設定する場合は artwork URL も必須です (一覧のジャケ写表示に使います)", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌唱アイドルを 1 名以上選択してください — 楽曲の画面
        static var editNeedSinger: LocalizedStringResource {
            LocalizedStringResource("songs.edit.need_singer", defaultValue: "歌唱アイドルを 1 名以上選択してください", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タイトルを入力してください — 楽曲の画面
        static var editNeedTitle: LocalizedStringResource {
            LocalizedStringResource("songs.edit.need_title", defaultValue: "タイトルを入力してください", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲編集 — 楽曲の画面
        static var editScreen: LocalizedStringResource {
            LocalizedStringResource("songs.edit.screen", defaultValue: "曲編集", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 例: 春香・千早 — 楽曲の画面
        static var editSingerExample: LocalizedStringResource {
            LocalizedStringResource("songs.edit.singer_example", defaultValue: "例: 春香・千早", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌唱表記 — 楽曲の画面
        static var editSingerLabel: LocalizedStringResource {
            LocalizedStringResource("songs.edit.singer_label", defaultValue: "歌唱表記", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌唱アイドル — 楽曲の画面
        static var editSingers: LocalizedStringResource {
            LocalizedStringResource("songs.edit.singers", defaultValue: "歌唱アイドル", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 一覧でアイコンを出すために必要です。ソロ曲なら 1 名、ユニット曲なら全員を選んでください。 — 楽曲の画面
        static var editSingersFooter: LocalizedStringResource {
            LocalizedStringResource("songs.edit.singers_footer", defaultValue: "一覧でアイコンを出すために必要です。ソロ曲なら 1 名、ユニット曲なら全員を選んでください。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 配信開始日 — 楽曲の画面
        static var editStreamingDate: LocalizedStringResource {
            LocalizedStringResource("songs.edit.streaming_date", defaultValue: "配信開始日", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タイトル — 楽曲の画面
        static var editTitle: LocalizedStringResource {
            LocalizedStringResource("songs.edit.title", defaultValue: "タイトル", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タイトル (カナ) — 楽曲の画面
        static var editTitleKana: LocalizedStringResource {
            LocalizedStringResource("songs.edit.title_kana", defaultValue: "タイトル (カナ)", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 種別 — 楽曲の画面
        static var editType: LocalizedStringResource {
            LocalizedStringResource("songs.edit.type", defaultValue: "種別", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ユニット名 — 楽曲の画面
        static var editUnitName: LocalizedStringResource {
            LocalizedStringResource("songs.edit.unit_name", defaultValue: "ユニット名", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 未指定 — 楽曲の画面
        static var editUnset: LocalizedStringResource {
            LocalizedStringResource("songs.edit.unset", defaultValue: "未指定", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アルバム — 楽曲の画面
        static var filterAlbums: LocalizedStringResource {
            LocalizedStringResource("songs.filter.albums", defaultValue: "アルバム", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// すべて — 絞らない
        static var filterAll: LocalizedStringResource {
            LocalizedStringResource("songs.filter.all", defaultValue: "すべて", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// すべてのライブ — 楽曲の画面
        static var filterAllLives: LocalizedStringResource {
            LocalizedStringResource("songs.filter.all_lives", defaultValue: "すべてのライブ", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name} ほか — 2 つ以上選んでいるとき — 引数: name (string)
        static func filterAndMore(name: String) -> LocalizedStringResource {
            LocalizedStringResource("songs.filter.and_more", defaultValue: "\(name) ほか", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 昇順 — 楽曲の画面
        static var filterAscending: LocalizedStringResource {
            LocalizedStringResource("songs.filter.ascending", defaultValue: "昇順", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 配信中 — 楽曲の画面
        static var filterAvailable: LocalizedStringResource {
            LocalizedStringResource("songs.filter.available", defaultValue: "配信中", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// CDシリーズで絞る — 画面の題
        static var filterByCd: LocalizedStringResource {
            LocalizedStringResource("songs.filter.by_cd", defaultValue: "CDシリーズで絞る", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブで絞る — 画面の題
        static var filterByLive: LocalizedStringResource {
            LocalizedStringResource("songs.filter.by_live", defaultValue: "ライブで絞る", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名前で選ぶ — 楽曲の画面
        static var filterByName: LocalizedStringResource {
            LocalizedStringResource("songs.filter.by_name", defaultValue: "名前で選ぶ", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグで絞り込み — 楽曲の画面
        static var filterByTag: LocalizedStringResource {
            LocalizedStringResource("songs.filter.by_tag", defaultValue: "タグで絞り込み", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コールガイドがある曲のみ — 楽曲の画面
        static var filterCallOnly: LocalizedStringResource {
            LocalizedStringResource("songs.filter.call_only", defaultValue: "コールガイドがある曲のみ", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// CD名・シリーズ名 — 検索欄の薄い文字
        static var filterCdPrompt: LocalizedStringResource {
            LocalizedStringResource("songs.filter.cd_prompt", defaultValue: "CD名・シリーズ名", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// CDシリーズ — 楽曲の画面
        static var filterCdSeries: LocalizedStringResource {
            LocalizedStringResource("songs.filter.cd_series", defaultValue: "CDシリーズ", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 現地回収済 — 現地で聴いた曲
        static var filterCollected: LocalizedStringResource {
            LocalizedStringResource("songs.filter.collected", defaultValue: "現地回収済", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 読みや別名でも探せます — 楽曲の画面
        static var filterCreatorFooter: LocalizedStringResource {
            LocalizedStringResource("songs.filter.creator_footer", defaultValue: "読みや別名でも探せます", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 作詞・作曲・編曲 — 楽曲の画面
        static var filterCreators: LocalizedStringResource {
            LocalizedStringResource("songs.filter.creators", defaultValue: "作詞・作曲・編曲", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 降順 — 楽曲の画面
        static var filterDescending: LocalizedStringResource {
            LocalizedStringResource("songs.filter.descending", defaultValue: "降順", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 方向 — 楽曲の画面
        static var filterDirection: LocalizedStringResource {
            LocalizedStringResource("songs.filter.direction", defaultValue: "方向", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// あり — 「歌詞 あり」のような札の種類
        static var filterExists: LocalizedStringResource {
            LocalizedStringResource("songs.filter.exists", defaultValue: "あり", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// お気に入りのみ — 楽曲の画面
        static var filterFavoriteOnly: LocalizedStringResource {
            LocalizedStringResource("songs.filter.favorite_only", defaultValue: "お気に入りのみ", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブ限定曲を隠す — 楽曲の画面
        static var filterHideLiveOnly: LocalizedStringResource {
            LocalizedStringResource("songs.filter.hide_live_only", defaultValue: "ライブ限定曲を隠す", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セトリにしか無い曲(カバー等)を一覧から隠します。既定 ON — 楽曲の画面
        static var filterHideLiveOnlyNote: LocalizedStringResource {
            LocalizedStringResource("songs.filter.hide_live_only_note", defaultValue: "セトリにしか無い曲(カバー等)を一覧から隠します。既定 ON", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// KAMISABI収録 — 楽曲の画面
        static var filterKamisabi: LocalizedStringResource {
            LocalizedStringResource("songs.filter.kamisabi", defaultValue: "KAMISABI収録", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 音楽カードゲーム「KAMISABI」にカードが収録されている曲だけを表示します。 — 楽曲の画面
        static var filterKamisabiFooter: LocalizedStringResource {
            LocalizedStringResource("songs.filter.kamisabi_footer", defaultValue: "音楽カードゲーム「KAMISABI」にカードが収録されている曲だけを表示します。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// KAMISABI収録曲のみ — 楽曲の画面
        static var filterKamisabiOnly: LocalizedStringResource {
            LocalizedStringResource("songs.filter.kamisabi_only", defaultValue: "KAMISABI収録曲のみ", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 表示形式 — 楽曲の画面
        static var filterListMode: LocalizedStringResource {
            LocalizedStringResource("songs.filter.list_mode", defaultValue: "表示形式", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブ名・会場・年 — 検索欄の薄い文字
        static var filterLivePrompt: LocalizedStringResource {
            LocalizedStringResource("songs.filter.live_prompt", defaultValue: "ライブ名・会場・年", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞が登録されている曲や、歌詞の行にコール・手拍子、再生に合わせて追いかけるための時刻、誰が歌うかが書き込まれている曲だけを表示します (通信が必要)。 — 楽曲の画面
        static var filterLyricsFooter: LocalizedStringResource {
            LocalizedStringResource("songs.filter.lyrics_footer", defaultValue: "歌詞が登録されている曲や、歌詞の行にコール・手拍子、再生に合わせて追いかけるための時刻、誰が歌うかが書き込まれている曲だけを表示します (通信が必要)。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞がある曲のみ — 楽曲の画面
        static var filterLyricsOnly: LocalizedStringResource {
            LocalizedStringResource("songs.filter.lyrics_only", defaultValue: "歌詞がある曲のみ", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// マイマーク — 自分で付けた印 (担当・お気に入り・メモ)
        static var filterMyMarks: LocalizedStringResource {
            LocalizedStringResource("songs.filter.my_marks", defaultValue: "マイマーク", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// チェック ON で AND 条件絞り込み — 楽曲の画面
        static var filterMyMarksFooter: LocalizedStringResource {
            LocalizedStringResource("songs.filter.my_marks_footer", defaultValue: "チェック ON で AND 条件絞り込み", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当アイドルの曲のみ — 楽曲の画面
        static var filterMyPickOnly: LocalizedStringResource {
            LocalizedStringResource("songs.filter.my_pick_only", defaultValue: "担当アイドルの曲のみ", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名前 — 楽曲の画面
        static var filterName: LocalizedStringResource {
            LocalizedStringResource("songs.filter.name", defaultValue: "名前", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名前を入力 — 楽曲の画面
        static var filterNamePrompt: LocalizedStringResource {
            LocalizedStringResource("songs.filter.name_prompt", defaultValue: "名前を入力", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// なし — 絞らない
        static var filterNone: LocalizedStringResource {
            LocalizedStringResource("songs.filter.none", defaultValue: "なし", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// メモがある曲のみ — 楽曲の画面
        static var filterNoteOnly: LocalizedStringResource {
            LocalizedStringResource("songs.filter.note_only", defaultValue: "メモがある曲のみ", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// パート分け — 楽曲の画面
        static var filterParts: LocalizedStringResource {
            LocalizedStringResource("songs.filter.parts", defaultValue: "パート分け", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// パート分けがある曲のみ — 楽曲の画面
        static var filterPartsOnly: LocalizedStringResource {
            LocalizedStringResource("songs.filter.parts_only", defaultValue: "パート分けがある曲のみ", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// すべてリセット — 楽曲の画面
        static var filterReset: LocalizedStringResource {
            LocalizedStringResource("songs.filter.reset", defaultValue: "すべてリセット", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// シリーズ — 楽曲の画面
        static var filterSeries: LocalizedStringResource {
            LocalizedStringResource("songs.filter.series", defaultValue: "シリーズ", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// サービス — 楽曲の画面
        static var filterService: LocalizedStringResource {
            LocalizedStringResource("songs.filter.service", defaultValue: "サービス", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「カバー・外部」を表示 — 楽曲の画面
        static var filterShowOther: LocalizedStringResource {
            LocalizedStringResource("songs.filter.show_other", defaultValue: "「カバー・外部」を表示", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// カバーや、共演した作品の曲。既定では隠しています — 楽曲の画面
        static var filterShowOtherNote: LocalizedStringResource {
            LocalizedStringResource("songs.filter.show_other_note", defaultValue: "カバーや、共演した作品の曲。既定では隠しています", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌唱 — 楽曲の画面
        static var filterSinger: LocalizedStringResource {
            LocalizedStringResource("songs.filter.singer", defaultValue: "歌唱", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 並び順 — 楽曲の画面
        static var filterSort: LocalizedStringResource {
            LocalizedStringResource("songs.filter.sort", defaultValue: "並び順", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// おまかせ — 楽曲の画面
        static var filterSortAuto: LocalizedStringResource {
            LocalizedStringResource("songs.filter.sort_auto", defaultValue: "おまかせ", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// サブスク — Apple Music などで聴けるか
        static var filterStreaming: LocalizedStringResource {
            LocalizedStringResource("songs.filter.streaming", defaultValue: "サブスク", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name} {count}曲 — 楽曲の画面 — 引数: name (string), count (count)
        static func filterTagCount(name: String, count: Int) -> LocalizedStringResource {
            LocalizedStringResource("songs.filter.tag_count", defaultValue: "\(name) \(count)曲", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグ: {count}件 — 楽曲の画面 — 引数: count (count)
        static func filterTagsSelected(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("songs.filter.tags_selected", defaultValue: "タグ: \(count)件", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞タイミング — 楽曲の画面
        static var filterTiming: LocalizedStringResource {
            LocalizedStringResource("songs.filter.timing", defaultValue: "歌詞タイミング", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞のタイミングがある曲のみ — 楽曲の画面
        static var filterTimingOnly: LocalizedStringResource {
            LocalizedStringResource("songs.filter.timing_only", defaultValue: "歌詞のタイミングがある曲のみ", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 絞り込み — 画面の題
        static var filterTitle: LocalizedStringResource {
            LocalizedStringResource("songs.filter.title", defaultValue: "絞り込み", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲タイプ — 楽曲の画面
        static var filterType: LocalizedStringResource {
            LocalizedStringResource("songs.filter.type", defaultValue: "曲タイプ", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 未回収 — まだ現地で聴いていない曲
        static var filterUncollected: LocalizedStringResource {
            LocalizedStringResource("songs.filter.uncollected", defaultValue: "未回収", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 未解禁 — 楽曲の画面
        static var filterUnreleased: LocalizedStringResource {
            LocalizedStringResource("songs.filter.unreleased", defaultValue: "未解禁", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 回収 — 現地で聴いた公演の数の見出し
        static var historyCollected: LocalizedStringResource {
            LocalizedStringResource("songs.history.collected", defaultValue: "回収", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 現地回収 — 曲の詳細
        static var historyCollectedLive: LocalizedStringResource {
            LocalizedStringResource("songs.history.collected_live", defaultValue: "現地回収", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}回 — 曲の詳細 — 引数: count (count)
        static func historyCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("songs.history.count", defaultValue: "\(count)回", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この曲がライブで披露されると、ここに記録されます。 — 曲の詳細
        static var historyEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("songs.history.empty_message", defaultValue: "この曲がライブで披露されると、ここに記録されます。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 披露履歴はまだありません — 曲の詳細
        static var historyEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("songs.history.empty_title", defaultValue: "披露履歴はまだありません", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 初披露 — 曲の詳細
        static var historyFirst: LocalizedStringResource {
            LocalizedStringResource("songs.history.first", defaultValue: "初披露", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 最終披露 — 曲の詳細
        static var historyLast: LocalizedStringResource {
            LocalizedStringResource("songs.history.last", defaultValue: "最終披露", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 最後 — 曲の頭の数の 1 行。最後に歌われた月の前
        static var historyLastShort: LocalizedStringResource {
            LocalizedStringResource("songs.history.last_short", defaultValue: "最後", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブ披露履歴 — 曲の詳細
        static var historyList: LocalizedStringResource {
            LocalizedStringResource("songs.history.list", defaultValue: "ライブ披露履歴", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 披露 — ライブで歌われた回数の見出し
        static var historyPerformed: LocalizedStringResource {
            LocalizedStringResource("songs.history.performed", defaultValue: "披露", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演を選ぶ — 披露履歴で、1 行に公演が 2 つ以上あるときのシートの題
        static var historyPickShow: LocalizedStringResource {
            LocalizedStringResource("songs.history.pick_show", defaultValue: "公演を選ぶ", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 参加ライブを登録して現地回収 — 曲の詳細
        static var historyRegister: LocalizedStringResource {
            LocalizedStringResource("songs.history.register", defaultValue: "参加ライブを登録して現地回収", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演 — 回収した公演の数の後ろに付く単位
        static var historyShowsUnit: LocalizedStringResource {
            LocalizedStringResource("songs.history.shows_unit", defaultValue: "公演", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {times}回 ／ 全{total}回 — 曲の詳細 — 引数: times (int), total (int)
        static func historySingerTimes(times: Int, total: Int) -> LocalizedStringResource {
            LocalizedStringResource("songs.history.singer_times", defaultValue: "\(String(times))回 ／ 全\(String(total))回", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この曲を歌った人 — 曲の詳細
        static var historySingers: LocalizedStringResource {
            LocalizedStringResource("songs.history.singers", defaultValue: "この曲を歌った人", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セトリに残っている歌唱の集計です。分母は上の「総披露」と同じ回数です。 — 曲の詳細
        static var historySingersNote: LocalizedStringResource {
            LocalizedStringResource("songs.history.singers_note", defaultValue: "セトリに残っている歌唱の集計です。分母は上の「総披露」と同じ回数です。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セトリに残っている歌唱の集計です。分母は、いちばん上の「披露」と同じ回数です。 — 披露履歴の、歌った人の補足
        static var historySingersTimesNote: LocalizedStringResource {
            LocalizedStringResource("songs.history.singers_times_note", defaultValue: "セトリに残っている歌唱の集計です。分母は、いちばん上の「披露」と同じ回数です。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 披露回数 — 曲の詳細
        static var historyTimes: LocalizedStringResource {
            LocalizedStringResource("songs.history.times", defaultValue: "披露回数", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 同じ公演で歌われた曲 — 曲の詳細
        static var historyTogether: LocalizedStringResource {
            LocalizedStringResource("songs.history.together", defaultValue: "同じ公演で歌われた曲", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// いっしょに{together}公演 ／ 全{total}公演 — 曲の詳細 — 引数: together (int), total (int)
        static func historyTogetherCount(together: Int, total: Int) -> LocalizedStringResource {
            LocalizedStringResource("songs.history.together_count", defaultValue: "いっしょに\(String(together))公演 ／ 全\(String(total))公演", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 同じ公演に両方あった公演数です (1 公演で 2 回歌っても 1 公演)。次のライブで一緒に来るとは限りません。 — 曲の詳細
        static var historyTogetherNote: LocalizedStringResource {
            LocalizedStringResource("songs.history.together_note", defaultValue: "同じ公演に両方あった公演数です (1 公演で 2 回歌っても 1 公演)。次のライブで一緒に来るとは限りません。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 総披露 — ライブで歌われた回数の合計
        static var historyTotal: LocalizedStringResource {
            LocalizedStringResource("songs.history.total", defaultValue: "総披露", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アーティスト — 曲の詳細
        static var infoArtist: LocalizedStringResource {
            LocalizedStringResource("songs.info.artist", defaultValue: "アーティスト", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// BPM — 曲のテンポ。値は 172 や 120〜180
        static var infoBpm: LocalizedStringResource {
            LocalizedStringResource("songs.info.bpm", defaultValue: "BPM", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 作曲 / 編曲 — 曲の詳細
        static var infoComposerArranger: LocalizedStringResource {
            LocalizedStringResource("songs.info.composer_arranger", defaultValue: "作曲 / 編曲", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 再生時間 — 曲の長さ
        static var infoDuration: LocalizedStringResource {
            LocalizedStringResource("songs.info.duration", defaultValue: "再生時間", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// よみ — 曲名の読み
        static var infoKana: LocalizedStringResource {
            LocalizedStringResource("songs.info.kana", defaultValue: "よみ", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブ歌唱歴 — ライブでこの曲を歌ったアイドル
        static var infoLiveSingers: LocalizedStringResource {
            LocalizedStringResource("songs.info.live_singers", defaultValue: "ライブ歌唱歴", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この曲の補足 — 曲の詳細
        static var infoNote: LocalizedStringResource {
            LocalizedStringResource("songs.info.note", defaultValue: "この曲の補足", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 直す — 補足を直すボタン
        static var infoNoteFix: LocalizedStringResource {
            LocalizedStringResource("songs.info.note_fix", defaultValue: "直す", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「◯周年記念楽曲」「アニメ◯話の挿入歌」など、この曲の由来を 1 文で — 曲の詳細
        static var infoNotePrompt: LocalizedStringResource {
            LocalizedStringResource("songs.info.note_prompt", defaultValue: "「◯周年記念楽曲」「アニメ◯話の挿入歌」など、この曲の由来を 1 文で", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 関連楽曲 — 曲の詳細
        static var infoRelated: LocalizedStringResource {
            LocalizedStringResource("songs.info.related", defaultValue: "関連楽曲", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 楽曲情報 — 曲の詳細
        static var infoTitle: LocalizedStringResource {
            LocalizedStringResource("songs.info.title", defaultValue: "楽曲情報", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タイプ — ソロ・ユニットなどの曲の種類
        static var infoType: LocalizedStringResource {
            LocalizedStringResource("songs.info.type", defaultValue: "タイプ", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 別バージョン — 曲の詳細
        static var infoVariants: LocalizedStringResource {
            LocalizedStringResource("songs.info.variants", defaultValue: "別バージョン", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// カラオケモードを閉じる — 曲の詳細
        static var karaokeClose: LocalizedStringResource {
            LocalizedStringResource("songs.karaoke.close", defaultValue: "カラオケモードを閉じる", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 行をタップ: いまこの行 ／ 左右スワイプ: 0.1秒ずらす — 曲の詳細
        static var karaokeHint: LocalizedStringResource {
            LocalizedStringResource("songs.karaoke.hint", defaultValue: "行をタップ: いまこの行 ／ 左右スワイプ: 0.1秒ずらす", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// マイクが使えないので、タップで合わせます — 曲の詳細
        static var karaokeListenDenied: LocalizedStringResource {
            LocalizedStringResource("songs.karaoke.listen_denied", defaultValue: "マイクが使えないので、タップで合わせます", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 耳で合わせました — 曲の詳細
        static var karaokeListenDone: LocalizedStringResource {
            LocalizedStringResource("songs.karaoke.listen_done", defaultValue: "耳で合わせました", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 聞き取れませんでした — 曲の詳細
        static var karaokeListenFailed: LocalizedStringResource {
            LocalizedStringResource("songs.karaoke.listen_failed", defaultValue: "聞き取れませんでした", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 聞いて直しています — 曲の詳細
        static var karaokeListenFixing: LocalizedStringResource {
            LocalizedStringResource("songs.karaoke.listen_fixing", defaultValue: "聞いて直しています", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まだ聞き取れません — 曲の詳細
        static var karaokeListenNotYet: LocalizedStringResource {
            LocalizedStringResource("songs.karaoke.listen_not_yet", defaultValue: "まだ聞き取れません", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 別の曲が聞こえます — 曲の詳細
        static var karaokeListenOther: LocalizedStringResource {
            LocalizedStringResource("songs.karaoke.listen_other", defaultValue: "別の曲が聞こえます", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 耳では合わせられません。タップで合わせます — 曲の詳細
        static var karaokeListenUnavailable: LocalizedStringResource {
            LocalizedStringResource("songs.karaoke.listen_unavailable", defaultValue: "耳では合わせられません。タップで合わせます", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 耳で合わせています — マイクで曲を聞いて位置を合わせる
        static var karaokeListening: LocalizedStringResource {
            LocalizedStringResource("songs.karaoke.listening", defaultValue: "耳で合わせています", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {offset}ずらしました — offset は「+0.1秒」など — 引数: offset (string)
        static func karaokeNudged(offset: String) -> LocalizedStringResource {
            LocalizedStringResource("songs.karaoke.nudged", defaultValue: "\(offset)ずらしました", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}行 — その人が歌う行の数 — 引数: count (count)
        static func karaokePartLines(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("songs.karaoke.part_lines", defaultValue: "\(count)行", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 選んだ人の行に「あなた」が付き、歌い出しの前に秒数を数えます。 — 曲の詳細
        static var karaokePartsNote: LocalizedStringResource {
            LocalizedStringResource("songs.karaoke.parts_note", defaultValue: "選んだ人の行に「あなた」が付き、歌い出しの前に秒数を数えます。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 誰のパートを歌う? — 曲の詳細
        static var karaokePartsTitle: LocalizedStringResource {
            LocalizedStringResource("songs.karaoke.parts_title", defaultValue: "誰のパートを歌う?", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 止める — 曲の詳細
        static var karaokePause: LocalizedStringResource {
            LocalizedStringResource("songs.karaoke.pause", defaultValue: "止める", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 止めています — 曲の詳細
        static var karaokePaused: LocalizedStringResource {
            LocalizedStringResource("songs.karaoke.paused", defaultValue: "止めています", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌うパートを選ぶ — 曲の詳細
        static var karaokePickPart: LocalizedStringResource {
            LocalizedStringResource("songs.karaoke.pick_part", defaultValue: "歌うパートを選ぶ", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この行で合わせる — 曲の詳細
        static var karaokePin: LocalizedStringResource {
            LocalizedStringResource("songs.karaoke.pin", defaultValue: "この行で合わせる", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// はじめから合わせ直す — 曲の詳細
        static var karaokeReset: LocalizedStringResource {
            LocalizedStringResource("songs.karaoke.reset", defaultValue: "はじめから合わせ直す", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 続ける — 曲の詳細
        static var karaokeResume: LocalizedStringResource {
            LocalizedStringResource("songs.karaoke.resume", defaultValue: "続ける", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// いまこの行として合わせ直す — 読み上げ
        static var karaokeResyncA11y: LocalizedStringResource {
            LocalizedStringResource("songs.karaoke.resync.a11y", defaultValue: "いまこの行として合わせ直す", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この行に合わせました — 曲の詳細
        static var karaokeSynced: LocalizedStringResource {
            LocalizedStringResource("songs.karaoke.synced", defaultValue: "この行に合わせました", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この行に合わせて、速さも直しました — 曲の詳細
        static var karaokeSyncedRate: LocalizedStringResource {
            LocalizedStringResource("songs.karaoke.synced_rate", defaultValue: "この行に合わせて、速さも直しました", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 選んだ行が始まった瞬間に — 曲の詳細
        static var karaokeTapSubtitle: LocalizedStringResource {
            LocalizedStringResource("songs.karaoke.tap_subtitle", defaultValue: "選んだ行が始まった瞬間に", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌い出しでタップ — 曲の詳細
        static var karaokeTapTitle: LocalizedStringResource {
            LocalizedStringResource("songs.karaoke.tap_title", defaultValue: "歌い出しでタップ", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// カラオケモード — 曲の詳細
        static var karaokeTitle: LocalizedStringResource {
            LocalizedStringResource("songs.karaoke.title", defaultValue: "カラオケモード", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// あなた: {names} — 自分が歌うパートのアイドル — 引数: names (string)
        static func karaokeYou(names: String) -> LocalizedStringResource {
            LocalizedStringResource("songs.karaoke.you", defaultValue: "あなた: \(names)", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ここ好き — 歌詞の好きな行に付ける印
        static var likeAdd: LocalizedStringResource {
            LocalizedStringResource("songs.like.add", defaultValue: "ここ好き", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// みんなのここ好き — 行ごとの「ここ好き」の多さを表す帯の見出し
        static var likeEveryone: LocalizedStringResource {
            LocalizedStringResource("songs.like.everyone", defaultValue: "みんなのここ好き", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 好きな行をダブルタップで「ここ好き」。長押しでその部分へのリンクを共有 — 曲の詳細
        static var likeHint: LocalizedStringResource {
            LocalizedStringResource("songs.like.hint", defaultValue: "好きな行をダブルタップで「ここ好き」。長押しでその部分へのリンクを共有", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ここ好きを外す — 歌詞の行に付けた「ここ好き」を外す
        static var likeRemove: LocalizedStringResource {
            LocalizedStringResource("songs.like.remove", defaultValue: "ここ好きを外す", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ChatGPTに聞く — 楽曲の画面
        static var listAskChatgpt: LocalizedStringResource {
            LocalizedStringResource("songs.list.ask_chatgpt", defaultValue: "ChatGPTに聞く", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コールガイドの情報を取得できませんでした。表示中の一覧にはコールガイド条件が反映されていません。 — 楽曲の画面
        static var listFailedCall: LocalizedStringResource {
            LocalizedStringResource("songs.list.failed_call", defaultValue: "コールガイドの情報を取得できませんでした。表示中の一覧にはコールガイド条件が反映されていません。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞のある曲の情報を取得できませんでした。表示中の一覧には歌詞の条件が反映されていません。 — 楽曲の画面
        static var listFailedLyrics: LocalizedStringResource {
            LocalizedStringResource("songs.list.failed_lyrics", defaultValue: "歌詞のある曲の情報を取得できませんでした。表示中の一覧には歌詞の条件が反映されていません。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// パート分けの情報を取得できませんでした。表示中の一覧にはパート分けの条件が反映されていません。 — 楽曲の画面
        static var listFailedParts: LocalizedStringResource {
            LocalizedStringResource("songs.list.failed_parts", defaultValue: "パート分けの情報を取得できませんでした。表示中の一覧にはパート分けの条件が反映されていません。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグ絞り込みの取得に失敗しました。表示中の一覧にはタグ条件が反映されていません。 — 楽曲の画面
        static var listFailedTag: LocalizedStringResource {
            LocalizedStringResource("songs.list.failed_tag", defaultValue: "タグ絞り込みの取得に失敗しました。表示中の一覧にはタグ条件が反映されていません。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞のタイミングの情報を取得できませんでした。表示中の一覧にはタイミング条件が反映されていません。 — 楽曲の画面
        static var listFailedTiming: LocalizedStringResource {
            LocalizedStringResource("songs.list.failed_timing", defaultValue: "歌詞のタイミングの情報を取得できませんでした。表示中の一覧にはタイミング条件が反映されていません。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 条件に一致する楽曲がありません — 楽曲の画面
        static var listFilterEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("songs.list.filter_empty.title", defaultValue: "条件に一致する楽曲がありません", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// イントロドン導線を隠す — 楽曲の画面
        static var listIntroHideA11y: LocalizedStringResource {
            LocalizedStringResource("songs.list.intro_hide.a11y", defaultValue: "イントロドン導線を隠す", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}曲・4曲以上必要 — 楽曲の画面 — 引数: count (count)
        static func listIntroNeed(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("songs.list.intro_need", defaultValue: "\(count)曲・4曲以上必要", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この範囲で出題 — 楽曲の画面
        static var listIntroPick: LocalizedStringResource {
            LocalizedStringResource("songs.list.intro_pick", defaultValue: "この範囲で出題", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この絞り込みでイントロドン — 楽曲の画面
        static var listIntroStart: LocalizedStringResource {
            LocalizedStringResource("songs.list.intro_start", defaultValue: "この絞り込みでイントロドン", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲一覧の絞り込み — イントロドンの出題範囲の名前
        static var listNarrowed: LocalizedStringResource {
            LocalizedStringResource("songs.list.narrowed", defaultValue: "曲一覧の絞り込み", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {filters} で絞っているため 0 曲です{rest} — rest は「(외すと N 曲)」か空 — 引数: filters (string), rest (string)
        static func listNarrowedToZero(filters: String, rest: String) -> LocalizedStringResource {
            LocalizedStringResource("songs.list.narrowed_to_zero", defaultValue: "\(filters) で絞っているため 0 曲です\(rest)", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 近い曲 — 語の一部だけが当たった曲
        static var listNear: LocalizedStringResource {
            LocalizedStringResource("songs.list.near", defaultValue: "近い曲", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アルバムが見つかりません — 楽曲の画面
        static var listNoAlbum: LocalizedStringResource {
            LocalizedStringResource("songs.list.no_album", defaultValue: "アルバムが見つかりません", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// シリーズが見つかりません — 楽曲の画面
        static var listNoSeries: LocalizedStringResource {
            LocalizedStringResource("songs.list.no_series", defaultValue: "シリーズが見つかりません", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 絞り込みを外す — 楽曲の画面
        static var listRemoveFilters: LocalizedStringResource {
            LocalizedStringResource("songs.list.remove_filters", defaultValue: "絞り込みを外す", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「{query}」に一致する楽曲がありません — 楽曲の画面 — 引数: query (string)
        static func listSearchEmpty(query: String) -> LocalizedStringResource {
            LocalizedStringResource("songs.list.search_empty", defaultValue: "「\(query)」に一致する楽曲がありません", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲名・歌った人・会場など — 楽曲の画面
        static var listSearchPrompt: LocalizedStringResource {
            LocalizedStringResource("songs.list.search_prompt", defaultValue: "曲名・歌った人・会場など", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「{query}」検索 — 楽曲の画面 — 引数: query (string)
        static func listSearchRange(query: String) -> LocalizedStringResource {
            LocalizedStringResource("songs.list.search_range", defaultValue: "「\(query)」検索", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アルバム名 — 検索欄の頭の札
        static var listTargetAlbums: LocalizedStringResource {
            LocalizedStringResource("songs.list.target_albums", defaultValue: "アルバム名", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// シリーズ名 — 検索欄の頭の札
        static var listTargetSeries: LocalizedStringResource {
            LocalizedStringResource("songs.list.target_series", defaultValue: "シリーズ名", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲名 — 検索欄の頭の札
        static var listTargetSongs: LocalizedStringResource {
            LocalizedStringResource("songs.list.target_songs", defaultValue: "曲名", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// （外すと {count} 曲） — 楽曲の画面 — 引数: count (count)
        static func listWithoutFilters(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("songs.list.without_filters", defaultValue: "（外すと \(count) 曲）", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// （外しても 0 曲） — 楽曲の画面
        static var listWithoutFiltersZero: LocalizedStringResource {
            LocalizedStringResource("songs.list.without_filters_zero", defaultValue: "（外しても 0 曲）", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞の投稿は、アイドルマスターシリーズのオリジナル曲だけ受け付けています。 — 曲の詳細
        static var lyricClosedMessage: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.closed_message", defaultValue: "歌詞の投稿は、アイドルマスターシリーズのオリジナル曲だけ受け付けています。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この曲は歌詞の投稿の対象外です — 曲の詳細
        static var lyricClosedTitle: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.closed_title", defaultValue: "この曲は歌詞の投稿の対象外です", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 確認 — 見出し
        static var lyricConfirm: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.confirm", defaultValue: "確認", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 投稿ガイドラインを読み、それに沿って入力しました — 楽曲の画面
        static var lyricConfirmLabel: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.confirm_label", defaultValue: "投稿ガイドラインを読み、それに沿って入力しました", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 投稿ガイドライン — 楽曲の画面
        static var lyricGuideline: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.guideline", defaultValue: "投稿ガイドライン", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 投稿できるもの・できないもの — 楽曲の画面
        static var lyricGuidelineDetail: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.guideline_detail", defaultValue: "投稿できるもの・できないもの", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// CD の歌詞カードなどを見て、この曲の歌詞を入力してください。送った歌詞はすぐに公開され、運営があとから確認します。 — 曲の詳細
        static var lyricInviteMessage: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.invite_message", defaultValue: "CD の歌詞カードなどを見て、この曲の歌詞を入力してください。送った歌詞はすぐに公開され、運営があとから確認します。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞を募集しています — 曲の詳細
        static var lyricInviteTitle: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.invite_title", defaultValue: "歌詞を募集しています", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 直した行はすぐに公開され、運営があとから確認します。この行のタイミング・パート分け・コールはそのまま残ります。 — 楽曲の画面
        static var lyricLineFooter: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.line_footer", defaultValue: "直した行はすぐに公開され、運営があとから確認します。この行のタイミング・パート分け・コールはそのまま残ります。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この行を直す — 画面の題
        static var lyricLineTitle: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.line_title", defaultValue: "この行を直す", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 1 行ずつ改行して入力してください — 楽曲の画面
        static var lyricPlaceholder: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.placeholder", defaultValue: "1 行ずつ改行して入力してください", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 見本 — 入力した歌詞の見え方
        static var lyricPreview: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.preview", defaultValue: "見本", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この曲には歌詞があるので、直しの提案として運営が確認します。ありがとうございました。 — 楽曲の画面
        static var lyricProposed: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.proposed", defaultValue: "この曲には歌詞があるので、直しの提案として運営が確認します。ありがとうございました。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞を公開しました。運営があとから確認します。ありがとうございました。 — 楽曲の画面
        static var lyricPublished: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.published", defaultValue: "歌詞を公開しました。運営があとから確認します。ありがとうございました。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この行を消す — 楽曲の画面
        static var lyricRemoveLine: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.remove_line", defaultValue: "この行を消す", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 読み仮名 — 歌詞の漢字に付ける読み
        static var lyricRuby: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.ruby", defaultValue: "読み仮名", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 読み仮名を付ける — 楽曲の画面
        static var lyricRubyAdd: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.ruby_add", defaultValue: "読み仮名を付ける", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 選んだ字に読み仮名を付ける — 楽曲の画面
        static var lyricRubyAddSelected: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.ruby_add_selected", defaultValue: "選んだ字に読み仮名を付ける", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 付ける — 楽曲の画面
        static var lyricRubyApply: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.ruby_apply", defaultValue: "付ける", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞カードに振られている読み仮名だけを付けてください。 — 楽曲の画面
        static var lyricRubyFooter: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.ruby_footer", defaultValue: "歌詞カードに振られている読み仮名だけを付けてください。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞に見つかりません — 楽曲の画面
        static var lyricRubyMissing: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.ruby_missing", defaultValue: "歌詞に見つかりません", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞カードに振られている読み — 楽曲の画面
        static var lyricRubyPrompt: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.ruby_prompt", defaultValue: "歌詞カードに振られている読み", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {text} の読み仮名を外す — 楽曲の画面 — 引数: text (string)
        static func lyricRubyRemoveA11y(text: String) -> LocalizedStringResource {
            LocalizedStringResource("songs.lyric.ruby_remove.a11y", defaultValue: "\(text) の読み仮名を外す", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞の字を選んでください — 楽曲の画面
        static var lyricRubySelectFirst: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.ruby_select_first", defaultValue: "歌詞の字を選んでください", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ルビ — 本文の上の小さな読み
        static var lyricRubyShort: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.ruby_short", defaultValue: "ルビ", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞カードを読み取る — カメラで読む
        static var lyricScanCamera: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.scan_camera", defaultValue: "歌詞カードを読み取る", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 写真から読んだ字は、形の似た別の字 (嵐→風 など) になっていることがあります。送る前に 1 行ずつ見直してください。 — 楽曲の画面
        static var lyricScanCheck: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.scan_check", defaultValue: "写真から読んだ字は、形の似た別の字 (嵐→風 など) になっていることがあります。送る前に 1 行ずつ見直してください。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 文字を読み取れませんでした — 楽曲の画面
        static var lyricScanFailed: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.scan_failed", defaultValue: "文字を読み取れませんでした", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞カードが画面いっぱいに写った、明るい写真を選んでください。 — 楽曲の画面
        static var lyricScanFailedHint: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.scan_failed_hint", defaultValue: "歌詞カードが画面いっぱいに写った、明るい写真を選んでください。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 写真から読む — 楽曲の画面
        static var lyricScanPhoto: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.scan_photo", defaultValue: "写真から読む", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 文字の読み取りは端末の中だけで行い、映像や写真はどこにも送りません。 — 楽曲の画面
        static var lyricScanPrivacy: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.scan_privacy", defaultValue: "文字の読み取りは端末の中だけで行い、映像や写真はどこにも送りません。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 読み取った行 — 楽曲の画面
        static var lyricScannedLines: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.scanned_lines", defaultValue: "読み取った行", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 読み取り中 — 楽曲の画面
        static var lyricScanning: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.scanning", defaultValue: "読み取り中", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞を送りました — 楽曲の画面
        static var lyricSent: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.sent", defaultValue: "歌詞を送りました", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {lines} 行 · {chars} / {max} 字 — 楽曲の画面 — 引数: lines (int), chars (int), max (int)
        static func lyricSize(lines: Int, chars: Int, max: Int) -> LocalizedStringResource {
            LocalizedStringResource("songs.lyric.size", defaultValue: "\(String(lines)) 行 · \(String(chars)) / \(String(max)) 字", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 送った歌詞はすぐに公開され、運営があとから確認します。歌詞サイトや他のサービスから写した歌詞は、公開後でも削除し、投稿した人のアカウントを止めることがあります。聴き取りの書き起こしも投稿できません。 — 楽曲の画面
        static var lyricSubmitFooter: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.submit_footer", defaultValue: "送った歌詞はすぐに公開され、運営があとから確認します。歌詞サイトや他のサービスから写した歌詞は、公開後でも削除し、投稿した人のアカウントを止めることがあります。聴き取りの書き起こしも投稿できません。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞を投稿 — 楽曲の画面
        static var lyricSubmitTitle: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.submit_title", defaultValue: "歌詞を投稿", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {places} か所 · {lines} 行 — 楽曲の画面 — 引数: places (int), lines (int)
        static func lyricTapCount(places: Int, lines: Int) -> LocalizedStringResource {
            LocalizedStringResource("songs.lyric.tap_count", defaultValue: "\(String(places)) か所 · \(String(lines)) 行", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞を押した順に入ります — 楽曲の画面
        static var lyricTapOrder: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.tap_order", defaultValue: "歌詞を押した順に入ります", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞を上から順に押してください — 楽曲の画面
        static var lyricTapPrompt: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.tap_prompt", defaultValue: "歌詞を上から順に押してください", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この行 — 直す歌詞の行の見出し
        static var lyricThisLine: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.this_line", defaultValue: "この行", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 1 つ戻す — 楽曲の画面
        static var lyricUndo: LocalizedStringResource {
            LocalizedStringResource("songs.lyric.undo", defaultValue: "1 つ戻す", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 作詞 — 楽曲の画面
        static var lyricist: LocalizedStringResource {
            LocalizedStringResource("songs.lyricist", defaultValue: "作詞", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞 — 楽曲の画面
        static var lyrics: LocalizedStringResource {
            LocalizedStringResource("songs.lyrics", defaultValue: "歌詞", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 下書き（未公開）。この表示は管理者のみ — 曲の詳細
        static var lyricsTabDraft: LocalizedStringResource {
            LocalizedStringResource("songs.lyrics_tab.draft", defaultValue: "下書き（未公開）。この表示は管理者のみ", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞の編集 — 鉛筆のメニューの読み上げ
        static var lyricsTabEditMenuA11y: LocalizedStringResource {
            LocalizedStringResource("songs.lyrics_tab.edit_menu.a11y", defaultValue: "歌詞の編集", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この曲の歌詞はまだ登録されていません。 — 曲の詳細
        static var lyricsTabEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("songs.lyrics_tab.empty_message", defaultValue: "この曲の歌詞はまだ登録されていません。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞はまだありません — 曲の詳細
        static var lyricsTabEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("songs.lyrics_tab.empty_title", defaultValue: "歌詞はまだありません", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全員 — 歌う人の名前。原唱者の全員が歌う行
        static var lyricsTabEveryone: LocalizedStringResource {
            LocalizedStringResource("songs.lyrics_tab.everyone", defaultValue: "全員", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ここまで範囲を広げる — 曲の詳細
        static var lyricsTabExtendShare: LocalizedStringResource {
            LocalizedStringResource("songs.lyrics_tab.extend_share", defaultValue: "ここまで範囲を広げる", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞を表示できません — 曲の詳細
        static var lyricsTabFailed: LocalizedStringResource {
            LocalizedStringResource("songs.lyrics_tab.failed", defaultValue: "歌詞を表示できません", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// カラオケ — 歌詞タブの上の段のボタン
        static var lyricsTabKaraoke: LocalizedStringResource {
            LocalizedStringResource("songs.lyrics_tab.karaoke", defaultValue: "カラオケ", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 記号の見かた — コールの色や手拍子の記号の説明を開く
        static var lyricsTabLegend: LocalizedStringResource {
            LocalizedStringResource("songs.lyrics_tab.legend", defaultValue: "記号の見かた", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 再生画面で見る — 歌詞タブの上の段のボタン。再生画面を開く
        static var lyricsTabOpenPlayer: LocalizedStringResource {
            LocalizedStringResource("songs.lyrics_tab.open_player", defaultValue: "再生画面で見る", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// クイズで出題された行 — 読み上げ
        static var lyricsTabQuizLineA11y: LocalizedStringResource {
            LocalizedStringResource("songs.lyrics_tab.quiz_line.a11y", defaultValue: "クイズで出題された行", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// クイズで出題された箇所 — 曲の詳細
        static var lyricsTabQuizPart: LocalizedStringResource {
            LocalizedStringResource("songs.lyrics_tab.quiz_part", defaultValue: "クイズで出題された箇所", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セクション: {name} — name は「サビ」など。読み上げ — 引数: name (string)
        static func lyricsTabSectionA11y(name: String) -> LocalizedStringResource {
            LocalizedStringResource("songs.lyrics_tab.section.a11y", defaultValue: "セクション: \(name)", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この行へのリンクを共有 — 曲の詳細
        static var lyricsTabShareLine: LocalizedStringResource {
            LocalizedStringResource("songs.lyrics_tab.share_line", defaultValue: "この行へのリンクを共有", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この部分へのリンク — 曲の詳細
        static var lyricsTabShareLink: LocalizedStringResource {
            LocalizedStringResource("songs.lyrics_tab.share_link", defaultValue: "この部分へのリンク", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ほかの行をタップで範囲を広げる — 曲の詳細
        static var lyricsTabShareMore: LocalizedStringResource {
            LocalizedStringResource("songs.lyrics_tab.share_more", defaultValue: "ほかの行をタップで範囲を広げる", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞の表示にはログインが必要です — 曲の詳細
        static var lyricsTabSignIn: LocalizedStringResource {
            LocalizedStringResource("songs.lyrics_tab.sign_in", defaultValue: "歌詞の表示にはログインが必要です", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ログインすると、登録済みの曲の歌詞を表示できます。 — 曲の詳細
        static var lyricsTabSignInMessage: LocalizedStringResource {
            LocalizedStringResource("songs.lyrics_tab.sign_in_message", defaultValue: "ログインすると、登録済みの曲の歌詞を表示できます。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 出典: {source} — 曲の詳細 — 引数: source (string)
        static func lyricsTabSource(source: String) -> LocalizedStringResource {
            LocalizedStringResource("songs.lyrics_tab.source", defaultValue: "出典: \(source)", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 補足 — 見出し
        static var note: LocalizedStringResource {
            LocalizedStringResource("songs.note", defaultValue: "補足", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 例: ミリシタ 1 周年記念楽曲 — 楽曲の画面
        static var noteExample: LocalizedStringResource {
            LocalizedStringResource("songs.note_example", defaultValue: "例: ミリシタ 1 周年記念楽曲", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 補足を直す — 楽曲の画面
        static var noteFix: LocalizedStringResource {
            LocalizedStringResource("songs.note_fix", defaultValue: "補足を直す", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 由来や位置づけを 1 文で。曲詳細の曲名の下に表示されます。 — 楽曲の画面
        static var noteFooter: LocalizedStringResource {
            LocalizedStringResource("songs.note_footer", defaultValue: "由来や位置づけを 1 文で。曲詳細の曲名の下に表示されます。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 補足を書く — 楽曲の画面
        static var noteWrite: LocalizedStringResource {
            LocalizedStringResource("songs.note_write", defaultValue: "補足を書く", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// あなたが思うこの曲のペンライト色を投票しませんか？ — 曲の詳細
        static var penlightEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("songs.penlight.empty_message", defaultValue: "あなたが思うこの曲のペンライト色を投票しませんか？", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まだ投票がありません — 曲の詳細
        static var penlightEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("songs.penlight.empty_title", defaultValue: "まだ投票がありません", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 自分の投票 — 曲の詳細
        static var penlightMine: LocalizedStringResource {
            LocalizedStringResource("songs.penlight.mine", defaultValue: "自分の投票", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ペンライト投票 — 曲の詳細
        static var penlightTitle: LocalizedStringResource {
            LocalizedStringResource("songs.penlight.title", defaultValue: "ペンライト投票", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この曲のペンライト色 ・ {count}票 — 曲の詳細 — 引数: count (count)
        static func penlightTotal(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("songs.penlight.total", defaultValue: "この曲のペンライト色 ・ \(count)票", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 投票する — 曲の詳細
        static var penlightVote: LocalizedStringResource {
            LocalizedStringResource("songs.penlight.vote", defaultValue: "投票する", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ペンライト色を投票 — 曲の詳細
        static var penlightVoteColor: LocalizedStringResource {
            LocalizedStringResource("songs.penlight.vote_color", defaultValue: "ペンライト色を投票", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 票 — 数の後ろに付く単位
        static var penlightVotesUnit: LocalizedStringResource {
            LocalizedStringResource("songs.penlight.votes_unit", defaultValue: "票", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 出演者 — 楽曲の画面
        static var performers: LocalizedStringResource {
            LocalizedStringResource("songs.performers", defaultValue: "出演者", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲名で検索 — 検索欄の薄い文字
        static var pickerSearchPrompt: LocalizedStringResource {
            LocalizedStringResource("songs.picker.search_prompt", defaultValue: "曲名で検索", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲を選択 — 曲の詳細
        static var pickerTitle: LocalizedStringResource {
            LocalizedStringResource("songs.picker.title", defaultValue: "曲を選択", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プレイリストに追加 — 曲の詳細
        static var playerAddToPlaylist: LocalizedStringResource {
            LocalizedStringResource("songs.player.add_to_playlist", defaultValue: "プレイリストに追加", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 10 秒戻す — 曲の詳細
        static var playerBack10: LocalizedStringResource {
            LocalizedStringResource("songs.player.back_10", defaultValue: "10 秒戻す", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 5 秒戻す — 曲の詳細
        static var playerBack5: LocalizedStringResource {
            LocalizedStringResource("songs.player.back_5", defaultValue: "5 秒戻す", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲の詳細を開く。下に払うと閉じる — 読み上げ
        static var playerBarDetailA11y: LocalizedStringResource {
            LocalizedStringResource("songs.player.bar_detail.a11y", defaultValue: "曲の詳細を開く。下に払うと閉じる", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞プレイヤーを開く。下に払うと閉じる — 読み上げ
        static var playerBarLyricsA11y: LocalizedStringResource {
            LocalizedStringResource("songs.player.bar_lyrics.a11y", defaultValue: "歌詞プレイヤーを開く。下に払うと閉じる", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 再生画面を開く。下に払うと閉じる — 再生中の欄の読み上げの補足
        static var playerBarOpenA11y: LocalizedStringResource {
            LocalizedStringResource("songs.player.bar_open.a11y", defaultValue: "再生画面を開く。下に払うと閉じる", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 10 秒進める — 曲の詳細
        static var playerForward10: LocalizedStringResource {
            LocalizedStringResource("songs.player.forward_10", defaultValue: "10 秒進める", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 5 秒進める — 曲の詳細
        static var playerForward5: LocalizedStringResource {
            LocalizedStringResource("songs.player.forward_5", defaultValue: "5 秒進める", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コールで震わせる — 再生画面のその他のメニュー
        static var playerHaptics: LocalizedStringResource {
            LocalizedStringResource("songs.player.haptics", defaultValue: "コールで震わせる", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コールで震わせる: オフ — 曲の詳細
        static var playerHapticsOff: LocalizedStringResource {
            LocalizedStringResource("songs.player.haptics_off", defaultValue: "コールで震わせる: オフ", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コールで震わせる: オン — 曲の詳細
        static var playerHapticsOn: LocalizedStringResource {
            LocalizedStringResource("songs.player.haptics_on", defaultValue: "コールで震わせる: オン", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞プレイヤー — 歌詞を曲に合わせて出す画面
        static var playerLyrics: LocalizedStringResource {
            LocalizedStringResource("songs.player.lyrics", defaultValue: "歌詞プレイヤー", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 次の曲 — 曲の詳細
        static var playerNext: LocalizedStringResource {
            LocalizedStringResource("songs.player.next", defaultValue: "次の曲", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この曲の歌詞はまだありません — 曲の詳細
        static var playerNoLyrics: LocalizedStringResource {
            LocalizedStringResource("songs.player.no_lyrics", defaultValue: "この曲の歌詞はまだありません", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この曲はまだ行の時刻が記録されていないので、追従できません。 — 曲の詳細
        static var playerNoTiming: LocalizedStringResource {
            LocalizedStringResource("songs.player.no_timing", defaultValue: "この曲はまだ行の時刻が記録されていないので、追従できません。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲の詳細を開く — 再生画面のその他のメニュー
        static var playerOpenSong: LocalizedStringResource {
            LocalizedStringResource("songs.player.open_song", defaultValue: "曲の詳細を開く", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞 — 再生画面の切り替え
        static var playerPageLyrics: LocalizedStringResource {
            LocalizedStringResource("songs.player.page_lyrics", defaultValue: "歌詞", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// その他 — 再生画面の切り替え。メニューを開く
        static var playerPageMore: LocalizedStringResource {
            LocalizedStringResource("songs.player.page_more", defaultValue: "その他", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 小窓 — 再生画面の切り替え。ピクチャ・イン・ピクチャ
        static var playerPagePip: LocalizedStringResource {
            LocalizedStringResource("songs.player.page_pip", defaultValue: "小窓", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 次の曲 — 再生画面の切り替え
        static var playerPageQueue: LocalizedStringResource {
            LocalizedStringResource("songs.player.page_queue", defaultValue: "次の曲", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 一時停止 — 曲の詳細
        static var playerPause: LocalizedStringResource {
            LocalizedStringResource("songs.player.pause", defaultValue: "一時停止", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ピクチャ・イン・ピクチャで歌詞を出す — 曲の詳細
        static var playerPipStart: LocalizedStringResource {
            LocalizedStringResource("songs.player.pip_start", defaultValue: "ピクチャ・イン・ピクチャで歌詞を出す", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ピクチャ・イン・ピクチャを終える — 曲の詳細
        static var playerPipStop: LocalizedStringResource {
            LocalizedStringResource("songs.player.pip_stop", defaultValue: "ピクチャ・イン・ピクチャを終える", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 再生 — 曲の詳細
        static var playerPlay: LocalizedStringResource {
            LocalizedStringResource("songs.player.play", defaultValue: "再生", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 試聴 — 残り時間の前に添える印。30 秒の試聴のとき
        static var playerPreviewMark: LocalizedStringResource {
            LocalizedStringResource("songs.player.preview_mark", defaultValue: "試聴", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 前の曲 — 曲の詳細
        static var playerPrevious: LocalizedStringResource {
            LocalizedStringResource("songs.player.previous", defaultValue: "前の曲", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// くり返す — いまの区切り (サビなど) をくり返すボタン
        static var playerRepeat: LocalizedStringResource {
            LocalizedStringResource("songs.player.repeat", defaultValue: "くり返す", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// くり返し中 — 区切りをくり返している間のボタン
        static var playerRepeating: LocalizedStringResource {
            LocalizedStringResource("songs.player.repeating", defaultValue: "くり返し中", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 停止 — 曲の詳細
        static var playerStop: LocalizedStringResource {
            LocalizedStringResource("songs.player.stop", defaultValue: "停止", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 一緒に — 歌詞をそのまま一緒に歌うコール。小さい窓に出る
        static var playerTogether: LocalizedStringResource {
            LocalizedStringResource("songs.player.together", defaultValue: "一緒に", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 自動再生 — 曲の詳細
        static var queueAutoplay: LocalizedStringResource {
            LocalizedStringResource("songs.queue.autoplay", defaultValue: "自動再生", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 自動再生: オフ — 曲の詳細
        static var queueAutoplayOff: LocalizedStringResource {
            LocalizedStringResource("songs.queue.autoplay_off", defaultValue: "自動再生: オフ", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 積んだ曲で終わります — 曲の詳細
        static var queueAutoplayOffNote: LocalizedStringResource {
            LocalizedStringResource("songs.queue.autoplay_off_note", defaultValue: "積んだ曲で終わります", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 自動再生: オン — 曲の詳細
        static var queueAutoplayOn: LocalizedStringResource {
            LocalizedStringResource("songs.queue.autoplay_on", defaultValue: "自動再生: オン", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 終わったら似た曲を続けて流します — 曲の詳細
        static var queueAutoplayOnNote: LocalizedStringResource {
            LocalizedStringResource("songs.queue.autoplay_on_note", defaultValue: "終わったら似た曲を続けて流します", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 似た曲を続けて流す — 次に流れる曲のいちばん上の切り替え
        static var queueAutoplaySimilar: LocalizedStringResource {
            LocalizedStringResource("songs.queue.autoplay_similar", defaultValue: "似た曲を続けて流す", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// このあとの曲はありません。 — 次に流れる曲が無いとき
        static var queueEmpty: LocalizedStringResource {
            LocalizedStringResource("songs.queue.empty", defaultValue: "このあとの曲はありません。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 下へ — 次に流れる曲の行の操作
        static var queueMoveDownA11y: LocalizedStringResource {
            LocalizedStringResource("songs.queue.move_down.a11y", defaultValue: "下へ", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 上へ — 次に流れる曲の行の操作
        static var queueMoveUpA11y: LocalizedStringResource {
            LocalizedStringResource("songs.queue.move_up.a11y", defaultValue: "上へ", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この曲へ送る — 読み上げ
        static var queueSkipToA11y: LocalizedStringResource {
            LocalizedStringResource("songs.queue.skip_to.a11y", defaultValue: "この曲へ送る", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 次に流れる曲 — 曲の詳細
        static var queueTitle: LocalizedStringResource {
            LocalizedStringResource("songs.queue.title", defaultValue: "次に流れる曲", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 保存 — 曲の詳細
        static var save: LocalizedStringResource {
            LocalizedStringResource("songs.save", defaultValue: "保存", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 保存できませんでした — 失敗の見出し
        static var saveFailed: LocalizedStringResource {
            LocalizedStringResource("songs.save_failed", defaultValue: "保存できませんでした", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// こんな探し方も — 楽曲の画面
        static var searchExamples: LocalizedStringResource {
            LocalizedStringResource("songs.search.examples", defaultValue: "こんな探し方も", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 最近 — 楽曲の画面
        static var searchRecent: LocalizedStringResource {
            LocalizedStringResource("songs.search.recent", defaultValue: "最近", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count} 名 — 歌唱者の人数 — 引数: count (count)
        static func singersCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("songs.singers_count", defaultValue: "\(count) 名", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲 — 見出し・数の単位
        static var song: LocalizedStringResource {
            LocalizedStringResource("songs.song", defaultValue: "曲", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 出典 — 楽曲の画面
        static var source: LocalizedStringResource {
            LocalizedStringResource("songs.source", defaultValue: "出典", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公式の告知や CD のクレジットなど、確かめられるものを書いてください。確認の目安にします。 — 楽曲の画面
        static var sourceFooter: LocalizedStringResource {
            LocalizedStringResource("songs.source_footer", defaultValue: "公式の告知や CD のクレジットなど、確かめられるものを書いてください。確認の目安にします。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公式サイトの URL など — 楽曲の画面
        static var sourcePrompt: LocalizedStringResource {
            LocalizedStringResource("songs.source_prompt", defaultValue: "公式サイトの URL など", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 行の編集を終了 — 曲の詳細
        static var structureFinish: LocalizedStringResource {
            LocalizedStringResource("songs.structure.finish", defaultValue: "行の編集を終了", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 語をタップすると、その語の前で行を切り離します。行の右下の鎖のボタンで次の行とくっつけます。歌詞の文字は変わりません。 — 曲の詳細
        static var structureHint: LocalizedStringResource {
            LocalizedStringResource("songs.structure.hint", defaultValue: "語をタップすると、その語の前で行を切り離します。行の右下の鎖のボタンで次の行とくっつけます。歌詞の文字は変わりません。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 次の行とくっつける — 曲の詳細
        static var structureJoinNext: LocalizedStringResource {
            LocalizedStringResource("songs.structure.join_next", defaultValue: "次の行とくっつける", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「{text}」 — 読み仮名を付ける字の候補 — 引数: text (string)
        static func structureRubyBase(text: String) -> LocalizedStringResource {
            LocalizedStringResource("songs.structure.ruby_base", defaultValue: "「\(text)」", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「{text}」(いま) — いま読み仮名が付いている字 — 引数: text (string)
        static func structureRubyBaseNow(text: String) -> LocalizedStringResource {
            LocalizedStringResource("songs.structure.ruby_base_now", defaultValue: "「\(text)」(いま)", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「{reading}」を振る字 — 読み仮名を付ける漢字を選ぶ窓の題 — 引数: reading (string)
        static func structureRubyBaseTitle(reading: String) -> LocalizedStringResource {
            LocalizedStringResource("songs.structure.ruby_base_title", defaultValue: "「\(reading)」を振る字", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「{reading}」をルビにしない — 読み仮名を普通の文字に戻す — 引数: reading (string)
        static func structureRubyOff(reading: String) -> LocalizedStringResource {
            LocalizedStringResource("songs.structure.ruby_off", defaultValue: "「\(reading)」をルビにしない", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「{reading}」をルビにする — 括弧の中の読みを漢字の上に出す — 引数: reading (string)
        static func structureRubyOn(reading: String) -> LocalizedStringResource {
            LocalizedStringResource("songs.structure.ruby_on", defaultValue: "「\(reading)」をルビにする", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「{reading}」を振る字を選ぶ — 読み仮名を付ける漢字を選ぶ — 引数: reading (string)
        static func structureRubyPick(reading: String) -> LocalizedStringResource {
            LocalizedStringResource("songs.structure.ruby_pick", defaultValue: "「\(reading)」を振る字を選ぶ", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞の行を直す・区切る — 曲の詳細
        static var structureStart: LocalizedStringResource {
            LocalizedStringResource("songs.structure.start", defaultValue: "歌詞の行を直す・区切る", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグ — 楽曲の画面
        static var tag: LocalizedStringResource {
            LocalizedStringResource("songs.tag", defaultValue: "タグ", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 回 — 披露の回数の単位
        static var timesUnit: LocalizedStringResource {
            LocalizedStringResource("songs.times_unit", defaultValue: "回", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全員を選ぶ — 曲の詳細
        static var timingAllSingers: LocalizedStringResource {
            LocalizedStringResource("songs.timing.all_singers", defaultValue: "全員を選ぶ", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name}で塗る — 読み上げ — 引数: name (string)
        static func timingBrushA11y(name: String) -> LocalizedStringResource {
            LocalizedStringResource("songs.timing.brush.a11y", defaultValue: "\(name)で塗る", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 最後まで記録しました。行をタップすると、そこから押し直せます。 — 曲の詳細
        static var timingCursorDone: LocalizedStringResource {
            LocalizedStringResource("songs.timing.cursor_done", defaultValue: "最後まで記録しました。行をタップすると、そこから押し直せます。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まだ時刻がありません — 曲の詳細
        static var timingCursorEmpty: LocalizedStringResource {
            LocalizedStringResource("songs.timing.cursor_empty", defaultValue: "まだ時刻がありません", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 次の行にする — 曲の詳細
        static var timingCursorNext: LocalizedStringResource {
            LocalizedStringResource("songs.timing.cursor_next", defaultValue: "次の行にする", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 記録済み・押すと上書き — 曲の詳細
        static var timingCursorOverwrite: LocalizedStringResource {
            LocalizedStringResource("songs.timing.cursor_overwrite", defaultValue: "記録済み・押すと上書き", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 前の行にする — 曲の詳細
        static var timingCursorPrevious: LocalizedStringResource {
            LocalizedStringResource("songs.timing.cursor_previous", defaultValue: "前の行にする", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 次に記録する行 — 曲の詳細
        static var timingCursorTitle: LocalizedStringResource {
            LocalizedStringResource("songs.timing.cursor_title", defaultValue: "次に記録する行", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 保存せずに閉じる — 曲の詳細
        static var timingDiscard: LocalizedStringResource {
            LocalizedStringResource("songs.timing.discard", defaultValue: "保存せずに閉じる", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 保存せずに閉じますか？ — 曲の詳細
        static var timingDiscardTitle: LocalizedStringResource {
            LocalizedStringResource("songs.timing.discard_title", defaultValue: "保存せずに閉じますか？", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 最後まで記録しました — 曲の詳細
        static var timingDone: LocalizedStringResource {
            LocalizedStringResource("songs.timing.done", defaultValue: "最後まで記録しました", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// -0.1秒 — 曲の詳細
        static var timingEarlier: LocalizedStringResource {
            LocalizedStringResource("songs.timing.earlier", defaultValue: "-0.1秒", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 時刻とパートを編集 — 歌詞の編集のメニュー
        static var timingEditMenu: LocalizedStringResource {
            LocalizedStringResource("songs.timing.edit_menu", defaultValue: "時刻とパートを編集", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 括弧の中「{text}」を消す — 読み上げ — 引数: text (string)
        static func timingEraseAsideA11y(text: String) -> LocalizedStringResource {
            LocalizedStringResource("songs.timing.erase_aside.a11y", defaultValue: "括弧の中「\(text)」を消す", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コール「{call}」の所を消す — 読み上げ — 引数: call (string)
        static func timingEraseCallA11y(call: String) -> LocalizedStringResource {
            LocalizedStringResource("songs.timing.erase_call.a11y", defaultValue: "コール「\(call)」の所を消す", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 行まるごと消す — 曲の詳細
        static var timingEraseLine: LocalizedStringResource {
            LocalizedStringResource("songs.timing.erase_line", defaultValue: "行まるごと消す", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 消しゴム — 曲の詳細
        static var timingEraser: LocalizedStringResource {
            LocalizedStringResource("songs.timing.eraser", defaultValue: "消しゴム", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 帯をタップして選ぶと、前後に寄せられます。地をなぞって戻すと、そこから押し直せます。 — 曲の詳細
        static var timingHintBand: LocalizedStringResource {
            LocalizedStringResource("songs.timing.hint_band", defaultValue: "帯をタップして選ぶと、前後に寄せられます。地をなぞって戻すと、そこから押し直せます。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コールをタップして選ぶと、前後に寄せられます。 — 曲の詳細
        static var timingHintCalls: LocalizedStringResource {
            LocalizedStringResource("songs.timing.hint_calls", defaultValue: "コールをタップして選ぶと、前後に寄せられます。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 行をタップすると、その行から記録します。押すたびに次の行へ進みます。 — 曲の詳細
        static var timingHintLines: LocalizedStringResource {
            LocalizedStringResource("songs.timing.hint_lines", defaultValue: "行をタップすると、その行から記録します。押すたびに次の行へ進みます。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 行をタップして選び、語をタップ・なぞるか、括弧・コールの印か刷毛で塗ります。もう一度で外れます。 — 曲の詳細
        static var timingHintPartsList: LocalizedStringResource {
            LocalizedStringResource("songs.timing.hint_parts_list", defaultValue: "行をタップして選び、語をタップ・なぞるか、括弧・コールの印か刷毛で塗ります。もう一度で外れます。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// いま歌っている行を塗ります。過ぎた行はタップするとそこへ戻って聴き直せます。語をタップ・なぞるか、括弧・コールの印か刷毛で塗ります。 — 曲の詳細
        static var timingHintPartsLive: LocalizedStringResource {
            LocalizedStringResource("songs.timing.hint_parts_live", defaultValue: "いま歌っている行を塗ります。過ぎた行はタップするとそこへ戻って聴き直せます。語をタップ・なぞるか、括弧・コールの印か刷毛で塗ります。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 編集を続ける — 曲の詳細
        static var timingKeepEditing: LocalizedStringResource {
            LocalizedStringResource("songs.timing.keep_editing", defaultValue: "編集を続ける", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// パート — 誰が歌うかを塗る段
        static var timingLaneParts: LocalizedStringResource {
            LocalizedStringResource("songs.timing.lane_parts", defaultValue: "パート", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// +0.1秒 — 曲の詳細
        static var timingLater: LocalizedStringResource {
            LocalizedStringResource("songs.timing.later", defaultValue: "+0.1秒", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// リアルタイム — 再生に合わせて塗る見方
        static var timingLive: LocalizedStringResource {
            LocalizedStringResource("songs.timing.live", defaultValue: "リアルタイム", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// メインに戻す — 被せの行を主の行に戻す
        static var timingMain: LocalizedStringResource {
            LocalizedStringResource("songs.timing.main", defaultValue: "メインに戻す", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 次に記録 — 次に時刻を記録する行の印
        static var timingNextMark: LocalizedStringResource {
            LocalizedStringResource("songs.timing.next_mark", defaultValue: "次に記録", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 1 人に戻す — 曲の詳細
        static var timingOneSinger: LocalizedStringResource {
            LocalizedStringResource("songs.timing.one_singer", defaultValue: "1 人に戻す", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 被せにする — 主の歌に重なって歌う行にする
        static var timingOverlay: LocalizedStringResource {
            LocalizedStringResource("songs.timing.overlay", defaultValue: "被せにする", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 括弧の中「{text}」を塗る — 読み上げ — 引数: text (string)
        static func timingPaintAsideA11y(text: String) -> LocalizedStringResource {
            LocalizedStringResource("songs.timing.paint_aside.a11y", defaultValue: "括弧の中「\(text)」を塗る", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コール「{call}」の所を塗る — 読み上げ — 引数: call (string)
        static func timingPaintCallA11y(call: String) -> LocalizedStringResource {
            LocalizedStringResource("songs.timing.paint_call.a11y", defaultValue: "コール「\(call)」の所を塗る", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 行まるごと塗る — 曲の詳細
        static var timingPaintLine: LocalizedStringResource {
            LocalizedStringResource("songs.timing.paint_line", defaultValue: "行まるごと塗る", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コールの頭で押す — 曲の詳細
        static var timingPressCall: LocalizedStringResource {
            LocalizedStringResource("songs.timing.press_call", defaultValue: "コールの頭で押す", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コールの頭で押し直す — 曲の詳細
        static var timingPressCallAgain: LocalizedStringResource {
            LocalizedStringResource("songs.timing.press_call_again", defaultValue: "コールの頭で押し直す", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌い出しで押す — 曲の詳細
        static var timingPressLine: LocalizedStringResource {
            LocalizedStringResource("songs.timing.press_line", defaultValue: "歌い出しで押す", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌い出しで押し直す — 曲の詳細
        static var timingPressLineAgain: LocalizedStringResource {
            LocalizedStringResource("songs.timing.press_line_again", defaultValue: "歌い出しで押し直す", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タイミングを記録する — 曲の詳細
        static var timingRecord: LocalizedStringResource {
            LocalizedStringResource("songs.timing.record", defaultValue: "タイミングを記録する", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この行から記録します — 読み上げ
        static var timingRecordFromA11y: LocalizedStringResource {
            LocalizedStringResource("songs.timing.record_from.a11y", defaultValue: "この行から記録します", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// やり直す — 戻した操作をもう一度行う
        static var timingRedo: LocalizedStringResource {
            LocalizedStringResource("songs.timing.redo", defaultValue: "やり直す", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この行から再生して押し直す — 曲の詳細
        static var timingRetake: LocalizedStringResource {
            LocalizedStringResource("songs.timing.retake", defaultValue: "この行から再生して押し直す", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 前の行と同じ人にする — 曲の詳細
        static var timingSameAsPrevious: LocalizedStringResource {
            LocalizedStringResource("songs.timing.same_as_previous", defaultValue: "前の行と同じ人にする", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 一緒に歌う — 2 人以上で歌う所を塗る
        static var timingSingTogether: LocalizedStringResource {
            LocalizedStringResource("songs.timing.sing_together", defaultValue: "一緒に歌う", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タイミング・パートを編集 — 曲の詳細
        static var timingStart: LocalizedStringResource {
            LocalizedStringResource("songs.timing.start", defaultValue: "タイミング・パートを編集", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タイミング編集 — 曲の詳細
        static var timingTitle: LocalizedStringResource {
            LocalizedStringResource("songs.timing.title", defaultValue: "タイミング編集", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 再生位置に合わせる — 曲の詳細
        static var timingToPlayhead: LocalizedStringResource {
            LocalizedStringResource("songs.timing.to_playhead", defaultValue: "再生位置に合わせる", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 一緒に歌う人に足す・外す — 読み上げ
        static var timingToggleSingerA11y: LocalizedStringResource {
            LocalizedStringResource("songs.timing.toggle_singer.a11y", defaultValue: "一緒に歌う人に足す・外す", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タイミングを記録できません — 曲の詳細
        static var timingUnavailable: LocalizedStringResource {
            LocalizedStringResource("songs.timing.unavailable", defaultValue: "タイミングを記録できません", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 取り消す — 直前の操作を 1 つ戻す
        static var timingUndo: LocalizedStringResource {
            LocalizedStringResource("songs.timing.undo", defaultValue: "取り消す", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全体曲 — 全員で歌う曲
        static var typeAll: LocalizedStringResource {
            LocalizedStringResource("songs.type.all", defaultValue: "全体曲", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// カバー — 楽曲の画面
        static var typeCover: LocalizedStringResource {
            LocalizedStringResource("songs.type.cover", defaultValue: "カバー", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ソロ — 楽曲の画面
        static var typeSolo: LocalizedStringResource {
            LocalizedStringResource("songs.type.solo", defaultValue: "ソロ", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タイアップ — 楽曲の画面
        static var typeTieIn: LocalizedStringResource {
            LocalizedStringResource("songs.type.tie_in", defaultValue: "タイアップ", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 参考動画を追加 — 編集の記録に残る題
        static var videoAdd: LocalizedStringResource {
            LocalizedStringResource("songs.video.add", defaultValue: "参考動画を追加", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 動画 — 参考動画を足すボタン。幅が狭い
        static var videoAddShort: LocalizedStringResource {
            LocalizedStringResource("songs.video.add_short", defaultValue: "動画", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 投稿者: {name} — 曲の詳細 — 引数: name (string)
        static func videoAuthor(name: String) -> LocalizedStringResource {
            LocalizedStringResource("songs.video.author", defaultValue: "投稿者: \(name)", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// リンクをコピー — 曲の詳細
        static var videoCopyLink: LocalizedStringResource {
            LocalizedStringResource("songs.video.copy_link", defaultValue: "リンクをコピー", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 参考動画を編集 — 楽曲の画面
        static var videoEdit: LocalizedStringResource {
            LocalizedStringResource("songs.video.edit", defaultValue: "参考動画を編集", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 最初の1本を投稿しませんか？ — 曲の詳細
        static var videoEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("songs.video.empty_message", defaultValue: "最初の1本を投稿しませんか？", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 参考動画はまだありません — 曲の詳細
        static var videoEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("songs.video.empty_title", defaultValue: "参考動画はまだありません", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// YouTube の URL を入力してください — 楽曲の画面
        static var videoNeedUrl: LocalizedStringResource {
            LocalizedStringResource("songs.video.need_url", defaultValue: "YouTube の URL を入力してください", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// メモ (任意) — 楽曲の画面
        static var videoNote: LocalizedStringResource {
            LocalizedStringResource("songs.video.note", defaultValue: "メモ (任意)", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// どの公演の映像かなどの補足。メモ {count}/{max} 文字 — 楽曲の画面 — 引数: count (int), max (int)
        static func videoNoteFooter(count: Int, max: Int) -> LocalizedStringResource {
            LocalizedStringResource("songs.video.note_footer", defaultValue: "どの公演の映像かなどの補足。メモ \(String(count))/\(String(max)) 文字", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// メモは {max} 文字以内で入力してください — 楽曲の画面 — 引数: max (int)
        static func videoNoteTooLong(max: Int) -> LocalizedStringResource {
            LocalizedStringResource("songs.video.note_too_long", defaultValue: "メモは \(String(max)) 文字以内で入力してください", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {title} を小窓で再生 — 読み上げ — 引数: title (string)
        static func videoPlaySmallA11y(title: String) -> LocalizedStringResource {
            LocalizedStringResource("songs.video.play_small.a11y", defaultValue: "\(title) を小窓で再生", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 参考動画を投稿 — 楽曲の画面
        static var videoPost: LocalizedStringResource {
            LocalizedStringResource("songs.video.post", defaultValue: "参考動画を投稿", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 動画を投稿 — 曲の詳細
        static var videoPostShort: LocalizedStringResource {
            LocalizedStringResource("songs.video.post_short", defaultValue: "動画を投稿", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 動画タイトル — 楽曲の画面
        static var videoTitle: LocalizedStringResource {
            LocalizedStringResource("songs.video.title", defaultValue: "動画タイトル", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タイトルは {max} 文字以内で入力してください — 楽曲の画面 — 引数: max (int)
        static func videoTitleTooLong(max: Int) -> LocalizedStringResource {
            LocalizedStringResource("songs.video.title_too_long", defaultValue: "タイトルは \(String(max)) 文字以内で入力してください", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 動画 URL — 楽曲の画面
        static var videoUrl: LocalizedStringResource {
            LocalizedStringResource("songs.video.url", defaultValue: "動画 URL", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// YouTube の watch / youtu.be / shorts / embed URL に対応。 — 楽曲の画面
        static var videoUrlFooter: LocalizedStringResource {
            LocalizedStringResource("songs.video.url_footer", defaultValue: "YouTube の watch / youtu.be / shorts / embed URL に対応。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// カード所持の記録 — 保存できなかった操作の名前
        static var writeCard: LocalizedStringResource {
            LocalizedStringResource("songs.write.card", defaultValue: "カード所持の記録", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// お気に入りの切り替え — 保存できなかった操作の名前
        static var writeFavorite: LocalizedStringResource {
            LocalizedStringResource("songs.write.favorite", defaultValue: "お気に入りの切り替え", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ここ好きの記録 — 保存できなかった操作の名前
        static var writeLike: LocalizedStringResource {
            LocalizedStringResource("songs.write.like", defaultValue: "ここ好きの記録", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ブログ — 曲の詳細
        static var writerBlog: LocalizedStringResource {
            LocalizedStringResource("songs.writer.blog", defaultValue: "ブログ", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 書き手の ID、{id} — 読み上げ — 引数: id (string)
        static func writerCurrentA11y(id: String) -> LocalizedStringResource {
            LocalizedStringResource("songs.writer.current.a11y", defaultValue: "書き手の ID、\(id)", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ID を決められませんでした — 曲の詳細
        static var writerFailed: LocalizedStringResource {
            LocalizedStringResource("songs.writer.failed", defaultValue: "ID を決められませんでした", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 書き手の ID — 曲の詳細
        static var writerId: LocalizedStringResource {
            LocalizedStringResource("songs.writer.id", defaultValue: "書き手の ID", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ブログを書くと、あなたのページができます。そのページの住所になる ID です。 — 曲の詳細
        static var writerMessage: LocalizedStringResource {
            LocalizedStringResource("songs.writer.message", defaultValue: "ブログを書くと、あなたのページができます。そのページの住所になる ID です。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ブログを公開すると、あなたのページができます。そのページの住所になる ID を決めてください。 — 曲の詳細
        static var writerMessagePublish: LocalizedStringResource {
            LocalizedStringResource("songs.writer.message_publish", defaultValue: "ブログを公開すると、あなたのページができます。そのページの住所になる ID を決めてください。", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 書き手の ID はまだありません — 読み上げ
        static var writerNoneA11y: LocalizedStringResource {
            LocalizedStringResource("songs.writer.none.a11y", defaultValue: "書き手の ID はまだありません", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 決めたあと 1 回はすぐに変えられます。そのあとは 30 日に 1 回です — 曲の詳細
        static var writerPointChange: LocalizedStringResource {
            LocalizedStringResource("songs.writer.point_change", defaultValue: "決めたあと 1 回はすぐに変えられます。そのあとは 30 日に 1 回です", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// あとで決めてもかまいません。ブログを初めて公開するときに、もう一度聞きます — 曲の詳細
        static var writerPointLater: LocalizedStringResource {
            LocalizedStringResource("songs.writer.point_later", defaultValue: "あとで決めてもかまいません。ブログを初めて公開するときに、もう一度聞きます", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// あなたの書き手のページの住所 (URL) になり、ページの名前の下にも出ます — 曲の詳細
        static var writerPointUrl: LocalizedStringResource {
            LocalizedStringResource("songs.writer.point_url", defaultValue: "あなたの書き手のページの住所 (URL) になり、ページの名前の下にも出ます", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 書き手の ID を決める — ブログを書く人の ID
        static var writerTitle: LocalizedStringResource {
            LocalizedStringResource("songs.writer.title", defaultValue: "書き手の ID を決める", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 書き手の ID を変える — 曲の詳細
        static var writerTitleChange: LocalizedStringResource {
            LocalizedStringResource("songs.writer.title_change", defaultValue: "書き手の ID を変える", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公開の前に ID を決める — 曲の詳細
        static var writerTitlePublish: LocalizedStringResource {
            LocalizedStringResource("songs.writer.title_publish", defaultValue: "公開の前に ID を決める", table: "Songs", locale: L10n.locale, bundle: L10n.bundle)
        }
    }
}
