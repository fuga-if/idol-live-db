import com.android.build.api.variant.HasHostTestsBuilder
import com.android.build.api.variant.HostTestBuilder
import java.util.Properties
import javax.inject.Inject

plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.android)
    alias(libs.plugins.kotlin.compose)
    alias(libs.plugins.ksp)
}

// CloudKit public read 用 API token は local.properties (git管理外) / 環境変数から注入する。
// 未設定でもアプリは起動する: 初回は db/master.sql から生成した seed DB を投入するので
// (generate<Variant>SeedDb タスク + SeedImporter)、コントリビューターは token 無しで完動できる。
// token は「リリース版で CloudKit から最新差分を取る」ためだけに使う (未設定なら同期スキップ)。
// MusicKit for Android の AAR (app/libs/*.aar) があるときだけ src/withSdk を入れる。
// AAR は Apple Developer から各自が落とす再配布不可の配布物で git に入れない (*.aar は .gitignore 済み)。
// 無いビルド (CI・コントリビューター) では Apple Music の再生だけが無効になる
// (player/MusicKitBridge.createOrNull が null を返す)。イントロドンの Android 版と同じ作り。
val musicKitAars = fileTree("libs") { include("*.aar") }
val hasMusicKit = !musicKitAars.isEmpty

val localProps = Properties().apply {
    val f = rootProject.file("local.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}
val cloudKitApiToken: String =
    localProps.getProperty("cloudkit.api.token") ?: System.getenv("CLOUDKIT_API_TOKEN") ?: ""

// リリース署名情報 (keystore/パスワードは git に入れず local.properties から)。
val releaseStoreFile = localProps.getProperty("RELEASE_STORE_FILE")
val hasReleaseSigning = releaseStoreFile != null && rootProject.file("app/$releaseStoreFile").exists()

// Room に確定スキーマを JSON で吐かせる (トップレベルでないと効かない)。
// 共有コア (imas-core) が持つマスタ DDL とここが食い違うと、片方だけスキーマを
// 変えた事故になる (idol_voice_actors が iOS にだけ在って Android の CV 名検索が
// 常に 0 件だった、が実例)。吐いた JSON はコア側のテストで突き合わせる。
ksp {
    arg("room.schemaLocation", "$projectDir/schemas")
}

android {
    namespace = "com.fugaif.imaslivedb"
    compileSdk = libs.versions.compileSdk.get().toInt()
    // release のシンボル表 (debugSymbolLevel) を抜くのに使う NDK。AGP の既定版が入っていないと
    // 抜き出しが黙って空になり、Play に「デバッグシンボルが無い」と言われる。
    ndkVersion = "27.2.12479018"

    defaultConfig {
        // 公開時の Play パッケージ ID = 所有ドメイン fugaapp.site の逆DNSで一本化。
        // namespace (Kotlin パッケージ/R/BuildConfig) は com.fugaif のまま (内部のみ・非公開)。
        applicationId = "site.fugaapp.imaslivedb"
        minSdk = libs.versions.minSdk.get().toInt()
        targetSdk = libs.versions.targetSdk.get().toInt()
        versionCode = 31
        versionName = "2.14.0"

        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"

        buildConfigField("String", "CLOUDKIT_API_TOKEN", "\"$cloudKitApiToken\"")

        // 共有コア (libimas_core.so) は arm64-v8a と x86_64 (エミュ) の 2 つだけビルドする
        // (imas-core/build.sh)。32bit 端末にも配ると、初回起動でコアを読み込めずに落ちる
        // (UnsatisfiedLinkError は Error なので catch (e: Exception) では捕まらない)。
        // 配布対象を 64bit に絞る。JNA などが同梱する 32bit・mips の .so も入らなくなる。
        ndk {
            abiFilters += listOf("arm64-v8a", "x86_64")
        }
    }

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                storeFile = rootProject.file("app/$releaseStoreFile")
                storePassword = localProps.getProperty("RELEASE_STORE_PASSWORD")
                keyAlias = localProps.getProperty("RELEASE_KEY_ALIAS")
                keyPassword = localProps.getProperty("RELEASE_KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            isMinifyEnabled = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
            if (hasReleaseSigning) signingConfig = signingConfigs.getByName("release")
            // libimas_core.so のシンボル表を AAB に同梱し、Play の Vitals でネイティブのクラッシュを読めるようにする。
            ndk { debugSymbolLevel = "SYMBOL_TABLE" }
        }
        debug {
            isMinifyEnabled = false
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = "17"
    }

    buildFeatures {
        compose = true
        buildConfig = true
    }

    androidResources {
        // アプリの画像で使わない太さ (Web のリンクの画像だけが使う)。
        ignoreAssetsPatterns += "LINESeedJP-ExtraBold.ttf"
    }

    sourceSets {
        getByName("main") {
            if (hasMusicKit) java.srcDir("src/withSdk/kotlin")
            // P名刺の名前の書体 (iOS / Android / Web で同じもの。作り方は tools/build_card_name_fonts.py) と、
            // お題の結果の画像の書体 (line-seed-jp/)。
            // 複製せずリポジトリの fonts/ をそのまま assets に足す (assets の card-name/ に入る)。
            // 使用許諾 (SIL OFL 1.1) の全文 OFL-*.txt も一緒に同梱する。
            assets.srcDir(rootProject.file("../fonts"))
            // 記事 (用語辞典) の見たまま編集。iOS と同じ HTML 1 枚をそのまま assets に足す (複製しない)。
            assets.srcDir(rootProject.file("../ImasLiveDB/Resources/ArticleEditor"))
            // 称号ガチャの会場の動画と音 (iOS と同じファイル。複製しない)。
            assets.srcDir(rootProject.file("../ImasLiveDB/Resources/GachaVenue"))
            assets.srcDir(rootProject.file("../ImasLiveDB/Resources/GachaSounds"))
            // 表示文言のリソース (生成物: i18n/catalog → python3 tools/i18n/i18n.py generate。手で直さない)。
            // どの言語をどのディレクトリに置くかは i18n/config.json の channel が決める。
            // main は channel=release の言語 (ja は常にここ = 既定の values/)。
            res.srcDirs("$projectDir/i18n/main")
        }
        // Room の確定スキーマ (app/schemas) を JVM ユニットテストから読める assets に載せる。
        // MigrationTestHelper は assets の `<DB クラス名>/<版>.json` から旧版の DB を組み立てる。
        // test ソースセットの assets は AGP がユニットテストに渡さない (Robolectric が見るのは
        // debug の merged assets だけ) ので、debug に足す。release の APK には入らない。
        getByName("debug") {
            assets.srcDirs("$projectDir/schemas")
            // channel=dev/beta の言語と、それを含む xml/locale_config.xml (main のものを置き換える)。
            // Debug ビルドでだけ見える。JVM の単体テストは debug でだけ回る (下の androidComponents) ので、
            // Robolectric からも見える。
            res.srcDirs("$projectDir/i18n/debug")
        }
        // beta の buildType を足すとき (ko を beta に上げる段階) は getByName("beta") { res.srcDirs("$projectDir/i18n/beta") }
        // も足し、下の単体テストを止める selector を debug 以外の全 buildType に広げる。
    }

    packaging {
        resources {
            excludes += "/META-INF/{AL2.0,LGPL2.1}"
        }
    }

    testOptions {
        // Robolectric (SongDao 等の Room テスト) がアプリのマニフェスト/リソースを見られるように。
        unitTests.isIncludeAndroidResources = true
        unitTests.all {
            // imas-core (Rust) を JVM ユニットテストから叩くため、ホスト向け dylib の場所を JNA に教える。
            // imas-core/build.sh の host ビルドが生成する (未生成ならテスト前に実行)。
            it.systemProperty(
                "jna.library.path",
                rootProject.file("../imas-core/target/release").absolutePath,
            )
        }
    }
}

// db/master.sql (monorepo の唯一の真実の源・text・diff可) から Android 同梱用の seed sqlite を
// ビルド時に生成する (iOS の tools/build_db.sh と同じ思想)。これで初回起動時に SeedImporter が
// 実データを投入でき、コントリビューターは CloudKit token 無しで完動する。
// 出力は build の下に置き、variant の assets に足す。src/main/assets に書いていた頃は、
// そこに残った古い -shm / -wal まで APK に入っていた。
// dump が無い環境 (db/ を含まない clone 等) では seed を作らず、CloudKit 同期にフォールバックする。
abstract class GenerateSeedDb : DefaultTask() {
    @get:InputFile
    @get:Optional
    @get:PathSensitive(PathSensitivity.NONE)
    abstract val dump: RegularFileProperty

    /** 中身は seed 1 つだけ。毎回空にしてから作る (前の生成の残り物を assets に載せない)。 */
    @get:OutputDirectory
    abstract val outputDir: DirectoryProperty

    @get:Inject
    abstract val execOperations: ExecOperations

    @TaskAction
    fun generate() {
        val dir = outputDir.get().asFile
        dir.deleteRecursively()
        dir.mkdirs()
        val source = dump.orNull?.asFile ?: return
        val seed = File(dir, "master_seed.sqlite")
        execOperations.exec { commandLine("sqlite3", seed.absolutePath, ".read ${source.absolutePath}") }
    }
}

// JVM の単体テストは debug でだけ回す。単体テストが見るコードは debug も release も同じで
// (R8 は単体テストに掛からない)、移行テストが読むスキーマ JSON は debug の assets にしか
// 置かない (release の APK に入れないため)。release でも回すと移行テストが JSON を見つけられない。
androidComponents {
    beforeVariants(selector().withBuildType("release")) { variant ->
        (variant as HasHostTestsBuilder).hostTests[HostTestBuilder.UNIT_TEST_TYPE]?.enable = false
    }
    // seed (上の GenerateSeedDb) は variant ごとに作り、その variant の assets に足す。
    onVariants { variant ->
        val seed = tasks.register<GenerateSeedDb>("generate${variant.name.replaceFirstChar { it.uppercase() }}SeedDb") {
            description = "db/master.sql から ${variant.name} に同梱する seed sqlite を生成"
            rootProject.file("../db/master.sql").takeIf { it.exists() }?.let { dump.set(it) }
        }
        variant.sources.assets?.addGeneratedSourceDirectory(seed, GenerateSeedDb::outputDir)
    }
}

// app/schemas は KSP (Room) が書き出し、debug の assets がそれを読む (移行テスト用)。
// Gradle はこの受け渡しを知らないので、版を上げた回のビルドでも新しい JSON が assets に
// 載るよう、assets の統合を KSP の後にする。
tasks.matching { it.name == "mergeDebugAssets" }.configureEach { dependsOn("kspDebugKotlin") }

// jniLibs の libimas_core.so と、UniFFI のバインディング (imas_core.kt) が同じコアから作られたかを確かめる。
// .so は gitignore なので、コアを作り直さずにビルドすると古い .so が新しいバインディングと組まれ、
// 起動時に JNA が関数を見つけられず全員が落ちる (2.9.1 で 257 人以上)。
// バインディングが呼ぶ uniffi_/ffi_ の記号が 1 つでも .so に無ければビルドを止める。
val checkCoreBindings = tasks.register("checkCoreBindings") {
    description = "jniLibs の libimas_core.so が imas_core.kt の呼ぶ関数をすべて持つか確かめる"
    val bindings = file("src/main/kotlin/uniffi/imas_core/imas_core.kt")
    val libs = fileTree("src/main/jniLibs") { include("**/libimas_core.so") }
    inputs.file(bindings)
    inputs.files(libs)
    doLast {
        val symbol = Regex("""\b(?:uniffi|ffi)_imas_core_[a-z0-9_]+""")
        val wanted = symbol.findAll(bindings.readText()).map { it.value }.toSortedSet()
        val soFiles = libs.files
        if (soFiles.isEmpty()) {
            logger.warn("checkCoreBindings: jniLibs に libimas_core.so が無い (imas-core/build.sh --android-only を先に)")
            return@doLast
        }
        for (so in soFiles) {
            val text = String(so.readBytes(), Charsets.ISO_8859_1)
            val missing = wanted.filterNot { text.contains("$it\u0000") }
            if (missing.isNotEmpty()) {
                throw GradleException(
                    "${so.parentFile.name}/libimas_core.so が imas_core.kt と食い違う (無い関数 ${missing.size} 個: " +
                        "${missing.take(5).joinToString()} …)。cd imas-core && ./build.sh --android-only で作り直す"
                )
            }
        }
    }
}
tasks.matching { it.name.startsWith("merge") && it.name.endsWith("NativeLibs") }.configureEach { dependsOn(checkCoreBindings) }

dependencies {
    // imas-core (Rust) の UniFFI バインディング用 JNA。
    // @aar は実機/エミュ (jniLibs の libimas_core.so をロード)、
    // 素の jar は JVM ユニットテスト (jna.library.path のホスト dylib をロード)。
    implementation(variantOf(libs.jna) { artifactType("aar") })
    testImplementation(libs.jna)

    // MusicKit for Android (AAR を置いたときだけ。上の hasMusicKit)。
    implementation(musicKitAars)
    // 認証 AAR の資源が AppCompat のテーマを参照する。AAR が無いビルドでは要らない。
    if (hasMusicKit) implementation(libs.androidx.appcompat)
    // Apple Music のサインインを開くアプリ内ブラウザ (Custom Tabs)。1.8.0 は既存の依存を動かさない版。
    implementation(libs.androidx.browser)
    // Spotify App Remote SDK (利用者の Spotify アプリと繋いで鳴らす)。Maven に無いので AAR を置いている
    // (app/spotify-sdk/README.md)。SDK が状態を JSON で受け渡すのに Gson が要る。
    implementation(files("spotify-sdk/spotify-app-remote-release-0.8.0.aar"))
    implementation(libs.gson)

    // AndroidX Core
    implementation(libs.androidx.core.ktx)

    // Lifecycle
    implementation(libs.androidx.lifecycle.runtime.ktx)
    implementation(libs.androidx.lifecycle.viewmodel.compose)
    implementation(libs.androidx.lifecycle.runtime.compose)
    // すれちがい: アプリが裏に回ったら BLE を止める (ProcessLifecycleOwner)。
    implementation(libs.androidx.lifecycle.process)

    // Activity
    implementation(libs.androidx.activity.compose)

    // Compose BOM
    implementation(platform(libs.androidx.compose.bom))
    implementation(libs.androidx.ui)
    implementation(libs.androidx.ui.graphics)
    implementation(libs.androidx.ui.tooling.preview)
    implementation(libs.androidx.material3)
    implementation(libs.androidx.material.icons.extended)

    // Navigation
    implementation(libs.androidx.navigation.compose)

    // 浮いている枠のガラス (歌詞プレイヤーの操作面・再生中バー)。iOS Liquid Glass (ImasGlass.swift) の対。
    implementation(libs.haze)
    implementation(libs.haze.materials)

    // Room
    implementation(libs.androidx.room.runtime)
    implementation(libs.androidx.room.ktx)
    ksp(libs.androidx.room.compiler)

    // ホーム画面ウィジェット (Glance)。
    // バージョンをカタログ (libs.versions.toml) ではなくここに直書きしているのは、
    // ウィジェット以外がこの依存を参照しないため。1.1.1 を選んでいるのは、要求する
    // compose-runtime の下限が低く (1.1.1)、アプリ本体が使う Compose BOM の版が
    // そのまま採用されるから (新しい Glance を入れると runtime だけ BOM から外れて
    // 版が混ざる)。WorkManager は要求しないので、更新の予約は AlarmManager のまま
    // (理由は WidgetUpdateScheduler の KDoc)。
    implementation("androidx.glance:glance-appwidget:1.1.1")

    // Coil
    implementation(libs.coil.compose)
    implementation(libs.coil.network.okhttp)

    // Media3
    implementation(libs.androidx.media3.exoplayer)
    implementation(libs.androidx.media3.ui)
    implementation(libs.androidx.media3.session)

    // Auth (Google Sign-In / Credential Manager)
    implementation(libs.androidx.credentials)
    implementation(libs.androidx.credentials.play.services.auth)
    implementation(libs.googleid)
    implementation(libs.androidx.security.crypto)

    // P名刺: 近くの Android どうしの受け渡し・QR を読むカメラ・端末内の QR 読み取り・紙の名刺の撮影・QR を刷る。
    implementation(libs.play.services.nearby)
    implementation(libs.play.app.update.ktx)
    implementation(libs.play.review)
    implementation(libs.androidx.camera.camera2)
    implementation(libs.androidx.camera.lifecycle)
    implementation(libs.androidx.camera.view)
    implementation(libs.mlkit.barcode.scanning)
    implementation(libs.mlkit.document.scanner)
    // 名刺の素材の背景を切り抜く (端末内。モデルは Play 開発者サービスが取る)
    implementation(libs.mlkit.subject.segmentation)
    implementation(libs.zxing.core)
    // 歌詞カードの文字認識 (端末内だけ。画像は送らず保存もしない)
    implementation(libs.mlkit.text.recognition.japanese)
    // 楽曲の検索の文を端末の AI (Gemini Nano) で読む (対応機種だけ。文は端末の外に出さない)
    implementation(libs.mlkit.genai.prompt)

    // Debug
    debugImplementation(libs.androidx.ui.tooling)
    debugImplementation(libs.androidx.ui.test.manifest)

    // Test
    testImplementation(libs.junit)
    // Room DAO (SongDao 等) を Android 実機/エミュ無しで JVM ユニットテストから叩くため。
    testImplementation(libs.robolectric)
    // Room の移行を旧版のスキーマ JSON から組み立てて検証する (MigrationTestHelper)。
    testImplementation(libs.androidx.room.testing)
    // 崩れの検知 (ImasLayoutAudit) を Robolectric の上で部品を組んで確かめる。
    testImplementation(platform(libs.androidx.compose.bom))
    testImplementation(libs.androidx.ui.test.junit4)
    androidTestImplementation(libs.androidx.junit)
    androidTestImplementation(libs.androidx.espresso.core)
    androidTestImplementation(platform(libs.androidx.compose.bom))
    androidTestImplementation(libs.androidx.ui.test.junit4)
}
