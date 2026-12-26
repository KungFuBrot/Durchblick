/* Benefits check: reads the form, runs the rules, shows the result.
 *
 * Privacy: nothing here stores or sends anything. The page's Content-Security-Policy
 * (connect-src 'none', form-action 'none') blocks connections even if code tried to. */
import { $, el, link, longDate, svg } from "./common.js";
import { PARAMS, check } from "./rules.js";

const form = $("form");
const situation = () => [...document.querySelectorAll("#situation input:checked")].map((i) => i.value);

/* ---------- Form: only show what matters ---------- */

function syncChildren() {
  const count = Number($("childCount").value);
  const box = $("ages");
  while (box.children.length > count) box.lastChild.remove();
  while (box.children.length < count) {
    const n = box.children.length + 1;
    box.append(el("div", { class: "field" }, el("label", { for: `child${n}` }, `Kind ${n}`),
      el("input", { type: "number", id: `child${n}`, inputmode: "numeric", min: 0, max: 24 })));
  }
}

function sync() {
  const partner = $("partner").value === "1";
  const children = Number($("childCount").value);
  const now = new Set(situation());
  const housing = $("housing").value;
  for (const node of document.querySelectorAll("[data-partner]")) node.hidden = !partner;
  $("children").hidden = !children;
  document.querySelector("[data-single]").hidden = partner;
  document.querySelector("[data-insured]").hidden = !now.has("unemployed");
  document.querySelector("[data-care]").hidden = !now.has("care");
  for (const node of document.querySelectorAll("[data-housing]")) node.hidden = housing === "none";
  $("rentLabel").textContent = housing === "own" ? "Belastung mit Nebenkosten" : "Miete mit Nebenkosten";
  $("rentHint").textContent = housing === "own" ? "Kreditrate, Grundsteuer, Instandhaltung" : "im Monat, ohne Heizung und Strom";
}

/* ---------- Read and check the input ---------- */

function read() {
  const partner = $("partner").value === "1";
  const housing = $("housing").value;
  const list = situation();
  const value = (id) => $(id).value;
  return {
    age: value("age"), partner, partnerAge: value("partnerAge"),
    children: [...document.querySelectorAll("#ages input")].map((i) => i.value),
    maintenanceMissing: !partner && $("maintenanceMissing").checked,
    situation: list.filter((s) => s !== "insured12" || list.includes("unemployed")),
    careLevel: list.includes("care") ? value("careLevel") : 0,
    housing, coldRent: housing === "none" ? 0 : value("coldRent"), heating: housing === "none" ? 0 : value("heating"),
    rentLevel: value("rentLevel"),
    gross: value("gross"), net: value("net"),
    partnerGross: value("partnerGross"), partnerNet: value("partnerNet"),
    pension: value("pension"), otherIncome: value("otherIncome"), assets: value("assets"),
  };
}

function problems(input) {
  const list = [];
  const outside = (v, low, high) => v === "" || Number(v) < low || Number(v) > high;
  if (outside(input.age, 15, 110)) list.push(["age", "Bitte gib dein Alter an (15 bis 110)."]);
  if (input.partner && outside(input.partnerAge, 15, 110)) list.push(["partnerAge", "Bitte gib das Alter deiner Partnerin oder deines Partners an."]);
  input.children.forEach((age, i) => { if (outside(age, 0, 24)) list.push([`child${i + 1}`, `Bitte gib das Alter von Kind ${i + 1} an (0 bis 24).`]); });
  if (input.housing !== "none" && !(Number(input.coldRent) > 0)) list.push(["coldRent", "Bitte gib deine Wohnkosten an oder wähle „ohne eigene Wohnkosten“."]);
  if (Number(input.net) > Number(input.gross)) list.push(["gross", "Der Bruttolohn muss mindestens so hoch sein wie der Nettolohn."]);
  if (Number(input.gross) > 633 && input.net === "") list.push(["net", "Bitte gib auch deinen Nettolohn an."]);
  if (input.partner && Number(input.partnerNet) > Number(input.partnerGross)) list.push(["partnerGross", "Der Bruttolohn muss mindestens so hoch sein wie der Nettolohn."]);
  if (input.partner && Number(input.partnerGross) > 633 && input.partnerNet === "") list.push(["partnerNet", "Bitte gib auch den Nettolohn deiner Partnerin oder deines Partners an."]);
  for (const input of form.querySelectorAll('input[type="number"]')) {
    if (input.validity.badInput || Number(input.value) < 0) list.push([input.id, "Bitte gib nur positive Zahlen ein."]);
  }
  return list;
}

/* ---------- Result ---------- */

const GROUPS = {
  likely: ["Wahrscheinlich ja", "var(--good)", "M7 12.5l3.5 3.5L17 8.5"],
  maybe: ["Lohnt sich zu prüfen", "var(--warn)", "M9.5 9.5a2.5 2.5 0 114 2c-1 .7-1.5 1.2-1.5 2.3M12 17v.1"],
  have: ["Bekommst du schon", "var(--good)", "M7 12.5l3.5 3.5L17 8.5"],
  unlikely: ["Eher nicht", "var(--muted)", "M8 12h8"],
};

function icon(color, path) {
  return svg("svg", { viewBox: "0 0 24 24", fill: "none", stroke: color, "stroke-width": 2, "stroke-linecap": "round", "stroke-linejoin": "round", "aria-hidden": "true" },
    svg("circle", { cx: 12, cy: 12, r: 10.5, "stroke-width": 1.5 }), svg("path", { d: path }));
}

function card(result) {
  return el("article", { class: "card benefit" },
    el("h3", {}, result.name), el("div", { class: "amount" }, result.amount),
    el("ul", {}, ...result.reasons.map((r) => el("li", {}, r))),
    el("p", { class: "links" }, ...(result.link ? [link(result.link, "Informationen und Antrag"), ` · ${result.law}`] : [])));
}

function show(results) {
  const nodes = [];
  for (const [status, [title, color, path]] of Object.entries(GROUPS)) {
    const group = results.filter((r) => r.status === status);
    if (!group.length) continue;
    const cards = group.map(card);
    if (status === "unlikely") {
      nodes.push(el("details", {}, el("summary", {}, `${title} (${group.length})`), ...cards));
    } else {
      nodes.push(el("h3", { class: "group-title" }, icon(color, path), title), ...cards);
    }
  }
  $("list").replaceChildren(...nodes);
  $("results-note").textContent = `Rechtsstand ${PARAMS.validFor}, geprüft am ${longDate(PARAMS.asOf)}. Beträge sind grobe Schätzungen.`;
  $("results").hidden = false;
  $("results").focus({ preventScroll: true });
  $("results").scrollIntoView();
}

function clear() {
  form.reset();
  syncChildren();
  sync();
  $("error").hidden = true;
  $("results").hidden = true;
  $("list").replaceChildren();
}

form.addEventListener("input", () => { syncChildren(); sync(); $("results").hidden = true; });
form.addEventListener("submit", (event) => {
  event.preventDefault();
  const input = read();
  const [first] = problems(input);
  $("error").hidden = !first;
  if (first) {
    $("error").textContent = first[1];
    $("results").hidden = true;
    $(first[0]).focus();
    return;
  }
  show(check(input).results);
});
$("clear").addEventListener("click", () => { clear(); scrollTo({ top: 0 }); });
// Browsers may bring back form values and whole pages after "back": start empty instead.
addEventListener("pageshow", clear);
addEventListener("pagehide", clear);

$("stand").textContent = `Rechtsstand geprüft am ${longDate(PARAMS.asOf)}.`;
