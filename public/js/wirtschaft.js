import { $, el, loadData, longDate, number, registerApp, showError, signed } from "./common.js";
import { chart, dataTable } from "./chart.js";
import { debtSection } from "./schulden.js";

const quarter = (p) => `${p.slice(6)}. Quartal ${p.slice(0, 4)}`;
const month = (p) => new Date(`${p}-15T12:00:00`).toLocaleDateString("de-DE", { month: "long", year: "numeric" });
const yearOf = (p) => p.slice(0, 4);

function tile(label, value, note) {
  return el("div", { class: "card tile" }, el("div", { class: "label" }, label), el("div", { class: "value" }, value), el("div", { class: "note" }, note));
}

function panel(name, options) {
  chart($(name), options);
  dataTable($(`${name}-table`), options);
}

function start(data) {
  const growth = data.growth.at(-1);
  const inflation = data.inflation.at(-1);
  const income = data.income.at(-1);
  const labour = data.labour.at(-1);
  const yearAgo = data.labour.find((m) => m.period === `${Number(labour.period.slice(0, 4)) - 1}${labour.period.slice(4)}`);

  // Same four quarters one year earlier; real = after price increases
  const before = data.income.at(-5);
  const change = (key) => (income[key] / before[key] - 1) * 100;
  const real = ((1 + change("wages") / 100) / (1 + change("prices") / 100) - 1) * 100;

  $("tiles").append(
    tile("Wirtschaftswachstum", `${signed(growth.value)} %`, `${quarter(growth.period)}, zum Vorquartal`),
    tile("Inflation", `${number(inflation.value, 1)} %`, `${month(inflation.period)}, zum Vorjahr`),
    tile("Löhne nach Abzug der Inflation", `${signed(real)} %`, `vier Quartale bis ${quarter(income.period)}, zum Vorjahr`),
    tile("Arbeitslose je offene Stelle", number(labour.unemployed / labour.vacancies, 1),
      `${month(labour.period)}${yearAgo ? `, vor einem Jahr ${number(yearAgo.unemployed / yearAgo.vacancies, 1)}` : ""}`));

  panel("income", {
    rows: data.income, title: "Liniendiagramm: Löhne, Renten, Gewinne und Preise, Jahr 2015 gleich 100",
    series: [
      { key: "wages", name: "Löhne", color: "var(--s1)" },
      { key: "profits", name: "Gewinne", color: "var(--s2)" },
      { key: "pensions", name: "Renten", color: "var(--s3)" },
      { key: "prices", name: "Preise", color: "var(--s4)" },
    ],
    format: (v, axis) => number(v, axis ? 0 : 1), label: (p) => `vier Quartale bis ${quarter(p)}`, yearOf,
  });
  $("income-text").textContent = `Seit 2015 sind die Löhne je Beschäftigten um ${number(income.wages - 100)} %, die Renten um ${number(income.pensions - 100)} % und die Gewinne um ${number(income.profits - 100)} % gestiegen. Die Preise stiegen um ${number(income.prices - 100)} %.`;

  panel("growth", {
    rows: data.growth, type: "column", zero: true, title: "Säulendiagramm: Wirtschaftswachstum je Quartal in Prozent",
    series: [{ key: "value", name: "zum Vorquartal", color: "var(--s1)" }],
    format: (v, axis) => (axis ? `${number(v)} %` : `${signed(v)} %`), label: quarter, yearOf,
  });

  panel("labour", {
    rows: data.labour, zero: true, title: "Liniendiagramm: Arbeitslose und gemeldete offene Stellen in Deutschland je Monat",
    series: [
      { key: "unemployed", name: "Arbeitslose", color: "var(--s2)" },
      { key: "vacancies", name: "Stellen", color: "var(--s3)" },
    ],
    format: (v, axis) => number(v / 1e6, axis ? 1 : 2), label: month, yearOf,
  });
  $("labour-text").textContent = `Im ${month(labour.period)} waren ${number(labour.unemployed)} Menschen arbeitslos gemeldet. Dem standen ${number(labour.vacancies)} gemeldete offene Stellen gegenüber.`;
  $("stand").textContent = `Stand: ${longDate(data.generated_at)}.`;
}

registerApp();
loadData("wirtschaft").then(start).catch(showError);
loadData("schulden").then(debtSection).catch((error) => { $("debt").hidden = true; showError(error); });
