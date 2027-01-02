// 生成物: i18n/catalog/design.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/design.json の文言 (表 Design)
    enum Design {
        /// {name} 欠席 — その公演に出ていない人 — 引数: name (string)
        static func absentA11y(name: String) -> LocalizedStringResource {
            LocalizedStringResource("design.absent.a11y", defaultValue: "\(name) 欠席", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// すべて — 絞り込みなし
        static var all: LocalizedStringResource {
            LocalizedStringResource("design.all", defaultValue: "すべて", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// すべてのブランド — ブランドの絞り込みの行
        static var allBrands: LocalizedStringResource {
            LocalizedStringResource("design.all_brands", defaultValue: "すべてのブランド", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count} 件 — ボタンの右上の札の数の読み上げ — 引数: count (count)
        static func badgeCountA11y(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("design.badge_count.a11y", defaultValue: "\(count) 件", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// このブランドのアイドルを見る — 共通の部品
        static var brandOpenIdolsA11y: LocalizedStringResource {
            LocalizedStringResource("design.brand.open_idols.a11y", defaultValue: "このブランドのアイドルを見る", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 上の階層 — パンくずの読み上げ
        static var breadcrumbA11y: LocalizedStringResource {
            LocalizedStringResource("design.breadcrumb.a11y", defaultValue: "上の階層", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 処理中 — ボタンの処理が終わるのを待つ間の読み上げ
        static var buttonLoadingA11y: LocalizedStringResource {
            LocalizedStringResource("design.button.loading.a11y", defaultValue: "処理中", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コール {text} — 歌詞のコールの読み上げ — 引数: text (string)
        static func callA11y(text: String) -> LocalizedStringResource {
            LocalizedStringResource("design.call.a11y", defaultValue: "コール \(text)", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 被せ {text} — 共通の部品 — 引数: text (string)
        static func callOverA11y(text: String) -> LocalizedStringResource {
            LocalizedStringResource("design.call.over.a11y", defaultValue: "被せ \(text)", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {from}から{to}へは「{value}」 — 2 人の呼び方 — 引数: from (string), to (string), value (string)
        static func callNameToA11y(from: String, to: String, value: String) -> LocalizedStringResource {
            LocalizedStringResource("design.call_name.to.a11y", defaultValue: "\(from)から\(to)へは「\(value)」", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {from}から{to}への呼び方は未登録 — 2 人の呼び方 — 引数: from (string), to (string)
        static func callNameUnregisteredA11y(from: String, to: String) -> LocalizedStringResource {
            LocalizedStringResource("design.call_name.unregistered.a11y", defaultValue: "\(from)から\(to)への呼び方は未登録", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// カメラ — 共通の部品
        static var cameraA11y: LocalizedStringResource {
            LocalizedStringResource("design.camera.a11y", defaultValue: "カメラ", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 裏 — 名刺の裏
        static var cardBack: LocalizedStringResource {
            LocalizedStringResource("design.card.back", defaultValue: "裏", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name}の名刺の裏 — 共通の部品 — 引数: name (string)
        static func cardBackOfA11y(name: String) -> LocalizedStringResource {
            LocalizedStringResource("design.card.back_of.a11y", defaultValue: "\(name)の名刺の裏", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺のデザイン — 共通の部品
        static var cardDesignA11y: LocalizedStringResource {
            LocalizedStringResource("design.card.design.a11y", defaultValue: "名刺のデザイン", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name}の名刺の画像 — 共通の部品 — 引数: name (string)
        static func cardFaceA11y(name: String) -> LocalizedStringResource {
            LocalizedStringResource("design.card.face.a11y", defaultValue: "\(name)の名刺の画像", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name}の名刺の画像の裏 — 共通の部品 — 引数: name (string)
        static func cardFaceBackA11y(name: String) -> LocalizedStringResource {
            LocalizedStringResource("design.card.face_back.a11y", defaultValue: "\(name)の名刺の画像の裏", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 押すと裏を見せます — 共通の部品
        static var cardFlipBackA11y: LocalizedStringResource {
            LocalizedStringResource("design.card.flip_back.a11y", defaultValue: "押すと裏を見せます", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 押すと表を見せます — 共通の部品
        static var cardFlipFrontA11y: LocalizedStringResource {
            LocalizedStringResource("design.card.flip_front.a11y", defaultValue: "押すと表を見せます", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 表 — 名刺の表
        static var cardFront: LocalizedStringResource {
            LocalizedStringResource("design.card.front", defaultValue: "表", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 写真あり — 共通の部品
        static var cardHasPhotoA11y: LocalizedStringResource {
            LocalizedStringResource("design.card.has_photo.a11y", defaultValue: "写真あり", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺の画像 — 共通の部品
        static var cardImageA11y: LocalizedStringResource {
            LocalizedStringResource("design.card.image.a11y", defaultValue: "名刺の画像", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// リンク — 名刺の SNS などのリンクの見出し
        static var cardLinks: LocalizedStringResource {
            LocalizedStringResource("design.card.links", defaultValue: "リンク", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ひとこと — 名刺の自己紹介の見出し
        static var cardMessage: LocalizedStringResource {
            LocalizedStringResource("design.card.message", defaultValue: "ひとこと", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当の写真 — 共通の部品
        static var cardMyPickPhotoA11y: LocalizedStringResource {
            LocalizedStringResource("design.card.my_pick_photo.a11y", defaultValue: "担当の写真", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name}の名刺 — 共通の部品 — 引数: name (string)
        static func cardOfA11y(name: String) -> LocalizedStringResource {
            LocalizedStringResource("design.card.of.a11y", defaultValue: "\(name)の名刺", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当 {names} — 共通の部品 — 引数: names (string)
        static func cardOshiNamesA11y(names: String) -> LocalizedStringResource {
            LocalizedStringResource("design.card.oshi_names.a11y", defaultValue: "担当 \(names)", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺の QR コード — 共通の部品
        static var cardOwnQrA11y: LocalizedStringResource {
            LocalizedStringResource("design.card.own_qr.a11y", defaultValue: "名刺の QR コード", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺の写真 — 共通の部品
        static var cardPhotoA11y: LocalizedStringResource {
            LocalizedStringResource("design.card.photo.a11y", defaultValue: "名刺の写真", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name}の写真 — 共通の部品 — 引数: name (string)
        static func cardPhotoOfA11y(name: String) -> LocalizedStringResource {
            LocalizedStringResource("design.card.photo_of.a11y", defaultValue: "\(name)の写真", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺の写真の位置 — 共通の部品
        static var cardPhotoPositionA11y: LocalizedStringResource {
            LocalizedStringResource("design.card.photo_position.a11y", defaultValue: "名刺の写真の位置", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 引いて動かし、2 本の指で広げます — 共通の部品
        static var cardPhotoPositionHintA11y: LocalizedStringResource {
            LocalizedStringResource("design.card.photo_position_hint.a11y", defaultValue: "引いて動かし、2 本の指で広げます", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 画像を選ぶ — 共通の部品
        static var cardPickImage: LocalizedStringResource {
            LocalizedStringResource("design.card.pick_image", defaultValue: "画像を選ぶ", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 交換用の QR コード — 共通の部品
        static var cardQrA11y: LocalizedStringResource {
            LocalizedStringResource("design.card.qr.a11y", defaultValue: "交換用の QR コード", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 読み取るとアプリの名刺入れに入ります。アプリが無ければ Web で開きます。 — P名刺の裏の QR の説明
        static var cardQrNote: LocalizedStringResource {
            LocalizedStringResource("design.card.qr_note", defaultValue: "読み取るとアプリの名刺入れに入ります。アプリが無ければ Web で開きます。", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当被り — 名刺の相手と担当アイドルが同じ
        static var cardSharedPick: LocalizedStringResource {
            LocalizedStringResource("design.card.shared_pick", defaultValue: "担当被り", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 参加公演 — P名刺の裏の数字の見出し
        static var cardShows: LocalizedStringResource {
            LocalizedStringResource("design.card.shows", defaultValue: "参加公演", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 参加公演 {number} — 共通の部品 — 引数: number (int)
        static func cardShowsA11y(number: Int) -> LocalizedStringResource {
            LocalizedStringResource("design.card.shows.a11y", defaultValue: "参加公演 \(String(number))", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {year}年就任 — P名刺の縦書きのデザインに刷る、プロデューサーになった年。ja は漢数字、ほかの言語は算用数字 — 引数: year (string)
        static func cardSinceVertical(year: String) -> LocalizedStringResource {
            LocalizedStringResource("design.card.since_vertical", defaultValue: "\(year)年就任", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 回収曲 — P名刺の裏の数字の見出し
        static var cardSongs: LocalizedStringResource {
            LocalizedStringResource("design.card.songs", defaultValue: "回収曲", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 回収曲 {number} — 共通の部品 — 引数: number (int)
        static func cardSongsA11y(number: Int) -> LocalizedStringResource {
            LocalizedStringResource("design.card.songs.a11y", defaultValue: "回収曲 \(String(number))", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 称号 {title} {rarity} — P名刺に付けた称号。rarity は SR など — 引数: title (string), rarity (string)
        static func cardTitleA11y(title: String, rarity: String) -> LocalizedStringResource {
            LocalizedStringResource("design.card.title.a11y", defaultValue: "称号 \(title) \(rarity)", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 字数 {counter} — counter は「12/200」 — 引数: counter (string)
        static func charCountA11y(counter: String) -> LocalizedStringResource {
            LocalizedStringResource("design.char_count.a11y", defaultValue: "字数 \(counter)", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 添えた画像 — 共通の部品
        static var chatAttachedImageA11y: LocalizedStringResource {
            LocalizedStringResource("design.chat.attached_image.a11y", defaultValue: "添えた画像", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 描いてもらった画像 — チャットで描いてもらった画像の読み上げ
        static var chatGeneratedImageA11y: LocalizedStringResource {
            LocalizedStringResource("design.chat.generated_image.a11y", defaultValue: "描いてもらった画像", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// チャットの画像 — 共有シートに出る画像の名前
        static var chatImageShareTitle: LocalizedStringResource {
            LocalizedStringResource("design.chat.image_share_title", defaultValue: "チャットの画像", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 画像を外す — 送る前に添えた画像を外す
        static var chatRemoveImageA11y: LocalizedStringResource {
            LocalizedStringResource("design.chat.remove_image.a11y", defaultValue: "画像を外す", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 保存・共有 — 画像の下のボタン
        static var chatSaveShare: LocalizedStringResource {
            LocalizedStringResource("design.chat.save_share", defaultValue: "保存・共有", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 送る — チャットを送るボタンの読み上げ
        static var chatSendA11y: LocalizedStringResource {
            LocalizedStringResource("design.chat.send.a11y", defaultValue: "送る", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 止める — 返事を作るのを止めるボタンの読み上げ
        static var chatStopA11y: LocalizedStringResource {
            LocalizedStringResource("design.chat.stop.a11y", defaultValue: "止める", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {name} を外す — 選んだ条件の札を外す — 引数: name (string)
        static func chipRemoveA11y(name: String) -> LocalizedStringResource {
            LocalizedStringResource("design.chip.remove.a11y", defaultValue: "\(name) を外す", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 入力を消す — 共通の部品
        static var clearInputA11y: LocalizedStringResource {
            LocalizedStringResource("design.clear_input.a11y", defaultValue: "入力を消す", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 畳む — 共通の部品
        static var collapseA11y: LocalizedStringResource {
            LocalizedStringResource("design.collapse.a11y", defaultValue: "畳む", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// カラー: {name} — 色の見本の読み上げ — 引数: name (string)
        static func colorA11y(name: String) -> LocalizedStringResource {
            LocalizedStringResource("design.color.a11y", defaultValue: "カラー: \(name)", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// カスタム色を選ぶ — 共通の部品
        static var colorCustom: LocalizedStringResource {
            LocalizedStringResource("design.color.custom", defaultValue: "カスタム色を選ぶ", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 色なし — 共通の部品
        static var colorNoneA11y: LocalizedStringResource {
            LocalizedStringResource("design.color.none.a11y", defaultValue: "色なし", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コメント — 共通の部品
        static var commentA11y: LocalizedStringResource {
            LocalizedStringResource("design.comment.a11y", defaultValue: "コメント", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {kind} {name}を外す — 検索の条件の札を外す — 引数: kind (string), name (string)
        static func conditionRemoveA11y(kind: String, name: String) -> LocalizedStringResource {
            LocalizedStringResource("design.condition.remove.a11y", defaultValue: "\(kind) \(name)を外す", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コピー済み — 共通の部品
        static var copied: LocalizedStringResource {
            LocalizedStringResource("design.copied", defaultValue: "コピー済み", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コピー — 共通の部品
        static var copy: LocalizedStringResource {
            LocalizedStringResource("design.copy", defaultValue: "コピー", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {item}をコピー — item は行の見出し (作詞 など) — 引数: item (string)
        static func copyItem(item: String) -> LocalizedStringResource {
            LocalizedStringResource("design.copy_item", defaultValue: "\(item)をコピー", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {corner}の角 — corner は「左上」など — 引数: corner (string)
        static func cornerA11y(corner: String) -> LocalizedStringResource {
            LocalizedStringResource("design.corner.a11y", defaultValue: "\(corner)の角", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 左下 — 紙の名刺の写真の角
        static var cornerBottomLeft: LocalizedStringResource {
            LocalizedStringResource("design.corner.bottom_left", defaultValue: "左下", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 右下 — 紙の名刺の写真の角
        static var cornerBottomRight: LocalizedStringResource {
            LocalizedStringResource("design.corner.bottom_right", defaultValue: "右下", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 左上 — 紙の名刺の写真の角
        static var cornerTopLeft: LocalizedStringResource {
            LocalizedStringResource("design.corner.top_left", defaultValue: "左上", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 右上 — 紙の名刺の写真の角
        static var cornerTopRight: LocalizedStringResource {
            LocalizedStringResource("design.corner.top_right", defaultValue: "右上", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// あと — チケットの半券。下に日数と「DAYS」が付く
        static var countdownPrefix: LocalizedStringResource {
            LocalizedStringResource("design.countdown.prefix", defaultValue: "あと", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 削除 — 消す確認のボタン
        static var delete: LocalizedStringResource {
            LocalizedStringResource("design.delete", defaultValue: "削除", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 変更を破棄 — 共通の部品
        static var discardConfirm: LocalizedStringResource {
            LocalizedStringResource("design.discard.confirm", defaultValue: "変更を破棄", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 編集を続ける — 共通の部品
        static var discardKeep: LocalizedStringResource {
            LocalizedStringResource("design.discard.keep", defaultValue: "編集を続ける", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 変更を破棄しますか？ — 共通の部品
        static var discardTitle: LocalizedStringResource {
            LocalizedStringResource("design.discard.title", defaultValue: "変更を破棄しますか？", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブのバナー — 共通の部品
        static var eventBannerA11y: LocalizedStringResource {
            LocalizedStringResource("design.event_banner.a11y", defaultValue: "ライブのバナー", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// お気に入りを外す — 共通の部品
        static var favoriteOffA11y: LocalizedStringResource {
            LocalizedStringResource("design.favorite.off.a11y", defaultValue: "お気に入りを外す", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// お気に入りに入れる — 共通の部品
        static var favoriteOnA11y: LocalizedStringResource {
            LocalizedStringResource("design.favorite.on.a11y", defaultValue: "お気に入りに入れる", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 絞り込みを解除 — 絞り込みの欄の × の読み上げ
        static var filterClearA11y: LocalizedStringResource {
            LocalizedStringResource("design.filter.clear.a11y", defaultValue: "絞り込みを解除", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// すべて解除 — 効いている条件を全部外す
        static var filterClearAll: LocalizedStringResource {
            LocalizedStringResource("design.filter.clear_all", defaultValue: "すべて解除", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// リセット — 絞り込みの条件を全部外すボタン
        static var filterReset: LocalizedStringResource {
            LocalizedStringResource("design.filter.reset", defaultValue: "リセット", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// フィルタ — 絞り込みシートの題
        static var filterTitle: LocalizedStringResource {
            LocalizedStringResource("design.filter.title", defaultValue: "フィルタ", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 予想する — この曲をセトリの予想に入れるボタン
        static var forecastVote: LocalizedStringResource {
            LocalizedStringResource("design.forecast.vote", defaultValue: "予想する", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 予想した — 自分が予想に入れた曲
        static var forecastVoted: LocalizedStringResource {
            LocalizedStringResource("design.forecast.voted", defaultValue: "予想した", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// もう1回 — ガチャをもう 1 回引くボタン
        static var gachaAgain: LocalizedStringResource {
            LocalizedStringResource("design.gacha.again", defaultValue: "もう1回", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// もう{count}連 — ガチャをもう 10 連引くボタン — 引数: count (count)
        static func gachaAgainCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("design.gacha.again_count", defaultValue: "もう\(count)連", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺に付ける — 称号を名刺に付けるボタン
        static var gachaWear: LocalizedStringResource {
            LocalizedStringResource("design.gacha.wear", defaultValue: "名刺に付ける", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 名刺 — 名刺に付けている称号の札
        static var gachaWorn: LocalizedStringResource {
            LocalizedStringResource("design.gacha.worn", defaultValue: "名刺", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Good を取り消す — 公演の曲に付けた Good
        static var goodOffA11y: LocalizedStringResource {
            LocalizedStringResource("design.good.off.a11y", defaultValue: "Good を取り消す", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この曲が良かった — 公演の曲に Good を付ける
        static var goodOnA11y: LocalizedStringResource {
            LocalizedStringResource("design.good.on.a11y", defaultValue: "この曲が良かった", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 答えの曲は… — 共通の部品
        static var guessAnswerIs: LocalizedStringResource {
            LocalizedStringResource("design.guess.answer_is", defaultValue: "答えの曲は…", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count} 曲答えました — 共通の部品 — 引数: count (count)
        static func guessAnswered(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("design.guess.answered", defaultValue: "\(count) 曲答えました", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ブランド — 曲当ての手がかり
        static var guessBrand: LocalizedStringResource {
            LocalizedStringResource("design.guess.brand", defaultValue: "ブランド", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 内訳を閉じる — 共通の部品
        static var guessCloseCluesA11y: LocalizedStringResource {
            LocalizedStringResource("design.guess.close_clues.a11y", defaultValue: "内訳を閉じる", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 作曲 — 曲当ての手がかり
        static var guessComposer: LocalizedStringResource {
            LocalizedStringResource("design.guess.composer", defaultValue: "作曲", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 正解 — 共通の部品
        static var guessCorrect: LocalizedStringResource {
            LocalizedStringResource("design.guess.correct", defaultValue: "正解", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {title} 正解 — 曲当ての回答の行の読み上げ。title は答えた曲 — 引数: title (string)
        static func guessCorrectTitleA11y(title: String) -> LocalizedStringResource {
            LocalizedStringResource("design.guess.correct_title.a11y", defaultValue: "\(title) 正解", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 候補を数えています — 共通の部品
        static var guessCountingA11y: LocalizedStringResource {
            LocalizedStringResource("design.guess.counting.a11y", defaultValue: "候補を数えています", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 正解はもっと前 — 正解の曲の初出年は、答えた曲より前
        static var guessEarlier: LocalizedStringResource {
            LocalizedStringResource("design.guess.earlier", defaultValue: "正解はもっと前", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 正解はもっと後 — 正解の曲の初出年は、答えた曲より後
        static var guessLater: LocalizedStringResource {
            LocalizedStringResource("design.guess.later", defaultValue: "正解はもっと後", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 作詞 — 曲当ての手がかり
        static var guessLyricist: LocalizedStringResource {
            LocalizedStringResource("design.guess.lyricist", defaultValue: "作詞", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 一致 — 共通の部品
        static var guessMatchA11y: LocalizedStringResource {
            LocalizedStringResource("design.guess.match.a11y", defaultValue: "一致", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 不一致 — 共通の部品
        static var guessMissA11y: LocalizedStringResource {
            LocalizedStringResource("design.guess.miss.a11y", defaultValue: "不一致", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 回数の上限はありません — 共通の部品
        static var guessNoLimit: LocalizedStringResource {
            LocalizedStringResource("design.guess.no_limit", defaultValue: "回数の上限はありません", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 内訳を開く — 共通の部品
        static var guessOpenCluesA11y: LocalizedStringResource {
            LocalizedStringResource("design.guess.open_clues.a11y", defaultValue: "内訳を開く", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 一部一致 — 共通の部品
        static var guessPartialA11y: LocalizedStringResource {
            LocalizedStringResource("design.guess.partial.a11y", defaultValue: "一部一致", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 残り — 条件に合う曲の残り。下に「123 曲」
        static var guessRemaining: LocalizedStringResource {
            LocalizedStringResource("design.guess.remaining", defaultValue: "残り", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 候補は残り{number}曲 — 共通の部品 — 引数: number (int)
        static func guessRemainingA11y(number: Int) -> LocalizedStringResource {
            LocalizedStringResource("design.guess.remaining.a11y", defaultValue: "候補は残り\(String(number))曲", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 結果をシェア — 共通の部品
        static var guessShareA11y: LocalizedStringResource {
            LocalizedStringResource("design.guess.share.a11y", defaultValue: "結果をシェア", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌唱 — 曲当ての手がかり
        static var guessSingers: LocalizedStringResource {
            LocalizedStringResource("design.guess.singers", defaultValue: "歌唱", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// あと {count} 回 — 答えられる残りの回数 — 引数: count (count)
        static func guessTurnsLeft(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("design.guess.turns_left", defaultValue: "あと \(count) 回", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 情報なし — 共通の部品
        static var guessUnknownA11y: LocalizedStringResource {
            LocalizedStringResource("design.guess.unknown.a11y", defaultValue: "情報なし", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 初出年 — 曲当ての手がかり (その曲が最初に出た年)
        static var guessYear: LocalizedStringResource {
            LocalizedStringResource("design.guess.year", defaultValue: "初出年", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ここ — 使い方の図で、押す所や入れる所に付ける札
        static var howToHere: LocalizedStringResource {
            LocalizedStringResource("design.how_to.here", defaultValue: "ここ", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 使わない — 使い方の図で、使わない欄に付ける札
        static var howToUnused: LocalizedStringResource {
            LocalizedStringResource("design.how_to.unused", defaultValue: "使わない", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// +{seconds}秒 — この先に歌う人の帯の目盛り — 引数: seconds (int)
        static func karaokeAfter(seconds: Int) -> LocalizedStringResource {
            LocalizedStringResource("design.karaoke.after", defaultValue: "+\(String(seconds))秒", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// あと{seconds}秒であなたのパート — 共通の部品 — 引数: seconds (int)
        static func karaokeCountdownA11y(seconds: Int) -> LocalizedStringResource {
            LocalizedStringResource("design.karaoke.countdown.a11y", defaultValue: "あと\(String(seconds))秒であなたのパート", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この先{seconds}秒に歌う人の帯 — 共通の部品 — 引数: seconds (int)
        static func karaokeLaneA11y(seconds: Int) -> LocalizedStringResource {
            LocalizedStringResource("design.karaoke.lane.a11y", defaultValue: "この先\(String(seconds))秒に歌う人の帯", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 今 — この先に歌う人の帯の左端
        static var karaokeNow: LocalizedStringResource {
            LocalizedStringResource("design.karaoke.now", defaultValue: "今", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {sign}{seconds}秒 — 歌詞の時刻を手でずらした量 (+0.3秒) — 引数: sign (string), seconds (string)
        static func karaokeOffset(sign: String, seconds: String) -> LocalizedStringResource {
            LocalizedStringResource("design.karaoke.offset", defaultValue: "\(sign)\(seconds)秒", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ずらし {offset} — offset は「+0.3秒」 — 引数: offset (string)
        static func karaokeOffsetA11y(offset: String) -> LocalizedStringResource {
            LocalizedStringResource("design.karaoke.offset.a11y", defaultValue: "ずらし \(offset)", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 秒であなた — 前に大きな数字 (3.2) が付く
        static var karaokeSecondsToYou: LocalizedStringResource {
            LocalizedStringResource("design.karaoke.seconds_to_you", defaultValue: "秒であなた", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// あなた — 自分が歌うパートの印
        static var karaokeYou: LocalizedStringResource {
            LocalizedStringResource("design.karaoke.you", defaultValue: "あなた", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ♥ を付ける — 共通の部品
        static var likeAddA11y: LocalizedStringResource {
            LocalizedStringResource("design.like.add.a11y", defaultValue: "♥ を付ける", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ♥ を外す — 共通の部品
        static var likeRemoveA11y: LocalizedStringResource {
            LocalizedStringResource("design.like.remove.a11y", defaultValue: "♥ を外す", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ♥ を外す {number} — number は ♥ の数 — 引数: number (int)
        static func likeRemoveCountA11y(number: Int) -> LocalizedStringResource {
            LocalizedStringResource("design.like.remove_count.a11y", defaultValue: "♥ を外す \(String(number))", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// もう一度 — 読み込みをやり直すボタン
        static var loadFailedAction: LocalizedStringResource {
            LocalizedStringResource("design.load_failed.action", defaultValue: "もう一度", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 通信状況を確かめて、もう一度試してください。 — 共通の部品
        static var loadFailedMessage: LocalizedStringResource {
            LocalizedStringResource("design.load_failed.message", defaultValue: "通信状況を確かめて、もう一度試してください。", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 読み込めませんでした — 共通の部品
        static var loadFailedTitle: LocalizedStringResource {
            LocalizedStringResource("design.load_failed.title", defaultValue: "読み込めませんでした", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {value}のアイドル — value は髪型など見た目の特徴 — 引数: value (string)
        static func lookIdolsA11y(value: String) -> LocalizedStringResource {
            LocalizedStringResource("design.look.idols.a11y", defaultValue: "\(value)のアイドル", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {time} から — 歌詞の行の歌い出しの時刻 — 引数: time (string)
        static func lyricFromA11y(time: String) -> LocalizedStringResource {
            LocalizedStringResource("design.lyric.from.a11y", defaultValue: "\(time) から", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 時刻なし — 共通の部品
        static var lyricNoTimeA11y: LocalizedStringResource {
            LocalizedStringResource("design.lyric.no_time.a11y", defaultValue: "時刻なし", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 選んだ歌詞の共有 — 共通の部品
        static var lyricShareA11y: LocalizedStringResource {
            LocalizedStringResource("design.lyric_share.a11y", defaultValue: "選んだ歌詞の共有", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 選択を解除 — 共通の部品
        static var lyricShareClearA11y: LocalizedStringResource {
            LocalizedStringResource("design.lyric_share.clear.a11y", defaultValue: "選択を解除", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// リンクをコピーしました — 共通の部品
        static var lyricShareCopied: LocalizedStringResource {
            LocalizedStringResource("design.lyric_share.copied", defaultValue: "リンクをコピーしました", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この部分へのリンクをコピー — 共通の部品
        static var lyricShareCopyA11y: LocalizedStringResource {
            LocalizedStringResource("design.lyric_share.copy.a11y", defaultValue: "この部分へのリンクをコピー", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この部分へのリンク — 共通の部品
        static var lyricShareNote: LocalizedStringResource {
            LocalizedStringResource("design.lyric_share.note", defaultValue: "この部分へのリンク", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この部分へのリンクを共有 — 共通の部品
        static var lyricShareShareA11y: LocalizedStringResource {
            LocalizedStringResource("design.lyric_share.share.a11y", defaultValue: "この部分へのリンクを共有", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// お気に入りから外す — 共通の部品
        static var markFavoriteOffA11y: LocalizedStringResource {
            LocalizedStringResource("design.mark.favorite_off.a11y", defaultValue: "お気に入りから外す", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// お気に入りにする — 共通の部品
        static var markFavoriteOnA11y: LocalizedStringResource {
            LocalizedStringResource("design.mark.favorite_on.a11y", defaultValue: "お気に入りにする", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 所有から外す — 共通の部品
        static var markOwnedOffA11y: LocalizedStringResource {
            LocalizedStringResource("design.mark.owned_off.a11y", defaultValue: "所有から外す", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 所有を記録 — 共通の部品
        static var markOwnedOnA11y: LocalizedStringResource {
            LocalizedStringResource("design.mark.owned_on.a11y", defaultValue: "所有を記録", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当から外す — 共通の部品
        static var markPickOffA11y: LocalizedStringResource {
            LocalizedStringResource("design.mark.pick_off.a11y", defaultValue: "担当から外す", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 担当にする — 共通の部品
        static var markPickOnA11y: LocalizedStringResource {
            LocalizedStringResource("design.mark.pick_on.a11y", defaultValue: "担当にする", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// メニューを閉じる — 共通の部品
        static var meCloseMenuA11y: LocalizedStringResource {
            LocalizedStringResource("design.me.close_menu.a11y", defaultValue: "メニューを閉じる", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 切り抜く範囲 — 共通の部品
        static var meCropA11y: LocalizedStringResource {
            LocalizedStringResource("design.me.crop.a11y", defaultValue: "切り抜く範囲", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 自分の画面を開く — 共通の部品
        static var meOpenA11y: LocalizedStringResource {
            LocalizedStringResource("design.me.open.a11y", defaultValue: "自分の画面を開く", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// サインインしていません — 共通の部品
        static var meSignedOutA11y: LocalizedStringResource {
            LocalizedStringResource("design.me.signed_out.a11y", defaultValue: "サインインしていません", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {title}を試聴 — 共通の部品 — 引数: title (string)
        static func mediaPreviewA11y(title: String) -> LocalizedStringResource {
            LocalizedStringResource("design.media.preview.a11y", defaultValue: "\(title)を試聴", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {title} を足す — 共通の部品 — 引数: title (string)
        static func memoAddA11y(title: String) -> LocalizedStringResource {
            LocalizedStringResource("design.memo.add.a11y", defaultValue: "\(title) を足す", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 消す — 入力した文字を消す
        static var memoClearA11y: LocalizedStringResource {
            LocalizedStringResource("design.memo.clear.a11y", defaultValue: "消す", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 区切り {label} — セトリのメモの区切り (MC など) — 引数: label (string)
        static func memoSectionA11y(label: String) -> LocalizedStringResource {
            LocalizedStringResource("design.memo.section.a11y", defaultValue: "区切り \(label)", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// （見つからない曲） — 共通の部品
        static var memoUnknownSong: LocalizedStringResource {
            LocalizedStringResource("design.memo.unknown_song", defaultValue: "（見つからない曲）", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 中央寄せ — 共通の部品
        static var noteAlignCenter: LocalizedStringResource {
            LocalizedStringResource("design.note.align_center", defaultValue: "中央寄せ", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 左寄せ — 共通の部品
        static var noteAlignLeft: LocalizedStringResource {
            LocalizedStringResource("design.note.align_left", defaultValue: "左寄せ", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 右寄せ — 共通の部品
        static var noteAlignRight: LocalizedStringResource {
            LocalizedStringResource("design.note.align_right", defaultValue: "右寄せ", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 本文 — 共通の部品
        static var noteBody: LocalizedStringResource {
            LocalizedStringResource("design.note.body", defaultValue: "本文", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 太字 — 共通の部品
        static var noteBold: LocalizedStringResource {
            LocalizedStringResource("design.note.bold", defaultValue: "太字", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 下へ — 共通の部品
        static var noteDown: LocalizedStringResource {
            LocalizedStringResource("design.note.down", defaultValue: "下へ", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 書式 — 共通の部品
        static var noteFormatA11y: LocalizedStringResource {
            LocalizedStringResource("design.note.format.a11y", defaultValue: "書式", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// キーボードに戻ります — 共通の部品
        static var noteFormatCloseA11y: LocalizedStringResource {
            LocalizedStringResource("design.note.format_close.a11y", defaultValue: "キーボードに戻ります", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// キーボードの代わりに書式のパネルを出します — 共通の部品
        static var noteFormatOpenA11y: LocalizedStringResource {
            LocalizedStringResource("design.note.format_open.a11y", defaultValue: "キーボードの代わりに書式のパネルを出します", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ここから — 記事に載せるセトリの範囲の始まり
        static var noteFrom: LocalizedStringResource {
            LocalizedStringResource("design.note.from", defaultValue: "ここから", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ここから {number} 曲目 — 共通の部品 — 引数: number (int)
        static func noteFromSongA11y(number: Int) -> LocalizedStringResource {
            LocalizedStringResource("design.note.from_song.a11y", defaultValue: "ここから \(String(number)) 曲目", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 大見出し — 共通の部品
        static var noteH1: LocalizedStringResource {
            LocalizedStringResource("design.note.h1", defaultValue: "大見出し", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 小見出し — 共通の部品
        static var noteH2: LocalizedStringResource {
            LocalizedStringResource("design.note.h2", defaultValue: "小見出し", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 箇条書き — 共通の部品
        static var noteList: LocalizedStringResource {
            LocalizedStringResource("design.note.list", defaultValue: "箇条書き", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 引用 — 共通の部品
        static var noteQuote: LocalizedStringResource {
            LocalizedStringResource("design.note.quote", defaultValue: "引用", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 区切り線 — 共通の部品
        static var noteRule: LocalizedStringResource {
            LocalizedStringResource("design.note.rule", defaultValue: "区切り線", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ここまで — 記事に載せるセトリの範囲の終わり
        static var noteTo: LocalizedStringResource {
            LocalizedStringResource("design.note.to", defaultValue: "ここまで", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ここまで {number} 曲目 — 共通の部品 — 引数: number (int)
        static func noteToSongA11y(number: Int) -> LocalizedStringResource {
            LocalizedStringResource("design.note.to_song.a11y", defaultValue: "ここまで \(String(number)) 曲目", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 上へ — 共通の部品
        static var noteUp: LocalizedStringResource {
            LocalizedStringResource("design.note.up", defaultValue: "上へ", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 開く — 行や節を開く
        static var `open`: LocalizedStringResource {
            LocalizedStringResource("design.open", defaultValue: "開く", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ブラウザで開きます — 共通の部品
        static var openBrowserA11y: LocalizedStringResource {
            LocalizedStringResource("design.open_browser.a11y", defaultValue: "ブラウザで開きます", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {title} の画像を開く — 共通の部品 — 引数: title (string)
        static func openImageA11y(title: String) -> LocalizedStringResource {
            LocalizedStringResource("design.open_image.a11y", defaultValue: "\(title) の画像を開く", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {total} ページ中 {page} ページ目 — 共通の部品 — 引数: total (int), page (int)
        static func pageA11y(total: Int, page: Int) -> LocalizedStringResource {
            LocalizedStringResource("design.page.a11y", defaultValue: "\(String(total)) ページ中 \(String(page)) ページ目", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {first}と{second} — 2 人組の顔 — 引数: first (string), second (string)
        static func pairA11y(first: String, second: String) -> LocalizedStringResource {
            LocalizedStringResource("design.pair.a11y", defaultValue: "\(first)と\(second)", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ここから歌う人が変わる — 共通の部品
        static var partBreakA11y: LocalizedStringResource {
            LocalizedStringResource("design.part.break.a11y", defaultValue: "ここから歌う人が変わる", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌唱 {names} — 行を歌う人の読み上げ — 引数: names (string)
        static func partNamesA11y(names: String) -> LocalizedStringResource {
            LocalizedStringResource("design.part.names.a11y", defaultValue: "歌唱 \(names)", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 、つづいて  — 行の途中で歌う人が変わるとき、名前と名前の間に入る
        static var partThenA11y: LocalizedStringResource {
            LocalizedStringResource("design.part.then.a11y", defaultValue: "、つづいて ", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {color}を 1 本足す — ペンライトの本数を足すボタン — 引数: color (string)
        static func penlightAddA11y(color: String) -> LocalizedStringResource {
            LocalizedStringResource("design.penlight.add.a11y", defaultValue: "\(color)を 1 本足す", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 押すと 1 本足します — 共通の部品
        static var penlightAddHintA11y: LocalizedStringResource {
            LocalizedStringResource("design.penlight.add_hint.a11y", defaultValue: "押すと 1 本足します", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count} 本 — ペンライトの本数 — 引数: count (count)
        static func penlightCountA11y(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("design.penlight.count.a11y", defaultValue: "\(count) 本", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 色ごとに直す — ペンライトの色ごとの本数を直す
        static var penlightEditA11y: LocalizedStringResource {
            LocalizedStringResource("design.penlight.edit.a11y", defaultValue: "色ごとに直す", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {title} を 1 本減らす — 共通の部品 — 引数: title (string)
        static func penlightMinusA11y(title: String) -> LocalizedStringResource {
            LocalizedStringResource("design.penlight.minus.a11y", defaultValue: "\(title) を 1 本減らす", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {title} を 1 本足す — 共通の部品 — 引数: title (string)
        static func penlightPlusA11y(title: String) -> LocalizedStringResource {
            LocalizedStringResource("design.penlight.plus.a11y", defaultValue: "\(title) を 1 本足す", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count} 人 — 共通の部品 — 引数: count (int)
        static func peopleA11y(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("design.people.a11y", defaultValue: "\(String(count)) 人", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {label} {count}名 — 並んだ顔の人数の読み上げ — 引数: label (string), count (count)
        static func peopleCountA11y(label: String, count: Int) -> LocalizedStringResource {
            LocalizedStringResource("design.people_count.a11y", defaultValue: "\(label) \(count)名", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {percent}パーセント — 進み具合の読み上げ — 引数: percent (int)
        static func percentA11y(percent: Int) -> LocalizedStringResource {
            LocalizedStringResource("design.percent.a11y", defaultValue: "\(String(percent))パーセント", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count} 人 — 歌った人数 — 引数: count (count)
        static func performersCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("design.performers_count", defaultValue: "\(count) 人", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 選ぶ — 選ぶ行にまだ何も入っていないとき
        static var pick: LocalizedStringResource {
            LocalizedStringResource("design.pick", defaultValue: "選ぶ", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 再生中 — 共通の部品
        static var playing: LocalizedStringResource {
            LocalizedStringResource("design.playing", defaultValue: "再生中", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {rank}位 {title} — 共通の部品 — 引数: rank (int), title (string)
        static func podiumA11y(rank: Int, title: String) -> LocalizedStringResource {
            LocalizedStringResource("design.podium.a11y", defaultValue: "\(String(rank))位 \(title)", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 候補を足す — お題に候補を足すボタン
        static var pollAddCandidate: LocalizedStringResource {
            LocalizedStringResource("design.poll.add_candidate", defaultValue: "候補を足す", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 主役の詳細を開きます — 共通の部品
        static var pollOpenSubjectA11y: LocalizedStringResource {
            LocalizedStringResource("design.poll.open_subject.a11y", defaultValue: "主役の詳細を開きます", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {title} で{rank} — title はお題、rank は「優勝」か「第N位」 — 引数: title (string), rank (string)
        static func pollRankA11y(title: String, rank: String) -> LocalizedStringResource {
            LocalizedStringResource("design.poll_rank.a11y", defaultValue: "\(title) で\(rank)", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 第{rank}位 — お題での順位 — 引数: rank (int)
        static func pollRankPlace(rank: Int) -> LocalizedStringResource {
            LocalizedStringResource("design.poll_rank.place", defaultValue: "第\(String(rank))位", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 優勝 — お題で 1 位だったとき
        static var pollRankWinner: LocalizedStringResource {
            LocalizedStringResource("design.poll_rank.winner", defaultValue: "優勝", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 行った都道府県の地図 {number} 都道府県 — 共通の部品 — 引数: number (int)
        static func prefectureMapA11y(number: Int) -> LocalizedStringResource {
            LocalizedStringResource("design.prefecture_map.a11y", defaultValue: "行った都道府県の地図 \(String(number)) 都道府県", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 試聴 — 共通の部品
        static var previewLabel: LocalizedStringResource {
            LocalizedStringResource("design.preview.label", defaultValue: "試聴", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 原寸の見本を開きます — 共通の部品
        static var previewOpenA11y: LocalizedStringResource {
            LocalizedStringResource("design.preview.open.a11y", defaultValue: "原寸の見本を開きます", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 試聴する — 共通の部品
        static var previewPlayA11y: LocalizedStringResource {
            LocalizedStringResource("design.preview.play.a11y", defaultValue: "試聴する", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 試聴を止める — 共通の部品
        static var previewStopA11y: LocalizedStringResource {
            LocalizedStringResource("design.preview.stop.a11y", defaultValue: "試聴を止める", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {title}を止める — title は「試聴」など — 引数: title (string)
        static func previewStopTitleA11y(title: String) -> LocalizedStringResource {
            LocalizedStringResource("design.preview.stop_title.a11y", defaultValue: "\(title)を止める", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 見本 — できあがりの見え方
        static var previewTitle: LocalizedStringResource {
            LocalizedStringResource("design.preview.title", defaultValue: "見本", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ここ好きの多い場所 — 「ここ好き」が集まった所の山のグラフ
        static var previewPeakA11y: LocalizedStringResource {
            LocalizedStringResource("design.preview_peak.a11y", defaultValue: "ここ好きの多い場所", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// おすすめ地点から再生 — 共通の部品
        static var previewPeakPlayA11y: LocalizedStringResource {
            LocalizedStringResource("design.preview_peak.play.a11y", defaultValue: "おすすめ地点から再生", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// おすすめは {percent}% の位置 — 共通の部品 — 引数: percent (int)
        static func previewPeakValueA11y(percent: Int) -> LocalizedStringResource {
            LocalizedStringResource("design.preview_peak.value.a11y", defaultValue: "おすすめは \(String(percent))% の位置", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 並びから外す — 再生画面の「次の曲」の行の、外すボタン
        static var queueRemoveA11y: LocalizedStringResource {
            LocalizedStringResource("design.queue_remove.a11y", defaultValue: "並びから外す", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 出題できる候補 — クイズの設定で、条件に合う曲の数の見出し
        static var quizSetupCandidates: LocalizedStringResource {
            LocalizedStringResource("design.quiz_setup.candidates", defaultValue: "出題できる候補", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {rank}位 — 共通の部品 — 引数: rank (int)
        static func rankA11y(rank: Int) -> LocalizedStringResource {
            LocalizedStringResource("design.rank.a11y", defaultValue: "\(String(rank))位", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ここから既読 — 未読と既読の境の線の読み上げ
        static var readDividerA11y: LocalizedStringResource {
            LocalizedStringResource("design.read_divider.a11y", defaultValue: "ここから既読", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 保存できませんでした — エラーの見出し
        static var saveFailed: LocalizedStringResource {
            LocalizedStringResource("design.save_failed", defaultValue: "保存できませんでした", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// すべて見る — 見出しの右のリンク
        static var seeAll: LocalizedStringResource {
            LocalizedStringResource("design.see_all", defaultValue: "すべて見る", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 見た公演 {shows} — 会場の履歴の行の読み上げ — 引数: shows (core)
        static func seenShowsA11y(shows: String) -> LocalizedStringResource {
            LocalizedStringResource("design.seen_shows.a11y", defaultValue: "見た公演 \(shows)", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 選択中 — 共通の部品
        static var selectedA11y: LocalizedStringResource {
            LocalizedStringResource("design.selected.a11y", defaultValue: "選択中", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 選んだもの {number} — 共通の部品 — 引数: number (int)
        static func selectedCount(number: Int) -> LocalizedStringResource {
            LocalizedStringResource("design.selected_count", defaultValue: "選んだもの \(String(number))", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 詳しく — 歌唱者の一覧を開くリンク
        static var setlistDetails: LocalizedStringResource {
            LocalizedStringResource("design.setlist.details", defaultValue: "詳しく", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌唱者の一覧を開く — 共通の部品
        static var setlistOpenSingersA11y: LocalizedStringResource {
            LocalizedStringResource("design.setlist.open_singers.a11y", defaultValue: "歌唱者の一覧を開く", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 決める — 共通の部品
        static var sheetDecide: LocalizedStringResource {
            LocalizedStringResource("design.sheet.decide", defaultValue: "決める", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 完了 — 共通の部品
        static var sheetDone: LocalizedStringResource {
            LocalizedStringResource("design.sheet.done", defaultValue: "完了", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// あとで — 共通の部品
        static var sheetLater: LocalizedStringResource {
            LocalizedStringResource("design.sheet.later", defaultValue: "あとで", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プレビュー — 投稿の見え方を確かめる
        static var sheetPreview: LocalizedStringResource {
            LocalizedStringResource("design.sheet.preview", defaultValue: "プレビュー", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 公開する — 共通の部品
        static var sheetPublish: LocalizedStringResource {
            LocalizedStringResource("design.sheet.publish", defaultValue: "公開する", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 記録する — 共通の部品
        static var sheetRecord: LocalizedStringResource {
            LocalizedStringResource("design.sheet.record", defaultValue: "記録する", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 書き直す — 確認の画面から入力に戻る
        static var sheetRewrite: LocalizedStringResource {
            LocalizedStringResource("design.sheet.rewrite", defaultValue: "書き直す", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 保存 — 共通の部品
        static var sheetSave: LocalizedStringResource {
            LocalizedStringResource("design.sheet.save", defaultValue: "保存", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 送信 — 共通の部品
        static var sheetSend: LocalizedStringResource {
            LocalizedStringResource("design.sheet.send", defaultValue: "送信", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count} 曲 — 共通の部品 — 引数: count (count)
        static func songsCountA11y(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("design.songs_count.a11y", defaultValue: "\(count) 曲", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 並び替え: {order} — order は並びの名前 — 引数: order (string)
        static func sortA11y(order: String) -> LocalizedStringResource {
            LocalizedStringResource("design.sort.a11y", defaultValue: "並び替え: \(order)", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {base}、{direction} — base は「並び替え: 〇〇順」、direction は「昇順」「降順」 — 引数: base (string), direction (string)
        static func sortA11yDirection(base: String, direction: String) -> LocalizedStringResource {
            LocalizedStringResource("design.sort.a11y_direction", defaultValue: "\(base)、\(direction)", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 昇順 — 共通の部品
        static var sortAscending: LocalizedStringResource {
            LocalizedStringResource("design.sort.ascending", defaultValue: "昇順", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 降順 — 共通の部品
        static var sortDescending: LocalizedStringResource {
            LocalizedStringResource("design.sort.descending", defaultValue: "降順", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 方向 — 共通の部品
        static var sortDirection: LocalizedStringResource {
            LocalizedStringResource("design.sort.direction", defaultValue: "方向", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 並び順 — 共通の部品
        static var sortOrder: LocalizedStringResource {
            LocalizedStringResource("design.sort.order", defaultValue: "並び順", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 色 — 色当ての色の見本。後ろに記号と色番号が付く
        static var stageColorA11y: LocalizedStringResource {
            LocalizedStringResource("design.stage.color.a11y", defaultValue: "色", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 長押しでもう少し — 共通の部品
        static var stageHoldMore: LocalizedStringResource {
            LocalizedStringResource("design.stage.hold_more", defaultValue: "長押しでもう少し", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タップで続きを流す。長押しの間は流し続けます — 共通の部品
        static var stagePlayHintA11y: LocalizedStringResource {
            LocalizedStringResource("design.stage.play_hint.a11y", defaultValue: "タップで続きを流す。長押しの間は流し続けます", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 続きから — イントロ当てで、続きを流すボタン
        static var stageResume: LocalizedStringResource {
            LocalizedStringResource("design.stage.resume", defaultValue: "続きから", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {title}の担当 — 共通の部品 — 引数: title (string)
        static func stepPickA11y(title: String) -> LocalizedStringResource {
            LocalizedStringResource("design.step_pick.a11y", defaultValue: "\(title)の担当", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {total} 段中 {value} 段 — 共通の部品 — 引数: total (int), value (int)
        static func stepsA11y(total: Int, value: Int) -> LocalizedStringResource {
            LocalizedStringResource("design.steps.a11y", defaultValue: "\(String(total)) 段中 \(String(value)) 段", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 素材 — 名刺に貼った画像
        static var stickerA11y: LocalizedStringResource {
            LocalizedStringResource("design.sticker.a11y", defaultValue: "素材", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 停止中 — 共通の部品
        static var stoppedA11y: LocalizedStringResource {
            LocalizedStringResource("design.stopped.a11y", defaultValue: "停止中", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 提案を閉じる — 共通の部品
        static var suggestionDismissA11y: LocalizedStringResource {
            LocalizedStringResource("design.suggestion.dismiss.a11y", defaultValue: "提案を閉じる", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// カテゴリ: {name} — 共通の部品 — 引数: name (string)
        static func tagCategoryA11y(name: String) -> LocalizedStringResource {
            LocalizedStringResource("design.tag.category.a11y", defaultValue: "カテゴリ: \(name)", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タグカラー: {name} — 共通の部品 — 引数: name (string)
        static func tagColorA11y(name: String) -> LocalizedStringResource {
            LocalizedStringResource("design.tag.color.a11y", defaultValue: "タグカラー: \(name)", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 説明なし — 共通の部品
        static var tagNoDescription: LocalizedStringResource {
            LocalizedStringResource("design.tag.no_description", defaultValue: "説明なし", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 次のチケット — 共通の部品
        static var ticketNextA11y: LocalizedStringResource {
            LocalizedStringResource("design.ticket.next.a11y", defaultValue: "次のチケット", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// やめる — ティア表で、選んだものを移すのをやめる
        static var tierCancel: LocalizedStringResource {
            LocalizedStringResource("design.tier.cancel", defaultValue: "やめる", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 選んだものをここへ移す — 共通の部品
        static var tierMoveHereA11y: LocalizedStringResource {
            LocalizedStringResource("design.tier.move_here.a11y", defaultValue: "選んだものをここへ移す", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 未分類へ — ティア表の段から外す
        static var tierToUnsortedA11y: LocalizedStringResource {
            LocalizedStringResource("design.tier.to_unsorted.a11y", defaultValue: "未分類へ", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タイミングのタイムライン — 共通の部品
        static var timelineA11y: LocalizedStringResource {
            LocalizedStringResource("design.timeline.a11y", defaultValue: "タイミングのタイムライン", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌い出しのつまみ — 共通の部品
        static var timelineHandleA11y: LocalizedStringResource {
            LocalizedStringResource("design.timeline.handle.a11y", defaultValue: "歌い出しのつまみ", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 元に戻す — 直前の操作を取り消すボタン
        static var undo: LocalizedStringResource {
            LocalizedStringResource("design.undo", defaultValue: "元に戻す", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 件 — 一覧の件数の単位。前に数が付く
        static var unitItems: LocalizedStringResource {
            LocalizedStringResource("design.unit.items", defaultValue: "件", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 秒 — 前に残り秒数が付く
        static var unitSeconds: LocalizedStringResource {
            LocalizedStringResource("design.unit.seconds", defaultValue: "秒", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲 — 前に曲数が付く
        static var unitSongs: LocalizedStringResource {
            LocalizedStringResource("design.unit.songs", defaultValue: "曲", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 回 — 順位の行の数の単位
        static var unitTimes: LocalizedStringResource {
            LocalizedStringResource("design.unit.times", defaultValue: "回", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 票 — 前に票数が付く
        static var unitVotes: LocalizedStringResource {
            LocalizedStringResource("design.unit.votes", defaultValue: "票", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 未読 — お知らせの行の状態の読み上げ
        static var unreadA11y: LocalizedStringResource {
            LocalizedStringResource("design.unread.a11y", defaultValue: "未読", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 未選択 — 共通の部品
        static var unselectedA11y: LocalizedStringResource {
            LocalizedStringResource("design.unselected.a11y", defaultValue: "未選択", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// YouTube で開く — 共通の部品
        static var videoOpenYoutube: LocalizedStringResource {
            LocalizedStringResource("design.video.open_youtube", defaultValue: "YouTube で開く", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 動画プレーヤー — 共通の部品
        static var videoPlayerA11y: LocalizedStringResource {
            LocalizedStringResource("design.video.player.a11y", defaultValue: "動画プレーヤー", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この動画はアプリ内で再生できません — 共通の部品
        static var videoUnavailable: LocalizedStringResource {
            LocalizedStringResource("design.video.unavailable", defaultValue: "この動画はアプリ内で再生できません", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この動画はアプリ内で再生できません。YouTube で開く — 共通の部品
        static var videoUnavailableA11y: LocalizedStringResource {
            LocalizedStringResource("design.video.unavailable.a11y", defaultValue: "この動画はアプリ内で再生できません。YouTube で開く", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 年へ移動 — ライブ一覧の右の年の帯の読み上げ
        static var yearStripA11y: LocalizedStringResource {
            LocalizedStringResource("design.year_strip.a11y", defaultValue: "年へ移動", table: "Design", locale: L10n.locale, bundle: L10n.bundle)
        }
    }
}
