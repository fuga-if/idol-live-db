/**
 * 自分のノート (/notes/me/) の下書きの「消す」。確かめてから API (/notes/api/me/note-drafts/:id) に投げ、
 * 消えたら行を外す。ボタンは web の Worker が差し込む (`data-draft-delete` に下書きの id)。
 */
export function wireDraftDelete(): void {
  for (const btn of document.querySelectorAll<HTMLButtonElement>("[data-draft-delete]")) {
    btn.addEventListener("click", async () => {
      const id = btn.dataset.draftDelete ?? "";
      if (!/^[a-z0-9]{1,20}$/.test(id)) return;
      if (!confirm(`下書き「${btn.dataset.title ?? ""}」を消しますか？アプリからも消えます。`)) return;
      btn.disabled = true;
      let ok = false;
      try {
        const res = await fetch(`/notes/api/me/note-drafts/${id}`, { method: "DELETE", credentials: "same-origin" });
        if (res.status === 401) {
          location.href = `/notes/login/?next=${encodeURIComponent("/notes/me/")}`;
          return;
        }
        ok = res.ok;
      } catch {
        ok = false;
      }
      if (!ok) {
        btn.disabled = false;
        alert("消せませんでした。少し時間をおいてもう一度試してください。");
        return;
      }
      const row = btn.closest("li");
      const list = row?.parentElement;
      row?.remove();
      // 見出しの数を合わせ、空になったら見出しごと外す。
      const section = list?.closest("section");
      const n = list?.children.length ?? 0;
      if (section && n === 0) section.remove();
      else section?.querySelector(".num")?.replaceChildren(String(n));
    });
  }
}
