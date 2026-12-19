// テストから外部 (Apple / Google / CloudKit / GitHub) へ通信させない。
// 外部の応答が要るテストは fetchMock.get(origin).intercept(...) で個別に返す (support/fetch_mock.ts)。
//
// 待ち受けはテストファイルごとに消すので、各ファイルの beforeAll で有効にする
// (旧 cloudflare:test の fetchMock がファイルごとに作り直されていたのと同じ)。
import { beforeAll } from "vitest";
import { fetchMock } from "./fetch_mock";

beforeAll(() => {
  fetchMock.activate();
});
