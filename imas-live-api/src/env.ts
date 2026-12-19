// env.ts — Worker の環境バインディング (wrangler.jsonc の vars/secrets + D1)。
//
// index.ts / auth.ts / routes/ が同じ型を参照するため独立させている。
// 非秘密の値は wrangler.jsonc の vars、秘密は `wrangler secret put` で入れる。

export interface Env {
  DB: D1Database;
  /** 公開データ API の D1 (imas-master-db) の読み取り。ノートの差し込みの札 (docs の kind = card) を引く。 */
  MASTER_DB?: D1Database;
  /** ノートに貼る画像 (R2 の imas-note-images)。無ければ画像の上げ下ろしは 503。 */
  NOTE_IMAGES?: R2Bucket;
  /** Apple Music のデベロッパトークンの署名鍵 (`.p8` の中身)。`wrangler secret put` で入れる。
   *  無ければ GET /music-token は 503 (Android は Apple Music に繋げないだけ)。 */
  APPLE_MUSIC_PRIVATE_KEY?: string;
  APPLE_MUSIC_KEY_ID?: string;
  APPLE_MUSIC_TEAM_ID?: string;
  APPLE_BUNDLE_ID: string;
  /** Web の Sign in with Apple の Services ID (aud)。無ければ Web からの Apple ログインは通らない。 */
  APPLE_WEB_SERVICES_ID?: string;
  /** これより古い iOS アプリは開けなくなる (routes/minimum_version.ts)。空・読めない値は下限なし。 */
  MINIMUM_VERSION_IOS?: string;
  /** これより古い Android アプリは開けなくなる。同上。 */
  MINIMUM_VERSION_ANDROID?: string;
  CLOUDKIT_KEY_ID: string;
  /** Pデスクの材料の取り込み ("on" のときだけ。p_desk.ts)。 */
  P_DESK_INGEST?: string;
  CLOUDKIT_PRIVATE_KEY: string;
  ADMIN_USER_IDS?: string;
  ALLOWED_ORIGINS?: string;
  SESSION_JWT_SECRET?: string;
  // 歌詞投入 CLI (tools/lyrics/push_lyrics.py) 専用の運用者トークン。
  // モデレーター権限 (checkIsAdmin) とは別系統。アプリから歌詞を直接投入する導線は
  // 無く (アプリ側は提案のみ)、投入は運用者のコマンド操作なので、
  // ユーザーのセッション JWT を持ち出す必要がないようにする。
  // 未設定ならこの経路は完全に無効 (admin JWT のみ受け付ける)。
  LYRICS_PUSH_TOKEN?: string;
  // クローンただ乗り対策 (App Attest)
  APP_ATTEST_MODE?: string;        // "off" | "monitor" | "enforce" (既定 monitor)
  APP_ATTEST_ALLOW_DEV?: string;   // "true" のときだけ dev attestation (appattestdevelop) を許可
  GOOGLE_WEB_CLIENT_ID?: string;   // Android Sign in with Google の ID トークン検証用 (aud として使う Web クライアント ID)
  // マスタ修正リクエストの GitHub issue 化用 (secret: wrangler secret put GITHUB_TOKEN)。
  GITHUB_TOKEN?: string;
  GITHUB_REPO?: string;            // "owner/repo" 省略時 "fuga-if/idol-live-db"
  INQUIRY_GITHUB_REPO?: string;    // Discord の問い合わせを issue にする先。必ず非公開リポジトリ (discord_inquiries.ts)
  // Discord (routes/discord.ts のロール受け取りと、discord_digest.ts の更新通知)。
  // ID と公開鍵は秘密ではないので vars、Bot トークンと OAuth のシークレットは secret。
  // どれかが欠けていれば、その機能だけ止まる (ロール受け取りは 503、通知は投稿しない)。
  DISCORD_APPLICATION_ID?: string;
  DISCORD_PUBLIC_KEY?: string;     // Interactions の署名検証用 (Ed25519 公開鍵, hex)
  DISCORD_GUILD_ID?: string;
  DISCORD_DATA_ROLE_ID?: string;          // 「データ協力」
  DISCORD_CONTRIBUTOR_ROLE_ID?: string;   // 「コントリビューター」
  DISCORD_UPDATES_CHANNEL_ID?: string;    // #更新通知
  DISCORD_PLAYLISTS_CHANNEL_ID?: string;  // みんなのプレイリストの公開 (#更新通知 とは別の部屋)
  DISCORD_NOTES_CHANNEL_ID?: string;      // ブログの公開 (#ブログ。discord_digest.ts の postNoteDigest)
  DISCORD_POLL_RESULTS_CHANNEL_ID?: string; // #投票結果 (アナウンスチャンネル)
  DISCORD_LIVE_CHANNEL_ID?: string;       // #ライブ実況・感想 (その日の公演ごとにスレッド)
  DISCORD_ANNOUNCE_CHANNEL_ID?: string;   // #お知らせ (App Store のリリース)
  DISCORD_DEV_CHANNEL_ID?: string;        // #開発中 (毎週月曜の開発まとめ)
  DISCORD_MOD_CHANNEL_ID?: string;        // #運営 (非公開。歌詞の報告をすぐ知らせる)
  DISCORD_INQUIRY_CHANNEL_ID?: string;    // 問い合わせ・不具合報告の窓口フォーラム (discord_inquiries.ts)
  DISCORD_BOT_TOKEN?: string;      // secret
  DISCORD_CLIENT_SECRET?: string;  // secret
  // コントリビューターの確認 (GitHub OAuth App)。
  GITHUB_OAUTH_CLIENT_ID?: string;
  GITHUB_OAUTH_CLIENT_SECRET?: string;  // secret
}
