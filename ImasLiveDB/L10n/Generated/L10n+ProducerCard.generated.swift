// 生成物: i18n/catalog/producer_card.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/producer_card.json の文言 (表 ProducerCard)
    enum ProducerCard {
        /// 削除 — 名刺を消す
        static var actionDelete: LocalizedStringResource {
            LocalizedStringResource("producer_card.action.delete", defaultValue: "削除", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 外す — 名刺から外す
        static var actionRemove: LocalizedStringResource {
            LocalizedStringResource("producer_card.action.remove", defaultValue: "外す", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// QR を読む — 名刺を受け取るボタン
        static var actionScanQr: LocalizedStringResource {
            LocalizedStringResource("producer_card.action.scan_qr", defaultValue: "QR を読む", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺を足す — + ボタンの読み上げ
        static var caseAddA11y: LocalizedStringResource {
            LocalizedStringResource("producer_card.case.add.a11y", defaultValue: "名刺を足す", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺を消せませんでした — P名刺の画面
        static var caseDeleteFailed: LocalizedStringResource {
            LocalizedStringResource("producer_card.case.delete_failed", defaultValue: "名刺を消せませんでした", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 会場で相手の P名刺の QR を読むか、紙の名刺を撮って取り込むと、受け取った公演ごとにここへしまわれます。 — P名刺の画面
        static var caseEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("producer_card.case.empty.message", defaultValue: "会場で相手の P名刺の QR を読むか、紙の名刺を撮って取り込むと、受け取った公演ごとにここへしまわれます。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まだ名刺がありません — P名刺の画面
        static var caseEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("producer_card.case.empty.title", defaultValue: "まだ名刺がありません", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 紙の名刺を取り込む — メニューの項目
        static var caseImportPaper: LocalizedStringResource {
            LocalizedStringResource("producer_card.case.import_paper", defaultValue: "紙の名刺を取り込む", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演に紐づかない名刺 — 公演ごとの節の見出し
        static var caseNoShow: LocalizedStringResource {
            LocalizedStringResource("producer_card.case.no_show", defaultValue: "公演に紐づかない名刺", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 紙の名刺 · {summary} — summary は担当の名前や参加公演の数 — 引数: summary (string)
        static func casePaperWithSummary(summary: String) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.case.paper_with_summary", defaultValue: "紙の名刺 · \(summary)", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺入れに入れられませんでした — P名刺の画面
        static var caseSaveFailed: LocalizedStringResource {
            LocalizedStringResource("producer_card.case.save_failed", defaultValue: "名刺入れに入れられませんでした", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当被り — 自分と同じ担当がいる名刺の札
        static var caseSharedOshi: LocalizedStringResource {
            LocalizedStringResource("producer_card.case.shared_oshi", defaultValue: "担当被り", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺入れ — 受け取った名刺を入れておく画面の名前
        static var caseTitle: LocalizedStringResource {
            LocalizedStringResource("producer_card.case.title", defaultValue: "名刺入れ", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 枚 — 名刺の数の単位 (12枚)
        static var caseUnit: LocalizedStringResource {
            LocalizedStringResource("producer_card.case.unit", defaultValue: "枚", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 読めない名刺 — P名刺の画面
        static var caseUnreadable: LocalizedStringResource {
            LocalizedStringResource("producer_card.case.unreadable", defaultValue: "読めない名刺", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// はじめて同じ会場 — P名刺の画面
        static var commonFirstVenue: LocalizedStringResource {
            LocalizedStringResource("producer_card.common.first_venue", defaultValue: "はじめて同じ会場", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// なし — P名刺の画面
        static var commonNone: LocalizedStringResource {
            LocalizedStringResource("producer_card.common.none", defaultValue: "なし", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 同じ担当 — P名刺の画面
        static var commonOshi: LocalizedStringResource {
            LocalizedStringResource("producer_card.common.oshi", defaultValue: "同じ担当", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 同じ公演にいた — P名刺の画面
        static var commonShows: LocalizedStringResource {
            LocalizedStringResource("producer_card.common.shows", defaultValue: "同じ公演にいた", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}回 — P名刺の画面 — 引数: count (count)
        static func commonTimes(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.common.times", defaultValue: "\(count)回", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// あなたとの共通点 — P名刺の画面
        static var commonTitle: LocalizedStringResource {
            LocalizedStringResource("producer_card.common.title", defaultValue: "あなたとの共通点", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 丸い取っ手を名刺の四隅に合わせると、真上から撮ったように平らにして切り抜きます。 — P名刺の画面
        static var cornersNote: LocalizedStringResource {
            LocalizedStringResource("producer_card.corners.note", defaultValue: "丸い取っ手を名刺の四隅に合わせると、真上から撮ったように平らにして切り抜きます。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 四隅を直す — 撮った名刺の四隅を直す
        static var cornersTitle: LocalizedStringResource {
            LocalizedStringResource("producer_card.corners.title", defaultValue: "四隅を直す", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}枚 — 名刺の枚数 — 引数: count (count)
        static func count(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.count", defaultValue: "\(count)枚", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 受け取った公演を変える — P名刺の画面
        static var detailChangeShow: LocalizedStringResource {
            LocalizedStringResource("producer_card.detail.change_show", defaultValue: "受け取った公演を変える", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この名刺を削除 — P名刺の画面
        static var detailDelete: LocalizedStringResource {
            LocalizedStringResource("producer_card.detail.delete", defaultValue: "この名刺を削除", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この名刺を削除しますか？ — P名刺の画面
        static var detailDeleteConfirm: LocalizedStringResource {
            LocalizedStringResource("producer_card.detail.delete_confirm", defaultValue: "この名刺を削除しますか？", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺入れから消えます。写真と受け取った画像も消えます。 — P名刺の画面
        static var detailDeleteMessage: LocalizedStringResource {
            LocalizedStringResource("producer_card.detail.delete_message", defaultValue: "名刺入れから消えます。写真と受け取った画像も消えます。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 新しい版のアプリで作られた名刺かもしれません。アプリを最新にすると読めることがあります。 — P名刺の画面
        static var detailFailedMessage: LocalizedStringResource {
            LocalizedStringResource("producer_card.detail.failed_message", defaultValue: "新しい版のアプリで作られた名刺かもしれません。アプリを最新にすると読めることがあります。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 会った記録 — P名刺の画面
        static var detailMeetings: LocalizedStringResource {
            LocalizedStringResource("producer_card.detail.meetings", defaultValue: "会った記録", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// どこで会ったか・何を話したかを残しておけます。 — P名刺の画面
        static var detailMemoEmpty: LocalizedStringResource {
            LocalizedStringResource("producer_card.detail.memo_empty", defaultValue: "どこで会ったか・何を話したかを残しておけます。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// その他 — P名刺の画面
        static var detailMoreA11y: LocalizedStringResource {
            LocalizedStringResource("producer_card.detail.more.a11y", defaultValue: "その他", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演に紐づかない — P名刺の画面
        static var detailNoShow: LocalizedStringResource {
            LocalizedStringResource("producer_card.detail.no_show", defaultValue: "公演に紐づかない", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 紙の名刺の写真 — P名刺の画面
        static var detailPhotoA11y: LocalizedStringResource {
            LocalizedStringResource("producer_card.detail.photo.a11y", defaultValue: "紙の名刺の写真", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 写真は端末の中だけに置いています。 — P名刺の画面
        static var detailPhotoFooter: LocalizedStringResource {
            LocalizedStringResource("producer_card.detail.photo_footer", defaultValue: "写真は端末の中だけに置いています。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 選ぶ — P名刺の画面
        static var detailPick: LocalizedStringResource {
            LocalizedStringResource("producer_card.detail.pick", defaultValue: "選ぶ", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この時の名刺に戻す — P名刺の画面
        static var detailRestore: LocalizedStringResource {
            LocalizedStringResource("producer_card.detail.restore", defaultValue: "この時の名刺に戻す", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この時の名刺に戻しますか？ — P名刺の画面
        static var detailRestoreConfirm: LocalizedStringResource {
            LocalizedStringResource("producer_card.detail.restore_confirm", defaultValue: "この時の名刺に戻しますか？", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名前やリンクなどの中身を {date} に受け取った名刺に戻します。写真と担当の画像は今のままです。 — P名刺の画面 — 引数: date (string)
        static func detailRestoreMessage(date: String) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.detail.restore_message", defaultValue: "名前やリンクなどの中身を \(date) に受け取った名刺に戻します。写真と担当の画像は今のままです。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺を直せませんでした — P名刺の画面
        static var detailSaveFailed: LocalizedStringResource {
            LocalizedStringResource("producer_card.detail.save_failed", defaultValue: "名刺を直せませんでした", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺 — P名刺の画面
        static var detailTitle: LocalizedStringResource {
            LocalizedStringResource("producer_card.detail.title", defaultValue: "名刺", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 参加した公演の一覧 — P名刺の画面
        static var editAttended: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.attended", defaultValue: "参加した公演の一覧", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 共通点を出すのに使う — P名刺の画面
        static var editAttendedDetail: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.attended_detail", defaultValue: "共通点を出すのに使う", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// メイン {names} — names はブランドの名前。いちばん推しているブランド — 引数: names (string)
        static func editBrandsMain(names: String) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.brands_main", defaultValue: "メイン \(names)", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まだありません — P名刺の画面
        static var editBrandsNone: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.brands_none", defaultValue: "まだありません", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当 {names} — names はブランドの名前 — 引数: names (string)
        static func editBrandsOshi(names: String) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.brands_oshi", defaultValue: "担当 \(names)", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当ブランドを選ぶ — P名刺の画面
        static var editBrandsPick: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.brands_pick", defaultValue: "担当ブランドを選ぶ", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当ブランド · アプリ全体の設定 — P名刺の画面
        static var editBrandsTitle: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.brands_title", defaultValue: "担当ブランド · アプリ全体の設定", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺のデザイン — P名刺の画面
        static var editDesign: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.design", defaultValue: "名刺のデザイン", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 自作の画像 — P名刺の画面
        static var editFace: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.face", defaultValue: "自作の画像", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 裏 (なくてもよい) — P名刺の画面
        static var editFaceBackOptional: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.face.back_optional", defaultValue: "裏 (なくてもよい)", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 表の画像を選んでください — P名刺の画面
        static var editFaceFrontRequired: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.face.front_required", defaultValue: "表の画像を選んでください", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 自分で作った名刺の画像がそのまま名刺の顔になります (91:55 の比が基本、違う比率でも切りません)。紙の名刺を撮った写真なら、四隅を見つけて平らにします。画像の QR は自分の QR に入ります。 — P名刺の画面
        static var editFaceNote: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.face.note", defaultValue: "自分で作った名刺の画像がそのまま名刺の顔になります (91:55 の比が基本、違う比率でも切りません)。紙の名刺を撮った写真なら、四隅を見つけて平らにします。画像の QR は自分の QR に入ります。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 画像を選ぶ — P名刺の画面
        static var editFacePick: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.face.pick", defaultValue: "画像を選ぶ", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 選び直す — P名刺の画面
        static var editFaceRepick: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.face.repick", defaultValue: "選び直す", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 自作の名刺の{side} — side は「表」「裏 (なくてもよい)」 — 引数: side (string)
        static func editFaceSideA11y(side: String) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.face.side.a11y", defaultValue: "自作の名刺の\(side)", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 載せない — 名刺に載せない
        static var editHidden: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.hidden", defaultValue: "載せない", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 称号 — 称号ガチャで当てた肩書き
        static var editHonor: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.honor", defaultValue: "称号", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {rarity} · 称号ガチャで当てた称号 — rarity は SSR など — 引数: rarity (string)
        static func editHonorFromGacha(rarity: String) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.honor.from_gacha", defaultValue: "\(rarity) · 称号ガチャで当てた称号", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 称号ガチャで当てた称号を名刺に付けられます — P名刺の画面
        static var editHonorHint: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.honor.hint", defaultValue: "称号ガチャで当てた称号を名刺に付けられます", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 付けない — P名刺の画面
        static var editHonorNone: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.honor.none", defaultValue: "付けない", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 画像を読み込めませんでした。 — P名刺の画面
        static var editImageFailed: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.image_failed", defaultValue: "画像を読み込めませんでした。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 刷る色 — 名刺を刷る 1 色
        static var editInk: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.ink", defaultValue: "刷る色", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 墨一色 — P名刺の画面
        static var editInkBlackA11y: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.ink.black.a11y", defaultValue: "墨一色", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name}の色 — P名刺の画面 — 引数: name (string)
        static func editInkIdolA11y(name: String) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.ink.idol.a11y", defaultValue: "\(name)の色", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// リンク — P名刺の画面
        static var editLinks: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.links", defaultValue: "リンク", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// リンクを足す — P名刺の画面
        static var editLinksAdd: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.links.add", defaultValue: "リンクを足す", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// リンクの書き方を確かめてください — P名刺の画面
        static var editLinksInvalid: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.links.invalid", defaultValue: "リンクの書き方を確かめてください", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {label}を外す — label は X・リンク など、リンクの種類 — 引数: label (string)
        static func editLinksRemoveA11y(label: String) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.links.remove.a11y", defaultValue: "\(label)を外す", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ひとこと — 自己紹介の短い文
        static var editMessage: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.message", defaultValue: "ひとこと", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 現地派・ライブ皆勤目指してます — ひとことの入力例
        static var editMessagePrompt: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.message_prompt", defaultValue: "現地派・ライブ皆勤目指してます", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ふがP — 名前の入力例
        static var editNamePrompt: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.name_prompt", defaultValue: "ふがP", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 参加予定なし — P名刺の画面
        static var editNoNext: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.no_next", defaultValue: "参加予定なし", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺には同じ人と分かる名刺 id が入るので、古い版のアプリでは読めません (相手にアプリを最新にしてもらうと読めます)。 — P名刺の画面
        static var editNoteCardId: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.note_card_id", defaultValue: "名刺には同じ人と分かる名刺 id が入るので、古い版のアプリでは読めません (相手にアプリを最新にしてもらうと読めます)。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// デザインや自分の QR を載せた名刺は、古い版のアプリでは読めません (相手にアプリを最新にしてもらうと読めます)。 — P名刺の画面
        static var editNoteNewDesign: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.note_new_design", defaultValue: "デザインや自分の QR を載せた名刺は、古い版のアプリでは読めません (相手にアプリを最新にしてもらうと読めます)。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺の中身は QR に全部入ります。サーバには何も置かないので、圏外の会場でも交換できます。後から名刺を直したら、もう一度交換すると相手の名刺入れの名刺も新しくなります。 — P名刺の画面
        static var editNoteOffline: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.note_offline", defaultValue: "名刺の中身は QR に全部入ります。サーバには何も置かないので、圏外の会場でも交換できます。後から名刺を直したら、もう一度交換すると相手の名刺入れの名刺も新しくなります。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// おまかせ (ブランドごとに 1 人) — P名刺の画面
        static var editOshiAuto: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.oshi_auto", defaultValue: "おまかせ (ブランドごとに 1 人)", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドル詳細で「担当」を付けると、ここに入ります — P名刺の画面
        static var editOshiEmpty: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.oshi_empty", defaultValue: "アイドル詳細で「担当」を付けると、ここに入ります", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺用の画像 — P名刺の画面
        static var editOshiImage: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.oshi_image", defaultValue: "名刺用の画像", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 画像を選び直す — P名刺の画面
        static var editOshiImageChange: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.oshi_image.change", defaultValue: "画像を選び直す", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name}の名刺用の画像 — P名刺の画面 — 引数: name (string)
        static func editOshiImageForIdol(name: String) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.oshi_image.for_idol", defaultValue: "\(name)の名刺用の画像", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 画像の印から、名刺だけに使う担当の画像を選べます (アプリの担当の画像はそのまま)。 — P名刺の画面
        static var editOshiImageNote: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.oshi_image.note", defaultValue: "画像の印から、名刺だけに使う担当の画像を選べます (アプリの担当の画像はそのまま)。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アプリの担当の画像に戻す — P名刺の画面
        static var editOshiImageReset: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.oshi_image.reset", defaultValue: "アプリの担当の画像に戻す", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺に載せる担当を選ぶ — P名刺の画面
        static var editOshiPick: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.oshi_pick", defaultValue: "名刺に載せる担当を選ぶ", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 選んだ {count} 人 (この順に載ります) — P名刺の画面 — 引数: count (count)
        static func editOshiPicked(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.oshi_picked", defaultValue: "選んだ \(count) 人 (この順に載ります)", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当 · アプリから — P名刺の画面
        static var editOshiTitle: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.oshi_title", defaultValue: "担当 · アプリから", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺の写真 — P名刺の画面
        static var editPhoto: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.photo", defaultValue: "名刺の写真", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 写真を変える — P名刺の画面
        static var editPhotoChange: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.photo.change", defaultValue: "写真を変える", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 引いて動かし、2 本の指で広げると、名刺の写真の枠に合わせられます。写真は端末の中と、名刺ファイル・近くの iPhone で渡した相手にだけ届きます (QR には入りません)。 — P名刺の画面
        static var editPhotoCropNote: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.photo.crop_note", defaultValue: "引いて動かし、2 本の指で広げると、名刺の写真の枠に合わせられます。写真は端末の中と、名刺ファイル・近くの iPhone で渡した相手にだけ届きます (QR には入りません)。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 写真の位置 — P名刺の画面
        static var editPhotoCropTitle: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.photo.crop_title", defaultValue: "写真の位置", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名前の横に正方形で載ります (X のアイコンは丸く)。担当の画像とは別です。 — P名刺の画面
        static var editPhotoNote: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.photo.note", defaultValue: "名前の横に正方形で載ります (X のアイコンは丸く)。担当の画像とは別です。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 写真を選ぶ — P名刺の画面
        static var editPhotoPick: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.photo.pick", defaultValue: "写真を選ぶ", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 位置を直す — P名刺の画面
        static var editPhotoPosition: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.photo.position", defaultValue: "位置を直す", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 写真を外す — P名刺の画面
        static var editPhotoRemove: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.photo.remove", defaultValue: "写真を外す", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// X のアイコンを取っています… — P名刺の画面
        static var editPhotoXLoading: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.photo.x_loading", defaultValue: "X のアイコンを取っています…", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// X のアイコンを使う (@{handle}) — P名刺の画面 — 引数: handle (string)
        static func editPhotoXUse(handle: String) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.photo.x_use", defaultValue: "X のアイコンを使う (@\(handle))", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 写真を読み込めませんでした。 — P名刺の画面
        static var editPhotoFailed: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.photo_failed", defaultValue: "写真を読み込めませんでした。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺の見本 — P名刺の画面
        static var editPreviewA11y: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.preview.a11y", defaultValue: "名刺の見本", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 画像を整えています — P名刺の画面
        static var editProcessingImage: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.processing_image", defaultValue: "画像を整えています", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 画像の QR ({url}) を自分の QR に入れました。 — P名刺の画面 — 引数: url (string)
        static func editQrFromFace(url: String) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.qr.from_face", defaultValue: "画像の QR (\(url)) を自分の QR に入れました。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺のリンクから選ぶ — P名刺の画面
        static var editQrFromLinks: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.qr.from_links", defaultValue: "名刺のリンクから選ぶ", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 写真の QR を読む — P名刺の画面
        static var editQrFromPhoto: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.qr.from_photo", defaultValue: "写真の QR を読む", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アプリの P名刺の QR です。交換用の QR は名刺に初めから入っています。 — P名刺の画面
        static var editQrIsCard: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.qr.is_card", defaultValue: "アプリの P名刺の QR です。交換用の QR は名刺に初めから入っています。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 写真に QR が見つかりませんでした。 — P名刺の画面
        static var editQrNotFound: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.qr.not_found", defaultValue: "写真に QR が見つかりませんでした。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// URL の QR ではありません。 — P名刺の画面
        static var editQrNotUrl: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.qr.not_url", defaultValue: "URL の QR ではありません。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 自分の QR を外す — P名刺の画面
        static var editQrRemoveA11y: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.qr.remove.a11y", defaultValue: "自分の QR を外す", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この QR の URL は自分の QR にできません。 — P名刺の画面
        static var editQrUnusable: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.qr.unusable", defaultValue: "この QR の URL は自分の QR にできません。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺 id を作り直す — P名刺の画面
        static var editRenewId: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.renew_id", defaultValue: "名刺 id を作り直す", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 作り直す — P名刺の画面
        static var editRenewIdAction: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.renew_id.action", defaultValue: "作り直す", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺 id を作り直しますか？ — P名刺の画面
        static var editRenewIdConfirm: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.renew_id.confirm", defaultValue: "名刺 id を作り直しますか？", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺 id を作り直しました (✓ で保存) — P名刺の画面
        static var editRenewIdDone: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.renew_id.done", defaultValue: "名刺 id を作り直しました (✓ で保存)", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 作り直すと、相手の名刺入れではあなたの名刺が別の人の名刺になります (今までの会った記録とはつながりません)。 — P名刺の画面
        static var editRenewIdNote: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.renew_id.note", defaultValue: "作り直すと、相手の名刺入れではあなたの名刺が別の人の名刺になります (今までの会った記録とはつながりません)。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 保存できませんでした。{reason} — reason は OS のエラー文 — 引数: reason (string)
        static func editSaveFailedReason(reason: String) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.save_failed_reason", defaultValue: "保存できませんでした。\(reason)", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 判子の下にブランド名を刷る — 判子 = 担当の名前の丸い印
        static var editShowBrand: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.show_brand", defaultValue: "判子の下にブランド名を刷る", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 参加公演数 — P名刺の画面
        static var editShowCount: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.show_count", defaultValue: "参加公演数", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// リンクを載せる — P名刺の画面
        static var editShowLinks: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.show_links", defaultValue: "リンクを載せる", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当を載せる — P名刺の画面
        static var editShowOshi: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.show_oshi", defaultValue: "担当を載せる", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// P歴の始まり — プロデューサー歴の始まりの年
        static var editSince: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.since", defaultValue: "P歴の始まり", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 回収曲数 — P名刺の画面
        static var editSongCount: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.song_count", defaultValue: "回収曲数", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// おまかせ (お気に入りの新しい順)  {titles} — titles は「曲名」の並び — 引数: titles (string)
        static func editSongsAuto(titles: String) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.songs_auto", defaultValue: "おまかせ (お気に入りの新しい順)  \(titles)", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 好きな曲と担当ブランドは名刺の QR には入らず、SNS に貼る画像に載ります。 — P名刺の画面
        static var editSongsNote: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.songs_note", defaultValue: "好きな曲と担当ブランドは名刺の QR には入らず、SNS に貼る画像に載ります。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 好きな曲 · お気に入りから — P名刺の画面
        static var editSongsTitle: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.songs_title", defaultValue: "好きな曲 · お気に入りから", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// P名刺を編集 — P名刺の画面
        static var editTitle: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.title", defaultValue: "P名刺を編集", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// P名刺を作る — P名刺の画面
        static var editTitleNew: LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.title_new", defaultValue: "P名刺を作る", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {year}年 — P名刺の画面 — 引数: year (string)
        static func editYear(year: String) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.edit.year", defaultValue: "\(year)年", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺の中身を組み立てられませんでした。 — P名刺の画面
        static var exchangeBuildFailed: LocalizedStringResource {
            LocalizedStringResource("producer_card.exchange.build_failed", defaultValue: "名刺の中身を組み立てられませんでした。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺ファイルを作れませんでした — P名刺の画面
        static var exchangeFileFailed: LocalizedStringResource {
            LocalizedStringResource("producer_card.exchange.file_failed", defaultValue: "名刺ファイルを作れませんでした", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この端末ではカメラで読めません — P名刺の画面
        static var exchangeNoCamera: LocalizedStringResource {
            LocalizedStringResource("producer_card.exchange.no_camera", defaultValue: "この端末ではカメラで読めません", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 相手に「名刺ファイルで送る」で送ってもらうか、カメラアプリで QR を読むと、受け取りの確認が開きます。 — P名刺の画面
        static var exchangeNoCameraMessage: LocalizedStringResource {
            LocalizedStringResource("producer_card.exchange.no_camera_message", defaultValue: "相手に「名刺ファイルで送る」で送ってもらうか、カメラアプリで QR を読むと、受け取りの確認が開きます。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プロデュースの「P名刺」から作ると、ここで QR を見せられます。 — P名刺の画面
        static var exchangeNoCard: LocalizedStringResource {
            LocalizedStringResource("producer_card.exchange.no_card", defaultValue: "プロデュースの「P名刺」から作ると、ここで QR を見せられます。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// P名刺の QR ではありません。 — P名刺の画面
        static var exchangeNotCard: LocalizedStringResource {
            LocalizedStringResource("producer_card.exchange.not_card", defaultValue: "P名刺の QR ではありません。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// P名刺の QR ではありません。紙の名刺に刷られた QR は、名刺入れの「紙の名刺を取り込む」から読めます。 — P名刺の画面
        static var exchangeNotCardLink: LocalizedStringResource {
            LocalizedStringResource("producer_card.exchange.not_card_link", defaultValue: "P名刺の QR ではありません。紙の名刺に刷られた QR は、名刺入れの「紙の名刺を取り込む」から読めます。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 相手のアプリで読むと、近くの iPhone どうしなら担当の画像も元の画質のまま届き、相手の名刺も受け取れます。アプリが無い人がカメラで読むと、Web の名刺ページが開きます。 — P名刺の画面
        static var exchangeNote: LocalizedStringResource {
            LocalizedStringResource("producer_card.exchange.note", defaultValue: "相手のアプリで読むと、近くの iPhone どうしなら担当の画像も元の画質のまま届き、相手の名刺も受け取れます。アプリが無い人がカメラで読むと、Web の名刺ページが開きます。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当 {count} — P名刺の画面 — 引数: count (int)
        static func exchangeOshiCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.exchange.oshi_count", defaultValue: "担当 \(String(count))", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 読む — 相手の QR を読むタブ
        static var exchangeRead: LocalizedStringResource {
            LocalizedStringResource("producer_card.exchange.read", defaultValue: "読む", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name}さんの名刺を受け取りました — P名刺の画面 — 引数: name (string)
        static func exchangeReceived(name: String) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.exchange.received", defaultValue: "\(name)さんの名刺を受け取りました", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺入れに入れました。 — P名刺の画面
        static var exchangeReceivedMessage: LocalizedStringResource {
            LocalizedStringResource("producer_card.exchange.received_message", defaultValue: "名刺入れに入れました。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name}さんの名刺を名刺入れに入れました — P名刺の画面 — 引数: name (string)
        static func exchangeSaved(name: String) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.exchange.saved", defaultValue: "\(name)さんの名刺を名刺入れに入れました", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 相手の P名刺の QR を枠に入れてください。 — P名刺の画面
        static var exchangeScanNote: LocalizedStringResource {
            LocalizedStringResource("producer_card.exchange.scan_note", defaultValue: "相手の P名刺の QR を枠に入れてください。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺ファイルで送る — P名刺の画面
        static var exchangeSendFile: LocalizedStringResource {
            LocalizedStringResource("producer_card.exchange.send_file", defaultValue: "名刺ファイルで送る", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// AirDrop や Quick Share で写真と担当の画像ごと渡す — P名刺の画面
        static var exchangeSendFileDetail: LocalizedStringResource {
            LocalizedStringResource("producer_card.exchange.send_file_detail", defaultValue: "AirDrop や Quick Share で写真と担当の画像ごと渡す", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 見せる — 自分の QR を見せるタブ
        static var exchangeShow: LocalizedStringResource {
            LocalizedStringResource("producer_card.exchange.show", defaultValue: "見せる", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺交換 — P名刺の画面
        static var exchangeTitle: LocalizedStringResource {
            LocalizedStringResource("producer_card.exchange.title", defaultValue: "名刺交換", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// P名刺を作ると、名前・写真・好きな曲と参加の記録から画像ができます。 — P名刺の画面
        static var imageEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("producer_card.image.empty_message", defaultValue: "P名刺を作ると、名前・写真・好きな曲と参加の記録から画像ができます。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 画像を書き出す — P名刺の画面
        static var imageExport: LocalizedStringResource {
            LocalizedStringResource("producer_card.image.export", defaultValue: "画像を書き出す", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 画像を書き出せませんでした — P名刺の画面
        static var imageExportFailed: LocalizedStringResource {
            LocalizedStringResource("producer_card.image.export_failed", defaultValue: "画像を書き出せませんでした", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 記録の無いものは並びません。名前・P歴・写真・ひとこと・リンク・自分の QR は P名刺の編集で、担当ブランドは設定で直せます。 — P名刺の画面
        static var imageFooter: LocalizedStringResource {
            LocalizedStringResource("producer_card.image.footer", defaultValue: "記録の無いものは並びません。名前・P歴・写真・ひとこと・リンク・自分の QR は P名刺の編集で、担当ブランドは設定で直せます。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// P名刺から — P名刺の画面
        static var imageFromCard: LocalizedStringResource {
            LocalizedStringResource("producer_card.image.from_card", defaultValue: "P名刺から", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 設定の担当ブランドから — P名刺の画面
        static var imageFromSettings: LocalizedStringResource {
            LocalizedStringResource("producer_card.image.from_settings", defaultValue: "設定の担当ブランドから", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 載せる公演を選ぶ — P名刺の画面
        static var imagePickShows: LocalizedStringResource {
            LocalizedStringResource("producer_card.image.pick_shows", defaultValue: "載せる公演を選ぶ", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 載せるユニットを選ぶ ({max} つまで) — P名刺の画面 — 引数: max (int)
        static func imagePickUnits(max: Int) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.image.pick_units", defaultValue: "載せるユニットを選ぶ (\(String(max)) つまで)", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {title}の見本 — title は画像の様式の名前 — 引数: title (string)
        static func imagePreviewA11y(title: String) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.image.preview.a11y", defaultValue: "\(title)の見本", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// もう一度試すか、アプリを再起動してください。 — P名刺の画面
        static var imageRetryHint: LocalizedStringResource {
            LocalizedStringResource("producer_card.image.retry_hint", defaultValue: "もう一度試すか、アプリを再起動してください。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 保存できませんでした — P名刺の画面
        static var imageSaveFailed: LocalizedStringResource {
            LocalizedStringResource("producer_card.image.save_failed", defaultValue: "保存できませんでした", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 大きさ — P名刺の画面
        static var imageSize: LocalizedStringResource {
            LocalizedStringResource("producer_card.image.size", defaultValue: "大きさ", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// SNS に貼る画像 — P名刺の画面
        static var imageTitle: LocalizedStringResource {
            LocalizedStringResource("producer_card.image.title", defaultValue: "SNS に貼る画像", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// メモ — 名刺に残す自分用のメモ
        static var memo: LocalizedStringResource {
            LocalizedStringResource("producer_card.memo", defaultValue: "メモ", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// メモは端末の中だけに置きます。相手には見えません。 — P名刺の画面
        static var memoPrivateNote: LocalizedStringResource {
            LocalizedStringResource("producer_card.memo.private_note", defaultValue: "メモは端末の中だけに置きます。相手には見えません。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 物販列で隣。蒼い鳥の話で盛り上がった — メモの入力例。蒼い鳥 は曲名なので訳さない
        static var memoPrompt: LocalizedStringResource {
            LocalizedStringResource("producer_card.memo.prompt", defaultValue: "物販列で隣。蒼い鳥の話で盛り上がった", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// メモを保存できませんでした — P名刺の画面
        static var memoSaveFailed: LocalizedStringResource {
            LocalizedStringResource("producer_card.memo.save_failed", defaultValue: "メモを保存できませんでした", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 渡す・しまう — 見出し
        static var mineActions: LocalizedStringResource {
            LocalizedStringResource("producer_card.mine.actions", defaultValue: "渡す・しまう", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 受け取った名刺を公演ごとに — P名刺の画面
        static var mineCaseDetail: LocalizedStringResource {
            LocalizedStringResource("producer_card.mine.case_detail", defaultValue: "受け取った名刺を公演ごとに", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺を作る — P名刺の画面
        static var mineCreate: LocalizedStringResource {
            LocalizedStringResource("producer_card.mine.create", defaultValue: "名刺を作る", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 自作の画像は名刺ファイルと近くの iPhone で渡した相手に届きます。QR だけで受け取った人と Web では入場証で見えます。 — 入場証は名刺のデザインの名前
        static var mineCustomNote: LocalizedStringResource {
            LocalizedStringResource("producer_card.mine.custom_note", defaultValue: "自作の画像は名刺ファイルと近くの iPhone で渡した相手に届きます。QR だけで受け取った人と Web では入場証で見えます。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// QR に収めるため、古い参加公演 {count} 件を名刺から外しています。 — P名刺の画面 — 引数: count (count)
        static func mineDroppedShows(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.mine.dropped_shows", defaultValue: "QR に収めるため、古い参加公演 \(count) 件を名刺から外しています。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺を編集 — P名刺の画面
        static var mineEdit: LocalizedStringResource {
            LocalizedStringResource("producer_card.mine.edit", defaultValue: "名刺を編集", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名前とひとことを書くと、担当と参加の記録はアプリから自動で入ります。 — P名刺の画面
        static var mineEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("producer_card.mine.empty.message", defaultValue: "名前とひとことを書くと、担当と参加の記録はアプリから自動で入ります。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まだ P名刺がありません — P名刺の画面
        static var mineEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("producer_card.mine.empty.title", defaultValue: "まだ P名刺がありません", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 交換する — P名刺の画面
        static var mineExchange: LocalizedStringResource {
            LocalizedStringResource("producer_card.mine.exchange", defaultValue: "交換する", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// QR を見せる・読む。名刺ファイルでも送れる — P名刺の画面
        static var mineExchangeDetail: LocalizedStringResource {
            LocalizedStringResource("producer_card.mine.exchange_detail", defaultValue: "QR を見せる・読む。名刺ファイルでも送れる", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 履歴書の様式で、担当・好きな曲・記録を 1 枚に — P名刺の画面
        static var mineImageDetail: LocalizedStringResource {
            LocalizedStringResource("producer_card.mine.image_detail", defaultValue: "履歴書の様式で、担当・好きな曲・記録を 1 枚に", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 持っている名刺を取り込む — P名刺の画面
        static var mineImport: LocalizedStringResource {
            LocalizedStringResource("producer_card.mine.import", defaultValue: "持っている名刺を取り込む", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 作った名刺の画像や紙の名刺の写真を、そのまま自分の P名刺にします — P名刺の画面
        static var mineImportDetail: LocalizedStringResource {
            LocalizedStringResource("producer_card.mine.import_detail", defaultValue: "作った名刺の画像や紙の名刺の写真を、そのまま自分の P名刺にします", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 91×55mm の名刺の表と裏を画像で書き出す — P名刺の画面
        static var minePrintDetail: LocalizedStringResource {
            LocalizedStringResource("producer_card.mine.print_detail", defaultValue: "91×55mm の名刺の表と裏を画像で書き出す", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名前 — プロデューサー名。名前が空のときの見本にも出る
        static var name: LocalizedStringResource {
            LocalizedStringResource("producer_card.name", defaultValue: "名前", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {max}文字までです — P名刺の画面 — 引数: max (int)
        static func nameTooLong(max: Int) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.name.too_long", defaultValue: "\(String(max))文字までです", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当 — アイドルの担当。欄の見出し
        static var oshi: LocalizedStringResource {
            LocalizedStringResource("producer_card.oshi", defaultValue: "担当", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name} ほか{others}人 — 担当が 2 人以上いる名刺の要約 — 引数: name (string), others (int)
        static func oshiAndOthers(name: String, others: Int) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.oshi.and_others", defaultValue: "\(name) ほか\(String(others))人", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}人 — アプリの担当の人数 — 引数: count (count)
        static func oshiAppCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.oshi.app_count", defaultValue: "\(count)人", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アプリの担当 — アプリで担当にしているアイドル
        static var oshiAppOshi: LocalizedStringResource {
            LocalizedStringResource("producer_card.oshi.app_oshi", defaultValue: "アプリの担当", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アイドル詳細で「担当」を付けると、ここから名刺に載せる担当を選べます。 — P名刺の画面
        static var oshiEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("producer_card.oshi.empty.message", defaultValue: "アイドル詳細で「担当」を付けると、ここから名刺に載せる担当を選べます。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当がいません — P名刺の画面
        static var oshiEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("producer_card.oshi.empty.title", defaultValue: "担当がいません", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まだ選んでいないので、ブランドごとに 1 人ずつ載せています。選ぶとその人だけ・その順になります。 — P名刺の画面
        static var oshiFooterAuto: LocalizedStringResource {
            LocalizedStringResource("producer_card.oshi.footer_auto", defaultValue: "まだ選んでいないので、ブランドごとに 1 人ずつ載せています。選ぶとその人だけ・その順になります。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺に載せられるのは {max} 人までです。足すときは先にどれかを外してください。 — P名刺の画面 — 引数: max (int)
        static func oshiFooterFull(max: Int) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.oshi.footer_full", defaultValue: "名刺に載せられるのは \(String(max)) 人までです。足すときは先にどれかを外してください。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 載せる順に並びます。引いて並べ替え、左に引くと外します (1 人は残します)。 — P名刺の画面
        static var oshiFooterPicked: LocalizedStringResource {
            LocalizedStringResource("producer_card.oshi.footer_picked", defaultValue: "載せる順に並びます。引いて並べ替え、左に引くと外します (1 人は残します)。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}人 — 名刺に載せる担当の人数 — 引数: count (count)
        static func oshiPickedCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.oshi.picked_count", defaultValue: "\(count)人", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺に載せる担当 — P名刺の画面
        static var oshiPickerTitle: LocalizedStringResource {
            LocalizedStringResource("producer_card.oshi.picker_title", defaultValue: "名刺に載せる担当", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// おまかせに戻す — 選んだ担当をやめて、アプリに任せる
        static var oshiResetAuto: LocalizedStringResource {
            LocalizedStringResource("producer_card.oshi.reset_auto", defaultValue: "おまかせに戻す", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 紙の名刺 — アプリの P名刺ではない、紙でもらった名刺
        static var paper: LocalizedStringResource {
            LocalizedStringResource("producer_card.paper", defaultValue: "紙の名刺", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当を付ける — P名刺の画面
        static var paperAddOshi: LocalizedStringResource {
            LocalizedStringResource("producer_card.paper.add_oshi", defaultValue: "担当を付ける", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 裏の写真 — P名刺の画面
        static var paperBackA11y: LocalizedStringResource {
            LocalizedStringResource("producer_card.paper.back.a11y", defaultValue: "裏の写真", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当を選び直す — P名刺の画面
        static var paperChangeOshi: LocalizedStringResource {
            LocalizedStringResource("producer_card.paper.change_oshi", defaultValue: "担当を選び直す", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 読み取れたもの — P名刺の画面
        static var paperFound: LocalizedStringResource {
            LocalizedStringResource("producer_card.paper.found", defaultValue: "読み取れたもの", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// P名刺の QR: {name} — P名刺の画面 — 引数: name (string)
        static func paperFoundCard(name: String) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.paper.found_card", defaultValue: "P名刺の QR: \(name)", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 表の写真 — P名刺の画面
        static var paperFrontA11y: LocalizedStringResource {
            LocalizedStringResource("producer_card.paper.front.a11y", defaultValue: "表の写真", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// どこで会ったか・何を話したか — P名刺の画面
        static var paperMemoPrompt: LocalizedStringResource {
            LocalizedStringResource("producer_card.paper.memo_prompt", defaultValue: "どこで会ったか・何を話したか", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// かるたP — 名前の入力例
        static var paperNamePrompt: LocalizedStringResource {
            LocalizedStringResource("producer_card.paper.name_prompt", defaultValue: "かるたP", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺の四隅が見つからないので写真のままです — P名刺の画面
        static var paperNoCorners: LocalizedStringResource {
            LocalizedStringResource("producer_card.paper.no_corners", defaultValue: "名刺の四隅が見つからないので写真のままです", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// QR は見つかりませんでした — P名刺の画面
        static var paperNoQr: LocalizedStringResource {
            LocalizedStringResource("producer_card.paper.no_qr", defaultValue: "QR は見つかりませんでした", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 写真は端末の中だけに置きます。文字は読み取らないので、名前は入力してください。 — P名刺の画面
        static var paperNote: LocalizedStringResource {
            LocalizedStringResource("producer_card.paper.note", defaultValue: "写真は端末の中だけに置きます。文字は読み取らないので、名前は入力してください。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 写真から選ぶ — P名刺の画面
        static var paperPickPhoto: LocalizedStringResource {
            LocalizedStringResource("producer_card.paper.pick_photo", defaultValue: "写真から選ぶ", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// QR を探しています — P名刺の画面
        static var paperReading: LocalizedStringResource {
            LocalizedStringResource("producer_card.paper.reading", defaultValue: "QR を探しています", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 撮り直す — P名刺の画面
        static var paperReshoot: LocalizedStringResource {
            LocalizedStringResource("producer_card.paper.reshoot", defaultValue: "撮り直す", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// カメラで撮る — P名刺の画面
        static var paperShoot: LocalizedStringResource {
            LocalizedStringResource("producer_card.paper.shoot", defaultValue: "カメラで撮る", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 表と裏 — P名刺の画面
        static var paperSides: LocalizedStringResource {
            LocalizedStringResource("producer_card.paper.sides", defaultValue: "表と裏", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 載せる順に並びます。引いて並べ替え、左に引くと外します。 — P名刺の画面
        static var pickerFooterOrder: LocalizedStringResource {
            LocalizedStringResource("producer_card.picker.footer_order", defaultValue: "載せる順に並びます。引いて並べ替え、左に引くと外します。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 読み取るとアプリの名刺入れに入ります。アプリが無ければ Web で開きます。 — 紙の名刺の QR の下に刷る文
        static var printExchangeNote: LocalizedStringResource {
            LocalizedStringResource("producer_card.print.exchange_note", defaultValue: "読み取るとアプリの名刺入れに入ります。アプリが無ければ Web で開きます。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 自作の裏 — P名刺の画面
        static var printFaceBack: LocalizedStringResource {
            LocalizedStringResource("producer_card.print.face_back", defaultValue: "自作の裏", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 日付を刷るのは、記録の数がその時点のものだからです。書き出した画像はそのまま名刺の印刷に使えます (1638×990px)。 — P名刺の画面
        static var printFooter: LocalizedStringResource {
            LocalizedStringResource("producer_card.print.footer", defaultValue: "日付を刷るのは、記録の数がその時点のものだからです。書き出した画像はそのまま名刺の印刷に使えます (1638×990px)。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 紙に刷る — P名刺の画面
        static var printTitle: LocalizedStringResource {
            LocalizedStringResource("producer_card.print.title", defaultValue: "紙に刷る", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 交換用の QR — P名刺の画面
        static var qrExchange: LocalizedStringResource {
            LocalizedStringResource("producer_card.qr.exchange", defaultValue: "交換用の QR", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// アプリで読むと名刺入れに入ります — P名刺の画面
        static var qrExchangeCaption: LocalizedStringResource {
            LocalizedStringResource("producer_card.qr.exchange_caption", defaultValue: "アプリで読むと名刺入れに入ります", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 読み取ると {url} が開きます。 — url は短くした URL — 引数: url (string)
        static func qrOpens(url: String) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.qr.opens", defaultValue: "読み取ると \(url) が開きます。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 自分の QR — lit.link など自分で決めた URL の QR
        static var qrOwn: LocalizedStringResource {
            LocalizedStringResource("producer_card.qr.own", defaultValue: "自分の QR", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 自分の QR コード — P名刺の画面
        static var qrOwnCode: LocalizedStringResource {
            LocalizedStringResource("producer_card.qr.own_code", defaultValue: "自分の QR コード", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺を読めませんでした — P名刺の画面
        static var receiveFailed: LocalizedStringResource {
            LocalizedStringResource("producer_card.receive.failed", defaultValue: "名刺を読めませんでした", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 新しい版のアプリで作られた名刺かもしれません。アプリを最新にしてからもう一度読んでください。 — P名刺の画面
        static var receiveFailedMessage: LocalizedStringResource {
            LocalizedStringResource("producer_card.receive.failed_message", defaultValue: "新しい版のアプリで作られた名刺かもしれません。アプリを最新にしてからもう一度読んでください。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 近くに相手の iPhone が見つかりませんでした。名刺は QR の中身だけで保存できます。写真と担当の画像は、相手に「名刺ファイルで送る」で送ってもらうと届きます。 — P名刺の画面
        static var receiveNearbyNotFound: LocalizedStringResource {
            LocalizedStringResource("producer_card.receive.nearby_not_found", defaultValue: "近くに相手の iPhone が見つかりませんでした。名刺は QR の中身だけで保存できます。写真と担当の画像は、相手に「名刺ファイルで送る」で送ってもらうと届きます。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 写真と画像を受け取りました。 — P名刺の画面
        static var receiveNearbyReceived: LocalizedStringResource {
            LocalizedStringResource("producer_card.receive.nearby_received", defaultValue: "写真と画像を受け取りました。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 相手の名刺を受け取りました (写真・担当の画像は設定されていません)。 — P名刺の画面
        static var receiveNearbyReceivedPlain: LocalizedStringResource {
            LocalizedStringResource("producer_card.receive.nearby_received_plain", defaultValue: "相手の名刺を受け取りました (写真・担当の画像は設定されていません)。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 近くの相手の iPhone から写真と担当の画像を受け取っています…。繋がると、あなたの名刺も相手の名刺入れに渡ります (× でやめると相手には渡りません)。 — P名刺の画面
        static var receiveNearbyReceiving: LocalizedStringResource {
            LocalizedStringResource("producer_card.receive.nearby_receiving", defaultValue: "近くの相手の iPhone から写真と担当の画像を受け取っています…。繋がると、あなたの名刺も相手の名刺入れに渡ります (× でやめると相手には渡りません)。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺を受け取る — P名刺の画面
        static var receiveTitle: LocalizedStringResource {
            LocalizedStringResource("producer_card.receive.title", defaultValue: "名刺を受け取る", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 受け取った公演 — 名刺を受け取った公演
        static var receivedShow: LocalizedStringResource {
            LocalizedStringResource("producer_card.received_show", defaultValue: "受け取った公演", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演に紐づけない — P名刺の画面
        static var receivedShowNone: LocalizedStringResource {
            LocalizedStringResource("producer_card.received_show.none", defaultValue: "公演に紐づけない", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演・曲・アイドル・会場をすべて並べる — P名刺の画面
        static var reportDetailSubtitle: LocalizedStringResource {
            LocalizedStringResource("producer_card.report.detail_subtitle", defaultValue: "公演・曲・アイドル・会場をすべて並べる", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演に参加の印を付けると、1 年の記録がここにまとまります。 — P名刺の画面
        static var reportEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("producer_card.report.empty_message", defaultValue: "公演に参加の印を付けると、1 年の記録がここにまとまります。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {year} 年に参加した公演はまだありません — P名刺の画面 — 引数: year (string)
        static func reportEmptyTitle(year: String) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.report.empty_title", defaultValue: "\(year) 年に参加した公演はまだありません", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// P 活動報告 — 年の振り返りを開く行
        static var reportLink: LocalizedStringResource {
            LocalizedStringResource("producer_card.report.link", defaultValue: "P 活動報告", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 1 年の現場を、1 枚ずつめくって振り返る — P名刺の画面
        static var reportLinkDetail: LocalizedStringResource {
            LocalizedStringResource("producer_card.report.link_detail", defaultValue: "1 年の現場を、1 枚ずつめくって振り返る", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 参加した年の現場を、1 枚ずつめくって振り返る — P名刺の画面
        static var reportLinkDetailPast: LocalizedStringResource {
            LocalizedStringResource("producer_card.report.link_detail_past", defaultValue: "参加した年の現場を、1 枚ずつめくって振り返る", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {year} 年の P 活動報告 — 年の振り返りを開く行 — 引数: year (string)
        static func reportLinkYear(year: String) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.report.link_year", defaultValue: "\(year) 年の P 活動報告", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 使った金額 — P名刺の画面
        static var reportMoneyTitle: LocalizedStringResource {
            LocalizedStringResource("producer_card.report.money_title", defaultValue: "使った金額", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 画像を選んでください — P名刺の画面
        static var reportPickImage: LocalizedStringResource {
            LocalizedStringResource("producer_card.report.pick_image", defaultValue: "画像を選んでください", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count} 枚をシェア — P名刺の画面 — 引数: count (count)
        static func reportShareCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.report.share_count", defaultValue: "\(count) 枚をシェア", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 画像を作れませんでした — P名刺の画面
        static var reportShareFailed: LocalizedStringResource {
            LocalizedStringResource("producer_card.report.share_failed", defaultValue: "画像を作れませんでした", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// シェアする画像 — P名刺の画面
        static var reportShareTitle: LocalizedStringResource {
            LocalizedStringResource("producer_card.report.share_title", defaultValue: "シェアする画像", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {year} 年 — P名刺の画面 — 引数: year (string)
        static func reportYear(year: String) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.report.year", defaultValue: "\(year) 年", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {year} 年 ▾ — 年を選ぶメニューのボタン — 引数: year (string)
        static func reportYearMenu(year: String) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.report.year_menu", defaultValue: "\(year) 年 ▾", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ほかの年を開く — P名刺の画面
        static var reportYearMenuA11y: LocalizedStringResource {
            LocalizedStringResource("producer_card.report.year_menu.a11y", defaultValue: "ほかの年を開く", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 円 — 金額の単位
        static var reportYen: LocalizedStringResource {
            LocalizedStringResource("producer_card.report.yen", defaultValue: "円", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 参加した公演 — P名刺の画面
        static var showsAttended: LocalizedStringResource {
            LocalizedStringResource("producer_card.shows.attended", defaultValue: "参加した公演", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}公演 — 参加した公演の数 — 引数: count (count)
        static func showsAttendedCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.shows.attended_count", defaultValue: "\(count)公演", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まだ選んでいないので、お気に入りに付けたライブの公演を新しい順に載せています。選び直すとその順になります。 — P名刺の画面
        static var showsFooterAuto: LocalizedStringResource {
            LocalizedStringResource("producer_card.shows.footer_auto", defaultValue: "まだ選んでいないので、お気に入りに付けたライブの公演を新しい順に載せています。選び直すとその順になります。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 載せられるのは {max} 公演までです。足すときは先にどれかを外してください。 — P名刺の画面 — 引数: max (int)
        static func showsFooterFull(max: Int) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.shows.footer_full", defaultValue: "載せられるのは \(String(max)) 公演までです。足すときは先にどれかを外してください。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 思い出の公演 — 画面の題
        static var showsMemories: LocalizedStringResource {
            LocalizedStringResource("producer_card.shows.memories", defaultValue: "思い出の公演", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 下の参加した公演から選んでください。 — P名刺の画面
        static var showsPickBelow: LocalizedStringResource {
            LocalizedStringResource("producer_card.shows.pick_below", defaultValue: "下の参加した公演から選んでください。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 載せる公演 — SNS に貼る画像に載せる公演
        static var showsPickerTitle: LocalizedStringResource {
            LocalizedStringResource("producer_card.shows.picker_title", defaultValue: "載せる公演", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演名・会場で検索 — P名刺の画面
        static var showsSearch: LocalizedStringResource {
            LocalizedStringResource("producer_card.shows.search", defaultValue: "公演名・会場で検索", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 裏 — 名刺の裏
        static var sideBack: LocalizedStringResource {
            LocalizedStringResource("producer_card.side.back", defaultValue: "裏", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 表 — 名刺の表
        static var sideFront: LocalizedStringResource {
            LocalizedStringResource("producer_card.side.front", defaultValue: "表", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲の一覧や詳細でお気に入りに付けた曲から選べます。 — P名刺の画面
        static var songsEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("producer_card.songs.empty.message", defaultValue: "曲の一覧や詳細でお気に入りに付けた曲から選べます。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// お気に入りの曲がありません — P名刺の画面
        static var songsEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("producer_card.songs.empty.title", defaultValue: "お気に入りの曲がありません", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// お気に入りの曲 — P名刺の画面
        static var songsFavorites: LocalizedStringResource {
            LocalizedStringResource("producer_card.songs.favorites", defaultValue: "お気に入りの曲", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}曲 — お気に入りの曲の数 — 引数: count (count)
        static func songsFavoritesCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.songs.favorites_count", defaultValue: "\(count)曲", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まだ選んでいないので、お気に入りに付けた新しい順に載せています。選び直すとその順になります。 — P名刺の画面
        static var songsFooterAuto: LocalizedStringResource {
            LocalizedStringResource("producer_card.songs.footer_auto", defaultValue: "まだ選んでいないので、お気に入りに付けた新しい順に載せています。選び直すとその順になります。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 載せられるのは {max} 曲までです。足すときは先にどれかを外してください。 — P名刺の画面 — 引数: max (int)
        static func songsFooterFull(max: Int) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.songs.footer_full", defaultValue: "載せられるのは \(String(max)) 曲までです。足すときは先にどれかを外してください。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 載せる曲を選ぶ — P名刺の画面
        static var songsPick: LocalizedStringResource {
            LocalizedStringResource("producer_card.songs.pick", defaultValue: "載せる曲を選ぶ", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 下のお気に入りの曲から選んでください。 — P名刺の画面
        static var songsPickBelow: LocalizedStringResource {
            LocalizedStringResource("producer_card.songs.pick_below", defaultValue: "下のお気に入りの曲から選んでください。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 載せる曲 — SNS に貼る画像に載せる曲
        static var songsPickerTitle: LocalizedStringResource {
            LocalizedStringResource("producer_card.songs.picker_title", defaultValue: "載せる曲", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲名で検索 — P名刺の画面
        static var songsSearch: LocalizedStringResource {
            LocalizedStringResource("producer_card.songs.search", defaultValue: "曲名で検索", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 次の現場 — 次に参加する公演
        static var statNextShow: LocalizedStringResource {
            LocalizedStringResource("producer_card.stat.next_show", defaultValue: "次の現場", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 参加公演 — 数のラベル
        static var statShows: LocalizedStringResource {
            LocalizedStringResource("producer_card.stat.shows", defaultValue: "参加公演", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公演 — 参加した公演の数の単位
        static var statShowsUnit: LocalizedStringResource {
            LocalizedStringResource("producer_card.stat.shows_unit", defaultValue: "公演", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {shows} 公演 — shows は桁区切り済みの公演の数 — 引数: shows (string)
        static func statShowsValue(shows: String) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.stat.shows_value", defaultValue: "\(shows) 公演", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 回収曲 — ライブで生で聴いた曲の数のラベル
        static var statSongs: LocalizedStringResource {
            LocalizedStringResource("producer_card.stat.songs", defaultValue: "回収曲", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲 — 曲の数の単位
        static var statSongsUnit: LocalizedStringResource {
            LocalizedStringResource("producer_card.stat.songs_unit", defaultValue: "曲", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {songs} 曲 — songs は桁区切り済みの曲の数 — 引数: songs (string)
        static func statSongsValue(songs: String) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.stat.songs_value", defaultValue: "\(songs) 曲", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 素材 — 名刺の上に置く小さな画像
        static var sticker: LocalizedStringResource {
            LocalizedStringResource("producer_card.sticker", defaultValue: "素材", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 素材を足す — P名刺の画面
        static var stickerAdd: LocalizedStringResource {
            LocalizedStringResource("producer_card.sticker.add", defaultValue: "素材を足す", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 写真から選んで、背景を切り抜くこともできます — P名刺の画面
        static var stickerAddDetail: LocalizedStringResource {
            LocalizedStringResource("producer_card.sticker.add_detail", defaultValue: "写真から選んで、背景を切り抜くこともできます", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 背景を切り抜く — 写っている人や物だけを残す切り替え
        static var stickerCutout: LocalizedStringResource {
            LocalizedStringResource("producer_card.sticker.cutout", defaultValue: "背景を切り抜く", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 背景を切り抜いた素材 — 背景を切り抜いた画像の読み上げ
        static var stickerCutoutA11y: LocalizedStringResource {
            LocalizedStringResource("producer_card.sticker.cutout.a11y", defaultValue: "背景を切り抜いた素材", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 写っている人や物だけを残して、まわりを透明にします — P名刺の画面
        static var stickerCutoutDetail: LocalizedStringResource {
            LocalizedStringResource("producer_card.sticker.cutout_detail", defaultValue: "写っている人や物だけを残して、まわりを透明にします", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 切り抜いています — P名刺の画面
        static var stickerCutting: LocalizedStringResource {
            LocalizedStringResource("producer_card.sticker.cutting", defaultValue: "切り抜いています", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 素材は名刺ファイルと近くの端末で渡した相手に届きます。QR だけで受け取った人と Web では出ません。 — P名刺の画面
        static var stickerDeliveryNote: LocalizedStringResource {
            LocalizedStringResource("producer_card.sticker.delivery_note", defaultValue: "素材は名刺ファイルと近くの端末で渡した相手に届きます。QR だけで受け取った人と Web では出ません。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 素材を押して選び、引いて動かします。2 本指でつまむと大きさ、ひねると傾きが変わります。 — P名刺の画面
        static var stickerHintSelect: LocalizedStringResource {
            LocalizedStringResource("producer_card.sticker.hint_select", defaultValue: "素材を押して選び、引いて動かします。2 本指でつまむと大きさ、ひねると傾きが変わります。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 2 本指でつまむと大きさ、ひねると傾きが変わります。何も無いところを押すと選び終わります。 — P名刺の画面
        static var stickerHintSelected: LocalizedStringResource {
            LocalizedStringResource("producer_card.sticker.hint_selected", defaultValue: "2 本指でつまむと大きさ、ひねると傾きが変わります。何も無いところを押すと選び終わります。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 素材は {max} 枚までです。 — P名刺の画面 — 引数: max (int)
        static func stickerMax(max: Int) -> LocalizedStringResource {
            LocalizedStringResource("producer_card.sticker.max", defaultValue: "素材は \(String(max)) 枚までです。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 切り抜ける人や物が見つかりませんでした。写っているものがはっきりした画像で試してください。 — P名刺の画面
        static var stickerNoSubject: LocalizedStringResource {
            LocalizedStringResource("producer_card.sticker.no_subject", defaultValue: "切り抜ける人や物が見つかりませんでした。写っているものがはっきりした画像で試してください。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 素材を置く — P名刺の画面
        static var stickerPlace: LocalizedStringResource {
            LocalizedStringResource("producer_card.sticker.place", defaultValue: "素材を置く", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺の上で動かす・大きさ・傾き・重なり — P名刺の画面
        static var stickerPlaceDetail: LocalizedStringResource {
            LocalizedStringResource("producer_card.sticker.place_detail", defaultValue: "名刺の上で動かす・大きさ・傾き・重なり", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 置き終える — P名刺の画面
        static var stickerPlaceDoneA11y: LocalizedStringResource {
            LocalizedStringResource("producer_card.sticker.place_done.a11y", defaultValue: "置き終える", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 画像を用意できませんでした。 — P名刺の画面
        static var stickerPrepareFailed: LocalizedStringResource {
            LocalizedStringResource("producer_card.sticker.prepare_failed", defaultValue: "画像を用意できませんでした。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 透明な部分のある画像 (PNG) はそのまま使えます。切り抜きは端末の中だけで行い、画像をどこにも送りません。 — P名刺の画面
        static var stickerPrivacy: LocalizedStringResource {
            LocalizedStringResource("producer_card.sticker.privacy", defaultValue: "透明な部分のある画像 (PNG) はそのまま使えます。切り抜きは端末の中だけで行い、画像をどこにも送りません。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// いちばん上に — 重なりのいちばん上に出す
        static var stickerToFront: LocalizedStringResource {
            LocalizedStringResource("producer_card.sticker.to_front", defaultValue: "いちばん上に", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この端末では切り抜けませんでした。 — P名刺の画面
        static var stickerUnsupported: LocalizedStringResource {
            LocalizedStringResource("producer_card.sticker.unsupported", defaultValue: "この端末では切り抜けませんでした。", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// P名刺 — プロデューサーの名刺の機能の名前
        static var title: LocalizedStringResource {
            LocalizedStringResource("producer_card.title", defaultValue: "P名刺", table: "ProducerCard", locale: L10n.locale, bundle: L10n.bundle)
        }
    }
}
