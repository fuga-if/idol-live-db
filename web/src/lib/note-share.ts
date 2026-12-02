/**
 * ノートの記事ページの「共有」ボタン。端末の共有シートがあればそれを、無ければ URL を写す。
 * ボタンは web の Worker が差し込む (`data-note-share` に URL と題)。
 */
export function wireNoteShare(): void {
  for (const btn of document.querySelectorAll<HTMLButtonElement>("[data-note-share]")) {
    btn.addEventListener("click", async () => {
      const url = btn.dataset.url ?? location.href;
      const title = btn.dataset.title ?? document.title;
      if (navigator.share) {
        try {
          await navigator.share({ title, url });
        } catch {
          // 閉じただけ。
        }
        return;
      }
      try {
        await navigator.clipboard.writeText(url);
        btn.dataset.copied = "true";
        btn.setAttribute("aria-label", "URL を写しました");
        setTimeout(() => {
          delete btn.dataset.copied;
          btn.setAttribute("aria-label", "共有");
        }, 2000);
      } catch {
        // 写せない環境では何もしない。
      }
    });
  }
}
