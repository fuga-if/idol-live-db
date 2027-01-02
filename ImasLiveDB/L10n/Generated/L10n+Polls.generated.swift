// 生成物: i18n/catalog/polls.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/polls.json の文言 (表 Polls)
    enum Polls {
        /// カテゴリ — みんなの投票
        static var category: LocalizedStringResource {
            LocalizedStringResource("polls.category", defaultValue: "カテゴリ", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 消せませんでした。時間をおいてもう一度試してください — みんなの投票
        static var commentDeleteFailed: LocalizedStringResource {
            LocalizedStringResource("polls.comment.delete_failed", defaultValue: "消せませんでした。時間をおいてもう一度試してください", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ♥ を付けられませんでした。時間をおいてもう一度試してください — みんなの投票
        static var commentLikeFailed: LocalizedStringResource {
            LocalizedStringResource("polls.comment.like_failed", defaultValue: "♥ を付けられませんでした。時間をおいてもう一度試してください", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 通信できませんでした。電波のよい所でもう一度送ってください — みんなの投票
        static var commentOffline: LocalizedStringResource {
            LocalizedStringResource("polls.comment.offline", defaultValue: "通信できませんでした。電波のよい所でもう一度送ってください", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 通報できませんでした — みんなの投票
        static var commentReportFailed: LocalizedStringResource {
            LocalizedStringResource("polls.comment.report_failed", defaultValue: "通報できませんでした", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 通報できませんでした。時間をおいてもう一度試してください — みんなの投票
        static var commentReportFailedRetry: LocalizedStringResource {
            LocalizedStringResource("polls.comment.report_failed_retry", defaultValue: "通報できませんでした。時間をおいてもう一度試してください", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 送れませんでした — コメントを送れなかった
        static var commentSendFailed: LocalizedStringResource {
            LocalizedStringResource("polls.comment.send_failed", defaultValue: "送れませんでした", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 投票先 — コメントを書いた人の投票先の名前が引けないとき
        static var commentVotedFor: LocalizedStringResource {
            LocalizedStringResource("polls.comment.voted_for", defaultValue: "投票先", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 候補を追加 — みんなの投票
        static var createAddCandidate: LocalizedStringResource {
            LocalizedStringResource("polls.create.add_candidate", defaultValue: "候補を追加", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲から足す — お題を作る画面 (披露の候補を公演で決める)
        static var createAddFromSong: LocalizedStringResource {
            LocalizedStringResource("polls.create.add_from_song", defaultValue: "曲から足す", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演を足す — お題を作る画面 (披露の候補を公演で決める)
        static var createAddShow: LocalizedStringResource {
            LocalizedStringResource("polls.create.add_show", defaultValue: "公演を足す", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 候補アイドル — 画面の題
        static var createCandidateIdols: LocalizedStringResource {
            LocalizedStringResource("polls.create.candidate_idols", defaultValue: "候補アイドル", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 候補 {count}曲（{max}曲まで） — お題を作る画面 (披露の候補を公演で決める) — 引数: count (count), max (int)
        static func createCandidateSongs(count: Int, max: Int) -> LocalizedStringResource {
            LocalizedStringResource("polls.create.candidate_songs", defaultValue: "候補 \(count)曲（\(String(max))曲まで）", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 投票候補 — みんなの投票
        static var createCandidates: LocalizedStringResource {
            LocalizedStringResource("polls.create.candidates", defaultValue: "投票候補", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「候補を追加」から選んでください — みんなの投票
        static var createCandidatesEmpty: LocalizedStringResource {
            LocalizedStringResource("polls.create.candidates_empty", defaultValue: "「候補を追加」から選んでください", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// すべて外す — お題を作る画面 (披露の候補を公演で決める)
        static var createClearAll: LocalizedStringResource {
            LocalizedStringResource("polls.create.clear_all", defaultValue: "すべて外す", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}日間 — 投票を受け付ける日数 — 引数: count (count)
        static func createDays(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("polls.create.days", defaultValue: "\(count)日間", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 補足やルールがあれば（任意） — みんなの投票
        static var createDescriptionPrompt: LocalizedStringResource {
            LocalizedStringResource("polls.create.description_prompt", defaultValue: "補足やルールがあれば（任意）", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 作成に失敗しました。時間をおいて再試行してください。 — みんなの投票
        static var createFailed: LocalizedStringResource {
            LocalizedStringResource("polls.create.failed", defaultValue: "作成に失敗しました。時間をおいて再試行してください。", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 説明（任意） — みんなの投票
        static var createFieldDescription: LocalizedStringResource {
            LocalizedStringResource("polls.create.field_description", defaultValue: "説明（任意）", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 主役（任意） — お題の主役 (このアイドル・この曲についてのお題)
        static var createFieldSubject: LocalizedStringResource {
            LocalizedStringResource("polls.create.field_subject", defaultValue: "主役（任意）", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タイトル — お題の題を入れる欄
        static var createFieldTitle: LocalizedStringResource {
            LocalizedStringResource("polls.create.field_title", defaultValue: "タイトル", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 伏せると、締切まで票数と順位が誰にも見えません。 — みんなの投票
        static var createHideRankNote: LocalizedStringResource {
            LocalizedStringResource("polls.create.hide_rank_note", defaultValue: "伏せると、締切まで票数と順位が誰にも見えません。", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// お題を作って、みんなに推しを投票してもらおう。期間中は誰でも{max}票まで投票できます。 — みんなの投票 — 引数: max (int)
        static func createIntro(max: Int) -> LocalizedStringResource {
            LocalizedStringResource("polls.create.intro", defaultValue: "お題を作って、みんなに推しを投票してもらおう。期間中は誰でも\(String(max))票まで投票できます。", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 候補は2件以上必要です。 — みんなの投票
        static var createNeedTwo: LocalizedStringResource {
            LocalizedStringResource("polls.create.need_two", defaultValue: "候補は2件以上必要です。", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 候補は{max}曲までです — お題を作る画面 (披露の候補を公演で決める) — 引数: max (int)
        static func createOverLimit(max: Int) -> LocalizedStringResource {
            LocalizedStringResource("polls.create.over_limit", defaultValue: "候補は\(String(max))曲までです", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 募集期間 — みんなの投票
        static var createPeriod: LocalizedStringResource {
            LocalizedStringResource("polls.create.period", defaultValue: "募集期間", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 1つ選んでください — みんなの投票
        static var createPickOne: LocalizedStringResource {
            LocalizedStringResource("polls.create.pick_one", defaultValue: "1つ選んでください", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 1つ以上選択してください — みんなの投票
        static var createPickSome: LocalizedStringResource {
            LocalizedStringResource("polls.create.pick_some", defaultValue: "1つ以上選択してください", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {picked} / {total}曲が候補 — お題を作る画面 (披露の候補を公演で決める) — 引数: picked (int), total (int)
        static func createPickedSongs(picked: Int, total: Int) -> LocalizedStringResource {
            LocalizedStringResource("polls.create.picked_songs", defaultValue: "\(String(picked)) / \(String(total))曲が候補", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 順位 — 順位を伏せるかの欄の見出し
        static var createRank: LocalizedStringResource {
            LocalizedStringResource("polls.create.rank", defaultValue: "順位", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 候補から外す — みんなの投票
        static var createRemoveCandidate: LocalizedStringResource {
            LocalizedStringResource("polls.create.remove_candidate", defaultValue: "候補から外す", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 種類を選ぶと、ここに出ます — みんなの投票
        static var createSampleKind: LocalizedStringResource {
            LocalizedStringResource("polls.create.sample_kind", defaultValue: "種類を選ぶと、ここに出ます", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// お題のタイトル — 見本に出す仮の題
        static var createSampleTitle: LocalizedStringResource {
            LocalizedStringResource("polls.create.sample_title", defaultValue: "お題のタイトル", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全て — 候補の範囲
        static var createScopeAll: LocalizedStringResource {
            LocalizedStringResource("polls.create.scope_all", defaultValue: "全て", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全{target}から自由に投票できます。 — target は投票対象の種類の名前 (コアの語) — 引数: target (core)
        static func createScopeAllNote(target: String) -> LocalizedStringResource {
            LocalizedStringResource("polls.create.scope_all_note", defaultValue: "全\(target)から自由に投票できます。", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// チェックしたブランドの{target}だけが候補になります。複数選択可。 — target は投票対象の種類の名前 (コアの語) — 引数: target (core)
        static func createScopeBrandNote(target: String) -> LocalizedStringResource {
            LocalizedStringResource("polls.create.scope_brand_note", defaultValue: "チェックしたブランドの\(target)だけが候補になります。複数選択可。", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 候補指定 — 候補の範囲
        static var createScopeManual: LocalizedStringResource {
            LocalizedStringResource("polls.create.scope_manual", defaultValue: "候補指定", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演を指定 — お題を作る画面 (披露の候補を公演で決める)
        static var createScopeShows: LocalizedStringResource {
            LocalizedStringResource("polls.create.scope_shows", defaultValue: "公演を指定", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「公演を指定」にしなければ、すべてのライブから投票できます。 — お題を作る画面 (披露の候補を公演で決める)
        static var createScopeShowsNote: LocalizedStringResource {
            LocalizedStringResource("polls.create.scope_shows_note", defaultValue: "「公演を指定」にしなければ、すべてのライブから投票できます。", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// すべて候補にする — お題を作る画面 (披露の候補を公演で決める)
        static var createSelectAll: LocalizedStringResource {
            LocalizedStringResource("polls.create.select_all", defaultValue: "すべて候補にする", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}件選択中 — みんなの投票 — 引数: count (count)
        static func createSelectedCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("polls.create.selected_count", defaultValue: "\(count)件選択中", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「公演を足す」から選んでください — お題を作る画面 (披露の候補を公演で決める)
        static var createShowsEmpty: LocalizedStringResource {
            LocalizedStringResource("polls.create.shows_empty", defaultValue: "「公演を足す」から選んでください", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブを押すと、セトリから曲を外せます。 — お題を作る画面 (披露の候補を公演で決める)
        static var createShowsHint: LocalizedStringResource {
            LocalizedStringResource("polls.create.shows_hint", defaultValue: "ライブを押すと、セトリから曲を外せます。", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演を選ぶ — お題を作る画面 (披露の候補を公演で決める)
        static var createShowsTitle: LocalizedStringResource {
            LocalizedStringResource("polls.create.shows_title", defaultValue: "公演を選ぶ", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 主役 — 主役を選ぶ画面の題
        static var createSubject: LocalizedStringResource {
            LocalizedStringResource("polls.create.subject", defaultValue: "主役", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 主役の種類 — みんなの投票
        static var createSubjectKind: LocalizedStringResource {
            LocalizedStringResource("polls.create.subject_kind", defaultValue: "主役の種類", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 選ばない — みんなの投票
        static var createSubjectNone: LocalizedStringResource {
            LocalizedStringResource("polls.create.subject_none", defaultValue: "選ばない", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 主役を外す — みんなの投票
        static var createSubjectRemove: LocalizedStringResource {
            LocalizedStringResource("polls.create.subject_remove", defaultValue: "主役を外す", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name}（{kind}） — 選んだ主役。kind は種類の名前 (コアの語) — 引数: name (string), kind (core)
        static func createSubjectValue(name: String, kind: String) -> LocalizedStringResource {
            LocalizedStringResource("polls.create.subject_value", defaultValue: "\(name)（\(kind)）", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 投票対象 — みんなの投票
        static var createTarget: LocalizedStringResource {
            LocalizedStringResource("polls.create.target", defaultValue: "投票対象", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 何に投票してもらうか選んでください — みんなの投票
        static var createTargetHint: LocalizedStringResource {
            LocalizedStringResource("polls.create.target_hint", defaultValue: "何に投票してもらうか選んでください", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// お題を投稿 — 画面の題
        static var createTitle: LocalizedStringResource {
            LocalizedStringResource("polls.create.title", defaultValue: "お題を投稿", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 例: 夏に聴きたい曲は？ — みんなの投票
        static var createTitlePrompt: LocalizedStringResource {
            LocalizedStringResource("polls.create.title_prompt", defaultValue: "例: 夏に聴きたい曲は？", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// このお題を削除 — みんなの投票
        static var deleteA11y: LocalizedStringResource {
            LocalizedStringResource("polls.delete.a11y", defaultValue: "このお題を削除", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 削除 — みんなの投票
        static var deleteAction: LocalizedStringResource {
            LocalizedStringResource("polls.delete.action", defaultValue: "削除", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// このお題を削除しますか？ — みんなの投票
        static var deleteConfirm: LocalizedStringResource {
            LocalizedStringResource("polls.delete.confirm", defaultValue: "このお題を削除しますか？", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 削除に失敗しました。時間をおいて再試行してください。 — みんなの投票
        static var deleteFailed: LocalizedStringResource {
            LocalizedStringResource("polls.delete.failed", defaultValue: "削除に失敗しました。時間をおいて再試行してください。", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ランキング・投票データも一緒に削除され、元に戻せません。 — みんなの投票
        static var deleteMessage: LocalizedStringResource {
            LocalizedStringResource("polls.delete.message", defaultValue: "ランキング・投票データも一緒に削除され、元に戻せません。", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// (削除済み) — 候補・お題の元のデータがもう無いときの名前
        static var deleted: LocalizedStringResource {
            LocalizedStringResource("polls.deleted", defaultValue: "(削除済み)", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 候補 — みんなの投票
        static var detailCandidates: LocalizedStringResource {
            LocalizedStringResource("polls.detail.candidates", defaultValue: "候補", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 締切 — みんなの投票
        static var detailDeadline: LocalizedStringResource {
            LocalizedStringResource("polls.detail.deadline", defaultValue: "締切", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 最初の一票を入れましょう！ — みんなの投票
        static var detailEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("polls.detail.empty.message", defaultValue: "最初の一票を入れましょう！", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まだ票がありません — みんなの投票
        static var detailEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("polls.detail.empty.title", defaultValue: "まだ票がありません", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 締切まで票数と順位は伏せてあります。 — みんなの投票
        static var detailHiddenNote: LocalizedStringResource {
            LocalizedStringResource("polls.detail.hidden_note", defaultValue: "締切まで票数と順位は伏せてあります。", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// あなたの投票 {votes}/{max} — みんなの投票 — 引数: votes (int), max (int)
        static func detailMyVotes(votes: Int, max: Int) -> LocalizedStringResource {
            LocalizedStringResource("polls.detail.my_votes", defaultValue: "あなたの投票 \(String(votes))/\(String(max))", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {rank} 位から — 表彰台の下の、続きの順位の見出し — 引数: rank (int)
        static func detailRankFrom(rank: Int) -> LocalizedStringResource {
            LocalizedStringResource("polls.detail.rank_from", defaultValue: "\(String(rank)) 位から", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ランキング — みんなの投票
        static var detailRanking: LocalizedStringResource {
            LocalizedStringResource("polls.detail.ranking", defaultValue: "ランキング", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 候補{count}件から選択 — みんなの投票 — 引数: count (count)
        static func detailScopeManual(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("polls.detail.scope_manual", defaultValue: "候補\(count)件から選択", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 画像でシェア — みんなの投票
        static var detailShareImage: LocalizedStringResource {
            LocalizedStringResource("polls.detail.share_image", defaultValue: "画像でシェア", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 投票にはログインが必要です — みんなの投票
        static var detailSignIn: LocalizedStringResource {
            LocalizedStringResource("polls.detail.sign_in", defaultValue: "投票にはログインが必要です", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 主役 · {kind} — kind は主役の種類の名前 (コアの語) — 引数: kind (core)
        static func detailSubject(kind: String) -> LocalizedStringResource {
            LocalizedStringResource("polls.detail.subject", defaultValue: "主役 · \(kind)", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ブランド別 — 結果の切り替え
        static var detailTabBrand: LocalizedStringResource {
            LocalizedStringResource("polls.detail.tab_brand", defaultValue: "ブランド別", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 全体 — 結果の切り替え
        static var detailTabOverall: LocalizedStringResource {
            LocalizedStringResource("polls.detail.tab_overall", defaultValue: "全体", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// お題 — お題の題が読めるまでの画面の題
        static var detailTitle: LocalizedStringResource {
            LocalizedStringResource("polls.detail.title", defaultValue: "お題", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 投票した人 — みんなの投票
        static var detailVoters: LocalizedStringResource {
            LocalizedStringResource("polls.detail.voters", defaultValue: "投票した人", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// できませんでした — 失敗を知らせる見出し
        static var errorFailed: LocalizedStringResource {
            LocalizedStringResource("polls.error.failed", defaultValue: "できませんでした", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 通信エラー — みんなの投票
        static var errorNetwork: LocalizedStringResource {
            LocalizedStringResource("polls.error.network", defaultValue: "通信エラー", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 取消できませんでした — みんなの投票
        static var errorUnvoteFailed: LocalizedStringResource {
            LocalizedStringResource("polls.error.unvote_failed", defaultValue: "取消できませんでした", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 投票できませんでした — みんなの投票
        static var errorVoteFailed: LocalizedStringResource {
            LocalizedStringResource("polls.error.vote_failed", defaultValue: "投票できませんでした", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 締切まで順位を伏せる — お題の設定。詳細の札にも出る
        static var hideRank: LocalizedStringResource {
            LocalizedStringResource("polls.hide_rank", defaultValue: "締切まで順位を伏せる", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 開催中のお題 — みんなの投票
        static var listActive: LocalizedStringResource {
            LocalizedStringResource("polls.list.active", defaultValue: "開催中のお題", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// すべてのカテゴリ — みんなの投票
        static var listCategoryAll: LocalizedStringResource {
            LocalizedStringResource("polls.list.category_all", defaultValue: "すべてのカテゴリ", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// お題を作成 — みんなの投票
        static var listCreate: LocalizedStringResource {
            LocalizedStringResource("polls.list.create", defaultValue: "お題を作成", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 右上の「＋」から新しいお題を投稿できます。 — みんなの投票
        static var listEmptyActiveMessage: LocalizedStringResource {
            LocalizedStringResource("polls.list.empty_active.message", defaultValue: "右上の「＋」から新しいお題を投稿できます。", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 開催中のお題がありません — みんなの投票
        static var listEmptyActiveTitle: LocalizedStringResource {
            LocalizedStringResource("polls.list.empty_active.title", defaultValue: "開催中のお題がありません", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 終了したお題がありません — みんなの投票
        static var listEmptyEndedTitle: LocalizedStringResource {
            LocalizedStringResource("polls.list.empty_ended.title", defaultValue: "終了したお題がありません", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 今日締め切るお題はありません — お題の一覧の「本日締切」。今日 (次の朝 4 時まで) のぶんが無いとき。下に明日以降のお題が続く
        static var listEmptyToday: LocalizedStringResource {
            LocalizedStringResource("polls.list.empty_today", defaultValue: "今日締め切るお題はありません", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 終了したお題 — みんなの投票
        static var listEnded: LocalizedStringResource {
            LocalizedStringResource("polls.list.ended", defaultValue: "終了したお題", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// すべて — 絞り込みのボタン。何も絞っていないとき
        static var listFilterAll: LocalizedStringResource {
            LocalizedStringResource("polls.list.filter_all", defaultValue: "すべて", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// お題の画像 — 運営だけに出るボタン
        static var listImages: LocalizedStringResource {
            LocalizedStringResource("polls.list.images", defaultValue: "お題の画像", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 種類 — みんなの投票
        static var listKind: LocalizedStringResource {
            LocalizedStringResource("polls.list.kind", defaultValue: "種類", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// すべての種類 — みんなの投票
        static var listKindAll: LocalizedStringResource {
            LocalizedStringResource("polls.list.kind_all", defaultValue: "すべての種類", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 明日以降 — お題の一覧の「本日締切」の下に続く区画の見出し
        static var listLater: LocalizedStringResource {
            LocalizedStringResource("polls.list.later", defaultValue: "明日以降", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count} 件 — みんなの投票 — 引数: count (count)
        static func listMonthCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("polls.list.month_count", defaultValue: "\(count) 件", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count} 件以上 — 終了したお題の月の件数。絞り込み中で、その月にまだ読んでいない続きがあるとき — 引数: count (count)
        static func listMonthCountOrMore(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("polls.list.month_count_or_more", defaultValue: "\(count) 件以上", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当のお題 — 担当アイドルが主役のお題
        static var listMyPick: LocalizedStringResource {
            LocalizedStringResource("polls.list.my_pick", defaultValue: "担当のお題", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 開催中 — みんなの投票
        static var listTabActive: LocalizedStringResource {
            LocalizedStringResource("polls.list.tab_active", defaultValue: "開催中", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 終了 — みんなの投票
        static var listTabEnded: LocalizedStringResource {
            LocalizedStringResource("polls.list.tab_ended", defaultValue: "終了", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 計{count}票 — みんなの投票 — 引数: count (count)
        static func listTotalVotes(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("polls.list.total_votes", defaultValue: "計\(count)票", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 1位 {name} — みんなの投票 — 引数: name (string)
        static func listWinner(name: String) -> LocalizedStringResource {
            LocalizedStringResource("polls.list.winner", defaultValue: "1位 \(name)", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 1位 {name} · {votes}票 — みんなの投票 — 引数: name (string), votes (int)
        static func listWinnerVotes(name: String, votes: Int) -> LocalizedStringResource {
            LocalizedStringResource("polls.list.winner_votes", defaultValue: "1位 \(name) · \(String(votes))票", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 結果のX投稿 — 運営だけに出る絞り込みの見出し。終了したお題の結果を公式の X に投稿したか
        static var listXPost: LocalizedStringResource {
            LocalizedStringResource("polls.list.x_post", defaultValue: "結果のX投稿", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 投稿済み — 運営だけに出る絞り込み
        static var listXPostDone: LocalizedStringResource {
            LocalizedStringResource("polls.list.x_post_done", defaultValue: "投稿済み", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まだ投稿していない — 運営だけに出る絞り込み
        static var listXPostNone: LocalizedStringResource {
            LocalizedStringResource("polls.list.x_post_none", defaultValue: "まだ投稿していない", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// すべてのライブ — みんなの投票
        static var liveAllEvents: LocalizedStringResource {
            LocalizedStringResource("polls.live.all_events", defaultValue: "すべてのライブ", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// すべての公演 — みんなの投票
        static var liveAllShows: LocalizedStringResource {
            LocalizedStringResource("polls.live.all_shows", defaultValue: "すべての公演", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 参加したライブ — みんなの投票
        static var liveAttendedEvents: LocalizedStringResource {
            LocalizedStringResource("polls.live.attended_events", defaultValue: "参加したライブ", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 参加した公演 — みんなの投票
        static var liveAttendedShows: LocalizedStringResource {
            LocalizedStringResource("polls.live.attended_shows", defaultValue: "参加した公演", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 候補の公演 — みんなの投票 (披露をライブから選ぶ)
        static var liveCandidateShows: LocalizedStringResource {
            LocalizedStringResource("polls.live.candidate_shows", defaultValue: "候補の公演", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブ — 画面の題
        static var liveEvents: LocalizedStringResource {
            LocalizedStringResource("polls.live.events", defaultValue: "ライブ", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブから — みんなの投票 (披露をライブから選ぶ)
        static var liveFromLive: LocalizedStringResource {
            LocalizedStringResource("polls.live.from_live", defaultValue: "ライブから", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲から — みんなの投票 (披露をライブから選ぶ)
        static var liveFromSong: LocalizedStringResource {
            LocalizedStringResource("polls.live.from_song", defaultValue: "曲から", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// あなたの投票 — みんなの投票 (披露をライブから選ぶ)
        static var liveMyVotes: LocalizedStringResource {
            LocalizedStringResource("polls.live.my_votes", defaultValue: "あなたの投票", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 見つかりません — みんなの投票
        static var liveNoResults: LocalizedStringResource {
            LocalizedStringResource("polls.live.no_results", defaultValue: "見つかりません", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブから選ぶ — みんなの投票 (披露をライブから選ぶ)
        static var livePickFromLive: LocalizedStringResource {
            LocalizedStringResource("polls.live.pick_from_live", defaultValue: "ライブから選ぶ", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブ名・会場で探す — みんなの投票 (披露をライブから選ぶ)
        static var livePickPrompt: LocalizedStringResource {
            LocalizedStringResource("polls.live.pick_prompt", defaultValue: "ライブ名・会場で探す", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブを選ぶ — みんなの投票 (披露をライブから選ぶ)
        static var livePickTitle: LocalizedStringResource {
            LocalizedStringResource("polls.live.pick_title", defaultValue: "ライブを選ぶ", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブ名・会場で検索 — みんなの投票
        static var liveSearchEvents: LocalizedStringResource {
            LocalizedStringResource("polls.live.search_events", defaultValue: "ライブ名・会場で検索", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演名・ライブ名・会場で検索 — みんなの投票
        static var liveSearchShows: LocalizedStringResource {
            LocalizedStringResource("polls.live.search_shows", defaultValue: "公演名・ライブ名・会場で検索", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}公演 — みんなの投票 (披露をライブから選ぶ) — 引数: count (count)
        static func liveShowCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("polls.live.show_count", defaultValue: "\(count)公演", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演 — 画面の題
        static var liveShows: LocalizedStringResource {
            LocalizedStringResource("polls.live.shows", defaultValue: "公演", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}曲 — みんなの投票 (披露をライブから選ぶ) — 引数: count (count)
        static func liveSongCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("polls.live.song_count", defaultValue: "\(count)曲", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 読み込み中 — 候補の名前を引いている間
        static var loading: LocalizedStringResource {
            LocalizedStringResource("polls.loading", defaultValue: "読み込み中", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// みんなの投票でお題に投票すると、ここに履歴が残ります — みんなの投票
        static var myVotesEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("polls.my_votes.empty.message", defaultValue: "みんなの投票でお題に投票すると、ここに履歴が残ります", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まだ投票していません — みんなの投票
        static var myVotesEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("polls.my_votes.empty.title", defaultValue: "まだ投票していません", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// マイ投票 — みんなの投票
        static var myVotesTitle: LocalizedStringResource {
            LocalizedStringResource("polls.my_votes.title", defaultValue: "マイ投票", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ペア — 2 人組を選ぶ画面の題
        static var pair: LocalizedStringResource {
            LocalizedStringResource("polls.pair", defaultValue: "ペア", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まだ披露がありません — みんなの投票
        static var performanceEmpty: LocalizedStringResource {
            LocalizedStringResource("polls.performance.empty", defaultValue: "まだ披露がありません", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {title} の披露 — みんなの投票 — 引数: title (string)
        static func performanceSection(title: String) -> LocalizedStringResource {
            LocalizedStringResource("polls.performance.section", defaultValue: "\(title) の披露", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 披露 — 曲がどの公演で歌われたかを選ぶ画面の題
        static var performanceTitle: LocalizedStringResource {
            LocalizedStringResource("polls.performance.title", defaultValue: "披露", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// もう一度試すか、アプリを再起動してください。 — みんなの投票
        static var resultShareFailedMessage: LocalizedStringResource {
            LocalizedStringResource("polls.result_share.failed.message", defaultValue: "もう一度試すか、アプリを再起動してください。", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// シェア画像の生成に失敗しました — みんなの投票
        static var resultShareFailedTitle: LocalizedStringResource {
            LocalizedStringResource("polls.result_share.failed.title", defaultValue: "シェア画像の生成に失敗しました", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {label} の画像 — みんなの投票 — 引数: label (core)
        static func resultShareImageA11y(label: String) -> LocalizedStringResource {
            LocalizedStringResource("polls.result_share.image.a11y", defaultValue: "\(label) の画像", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 画像を準備中… — みんなの投票
        static var resultSharePreparing: LocalizedStringResource {
            LocalizedStringResource("polls.result_share.preparing", defaultValue: "画像を準備中…", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ・ {name}に投票 — 結果の画像に載るコメントの、書いた人の投票先 — 引数: name (string)
        static func resultShareVotedFor(name: String) -> LocalizedStringResource {
            LocalizedStringResource("polls.result_share.voted_for", defaultValue: "・ \(name)に投票", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Xに投稿済みにする — 運営だけに出るチェック。結果のシェアの画面で、公式の X に投稿したら付ける
        static var resultShareXMark: LocalizedStringResource {
            LocalizedStringResource("polls.result_share.x_mark", defaultValue: "Xに投稿済みにする", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 投稿済みのチェックを変えられませんでした — 運営だけに出る。通信に失敗したとき
        static var resultShareXMarkFailed: LocalizedStringResource {
            LocalizedStringResource("polls.result_share.x_mark_failed", defaultValue: "投稿済みのチェックを変えられませんでした", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Xに投稿済み — 運営だけに出るチェックが付いたとき。下に付けた日時が続く
        static var resultShareXMarked: LocalizedStringResource {
            LocalizedStringResource("polls.result_share.x_marked", defaultValue: "Xに投稿済み", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ブランド限定 — 候補の範囲・一覧の札
        static var scopeBrand: LocalizedStringResource {
            LocalizedStringResource("polls.scope.brand", defaultValue: "ブランド限定", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ブランド限定×{count} — みんなの投票 — 引数: count (count)
        static func scopeBrands(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("polls.scope.brands", defaultValue: "ブランド限定×\(count)", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 指定候補{count}件 — みんなの投票 — 引数: count (count)
        static func scopeManual(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("polls.scope.manual", defaultValue: "指定候補\(count)件", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 選択中 — みんなの投票
        static var selected: LocalizedStringResource {
            LocalizedStringResource("polls.selected", defaultValue: "選択中", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// シェア — みんなの投票
        static var share: LocalizedStringResource {
            LocalizedStringResource("polls.share", defaultValue: "シェア", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// お題 — 見出しの右の「＋ お題」。お題を作る
        static var subjectActionCreate: LocalizedStringResource {
            LocalizedStringResource("polls.subject.action.create", defaultValue: "お題", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}件 — 見出しの横の件数 — 引数: count (count)
        static func subjectCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("polls.subject.count", defaultValue: "\(count)件", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「＋ お題」から最初のお題を作れます。 — お題が無いときの説明。「＋ お題」は見出しの右のボタン
        static var subjectEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("polls.subject.empty.message", defaultValue: "「＋ お題」から最初のお題を作れます。", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まだお題がありません — お題が 1 件も無いとき
        static var subjectEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("polls.subject.empty.title", defaultValue: "まだお題がありません", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// このお題 — アイドル・ユニット・曲・ライブの詳細の節の見出し。その対象についてのお題 (投票) が並ぶ
        static var subjectTitle: LocalizedStringResource {
            LocalizedStringResource("polls.subject.title", defaultValue: "このお題", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 件 — 件数の数字のすぐ後ろに付く単位
        static var unitItems: LocalizedStringResource {
            LocalizedStringResource("polls.unit.items", defaultValue: "件", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 件以上 — 件数の数字のすぐ後ろ。まだ続きがあるとき
        static var unitItemsOrMore: LocalizedStringResource {
            LocalizedStringResource("polls.unit.items_or_more", defaultValue: "件以上", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 人 — 人数の数字のすぐ後ろに付く単位
        static var unitPeople: LocalizedStringResource {
            LocalizedStringResource("polls.unit.people", defaultValue: "人", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 票 — 票数の数字のすぐ後ろに付く単位
        static var unitVotes: LocalizedStringResource {
            LocalizedStringResource("polls.unit.votes", defaultValue: "票", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 未選択 — みんなの投票
        static var unselected: LocalizedStringResource {
            LocalizedStringResource("polls.unselected", defaultValue: "未選択", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 投票する — みんなの投票
        static var voteAction: LocalizedStringResource {
            LocalizedStringResource("polls.vote.action", defaultValue: "投票する", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 投票済み — みんなの投票
        static var voteDone: LocalizedStringResource {
            LocalizedStringResource("polls.vote.done", defaultValue: "投票済み", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 投票 — ボタンの読み上げ・スワイプ・結果の板の見出し
        static var voteNoun: LocalizedStringResource {
            LocalizedStringResource("polls.vote.noun", defaultValue: "投票", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 投票を取消 — みんなの投票
        static var voteUndo: LocalizedStringResource {
            LocalizedStringResource("polls.vote.undo", defaultValue: "投票を取消", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 取消 — スワイプで自分の票を取り消す
        static var voteUndoShort: LocalizedStringResource {
            LocalizedStringResource("polls.vote.undo_short", defaultValue: "取消", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 自分の投票をシェア — みんなの投票
        static var voteShareA11y: LocalizedStringResource {
            LocalizedStringResource("polls.vote_share.a11y", defaultValue: "自分の投票をシェア", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 投票をシェア — みんなの投票
        static var voteShareTitle: LocalizedStringResource {
            LocalizedStringResource("polls.vote_share.title", defaultValue: "投票をシェア", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 年代 — みんなの投票
        static var voterAge: LocalizedStringResource {
            LocalizedStringResource("polls.voter.age", defaultValue: "年代", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Pになった年 — P = プロデューサー (ファン)
        static var voterCareer: LocalizedStringResource {
            LocalizedStringResource("polls.voter.career", defaultValue: "Pになった年", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アカウントに保存して、これからの投票すべてに添えます。設定のアカウントからいつでも変えられます。どれも答えなくても投票できます。締切のあとに「女性P の 1 位」「P歴 10 年以上の 1 位」のように分けた結果が出ます。10 人に満たない区分は出しません。 — みんなの投票
        static var voterFooter: LocalizedStringResource {
            LocalizedStringResource("polls.voter.footer", defaultValue: "アカウントに保存して、これからの投票すべてに添えます。設定のアカウントからいつでも変えられます。どれも答えなくても投票できます。締切のあとに「女性P の 1 位」「P歴 10 年以上の 1 位」のように分けた結果が出ます。10 人に満たない区分は出しません。", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 性別 — みんなの投票
        static var voterGender: LocalizedStringResource {
            LocalizedStringResource("polls.voter.gender", defaultValue: "性別", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// あなたについて — みんなの投票
        static var voterSection: LocalizedStringResource {
            LocalizedStringResource("polls.voter.section", defaultValue: "あなたについて", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当ブランドを添える — みんなの投票
        static var voterShareBrands: LocalizedStringResource {
            LocalizedStringResource("polls.voter.share_brands", defaultValue: "担当ブランドを添える", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 設定の担当ブランドのメインを添えます — みんなの投票
        static var voterShareBrandsNote: LocalizedStringResource {
            LocalizedStringResource("polls.voter.share_brands_note", defaultValue: "設定の担当ブランドのメインを添えます", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 投票に添える属性 — 性別・年代など。画面の題
        static var voterTitle: LocalizedStringResource {
            LocalizedStringResource("polls.voter.title", defaultValue: "投票に添える属性", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {votes}票 — みんなの投票 — 引数: votes (int)
        static func votes(votes: Int) -> LocalizedStringResource {
            LocalizedStringResource("polls.votes", defaultValue: "\(String(votes))票", table: "Polls", locale: L10n.locale, bundle: L10n.bundle)
        }
    }
}
