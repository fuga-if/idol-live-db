/**
 * ヘッダ右上の「自分」(SiteHeader の [data-site-me])。
 *
 * - セッションの Cookie は HttpOnly で読めないので、Worker が一緒に置く目印 (__Host-in=1) を見る。
 *   目印が無ければ何もしない (ログインしていない人に通信を 1 本も足さない)。
 * - 名前と @ID は /notes/api/auth/me から。ページを移るたびに読まないよう、手元に 5 分だけ置く。
 *   置いてあるものは先に出す (ヘッダが後からガタッと出ない)。
 * - 401 ならセッション切れ。目印も手元の名前も消して隠す。
 */

const MARK = "__Host-in";
const STORE = "imas.me.v1";
const FRESH_MS = 5 * 60 * 1000;

type Me = { name: string; handle: string | null; at: number };

export function startSiteMe(): void {
  const root = document.querySelector<HTMLDetailsElement>("[data-site-me]");
  if (!root) return;
  if (!hasMark()) {
    forget();
    return;
  }
  const cached = load();
  if (cached) show(root, cached);
  wire(root);
  // @ID が未定のあいだは毎回確かめる (決めた直後に「決める」が残らないように)。
  if (!cached || !cached.handle || Date.now() - cached.at > FRESH_MS) void refresh(root);
}

function hasMark(): boolean {
  return document.cookie.split(";").some((c) => c.trim().startsWith(`${MARK}=1`));
}

async function refresh(root: HTMLDetailsElement): Promise<void> {
  let res: Response;
  try {
    res = await fetch("/notes/api/auth/me", { credentials: "same-origin", headers: { Accept: "application/json" } });
  } catch {
    return; // 通信が切れているだけ。置いてあるものを出したままにする。
  }
  if (res.status === 401) {
    forget();
    root.hidden = true;
    return;
  }
  if (!res.ok) return;
  const body = (await res.json().catch(() => null)) as { displayName?: string | null; handle?: string | null } | null;
  if (!body) return;
  const handle = body.handle && /^[a-z0-9_]{3,20}$/.test(body.handle) ? body.handle : null;
  const me: Me = { name: (body.displayName ?? "").trim() || (handle ? `@${handle}` : "プロデューサー"), handle, at: Date.now() };
  save(me);
  show(root, me);
}

function show(root: HTMLDetailsElement, me: Me): void {
  const initial = [...me.name.replace(/^@/, "")][0] ?? "P";
  root.querySelectorAll("[data-site-me-initial]").forEach((el) => (el.textContent = initial));
  root.querySelector("[data-site-me-name]")!.textContent = me.name;
  const handle = root.querySelector<HTMLElement>("[data-site-me-handle]")!;
  const page = root.querySelector<HTMLAnchorElement>("[data-site-me-page]")!;
  if (me.handle) {
    handle.textContent = `@${me.handle}`;
    page.href = `/notes/@${me.handle}/`;
    page.removeAttribute("data-unset");
  } else {
    // @ID を決めるまでは自分のページの道が無い。決める画面へ。
    handle.textContent = "@ID を決める";
    page.href = `/notes/welcome/?next=${encodeURIComponent("/notes/")}`;
    page.setAttribute("data-unset", "");
  }
  root.querySelector("summary")!.setAttribute("aria-label", me.handle ? `自分のアカウント (@${me.handle})` : "自分のアカウント");
  root.hidden = false;
}

function wire(root: HTMLDetailsElement): void {
  const summary = root.querySelector("summary")!;
  // 外を押す・Esc で閉じる (details だけだと開きっぱなしになる)。
  document.addEventListener("click", (e) => {
    if (root.open && !root.contains(e.target as Node)) root.open = false;
  });
  document.addEventListener("keydown", (e) => {
    if (e.key === "Escape" && root.open) {
      root.open = false;
      summary.focus();
    }
  });
  root.querySelector("[data-site-me-logout]")?.addEventListener("submit", () => forget());
}

function load(): Me | null {
  try {
    const raw = localStorage.getItem(STORE);
    if (!raw) return null;
    const v = JSON.parse(raw) as Partial<Me>;
    return typeof v.name === "string" && typeof v.at === "number" ? { name: v.name, handle: v.handle ?? null, at: v.at } : null;
  } catch {
    return null;
  }
}

function save(me: Me): void {
  try {
    localStorage.setItem(STORE, JSON.stringify(me));
  } catch {
    /* 置けなくても毎回読むだけ */
  }
}

function forget(): void {
  try {
    localStorage.removeItem(STORE);
  } catch {
    /* 無視 */
  }
}
