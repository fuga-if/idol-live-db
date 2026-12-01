/**
 * NoteRefs.astro の中身を埋める。HTML は組まず、要素を作って textContent で入れる (本文は利用者の文字)。
 * 道は `/notes/` で始まるものだけ通す。
 */
type Item = { title: string; path: string; author: string; preview: string | null };

export function wireNoteRefs(): void {
  for (const box of document.querySelectorAll<HTMLElement>("[data-note-refs]")) {
    const key = box.dataset.noteRefs ?? "";
    const i = key.indexOf(":");
    if (i <= 0) continue;
    const q = new URLSearchParams({ kind: key.slice(0, i), id: key.slice(i + 1) });
    fetch(`/notes/refs.json?${q}`)
      .then((r) => (r.ok ? (r.json() as Promise<{ items: Item[] }>) : null))
      .then((data) => {
        const items = (data?.items ?? []).filter((it) => typeof it.path === "string" && it.path.startsWith("/notes/"));
        if (!items.length) return;
        const list = box.querySelector(".note-refs__list")!;
        for (const it of items) list.append(row(it));
        box.hidden = false;
      })
      .catch(() => {});
  }
}

function row(it: Item): HTMLElement {
  const a = el("a", "entry-card note-refs__row") as HTMLAnchorElement;
  a.href = it.path;
  const stamp = el("span", "stamp");
  stamp.dataset.len = "1";
  stamp.setAttribute("aria-hidden", "true");
  stamp.textContent = [...(it.author || "P")][0]!;
  const body = el("span", "entry-card__body");
  const title = el("span", "entry-card__title u-underline-hover");
  title.textContent = it.title;
  const sub = el("span", "entry-card__preview u-clamp2");
  sub.textContent = it.preview ? `${it.author} · ${it.preview}` : it.author;
  body.append(title, sub);
  const chev = el("span", "chevron");
  chev.setAttribute("aria-hidden", "true");
  chev.textContent = "›";
  a.append(stamp, body, chev);
  return a;
}

function el(tag: string, cls: string): HTMLElement {
  const e = document.createElement(tag);
  e.className = cls;
  return e;
}
