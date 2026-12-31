// routes/music_token.ts — Apple Music のデベロッパトークンを Android へ配る (GET /music-token)。
//
// 認証は持たせない (端末に配る以上、正規アプリから取れるものは改造クライアントからも取れる)。
// 守るのは「取られたものが短命 (6 時間) で、鍵を回せば即座に止められる」ことの方。
// 濫用は IP 単位の枠で抑える。全員に同じトークンを返すので、エッジに短く載せる。

import { communityDocs } from "./community_doc";
import { AppleMusicNotConfigured, signedAppleMusicToken } from "../apple_music_token";
import { commitIpRateLimit, type IpRateCheck } from "../rate_limit";
import { guarded, type Route } from "../routing";
import type { RouteContext } from "./context";
import { ipQuota } from "./steps";

export const MUSIC_TOKEN_IP_LIMITS = { perMinute: 20, perDay: 200 } as const;

export const musicTokenRoutes: readonly Route[] = [
  { method: "GET", path: "/music-token", handler: guarded(ipQuota("music_token", MUSIC_TOKEN_IP_LIMITS))(handleMusicToken), doc: communityDocs.musicToken },
];

async function handleMusicToken(ctx: RouteContext, { ipQuota: quota }: { ipQuota: IpRateCheck }): Promise<Response> {
  const { env, json, error } = ctx;
  let signed: { token: string; expiresAt: number };
  try {
    signed = await signedAppleMusicToken(env);
  } catch (e) {
    // アプリは非 200 を「Apple Music に繋げない」と読む (試聴だけになる)。
    if (e instanceof AppleMusicNotConfigured) return error("apple music is not configured", 503);
    throw e;
  }
  await commitIpRateLimit(env.DB, quota);
  // 失効は秒で渡す (絶対時刻だと端末の時計のずれがそのまま誤差になる)。
  return json({ token: signed.token, expiresIn: signed.expiresAt - Math.floor(Date.now() / 1000) }, 200,
    { "Cache-Control": "public, max-age=60" });
}
