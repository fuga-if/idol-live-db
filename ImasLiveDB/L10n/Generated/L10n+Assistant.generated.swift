// 生成物: i18n/catalog/assistant.json → python3 tools/i18n/i18n.py generate。手で直さない。
import Foundation

extension L10n {
    /// i18n/catalog/assistant.json の文言 (表 Assistant)
    enum Assistant {
        /// 済み — 操作の状態
        static var actionsDone: LocalizedStringResource {
            LocalizedStringResource("assistant.actions.done", defaultValue: "済み", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Web や X を読んだ番の操作は、初めは 1 つも選んでいません。頼んだものだけ選んでください。 — ChatGPT とつなぐ機能の画面
        static var actionsExternalNote: LocalizedStringResource {
            LocalizedStringResource("assistant.actions.external_note", defaultValue: "Web や X を読んだ番の操作は、初めは 1 つも選んでいません。頼んだものだけ選んでください。", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 失敗 — 操作の状態
        static var actionsFailed: LocalizedStringResource {
            LocalizedStringResource("assistant.actions.failed", defaultValue: "失敗", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 未実行 — 操作の状態
        static var actionsNotRun: LocalizedStringResource {
            LocalizedStringResource("assistant.actions.not_run", defaultValue: "未実行", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 頼んだこと — 履歴から開いた会話の操作の見出し
        static var actionsPast: LocalizedStringResource {
            LocalizedStringResource("assistant.actions.past", defaultValue: "頼んだこと", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 読み直した会話の操作は、ここからは実行できません。やるなら、もう一度頼んでください。 — ChatGPT とつなぐ機能の画面
        static var actionsPastNote: LocalizedStringResource {
            LocalizedStringResource("assistant.actions.past_note", defaultValue: "読み直した会話の操作は、ここからは実行できません。やるなら、もう一度頼んでください。", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 端末 — 操作がどこに効くか (この端末の中だけ)
        static var actionsReachDevice: LocalizedStringResource {
            LocalizedStringResource("assistant.actions.reach.device", defaultValue: "端末", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 表示 — 操作がどこに効くか (画面を開くだけ)
        static var actionsReachScreen: LocalizedStringResource {
            LocalizedStringResource("assistant.actions.reach.screen", defaultValue: "表示", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// サーバ — 操作がどこに効くか (サーバに送る)
        static var actionsReachServer: LocalizedStringResource {
            LocalizedStringResource("assistant.actions.reach.server", defaultValue: "サーバ", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count} 件の操作は、データベースで確かめられなかったので外しました。 — ChatGPT とつなぐ機能の画面 — 引数: count (count)
        static func actionsRejected(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("assistant.actions.rejected", defaultValue: "\(count) 件の操作は、データベースで確かめられなかったので外しました。", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 選んだ {count} 件を実行する — ボタン — 引数: count (count)
        static func actionsRun(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("assistant.actions.run", defaultValue: "選んだ \(count) 件を実行する", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「サーバ」と付いたものは送信され、数が他の人にも見えます。やるものだけ選んでください。 — 「サーバ」は assistant.actions.reach.server
        static var actionsServerNote: LocalizedStringResource {
            LocalizedStringResource("assistant.actions.server_note", defaultValue: "「サーバ」と付いたものは送信され、数が他の人にも見えます。やるものだけ選んでください。", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// これからやること — ChatGPT に頼んだ操作の一覧の見出し
        static var actionsTitle: LocalizedStringResource {
            LocalizedStringResource("assistant.actions.title", defaultValue: "これからやること", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 外す・消す・置き換える・もう入っていそうな操作は、初めは選ばれていません。 — ChatGPT とつなぐ機能の画面
        static var actionsUnselectedNote: LocalizedStringResource {
            LocalizedStringResource("assistant.actions.unselected_note", defaultValue: "外す・消す・置き換える・もう入っていそうな操作は、初めは選ばれていません。", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 画像を添える — 読み上げ
        static var attachA11y: LocalizedStringResource {
            LocalizedStringResource("assistant.attach.a11y", defaultValue: "画像を添える", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 貼り付ける — メニュー
        static var attachPaste: LocalizedStringResource {
            LocalizedStringResource("assistant.attach.paste", defaultValue: "貼り付ける", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 写真を選ぶ — メニュー
        static var attachPhoto: LocalizedStringResource {
            LocalizedStringResource("assistant.attach.photo", defaultValue: "写真を選ぶ", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コールは、歌詞が公開されたあと「コールを付ける」から入れられます (アプリを閉じるまで覚えています)。 — ChatGPT とつなぐ機能の画面
        static var callSheetCallsLater: LocalizedStringResource {
            LocalizedStringResource("assistant.call_sheet.calls_later", defaultValue: "コールは、歌詞が公開されたあと「コールを付ける」から入れられます (アプリを閉じるまで覚えています)。", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 選んだ画像は、あなたの ChatGPT のアカウントに送られます。 — ChatGPT とつなぐ機能の画面
        static var callSheetCautionAccount: LocalizedStringResource {
            LocalizedStringResource("assistant.call_sheet.caution_account", defaultValue: "選んだ画像は、あなたの ChatGPT のアカウントに送られます。", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞は、歌詞カードと見比べて直してから投稿してください (投稿ガイドラインは変わりません)。 — ChatGPT とつなぐ機能の画面
        static var callSheetCautionLyrics: LocalizedStringResource {
            LocalizedStringResource("assistant.call_sheet.caution_lyrics", defaultValue: "歌詞は、歌詞カードと見比べて直してから投稿してください (投稿ガイドラインは変わりません)。", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 自分で作ったコール表か、作った人が使ってよいと言っているものだけを選んでください。 — ChatGPT とつなぐ機能の画面
        static var callSheetCautionRights: LocalizedStringResource {
            LocalizedStringResource("assistant.call_sheet.caution_rights", defaultValue: "自分で作ったコール表か、作った人が使ってよいと言っているものだけを選んでください。", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 読んだ中身 — 見出し
        static var callSheetContents: LocalizedStringResource {
            LocalizedStringResource("assistant.call_sheet.contents", defaultValue: "読んだ中身", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 確かめられなかった行 — 読み上げ
        static var callSheetDoubtfulA11y: LocalizedStringResource {
            LocalizedStringResource("assistant.call_sheet.doubtful.a11y", defaultValue: "確かめられなかった行", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 印の付いた {count} 行は、端末の文字認識で同じ字を確かめられませんでした。画像に無い字が混ざっているかもしれません。 — ChatGPT とつなぐ機能の画面 — 引数: count (count)
        static func callSheetDoubtfulCalls(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("assistant.call_sheet.doubtful_calls", defaultValue: "印の付いた \(count) 行は、端末の文字認識で同じ字を確かめられませんでした。画像に無い字が混ざっているかもしれません。", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 印の付いた {count} 行は、端末の文字認識で同じ字を確かめられませんでした。歌詞の下書きには入れません。 — ChatGPT とつなぐ機能の画面 — 引数: count (count)
        static func callSheetDoubtfulLyrics(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("assistant.call_sheet.doubtful_lyrics", defaultValue: "印の付いた \(count) 行は、端末の文字認識で同じ字を確かめられませんでした。歌詞の下書きには入れません。", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 読み取れませんでした — 失敗の題
        static var callSheetFailed: LocalizedStringResource {
            LocalizedStringResource("assistant.call_sheet.failed", defaultValue: "読み取れませんでした", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コール表の画像を ChatGPT に書き写してもらい、コールの下書きを作ります。できるのは下書きまでで、送る前にあなたが確かめます。 — ChatGPT とつなぐ機能の画面
        static var callSheetIntroCalls: LocalizedStringResource {
            LocalizedStringResource("assistant.call_sheet.intro_calls", defaultValue: "コール表の画像を ChatGPT に書き写してもらい、コールの下書きを作ります。できるのは下書きまでで、送る前にあなたが確かめます。", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コール表の画像を ChatGPT に書き写してもらい、歌詞とコールの下書きを作ります。できるのは下書きまでで、送る前にあなたが確かめます。 — ChatGPT とつなぐ機能の画面
        static var callSheetIntroLyrics: LocalizedStringResource {
            LocalizedStringResource("assistant.call_sheet.intro_lyrics", defaultValue: "コール表の画像を ChatGPT に書き写してもらい、歌詞とコールの下書きを作ります。できるのは下書きまでで、送る前にあなたが確かめます。", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// マイページで ChatGPT とつなぐと使えます。 — ChatGPT とつなぐ機能の画面
        static var callSheetNeedConnect: LocalizedStringResource {
            LocalizedStringResource("assistant.call_sheet.need_connect", defaultValue: "マイページで ChatGPT とつなぐと使えます。", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 確かめられた行が無いので、歌詞の下書きは作れません。字がはっきり写った画像で試してください。 — ChatGPT とつなぐ機能の画面
        static var callSheetNoneUsable: LocalizedStringResource {
            LocalizedStringResource("assistant.call_sheet.none_usable", defaultValue: "確かめられた行が無いので、歌詞の下書きは作れません。字がはっきり写った画像で試してください。", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 画像を開けませんでした — 失敗の文
        static var callSheetOpenFailed: LocalizedStringResource {
            LocalizedStringResource("assistant.call_sheet.open_failed", defaultValue: "画像を開けませんでした", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 画像を開いています… — 待つ間の表示
        static var callSheetOpening: LocalizedStringResource {
            LocalizedStringResource("assistant.call_sheet.opening", defaultValue: "画像を開いています…", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 確かめられた {count} 行だけを入れます。残りは歌詞カードを見て足してください。 — ChatGPT とつなぐ機能の画面 — 引数: count (count)
        static func callSheetPartial(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("assistant.call_sheet.partial", defaultValue: "確かめられた \(count) 行だけを入れます。残りは歌詞カードを見て足してください。", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 画像を選ぶ — ボタン
        static var callSheetPick: LocalizedStringResource {
            LocalizedStringResource("assistant.call_sheet.pick", defaultValue: "画像を選ぶ", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞 {lines} 行・コール {calls} 件を読みました。 — ChatGPT とつなぐ機能の画面 — 引数: lines (int), calls (int)
        static func callSheetRead(lines: Int, calls: Int) -> LocalizedStringResource {
            LocalizedStringResource("assistant.call_sheet.read", defaultValue: "歌詞 \(String(lines)) 行・コール \(String(calls)) 件を読みました。", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 別の画像で読み直す — ボタン
        static var callSheetReread: LocalizedStringResource {
            LocalizedStringResource("assistant.call_sheet.reread", defaultValue: "別の画像で読み直す", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コール表から下書き — 画面の題
        static var callSheetTitle: LocalizedStringResource {
            LocalizedStringResource("assistant.call_sheet.title", defaultValue: "コール表から下書き", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 端末の文字認識で字を拾えなかったので、読んだ中身を確かめられていません。 — ChatGPT とつなぐ機能の画面
        static var callSheetUnchecked: LocalizedStringResource {
            LocalizedStringResource("assistant.call_sheet.unchecked", defaultValue: "端末の文字認識で字を拾えなかったので、読んだ中身を確かめられていません。", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 端末の文字認識で字を拾えなかったので、読んだ中身を確かめられていません。画像と見比べてください。 — ChatGPT とつなぐ機能の画面
        static var callSheetUncheckedCompare: LocalizedStringResource {
            LocalizedStringResource("assistant.call_sheet.unchecked_compare", defaultValue: "端末の文字認識で字を拾えなかったので、読んだ中身を確かめられていません。画像と見比べてください。", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// コールの編集に入れる — ボタン
        static var callSheetUseCalls: LocalizedStringResource {
            LocalizedStringResource("assistant.call_sheet.use_calls", defaultValue: "コールの編集に入れる", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 歌詞の投稿に入れる — ボタン
        static var callSheetUseLyrics: LocalizedStringResource {
            LocalizedStringResource("assistant.call_sheet.use_lyrics", defaultValue: "歌詞の投稿に入れる", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 答えられませんでした — 失敗の題
        static var chatFailed: LocalizedStringResource {
            LocalizedStringResource("assistant.chat.failed", defaultValue: "答えられませんでした", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// データベースを引いて質問に答えます。参加の記録・お気に入り・プレイリスト・収支など、アプリの中で自分でできる操作も頼めます。頼んだ操作は一覧で確かめてから実行します。歌詞やコールのように人が書くものは、その画面を開くところまでです。あなたの記録 (参加・お気に入り・担当・収支など) は、訊かれたことに答えるのに要るときだけ ChatGPT に送ります。 — ChatGPT とつなぐ機能の画面
        static var chatFooter: LocalizedStringResource {
            LocalizedStringResource("assistant.chat.footer", defaultValue: "データベースを引いて質問に答えます。参加の記録・お気に入り・プレイリスト・収支など、アプリの中で自分でできる操作も頼めます。頼んだ操作は一覧で確かめてから実行します。歌詞やコールのように人が書くものは、その画面を開くところまでです。あなたの記録 (参加・お気に入り・担当・収支など) は、訊かれたことに答えるのに要るときだけ ChatGPT に送ります。", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 画像 {count} 枚を添えました (画像は残していません)。 — 履歴から開いた会話 — 引数: count (count)
        static func chatImagesAttached(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("assistant.chat.images_attached", defaultValue: "画像 \(count) 枚を添えました (画像は残していません)。", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 新しい会話 — ボタンの読み上げ
        static var chatNew: LocalizedStringResource {
            LocalizedStringResource("assistant.chat.new", defaultValue: "新しい会話", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 答えはデータベースを引いて作ります。頼んだ操作は、一覧で確かめて押すまで実行しません。 — ChatGPT とつなぐ機能の画面
        static var chatNote: LocalizedStringResource {
            LocalizedStringResource("assistant.chat.note", defaultValue: "答えはデータベースを引いて作ります。頼んだ操作は、一覧で確かめて押すまで実行しません。", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// チャットを開く — ボタン
        static var chatOpen: LocalizedStringResource {
            LocalizedStringResource("assistant.chat.open", defaultValue: "チャットを開く", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 聞きたいこと・やってほしいこと — 入力欄の案内
        static var chatPrompt: LocalizedStringResource {
            LocalizedStringResource("assistant.chat.prompt", defaultValue: "聞きたいこと・やってほしいこと", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 考えています… — 返事を待つ間
        static var chatThinking: LocalizedStringResource {
            LocalizedStringResource("assistant.chat.thinking", defaultValue: "考えています…", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ChatGPT アカウント — メールアドレスが取れないときの名前
        static var connectAccount: LocalizedStringResource {
            LocalizedStringResource("assistant.connect.account", defaultValue: "ChatGPT アカウント", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ChatGPT プランの利用を許可する — ボタン
        static var connectAllowPlan: LocalizedStringResource {
            LocalizedStringResource("assistant.connect.allow_plan", defaultValue: "ChatGPT プランの利用を許可する", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ログインをやめる — ボタン
        static var connectCancelSignIn: LocalizedStringResource {
            LocalizedStringResource("assistant.connect.cancel_sign_in", defaultValue: "ログインをやめる", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 連携中 — 状態
        static var connectConnected: LocalizedStringResource {
            LocalizedStringResource("assistant.connect.connected", defaultValue: "連携中", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 連携を解除 — ボタン
        static var connectDisconnect: LocalizedStringResource {
            LocalizedStringResource("assistant.connect.disconnect", defaultValue: "連携を解除", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 解除する — 確かめのボタン
        static var connectDisconnectAction: LocalizedStringResource {
            LocalizedStringResource("assistant.connect.disconnect_action", defaultValue: "解除する", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ChatGPT との連携を解除しますか？ — 確かめの題
        static var connectDisconnectConfirm: LocalizedStringResource {
            LocalizedStringResource("assistant.connect.disconnect_confirm", defaultValue: "ChatGPT との連携を解除しますか？", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ChatGPT とつなげませんでした — 失敗の題
        static var connectFailed: LocalizedStringResource {
            LocalizedStringResource("assistant.connect.failed", defaultValue: "ChatGPT とつなげませんでした", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ChatGPT とつなぐと、「去年の合同ライブに出たシャニマスのアイドル」のような文で探せるようになります。 — ChatGPT とつなぐ機能の画面
        static var connectLead: LocalizedStringResource {
            LocalizedStringResource("assistant.connect.lead", defaultValue: "ChatGPT とつなぐと、「去年の合同ライブに出たシャニマスのアイドル」のような文で探せるようになります。", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// モデル — ChatGPT のモデルを選ぶ行
        static var connectModel: LocalizedStringResource {
            LocalizedStringResource("assistant.connect.model", defaultValue: "モデル", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ChatGPT の設定を開く — ボタン
        static var connectOpenSettings: LocalizedStringResource {
            LocalizedStringResource("assistant.connect.open_settings", defaultValue: "ChatGPT の設定を開く", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 別のアカウントでログイン — ボタン
        static var connectOtherAccount: LocalizedStringResource {
            LocalizedStringResource("assistant.connect.other_account", defaultValue: "別のアカウントでログイン", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プランの利用が許可されていません — 状態
        static var connectPlanDenied: LocalizedStringResource {
            LocalizedStringResource("assistant.connect.plan_denied", defaultValue: "プランの利用が許可されていません", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ライブ前の「予習 DJ」で、注文どおりに曲を並べて語りを付けてもらえます。 — ChatGPT とつなぐ機能の画面
        static var connectPointDj: LocalizedStringResource {
            LocalizedStringResource("assistant.connect.point_dj", defaultValue: "ライブ前の「予習 DJ」で、注文どおりに曲を並べて語りを付けてもらえます。", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ChatGPT Plus か Pro のアカウントが要ります。 — ChatGPT とつなぐ機能の画面
        static var connectPointPlan: LocalizedStringResource {
            LocalizedStringResource("assistant.connect.point_plan", defaultValue: "ChatGPT Plus か Pro のアカウントが要ります。", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 料金は ChatGPT のプランに含まれます。このアプリからの請求はありません。 — ChatGPT とつなぐ機能の画面
        static var connectPointPrice: LocalizedStringResource {
            LocalizedStringResource("assistant.connect.point_price", defaultValue: "料金は ChatGPT のプランに含まれます。このアプリからの請求はありません。", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ログインの情報はこの端末の中にだけ保存します。 — ChatGPT とつなぐ機能の画面
        static var connectPointPrivacy: LocalizedStringResource {
            LocalizedStringResource("assistant.connect.point_privacy", defaultValue: "ログインの情報はこの端末の中にだけ保存します。", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ChatGPT 側の解除は確認できませんでした。ChatGPT の設定から連携を外せます。 — ChatGPT とつなぐ機能の画面
        static var connectRevokeUnknown: LocalizedStringResource {
            LocalizedStringResource("assistant.connect.revoke_unknown", defaultValue: "ChatGPT 側の解除は確認できませんでした。ChatGPT の設定から連携を外せます。", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 文で探せるようになります — 設定の行の説明 (つなぐ前)
        static var connectRowOff: LocalizedStringResource {
            LocalizedStringResource("assistant.connect.row_off", defaultValue: "文で探せるようになります", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 文で探せます — 設定の行の説明 (つないだあと)
        static var connectRowOn: LocalizedStringResource {
            LocalizedStringResource("assistant.connect.row_on", defaultValue: "文で探せます", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// つなぐ — 見出し
        static var connectSection: LocalizedStringResource {
            LocalizedStringResource("assistant.connect.section", defaultValue: "つなぐ", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ブラウザで ChatGPT にログインして許可すると、自動でアプリに戻ります。 — ChatGPT とつなぐ機能の画面
        static var connectSectionFooter: LocalizedStringResource {
            LocalizedStringResource("assistant.connect.section_footer", defaultValue: "ブラウザで ChatGPT にログインして許可すると、自動でアプリに戻ります。", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ChatGPT でログイン — ボタン
        static var connectSignIn: LocalizedStringResource {
            LocalizedStringResource("assistant.connect.sign_in", defaultValue: "ChatGPT でログイン", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ChatGPT とつなぐ — 設定の行。ほかの文でもこの名前で呼ぶ
        static var connectTitle: LocalizedStringResource {
            LocalizedStringResource("assistant.connect.title", defaultValue: "ChatGPT とつなぐ", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 探すたび・話すたびに ChatGPT のプランの利用量を使います。このアプリからの請求はありません。 — ChatGPT とつなぐ機能の画面
        static var connectUsageFooter: LocalizedStringResource {
            LocalizedStringResource("assistant.connect.usage_footer", defaultValue: "探すたび・話すたびに ChatGPT のプランの利用量を使います。このアプリからの請求はありません。", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}件 — 件数 — 引数: count (count)
        static func count(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("assistant.count", defaultValue: "\(count)件", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 語りを付けてもらう — ボタン
        static var djAddTalk: LocalizedStringResource {
            LocalizedStringResource("assistant.dj.add_talk", defaultValue: "語りを付けてもらう", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// DJ に頼む — 見出し
        static var djAskSection: LocalizedStringResource {
            LocalizedStringResource("assistant.dj.ask_section", defaultValue: "DJ に頼む", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 読み込めませんでした — 失敗の題
        static var djLoadFailed: LocalizedStringResource {
            LocalizedStringResource("assistant.dj.load_failed", defaultValue: "読み込めませんでした", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 語りは ChatGPT が書いています。事実と違うことがあります。 — ChatGPT とつなぐ機能の画面
        static var djModelNote: LocalizedStringResource {
            LocalizedStringResource("assistant.dj.model_note", defaultValue: "語りは ChatGPT が書いています。事実と違うことがあります。", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// マイページで ChatGPT とつなぐと、注文どおりに組み直して 1 曲ごとの語りが付きます。 — ChatGPT とつなぐ機能の画面
        static var djNeedConnect: LocalizedStringResource {
            LocalizedStringResource("assistant.dj.need_connect", defaultValue: "マイページで ChatGPT とつなぐと、注文どおりに組み直して 1 曲ごとの語りが付きます。", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 注文 — 入力欄
        static var djOrder: LocalizedStringResource {
            LocalizedStringResource("assistant.dj.order", defaultValue: "注文", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 無くても頼めます — 入力欄の案内
        static var djOrderPrompt: LocalizedStringResource {
            LocalizedStringResource("assistant.dj.order_prompt", defaultValue: "無くても頼めます", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 流す — ボタン
        static var djPlay: LocalizedStringResource {
            LocalizedStringResource("assistant.dj.play", defaultValue: "流す", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 再生中 — 曲の状態
        static var djPlaying: LocalizedStringResource {
            LocalizedStringResource("assistant.dj.playing", defaultValue: "再生中", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 組み直してもらう — ボタン
        static var djRebuild: LocalizedStringResource {
            LocalizedStringResource("assistant.dj.rebuild", defaultValue: "組み直してもらう", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プレイリストに保存 — ボタン
        static var djSave: LocalizedStringResource {
            LocalizedStringResource("assistant.dj.save", defaultValue: "プレイリストに保存", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 保存できませんでした。{reason} — reason は OS のエラー文 — 引数: reason (string)
        static func djSaveFailed(reason: String) -> LocalizedStringResource {
            LocalizedStringResource("assistant.dj.save_failed", defaultValue: "保存できませんでした。\(reason)", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// プレイリスト「{title}」に保存しました。 — ChatGPT とつなぐ機能の画面 — 引数: title (string)
        static func djSaved(title: String) -> LocalizedStringResource {
            LocalizedStringResource("assistant.dj.saved", defaultValue: "プレイリスト「\(title)」に保存しました。", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// Apple Music で聴けない {count} 曲は飛ばします。 — ChatGPT とつなぐ機能の画面 — 引数: count (count)
        static func djSkips(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("assistant.dj.skips", defaultValue: "Apple Music で聴けない \(count) 曲は飛ばします。", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 流れを考えています… — 返事を待つ間
        static var djThinking: LocalizedStringResource {
            LocalizedStringResource("assistant.dj.thinking", defaultValue: "流れを考えています…", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 予習 DJ — 画面の題。ライブ前に公演の曲を並べて流す機能
        static var djTitle: LocalizedStringResource {
            LocalizedStringResource("assistant.dj.title", defaultValue: "予習 DJ", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// セトリが無く、予測もできない公演です — 空の画面の説明
        static var djUnavailableMessage: LocalizedStringResource {
            LocalizedStringResource("assistant.dj.unavailable.message", defaultValue: "セトリが無く、予測もできない公演です", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// この公演の流れは組めません — 空の画面の題
        static var djUnavailableTitle: LocalizedStringResource {
            LocalizedStringResource("assistant.dj.unavailable.title", defaultValue: "この公演の流れは組めません", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 聴けない — 曲の状態
        static var djUnplayable: LocalizedStringResource {
            LocalizedStringResource("assistant.dj.unplayable", defaultValue: "聴けない", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// たとえば — 例の見出し
        static var examples: LocalizedStringResource {
            LocalizedStringResource("assistant.examples", defaultValue: "たとえば", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// すべて消す — ボタン
        static var historyDeleteAll: LocalizedStringResource {
            LocalizedStringResource("assistant.history.delete_all", defaultValue: "すべて消す", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// これまでの会話をすべて消しますか？ — 確かめの題
        static var historyDeleteConfirm: LocalizedStringResource {
            LocalizedStringResource("assistant.history.delete_confirm", defaultValue: "これまでの会話をすべて消しますか？", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 送った会話は、この端末の中に残ります — 空の画面の説明
        static var historyEmptyMessage: LocalizedStringResource {
            LocalizedStringResource("assistant.history.empty.message", defaultValue: "送った会話は、この端末の中に残ります", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// まだ会話がありません — 空の画面の題
        static var historyEmptyTitle: LocalizedStringResource {
            LocalizedStringResource("assistant.history.empty.title", defaultValue: "まだ会話がありません", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 会話はこの端末の中にだけ残ります (バックアップにも入れません)。添えた画像は残しません。行を左にスワイプすると消せます。 — ChatGPT とつなぐ機能の画面
        static var historyFooter: LocalizedStringResource {
            LocalizedStringResource("assistant.history.footer", defaultValue: "会話はこの端末の中にだけ残ります (バックアップにも入れません)。添えた画像は残しません。行を左にスワイプすると消せます。", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// これまでの会話 — 見出し
        static var historySection: LocalizedStringResource {
            LocalizedStringResource("assistant.history.section", defaultValue: "これまでの会話", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {date}・{turns} 往復 — 会話の日時とやり取りの回数 — 引数: date (string), turns (int)
        static func historySubtitle(date: String, turns: Int) -> LocalizedStringResource {
            LocalizedStringResource("assistant.history.subtitle", defaultValue: "\(date)・\(String(turns)) 往復", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 会話の履歴 — 画面の題・ボタンの読み上げ
        static var historyTitle: LocalizedStringResource {
            LocalizedStringResource("assistant.history.title", defaultValue: "会話の履歴", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// マイページの「ChatGPT とつなぐ」から、ChatGPT Plus / Pro のアカウントでログインしてください — 空の画面の説明。「ChatGPT とつなぐ」は assistant.connect.title
        static var needConnectMessage: LocalizedStringResource {
            LocalizedStringResource("assistant.need_connect.message", defaultValue: "マイページの「ChatGPT とつなぐ」から、ChatGPT Plus / Pro のアカウントでログインしてください", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// ChatGPT とつなぐと使えます — 空の画面の題
        static var needConnectTitle: LocalizedStringResource {
            LocalizedStringResource("assistant.need_connect.title", defaultValue: "ChatGPT とつなぐと使えます", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 続けて流す — ボタン
        static var playAll: LocalizedStringResource {
            LocalizedStringResource("assistant.play.all", defaultValue: "続けて流す", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 続けて流すには Apple Music の契約か Spotify の連携が要ります。 — ChatGPT とつなぐ機能の画面
        static var playNeedService: LocalizedStringResource {
            LocalizedStringResource("assistant.play.need_service", defaultValue: "続けて流すには Apple Music の契約か Spotify の連携が要ります。", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// もう一度 — ボタン
        static var retry: LocalizedStringResource {
            LocalizedStringResource("assistant.retry", defaultValue: "もう一度", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 一覧の札と、札にできなかった語も渡しました — 一覧で絞っていた条件の札
        static var searchContext: LocalizedStringResource {
            LocalizedStringResource("assistant.search.context", defaultValue: "一覧の札と、札にできなかった語も渡しました", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 探せませんでした — 失敗の題
        static var searchFailed: LocalizedStringResource {
            LocalizedStringResource("assistant.search.failed", defaultValue: "探せませんでした", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 続けて聞く — 入力欄の案内
        static var searchFollowUp: LocalizedStringResource {
            LocalizedStringResource("assistant.search.follow_up", defaultValue: "続けて聞く", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 続けて聞く（例: {example}） — 入力欄の案内 — 引数: example (string)
        static func searchFollowUpExample(example: String) -> LocalizedStringResource {
            LocalizedStringResource("assistant.search.follow_up_example", defaultValue: "続けて聞く（例: \(example)）", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 曲・アイドル・ライブの一覧の検索欄に文を打つと、「文で探す」が出ます。出てくるのはデータベースにあるものだけです。ライブのセトリ画面の ♪ メニューにある「予習 DJ」では、注文を聞いて曲を並べ、1 曲ごとの語りを付けます。 — ChatGPT とつなぐ機能の画面
        static var searchFooter: LocalizedStringResource {
            LocalizedStringResource("assistant.search.footer", defaultValue: "曲・アイドル・ライブの一覧の検索欄に文を打つと、「文で探す」が出ます。出てくるのはデータベースにあるものだけです。ライブのセトリ画面の ♪ メニューにある「予習 DJ」では、注文を聞いて曲を並べ、1 曲ごとの語りを付けます。", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 言い方を変えるか、文を短くして試してください — ChatGPT とつなぐ機能の画面
        static var searchHint: LocalizedStringResource {
            LocalizedStringResource("assistant.search.hint", defaultValue: "言い方を変えるか、文を短くして試してください", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// {count}人 — アイドルの数 — 引数: count (count)
        static func searchIdolCount(count: Int) -> LocalizedStringResource {
            LocalizedStringResource("assistant.search.idol_count", defaultValue: "\(count)人", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 当てはまるものが見つかりませんでした。 — ChatGPT とつなぐ機能の画面
        static var searchNoMatch: LocalizedStringResource {
            LocalizedStringResource("assistant.search.no_match", defaultValue: "当てはまるものが見つかりませんでした。", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 探しています… — 探している間の表示
        static var searchSearching: LocalizedStringResource {
            LocalizedStringResource("assistant.search.searching", defaultValue: "探しています…", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 一覧で見る — ボタン
        static var searchShowInList: LocalizedStringResource {
            LocalizedStringResource("assistant.search.show_in_list", defaultValue: "一覧で見る", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 一覧で見る＝この条件を札にして楽曲一覧に戻る — ボタンの説明
        static var searchShowInListNote: LocalizedStringResource {
            LocalizedStringResource("assistant.search.show_in_list_note", defaultValue: "一覧で見る＝この条件を札にして楽曲一覧に戻る", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 文で探す — 機能の名前
        static var searchTitle: LocalizedStringResource {
            LocalizedStringResource("assistant.search.title", defaultValue: "文で探す", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// うまく探せませんでした。 — ChatGPT とつなぐ機能の画面
        static var searchUnreadable: LocalizedStringResource {
            LocalizedStringResource("assistant.search.unreadable", defaultValue: "うまく探せませんでした。", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// やめる — 途中の操作をやめるボタン
        static var stop: LocalizedStringResource {
            LocalizedStringResource("assistant.stop", defaultValue: "やめる", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// チャットをタブバーに入れる — ボタン
        static var tabAdd: LocalizedStringResource {
            LocalizedStringResource("assistant.tab.add", defaultValue: "チャットをタブバーに入れる", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 空いている枠に入れる — ボタン
        static var tabAddEmpty: LocalizedStringResource {
            LocalizedStringResource("assistant.tab.add_empty", defaultValue: "空いている枠に入れる", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// タブバーに置けるのは 5 つまでです。入れ替えた画面は、プロデュースの「そのほか」から開けます。あとで設定の「タブバー」で変えられます。 — 確かめの説明
        static var tabConfirmMessage: LocalizedStringResource {
            LocalizedStringResource("assistant.tab.confirm.message", defaultValue: "タブバーに置けるのは 5 つまでです。入れ替えた画面は、プロデュースの「そのほか」から開けます。あとで設定の「タブバー」で変えられます。", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// チャットをタブバーに入れますか？ — 確かめの題
        static var tabConfirmTitle: LocalizedStringResource {
            LocalizedStringResource("assistant.tab.confirm.title", defaultValue: "チャットをタブバーに入れますか？", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 「{tab}」と入れ替える — ボタン。tab は今タブバーにある画面の名前 — 引数: tab (string)
        static func tabReplace(tab: String) -> LocalizedStringResource {
            LocalizedStringResource("assistant.tab.replace", defaultValue: "「\(tab)」と入れ替える", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
        /// 入れない — ボタン
        static var tabSkip: LocalizedStringResource {
            LocalizedStringResource("assistant.tab.skip", defaultValue: "入れない", table: "Assistant", locale: L10n.locale, bundle: L10n.bundle)
        }
    }
}
