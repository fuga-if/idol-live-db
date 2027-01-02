package com.fugaif.imaslivedb.ui.settings

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.automirrored.filled.OpenInNew
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import com.fugaif.imaslivedb.ui.designsystem.ImasActionRow
import com.fugaif.imaslivedb.ui.designsystem.ImasFormBackdrop
import com.fugaif.imaslivedb.ui.designsystem.ImasListSection
import com.fugaif.imaslivedb.ui.designsystem.ImasNavRow
import com.fugaif.imaslivedb.ui.designsystem.ImasNote
import com.fugaif.imaslivedb.ui.designsystem.ImasPage
import com.fugaif.imaslivedb.ui.designsystem.ImasProse
import com.fugaif.imaslivedb.ui.designsystem.ImasProseBlock
import com.fugaif.imaslivedb.ui.theme.DS
import uniffi.imas_core.cardNameFonts
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.runtime.remember
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text

/**
 * プライバシーポリシー / 利用規約 / サポート / オープンソースライセンス。
 * iOS `Views/About` 配下の各 swift ファイルの移植 (オープンソースライセンスのみ Android 固有)。
 * `NavRoutes`/`AppNavigation` は他画面監査と競合するため触らず、`SettingsScreen` から
 * フルスクリーン `Dialog` として開く (`RecentEditsScreen.SetlistEditScreen` と同じパターン)。
 * 本文 (規約・プライバシーポリシー) は一字も変えず、見出し・箇条書きへの組み替えだけ行う。
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun InfoScreenScaffold(title: String, onBack: () -> Unit, content: @Composable () -> Unit) {
    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(title) },
                navigationIcon = {
                    IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = L10n.Common.actionBack.resolve()) }
                }
            )
        }
    ) { padding ->
        Column(Modifier.fillMaxSize().padding(padding)) {
            content()
        }
    }
}

private const val LAST_UPDATED = "最終更新日: 2026年4月23日"
private const val TERMS_LAST_UPDATED = "最終更新日: 2026年12月2日"

@Composable
fun PrivacyPolicyScreen(onBack: () -> Unit) {
    InfoScreenScaffold(title = L10n.Mypage.aboutPrivacy.resolve(), onBack = onBack) {
        ImasPage {
            ImasProse(
                blocks = listOf(
                    ImasProseBlock.Heading("アプリの概要"),
                    ImasProseBlock.Paragraph(
                        "本アプリ（ImasLiveDB）は、アイドルマスターシリーズのライブ・セットリスト情報を管理・閲覧するための非公式ファンメイドアプリです。株式会社バンダイナムコエンターテインメントをはじめとする権利者とは一切関係ありません。"
                    ),
                    ImasProseBlock.Heading("収集するデータ"),
                    ImasProseBlock.Bullets(
                        listOf(
                            "端末識別子（UUID）: 端末内にのみ保存される匿名の識別子です。個人情報と紐付けることはありません。",
                            "アプリ設定: デフォルトブランドなどの設定は端末内のみに保存されます。",
                            "アカウント情報: コミュニティ機能を利用する場合、Google アカウントによるログインが必要です。投稿したセットリスト・修正提案などのコンテンツはサーバーに保存・公開されます。"
                        )
                    ),
                    ImasProseBlock.Heading("サードパーティサービス"),
                    ImasProseBlock.Bullets(
                        listOf(
                            "Cloudflare Workers: アプリの API 通信先として利用しています。",
                            "Spotify: 設定で連携した場合だけ、曲名と歌唱者名を検索語として Spotify に送り、あなたの Spotify アカウントにプレイリストを作ったり、あなたの Spotify アプリで曲を鳴らして再生位置を読んだりします。使う Client ID とログインの鍵は端末の中にだけ保存し、このアプリのサーバには送りません。",
                            "Google Sign-In: ログイン認証に利用しています。"
                        )
                    ),
                    ImasProseBlock.Heading("データの共有"),
                    ImasProseBlock.Paragraph(
                        "コミュニティ機能で投稿したコンテンツ（セットリスト報告・修正提案など）は他のユーザーに公開されます。投稿内容に個人情報を含めないようご注意ください。"
                    ),
                    ImasProseBlock.Heading("ユーザーの権利"),
                    ImasProseBlock.Paragraph(
                        "アカウントおよび投稿データの削除は、設定画面の「アカウントを削除」からいつでも行えます。個別のお問い合わせは GitHub Issue にてご連絡ください。"
                    ),
                    ImasProseBlock.Heading("連絡先"),
                    ImasProseBlock.Paragraph(
                        "プライバシーに関するお問い合わせ・データ削除依頼は下記 GitHub Issue からお願いします。\nhttps://github.com/fuga-if/imas-live-privacy/issues/new"
                    ),
                    ImasProseBlock.Note(LAST_UPDATED)
                )
            )
        }
    }
}

@Composable
fun TermsOfServiceScreen(onBack: () -> Unit) {
    InfoScreenScaffold(title = L10n.Mypage.aboutTerms.resolve(), onBack = onBack) {
        ImasPage {
            ImasProse(
                blocks = listOf(
                    ImasProseBlock.Heading("免責・権利表記"),
                    ImasProseBlock.Paragraph(
                        "本アプリは非公式のファン制作アプリです。株式会社バンダイナムコエンターテインメント、株式会社バンダイナムコミュージックライブ、その他アイドルマスターシリーズに関わる権利者とは一切関係ありません。"
                    ),
                    ImasProseBlock.Heading("知的財産権"),
                    ImasProseBlock.Paragraph(
                        "アイドルマスターシリーズおよび関連するキャラクター・楽曲・ロゴ・イラスト等の著作権・商標権はすべて各権利者に帰属します。キャラクターの画像とロゴは、アプリに入れて配布していません。"
                    ),
                    ImasProseBlock.Heading("使用している素材について"),
                    ImasProseBlock.Bullets(
                        listOf(
                            "ジャケット画像: 公式配信ストアの正式 API 経由で取得したもののみを表示しています。",
                            "歌詞: 利用者が CD の歌詞カードなどを見て入力した歌詞を、JASRAC・NexTone の許諾の範囲で掲載しています。",
                            "キャラクターイラスト: アプリには入れていません。設定から読み込むと、公式サイトの画像が端末に保存されます。",
                            "公式ロゴ: アプリには入れていません。設定から読み込んだライブのバナーには、ロゴが含まれることがあります。"
                        )
                    ),
                    ImasProseBlock.Heading("ユーザー投稿コンテンツ"),
                    ImasProseBlock.Paragraph(
                        "コミュニティ機能への投稿（セットリスト情報・修正提案など）は、ユーザー自身の責任において行ってください。投稿コンテンツに起因する問題について、開発者は責任を負いません。"
                    ),
                    ImasProseBlock.Heading("歌詞の投稿"),
                    ImasProseBlock.Paragraph(
                        "歌詞は、CD の歌詞カードなど公式に発行されたものを見て、自分で入力したものだけを投稿できます。次のものは投稿できません。"
                    ),
                    ImasProseBlock.Bullets(
                        listOf(
                            "歌詞サイトや他のサービス・アプリから写したり、転載したりした歌詞",
                            "聴き取りによる書き起こし、翻訳、替え歌"
                        )
                    ),
                    ImasProseBlock.Paragraph(
                        "投稿された歌詞はすぐに公開されます。上のいずれかに当たるものや、権利者から削除の求めがあったものは、公開後でも予告なく削除します。悪質な場合は、投稿者のアカウントを停止します。"
                    ),
                    ImasProseBlock.Heading("お題のコメント"),
                    ImasProseBlock.Paragraph(
                        "みんなの投票のお題には、投票した人が投票先について「コメント」を書けます。書いたコメントは、表示名と投票先と一緒に公開され、アプリと Web でだれでも読めます。"
                    ),
                    ImasProseBlock.Paragraph(
                        "コメントでは、次の書き込みはできません。"
                    ),
                    ImasProseBlock.Bullets(
                        listOf(
                            "ほかの推し・ブランド・ファンを下げる書き込み（対立をあおる書き込み）",
                            "悪口・個人への攻撃",
                            "ネタバレ・未発表の情報",
                            "宣伝・URL・連絡先"
                        )
                    ),
                    ImasProseBlock.Paragraph(
                        "運営は、規約に反すると判断したコメントを予告なく隠したり消したりします。3人から通報されたコメントは自動で隠し、運営が確認します。退会すると、書いたコメント・付けた ♥・通報はすべて消えます。"
                    ),
                    ImasProseBlock.Heading("投稿コンテンツのライセンス"),
                    ImasProseBlock.Paragraph(
                        "ユーザーが投稿したコンテンツはサーバーに保存され、本アプリを利用する他のユーザーに公開されます。投稿することで、当該コンテンツをアプリ内で表示・利用することに同意したものとみなします。"
                    ),
                    ImasProseBlock.Heading("禁止事項"),
                    ImasProseBlock.Paragraph("以下の行為を禁止します。"),
                    ImasProseBlock.Bullets(
                        listOf(
                            "他者の著作権・商標権・プライバシーを侵害するコンテンツの投稿",
                            "他のユーザーへの嫌がらせ・誹謗中傷",
                            "ほかの推し・ブランド・ファンを下げる書き込み（対立をあおる書き込み）",
                            "スパムや虚偽情報の投稿",
                            "本アプリのシステムへの不正アクセス・改ざん",
                            "歌詞サイトや他のサービスからの、歌詞・データの転載"
                        )
                    ),
                    ImasProseBlock.Heading("サービスの変更・停止"),
                    ImasProseBlock.Paragraph(
                        "開発者は予告なくアプリの機能変更・サービス停止を行う場合があります。これによって生じた損害について開発者は責任を負いません。"
                    ),
                    ImasProseBlock.Heading("削除の求め・通報"),
                    ImasProseBlock.Paragraph(
                        "掲載内容について権利者の方から削除のご依頼がある場合や、不適切な投稿を見つけた場合は、各歌詞の画面の「この歌詞を報告」または下記の連絡先からお知らせください。確認のうえ、速やかに非公開にします。"
                    ),
                    ImasProseBlock.Heading("連絡先"),
                    ImasProseBlock.Paragraph(
                        "ご意見・不具合報告は GitHub Issue にてご連絡ください。\nhttps://github.com/fuga-if/imas-live-privacy/issues/new\n\n権利者の方からのご連絡はメールでも受け付けています。\ninfo@fugaapp.site"
                    ),
                    ImasProseBlock.Note(TERMS_LAST_UPDATED)
                )
            )
        }
    }
}

@Composable
fun SupportScreen(onBack: () -> Unit, onOpenGithubIssue: () -> Unit) {
    InfoScreenScaffold(title = L10n.Mypage.aboutSupport.resolve(), onBack = onBack) {
        ImasFormBackdrop(modifier = Modifier.fillMaxSize()) {
            Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState())) {
                ImasListSection(L10n.Help.supportFeedback.resolve()) {
                    ImasActionRow(
                        title = L10n.Help.supportReport.resolve(),
                        onClick = onOpenGithubIssue,
                        icon = Icons.AutoMirrored.Filled.OpenInNew
                    )
                }
                ImasListSection(L10n.Help.supportFaq.resolve()) {
                    ImasProse(
                        blocks = SUPPORT_FAQS.flatMap { (q, a) ->
                            listOf(ImasProseBlock.Heading("Q. ${q.resolve()}"), ImasProseBlock.Paragraph("A. ${a.resolve()}"))
                        },
                        modifier = Modifier.padding(horizontal = DS.Space.rowH, vertical = DS.Space.rowV)
                    )
                }
            }
        }
    }
}

private val SUPPORT_FAQS = listOf(
    L10n.Help.supportDataQuestion to L10n.Help.supportDataAnswer,
    L10n.Help.supportArtworkQuestion to L10n.Help.supportArtworkAnswerAndroid,
    L10n.Help.supportSyncQuestionAndroid to L10n.Help.supportSyncAnswerAndroid,
    L10n.Help.supportOfficialQuestion to L10n.Help.supportOfficialAnswer
)

/**
 * オープンソースライセンス一覧 (iOS `MyPageView` の OSS ライセンス節に対応)。
 *
 * 収録の基準は「アプリの配布物に実際に入るもの」= `app/build.gradle.kts` の
 * `implementation` 依存。ビルドやテストにしか使わない依存 (`debugImplementation` /
 * `testImplementation`) は配布されないので載せない。
 * 依存を足したらここも足すこと — 生成ツールを入れていないので同期は手動。
 */
@Composable
fun OssLicensesScreen(onBack: () -> Unit) {
    InfoScreenScaffold(title = L10n.Help.ossTitle.resolve(), onBack = onBack) {
        ImasFormBackdrop(modifier = Modifier.fillMaxSize()) {
            Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState())) {
                ImasNote(
                    L10n.Help.ossLead.resolve(),
                    modifier = Modifier.padding(horizontal = DS.Space.screen, vertical = DS.Space.gap)
                )
                ImasListSection {
                    OSS_LICENSES.forEach { (name, owner, license) ->
                        ImasNavRow(
                            title = name,
                            subtitle = "$owner ・ $license",
                            showsChevron = false,
                            titleLineLimit = Int.MAX_VALUE,
                            subtitleLineLimit = Int.MAX_VALUE
                        )
                    }
                    // P名刺の名前の書体 (同梱。一覧はコア)。押すと配布元を開く。
                    val uriHandler = LocalUriHandler.current
                    remember { cardNameFonts() }.forEach { font ->
                        ImasNavRow(
                            title = L10n.Help.aboutCardFont(font = font.familyName).resolve(),
                            subtitle = font.license,
                            titleLineLimit = Int.MAX_VALUE,
                            subtitleLineLimit = Int.MAX_VALUE,
                            onClick = { runCatching { uriHandler.openUri(font.sourceUrl) } }
                        )
                    }
                    // お題の結果の画像の書体 (同梱)。押すと配布元を開く。
                    ImasNavRow(
                        title = L10n.Help.aboutShareFont(font = "LINE Seed JP").resolve(),
                        subtitle = "SIL Open Font License 1.1",
                        titleLineLimit = Int.MAX_VALUE,
                        subtitleLineLimit = Int.MAX_VALUE,
                        onClick = { runCatching { uriHandler.openUri("https://seed.line.me/index_jp.html") } }
                    )
                }
            }
        }
    }
}

private const val APACHE_2 = "Apache License 2.0"

private val OSS_LICENSES: List<Triple<String, String, String>> get() = listOf(
    Triple("AndroidX (Core / Lifecycle / Activity / Navigation / Security / Credentials)", "Google", APACHE_2),
    Triple("Jetpack Compose (UI / Material 3 / Material Icons)", "Google", APACHE_2),
    Triple("Room", "Google", APACHE_2),
    Triple("Glance (App Widget)", "Google", APACHE_2),
    Triple("Media3 / ExoPlayer", "Google", APACHE_2),
    Triple("Google Identity Services (googleid)", "Google", APACHE_2),
    Triple("Coil", "Coil Contributors", APACHE_2),
    Triple("OkHttp", "Square, Inc.", APACHE_2),
    Triple("Spotify App Remote SDK", "Spotify AB", APACHE_2),
    Triple("Gson", "Google", APACHE_2),
    Triple("Kotlin / kotlinx.coroutines", "JetBrains", APACHE_2),
    // JNA だけライセンスが違う。UniFFI が生成するバインディングが要求する実行時依存。
    Triple("JNA (Java Native Access)", "JNA Contributors", L10n.Help.ossDualLicense.text()),
    Triple("imas-core", L10n.Help.ossCoreOwner.text(), L10n.Help.ossCoreLicense.text())
)
