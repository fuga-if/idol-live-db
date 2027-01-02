package com.fugaif.imaslivedb.ui.settings

import com.fugaif.imaslivedb.ui.chatgpt.ChatGptSettingsRow
import com.fugaif.imaslivedb.ui.chatgpt.ChatGptSettingsScreen
import com.fugaif.imaslivedb.ui.designsystem.ImasErrorAlert
import android.Manifest
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.Backup
import androidx.compose.material.icons.filled.BarChart
import androidx.compose.material.icons.filled.CloudSync
import androidx.compose.material.icons.filled.ContentCopy
import androidx.compose.material.icons.filled.Description
import androidx.compose.material.icons.filled.AlternateEmail
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material.icons.filled.FileDownload
import androidx.compose.material.icons.filled.FileUpload
import androidx.compose.material.icons.filled.GridView
import androidx.compose.material.icons.filled.NotificationsActive
import androidx.compose.material.icons.filled.Palette
import androidx.compose.material.icons.filled.PhotoLibrary
import androidx.compose.material.icons.filled.PrivacyTip
import androidx.compose.material.icons.filled.QuestionAnswer
import androidx.compose.material.icons.filled.SupportAgent
import androidx.compose.material.icons.filled.Vaccines
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.material.icons.filled.Badge
import androidx.compose.material.icons.filled.RadioButtonChecked
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.lifecycle.viewmodel.compose.viewModel
import coil3.compose.AsyncImage
import com.fugaif.imaslivedb.data.model.PerformerRow
import com.fugaif.imaslivedb.data.notification.NotificationCategory
import com.fugaif.imaslivedb.ui.components.signInWithFeedback
import com.fugaif.imaslivedb.data.notification.NotificationPrefs
import com.fugaif.imaslivedb.data.notification.NotificationScheduler
import com.fugaif.imaslivedb.data.sync.CloudKitSyncEngine
import com.fugaif.imaslivedb.di.AppModule
import com.fugaif.imaslivedb.i18n.generated.L10n
import com.fugaif.imaslivedb.i18n.resolve
import com.fugaif.imaslivedb.i18n.text
import com.fugaif.imaslivedb.ui.designsystem.ImasTextInputDialog
import com.fugaif.imaslivedb.ui.designsystem.ImasActionRow
import com.fugaif.imaslivedb.ui.designsystem.ImasActionRowKind
import com.fugaif.imaslivedb.ui.designsystem.ImasButton
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonRole
import com.fugaif.imaslivedb.ui.designsystem.ImasButtonSize
import com.fugaif.imaslivedb.ui.designsystem.ImasConfirmDestructive
import com.fugaif.imaslivedb.ui.designsystem.ImasFilterChip
import com.fugaif.imaslivedb.ui.designsystem.ImasFormBackdrop
import com.fugaif.imaslivedb.ui.designsystem.ImasFullScreenDialog
import com.fugaif.imaslivedb.ui.designsystem.ImasIconTile
import com.fugaif.imaslivedb.ui.designsystem.ImasIconTileSize
import com.fugaif.imaslivedb.ui.designsystem.ImasIconTileTone
import com.fugaif.imaslivedb.ui.designsystem.ImasListSection
import com.fugaif.imaslivedb.ui.designsystem.ImasLoadingState
import com.fugaif.imaslivedb.ui.designsystem.ImasMenuRow
import com.fugaif.imaslivedb.ui.designsystem.ImasNavRow
import com.fugaif.imaslivedb.ui.designsystem.ImasNote
import com.fugaif.imaslivedb.ui.designsystem.ImasRow
import com.fugaif.imaslivedb.ui.designsystem.ImasRowTrailing
import com.fugaif.imaslivedb.ui.designsystem.ImasSegmented
import com.fugaif.imaslivedb.ui.designsystem.ImasToggleRow
import com.fugaif.imaslivedb.ui.designsystem.ImasValueRow
import com.fugaif.imaslivedb.ui.polls.voter.VoterAttributesSettingsScreen
import com.fugaif.imaslivedb.ui.theme.AppPreferences
import com.fugaif.imaslivedb.ui.theme.DS
import com.fugaif.imaslivedb.ui.theme.ImasTextRole
import com.fugaif.imaslivedb.ui.theme.imasPress
import com.fugaif.imaslivedb.ui.theme.ImasType
import com.fugaif.imaslivedb.ui.theme.MasteryPalette
import com.fugaif.imaslivedb.ui.theme.MasteryScale
import com.fugaif.imaslivedb.ui.theme.PerformerNamePref
import com.fugaif.imaslivedb.ui.theme.displayName
import com.fugaif.imaslivedb.ui.theme.hexToColor
import com.fugaif.imaslivedb.ui.theme.joined
import kotlinx.coroutines.launch
import uniffi.imas_core.InputField
import uniffi.imas_core.inputIsAcceptable
import uniffi.imas_core.inputLimitMax

private enum class SettingsInfoScreen { LANGUAGE, SPOTIFY, CHATGPT, BRAND_ROLES, VOTER_ATTRIBUTES, HELP, INBOX, PRIVACY, TERMS, SUPPORT, LICENSES }

private const val GITHUB_ISSUE_URL = "https://github.com/fuga-if/imas-live-privacy/issues/new"

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SettingsScreen(
    onBack: (() -> Unit)? = null,
    /** どこまで出すか (横メニューの頭は「自分」、いちばん下は「設定」)。iOS `MyPageView.Scope`。 */
    scope: SettingsScope = SettingsScope.ALL,
    /** 担当の入場証を押したとき (アイドル詳細へ)。 */
    onOpenIdol: ((String) -> Unit)? = null,
    /** P名刺へ。 */
    onOpenProducerCard: (() -> Unit)? = null,
    viewModel: SettingsViewModel = viewModel(),
    accountViewModel: AccountViewModel = viewModel()
) {
    val state by viewModel.uiState.collectAsState()
    val context = LocalContext.current
    val authState by accountViewModel.authState.collectAsState()
    // 「言語」を切り替えると画面が作り直されるので、開いている画面を持ち越す。
    var infoScreen by rememberSaveable { mutableStateOf<SettingsInfoScreen?>(null) }

    Scaffold(
        topBar = {
            TopAppBar(
                // 「自分」の画面 (iOS MyPageView)。プロデュースの右上の自分のアイコン・ほかのタブの歯車から開く。
                title = { Text(if (scope == SettingsScope.SETTINGS) L10n.Mypage.settings.resolve() else L10n.Mypage.me.resolve()) },
                navigationIcon = {
                    // スケジュール・プロデュースから push して開くので、戻る先があれば矢印を出す。
                    // 無いとジェスチャーの「戻る」を知らない人は抜けられない。
                    onBack?.let { back ->
                        IconButton(onClick = back) { Icon(Icons.AutoMirrored.Filled.ArrowBack, L10n.Common.actionBack.resolve()) }
                    }
                }
            )
        }
    ) { innerPadding ->
        if (state.isLoading) {
            ImasLoadingState(modifier = Modifier.padding(innerPadding))
            return@Scaffold
        }

        // 「自分」はアプリのほかの画面 (プロデュース・アイドル詳細) と同じ紙面の部品で組む (iOS と同じ)。
        if (scope == SettingsScope.ME) {
            MePage(
                modifier = Modifier.padding(innerPadding),
                accountViewModel = accountViewModel,
                onOpenVoterAttributes = { infoScreen = SettingsInfoScreen.VOTER_ATTRIBUTES }
            )
            return@Scaffold
        }
        ImasFormBackdrop(modifier = Modifier.fillMaxSize().padding(innerPadding)) {
            LazyColumn(modifier = Modifier.fillMaxSize()) {
                // アプリヘッダ (アイコン + バージョン)。最初に目に入る位置で「何のアプリの、
                // どのビルドか」が分かるようにしておく (不具合報告のときに聞き返さずに済む)。
                // 自分 (プロフィール画像・表示名・@ID) と担当・P名刺 (プロデュースタブから移した)。
                // 「自分」の並び (iOS と同じ): 頭 (画像・名前・@ID・編集) → 公開の設定 → アカウント → 削除 (離して小さく)。
                // 担当・P名刺は横メニューにあるので、ここには置かない (ALL のときだけ従来どおり出す)。
                if (scope != SettingsScope.SETTINGS) {
                    if (authState.isSignedIn) {
                        item { ProfileSection(accountViewModel) }
                        item {
                            ImasListSection(L10n.Mypage.privacyTitle.resolve()) {
                                AccountSection(AccountPart.PUBLIC, { infoScreen = SettingsInfoScreen.VOTER_ATTRIBUTES }, accountViewModel)
                            }
                        }
                    }
                    if (scope == SettingsScope.ALL) item { OshiSection(state.pickIdols, onOpenIdol, onOpenProducerCard) }
                    item {
                        ImasListSection(L10n.Mypage.accountTitle.resolve()) {
                            AccountSection(AccountPart.ACCOUNT, { infoScreen = SettingsInfoScreen.VOTER_ATTRIBUTES }, accountViewModel)
                        }
                    }
                    if (authState.isSignedIn) item {
                        AccountSection(AccountPart.DELETE, { infoScreen = SettingsInfoScreen.VOTER_ATTRIBUTES }, accountViewModel)
                    }
                }

                if (scope != SettingsScope.ME) item { AppHeader() }
                if (scope != SettingsScope.ME) settingsItems(
                    state = state,
                    viewModel = viewModel,
                    context = context,
                    openInfo = { infoScreen = it }
                )
            }
        }
    }
    SettingsInfoDialogs(infoScreen, onDismiss = { infoScreen = null }, context = context)
}

/** 「自分」と「設定」の出し分け。 */
enum class SettingsScope { ALL, ME, SETTINGS }

private fun androidx.compose.foundation.lazy.LazyListScope.settingsItems(
    state: SettingsUiState,
    viewModel: SettingsViewModel,
    context: android.content.Context,
    openInfo: (SettingsInfoScreen) -> Unit
) {
    run {
        run {

                // 表示言語。読めない言語になっても見つけられるよう、いちばん上に置く。
                item { ImasListSection { LanguageSettingsRow { openInfo(SettingsInfoScreen.LANGUAGE) } } }

                // Apple Music (フル再生のサインイン。曲の行の再生ボタンは未サインインだと試聴に落ちるので入口をここにも置く)
                item { ImasListSection("Apple Music") { AppleMusicSettingsRow() } }

                // Spotify (自分の Spotify アプリの Client ID で連携する)
                item { ImasListSection("Spotify") { SpotifySettingsRow { openInfo(SettingsInfoScreen.SPOTIFY) } } }

                // ChatGPT (利用者の ChatGPT プランで「文で探す」を動かす)
                item { ImasListSection("ChatGPT") { ChatGptSettingsRow { openInfo(SettingsInfoScreen.CHATGPT) } } }

                // フィルタ設定
                item {
                    ImasListSection(L10n.Mypage.settingsFilter.resolve()) {
                        ImasNavRow(
                            title = L10n.Mypage.brandRolesTitle.resolve(),
                            icon = Icons.Filled.RadioButtonChecked,
                            showsChevron = false
                        ) { openInfo(SettingsInfoScreen.BRAND_ROLES) }
                        DefaultBrandPicker(
                            brands = state.brands,
                            selectedBrandId = state.defaultBrandId,
                            onBrandSelected = { viewModel.setDefaultBrand(it) }
                        )
                    }
                }

                // 表示 (文字サイズ・ライブ名の省略)
                item { ImasListSection(L10n.Mypage.settingsDisplay.resolve()) { DisplaySettingsSection() } }

                // 下のタブバー (載せる画面と並び)
                item { TabBarSettingsSection() }

                // 習熟度の段階 (ラベルの好みは人によるので触れるようにする)
                item {
                    ImasListSection(
                        L10n.Mypage.masteryTitle.resolve(),
                        footer = L10n.Mypage.masteryNoteLabels.resolve()
                    ) { MasteryScaleSection() }
                }

                // 披露回収の対象
                item {
                    ImasListSection(
                        L10n.Mypage.collectionTitle.resolve(),
                        footer = L10n.Mypage.collectionNoteSpaced.resolve()
                    ) { CollectionSettingsSection() }
                }

                // テーマ (担当カラー)
                item {
                    ImasListSection(
                        L10n.Mypage.themeTitle.resolve(),
                        footer = L10n.Mypage.themeNoteSpaced.resolve()
                    ) { OshiThemeSection(viewModel, state) }
                }

                // 通知
                item { ImasListSection(L10n.Mypage.notificationTitle.resolve()) { NotificationSection() } }

                // データ
                item {
                    ImasListSection(L10n.Mypage.dataTitle.resolve()) {
                        ImasValueRow(key = L10n.Mypage.dataSchemaVersion.resolve(), value = state.schemaVersion)
                        ImasValueRow(key = L10n.Mypage.dataVersion.resolve(), value = state.dataVersion)
                        DataSyncSection()
                    }
                }

                // バックアップ
                item {
                    ImasListSection(
                        L10n.Mypage.backupTitle.resolve(),
                        footer = L10n.Mypage.backupNoteShort.resolve()
                    ) { BackupSection() }
                }

                // キャラクター画像 (端末ローカル)
                item {
                    ImasListSection(
                        L10n.Mypage.imageImportSection.resolve(),
                        footer = L10n.Mypage.imageImportSectionNote.resolve()
                    ) { ImageImportSection() }
                }

                // データ統計
                state.databaseStats?.let { stats ->
                    item {
                        ImasListSection(L10n.Mypage.statsTitle.resolve()) {
                            ImasValueRow(key = L10n.Mypage.statsSongs.resolve(), value = L10n.Mypage.songCount(count = stats.songCount).resolve())
                            ImasValueRow(key = L10n.Mypage.statsIdols.resolve(), value = L10n.Mypage.peopleCount(count = stats.idolCount).resolve())
                            ImasValueRow(key = L10n.Mypage.statsEvents.resolve(), value = L10n.Mypage.itemCount(count = stats.eventCount).resolve())
                            ImasValueRow(key = L10n.Mypage.statsShows.resolve(), value = L10n.Mypage.showCount(count = stats.showCount).resolve())
                        }
                    }
                }

                // クレジット
                item {
                    val version = try {
                        context.packageManager.getPackageInfo(context.packageName, 0).versionName
                    } catch (_: PackageManager.NameNotFoundException) {
                        null
                    }
                    ImasListSection(L10n.Mypage.aboutCredits.resolve()) {
                        Column(
                            Modifier.fillMaxWidth().padding(horizontal = DS.Space.rowH, vertical = DS.Space.gap),
                            verticalArrangement = Arrangement.spacedBy(DS.Space.gapTight)
                        ) {
                            CreditText(L10n.Mypage.creditUnofficial.resolve())
                            CreditSource(L10n.Mypage.creditSourceProfile.resolve(), "im@sparql (https://sparql.crssnky.xyz/imas/)")
                            CreditSource(L10n.Help.aboutSourceSongLive.resolve(), "アイマスDB (https://imas-db.jp/)")
                            CreditSource(L10n.Help.aboutSourceSetlist.resolve(), "music765plus (https://music765plus.com/)")
                            CreditSource(L10n.Help.aboutSourceColor.resolve(), "imas-palette (https://github.com/arrow2nd/imas-palette)")
                            CreditText(L10n.Mypage.creditDataNote.resolve())
                        }
                        version?.let { ImasValueRow(key = L10n.Mypage.aboutVersion.resolve(), value = it) }
                    }
                }

                // 歌詞の許諾マークと許諾番号。許諾条件で掲示が要る (許諾期間中は掲載し続ける)。
                item {
                    ImasListSection(L10n.Help.aboutLicense.resolve()) {
                        com.fugaif.imaslivedb.ui.components.LyricsLicenseAboutNotice()
                    }
                }

                // アプリ情報
                item {
                    ImasListSection(L10n.Mypage.aboutSection.resolve()) {
                        ImasNavRow(title = L10n.Mypage.howToTitle.resolve()) { openInfo(SettingsInfoScreen.HELP) }
                        ImasNavRow(title = L10n.Mypage.inboxTitle.resolve()) { openInfo(SettingsInfoScreen.INBOX) }
                        ImasNavRow(title = L10n.Mypage.aboutPrivacy.resolve()) { openInfo(SettingsInfoScreen.PRIVACY) }
                        ImasNavRow(title = L10n.Mypage.aboutTerms.resolve()) { openInfo(SettingsInfoScreen.TERMS) }
                        ImasNavRow(title = L10n.Mypage.aboutSupport.resolve()) { openInfo(SettingsInfoScreen.SUPPORT) }
                        ImasNavRow(title = L10n.Help.ossTitle.resolve()) { openInfo(SettingsInfoScreen.LICENSES) }
                        ImasNavRow(title = L10n.Help.aboutDonate.resolve()) {
                            context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse("https://ko-fi.com/fugaapp")))
                        }
                        ImasNavRow(title = L10n.Help.aboutRate.resolve()) {
                            val marketIntent = Intent(Intent.ACTION_VIEW, Uri.parse("market://details?id=${context.packageName}")).apply {
                                setPackage("com.android.vending")
                            }
                            try {
                                context.startActivity(marketIntent)
                            } catch (_: Exception) {
                                context.startActivity(
                                    Intent(
                                        Intent.ACTION_VIEW,
                                        Uri.parse("https://play.google.com/store/apps/details?id=${context.packageName}")
                                    )
                                )
                            }
                        }
                    }
                }

                // 開発者
                item { ImasListSection(L10n.Help.aboutDeveloper.resolve(), footer = L10n.Mypage.developerNote.resolve()) { DeveloperSection() } }
            }
        }
    }

@Composable
private fun SettingsInfoDialogs(infoScreen: SettingsInfoScreen?, onDismiss: () -> Unit, context: Context) {
    when (infoScreen) {
        SettingsInfoScreen.LANGUAGE -> ImasFullScreenDialog(onDismissRequest = { onDismiss() }) { LanguageSettingsScreen(onBack = { onDismiss() }) }
        SettingsInfoScreen.HELP -> ImasFullScreenDialog(onDismissRequest = { onDismiss() }) { HelpScreen(onBack = { onDismiss() }) }

        SettingsInfoScreen.INBOX -> ImasFullScreenDialog(onDismissRequest = { onDismiss() }) { InboxScreen(onBack = { onDismiss() }) }

        SettingsInfoScreen.SPOTIFY -> ImasFullScreenDialog(onDismissRequest = { onDismiss() }) { SpotifySettingsScreen(onBack = { onDismiss() }) }

        SettingsInfoScreen.CHATGPT -> ImasFullScreenDialog(onDismissRequest = { onDismiss() }) { ChatGptSettingsScreen(onBack = { onDismiss() }) }

        SettingsInfoScreen.BRAND_ROLES -> ImasFullScreenDialog(onDismissRequest = { onDismiss() }) { BrandRoleSettingsScreen(onBack = { onDismiss() }) }
        SettingsInfoScreen.VOTER_ATTRIBUTES -> ImasFullScreenDialog(onDismissRequest = { onDismiss() }) { VoterAttributesSettingsScreen(onBack = { onDismiss() }) }

        SettingsInfoScreen.PRIVACY -> ImasFullScreenDialog(onDismissRequest = { onDismiss() }) { PrivacyPolicyScreen(onBack = { onDismiss() }) }

        SettingsInfoScreen.TERMS -> ImasFullScreenDialog(onDismissRequest = { onDismiss() }) { TermsOfServiceScreen(onBack = { onDismiss() }) }

        SettingsInfoScreen.SUPPORT -> ImasFullScreenDialog(onDismissRequest = { onDismiss() }) {
            SupportScreen(
                onBack = { onDismiss() },
                onOpenGithubIssue = {
                    context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(GITHUB_ISSUE_URL)))
                }
            )
        }

        SettingsInfoScreen.LICENSES -> ImasFullScreenDialog(onDismissRequest = { onDismiss() }) { OssLicensesScreen(onBack = { onDismiss() }) }

        null -> {}
    }
}

@Composable
private fun DefaultBrandPicker(
    brands: List<com.fugaif.imaslivedb.data.model.Brand>,
    selectedBrandId: String,
    onBrandSelected: (String?) -> Unit
) {
    val selection = selectedBrandId.ifEmpty { null }
    ImasMenuRow(
        title = L10n.Mypage.settingsDefaultBrand.resolve(),
        icon = Icons.Filled.GridView,
        options = listOf(null) + brands.map { it.id },
        selection = selection,
        onSelect = onBrandSelected,
        label = { id -> id?.let { bid -> brands.firstOrNull { it.id == bid }?.shortName ?: bid } ?: L10n.Mypage.all.text() }
    )
}

/**
 * データ同期の状態表示と手動実行 (iOS `MyPageView.dataSyncSection` と対)。
 *
 * 起動時の同期は増分で、増分では**サーバー側で消えたレコードを落とせない**
 * (孤児掃除はフル実行でしか走らない)。表示がおかしくなったときにユーザー自身が
 * 取り直せる口が要る。FAQ の「同期に失敗する」は以前からこの導線を案内していたが、
 * Android には実物が無く行き止まりになっていた。
 */
@Composable
private fun DataSyncSection() {
    val context = LocalContext.current
    val engine = remember { AppModule.from(context).syncEngine }
    val state by engine.state.collectAsState()
    val syncing = state is CloudKitSyncEngine.SyncState.Syncing

    ImasRow(
        title = when (val s = state) {
            is CloudKitSyncEngine.SyncState.Idle -> L10n.Models.syncIdle.resolve()
            is CloudKitSyncEngine.SyncState.Syncing -> L10n.Mypage.syncRunning(step = s.step, total = s.total, name = s.label).resolve()
            is CloudKitSyncEngine.SyncState.Completed -> L10n.Mypage.syncDone(count = s.fetched).resolve()
            is CloudKitSyncEngine.SyncState.Error -> L10n.Models.reseedFailed(detail = s.message).resolve()
        },
        titleRole = ImasTextRole.ROW_LABEL,
        titleLineLimit = Int.MAX_VALUE,
        trailing = if (syncing) {
            ImasRowTrailing.Custom { CircularProgressIndicator(modifier = Modifier.size(16.dp), strokeWidth = 2.dp, color = DS.sys) }
        } else ImasRowTrailing.None
    )
    ImasActionRow(title = L10n.Mypage.syncIncremental.resolve(), icon = Icons.Filled.CloudSync, isLoading = syncing, onClick = { engine.requestSync() })
    ImasActionRow(title = L10n.Mypage.syncFull.resolve(), icon = Icons.Filled.CloudSync, isLoading = syncing, onClick = { engine.requestFullSync() })
}

/**
 * 書き手の @ID。決めていれば「次に変えられる日」を添えて変える画面へ、まだなら決める画面へ
 * (iOS `MyPageView.writerHandleRow`)。
 */
@Composable
internal fun WriterHandleRow(handle: String?) {
    val context = LocalContext.current
    val service = remember { AppModule.from(context).writerHandleService }
    var changeableAt by remember { mutableStateOf<String?>(null) }
    var editing by remember { mutableStateOf<com.fugaif.imaslivedb.ui.writer.WriterHandleMode?>(null) }
    var reloadKey by remember { mutableStateOf(0) }
    LaunchedEffect(reloadKey) { changeableAt = service.loadMine()?.changeableAt }
    val note = uniffi.imas_core.writerHandleChangeNote(changeableAt, System.currentTimeMillis() / 1000)
    ImasNavRow(
        title = if (handle == null) L10n.Songs.writerTitle.resolve() else L10n.Songs.writerTitleChange.resolve(),
        subtitle = if (handle == null) L10n.Mypage.profileHandleNote.resolve() else note.text,
        icon = Icons.Filled.AlternateEmail,
        value = handle?.let { "@$it" },
        subtitleLineLimit = 2,
        onClick = {
            editing = if (handle == null) {
                com.fugaif.imaslivedb.ui.writer.WriterHandleMode.Welcome
            } else {
                com.fugaif.imaslivedb.ui.writer.WriterHandleMode.Change(changeableAt)
            }
        }
    )
    editing?.let { mode ->
        com.fugaif.imaslivedb.ui.writer.WriterHandleSheet(mode) {
            editing = null
            reloadKey++
        }
    }
}

/**
 * 「自分」の画面 (iOS `MyPageView.mePage`)。頭は入場証 (画像・名前・@ID) と「プロフィールを編集」、
 * 続いて 公開の設定・アカウント、いちばん下に小さく削除。担当・P名刺は横メニューにあるので置かない。
 */
@Composable
private fun MePage(modifier: Modifier, accountViewModel: AccountViewModel, onOpenVoterAttributes: () -> Unit) {
    val authState by accountViewModel.authState.collectAsState()
    var editing by remember { mutableStateOf(false) }
    com.fugaif.imaslivedb.ui.designsystem.ImasPage(modifier = modifier) {
        if (authState.isSignedIn) {
            Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
                com.fugaif.imaslivedb.ui.designsystem.ImasPass(
                    leftImprint = "PRODUCER",
                    rightImprint = L10n.Mypage.accountSignedIn.resolve(),
                    // 表示名が空・メールの形なら @ID か「プロデューサー」(コア)。
                    title = uniffi.imas_core.userDisplayNameShown(authState.displayName, authState.writerHandle),
                    subtitle = authState.writerHandle?.let { "@$it" },
                    trailing = { ProfileAvatarButton(size = 60.dp) }
                )
                com.fugaif.imaslivedb.ui.designsystem.ImasCardList {
                    ImasNavRow(title = L10n.Mypage.profileEdit.resolve(), subtitle = L10n.Mypage.profileEditNote.resolve(), icon = Icons.Filled.Edit) {
                        accountViewModel.startEditingName()
                        editing = true
                    }
                }
            }
            com.fugaif.imaslivedb.ui.designsystem.ImasSection(L10n.Mypage.privacyTitle.resolve()) {
                com.fugaif.imaslivedb.ui.designsystem.ImasCardList {
                    AccountSection(AccountPart.PUBLIC, onOpenVoterAttributes, accountViewModel)
                }
            }
            com.fugaif.imaslivedb.ui.designsystem.ImasSection(L10n.Mypage.accountTitle.resolve()) {
                com.fugaif.imaslivedb.ui.designsystem.ImasCardList {
                    AccountSection(AccountPart.ACCOUNT, onOpenVoterAttributes, accountViewModel)
                    DiscordRoleRow()
                }
            }
            AccountSection(AccountPart.DELETE, onOpenVoterAttributes, accountViewModel)
        } else {
            com.fugaif.imaslivedb.ui.designsystem.ImasCard {
                AccountSection(AccountPart.ACCOUNT, onOpenVoterAttributes, accountViewModel)
            }
        }
    }
    if (editing) ProfileEditDialog(accountViewModel) { editing = false }
}

/** 「自分」の画面のどの区画か (iOS `MyPageView.accountSection` の 3 つの区画)。 */
internal enum class AccountPart { PUBLIC, ACCOUNT, DELETE }

/**
 * 「自分」の区画の中身。PUBLIC = 公開の設定 (奥付・投票の属性・書き手のページ)、
 * ACCOUNT = ログイン方法・ログアウト (未ログインならログインの案内)、DELETE = いちばん下の小さな「アカウントを削除」。
 */
@Composable
private fun AccountSection(part: AccountPart, onOpenVoterAttributes: () -> Unit, viewModel: AccountViewModel = viewModel()) {
    val context = LocalContext.current
    val authState by viewModel.authState.collectAsState()
    val state by viewModel.uiState.collectAsState()
    // サインインは Credential Manager がこの画面の上にアカウント選択を出すので、画面のスコープで行う。
    val scope = rememberCoroutineScope()
    val authService = remember { AppModule.from(context).authService }
    val uriHandler = androidx.compose.ui.platform.LocalUriHandler.current

    var showDeleteConfirm by remember { mutableStateOf(false) }
    val feedbackService = remember { AppModule.from(context).contributionFeedbackService }
    var isSavingCredit by remember { mutableStateOf(false) }
    var creditError by remember { mutableStateOf<String?>(null) }

    when {
        part == AccountPart.PUBLIC && authState.isSignedIn -> {
            // 奥付の掲載。サーバが受け付けた値で表示を確定する (失敗したら元のまま)。
            ImasToggleRow(
                title = L10n.Mypage.privacyCredit.resolve(),
                subtitle = L10n.Mypage.privacyCreditNote.resolve(),
                isOn = authState.creditOptIn,
                enabled = !isSavingCredit,
                onCheckedChange = { isOn ->
                    isSavingCredit = true
                    scope.launch {
                        try {
                            feedbackService.setCreditOptIn(isOn)
                        } catch (e: Exception) {
                            creditError = e.message ?: L10n.Mypage.privacyFailed.text()
                        } finally {
                            isSavingCredit = false
                        }
                    }
                }
            )
            ImasErrorAlert(creditError, onDismiss = { creditError = null }, title = L10n.Mypage.privacyFailed.resolve())
            ImasNavRow(
                title = L10n.Mypage.privacyVoter.resolve(),
                subtitle = L10n.Mypage.privacyVoterNote.resolve(),
                showsChevron = false,
                onClick = onOpenVoterAttributes
            )
            authState.writerHandle?.let { handle ->
                ImasNavRow(title = L10n.Mypage.privacyWriterPage.resolve(), subtitle = L10n.Mypage.privacyWriterPageNote.resolve()) {
                    runCatching { uriHandler.openUri(uniffi.imas_core.writerHandlePageUrl(handle)) }
                }
            }
        }
        part == AccountPart.ACCOUNT && authState.isSignedIn -> {
            // Android のログインは Google だけ。ログアウトは普通の行 (赤くしない)。
            ImasValueRow(key = L10n.Mypage.accountMethod.resolve(), value = "Google")
            ImasNavRow(
                title = L10n.Mypage.accountLogout.resolve(),
                showsChevron = false,
                onClick = viewModel::signOut
            )
        }
        part == AccountPart.ACCOUNT -> {
            Column(
                Modifier.fillMaxWidth().padding(horizontal = DS.Space.rowH, vertical = DS.Space.gapLoose),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(DS.Space.gap)
            ) {
                com.fugaif.imaslivedb.ui.designsystem.ImasMeAvatar(monogram = null, size = 60.dp)
                Text(
                    L10n.Mypage.accountSignInVoteNote.resolve(),
                    style = ImasTextRole.NOTE.style,
                    color = ImasTextRole.NOTE.color,
                    textAlign = androidx.compose.ui.text.style.TextAlign.Center
                )
                ImasButton(
                    title = L10n.Mypage.accountSignInGoogle.resolve(),
                    onClick = { scope.launch { authService.signInWithFeedback(context) } },
                    role = ImasButtonRole.PRIMARY,
                    size = ImasButtonSize.LARGE,
                    fillsWidth = true
                )
            }
        }
        part == AccountPart.DELETE -> {
            // いちばん下に離して小さく。
            Text(
                if (state.isDeleting) L10n.Mypage.deleteAccountRunning.resolve() else L10n.Mypage.deleteAccountOpen.resolve(),
                style = ImasTextRole.NOTE.style.copy(textDecoration = androidx.compose.ui.text.style.TextDecoration.Underline),
                color = ImasTextRole.NOTE.color,
                textAlign = androidx.compose.ui.text.style.TextAlign.Center,
                modifier = Modifier
                    .fillMaxWidth()
                    .imasPress(onClick = { if (!state.isDeleting) showDeleteConfirm = true })
                    .padding(vertical = DS.Space.gapLoose)
            )
            if (showDeleteConfirm) {
                AlertDialog(
                    onDismissRequest = { showDeleteConfirm = false },
                    title = { Text(L10n.Mypage.deleteAccountTitle.resolve()) },
                    text = { Text(L10n.Mypage.deleteAccountMessageVote.resolve()) },
                    confirmButton = {
                        TextButton(onClick = {
                            showDeleteConfirm = false
                            viewModel.deleteAccount()
                        }) { Text(L10n.Mypage.deleteAccountConfirm.resolve(), color = DS.danger) }
                    },
                    dismissButton = { TextButton(onClick = { showDeleteConfirm = false }) { Text(L10n.Common.actionCancel.resolve()) } }
                )
            }
            state.deleteError?.let { message ->
                AlertDialog(
                    onDismissRequest = viewModel::dismissDeleteError,
                    title = { Text(L10n.Mypage.deleteAccountFailed.resolve()) },
                    text = { Text(message) },
                    confirmButton = { TextButton(onClick = viewModel::dismissDeleteError) { Text("OK") } }
                )
            }
        }
        else -> Unit
    }
}

// =============================================================================
// キャラクター画像の一括インポート (iOS MyPageView.imageImportSection と対)
// 取り込んだ画像は端末内 (filesDir) にだけ置く。サーバにも CloudKit にも送らない。
// =============================================================================

@Composable
private fun ImageImportSection(viewModel: ImageImportViewModel = viewModel()) {
    val state by viewModel.state.collectAsState()

    var urlTarget by remember { mutableStateOf<ImageImportTarget?>(null) }
    var urlText by remember { mutableStateOf("") }
    var showClearConfirm by remember { mutableStateOf(false) }
    // SAF は起動時に保存先を決めるので、「どの型紙を書くか」は launch 前に控えておく。
    var templateTarget by remember { mutableStateOf(ImageImportTarget.IDOL) }

    val saveTemplateLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.CreateDocument("application/json")
    ) { uri ->
        if (uri != null) viewModel.saveTemplate(templateTarget, uri)
    }

    ImageImportTarget.entries.forEach { target ->
        ImasActionRow(
            title = L10n.Mypage.imageImportImportTarget(target = target.label).resolve(),
            icon = Icons.Filled.PhotoLibrary,
            isLoading = state.isImporting,
            onClick = { urlTarget = target; urlText = target.defaultSourceUrl },
            secondaryLabel = L10n.Mypage.imageImportTemplate.resolve(),
            onSecondaryClick = {
                templateTarget = target
                saveTemplateLauncher.launch(target.templateFileName)
            }
        )
    }

    EventBannerImportRows(viewModel)

    if (state.isImporting) {
        Box(Modifier.fillMaxWidth().padding(horizontal = DS.Space.rowH, vertical = DS.Space.gap)) {
            androidx.compose.material3.LinearProgressIndicator(
                progress = { state.progress },
                modifier = Modifier.fillMaxWidth()
            )
        }
    }
    if (state.statusMessage.isNotEmpty()) {
        Box(Modifier.padding(horizontal = DS.Space.rowH, vertical = DS.Space.gapTight)) {
            Text(state.statusMessage, style = ImasTextRole.NOTE.style, color = ImasTextRole.NOTE.color)
        }
    }
    // 失敗内訳は「名前が DB に無い」等ユーザーが型紙を直せる情報なので、件数だけでなく中身も出す。
    if (state.failures.isNotEmpty()) {
        Column(Modifier.padding(horizontal = DS.Space.rowH, vertical = DS.Space.gapTight)) {
            Text(
                L10n.Mypage.imageImportFailures(count = state.failures.size).resolve(),
                style = ImasType.text(12.sp, androidx.compose.ui.text.font.FontWeight.SemiBold),
                color = DS.warning
            )
            state.failures.take(MAX_SHOWN_FAILURES).forEach { failure ->
                Text("${failure.key}: ${failure.reason}", style = ImasTextRole.META.style, color = ImasTextRole.META.color)
            }
            if (state.failures.size > MAX_SHOWN_FAILURES) {
                Text(L10n.Mypage.imageImportMoreFailures(count = state.failures.size - MAX_SHOWN_FAILURES).resolve(), style = ImasTextRole.META.style, color = ImasTextRole.META.color)
            }
        }
    }

    ImasActionRow(
        title = L10n.Mypage.imageImportClearAll.resolve(),
        kind = ImasActionRowKind.DESTRUCTIVE,
        isLoading = state.isImporting,
        onClick = { showClearConfirm = true }
    )

    urlTarget?.let { target ->
        AlertDialog(
            onDismissRequest = { urlTarget = null },
            title = { Text(L10n.Mypage.imageImportImportTargetTitle(target = target.label).resolve()) },
            text = {
                Column {
                    Text(
                        L10n.Mypage.imageImportUrlMessage.resolve(),
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                    OutlinedTextField(
                        value = urlText,
                        onValueChange = { urlText = it },
                        label = { Text(L10n.Mypage.imageImportUrl.resolve()) },
                        singleLine = true,
                        modifier = Modifier.fillMaxWidth().padding(top = DS.Space.gap)
                    )
                }
            },
            confirmButton = {
                TextButton(
                    onClick = {
                        viewModel.import(target, urlText)
                        urlTarget = null
                    },
                    enabled = urlText.isNotBlank()
                ) { Text(L10n.Mypage.imageImportAction.resolve()) }
            },
            dismissButton = { TextButton(onClick = { urlTarget = null }) { Text(L10n.Common.actionCancel.resolve()) } }
        )
    }

    if (showClearConfirm) {
        AlertDialog(
            onDismissRequest = { showClearConfirm = false },
            title = { Text(L10n.Mypage.imageImportClearAll.resolve()) },
            text = { Text(L10n.Mypage.imageImportClearAllMessage.resolve()) },
            confirmButton = {
                TextButton(onClick = {
                    showClearConfirm = false
                    viewModel.clearAll()
                }) { Text(L10n.Design.delete.resolve(), color = DS.danger) }
            },
            dismissButton = { TextButton(onClick = { showClearConfirm = false }) { Text(L10n.Common.actionCancel.resolve()) } }
        )
    }
}

/**
 * ライブのバナーの取り込み (iOS MyPageView の「ライブのバナーを読み込む」と対)。
 * URL を覚えておき、アプリを開いたときに 1 日 1 回読み直して新しいライブの分を足す。
 */
@Composable
private fun EventBannerImportRows(viewModel: ImageImportViewModel) {
    val banner by viewModel.bannerState.collectAsState()
    var showDialog by remember { mutableStateOf(false) }

    ImasActionRow(
        title = L10n.Mypage.bannerOpen.resolve(),
        icon = Icons.Filled.PhotoLibrary,
        isLoading = banner.isSyncing,
        onClick = { showDialog = true }
    )
    if (banner.sourceUrl.isNotEmpty()) {
        Column(Modifier.padding(horizontal = DS.Space.rowH, vertical = DS.Space.gapTight)) {
            Text(bannerStatusLine(banner), style = ImasTextRole.NOTE.style, color = ImasTextRole.NOTE.color)
            Text(
                L10n.Mypage.bannerNote.resolve(),
                style = ImasTextRole.META.style,
                color = ImasTextRole.META.color
            )
        }
    }
    if (showDialog) {
        ImasTextInputDialog(
            title = L10n.Mypage.bannerTitle.resolve(),
            confirmLabel = L10n.Mypage.bannerLoad.resolve(),
            onDismiss = { showDialog = false },
            onConfirm = {
                showDialog = false
                viewModel.setBannerSource(it)
            },
            initialValue = com.fugaif.imaslivedb.data.image.EventBannerStore.inputUrl(banner.sourceUrl),
            label = L10n.Mypage.imageImportUrl.resolve()
        )
    }
}

/** 「180 件・12/21 9:12 に読み込み」。読み込み中や失敗のときはその知らせ。 */
private fun bannerStatusLine(banner: com.fugaif.imaslivedb.data.image.EventBannerStore.State): String {
    if (banner.isSyncing) return L10n.Mypage.bannerLoading.text()
    val parts = mutableListOf(banner.statusMessage.ifEmpty { L10n.Mypage.bannerCount(count = banner.entries.size).text() })
    if (banner.lastSyncAtMillis > 0) {
        val text = java.text.SimpleDateFormat("M/d H:mm", java.util.Locale.JAPAN)
            .format(java.util.Date(banner.lastSyncAtMillis))
        parts += L10n.Mypage.bannerLoadedAt(time = text).text()
    }
    return parts.joinToString("・")
}

/** 失敗内訳を設定画面に直接並べる上限 (これ以上は「ほか N 件」に畳む)。 */
private const val MAX_SHOWN_FAILURES = 20

@Composable
private fun CreditText(text: String) {
    Text(text = text, style = ImasTextRole.NOTE.style, color = ImasTextRole.NOTE.color)
}

@Composable
private fun CreditSource(label: String, source: String) = CreditText("$label: $source")

/**
 * 引き継ぎコード (サーバー経由) + ファイルエクスポート/インポート (SAF) の両方でお気に入り/担当/
 * 投票履歴をバックアップ/復元する。iOS `MyPageView.backupSection` の Android 移植。
 * 復元は常に非破壊マージ (ローカルの既存データを上書き・削除しない)。
 */
@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun BackupSection(viewModel: BackupViewModel = viewModel()) {
    val context = LocalContext.current
    val state by viewModel.uiState.collectAsState()

    var restoreDeviceId by remember { mutableStateOf(false) }

    val exportLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.CreateDocument("application/json")
    ) { uri ->
        if (uri != null) viewModel.exportTo(uri)
    }

    val importLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.OpenDocument()
    ) { uri ->
        if (uri != null) viewModel.importFrom(uri, restoreDeviceId)
    }

    // 引き継ぎコード発行
    ImasActionRow(
        title = if (state.isCreatingCode) L10n.Mypage.backupCreatingCode.resolve() else L10n.Mypage.backupCreateCode.resolve(),
        icon = Icons.Filled.FileUpload,
        isLoading = state.isCreatingCode,
        onClick = { viewModel.createTransferCode() }
    )

    state.transferCode?.let { result ->
        val clipboardManager = remember(context) {
            context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
        }
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = DS.Space.rowH, vertical = DS.Space.gap)
                .combinedClickable(
                    onClick = {},
                    onLongClick = {
                        clipboardManager.setPrimaryClip(ClipData.newPlainText("transfer_code", result.code))
                    }
                ),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(DS.Space.gapTight)
        ) {
            Text(result.code, style = ImasType.heading(28.sp, androidx.compose.ui.text.font.FontWeight.Bold), color = DS.ink)
            Text(
                L10n.Mypage.backupCodeNote.resolve(),
                style = ImasTextRole.NOTE.style,
                color = ImasTextRole.NOTE.color,
                textAlign = androidx.compose.ui.text.style.TextAlign.Center
            )
        }
    }

    // 引き継ぎコードで復元
    Column(Modifier.fillMaxWidth().padding(horizontal = DS.Space.rowH, vertical = DS.Space.gap)) {
        OutlinedTextField(
            value = state.codeInput,
            onValueChange = viewModel::setCodeInput,
            singleLine = true,
            label = { Text(L10n.Mypage.backupCode.resolve()) },
            modifier = Modifier.fillMaxWidth()
        )
        ImasButton(
            title = if (state.isRestoringCode) L10n.Mypage.backupRestoring.resolve() else L10n.Mypage.backupRestoreCode.resolve(),
            onClick = { viewModel.restoreFromTransferCode(restoreDeviceId) },
            role = ImasButtonRole.SECONDARY,
            isLoading = state.isRestoringCode,
            enabled = !state.isRestoringCode && state.codeInput.isNotBlank(),
            fillsWidth = true,
            modifier = Modifier.padding(top = DS.Space.gap)
        )
    }

    // ファイルエクスポート/インポート
    ImasActionRow(
        title = if (state.isExporting) L10n.Mypage.backupExporting.resolve() else L10n.Mypage.backupSaveFile.resolve(),
        icon = Icons.Filled.Backup,
        isLoading = state.isExporting,
        onClick = { exportLauncher.launch("imas-live-backup.json") }
    )
    ImasActionRow(
        title = if (state.isImportingFile) L10n.Mypage.loading.resolve() else L10n.Mypage.backupRestoreFile.resolve(),
        icon = Icons.Filled.FileDownload,
        isLoading = state.isImportingFile,
        onClick = { importLauncher.launch(arrayOf("application/json", "text/plain", "*/*")) }
    )

    ImasToggleRow(
        title = L10n.Mypage.backupRestoreDeviceIdOff.resolve(),
        isOn = restoreDeviceId,
        onCheckedChange = { restoreDeviceId = it }
    )

    state.transferError?.let { message ->
        AlertDialog(
            onDismissRequest = viewModel::dismissTransferError,
            title = { Text(L10n.Mypage.backupIssueFailed.resolve()) },
            text = { Text(message) },
            confirmButton = { TextButton(onClick = viewModel::dismissTransferError) { Text("OK") } }
        )
    }

    state.importSummary?.let { summary ->
        AlertDialog(
            onDismissRequest = viewModel::dismissImportResult,
            title = { Text(L10n.Mypage.backupRestoreDone.resolve()) },
            text = { Text(summary) },
            confirmButton = { TextButton(onClick = viewModel::dismissImportResult) { Text("OK") } }
        )
    }

    state.importError?.let { message ->
        AlertDialog(
            onDismissRequest = viewModel::dismissImportError,
            title = { Text(L10n.Mypage.backupRestoreFailed.resolve()) },
            text = { Text(message) },
            confirmButton = { TextButton(onClick = viewModel::dismissImportError) { Text("OK") } }
        )
    }
}

/**
 * 通知の許可状態と 4 種類のトグル。iOS `MyPageView.notificationSection` の移植。
 *
 * 保存キー (notif_oshi_birthday など) は iOS と同じ。トグルを触るたびに全再スケジュール
 * するのも iOS と同じで、差分更新はしない (組み立てが安いので、状態を持たない方が確実)。
 */
@Composable
private fun NotificationSection() {
    val context = LocalContext.current
    // 組み直しはアプリのスコープで行う (画面を離れても途中で止まらない)。
    val scope = remember { AppModule.from(context).appScope }
    val prefs = remember { NotificationPrefs(context) }

    var enabled by remember { mutableStateOf(NotificationScheduler.areNotificationsEnabled(context)) }
    var permissionDenied by remember { mutableStateOf(false) }

    // システムの通知設定で切られた/許可された場合、この画面に戻ってきた時点で表示を合わせる。
    // (アプリ内トグルだけ ON に見えて通知が来ない、という状態を作らないため)
    val lifecycleOwner = LocalLifecycleOwner.current
    DisposableEffect(lifecycleOwner) {
        val observer = LifecycleEventObserver { _, event ->
            if (event == Lifecycle.Event.ON_RESUME) {
                enabled = NotificationScheduler.areNotificationsEnabled(context)
                if (enabled) permissionDenied = false
            }
        }
        lifecycleOwner.lifecycle.addObserver(observer)
        onDispose { lifecycleOwner.lifecycle.removeObserver(observer) }
    }

    val permissionLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.RequestPermission()
    ) { granted ->
        enabled = granted && NotificationScheduler.areNotificationsEnabled(context)
        permissionDenied = !enabled
        if (enabled) scope.launch { NotificationScheduler.rescheduleAll(context.applicationContext) }
    }

    if (!enabled) {
        ImasActionRow(
            title = L10n.Mypage.notificationAllow.resolve(),
            icon = Icons.Filled.NotificationsActive,
            onClick = {
                // Android 13+ はランタイム権限のダイアログ。ただし 2 回拒否済みだと
                // ダイアログが出ずに即 denied で返るので、その場合は下の導線に切り替える。
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    permissionLauncher.launch(Manifest.permission.POST_NOTIFICATIONS)
                } else {
                    // 12 以下に POST_NOTIFICATIONS は無い。切られている = システム設定側なので直接飛ばす。
                    context.startActivity(appNotificationSettingsIntent(context))
                }
            }
        )
        if (permissionDenied) {
            Box(Modifier.padding(horizontal = DS.Space.rowH, vertical = DS.Space.gap)) {
                Text(L10n.Mypage.notificationDeniedSystem.resolve(), style = ImasTextRole.NOTE.style, color = DS.warning)
            }
            ImasNavRow(title = L10n.Mypage.notificationOpenSystem.resolve()) {
                context.startActivity(appNotificationSettingsIntent(context))
            }
        }
        return
    }

    NotificationToggleRow(L10n.Mypage.notificationBirthday.resolve(), prefs, NotificationCategory.OSHI_BIRTHDAY, scope)
    NotificationToggleRow(L10n.Mypage.notificationLiveWeek.resolve(), prefs, NotificationCategory.LIVE_WEEK, scope)
    NotificationToggleRow(L10n.Mypage.notificationTicket.resolve(), prefs, NotificationCategory.TICKET, scope)
    NotificationToggleRow(L10n.Mypage.notificationMonday.resolve(), prefs, NotificationCategory.MONDAY, scope)
    ImasNote(L10n.Mypage.notificationNote.resolve())
}

@Composable
private fun NotificationToggleRow(
    label: String,
    prefs: NotificationPrefs,
    category: NotificationCategory,
    scope: kotlinx.coroutines.CoroutineScope
) {
    val context = LocalContext.current
    var checked by remember(category) { mutableStateOf(prefs.isEnabled(category)) }
    ImasToggleRow(
        title = label,
        isOn = checked,
        onCheckedChange = { value ->
            checked = value
            prefs.setEnabled(category, value)
            // 設定を変えたら即座に予定表を作り直す (iOS の onChange と同じ)。
            // OFF にしたときは、予定表を作れなくても予約を消す (OFF にした通知を鳴らさない)。
            val reason = if (value) {
                NotificationScheduler.RescheduleReason.REFRESH
            } else {
                NotificationScheduler.RescheduleReason.SETTING_TURNED_OFF
            }
            scope.launch { NotificationScheduler.rescheduleAll(context.applicationContext, reason) }
        }
    )
}

/** このアプリの通知設定画面。チャンネル単位の音量・重要度もここから触れる。 */
private fun appNotificationSettingsIntent(context: Context): Intent =
    Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
        .putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)

// =============================================================================
// アプリヘッダ / 表示 / 披露回収 / テーマ / 開発者
// iOS `MyPageView` の generalSettingsSection・collectionSettingsSection・themeSection
// および About 節の移植。設定値の保存先は AppPreferences (iOS の @AppStorage と同じキー)。
// =============================================================================

/** アプリアイコン + 名前 + バージョン (ビルド番号つき)。 */
@Composable
private fun AppHeader() {
    val context = LocalContext.current
    val info = remember {
        runCatching { context.packageManager.getPackageInfo(context.packageName, 0) }.getOrNull()
    }
    val versionName = info?.versionName ?: "-"
    // ビルド番号は不具合報告の突き合わせに要る。longVersionCode は API 28 から。
    val versionCode = info?.let {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) it.longVersionCode else @Suppress("DEPRECATION") it.versionCode.toLong()
    }

    Row(
        modifier = Modifier.fillMaxWidth().padding(horizontal = DS.Space.screen, vertical = DS.Space.gapLoose),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(DS.Space.gapLoose)
    ) {
        // アダプティブアイコン (XML) なので painterResource ではなく Coil で描く。
        AsyncImage(
            model = com.fugaif.imaslivedb.R.mipmap.ic_launcher,
            contentDescription = null,
            modifier = Modifier.size(56.dp).clip(RoundedCornerShape(DS.rAppIcon))
        )
        Column {
            Text(L10n.AppShell.appName.resolve(), style = ImasTextRole.CARD_TITLE.style, color = ImasTextRole.CARD_TITLE.color)
            Text(
                if (versionCode != null) L10n.Mypage.aboutVersionBuild(version = versionName, build = versionCode.toString()).resolve() else L10n.Mypage.aboutVersionName(version = versionName).resolve(),
                style = ImasTextRole.META.style,
                color = ImasTextRole.META.color
            )
        }
    }
}

/** 歌唱者の表示サンプル (実データの 1 人)。設定を切り替えた見え方をその場で見せる。 */
private val performerNameSample = PerformerRow(
    id = "sample",
    name = "下田麻美",
    idolColor = null,
    idolName = "双海亜美",
    idolId = null
)

/** 文字サイズ・歌唱者の名前・ライブ名の省略。どれも変更が即座にアプリ全体へ効く。 */
@Composable
private fun DisplaySettingsSection() {
    Column(
        Modifier.fillMaxWidth().padding(horizontal = DS.Space.rowH, vertical = DS.Space.gapTight),
        verticalArrangement = Arrangement.spacedBy(DS.Space.gap)
    ) {
        Text(L10n.Mypage.textSizeTitle.resolve(), style = ImasTextRole.ROW_LABEL.style, color = ImasTextRole.ROW_LABEL.color)
        ImasSegmented(
            labels = AppPreferences.textScaleLabels,
            // 保存値が選択肢に無い (将来値を足した/減らした) 場合は「中」に倒す。
            selection = AppPreferences.textScaleOptions.indexOf(AppPreferences.textScale)
                .takeIf { it >= 0 } ?: AppPreferences.textScaleOptions.indexOf(1.0f),
            onSelect = { AppPreferences.setTextScale(AppPreferences.textScaleOptions[it]) },
            modifier = Modifier.fillMaxWidth()
        )
        // プレビュー: この設定画面の文字自体も倍率が効くので、実データ風の文字で
        // 「一覧がどう見えるか」を確かめられるようにする。
        Column(verticalArrangement = Arrangement.spacedBy(DS.Space.gapTight), modifier = Modifier.padding(top = DS.Space.gapTight)) {
            Text(L10n.Mypage.textSizePreview.resolve(), style = ImasTextRole.ROW_SUBTITLE.style, color = ImasTextRole.ROW_SUBTITLE.color)
            Text("Timeless Shooting Star", style = ImasTextRole.ROW_TITLE.style, color = ImasTextRole.ROW_TITLE.color)
            Text(L10n.Mypage.textSizeSample.resolve(), style = ImasTextRole.ROW_SUBTITLE.style, color = ImasTextRole.ROW_SUBTITLE.color)
        }
        Text(L10n.Mypage.textSizeNote.resolve(), style = ImasTextRole.NOTE.style, color = ImasTextRole.NOTE.color)
    }

    Column(
        Modifier.fillMaxWidth().padding(horizontal = DS.Space.rowH, vertical = DS.Space.gapTight),
        verticalArrangement = Arrangement.spacedBy(DS.Space.gap)
    ) {
        Text(L10n.Mypage.settingsPerformerName.resolve(), style = ImasTextRole.ROW_LABEL.style, color = ImasTextRole.ROW_LABEL.color)
        // 選択肢はコアが出す (順も文言もアプリ 1 本)。
        val options = PerformerNamePref.options
        ImasSegmented(
            labels = options.map { it.label },
            selection = options.indexOfFirst { it.raw == AppPreferences.performerNameRaw }
                .takeIf { it >= 0 } ?: 0,
            onSelect = { AppPreferences.setPerformerNameRaw(options[it].raw) },
            modifier = Modifier.fillMaxWidth()
        )
        // 設定値で見え方が変わるサンプル。声優ライブの 1 人分をそのまま出す。
        Text(
            performerNameSample.displayName(AppPreferences.performerName, isCharacterLive = false).joined(),
            style = ImasTextRole.META.style,
            color = ImasTextRole.META.color
        )
    }

    ImasToggleRow(
        title = L10n.Mypage.settingsBannerCards.resolve(),
        subtitle = L10n.Mypage.settingsBannerCardsNote.resolve(),
        subtitleLineLimit = 2,
        isOn = AppPreferences.eventBannerCards,
        onCheckedChange = { AppPreferences.setEventBannerCards(it) }
    )

    ImasToggleRow(
        title = L10n.Mypage.settingsShortEventName.resolve(),
        isOn = AppPreferences.abbreviateEventNames,
        onCheckedChange = { AppPreferences.setAbbreviateEventNames(it) }
    )
    // 設定値で見え方が変わるサンプル。ON なら作品名プレフィックスを省く。
    Box(Modifier.padding(horizontal = DS.Space.rowH, vertical = DS.Space.gapTight)) {
        Text(
            AppPreferences.eventDisplayName("THE IDOLM@STER SHINY COLORS 3rdLIVE TOUR"),
            style = ImasTextRole.META.style,
            color = ImasTextRole.META.color
        )
    }
}

/** 回収の対象に配信参加を含めるか。切り替えると次の集計から新しい条件で数え直される。 */
@Composable
private fun CollectionSettingsSection() {
    val context = LocalContext.current
    ImasToggleRow(
        title = L10n.Mypage.collectionIncludeStream.resolve(),
        isOn = AppPreferences.includeStreamInCollection,
        onCheckedChange = { AppPreferences.setIncludeStreamInCollection(context, it) }
    )
}

/** 担当のイメージカラーをアプリ全体のアクセントにする設定。 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun OshiThemeSection(viewModel: SettingsViewModel, state: SettingsUiState) {
    ImasToggleRow(
        title = L10n.Mypage.themeUseOshi.resolve(),
        icon = Icons.Filled.Palette,
        isOn = AppPreferences.useOshiColor,
        onCheckedChange = {
            AppPreferences.setUseOshiColor(it)
            // ON にした直後は担当が 1 人も選ばれていないことがある。解決はコアに任せる。
            viewModel.syncOshiTheme()
        }
    )

    if (AppPreferences.useOshiColor) {
        if (state.pickIdols.isEmpty()) {
            ImasNote(L10n.Mypage.themeNoOshiSpaced.resolve())
        } else {
            val selected = state.pickIdols.find { it.id == AppPreferences.oshiIdolId }
            ImasMenuRow(
                title = L10n.Mypage.themePick.resolve(),
                options = state.pickIdols,
                selection = selected ?: state.pickIdols.first(),
                onSelect = {
                    AppPreferences.setOshiIdolId(it.id)
                    viewModel.syncOshiTheme()
                },
                label = { it.name },
                optionSeed = { it.color }
            )
        }
    }
}

/** 開発者と、その公開リポジトリへの導線。 */
@Composable
private fun DeveloperSection() {
    val context = LocalContext.current
    ImasValueRow(key = L10n.Mypage.developerLabel.resolve(), value = "fuga-if")
    ImasNavRow(title = "GitHub (fuga-if)") {
        context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse("https://github.com/fuga-if")))
    }
}

/**
 * 習熟度の段階。段数とラベルを決める。
 *
 * **保存されているのは序数だけ**なので、ラベルを書き換えても記録には触らない。
 * 段を減らしたときだけ、その段にいた曲が 1 つ下へ寄る (規則は共有コアの
 * `remapMasteryLevel`)。iOS `MasteryScaleSettingsView` の移植。
 */
@Composable
private fun MasteryScaleSection() {
    val context = LocalContext.current
    val appScope = remember { AppModule.from(context).appScope }
    val marks = remember { AppModule.from(context).userMarkRepository }
    var labels by remember { mutableStateOf(AppPreferences.masteryScale.labels) }
    // 段を減らして曲が動くときだけ、確認を出すために持つ (適用前の段階と動く曲数)。
    var pendingShrink by remember { mutableStateOf<Pair<List<String>, Int>?>(null) }

    // 段階を適用する。減らすときは先に記録を寄せてから段階を差し替える
    // (寄せ先の規則と書き込みはリポジトリ、ここは順序だけ)。
    fun commit(next: List<String>) {
        val oldSteps = AppPreferences.masteryScale.steps
        val newSteps = next.size.coerceIn(1, 8).toUByte()
        labels = next
        appScope.launch {
            marks.remapMastery(oldSteps, newSteps)
            AppPreferences.setMasteryLabels(next)
            marks.masterySteps = AppPreferences.masteryScale.steps
        }
    }

    // 減らすなら何曲動くかを数え、動くなら確認へ。動かないなら即適用 (iOS `shrinkWarning` と同じ)。
    fun request(next: List<String>) {
        val newSteps = next.size.coerceIn(1, 8).toUByte()
        if (newSteps >= AppPreferences.masteryScale.steps) { commit(next); return }
        appScope.launch {
            val moving = marks.masteryCountAbove(newSteps)
            if (moving > 0) pendingShrink = next to moving else commit(next)
        }
    }

    pendingShrink?.let { (next, moving) ->
        val dest = next.getOrNull(next.size.coerceIn(1, 8) - 1) ?: L10n.Mastery.scaleTop.resolve()
        ImasConfirmDestructive(
            title = L10n.Mypage.masteryShrinkTitle.resolve(),
            isPresented = true,
            onDismiss = { pendingShrink = null },
            onConfirm = { commit(next) },
            actionTitle = L10n.Mastery.scaleApply.resolve(),
            message = L10n.Mastery.scaleShrinkWarning(count = moving, level = dest).resolve(),
        )
    }

    Column(
        modifier = Modifier.fillMaxWidth().padding(horizontal = DS.Space.rowH, vertical = DS.Space.gap),
        verticalArrangement = Arrangement.spacedBy(DS.Space.gap)
    ) {
        Row(horizontalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
            MasteryScale.presets.forEach { (name, preset) ->
                ImasFilterChip(name, labels == preset.labels, { request(preset.labels) })
            }
        }
        labels.forEachIndexed { index, label ->
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(DS.Space.rowGap)
            ) {
                Box(
                    Modifier.size(14.dp).clip(androidx.compose.foundation.shape.RoundedCornerShape(DS.rTag))
                        .background(
                            MasteryPalette.fill((index + 1).toUByte(), labels.size.toUByte())
                        )
                )
                OutlinedTextField(
                    value = label,
                    onValueChange = { v ->
                        labels = labels.toMutableList().also { it[index] = v }
                    },
                    singleLine = true,
                    modifier = Modifier.weight(1f),
                )
                // 削除できるのは**最上段だけ**。真ん中を抜くと序数の意味がずれて、
                // 寄せ先の規則 (上限で丸める) と噛み合わなくなる。
                if (index == labels.lastIndex && labels.size > 1) {
                    TextButton(onClick = {
                        request(labels.dropLast(1))
                    }) { Text(L10n.Design.delete.resolve()) }
                }
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(DS.Space.gap)) {
            if (labels.size < 8) {
                TextButton(onClick = { labels = labels + "" }) { Text(L10n.Mastery.scaleAdd.resolve()) }
            }
            Box(Modifier.weight(1f))
            TextButton(
                onClick = { request(labels.map { it.trim() }) },
                enabled = labels.all { it.isNotBlank() } &&
                    labels.map { it.trim() }.toSet().size == labels.size &&
                    labels != AppPreferences.masteryScale.labels,
            ) { Text(L10n.Mastery.scaleApply.resolve()) }
        }
    }
}
