/* Small helpers shared by all pages. Text always goes in via textContent, never innerHTML. */

export const $ = (id) => document.getElementById(id);

/** el("p", { class: "small" }, "text", childNode) */
export function el(name, attributes = {}, ...children) {
  const node = document.createElement(name);
  setAll(node, attributes);
  node.append(...children.filter((c) => c !== null && c !== undefined && c !== ""));
  return node;
}

export function svg(name, attributes = {}, ...children) {
  const node = document.createElementNS("http://www.w3.org/2000/svg", name);
  setAll(node, attributes);
  node.append(...children);
  return node;
}

function setAll(node, attributes) {
  for (const [key, value] of Object.entries(attributes)) {
    if (value === undefined || value === null || value === false) continue;
    node.setAttribute(key, value === true ? "" : value);
  }
}

/** External links open in a new tab; only https is accepted. */
export function link(url, ...children) {
  const safe = typeof url === "string" && url.startsWith("https://");
  return safe ? el("a", { href: url, target: "_blank", rel: "noopener noreferrer" }, ...children) : el("span", {}, ...children);
}

export async function loadData(name) {
  const response = await fetch(`data/${name}.json`, { cache: "no-cache" });
  if (!response.ok) throw new Error(`HTTP ${response.status}`);
  const data = await response.json();
  if (data.schema_version !== 1) throw new Error("unbekanntes Datenformat");
  return data;
}

export function showError(error) {
  console.error(error);
  const box = $("error");
  box.textContent = "Die Daten konnten nicht geladen werden. Bitte versuche es später noch einmal.";
  box.hidden = false;
}

const parse = (iso) => new Date(`${iso.slice(0, 10)}T12:00:00`);
export const longDate = (iso) => parse(iso).toLocaleDateString("de-DE", { day: "numeric", month: "long", year: "numeric" });
export const shortDate = (iso) => parse(iso).toLocaleDateString("de-DE", { day: "2-digit", month: "2-digit" });
export const number = (value, digits = 0) =>
  value.toLocaleString("de-DE", { minimumFractionDigits: digits, maximumFractionDigits: digits }).replace("-", "−");
export function signed(value, digits = 1) {
  const text = number(Math.abs(value), digits);
  return `${!/[1-9]/.test(text) ? "±" : value > 0 ? "+" : "−"}${text}`;
}

/** Change in percent, "+7 %"; zero without a sign, for axes. */
export const change = (value, digits = 0) => (value === 0 ? "0" : signed(value, digits)) + "\u00a0%";

/** Buttons of a switch: calls back with the value of the pressed one, first at once. */
export function onSwitch(id, change) {
  const buttons = [...$(id).children];
  for (const button of buttons) {
    button.addEventListener("click", () => {
      for (const b of buttons) b.setAttribute("aria-pressed", b === button);
      change(button.value);
    });
  }
  change(buttons[0].value);
}

export function registerApp() {
  if ("serviceWorker" in navigator && location.protocol === "https:") {
    navigator.serviceWorker.register("sw.js").catch(() => {});
  }
}
