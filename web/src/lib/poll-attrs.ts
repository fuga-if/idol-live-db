/**
 * はじめての投票で 1 度だけ聞く「投票に添える属性」のシート (docs/WEB-POLLS.md「投票者属性」)。
 *
 * アプリの VoterAttributesPromptSheet と同じ:
 *   - 出すかはアカウントの値で決める (別の端末で答えていれば聞かない)。コアの voter_attributes_needs_prompt。
 *   - 「あとで」でも「記録する」でも聞いたことにして、呼び出し側の投票を続ける (コアの voter_attributes_settled)。
 *   - 言葉と選択肢 (性別・年代・Pになった年) はコア。Web からは担当が見えないので「担当ブランドを添える」は出さず、
 *     保存済みの値のまま残す。
 * 保存は PUT /api/users/me/voter-attributes (Worker の中継)。送れなくても投票は続ける (次の投票でまた聞く)。
 */
import { esc } from "./poll-view";

type Option = { label: string; value: string | number | null };
type Prompt = {
  needsPrompt: boolean;
  texts: { title: string; section: string; footer: string; gender: string; age: string; career: string; later: string; record: string };
  genders: Option[];
  ages: Option[];
  careers: Option[];
  draft: { gender: string | null; age: string | null; careerStartYear: number | null };
};

/** このページで 1 度聞いたか (聞いたあとは、保存に失敗してもこのページでは聞かない)。 */
let asked = false;

/** 聞く必要があれば聞く。済んだら (聞かなかったときも) 解決する。保存したら true。 */
export async function ensureVoterPrompt(currentYear: number): Promise<boolean> {
  if (asked || !Number.isInteger(currentYear) || currentYear < 2000) return false;
  let body: string;
  try {
    const res = await fetch("/api/users/me/voter-attributes", { credentials: "same-origin", headers: { Accept: "application/json" } });
    if (!res.ok) return false;
    body = await res.text();
  } catch {
    return false;
  }
  const mod = await import("./query/imas_query_wasm");
  await mod.default();
  const p = JSON.parse(mod.voter_attrs_prompt_json(body, currentYear)) as Prompt;
  if (!p.needsPrompt) {
    asked = true;
    return false;
  }
  asked = true;
  const choice = await ask(p);
  const settled = mod.voter_attrs_settled_body(body, JSON.stringify(choice.draft), choice.record);
  if (!settled) return false;
  try {
    const res = await fetch("/api/users/me/voter-attributes", {
      method: "PUT",
      credentials: "same-origin",
      headers: { "Content-Type": "application/json" },
      body: settled,
    });
    return res.ok;
  } catch {
    return false;
  }
}

/** 選択肢の値を select の value に (答えない = 空)。 */
function optionValue(v: string | number | null): string {
  return v === null ? "" : String(v);
}

function selectHtml(id: string, label: string, options: Option[], current: string | number | null): string {
  const now = optionValue(current);
  return (
    `<label class="poll-attrs__field" for="${id}"><span>${esc(label)}</span>` +
    `<select id="${id}" class="poll-attrs__select" data-attrs-field>` +
    options.map((o) => `<option value="${esc(optionValue(o.value))}"${optionValue(o.value) === now ? " selected" : ""}>${esc(o.label)}</option>`).join("") +
    `</select></label>`
  );
}

function ask(p: Prompt): Promise<{ record: boolean; draft: Prompt["draft"] }> {
  return new Promise((resolve) => {
    const dlg = document.createElement("dialog");
    dlg.className = "poll-dialog";
    dlg.setAttribute("aria-labelledby", "poll-attrs-title");
    dlg.innerHTML =
      `<form method="dialog" class="poll-dialog__form">` +
      `<h2 class="poll-dialog__title" id="poll-attrs-title">${esc(p.texts.title)}</h2>` +
      `<fieldset class="poll-attrs__fields"><legend>${esc(p.texts.section)}</legend>` +
      selectHtml("poll-attrs-gender", p.texts.gender, p.genders, p.draft.gender) +
      selectHtml("poll-attrs-age", p.texts.age, p.ages, p.draft.age) +
      selectHtml("poll-attrs-career", p.texts.career, p.careers, p.draft.careerStartYear) +
      `</fieldset>` +
      `<p class="poll-dialog__note">${esc(p.texts.footer)}</p>` +
      `<div class="poll-dialog__actions">` +
      `<button type="submit" class="btn btn--ghost" value="later">${esc(p.texts.later)}</button>` +
      `<button type="submit" class="btn" value="record">${esc(p.texts.record)}</button>` +
      `</div></form>`;
    document.body.append(dlg);
    const read = (id: string) => dlg.querySelector<HTMLSelectElement>(`#${id}`)?.value ?? "";
    let record = false;
    dlg.addEventListener("click", (ev) => {
      const btn = (ev.target as Element | null)?.closest<HTMLButtonElement>("button[value]");
      if (btn) record = btn.value === "record";
    });
    // Esc で閉じたときは「あとで」と同じ (アプリのシートは引いて閉じられないので、ここも聞いたことにする)。
    dlg.addEventListener("close", () => {
      const career = read("poll-attrs-career");
      const draft = {
        gender: read("poll-attrs-gender") || null,
        age: read("poll-attrs-age") || null,
        careerStartYear: career ? Number(career) : null,
      };
      dlg.remove();
      resolve({ record, draft });
    });
    dlg.showModal();
  });
}
