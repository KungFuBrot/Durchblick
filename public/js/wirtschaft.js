import { $, change, el, loadData, longDate, number, onSwitch, registerApp, showError, signed } from "./common.js";
import { panel } from "./chart.js";

const quarter = (p) => `${p.slice(6)}. Quartal ${p.slice(0, 4)}`;
const month = (p) => new Date(`${p}-15T12:00:00`).toLocaleDateString("de-DE", { month: "long", year: "numeric" });
const yearOf = (p) => p.slice(0, 4);

function tile(label, value, note) {
  return el("div", { class: "card tile" }, el("div", { class: "label" }, label), el("div", { class: "value" }, value), el("div", { class: "note" }, note));
}

const same = (p) => p;

/** Growth since the first year in percent. */
const grown = (values) => values.map((v) => v - 100);
const COLORS = { wages: "var(--s1)", pensions: "var(--s3)", output: "var(--s4)" };

function longSection(data) {
  const LINES = [{ key: "wages", name: "Löhne", color: COLORS.wages }, { key: "pensions", name: "Renten", color: COLORS.pensions }];
  const lines = { person: grown(data.gdp_person), worker: grown(data.gdp_worker), wages: grown(data.wage), pensions: grown(data.pension) };
  const now = Object.fromEntries(Object.entries(lines).map(([key, values]) => [key, change(values.at(-1))]));
  const last = data.years.at(-1);
  const euro = (v) => `${number(v)}\u00a0€`;
  const about = (v) => euro(Math.round(v / 10) * 10);
  onSwitch("long-mode", (mode) => {
    if (mode === "euro") {
      panel("long", {
        rows: data.years.map((y, i) => ({ period: String(y), wages: data.wage_month[i], pensions: data.pension_month[i] })), series: LINES, zero: true,
        title: "Liniendiagramm: durchschnittlicher Bruttolohn und Standardrente im Monat seit 1970 in Euro", format: euro, label: same, yearOf: same,
      });
      $("long-note").textContent = `Brutto im Monat, umgerechnet in Preise von ${last}.`;
      $("long-text").textContent = `Ein durchschnittlicher Lohn lag 1970 bei ${about(data.wage_month[0])} im Monat, ${last} bei ${about(data.wage_month.at(-1))}. Eine Rente nach 45 Jahren mit Durchschnittslohn stieg von ${about(data.pension_month[0])} auf ${about(data.pension_month.at(-1))}, alles in heutiger Kaufkraft. `
        + "1991 fällt die Linie der Löhne, weil ab dann Ostdeutschland mitzählt, wo die Löhne niedriger waren.";
      return;
    }
    const person = mode === "person";
    panel("long", {
      rows: data.years.map((y, i) => ({ period: String(y), ...Object.fromEntries(Object.entries(lines).map(([key, values]) => [key, values[i]])) })),
      series: [{ key: mode, name: person ? "Wirtschaft je Einwohner" : "Wirtschaft je Erwerbstätigen", color: COLORS.output }, ...LINES], shortNames: { person: "Wirtschaft", worker: "Wirtschaft" },
      title: `Liniendiagramm: Veränderung der Wirtschaftsleistung ${person ? "je Einwohner" : "je Erwerbstätigen"}, der Löhne und Renten seit 1970 in Prozent`, format: change, axis: change, label: same, yearOf: same,
    });
    $("long-note").textContent = "Veränderung seit 1970 in Prozent, nach Abzug der Inflation.";
    $("long-text").textContent = `Seit 1970 nach Abzug der Inflation: Wirtschaftsleistung ${person ? `je Einwohner ${now.person}` : `je Erwerbstätigen ${now.worker}`}, Löhne ${now.wages}, Renten ${now.pensions}. `
      + (person ? "Ein Teil des Abstands zu den Löhnen entsteht, weil heute ein größerer Teil der Bevölkerung arbeitet, oft in Teilzeit."
        : "Löhne und Wirtschaftsleistung sind heute ähnlich stark gewachsen. In den 2000er-Jahren waren die Löhne deutlich zurückgefallen.")
      + " Die Renten sind seit 1990 nur etwa so stark gestiegen wie die Preise.";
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

function start(data) {
  const growth = data.growth.at(-1);
  const inflation = data.inflation.at(-1);
  const income = data.income.at(-1);
  const labour = data.labour.at(-1);
  const yearAgo = data.labour.find((m) => m.period === `${Number(labour.period.slice(0, 4)) - 1}${labour.period.slice(4)}`);

  // Same four quarters one year earlier; real = after price increases
  const before = data.income.at(-5);
  const real = (income.wages / before.wages / (income.prices / before.prices) - 1) * 100;

  $("tiles").append(
    tile("Wirtschaftswachstum", `${signed(growth.value)}\u00a0%`, `${quarter(growth.period)}, zum Vorquartal`),
    tile("Inflation", `${number(inflation.value, 1)}\u00a0%`, `${month(inflation.period)}, zum Vorjahr`),
    tile("Löhne nach Abzug der Inflation", `${signed(real)}\u00a0%`, `vier Quartale bis ${quarter(income.period)}, zum Vorjahr`),
    tile("Arbeitslose je offene Stelle", number(labour.unemployed / labour.vacancies, 1),
      `${month(labour.period)}${yearAgo ? `, vor einem Jahr ${number(yearAgo.unemployed / yearAgo.vacancies, 1)}` : ""}`));

  panel("growth", {
    rows: data.growth, type: "column", zero: true, title: "Säulendiagramm: Wirtschaftswachstum je Quartal in Prozent",
    series: [{ key: "value", name: "zum Vorquartal", color: "var(--s1)" }],
    format: (v) => `${signed(v)}\u00a0%`, axis: (v, digits) => `${number(v, digits)}\u00a0%`, label: quarter, yearOf,
  });

  const [years, before15] = [data.gdp_years.at(-1), data.gdp_years[0].period];
  $("growth-text").textContent = `Über null wächst die Wirtschaft, darunter schrumpft sie. Von ${before15} bis ${years.period} ist sie preisbereinigt um ${number(years.total - 100, 1)}\u00a0% gewachsen, je Einwohner um ${number(years.person - 100, 1)}\u00a0%.`;

  panel("labour", {
    rows: data.labour, zero: true, title: "Liniendiagramm: Arbeitslose und gemeldete offene Stellen in Deutschland je Monat",
    series: [
      { key: "unemployed", name: "Arbeitslose", color: "var(--s2)" },
      { key: "vacancies", name: "Stellen", color: "var(--s3)" },
    ],
    format: (v) => number(v / 1e6, 2), axis: (v, digits) => number(v / 1e6, digits), unit: 1e6, label: month, yearOf,
  });
  $("labour-text").textContent = `Je weiter die Linien auseinanderliegen, desto schwerer ist es, Arbeit zu finden. Im ${month(labour.period)} waren ${number(labour.unemployed)} Menschen arbeitslos gemeldet. Dem standen ${number(labour.vacancies)} gemeldete offene Stellen gegenüber.`;
  const survey = data.all_vacancies.at(-1);
  $("labour-text").textContent += ` Viele Stellen werden nicht gemeldet: Nach einer Befragung der Betriebe waren es im ${quarter(survey.period)} insgesamt rund ${number(survey.value / 1e6, 1)} Millionen.`;
  $("stand").textContent = `Stand: ${longDate(data.generated_at)}.`;
}

registerApp();
loadData("wirtschaft").then(start).catch(showError);
loadData("rente").then(({ long }) => { longSection(long); shareSection(long); }).catch((error) => { $("long-section").hidden = $("share-section").hidden = true; showError(error); });
