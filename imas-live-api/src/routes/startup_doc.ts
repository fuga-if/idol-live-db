// routes/startup_doc.ts — 起動・同期・アプリ証明・Pデスク・共有リンクのルートの説明 (OpenAPI)。
// 実装は app_attest.ts・sync_manifest.ts・minimum_version.ts・desk.ts・app_links.ts。

import * as v from "valibot";
import { ErrorBody, errors, type RouteDoc } from "../route_doc";

const ATTEST = ["アプリ証明"];
const STARTUP = ["起動・同期"];
const DESK = ["Pデスク"];
const LINKS = ["共有リンク"];

const AppToken = v.object({ appToken: v.string() });
const attestErrors = {
  400: { description: "本文かチャレンジが不正", schema: ErrorBody },
  429: errors.ipLimited,
  500: { description: "サーバーの設定が無い", schema: ErrorBody },
};
const landing = { description: "着地ページ (HTML)", contentType: "text/html" };

/** 既読。readBefore と lastSeen は epoch ミリ秒 (無ければ 0)。 */
const DeskReads = v.object({ readIds: v.array(v.string()), readBefore: v.number(), lastSeen: v.number() });

export const startupDocs = {
  root: {
    summary: "API の名前と主な口の一覧",
    tags: STARTUP,
    responses: {
      200: {
        description: "名前と一覧",
        schema: v.object({ name: v.string(), description: v.string(), endpoints: v.array(v.string()) }),
      },
    },
  },
  challenge: {
    summary: "アプリ証明のチャレンジを発行する",
    description: "IP ごとの日次の枠を使う (3 つの口で共通)。",
    tags: ATTEST,
    responses: {
      200: { description: "チャレンジ (base64url)", schema: v.object({ challenge: v.string() }) },
      429: attestErrors[429],
      500: attestErrors[500],
    },
  },
  attest: {
    summary: "App Attest の鍵を登録する",
    description: "確かめられたらアプリ実体トークンを返す。以後の要求の X-App-Token に付ける。",
    tags: ATTEST,
    body: v.object({ keyId: v.string(), attestation: v.string(), challenge: v.string() }),
    responses: {
      200: { description: "登録した", schema: AppToken },
      401: { description: "証明が通らない", schema: ErrorBody },
      ...attestErrors,
    },
  },
  assert: {
    summary: "登録した鍵でアプリ実体トークンを取り直す",
    tags: ATTEST,
    body: v.object({ keyId: v.string(), assertion: v.string(), challenge: v.string() }),
    responses: {
      200: { description: "確かめた", schema: AppToken },
      401: { description: "知らない鍵、または証明が通らない", schema: ErrorBody },
      ...attestErrors,
    },
  },
  syncManifest: {
    summary: "同期の目録 (型ごとの最も新しい modifiedAt)",
    description: "CloudKit から引けなかった型は types に載らない。60 秒キャッシュする。",
    tags: STARTUP,
    responses: {
      200: {
        description: "目録。時刻は epoch ミリ秒、レコードの無い型は null",
        schema: v.object({ generatedAt: v.number(), types: v.record(v.string(), v.nullable(v.number())) }),
      },
      503: { description: "どの型も引けなかった", schema: ErrorBody },
    },
  },
  minimumVersion: {
    summary: "使えるアプリの最低バージョン",
    description: "空文字なら誰も締め出さない。5 分キャッシュする。",
    tags: STARTUP,
    responses: { 200: { description: "最低バージョン", schema: v.object({ ios: v.string(), android: v.string() }) } },
  },
  desk: {
    summary: "Pデスクの材料 (ニュース・更新・予定・動画・お題)",
    description: "誰が呼んでも同じ。時刻は epoch ミリ秒。2 分キャッシュする。",
    tags: DESK,
    query: { days: { description: "さかのぼる日数 (既定 14、1〜60)", schema: v.string() } },
    responses: {
      200: {
        description: "材料",
        schema: v.object({
          news: v.array(
            v.object({ id: v.string(), title: v.string(), brands: v.array(v.string()), url: v.string(), publishedAt: v.number() })
          ),
          schedule: v.array(
            v.object({
              id: v.string(),
              title: v.string(),
              kinds: v.array(v.string()),
              brands: v.array(v.string()),
              url: v.string(),
              startsAt: v.number(),
              endsAt: v.number(),
            })
          ),
          videos: v.array(
            v.object({
              id: v.string(),
              title: v.string(),
              channel: v.string(),
              url: v.string(),
              thumbnail: v.nullable(v.string()),
              publishedAt: v.number(),
            })
          ),
          updates: v.array(
            v.object({ kind: v.string(), subjectId: v.string(), ids: v.array(v.string()), at: v.number() })
          ),
          polls: v.array(
            v.object({
              id: v.string(),
              title: v.string(),
              createdAt: v.number(),
              endsAt: v.number(),
              /** 途中の票を伏せるお題の受付中は null。 */
              totalVotes: v.nullable(v.number()),
              subjectType: v.nullable(v.string()),
              subjectId: v.nullable(v.string()),
              scopeBrandIds: v.array(v.string()),
            })
          ),
        }),
      },
    },
  },
  deskReads: {
    summary: "Pデスクの既読を読む",
    tags: DESK,
    responses: { 200: { description: "既読", schema: DeskReads }, 401: errors.unauthorized },
  },
  addDeskReads: {
    summary: "Pデスクの既読を足す",
    description: "今の既読に足すだけ (id は和、時刻は大きい方)。未読には戻せない。",
    tags: DESK,
    body: v.partial(v.object({ readIds: v.pipe(v.array(v.string()), v.maxLength(1000)), readBefore: v.number(), lastSeen: v.number() })),
    responses: {
      200: { description: "合わせた既読", schema: DeskReads },
      400: errors.badRequest,
      401: errors.unauthorized,
    },
  },
  appleAppSiteAssociation: {
    summary: "iOS の Universal Links の定義",
    tags: LINKS,
    responses: {
      200: {
        description: "アプリで開くパス",
        schema: v.object({
          applinks: v.object({
            details: v.array(
              v.object({ appIDs: v.array(v.string()), components: v.array(v.record(v.string(), v.string())) })
            ),
          }),
        }),
      },
    },
  },
  assetLinks: {
    summary: "Android の App Links の定義",
    tags: LINKS,
    responses: {
      200: {
        description: "アプリの署名の指紋",
        schema: v.array(
          v.object({
            relation: v.array(v.string()),
            target: v.object({
              namespace: v.string(),
              package_name: v.string(),
              sha256_cert_fingerprints: v.array(v.string()),
            }),
          })
        ),
      },
    },
  },
  landing: {
    summary: "共有リンクの着地ページ (アプリが無い端末向け)",
    description: "ライブ・公演は、公開サイトにページがあればそこへ移す。",
    tags: LINKS,
    params: { kind: { description: "ライブ・公演・お題", schema: v.picklist(["events", "shows", "polls"]) } },
    responses: {
      200: landing,
      302: { description: "公開サイトのページへ (Location)" },
      404: { ...landing, description: "名前が引けないときの着地ページ (HTML)" },
    },
  },
} satisfies Record<string, RouteDoc>;
