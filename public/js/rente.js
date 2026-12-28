/* Generations and pensions: age groups, and what the figures say about two views of the debate. */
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
      events: [], // these events did not change the age groups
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
  facts(total, data.people, data.long);
  $("stand").textContent = `Stand: ${longDate(data.generated_at)}.`;
}

registerApp();
loadData("rente").then(start).catch(showError);
