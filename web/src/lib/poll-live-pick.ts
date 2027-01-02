/**
 * 披露をライブから選ぶ (docs/WEB-POLLS.md「ライブから選ぶ」)。ライブの一覧 → セトリ (公演は上で切り替え) の 2 段。
 *
 * - ライブと公演の並び・名前・期間はコアの `poll_lives` を web-export が `/poll-pick/lives.json` に写したもの。
 *   歌った曲は `/poll-pick/setlists.json`、曲の名前は `/poll-pick/song.json` (読むのは poll-pick.ts)。
 * - 参加を付けたライブ (アカウントで同期した記録) を先頭に並べる。
 * - 票を入れてもセトリは開いたまま。続けて入れられる。
 * - お題を作るページでは同じ画面で公演をまるごと候補にする (`host.bulk`)。1 曲ずつ外すのも同じセトリから。
 */
import { getMark, isMarkOn, syncMarks } from "./marks/store";
import type { PickHost, PickRow } from "./poll-pick";
import type { PollPickLives } from "./schema/PollPickLives";
import type { PollPickSetlists } from "./schema/PollPickSetlists";
import type { Fold } from "./search/fold";
import { esc } from "./poll-view";

/** 1 度に並べるライブの数。 */
export const LIVE_LIMIT = 30;

export type PickItem = { id: string; label: string; group: string };
/** 候補をまとめて足す・外す (お題を作るページだけ)。足せなければ理由を返す。 */
export type PickBulk = { add(items: PickItem[]): string | null; remove(ids: string[]): void };

export type LiveData = {
  lives: Pick<PollPickLives, "rows" | "shows">;
  setlists: Pick<PollPickSetlists, "byShow">;
  shows: PickRow[];
  songs: PickRow[];
  key(show: string, song: string): string;
  fold: Fold;
};

export type LiveSong = { id: string; title: string; label: string };
export type LiveDay = { showId: string; label: string; date: string; group: string; songs: LiveSong[] };
export type Live = { id: string; name: string; range: string; f: string; days: LiveDay[]; songCount: number };

/** ライブの一覧を組む。ブランドで絞るお題は曲のブランドで絞り、1 曲も残らない公演とライブは出さない。 */
export function buildLives(data: Omit<LiveData, "fold">, brands: Set<string> | null): Live[] {
  return data.lives.rows.flatMap((row, i) => {
    const days = (data.lives.shows[i] ?? []).flatMap((s): LiveDay[] => {
      const show = data.shows[s.r];
      if (!show) return [];
      const group = `${row.n} ${s.l}`;
      const songs = (data.setlists.byShow[s.r] ?? []).flatMap((si): LiveSong[] => {
        const song = data.songs[si];
        if (!song || (brands && !(song.b && brands.has(song.b)))) return [];
        return [{ id: data.key(show.i, song.i), title: song.n, label: `${song.n} (${group})` }];
      });
      return songs.length ? [{ showId: show.i, label: s.l, date: s.d, group, songs }] : [];
    });
    if (!days.length) return [];
    return [{ id: row.i, name: row.n, range: row.s ?? "", f: row.f, days, songCount: days.reduce((n, d) => n + d.songs.length, 0) }];
  });
}

/** 一覧の並び: 参加したライブが先、あとは新しい順のまま。検索語があれば含むものだけ。 */
export function orderLives(lives: Live[], needle: string, attended: (showId: string) => boolean): { mine: Live[]; rest: Live[] } {
  const hit = needle ? lives.filter((l) => l.f.includes(needle)) : lives;
  const isMine = (l: Live) => l.days.some((d) => attended(d.showId));
  return { mine: hit.filter(isMine), rest: hit.filter((l) => !isMine(l)) };
}

/** 「2026-11-07 (土) 〜 2026-11-08 (日) · 2公演 · 59曲」。 */
export function liveSub(l: Live): string {
  return [l.range, `${l.days.length}公演`, `${l.songCount}曲`].filter(Boolean).join(" · ");
}

export class LivePicker {
  private lives: Live[] = [];
  private fold: Fold = (s) => s;
  private open: Live | null = null;
  private day = 0;
  private busy = false;
  private scrollBack = 0;

  constructor(
    private el: HTMLElement,
    private host: PickHost,
    qid: string,
    brandOnly: boolean
  ) {
    el.innerHTML =
      `<div class="poll-live__list" data-live-list>` +
      `<label class="poll-pick__label" for="${qid}">ライブ名・会場で探す${brandOnly ? " (このお題のブランドだけ)" : ""}</label>` +
      `<input id="${qid}" class="poll-pick__input" type="search" autocomplete="off" enterkeyhint="search" data-live-q>` +
      `<div data-live-results></div></div>` +
      `<div class="poll-live__setlist" data-live-setlist hidden></div>` +
      `<p class="poll-pick__status" data-live-status role="status"></p>`;
  }

  private q<T extends HTMLElement>(sel: string): T {
    return this.el.querySelector<T>(sel)!;
  }

  wire(): void {
    this.q("[data-live-q]").addEventListener("input", () => this.render());
    this.el.addEventListener("click", (ev) => {
      const t = ev.target as Element | null;
      const at = (name: string) => t?.closest<HTMLElement>(`[data-live-${name}]`) ?? null;
      const open = at("open");
      if (open) return this.openLive(open.dataset.liveOpen ?? "");
      if (at("back")) return this.close();
      const day = at("day");
      if (day) {
        this.day = Number(day.dataset.liveDay);
        this.render();
        this.el.querySelector<HTMLElement>(`[data-live-day="${this.day}"]`)?.focus();
        return;
      }
      const all = at("all");
      if (all) return this.toggleAll(this.songsOf(all.dataset.liveAll ?? ""));
      const song = at("song");
      if (song && !this.busy) void this.choose(song.dataset.liveSong ?? "");
    });
  }

  show(data: LiveData, brands: Set<string> | null): void {
    this.fold = data.fold;
    this.lives = buildLives(data, brands);
    this.render();
    // 参加の記録はこの端末の写し。アプリで付けた分を読み直せたら、一覧にだけ映す (開いたセトリは動かさない)。
    void syncMarks().then((r) => {
      if (r === "ok" && !this.open) this.render();
    });
  }

  focus(): void {
    this.q("[data-live-q]").focus();
  }

  /** 押した行の曲。`live:<id>` はライブまるごと、`show:<id>` は 1 公演。 */
  private songsOf(key: string): { day: LiveDay; song: LiveSong }[] {
    const id = key.slice(5);
    const days = key.startsWith("live:") ? (this.lives.find((l) => l.id === id)?.days ?? []) : this.lives.flatMap((l) => l.days.filter((d) => d.showId === id));
    return days.flatMap((day) => day.songs.map((song) => ({ day, song })));
  }

  private openLive(id: string): void {
    this.open = this.lives.find((l) => l.id === id) ?? null;
    // 参加した公演があれば、その公演から開く。
    this.day = Math.max(0, this.open?.days.findIndex((d) => isMarkOn(getMark("show", d.showId, "attended"))) ?? 0);
    this.scrollBack = window.scrollY;
    this.status("");
    this.render();
    this.q("[data-live-back]").focus({ preventScroll: true });
    this.el.scrollIntoView({ block: "start" });
  }

  private close(): void {
    const id = this.open?.id;
    this.open = null;
    this.status("");
    this.render();
    window.scrollTo(0, this.scrollBack);
    [...this.el.querySelectorAll<HTMLElement>("[data-live-open]")].find((b) => b.dataset.liveOpen === id)?.focus({ preventScroll: true });
  }

  private status(text: string): void {
    this.q("[data-live-status]").textContent = text;
  }

  private toggleAll(list: { day: LiveDay; song: LiveSong }[]): void {
    const bulk = this.host.bulk;
    if (!bulk || !list.length) return;
    const missing = list.filter((x) => !this.host.has(x.song.id));
    if (missing.length) this.status(bulk.add(missing.map((x) => ({ id: x.song.id, label: x.song.label, group: x.day.group }))) ?? "");
    else {
      bulk.remove(list.map((x) => x.song.id));
      this.status("");
    }
    this.render();
  }

  private async choose(id: string): Promise<void> {
    const hit = this.open?.days.flatMap((day) => day.songs.map((song) => ({ day, song }))).find((x) => x.song.id === id);
    if (!hit) return;
    if (this.host.bulk) {
      this.toggleAll([hit]);
    } else if (!this.host.has(id)) {
      this.busy = true;
      this.render();
      const ok = await this.host.vote(id, hit.song.label);
      this.busy = false;
      const left = this.host.remaining();
      this.status(ok ? (left > 0 ? `投票しました。あと ${left} 票入れられます。` : "投票しました。票はすべて入れました。") : "投票できませんでした。");
      this.render();
    }
    [...this.el.querySelectorAll<HTMLElement>("[data-live-song]")].find((b) => b.dataset.liveSong === id)?.focus({ preventScroll: true });
  }

  /** 一覧とセトリの押し手を、いまの票・候補に合わせて描き直す。 */
  render(): void {
    this.q("[data-live-list]").hidden = !!this.open;
    this.q("[data-live-setlist]").hidden = !this.open;
    if (this.open) this.renderSetlist(this.open);
    else this.renderList();
  }

  private renderList(): void {
    const needle = this.fold(this.q<HTMLInputElement>("[data-live-q]").value.trim());
    const { mine, rest } = orderLives(this.lives, needle, (s) => isMarkOn(getMark("show", s, "attended")));
    const section = (title: string, list: Live[], limit: number) =>
      list.length
        ? `<h3 class="poll-live__head">${title}</h3><ul class="poll-pick__results">${list.slice(0, limit).map((l) => this.liveRow(l)).join("")}</ul>`
        : "";
    const left = Math.max(0, LIVE_LIMIT - mine.length);
    const more = rest.length > left || mine.length > LIVE_LIMIT;
    this.q("[data-live-results]").innerHTML =
      section("参加したライブ", mine, LIVE_LIMIT) +
      section(mine.length ? "ほかのライブ" : "すべてのライブ", rest, left) +
      (mine.length + rest.length === 0 && this.lives.length ? `<p class="poll-pick__sub">見つかりませんでした。</p>` : "") +
      (more ? `<p class="poll-pick__sub">先頭の ${LIVE_LIMIT} 本です。ほかのライブは名前で探してください。</p>` : "");
  }

  private liveRow(l: Live): string {
    const got = this.host.bulk ? l.days.reduce((n, d) => n + d.songs.filter((s) => this.host.has(s.id)).length, 0) : 0;
    const note = got > 0 ? `<span class="poll-live__got">${got} / ${l.songCount}曲が候補</span>` : "";
    return (
      `<li class="poll-pick__row"><button type="button" class="poll-live__open" data-live-open="${esc(l.id)}">` +
      `<span class="poll-pick__text"><span class="poll-pick__name">${esc(l.name)}</span><span class="poll-pick__sub">${esc(liveSub(l))}</span>${note}</span>` +
      `<span class="chevron" aria-hidden="true">›</span></button>` +
      (this.host.bulk ? this.allButton(`live:${l.id}`, got === l.songCount, `「${l.name}」の全曲`) : "") +
      `</li>`
    );
  }

  private allButton(key: string, all: boolean, what: string): string {
    return `<button type="button" class="poll-entry__vote" data-live-all="${esc(key)}" aria-pressed="${all}" aria-label="${esc(what)}を${all ? "候補から外す" : "候補にする"}">${all ? "外す" : "全曲を追加"}</button>`;
  }

  private renderSetlist(l: Live): void {
    const day = l.days[this.day] ?? l.days[0]!;
    const all = day.songs.every((s) => this.host.has(s.id));
    const tabs =
      l.days.length > 1
        ? `<div class="poll-live__days" role="group" aria-label="公演">` +
          l.days
            .map(
              (d, i) =>
                `<button type="button" class="poll-live__day" data-live-day="${i}" aria-pressed="${d === day}"><b>${esc(d.label)}</b>${d.date ? `<span>${esc(d.date)}</span>` : ""}</button>`
            )
            .join("") +
          `</div>`
        : "";
    this.q("[data-live-setlist]").innerHTML =
      `<button type="button" class="poll-live__back" data-live-back><span aria-hidden="true">‹</span> ライブの一覧</button>` +
      `<h3 class="poll-live__name">${esc(l.name)}</h3><p class="poll-pick__sub">${esc(liveSub(l))}</p>${tabs}` +
      (this.host.bulk
        ? `<div class="poll-live__all"><span class="poll-pick__sub">${day.songs.filter((s) => this.host.has(s.id)).length} / ${day.songs.length}曲が候補</span>${this.allButton(`show:${day.showId}`, all, day.label)}</div>`
        : "") +
      `<ol class="poll-pick__results">${day.songs.map((s, i) => this.songRow(s, i + 1)).join("")}</ol>`;
  }

  private songRow(s: LiveSong, n: number): string {
    const on = this.host.has(s.id);
    const bulk = !!this.host.bulk;
    const label = bulk ? (on ? "外す" : "追加") : on ? "投票済み" : "投票";
    const disabled = this.busy || (bulk ? !on && this.host.remaining() <= 0 : on || this.host.remaining() <= 0);
    return (
      `<li class="poll-pick__row"><span class="poll-live__no num num--medium">${n}</span><span class="poll-pick__text"><span class="poll-pick__name">${esc(s.title)}</span></span>` +
      `<button type="button" class="poll-entry__vote" data-live-song="${esc(s.id)}" aria-pressed="${on}" aria-label="${esc(s.title)}: ${label}"${disabled ? " disabled" : ""}>${label}</button></li>`
    );
  }
}
