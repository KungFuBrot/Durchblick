/* Government debt: comparison over time, ranking, and debt against GDP of one country. */
import { $, el, number } from "./common.js";
import { chart, dataTable } from "./chart.js";

const START = ["DEU", "FRA", "ITA", "USA", "JPN", "CHN"];
const COLORS = ["var(--s1)", "var(--s2)", "var(--s3)", "var(--s4)", "var(--s5)", "var(--s6)"];
const CURRENCIES = {
  EUR: "Euro", USD: "US-Dollar", JPY: "Yen", CNY: "Yuan", PLN: "Złoty", SEK: "schwedische Kronen", DKK: "dänische Kronen",
  CZK: "tschechische Kronen", RON: "rumänische Lei", HUF: "Forint",
};
const PLURAL = { USA: "Die USA hatten", NLD: "Die Niederlande hatten" };
const yearOf = (p) => p;
const year = (p) => p;
const percent = (v, digits = 1) => `${number(v, digits)}\u00a0%`;

export function debtSection(data) {
  const byCode = new Map(data.countries.map((c) => [c.code, c]));
  const last = data.years.length - 1;
  // Each country keeps its colour while it is shown; a new one takes the free colour.
  const chosen = START.map((code, i) => ({ code, color: COLORS[i] }));

  /* ---------- Over time ---------- */

  function renderTrend() {
    const series = chosen.map(({ code, color }) => ({ key: code, name: byCode.get(code).name, color }));
    const rows = data.years.map((y, i) => ({ period: String(y), ...Object.fromEntries(chosen.map(({ code }) => [code, byCode.get(code).ratio[i]])) }));
    const options = { rows, series, events: ["finance", "corona"], zero: true, format: (v) => percent(v), axis: percent, label: year, yearOf, title: "Liniendiagramm: Staatsschulden in Prozent der Wirtschaftsleistung je Land und Jahr" };
    chart($("debt-trend"), options);
    dataTable($("debt-table"), options);

    const now = chosen.map(({ code }) => byCode.get(code)).sort((a, b) => b.ratio[last] - a.ratio[last]);
    const text = (c) => `${c.name} (${percent(c.ratio[last], 0)})`;
    $("debt-trend-text").textContent = "Bei 100\u00a0% sind die Schulden so hoch wie alles, was ein Land in einem Jahr erwirtschaftet. "
      + (now.length > 1 ? `Von den gezeigten Ländern liegt ${data.years[last]} ${text(now[0])} am höchsten und ${text(now.at(-1))} am niedrigsten.` : `${data.years[last]}: ${text(now[0])}.`);

    $("debt-chips").replaceChildren(...chosen.map(({ code, color }) => {
      const key = el("i", { class: "swatch line" });
      key.style.background = color;
      const { name } = byCode.get(code);
      const chip = el("button", { type: "button", class: "chip", "aria-label": `${name} entfernen`, disabled: chosen.length === 1 }, key, name, el("span", { "aria-hidden": "true" }, "×"));
      chip.addEventListener("click", () => {
        chosen.splice(chosen.findIndex((c) => c.code === code), 1);
        renderTrend();
      });
      return chip;
    }));
    const add = $("debt-add");
    const full = chosen.length === COLORS.length;
    add.disabled = full;
    add.replaceChildren(el("option", { value: "" }, full ? "Höchstens 6 Länder" : "Land hinzufügen"),
      ...countryOptions(data.countries.filter((c) => !chosen.some((s) => s.code === c.code))));
  }
  $("debt-add").addEventListener("change", (event) => {
    const code = event.target.value;
    if (!code) return;
    chosen.push({ code, color: COLORS.find((color) => !chosen.some((c) => c.color === color)) });
    renderTrend();
  });

  /* ---------- Ranking ---------- */

  const METRICS = {
    ratio: { of: (c) => c.ratio[last], text: (v) => percent(v), note: "Schulden in Prozent der jährlichen Wirtschaftsleistung. So lassen sich große und kleine Länder vergleichen. Die gestrichelte Linie zeigt die Grenze von 60\u00a0% aus den EU-Verträgen.", limit: 60 },
    person: { of: (c) => (c.ratio[last] / 100) * c.gdp_usd[last] * 1000 / c.people[last], text: (v) => `${number(Math.round(v / 100) * 100)}\u00a0$`, note: "Schulden je Einwohner in US-Dollar, umgerechnet zum Wechselkurs des Jahres. Reiche Länder stehen hier oft weit oben, weil sie auch mehr verdienen." },
    total: { of: (c) => (c.ratio[last] / 100) * c.gdp_usd[last], text: (v) => (v >= 1000 ? `${number(v / 1000, 1)}\u00a0Bio.\u00a0$` : `${number(v)}\u00a0Mrd.\u00a0$`), note: "Schulden insgesamt in US-Dollar, umgerechnet zum Wechselkurs des Jahres. Große Länder stehen hier fast immer oben. Für einen fairen Vergleich eignet sich der Prozentwert besser." },
  };

  function renderRanking() {
    const metric = METRICS[$("debt-metric").value];
    const rows = data.countries.map((c) => ({ name: c.name, value: metric.of(c), kind: c.code === "DEU" ? "own" : "" }));
    if (metric === METRICS.ratio) rows.push({ name: "EU zusammen", value: data.eu_ratio[last], kind: "group" });
    rows.sort((a, b) => b.value - a.value);
    const max = rows[0].value;
    const host = $("debt-ranking");
    host.style.setProperty("--limit", metric.limit ? metric.limit / max : -1);
    host.classList.toggle("with-limit", Boolean(metric.limit));
    host.replaceChildren(...rows.map(({ name, value, kind }) => {
      const bar = el("i", {});
      bar.style.width = `${(value / max) * 100}%`;
      return el("li", { class: kind }, el("span", { class: "name" }, name), el("span", { class: "track" }, bar), el("span", { class: "number" }, metric.text(value)));
    }));
    $("debt-ranking-note").textContent = metric.note;
  }
  $("debt-metric").addEventListener("change", renderRanking);

  /* ---------- Debt against GDP of one country ---------- */

  function renderCountry() {
    const c = byCode.get($("debt-country").value);
    const real = $("debt-prices").value === "real";
    const [debt, gdp] = [c.debt, c.gdp].map((list) => list.map((v, i) => (v === null || !real ? v : (v / c.deflator[i]) * 100)));
    const large = Math.max(...gdp.filter(Boolean), ...debt.filter(Boolean)) >= 1000;
    const scale = large ? 1000 : 1;
    const unit = `${large ? "Billionen" : "Milliarden"} ${CURRENCIES[c.currency]}`;
    const amount = (v) => number(v / scale, v / scale >= 100 ? 0 : v / scale >= 10 ? 1 : 2);
    chart($("debt-country-chart"), {
      rows: data.years.map((y, i) => ({ period: String(y), debt: debt[i], gdp: gdp[i] })), events: c.code === "DEU" ? undefined : ["finance", "corona"],
      series: [{ key: "gdp", name: "Wirtschaftsleistung", color: "var(--s1)" }, { key: "debt", name: "Schulden", color: "var(--s2)" }],
      zero: true, shortNames: { gdp: "Leistung" },
      format: amount, axis: (v, digits) => number(v / scale, digits), unit: scale, label: year, yearOf,
      title: `Liniendiagramm: Schulden und Wirtschaftsleistung von ${c.name} in ${unit}`,
    });
    $("debt-country-unit").textContent = `In ${unit}, ${real ? `in Preisen von ${data.years[last]}. Die Inflation ist also herausgerechnet` : "in den Preisen des jeweiligen Jahres"}.`;
    const share = c.ratio[last];
    $("debt-country-text").textContent = `${PLURAL[c.code] ?? `${c.name} hatte`} ${data.years[last]} Schulden von ${amount(c.debt[last])} ${unit}. Die Wirtschaftsleistung lag bei ${amount(c.gdp[last])} ${unit}. `
      + `Die Schulden entsprechen damit ${number(share)}\u00a0% der Leistung eines Jahres, also dem Wert von etwa ${number(share / 100 * 12, share < 100 ? 1 : 0)} Monaten.`;
  }
  $("debt-country").append(...countryOptions(data.countries));
  $("debt-country").value = "DEU";
  $("debt-country").addEventListener("change", renderCountry);
  $("debt-prices").addEventListener("change", renderCountry);

  for (const node of document.querySelectorAll("[data-debt-year]")) node.textContent = data.years[last];
  renderTrend();
  renderRanking();
  renderCountry();
}

function countryOptions(countries) {
  const list = (eu) => countries.filter((c) => c.eu === eu).sort((a, b) => a.name.localeCompare(b.name, "de")).map((c) => el("option", { value: c.code }, c.name));
  return [el("optgroup", { label: "EU" }, ...list(true)), el("optgroup", { label: "Weitere" }, ...list(false))].filter((g) => g.childElementCount);
}
