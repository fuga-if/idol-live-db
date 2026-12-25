// 生成物: i18n/catalog/producer_card.json → python3 tools/i18n/i18n.py generate。手で直さない。
package com.fugaif.imaslivedb.i18n.generated

import com.fugaif.imaslivedb.R
import com.fugaif.imaslivedb.i18n.DisplayText

/** i18n/catalog/producer_card.json の文言。L10n.ProducerCard から引く (iOS の L10n.ProducerCard と同じ名前)。 */
object L10nProducerCard {
    /** 削除 — 名刺を消す */
    val actionDelete: DisplayText get() = DisplayText.Res(R.string.producer_card_action_delete)
    /** 削除できませんでした — 理由が分からないときの失敗の文 */
    val actionDeleteFailed: DisplayText get() = DisplayText.Res(R.string.producer_card_action_delete_failed)
    /** 外す — 名刺から外す */
    val actionRemove: DisplayText get() = DisplayText.Res(R.string.producer_card_action_remove)
    /** QR を読む — 名刺を受け取るボタン */
    val actionScanQr: DisplayText get() = DisplayText.Res(R.string.producer_card_action_scan_qr)
    /** 名刺を足す — + ボタンの読み上げ */
    val caseAddA11y: DisplayText get() = DisplayText.Res(R.string.producer_card_case_add_a11y)
    /** 名刺を消せませんでした — P名刺の画面 */
    val caseDeleteFailed: DisplayText get() = DisplayText.Res(R.string.producer_card_case_delete_failed)
    /** 会場で相手の P名刺の QR を読むか、紙の名刺を撮って取り込むと、受け取った公演ごとにここへしまわれます。 — P名刺の画面 */
    val caseEmptyMessage: DisplayText get() = DisplayText.Res(R.string.producer_card_case_empty_message)
    /** まだ名刺がありません — P名刺の画面 */
    val caseEmptyTitle: DisplayText get() = DisplayText.Res(R.string.producer_card_case_empty_title)
    /** 紙の名刺を取り込む — メニューの項目 */
    val caseImportPaper: DisplayText get() = DisplayText.Res(R.string.producer_card_case_import_paper)
    /** 公演に紐づかない名刺 — 公演ごとの節の見出し */
    val caseNoShow: DisplayText get() = DisplayText.Res(R.string.producer_card_case_no_show)
    /** 紙の名刺 · {summary} — summary は担当の名前や参加公演の数 — 引数: summary (string) */
    fun casePaperWithSummary(summary: String): DisplayText = DisplayText.Res(R.string.producer_card_case_paper_with_summary, listOf(summary))
    /** 名刺入れに入れられませんでした — P名刺の画面 */
    val caseSaveFailed: DisplayText get() = DisplayText.Res(R.string.producer_card_case_save_failed)
    /** 担当被り — 自分と同じ担当がいる名刺の札 */
    val caseSharedOshi: DisplayText get() = DisplayText.Res(R.string.producer_card_case_shared_oshi)
    /** 名刺入れ — 受け取った名刺を入れておく画面の名前 */
    val caseTitle: DisplayText get() = DisplayText.Res(R.string.producer_card_case_title)
    /** 枚 — 名刺の数の単位 (12枚) */
    val caseUnit: DisplayText get() = DisplayText.Res(R.string.producer_card_case_unit)
    /** 読めない名刺 — P名刺の画面 */
    val caseUnreadable: DisplayText get() = DisplayText.Res(R.string.producer_card_case_unreadable)
    /** はじめて同じ会場 — P名刺の画面 */
    val commonFirstVenue: DisplayText get() = DisplayText.Res(R.string.producer_card_common_first_venue)
    /** なし — P名刺の画面 */
    val commonNone: DisplayText get() = DisplayText.Res(R.string.producer_card_common_none)
    /** 同じ担当 — P名刺の画面 */
    val commonOshi: DisplayText get() = DisplayText.Res(R.string.producer_card_common_oshi)
    /** 同じ公演にいた — P名刺の画面 */
    val commonShows: DisplayText get() = DisplayText.Res(R.string.producer_card_common_shows)
    /** {count}回 — P名刺の画面 — 引数: count (count) */
    fun commonTimes(count: Int): DisplayText = DisplayText.Plural(R.plurals.producer_card_common_times, count, listOf(count))
    /** あなたとの共通点 — P名刺の画面 */
    val commonTitle: DisplayText get() = DisplayText.Res(R.string.producer_card_common_title)
    /** 丸い取っ手を名刺の四隅に合わせると、真上から撮ったように平らにして切り抜きます。 — P名刺の画面 */
    val cornersNote: DisplayText get() = DisplayText.Res(R.string.producer_card_corners_note)
    /** 四隅を直す — 撮った名刺の四隅を直す */
    val cornersTitle: DisplayText get() = DisplayText.Res(R.string.producer_card_corners_title)
    /** {count}枚 — 名刺の枚数 — 引数: count (count) */
    fun count(count: Int): DisplayText = DisplayText.Plural(R.plurals.producer_card_count, count, listOf(count))
    /** 受け取った公演を変える — P名刺の画面 */
    val detailChangeShow: DisplayText get() = DisplayText.Res(R.string.producer_card_detail_change_show)
    /** この名刺を削除 — P名刺の画面 */
    val detailDelete: DisplayText get() = DisplayText.Res(R.string.producer_card_detail_delete)
    /** この名刺を削除しますか？ — P名刺の画面 */
    val detailDeleteConfirm: DisplayText get() = DisplayText.Res(R.string.producer_card_detail_delete_confirm)
    /** 名刺入れから消えます。写真と受け取った画像も消えます。 — P名刺の画面 */
    val detailDeleteMessage: DisplayText get() = DisplayText.Res(R.string.producer_card_detail_delete_message)
    /** 新しい版のアプリで作られた名刺かもしれません。アプリを最新にすると読めることがあります。 — P名刺の画面 */
    val detailFailedMessage: DisplayText get() = DisplayText.Res(R.string.producer_card_detail_failed_message)
    /** 直せませんでした — 理由が分からないときの失敗の文 */
    val detailFixFailed: DisplayText get() = DisplayText.Res(R.string.producer_card_detail_fix_failed)
    /** 会った記録 — P名刺の画面 */
    val detailMeetings: DisplayText get() = DisplayText.Res(R.string.producer_card_detail_meetings)
    /** どこで会ったか・何を話したかを残しておけます。 — P名刺の画面 */
    val detailMemoEmpty: DisplayText get() = DisplayText.Res(R.string.producer_card_detail_memo_empty)
    /** その他 — P名刺の画面 */
    val detailMoreA11y: DisplayText get() = DisplayText.Res(R.string.producer_card_detail_more_a11y)
    /** 公演に紐づかない — P名刺の画面 */
    val detailNoShow: DisplayText get() = DisplayText.Res(R.string.producer_card_detail_no_show)
    /** 紙の名刺の写真 — P名刺の画面 */
    val detailPhotoA11y: DisplayText get() = DisplayText.Res(R.string.producer_card_detail_photo_a11y)
    /** 写真は端末の中だけに置いています。 — P名刺の画面 */
    val detailPhotoFooter: DisplayText get() = DisplayText.Res(R.string.producer_card_detail_photo_footer)
    /** 選ぶ — P名刺の画面 */
    val detailPick: DisplayText get() = DisplayText.Res(R.string.producer_card_detail_pick)
    /** この時の名刺に戻す — P名刺の画面 */
    val detailRestore: DisplayText get() = DisplayText.Res(R.string.producer_card_detail_restore)
    /** この時の名刺に戻しますか？ — P名刺の画面 */
    val detailRestoreConfirm: DisplayText get() = DisplayText.Res(R.string.producer_card_detail_restore_confirm)
    /** 名前やリンクなどの中身を {date} に受け取った名刺に戻します。写真と担当の画像は今のままです。 — P名刺の画面 — 引数: date (string) */
    fun detailRestoreMessage(date: String): DisplayText = DisplayText.Res(R.string.producer_card_detail_restore_message, listOf(date))
    /** 名刺を直せませんでした — P名刺の画面 */
    val detailSaveFailed: DisplayText get() = DisplayText.Res(R.string.producer_card_detail_save_failed)
    /** 名刺 — P名刺の画面 */
    val detailTitle: DisplayText get() = DisplayText.Res(R.string.producer_card_detail_title)
    /** 参加した公演の一覧 — P名刺の画面 */
    val editAttended: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_attended)
    /** 共通点を出すのに使う — P名刺の画面 */
    val editAttendedDetail: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_attended_detail)
    /** メイン {names} — names はブランドの名前。いちばん推しているブランド — 引数: names (string) */
    fun editBrandsMain(names: String): DisplayText = DisplayText.Res(R.string.producer_card_edit_brands_main, listOf(names))
    /** まだありません — P名刺の画面 */
    val editBrandsNone: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_brands_none)
    /** 担当 {names} — names はブランドの名前 — 引数: names (string) */
    fun editBrandsOshi(names: String): DisplayText = DisplayText.Res(R.string.producer_card_edit_brands_oshi, listOf(names))
    /** 担当ブランドを選ぶ — P名刺の画面 */
    val editBrandsPick: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_brands_pick)
    /** 担当ブランド · アプリ全体の設定 — P名刺の画面 */
    val editBrandsTitle: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_brands_title)
    /** 名刺のデザイン — P名刺の画面 */
    val editDesign: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_design)
    /** 自作の画像 — P名刺の画面 */
    val editFace: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_face)
    /** 裏 (なくてもよい) — P名刺の画面 */
    val editFaceBackOptional: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_face_back_optional)
    /** 表の画像を選んでください — P名刺の画面 */
    val editFaceFrontRequired: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_face_front_required)
    /** 自分で作った名刺の画像がそのまま名刺の顔になります (91:55 の比が基本、違う比率でも切りません)。紙の名刺を撮った写真なら、四隅を見つけて平らにします。画像の QR は自分の QR に入ります。 — P名刺の画面 */
    val editFaceNote: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_face_note)
    /** 画像を選ぶ — P名刺の画面 */
    val editFacePick: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_face_pick)
    /** 選び直す — P名刺の画面 */
    val editFaceRepick: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_face_repick)
    /** 自作の名刺の{side} — side は「表」「裏 (なくてもよい)」 — 引数: side (string) */
    fun editFaceSideA11y(side: String): DisplayText = DisplayText.Res(R.string.producer_card_edit_face_side_a11y, listOf(side))
    /** 載せない — 名刺に載せない */
    val editHidden: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_hidden)
    /** 称号 — 称号ガチャで当てた肩書き */
    val editHonor: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_honor)
    /** {rarity} · 称号ガチャで当てた称号 — rarity は SSR など — 引数: rarity (string) */
    fun editHonorFromGacha(rarity: String): DisplayText = DisplayText.Res(R.string.producer_card_edit_honor_from_gacha, listOf(rarity))
    /** 称号ガチャで当てた称号を名刺に付けられます — P名刺の画面 */
    val editHonorHint: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_honor_hint)
    /** 付けない — P名刺の画面 */
    val editHonorNone: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_honor_none)
    /** 画像を読み込めませんでした。 — P名刺の画面 */
    val editImageFailed: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_image_failed)
    /** 刷る色 — 名刺を刷る 1 色 */
    val editInk: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_ink)
    /** 墨一色 — P名刺の画面 */
    val editInkBlackA11y: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_ink_black_a11y)
    /** {name}の色 — P名刺の画面 — 引数: name (string) */
    fun editInkIdolA11y(name: String): DisplayText = DisplayText.Res(R.string.producer_card_edit_ink_idol_a11y, listOf(name))
    /** リンク — P名刺の画面 */
    val editLinks: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_links)
    /** リンクを足す — P名刺の画面 */
    val editLinksAdd: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_links_add)
    /** リンクの書き方を確かめてください — P名刺の画面 */
    val editLinksInvalid: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_links_invalid)
    /** {label}を外す — label は X・リンク など、リンクの種類 — 引数: label (string) */
    fun editLinksRemoveA11y(label: String): DisplayText = DisplayText.Res(R.string.producer_card_edit_links_remove_a11y, listOf(label))
    /** ひとこと — 自己紹介の短い文 */
    val editMessage: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_message)
    /** 現地派・ライブ皆勤目指してます — ひとことの入力例 */
    val editMessagePrompt: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_message_prompt)
    /** ふがP — 名前の入力例 */
    val editNamePrompt: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_name_prompt)
    /** 参加予定なし — P名刺の画面 */
    val editNoNext: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_no_next)
    /** 名刺には同じ人と分かる名刺 id が入るので、古い版のアプリでは読めません (相手にアプリを最新にしてもらうと読めます)。 — P名刺の画面 */
    val editNoteCardId: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_note_card_id)
    /** デザインや自分の QR を載せた名刺は、古い版のアプリでは読めません (相手にアプリを最新にしてもらうと読めます)。 — P名刺の画面 */
    val editNoteNewDesign: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_note_new_design)
    /** 名刺の中身は QR に全部入ります。サーバには何も置かないので、圏外の会場でも交換できます。後から名刺を直したら、もう一度交換すると相手の名刺入れの名刺も新しくなります。 — P名刺の画面 */
    val editNoteOffline: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_note_offline)
    /** おまかせ (ブランドごとに 1 人) — P名刺の画面 */
    val editOshiAuto: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_oshi_auto)
    /** アイドル詳細で「担当」を付けると、ここに入ります — P名刺の画面 */
    val editOshiEmpty: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_oshi_empty)
    /** 名刺用の画像 — P名刺の画面 */
    val editOshiImage: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_oshi_image)
    /** 画像を選び直す — P名刺の画面 */
    val editOshiImageChange: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_oshi_image_change)
    /** {name}の名刺用の画像 — P名刺の画面 — 引数: name (string) */
    fun editOshiImageForIdol(name: String): DisplayText = DisplayText.Res(R.string.producer_card_edit_oshi_image_for_idol, listOf(name))
    /** 画像の印から、名刺だけに使う担当の画像を選べます (アプリの担当の画像はそのまま)。 — P名刺の画面 */
    val editOshiImageNote: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_oshi_image_note)
    /** アプリの担当の画像に戻す — P名刺の画面 */
    val editOshiImageReset: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_oshi_image_reset)
    /** 名刺に載せる担当を選ぶ — P名刺の画面 */
    val editOshiPick: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_oshi_pick)
    /** 選んだ {count} 人 (この順に載ります) — P名刺の画面 — 引数: count (count) */
    fun editOshiPicked(count: Int): DisplayText = DisplayText.Plural(R.plurals.producer_card_edit_oshi_picked, count, listOf(count))
    /** 担当 · アプリから — P名刺の画面 */
    val editOshiTitle: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_oshi_title)
    /** 名刺の写真 — P名刺の画面 */
    val editPhoto: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_photo)
    /** 写真を変える — P名刺の画面 */
    val editPhotoChange: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_photo_change)
    /** 引いて動かし、2 本の指で広げると、名刺の写真の枠に合わせられます。写真は端末の中と、名刺ファイル・近くの Android で渡した相手にだけ届きます (QR には入りません)。 — 写真の位置を直す画面の説明 */
    val editPhotoCropNoteAndroid: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_photo_crop_note_android)
    /** 写真の位置 — P名刺の画面 */
    val editPhotoCropTitle: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_photo_crop_title)
    /** 名前の横に正方形で載ります (X のアイコンは丸く)。担当の画像とは別です。 — P名刺の画面 */
    val editPhotoNote: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_photo_note)
    /** 写真を選ぶ — P名刺の画面 */
    val editPhotoPick: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_photo_pick)
    /** 位置を直す — P名刺の画面 */
    val editPhotoPosition: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_photo_position)
    /** 写真を外す — P名刺の画面 */
    val editPhotoRemove: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_photo_remove)
    /** X のアイコンを取っています… — P名刺の画面 */
    val editPhotoXLoading: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_photo_x_loading)
    /** X のアイコンを使う (@{handle}) — P名刺の画面 — 引数: handle (string) */
    fun editPhotoXUse(handle: String): DisplayText = DisplayText.Res(R.string.producer_card_edit_photo_x_use, listOf(handle))
    /** 写真を読み込めませんでした。 — P名刺の画面 */
    val editPhotoFailed: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_photo_failed)
    /** 名刺の見本 — P名刺の画面 */
    val editPreviewA11y: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_preview_a11y)
    /** 画像を整えています — P名刺の画面 */
    val editProcessingImage: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_processing_image)
    /** 画像の QR ({url}) を自分の QR に入れました。 — P名刺の画面 — 引数: url (string) */
    fun editQrFromFace(url: String): DisplayText = DisplayText.Res(R.string.producer_card_edit_qr_from_face, listOf(url))
    /** 名刺のリンクから選ぶ — P名刺の画面 */
    val editQrFromLinks: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_qr_from_links)
    /** 写真の QR を読む — P名刺の画面 */
    val editQrFromPhoto: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_qr_from_photo)
    /** アプリの P名刺の QR です。交換用の QR は名刺に初めから入っています。 — P名刺の画面 */
    val editQrIsCard: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_qr_is_card)
    /** 写真に QR が見つかりませんでした。 — P名刺の画面 */
    val editQrNotFound: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_qr_not_found)
    /** URL の QR ではありません。 — P名刺の画面 */
    val editQrNotUrl: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_qr_not_url)
    /** 自分の QR を外す — P名刺の画面 */
    val editQrRemoveA11y: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_qr_remove_a11y)
    /** この QR の URL は自分の QR にできません。 — P名刺の画面 */
    val editQrUnusable: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_qr_unusable)
    /** 名刺 id を作り直す — P名刺の画面 */
    val editRenewId: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_renew_id)
    /** 作り直す — P名刺の画面 */
    val editRenewIdAction: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_renew_id_action)
    /** 名刺 id を作り直しますか？ — P名刺の画面 */
    val editRenewIdConfirm: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_renew_id_confirm)
    /** 名刺 id を作り直しました (✓ で保存) — P名刺の画面 */
    val editRenewIdDone: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_renew_id_done)
    /** 作り直すと、相手の名刺入れではあなたの名刺が別の人の名刺になります (今までの会った記録とはつながりません)。 — P名刺の画面 */
    val editRenewIdNote: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_renew_id_note)
    /** 保存できませんでした。{reason} — reason は OS のエラー文 — 引数: reason (string) */
    fun editSaveFailedReason(reason: String): DisplayText = DisplayText.Res(R.string.producer_card_edit_save_failed_reason, listOf(reason))
    /** 判子の下にブランド名を刷る — 判子 = 担当の名前の丸い印 */
    val editShowBrand: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_show_brand)
    /** 参加公演数 — P名刺の画面 */
    val editShowCount: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_show_count)
    /** リンクを載せる — P名刺の画面 */
    val editShowLinks: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_show_links)
    /** 担当を載せる — P名刺の画面 */
    val editShowOshi: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_show_oshi)
    /** P歴の始まり — プロデューサー歴の始まりの年 */
    val editSince: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_since)
    /** 回収曲数 — P名刺の画面 */
    val editSongCount: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_song_count)
    /** おまかせ (お気に入りの新しい順)  {titles} — titles は「曲名」の並び — 引数: titles (string) */
    fun editSongsAuto(titles: String): DisplayText = DisplayText.Res(R.string.producer_card_edit_songs_auto, listOf(titles))
    /** 好きな曲と担当ブランドは名刺の QR には入らず、SNS に貼る画像に載ります。 — P名刺の画面 */
    val editSongsNote: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_songs_note)
    /** 好きな曲 · お気に入りから — P名刺の画面 */
    val editSongsTitle: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_songs_title)
    /** P名刺を編集 — P名刺の画面 */
    val editTitle: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_title)
    /** P名刺を作る — P名刺の画面 */
    val editTitleNew: DisplayText get() = DisplayText.Res(R.string.producer_card_edit_title_new)
    /** {year}年 — P名刺の画面 — 引数: year (string) */
    fun editYear(year: String): DisplayText = DisplayText.Res(R.string.producer_card_edit_year, listOf(year))
    /** カメラを許可する — カメラの許可を求めるボタン */
    val exchangeAllowCamera: DisplayText get() = DisplayText.Res(R.string.producer_card_exchange_allow_camera)
    /** 名刺の中身を組み立てられませんでした。 — P名刺の画面 */
    val exchangeBuildFailed: DisplayText get() = DisplayText.Res(R.string.producer_card_exchange_build_failed)
    /** 名刺ファイルを作れませんでした — P名刺の画面 */
    val exchangeFileFailed: DisplayText get() = DisplayText.Res(R.string.producer_card_exchange_file_failed)
    /** この端末ではカメラで読めません — P名刺の画面 */
    val exchangeNoCamera: DisplayText get() = DisplayText.Res(R.string.producer_card_exchange_no_camera)
    /** 相手に「名刺ファイルで送る」で送ってもらうか、カメラアプリで QR を読むと、受け取りの確認が開きます。 — P名刺の画面 */
    val exchangeNoCameraMessage: DisplayText get() = DisplayText.Res(R.string.producer_card_exchange_no_camera_message)
    /** プロデュースの「P名刺」から作ると、ここで QR を見せられます。 — P名刺の画面 */
    val exchangeNoCard: DisplayText get() = DisplayText.Res(R.string.producer_card_exchange_no_card)
    /** P名刺の QR ではありません。 — P名刺の画面 */
    val exchangeNotCard: DisplayText get() = DisplayText.Res(R.string.producer_card_exchange_not_card)
    /** P名刺の QR ではありません。紙の名刺に刷られた QR は、名刺入れの「紙の名刺を取り込む」から読めます。 — P名刺の画面 */
    val exchangeNotCardLink: DisplayText get() = DisplayText.Res(R.string.producer_card_exchange_not_card_link)
    /** 相手のアプリで読むと、近くの Android どうしなら担当の画像も元の画質のまま届き、相手の名刺も受け取れます。アプリが無い人がカメラで読むと、Web の名刺ページが開きます。 — 交換用の QR の下の説明 */
    val exchangeNoteAndroid: DisplayText get() = DisplayText.Res(R.string.producer_card_exchange_note_android)
    /** 担当 {count} — P名刺の画面 — 引数: count (int) */
    fun exchangeOshiCount(count: Int): DisplayText = DisplayText.Res(R.string.producer_card_exchange_oshi_count, listOf(count))
    /** 読む — 相手の QR を読むタブ */
    val exchangeRead: DisplayText get() = DisplayText.Res(R.string.producer_card_exchange_read)
    /** {name}さんの名刺を受け取りました — P名刺の画面 — 引数: name (string) */
    fun exchangeReceived(name: String): DisplayText = DisplayText.Res(R.string.producer_card_exchange_received, listOf(name))
    /** 名刺入れに入れました。 — P名刺の画面 */
    val exchangeReceivedMessage: DisplayText get() = DisplayText.Res(R.string.producer_card_exchange_received_message)
    /** {name}さんの名刺を名刺入れに入れました — P名刺の画面 — 引数: name (string) */
    fun exchangeSaved(name: String): DisplayText = DisplayText.Res(R.string.producer_card_exchange_saved, listOf(name))
    /** 相手の P名刺の QR を枠に入れてください。 — P名刺の画面 */
    val exchangeScanNote: DisplayText get() = DisplayText.Res(R.string.producer_card_exchange_scan_note)
    /** 名刺ファイルで送る — P名刺の画面 */
    val exchangeSendFile: DisplayText get() = DisplayText.Res(R.string.producer_card_exchange_send_file)
    /** AirDrop や Quick Share で写真と担当の画像ごと渡す — P名刺の画面 */
    val exchangeSendFileDetail: DisplayText get() = DisplayText.Res(R.string.producer_card_exchange_send_file_detail)
    /** 見せる — 自分の QR を見せるタブ */
    val exchangeShow: DisplayText get() = DisplayText.Res(R.string.producer_card_exchange_show)
    /** 名刺交換 — P名刺の画面 */
    val exchangeTitle: DisplayText get() = DisplayText.Res(R.string.producer_card_exchange_title)
    /** P名刺を作ると、名前・写真・好きな曲と参加の記録から画像ができます。 — P名刺の画面 */
    val imageEmptyMessage: DisplayText get() = DisplayText.Res(R.string.producer_card_image_empty_message)
    /** 画像を書き出す — P名刺の画面 */
    val imageExport: DisplayText get() = DisplayText.Res(R.string.producer_card_image_export)
    /** 画像を書き出せませんでした — P名刺の画面 */
    val imageExportFailed: DisplayText get() = DisplayText.Res(R.string.producer_card_image_export_failed)
    /** 記録の無いものは並びません。名前・P歴・写真・ひとこと・リンク・自分の QR は P名刺の編集で、担当ブランドは設定で直せます。 — P名刺の画面 */
    val imageFooter: DisplayText get() = DisplayText.Res(R.string.producer_card_image_footer)
    /** P名刺から — P名刺の画面 */
    val imageFromCard: DisplayText get() = DisplayText.Res(R.string.producer_card_image_from_card)
    /** 設定の担当ブランドから — P名刺の画面 */
    val imageFromSettings: DisplayText get() = DisplayText.Res(R.string.producer_card_image_from_settings)
    /** 載せる公演を選ぶ — P名刺の画面 */
    val imagePickShows: DisplayText get() = DisplayText.Res(R.string.producer_card_image_pick_shows)
    /** 載せるユニットを選ぶ ({max} つまで) — P名刺の画面 — 引数: max (int) */
    fun imagePickUnits(max: Int): DisplayText = DisplayText.Res(R.string.producer_card_image_pick_units, listOf(max))
    /** {title}の見本 — title は画像の様式の名前 — 引数: title (string) */
    fun imagePreviewA11y(title: String): DisplayText = DisplayText.Res(R.string.producer_card_image_preview_a11y, listOf(title))
    /** もう一度試すか、アプリを再起動してください。 — P名刺の画面 */
    val imageRetryHint: DisplayText get() = DisplayText.Res(R.string.producer_card_image_retry_hint)
    /** もう一度試してください。 — 保存に失敗したときの文 */
    val imageRetryShort: DisplayText get() = DisplayText.Res(R.string.producer_card_image_retry_short)
    /** 保存できませんでした — P名刺の画面 */
    val imageSaveFailed: DisplayText get() = DisplayText.Res(R.string.producer_card_image_save_failed)
    /** 保存に失敗しました — 保存できなかったときに下に出る一言 */
    val imageSaveFailedToast: DisplayText get() = DisplayText.Res(R.string.producer_card_image_save_failed_toast)
    /** 画像を保存しました — 保存した後に下に出る一言 */
    val imageSaved: DisplayText get() = DisplayText.Res(R.string.producer_card_image_saved)
    /** ピクチャに保存しました — 保存した後に下に出る一言。ピクチャは端末の画像フォルダ */
    val imageSavedPictures: DisplayText get() = DisplayText.Res(R.string.producer_card_image_saved_pictures)
    /** 大きさ — P名刺の画面 */
    val imageSize: DisplayText get() = DisplayText.Res(R.string.producer_card_image_size)
    /** SNS に貼る画像 — P名刺の画面 */
    val imageTitle: DisplayText get() = DisplayText.Res(R.string.producer_card_image_title)
    /** メモ — 名刺に残す自分用のメモ */
    val memo: DisplayText get() = DisplayText.Res(R.string.producer_card_memo)
    /** メモは端末の中だけに置きます。相手には見えません。 — P名刺の画面 */
    val memoPrivateNote: DisplayText get() = DisplayText.Res(R.string.producer_card_memo_private_note)
    /** 物販列で隣。蒼い鳥の話で盛り上がった — メモの入力例。蒼い鳥 は曲名なので訳さない */
    val memoPrompt: DisplayText get() = DisplayText.Res(R.string.producer_card_memo_prompt)
    /** メモを保存できませんでした — P名刺の画面 */
    val memoSaveFailed: DisplayText get() = DisplayText.Res(R.string.producer_card_memo_save_failed)
    /** 渡す・しまう — 見出し */
    val mineActions: DisplayText get() = DisplayText.Res(R.string.producer_card_mine_actions)
    /** 受け取った名刺を公演ごとに — P名刺の画面 */
    val mineCaseDetail: DisplayText get() = DisplayText.Res(R.string.producer_card_mine_case_detail)
    /** 名刺を作る — P名刺の画面 */
    val mineCreate: DisplayText get() = DisplayText.Res(R.string.producer_card_mine_create)
    /** 自作の画像は名刺ファイルと近くの Android で渡した相手に届きます。QR だけで受け取った人と Web では入場証で見えます。 — 自作の画像の名刺の下の説明 */
    val mineCustomNoteAndroid: DisplayText get() = DisplayText.Res(R.string.producer_card_mine_custom_note_android)
    /** QR に収めるため、古い参加公演 {count} 件を名刺から外しています。 — P名刺の画面 — 引数: count (count) */
    fun mineDroppedShows(count: Int): DisplayText = DisplayText.Plural(R.plurals.producer_card_mine_dropped_shows, count, listOf(count))
    /** 名刺を編集 — P名刺の画面 */
    val mineEdit: DisplayText get() = DisplayText.Res(R.string.producer_card_mine_edit)
    /** 名前とひとことを書くと、担当と参加の記録はアプリから自動で入ります。 — P名刺の画面 */
    val mineEmptyMessage: DisplayText get() = DisplayText.Res(R.string.producer_card_mine_empty_message)
    /** まだ P名刺がありません — P名刺の画面 */
    val mineEmptyTitle: DisplayText get() = DisplayText.Res(R.string.producer_card_mine_empty_title)
    /** 交換する — P名刺の画面 */
    val mineExchange: DisplayText get() = DisplayText.Res(R.string.producer_card_mine_exchange)
    /** QR を見せる・読む。名刺ファイルでも送れる — P名刺の画面 */
    val mineExchangeDetail: DisplayText get() = DisplayText.Res(R.string.producer_card_mine_exchange_detail)
    /** 履歴書の様式で、担当・好きな曲・記録を 1 枚に — P名刺の画面 */
    val mineImageDetail: DisplayText get() = DisplayText.Res(R.string.producer_card_mine_image_detail)
    /** 持っている名刺を取り込む — P名刺の画面 */
    val mineImport: DisplayText get() = DisplayText.Res(R.string.producer_card_mine_import)
    /** 作った名刺の画像や紙の名刺の写真を、そのまま自分の P名刺にします — P名刺の画面 */
    val mineImportDetail: DisplayText get() = DisplayText.Res(R.string.producer_card_mine_import_detail)
    /** 91×55mm の名刺の表と裏を画像で書き出す — P名刺の画面 */
    val minePrintDetail: DisplayText get() = DisplayText.Res(R.string.producer_card_mine_print_detail)
    /** 名前 — プロデューサー名。名前が空のときの見本にも出る */
    val name: DisplayText get() = DisplayText.Res(R.string.producer_card_name)
    /** {max}文字までです — P名刺の画面 — 引数: max (int) */
    fun nameTooLong(max: Int): DisplayText = DisplayText.Res(R.string.producer_card_name_too_long, listOf(max))
    /** 担当 — アイドルの担当。欄の見出し */
    val oshi: DisplayText get() = DisplayText.Res(R.string.producer_card_oshi)
    /** {name} ほか{others}人 — 担当が 2 人以上いる名刺の要約 — 引数: name (string), others (int) */
    fun oshiAndOthers(name: String, others: Int): DisplayText = DisplayText.Res(R.string.producer_card_oshi_and_others, listOf(name, others))
    /** {count}人 — アプリの担当の人数 — 引数: count (count) */
    fun oshiAppCount(count: Int): DisplayText = DisplayText.Plural(R.plurals.producer_card_oshi_app_count, count, listOf(count))
    /** アプリの担当 — アプリで担当にしているアイドル */
    val oshiAppOshi: DisplayText get() = DisplayText.Res(R.string.producer_card_oshi_app_oshi)
    /** アイドル詳細で「担当」を付けると、ここから名刺に載せる担当を選べます。 — P名刺の画面 */
    val oshiEmptyMessage: DisplayText get() = DisplayText.Res(R.string.producer_card_oshi_empty_message)
    /** 担当がいません — P名刺の画面 */
    val oshiEmptyTitle: DisplayText get() = DisplayText.Res(R.string.producer_card_oshi_empty_title)
    /** まだ選んでいないので、ブランドごとに 1 人ずつ載せています。選ぶとその人だけ・その順になります。 — P名刺の画面 */
    val oshiFooterAuto: DisplayText get() = DisplayText.Res(R.string.producer_card_oshi_footer_auto)
    /** 名刺に載せられるのは {max} 人までです。足すときは先にどれかを外してください。 — P名刺の画面 — 引数: max (int) */
    fun oshiFooterFull(max: Int): DisplayText = DisplayText.Res(R.string.producer_card_oshi_footer_full, listOf(max))
    /** 載せる順に並びます。矢印で並べ替え、左に引くと外します (1 人は残します)。 — 選んだ担当の下の説明 */
    val oshiFooterPickedAndroid: DisplayText get() = DisplayText.Res(R.string.producer_card_oshi_footer_picked_android)
    /** 名刺に載せる担当 — P名刺の画面 */
    val oshiPickerTitle: DisplayText get() = DisplayText.Res(R.string.producer_card_oshi_picker_title)
    /** おまかせに戻す — 選んだ担当をやめて、アプリに任せる */
    val oshiResetAuto: DisplayText get() = DisplayText.Res(R.string.producer_card_oshi_reset_auto)
    /** 紙の名刺 — アプリの P名刺ではない、紙でもらった名刺 */
    val paper: DisplayText get() = DisplayText.Res(R.string.producer_card_paper)
    /** 担当を付ける — P名刺の画面 */
    val paperAddOshi: DisplayText get() = DisplayText.Res(R.string.producer_card_paper_add_oshi)
    /** 裏の写真 — P名刺の画面 */
    val paperBackA11y: DisplayText get() = DisplayText.Res(R.string.producer_card_paper_back_a11y)
    /** 担当を選び直す — P名刺の画面 */
    val paperChangeOshi: DisplayText get() = DisplayText.Res(R.string.producer_card_paper_change_oshi)
    /** 読み取れたもの — P名刺の画面 */
    val paperFound: DisplayText get() = DisplayText.Res(R.string.producer_card_paper_found)
    /** P名刺の QR: {name} — P名刺の画面 — 引数: name (string) */
    fun paperFoundCard(name: String): DisplayText = DisplayText.Res(R.string.producer_card_paper_found_card, listOf(name))
    /** 表の写真 — P名刺の画面 */
    val paperFrontA11y: DisplayText get() = DisplayText.Res(R.string.producer_card_paper_front_a11y)
    /** どこで会ったか・何を話したか — P名刺の画面 */
    val paperMemoPrompt: DisplayText get() = DisplayText.Res(R.string.producer_card_paper_memo_prompt)
    /** かるたP — 名前の入力例 */
    val paperNamePrompt: DisplayText get() = DisplayText.Res(R.string.producer_card_paper_name_prompt)
    /** 名刺の四隅が見つからないので写真のままです — P名刺の画面 */
    val paperNoCorners: DisplayText get() = DisplayText.Res(R.string.producer_card_paper_no_corners)
    /** QR は見つかりませんでした — P名刺の画面 */
    val paperNoQr: DisplayText get() = DisplayText.Res(R.string.producer_card_paper_no_qr)
    /** 写真は端末の中だけに置きます。文字は読み取らないので、名前は入力してください。 — P名刺の画面 */
    val paperNote: DisplayText get() = DisplayText.Res(R.string.producer_card_paper_note)
    /** 写真から選ぶ — P名刺の画面 */
    val paperPickPhoto: DisplayText get() = DisplayText.Res(R.string.producer_card_paper_pick_photo)
    /** QR を探しています — P名刺の画面 */
    val paperReading: DisplayText get() = DisplayText.Res(R.string.producer_card_paper_reading)
    /** 撮り直す — P名刺の画面 */
    val paperReshoot: DisplayText get() = DisplayText.Res(R.string.producer_card_paper_reshoot)
    /** カメラで撮る — P名刺の画面 */
    val paperShoot: DisplayText get() = DisplayText.Res(R.string.producer_card_paper_shoot)
    /** 表と裏 — P名刺の画面 */
    val paperSides: DisplayText get() = DisplayText.Res(R.string.producer_card_paper_sides)
    /** 載せる順に並びます。矢印で並べ替え、左に引くと外します。 — 選んだ曲・公演の下の説明 */
    val pickerFooterOrderAndroid: DisplayText get() = DisplayText.Res(R.string.producer_card_picker_footer_order_android)
    /** {name}を下へ — 並べ替えの矢印の読み上げ。name はアイドル名・曲名・公演名 — 引数: name (string) */
    fun pickerMoveDownA11y(name: String): DisplayText = DisplayText.Res(R.string.producer_card_picker_move_down_a11y, listOf(name))
    /** {name}を上へ — 並べ替えの矢印の読み上げ。name はアイドル名・曲名・公演名 — 引数: name (string) */
    fun pickerMoveUpA11y(name: String): DisplayText = DisplayText.Res(R.string.producer_card_picker_move_up_a11y, listOf(name))
    /** 読み取るとアプリの名刺入れに入ります。アプリが無ければ Web で開きます。 — 紙の名刺の QR の下に刷る文 */
    val printExchangeNote: DisplayText get() = DisplayText.Res(R.string.producer_card_print_exchange_note)
    /** 自作の裏 — P名刺の画面 */
    val printFaceBack: DisplayText get() = DisplayText.Res(R.string.producer_card_print_face_back)
    /** 日付を刷るのは、記録の数がその時点のものだからです。書き出した画像はそのまま名刺の印刷に使えます (1638×990px)。 — P名刺の画面 */
    val printFooter: DisplayText get() = DisplayText.Res(R.string.producer_card_print_footer)
    /** 紙に刷る — P名刺の画面 */
    val printTitle: DisplayText get() = DisplayText.Res(R.string.producer_card_print_title)
    /** 交換用の QR — P名刺の画面 */
    val qrExchange: DisplayText get() = DisplayText.Res(R.string.producer_card_qr_exchange)
    /** アプリで読むと名刺入れに入ります — P名刺の画面 */
    val qrExchangeCaption: DisplayText get() = DisplayText.Res(R.string.producer_card_qr_exchange_caption)
    /** 読み取ると {url} が開きます。 — url は短くした URL — 引数: url (string) */
    fun qrOpens(url: String): DisplayText = DisplayText.Res(R.string.producer_card_qr_opens, listOf(url))
    /** 自分の QR — lit.link など自分で決めた URL の QR */
    val qrOwn: DisplayText get() = DisplayText.Res(R.string.producer_card_qr_own)
    /** 自分の QR コード — P名刺の画面 */
    val qrOwnCode: DisplayText get() = DisplayText.Res(R.string.producer_card_qr_own_code)
    /** 名刺を読めませんでした — P名刺の画面 */
    val receiveFailed: DisplayText get() = DisplayText.Res(R.string.producer_card_receive_failed)
    /** 新しい版のアプリで作られた名刺かもしれません。アプリを最新にしてからもう一度読んでください。 — P名刺の画面 */
    val receiveFailedMessage: DisplayText get() = DisplayText.Res(R.string.producer_card_receive_failed_message)
    /** 近くに相手の Android が見つかりませんでした。名刺は QR の中身だけで保存できます。写真と担当の画像は、相手に「名刺ファイルで送る」で送ってもらうと届きます。 — 近くの端末が見つからなかったときの説明 */
    val receiveNearbyNotFoundAndroid: DisplayText get() = DisplayText.Res(R.string.producer_card_receive_nearby_not_found_android)
    /** 写真と画像を受け取りました。 — P名刺の画面 */
    val receiveNearbyReceived: DisplayText get() = DisplayText.Res(R.string.producer_card_receive_nearby_received)
    /** 相手の名刺を受け取りました (写真・担当の画像は設定されていません)。 — P名刺の画面 */
    val receiveNearbyReceivedPlain: DisplayText get() = DisplayText.Res(R.string.producer_card_receive_nearby_received_plain)
    /** 近くの相手の Android から写真と担当の画像を受け取っています…。繋がると、あなたの名刺も相手の名刺入れに渡ります (× でやめると相手には渡りません)。 — 名刺を受け取っている間の説明 */
    val receiveNearbyReceivingAndroid: DisplayText get() = DisplayText.Res(R.string.producer_card_receive_nearby_receiving_android)
    /** 名刺を受け取る — P名刺の画面 */
    val receiveTitle: DisplayText get() = DisplayText.Res(R.string.producer_card_receive_title)
    /** 受け取った公演 — 名刺を受け取った公演 */
    val receivedShow: DisplayText get() = DisplayText.Res(R.string.producer_card_received_show)
    /** 公演に紐づけない — P名刺の画面 */
    val receivedShowNone: DisplayText get() = DisplayText.Res(R.string.producer_card_received_show_none)
    /** はじめて回収した曲 — P名刺の画面 */
    val reportCollectedTitle: DisplayText get() = DisplayText.Res(R.string.producer_card_report_collected_title)
    /** 公演・曲・アイドル・会場をすべて並べる — P名刺の画面 */
    val reportDetailSubtitle: DisplayText get() = DisplayText.Res(R.string.producer_card_report_detail_subtitle)
    /** 公演に参加の印を付けると、1 年の記録がここにまとまります。 — P名刺の画面 */
    val reportEmptyMessage: DisplayText get() = DisplayText.Res(R.string.producer_card_report_empty_message)
    /** {year} 年に参加した公演はまだありません — P名刺の画面 — 引数: year (string) */
    fun reportEmptyTitle(year: String): DisplayText = DisplayText.Res(R.string.producer_card_report_empty_title, listOf(year))
    /** {imprint} · 回収 — ページの上の小さな見出し — 引数: imprint (string) */
    fun reportImprintCollected(imprint: String): DisplayText = DisplayText.Res(R.string.producer_card_report_imprint_collected, listOf(imprint))
    /** {imprint} · 収支 — ページの上の小さな見出し — 引数: imprint (string) */
    fun reportImprintMoney(imprint: String): DisplayText = DisplayText.Res(R.string.producer_card_report_imprint_money, listOf(imprint))
    /** {year} · シェア — ページの上の小さな見出し — 引数: year (string) */
    fun reportImprintShare(year: String): DisplayText = DisplayText.Res(R.string.producer_card_report_imprint_share, listOf(year))
    /** {imprint} · 参加公演 — ページの上の小さな見出し。imprint は西暦 (2026) — 引数: imprint (string) */
    fun reportImprintShows(imprint: String): DisplayText = DisplayText.Res(R.string.producer_card_report_imprint_shows, listOf(imprint))
    /** {imprint} · いちばん聴いた曲 — ページの上の小さな見出し。ライブでいちばん聴いた曲 — 引数: imprint (string) */
    fun reportImprintSong(imprint: String): DisplayText = DisplayText.Res(R.string.producer_card_report_imprint_song, listOf(imprint))
    /** {imprint} · 遠征 — ページの上の小さな見出し。imprint は西暦 (2026) — 引数: imprint (string) */
    fun reportImprintTravel(imprint: String): DisplayText = DisplayText.Res(R.string.producer_card_report_imprint_travel, listOf(imprint))
    /** P 活動報告 — 年の振り返りを開く行 */
    val reportLink: DisplayText get() = DisplayText.Res(R.string.producer_card_report_link)
    /** 1 年の現場を、1 枚ずつめくって振り返る — P名刺の画面 */
    val reportLinkDetail: DisplayText get() = DisplayText.Res(R.string.producer_card_report_link_detail)
    /** 参加した年の現場を、1 枚ずつめくって振り返る — P名刺の画面 */
    val reportLinkDetailPast: DisplayText get() = DisplayText.Res(R.string.producer_card_report_link_detail_past)
    /** {year} 年の P 活動報告 — 年の振り返りを開く行 — 引数: year (string) */
    fun reportLinkYear(year: String): DisplayText = DisplayText.Res(R.string.producer_card_report_link_year, listOf(year))
    /** 使った金額 — P名刺の画面 */
    val reportMoneyTitle: DisplayText get() = DisplayText.Res(R.string.producer_card_report_money_title)
    /** 画像を選んでください — P名刺の画面 */
    val reportPickImage: DisplayText get() = DisplayText.Res(R.string.producer_card_report_pick_image)
    /** 画像を準備中… — P名刺の画面 */
    val reportPreparing: DisplayText get() = DisplayText.Res(R.string.producer_card_report_preparing)
    /** {count} 枚をシェア — P名刺の画面 — 引数: count (count) */
    fun reportShareCount(count: Int): DisplayText = DisplayText.Plural(R.plurals.producer_card_report_share_count, count, listOf(count))
    /** 画像を作れませんでした。もう一度試すか、アプリを再起動してください。 — 失敗したときに下に出る一言 */
    val reportShareFailedRetry: DisplayText get() = DisplayText.Res(R.string.producer_card_report_share_failed_retry)
    /** {count} 枚まで選んで、まとめて投稿できます。画像を押すと 1 枚ずつ保存できます。 — P名刺の画面 — 引数: count (count) */
    fun reportShareNote(count: Int): DisplayText = DisplayText.Plural(R.plurals.producer_card_report_share_note, count, listOf(count))
    /** シェアを開けませんでした — 失敗したときに下に出る一言 */
    val reportShareOpenFailed: DisplayText get() = DisplayText.Res(R.string.producer_card_report_share_open_failed)
    /** 投稿する画像を選ぶ — P名刺の画面 */
    val reportShareTitle: DisplayText get() = DisplayText.Res(R.string.producer_card_report_share_title)
    /** 「{title}」 {count} 回 — title は曲名 — 引数: title (string), count (count) */
    fun reportTopSong(title: String, count: Int): DisplayText = DisplayText.Plural(R.plurals.producer_card_report_top_song, count, listOf(title, count))
    /** {year} 年 — P名刺の画面 — 引数: year (string) */
    fun reportYear(year: String): DisplayText = DisplayText.Res(R.string.producer_card_report_year, listOf(year))
    /** {year} 年 ▾ — 年を選ぶメニューのボタン — 引数: year (string) */
    fun reportYearMenu(year: String): DisplayText = DisplayText.Res(R.string.producer_card_report_year_menu, listOf(year))
    /** ほかの年を開く — P名刺の画面 */
    val reportYearMenuA11y: DisplayText get() = DisplayText.Res(R.string.producer_card_report_year_menu_a11y)
    /** 円 — 金額の単位 */
    val reportYen: DisplayText get() = DisplayText.Res(R.string.producer_card_report_yen)
    /** 参加した公演 — P名刺の画面 */
    val showsAttended: DisplayText get() = DisplayText.Res(R.string.producer_card_shows_attended)
    /** {count}公演 — 参加した公演の数 — 引数: count (count) */
    fun showsAttendedCount(count: Int): DisplayText = DisplayText.Plural(R.plurals.producer_card_shows_attended_count, count, listOf(count))
    /** まだ選んでいないので、お気に入りに付けたライブの公演を新しい順に載せています。選び直すとその順になります。 — P名刺の画面 */
    val showsFooterAuto: DisplayText get() = DisplayText.Res(R.string.producer_card_shows_footer_auto)
    /** 載せられるのは {max} 公演までです。足すときは先にどれかを外してください。 — P名刺の画面 — 引数: max (int) */
    fun showsFooterFull(max: Int): DisplayText = DisplayText.Res(R.string.producer_card_shows_footer_full, listOf(max))
    /** 思い出の公演 — 画面の題 */
    val showsMemories: DisplayText get() = DisplayText.Res(R.string.producer_card_shows_memories)
    /** 下の参加した公演から選んでください。 — P名刺の画面 */
    val showsPickBelow: DisplayText get() = DisplayText.Res(R.string.producer_card_shows_pick_below)
    /** 載せる公演 — SNS に貼る画像に載せる公演 */
    val showsPickerTitle: DisplayText get() = DisplayText.Res(R.string.producer_card_shows_picker_title)
    /** 公演名・会場で検索 — P名刺の画面 */
    val showsSearch: DisplayText get() = DisplayText.Res(R.string.producer_card_shows_search)
    /** 裏 — 名刺の裏 */
    val sideBack: DisplayText get() = DisplayText.Res(R.string.producer_card_side_back)
    /** 表 — 名刺の表 */
    val sideFront: DisplayText get() = DisplayText.Res(R.string.producer_card_side_front)
    /** 曲の一覧や詳細でお気に入りに付けた曲から選べます。 — P名刺の画面 */
    val songsEmptyMessage: DisplayText get() = DisplayText.Res(R.string.producer_card_songs_empty_message)
    /** お気に入りの曲がありません — P名刺の画面 */
    val songsEmptyTitle: DisplayText get() = DisplayText.Res(R.string.producer_card_songs_empty_title)
    /** お気に入りの曲 — P名刺の画面 */
    val songsFavorites: DisplayText get() = DisplayText.Res(R.string.producer_card_songs_favorites)
    /** {count}曲 — お気に入りの曲の数 — 引数: count (count) */
    fun songsFavoritesCount(count: Int): DisplayText = DisplayText.Plural(R.plurals.producer_card_songs_favorites_count, count, listOf(count))
    /** まだ選んでいないので、お気に入りに付けた新しい順に載せています。選び直すとその順になります。 — P名刺の画面 */
    val songsFooterAuto: DisplayText get() = DisplayText.Res(R.string.producer_card_songs_footer_auto)
    /** 載せられるのは {max} 曲までです。足すときは先にどれかを外してください。 — P名刺の画面 — 引数: max (int) */
    fun songsFooterFull(max: Int): DisplayText = DisplayText.Res(R.string.producer_card_songs_footer_full, listOf(max))
    /** 載せる曲を選ぶ — P名刺の画面 */
    val songsPick: DisplayText get() = DisplayText.Res(R.string.producer_card_songs_pick)
    /** 下のお気に入りの曲から選んでください。 — P名刺の画面 */
    val songsPickBelow: DisplayText get() = DisplayText.Res(R.string.producer_card_songs_pick_below)
    /** 載せる曲 — SNS に貼る画像に載せる曲 */
    val songsPickerTitle: DisplayText get() = DisplayText.Res(R.string.producer_card_songs_picker_title)
    /** 曲名で検索 — P名刺の画面 */
    val songsSearch: DisplayText get() = DisplayText.Res(R.string.producer_card_songs_search)
    /** 次の現場 — 次に参加する公演 */
    val statNextShow: DisplayText get() = DisplayText.Res(R.string.producer_card_stat_next_show)
    /** 参加公演 — 数のラベル */
    val statShows: DisplayText get() = DisplayText.Res(R.string.producer_card_stat_shows)
    /** 公演 — 参加した公演の数の単位 */
    val statShowsUnit: DisplayText get() = DisplayText.Res(R.string.producer_card_stat_shows_unit)
    /** {shows} 公演 — shows は桁区切り済みの公演の数 — 引数: shows (string) */
    fun statShowsValue(shows: String): DisplayText = DisplayText.Res(R.string.producer_card_stat_shows_value, listOf(shows))
    /** 回収曲 — ライブで生で聴いた曲の数のラベル */
    val statSongs: DisplayText get() = DisplayText.Res(R.string.producer_card_stat_songs)
    /** 曲 — 曲の数の単位 */
    val statSongsUnit: DisplayText get() = DisplayText.Res(R.string.producer_card_stat_songs_unit)
    /** {songs} 曲 — songs は桁区切り済みの曲の数 — 引数: songs (string) */
    fun statSongsValue(songs: String): DisplayText = DisplayText.Res(R.string.producer_card_stat_songs_value, listOf(songs))
    /** 素材 — 名刺の上に置く小さな画像 */
    val sticker: DisplayText get() = DisplayText.Res(R.string.producer_card_sticker)
    /** 素材を足す — P名刺の画面 */
    val stickerAdd: DisplayText get() = DisplayText.Res(R.string.producer_card_sticker_add)
    /** 写真から選んで、背景を切り抜くこともできます — P名刺の画面 */
    val stickerAddDetail: DisplayText get() = DisplayText.Res(R.string.producer_card_sticker_add_detail)
    /** 背景を切り抜く — 写っている人や物だけを残す切り替え */
    val stickerCutout: DisplayText get() = DisplayText.Res(R.string.producer_card_sticker_cutout)
    /** 背景を切り抜いた素材 — 背景を切り抜いた画像の読み上げ */
    val stickerCutoutA11y: DisplayText get() = DisplayText.Res(R.string.producer_card_sticker_cutout_a11y)
    /** 写っている人や物だけを残して、まわりを透明にします — P名刺の画面 */
    val stickerCutoutDetail: DisplayText get() = DisplayText.Res(R.string.producer_card_sticker_cutout_detail)
    /** 切り抜いています — P名刺の画面 */
    val stickerCutting: DisplayText get() = DisplayText.Res(R.string.producer_card_sticker_cutting)
    /** 素材は名刺ファイルと近くの端末で渡した相手に届きます。QR だけで受け取った人と Web では出ません。 — P名刺の画面 */
    val stickerDeliveryNote: DisplayText get() = DisplayText.Res(R.string.producer_card_sticker_delivery_note)
    /** 素材を押して選び、引いて動かします。2 本指でつまむと大きさ、ひねると傾きが変わります。 — P名刺の画面 */
    val stickerHintSelect: DisplayText get() = DisplayText.Res(R.string.producer_card_sticker_hint_select)
    /** 2 本指でつまむと大きさ、ひねると傾きが変わります。何も無いところを押すと選び終わります。 — P名刺の画面 */
    val stickerHintSelected: DisplayText get() = DisplayText.Res(R.string.producer_card_sticker_hint_selected)
    /** 素材は {max} 枚までです。 — P名刺の画面 — 引数: max (int) */
    fun stickerMax(max: Int): DisplayText = DisplayText.Res(R.string.producer_card_sticker_max, listOf(max))
    /** 切り抜ける人や物が見つかりませんでした。写っているものがはっきりした画像で試してください。 — P名刺の画面 */
    val stickerNoSubject: DisplayText get() = DisplayText.Res(R.string.producer_card_sticker_no_subject)
    /** 素材を置く — P名刺の画面 */
    val stickerPlace: DisplayText get() = DisplayText.Res(R.string.producer_card_sticker_place)
    /** 名刺の上で動かす・大きさ・傾き・重なり — P名刺の画面 */
    val stickerPlaceDetail: DisplayText get() = DisplayText.Res(R.string.producer_card_sticker_place_detail)
    /** 置き終える — P名刺の画面 */
    val stickerPlaceDoneA11y: DisplayText get() = DisplayText.Res(R.string.producer_card_sticker_place_done_a11y)
    /** 画像を用意できませんでした。 — P名刺の画面 */
    val stickerPrepareFailed: DisplayText get() = DisplayText.Res(R.string.producer_card_sticker_prepare_failed)
    /** 透明な部分のある画像 (PNG) はそのまま使えます。切り抜きは端末の中だけで行い、画像をどこにも送りません。 — P名刺の画面 */
    val stickerPrivacy: DisplayText get() = DisplayText.Res(R.string.producer_card_sticker_privacy)
    /** いちばん上に — 重なりのいちばん上に出す */
    val stickerToFront: DisplayText get() = DisplayText.Res(R.string.producer_card_sticker_to_front)
    /** この端末では切り抜けませんでした。 — P名刺の画面 */
    val stickerUnsupported: DisplayText get() = DisplayText.Res(R.string.producer_card_sticker_unsupported)
    /** すれちがい — 通知チャンネルの名前 (端末の設定に出る) */
    val streetpassChannel: DisplayText get() = DisplayText.Res(R.string.producer_card_streetpass_channel)
    /** P名刺 — プロデューサーの名刺の機能の名前 */
    val title: DisplayText get() = DisplayText.Res(R.string.producer_card_title)
}
