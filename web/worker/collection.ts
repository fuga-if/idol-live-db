// collection.ts — シェアされた未回収の一覧 (/collection/<id>/) の中身を組む。
//
// 中身は API の GET /collection-shares/<id> (作った時の一覧)。URL を知っている人は誰でも見られる。
// 検索には載せない (noindex)。名前は本人が出すと選んだときだけ API が返す。
// 自分の回収率 (/collection/) は静的ページと島 (src/lib/collection/island.ts)。

import { esc } from "../src/lib/poll-view";
import { boardHtml, listHtml, percent, type SongLine } from "../src/lib/collection/view";
import type { PollBrand } from "./polls";
import type { Page } from "./render";

type Song = { title: string; singer: string | null; path: string; themeKey: string; artworkUrl: string | null };
export type SharedCollection = {
  scopeKind: string;
  brandId: string | null;
  name: string | null;
  date: string;
  collected: number;
  total: number;
  performedCollected: number;
  performedTotal: number;
  performed: (Song & { count: number; frequency: string })[];
  unperformed: Song[];
};

/** 頻度の札。鍵と言葉はコアの PlayFrequency と同じ。 */
const FREQUENCY: Record<string, string> = { staple: "定番", sometimes: "ときどき", rare: "レア", never: "未披露" };

/** `/collection/<id>/`。末尾の / が無ければ slash。 */
export function matchCollection(path: string): { id: string } | "slash" | null {
  const m = path.match(/^\/collection\/([a-z0-9]{8,32})(\/?)$/);
  return m ? (m[2] ? { id: m[1]! } : "slash") : null;
}

export function collectionPage(id: string, s: SharedCollection, brands: PollBrand[]): Page {
  const scope = s.scopeKind === "all" ? "全ブランド" : s.scopeKind === "myPick" ? "担当のオリ曲" : (brands.find((b) => b.brandId === s.brandId)?.shortName ?? "");
  const count = s.performed.length + s.unperformed.length;
  const what = scope ? `${scope}の未回収` : "未回収";
  const title = `${what} ${count}曲`;
  const [y, m, d] = s.date.split("-").map(Number);
  const performed: SongLine[] = s.performed.map((p) => ({ ...p, frequencyLabel: FREQUENCY[p.frequency] ?? "" }));
  const unperformed: SongLine[] = s.unperformed.map((p) => ({ ...p, count: 0, frequencyLabel: FREQUENCY.never! }));
  const by = s.name ? `${esc(s.name)}・` : "";
  return {
    head: {
      title: `${s.name ? `${s.name}の` : ""}${title} | アイドルライブDB`,
      description: `ライブで聴けた曲は${s.collected}/${s.total}曲（${percent(s.collected, s.total)}%）。まだ聴けていない曲の一覧。`,
      canonical: `/collection/${id}/`,
      robots: "noindex,follow",
    },
    main: `<div class="collection-body"><div><h1>${esc(title)}</h1><p class="u-muted">${by}${y}年${m}月${d}日の記録</p></div>${boardHtml(s)}<div class="collection-content">${listHtml(performed, unperformed)}</div></div>`,
  };
}
