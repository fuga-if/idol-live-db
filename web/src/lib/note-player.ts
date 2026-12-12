/**
 * ノートの楽曲の札とセトリの 1 曲の試聴 (ジャケを押す)。押したときだけ Apple Music 公式の埋め込みプレイヤーを開く
 * (試聴の音源の URL はこのサイトでは配らない。再生は Apple のプレイヤーに任せる)。
 * 開く先は API が組んだ `data-am-embed` で、Apple Music の埋め込みのホストだけを通す。
 */
export function wireNotePlayers(): void {
  for (const btn of document.querySelectorAll<HTMLButtonElement>("[data-am-embed]")) {
    btn.addEventListener("click", () => {
      // 曲の札 (.note-song) とセトリの 1 曲 (.note-setlist--one) は、札の中の data-am-player に開く。
      const card = btn.closest(".note-song, .note-setlist--one");
      const slot = card?.querySelector<HTMLElement>("[data-am-player]");
      if (!slot) return;
      const open = btn.getAttribute("aria-expanded") === "true";
      if (open) {
        slot.replaceChildren();
        slot.hidden = true;
        btn.setAttribute("aria-expanded", "false");
        return;
      }
      let url: URL;
      try {
        url = new URL(btn.dataset.amEmbed ?? "");
      } catch {
        return;
      }
      if (url.protocol !== "https:" || url.hostname !== "embed.music.apple.com") return;
      // 端末がダークならプレイヤーもダークに (Apple のプレイヤーは既定で白)。
      if (matchMedia("(prefers-color-scheme: dark)").matches) url.searchParams.set("theme", "dark");
      const frame = document.createElement("iframe");
      frame.src = url.href;
      frame.title = "Apple Music で試聴";
      frame.className = "note-song__frame";
      frame.loading = "lazy";
      frame.allow = "autoplay *; encrypted-media *; clipboard-write";
      frame.setAttribute(
        "sandbox",
        "allow-forms allow-popups allow-same-origin allow-scripts allow-storage-access-by-user-activation allow-top-navigation-by-user-activation",
      );
      slot.replaceChildren(frame);
      slot.hidden = false;
      btn.setAttribute("aria-expanded", "true");
    });
  }
}
