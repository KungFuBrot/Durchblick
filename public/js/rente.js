/* Generations and pensions: age groups, growth since 1970, and the share of labour. */
import { $, el, loadData, longDate, number, onSwitch, registerApp, showError } from "./common.js";
import { panel } from "./chart.js";

const same = (p) => p;

function peopleSection(data) {
  const at = (year) => data.years.indexOf(year);
  const [known, end] = [data.last_known, data.years.at(-1)];
  const total = (age, year) => data[age].young[at(year)] + data[age].old[at(year)];
  const SERIES = [
    { key: "total", name: "Zusammen", color: "var(--s1)" }, { key: "old", name: "Ältere", color: "var(--s2)" }, { key: "young", name: "Kinder und Jugendliche", color: "var(--s3)" },
  ];
  onSwitch("people-mode", (age) => {
    const { young, old, low, high } = data[age];
    panel("people", {
      rows: data.years.map((y, i) => ({ period: String(y), total: young[i] + old[i], old: old[i], young: young[i] })), series: SERIES, zero: true, projected: String(known),
      title: `Liniendiagramm: Kinder und Ältere je 100 Menschen im Erwerbsalter, Altersgrenze ${age} Jahre`,
      format: (v) => number(v, 1), label: same, yearOf: same, shortNames: { young: "Junge" },
    });
    const n = (year) => number(total(age, year));
    $("people-note").textContent = `Auf 100 Menschen zwischen 20 und ${age - 1} Jahren kommen so viele unter 20 und so viele ab ${age} Jahren.`;
    $("people-text").textContent = `1970 kamen auf 100 Menschen im Erwerbsalter ${n(1970)} Jüngere und Ältere, ${known} waren es ${n(known)}, ${end} werden es voraussichtlich ${n(end)} sein. `
      + "Früher waren die meisten davon Kinder, künftig sind die meisten Ältere.";
    $("people-range").textContent = `Je nach Annahme liegt die Summe ${end} zwischen ${number(low)} und ${number(high)}.`;
  });
  return total;
}

function longSection(data) {
  const last = data.years.length - 1;
  const rows = data.years.map((y, i) => ({ period: String(y), person: data.gdp_person[i], worker: data.gdp_worker[i], wage: data.wage[i], pension: data.pension[i] }));
  const times = (v) => `${number(v / 100, 1)}-Fache`;
  onSwitch("long-mode", (mode) => {
    const person = mode === "person";
    panel("long", {
      rows, title: `Liniendiagramm: Wirtschaftsleistung ${person ? "je Einwohner" : "je Erwerbstätigen"}, Löhne und Standardrente, Jahr 1970 gleich 100`,
      series: [{ key: mode, name: person ? "Wirtschaft je Einwohner" : "Wirtschaft je Erwerbstätigen", color: "var(--s4)" }, { key: "wage", name: "Löhne", color: "var(--s1)" }, { key: "pension", name: "Standardrente", color: "var(--s3)" }],
      format: (v) => number(v), label: same, yearOf: same, shortNames: { person: "Wirtschaft", worker: "Wirtschaft", pension: "Rente" },
    });
    const now = rows[last];
    $("long-text").textContent = person
      ? `Seit 1970 stieg die Wirtschaftsleistung je Einwohner auf das ${times(now.person)}, die Löhne auf das ${times(now.wage)}, die Standardrente auf das ${times(now.pension)}. `
        + "Ein Teil des Abstands zu den Löhnen entsteht, weil heute ein größerer Teil der Bevölkerung arbeitet, oft in Teilzeit."
      : `Je Erwerbstätigen liegen Wirtschaftsleistung (${number(now.worker)}) und Löhne (${number(now.wage)}) heute nahe beieinander. In den 2000er-Jahren waren die Löhne deutlich zurückgefallen. `
        + `Die Standardrente (${number(now.pension)}) hat dagegen etwa dieselbe Kaufkraft wie 1990 (${number(data.pension[data.years.indexOf(1990)])}).`;
  });
}

function shareSection(data) {
  const values = data.labour_share;
  const [last, high, low] = [values.length - 1, values.indexOf(Math.max(...values)), values.indexOf(Math.min(...values))];
  const text = (v) => `${number(v)}\u00a0%`;
  panel("share", {
    rows: data.years.map((y, i) => ({ period: String(y), value: values[i] })), series: [{ key: "value", name: "Anteil der Beschäftigten", color: "var(--s1)" }],
    title: "Liniendiagramm: Anteil der Arbeitseinkommen an der Wirtschaftsleistung", format: (v) => `${number(v, 1)}\u00a0%`, axis: (v, digits) => `${number(v, digits)}\u00a0%`, label: same, yearOf: same, shortNames: { value: "" },
  });
  $("share-text").textContent = `Von 100 € Wirtschaftsleistung gehen ${data.years[last]} rund ${number(values[last])}\u00a0€ an die Menschen, die dafür arbeiten. Am höchsten war der Anteil ${data.years[high]} mit ${text(values[high])}, `
    + `am niedrigsten ${data.years[low]} mit ${text(values[low])}. Seitdem ist er wieder gestiegen, aber nicht auf den alten Stand.`;
}

/** What the figures say about both views, for and against. */
function facts(total, people, long) {
  const end = people.years.at(-1);
  const at = (key, year) => long[key][long.years.indexOf(year)];
  const last = long.years.at(-1);
  const n = (age, year) => number(total(age, year));
  $("facts").append(
    el("li", {}, `Bei Rente ab 67 kommen ${end} auf 100 Menschen im Erwerbsalter ${n("67", end)} Jüngere und Ältere. 1970 waren es ${n("65", 1970)}, damals mit Rente ab 65. Das ist ähnlich viel. Mit gleicher Altersgrenze liegt ${end} deutlich höher: ${n("65", end)} statt ${n("65", 1970)}.`),
    el("li", {}, `Die Zahl der Älteren je 100 Menschen im Erwerbsalter steigt in jedem Fall: von ${number(people["67"].old[people.years.indexOf(people.last_known)])} auf ${number(people["67"].old.at(-1))}, auch bei Rente ab 67. Für die Rentenkasse zählt vor allem diese Zahl.`),
    el("li", {}, `Die Standardrente stieg seit 1990 nur etwa so stark wie die Preise. Die Löhne stiegen stärker: nach Abzug der Inflation um ${number((at("wage", last) / at("wage", 1990) - 1) * 100)}\u00a0%. Das liegt vor allem an Reformen, die den Anstieg der Beiträge begrenzen sollten.`),
    el("li", {}, `Der Anteil der Beschäftigten an der Wirtschaftsleistung ist niedriger als 1970 (${number(at("labour_share", last))} statt ${number(at("labour_share", 1970))}\u00a0%), aber höher als ${long.years[long.labour_share.indexOf(Math.min(...long.labour_share))]}.`));
}

function start(data) {
  const total = peopleSection(data.people);
  longSection(data.long);
  shareSection(data.long);
  facts(total, data.people, data.long);
  $("stand").textContent = `Stand: ${longDate(data.generated_at)}.`;
}

registerApp();
loadData("rente").then(start).catch(showError);
