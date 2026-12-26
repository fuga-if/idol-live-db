// poll_deadline.ts — お題の締切を日本時間の朝 4 時にそろえる (2026-12-26 に fuga が決めた)。
//
// 作った時刻のちょうど N 日後だと締切の時刻がお題ごとにばらばらで、昼に出した画像の「本日締切」が
// その日のうちに古くなっていた。imas-core の `poll_ends_at_ms` (アプリの作る画面の見本) と同じ計算。

const HOUR_MS = 3_600_000;
const DAY_MS = 24 * HOUR_MS;
/** 日本時間 (UTC+9) の朝 4 時を UTC の 0 時に重ねるずれ。 */
const SHIFT_MS = (9 - 4) * HOUR_MS;

/** 締切 (epoch ミリ秒)。N 日後の時刻から、次の朝 4 時まで延ばす (短くはしない。ちょうど 4 時ならそのまま)。 */
export function pollEndsAtMs(nowMs: number, days: number): number {
  return Math.ceil((nowMs + days * DAY_MS + SHIFT_MS) / DAY_MS) * DAY_MS - SHIFT_MS;
}
