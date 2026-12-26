// テストファイルごとに、src のモジュールを読み直す (vitest.config.mts の setupFiles の先頭)。
//
// isolate: false でランタイムを次のファイルに使い回すと、モジュールも使い回される。src には
// モジュールの変数に持つキャッシュ (auth.ts の Apple / Google の JWKS、apple_music_token.ts の
// トークンなど) があり、前のファイルの鍵が残ると次のファイルの署名の確認が落ちる。
// setupFiles はテストファイルを読む前にファイルごとに走るので、ここでモジュールの登録を消せば、
// テストファイルが import する src はファイルごとに読み直される (isolate: true のときと同じ)。
//
// 前のファイルが戻し忘れた時計・spy・グローバルの差し替え (vi.stubGlobal("fetch") など) も、ここで戻す。
import { vi } from "vitest";

vi.resetModules();
vi.useRealTimers();
vi.restoreAllMocks();
vi.unstubAllGlobals();
