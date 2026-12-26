import { $, el, loadData, longDate, number, registerApp, showError, signed } from "./common.js";
import { chart, dataTable } from "./chart.js";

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

/** Buttons of a switch: calls back with the value of the pressed one, first at once. */
function onSwitch(id, change) {
  const buttons = [...$(id).children];
  for (const button of buttons) {
    button.addEventListener("click", () => {
      for (const b of buttons) b.setAttribute("aria-pressed", b === button);
      change(button.value);
    });
  }
  change(buttons[0].value);
}
const same = (p) => p;

function incomeSection(years) {
  const last = years.at(-1);
  const LINES = [
    { key: "wages", name: "Löhne", color: "var(--s1)" }, { key: "profits", name: "Gewinne", color: "var(--s2)" }, { key: "pensions", name: "Renten", color: "var(--s3)" },
  ];
  onSwitch("income-mode", (mode) => {
    const real = mode === "real";
    const value = (row, key) => (real ? (row[key] / row.prices) * 100 : row[key]);
    panel("income", {
      rows: years.map((r) => ({ period: r.period, prices: r.prices, ...Object.fromEntries(LINES.map(({ key }) => [key, value(r, key)])) })),
      series: real ? LINES : [...LINES, { key: "prices", name: "Preise", color: "var(--s4)" }],
      title: `Liniendiagramm: Löhne, Gewinne und Renten ${real ? "nach Abzug der Inflation" : "und Preise"}, Jahr 2015 gleich 100`,
      format: (v, axis) => number(v, axis ? 0 : 1), label: same, yearOf: same,
    });
    const change = (key) => `${signed(value(last, key) - 100, 0)} %`;
    $("income-note").textContent = real ? "Jahr 2015 = 100, nach Abzug der Inflation. So viel kann man sich davon leisten." : "Jahr 2015 = 100, in Euro und Cent ohne Rücksicht auf die Preise.";
    $("income-text").textContent = `Von 2015 bis ${last.period}: Löhne ${change("wages")}, Renten ${change("pensions")}, Gewinne ${change("profits")}`
      + (real ? ", jeweils nach Abzug der Inflation. Gewinne schwanken von Jahr zu Jahr stark." : `. Die Preise stiegen um ${number(last.prices - 100)} %.`);
  });
}

function sizesSection(data) {
  const last = data.years.length - 1;
  const SIZES = [{ key: "small", name: "Klein und mittel", color: "var(--s3)" }, { key: "large", name: "Groß", color: "var(--s2)" }];
  onSwitch("sizes-mode", (mode) => {
    const margin = mode === "margin";
    const value = (key, i) => (margin ? (data[key].profit[i] / data[key].turnover[i]) * 100 : (data[key].profit[i] / data.deflator[i]) * 100);
    const text = (v) => (margin ? `${number(v, 1)}\u00a0€` : `${number(v)}\u00a0Mrd.\u00a0€`);
    panel("sizes", {
      rows: data.years.map((y, i) => ({ period: String(y), small: value("small", i), large: value("large", i) })), series: SIZES, zero: true,
      title: `Liniendiagramm: Gewinne kleiner und großer Unternehmen ${margin ? "je 100 Euro Umsatz" : "in Milliarden Euro"}`,
      format: (v, axis) => (axis ? number(v) : text(v)), label: same, yearOf: same, shortNames: { small: "Klein" },
    });
    $("sizes-note").textContent = margin ? "So viel Euro Gewinn vor Steuern bleiben von 100 € Umsatz." : `Gewinne vor Steuern in Milliarden Euro, in Preisen von ${data.price_year}.`;
    $("sizes-text").textContent = margin
      ? `${data.years[last]} blieben kleinen und mittleren Unternehmen ${text(value("small", last))} von 100 € Umsatz, großen ${text(value("large", last))}.`
      : `${data.years[last]} verdienten kleine und mittlere Unternehmen zusammen ${text(value("small", last))}, große ${text(value("large", last))}.`;
  });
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

  incomeSection(data.income_years);

  panel("growth", {
    rows: data.growth, type: "column", zero: true, title: "Säulendiagramm: Wirtschaftswachstum je Quartal in Prozent",
    series: [{ key: "value", name: "zum Vorquartal", color: "var(--s1)" }],
    format: (v, axis) => (axis ? `${number(v)} %` : `${signed(v)} %`), label: quarter, yearOf,
  });

  const [years, before15] = [data.gdp_years.at(-1), data.gdp_years[0].period];
  $("growth-text").textContent = `Seit ${before15} ist die Wirtschaft bis ${years.period} preisbereinigt um ${number(years.total - 100, 1)} % gewachsen, je Einwohner um ${number(years.person - 100, 1)} %.`;

  panel("labour", {
    rows: data.labour, zero: true, title: "Liniendiagramm: Arbeitslose und gemeldete offene Stellen in Deutschland je Monat",
    series: [
      { key: "unemployed", name: "Arbeitslose", color: "var(--s2)" },
      { key: "vacancies", name: "Stellen", color: "var(--s3)" },
    ],
    format: (v, axis) => number(v / 1e6, axis ? 1 : 2), label: month, yearOf,
  });
  $("labour-text").textContent = `Im ${month(labour.period)} waren ${number(labour.unemployed)} Menschen arbeitslos gemeldet. Dem standen ${number(labour.vacancies)} gemeldete offene Stellen gegenüber.`;
  const survey = data.all_vacancies.at(-1);
  $("labour-text").textContent += ` Viele Stellen werden nicht gemeldet: Nach einer Befragung der Betriebe waren es im ${quarter(survey.period)} insgesamt rund ${number(survey.value / 1e6, 1)} Millionen.`;
  $("stand").textContent = `Stand: ${longDate(data.generated_at)}.`;
}

registerApp();
loadData("wirtschaft").then(start).catch(showError);
loadData("gewinne").then(sizesSection).catch((error) => { $("sizes-section").hidden = true; showError(error); });
