import { $, change, el, loadData, longDate, number, onSwitch, registerApp, showError, signed } from "./common.js";
import { panel, sharePercent, splitBars } from "./chart.js";

const quarter = (p) => `${p.slice(6)}. Quartal ${p.slice(0, 4)}`;
const month = (p) => new Date(`${p}-15T12:00:00`).toLocaleDateString("de-DE", { month: "long", year: "numeric" });
const yearOf = (p) => p.slice(0, 4);

function tile(label, value, note) {
  return el("div", { class: "card tile" }, el("div", { class: "label" }, label), el("div", { class: "value" }, value), el("div", { class: "note" }, note));
}

const same = (p) => p;

/** Growth since the first year in percent; `prices` takes inflation out. */
const grown = (values, prices) => values.map((v, i) => (prices ? (v / prices[i]) * 100 : v) - 100);
const COLORS = { wages: "var(--s1)", profits: "var(--s2)", pensions: "var(--s3)", output: "var(--s4)", turnover: "var(--s4)" };
const SHORT = { profits: "Gewinne", world: "Gewinne" }; // at the end of the lines
const PERCENT = { format: (v) => change(v, 1), axis: change, label: same, yearOf: same };

function incomeSection(years, amounts) {
  const last = years.at(-1);
  const LINES = [{ key: "wages", name: "Löhne" }, { key: "profits", name: "Reine Gewinne" }, { key: "pensions", name: "Renten" }].map((s) => ({ ...s, color: COLORS[s.key] }));
  const GROWTH = [...LINES, { key: "turnover", name: "Umsatz der Unternehmen", color: COLORS.turnover }];
  const real = (key) => grown(years.map((r) => r[key]), years.map((r) => r.prices));
  const lines = { wages: real("wages"), profits: real("profits_world"), pensions: real("pensions"), turnover: real("turnover") };
  const price = new Map(years.map((r) => [r.period, last.prices / r.prices]));
  const euros = amounts.map((r) => ({ period: r.period, ...Object.fromEntries(LINES.map(({ key }) => [key, r[key] === null ? null : r[key] * price.get(r.period)])) }));
  const billions = (v) => `${number(v)}\u00a0Mrd.\u00a0€`;
  const nominal = (key) => change(last[key] - 100);
  $("income-nominal").textContent = `Mit Inflation sind es: Löhne ${nominal("wages")}, Renten ${nominal("pensions")}, Gewinne ${nominal("profits_world")}, Preise ${nominal("prices")}.`;
  onSwitch("income-mode", (mode) => {
    if (mode === "change") {
      panel("income", {
        ...PERCENT, series: GROWTH, shortNames: { ...SHORT, turnover: "Umsatz" }, rows: years.map((r, i) => ({ period: r.period, ...Object.fromEntries(GROWTH.map(({ key }) => [key, lines[key][i]])) })),
        title: "Liniendiagramm: Veränderung der Löhne, Gewinne, Renten und des Umsatzes seit 2015 in Prozent, nach Abzug der Inflation",
      });
      const now = (key) => change(lines[key].at(-1));
      $("h-income").textContent = "So haben sich Löhne, Renten und Gewinne verändert";
      $("income-note").textContent = "Veränderung seit 2015 in Prozent, nach Abzug der Inflation. Reine Gewinne: was nach allen Kosten übrig bleibt, im In- und Ausland.";
      $("income-text").textContent = `Von 2015 bis ${last.period}: Löhne ${now("wages")}, Renten ${now("pensions")}, Umsatz der Unternehmen ${now("turnover")}, reine Gewinne ${now("profits")}, jeweils nach Abzug der Inflation. `
        + `Die Linien zeigen nur, was gewachsen ist, nicht was größer ist. Das siehst du unter „In Euro“. Zählt man nur die Gewinne im Inland, sind es ${change(real("profits").at(-1))}.`;
      return;
    }
    panel("income", {
      rows: euros, series: LINES, shortNames: SHORT, zero: true, format: billions, label: same, yearOf: same,
      title: "Liniendiagramm: Löhne, Gewinne und Renten zusammen in Milliarden Euro",
    });
    const [now, sums, paid] = [amounts.at(-1), euros.at(-1), euros.findLast((r) => r.pensions !== null)];
    $("h-income").textContent = "So groß sind Löhne, Renten und Gewinne";
    $("income-note").textContent = `Alle zusammen, in Milliarden Euro, in Preisen von ${last.period}.`;
    $("income-text").textContent = `${now.period} bekamen ${number(now.employees)} Millionen Arbeitnehmer zusammen ${billions(sums.wages)} Lohn, im Schnitt rund ${number(Math.round((now.wages / now.employees) * 10) * 100)}\u00a0€ brutto im Jahr. `
      + `Die reinen Gewinne der Unternehmen lagen bei ${billions(sums.profits)}. Renten und Pensionen machten ${paid.period} rund ${billions(paid.pensions)} aus. `
      + "Die Löhne sind zusammen viel größer, weil so viele Menschen davon leben. Gewinn ist nur, was den Unternehmen nach Löhnen, Material und Verschleiß übrig bleibt.";
  });
}

function costSection(split) {
  splitBars("costs", [
    { key: "purchases", name: "Material, Energie und Dienste", color: "#3d4557" }, { key: "wages", name: "Löhne", color: COLORS.wages },
    { key: "wear", name: "Verschleiß", color: "#5f6a80" }, { key: "profit", name: "Reiner Gewinn", color: COLORS.profits },
  ], [{ name: `100\u00a0€ Umsatz, ${split.year}`, values: split, ends: ["wages", "profit"] }]);
  $("costs-text").textContent = `Von 100\u00a0€ Umsatz blieben den Unternehmen ${split.year} rund ${number(split.profit)}\u00a0€ als reiner Gewinn. ${number(split.purchases)}\u00a0€ gingen an Lieferanten, ${number(split.wages)}\u00a0€ an die Beschäftigten, `
    + `${number(split.wear)}\u00a0€ kostete der Verschleiß von Maschinen und Gebäuden. Vom reinen Gewinn gehen noch Zinsen und Steuern ab.`;
}

function sharesSection(data) {
  const last = data.years.length - 1;
  const LINES = [{ key: "shares", name: "Aktienkurse", color: "var(--s1)" }, { key: "world", name: "Reine Gewinne", color: COLORS.profits }];
  const [home, abroad] = [data.home_billion, data.abroad_billion];
  const share = (i) => `${number((abroad[i] / (home[i] + abroad[i])) * 100)}\u00a0%`;
  onSwitch("shares-mode", (mode) => {
    const real = mode === "real";
    const lines = Object.fromEntries(LINES.map(({ key }) => [key, grown(data[key], real && data.prices)]));
    panel("shares", {
      ...PERCENT, series: LINES, rows: data.years.map((y, i) => ({ period: String(y), shares: lines.shares[i], world: lines.world[i] })), shortNames: { ...SHORT, shares: "Aktien" },
      title: `Liniendiagramm: Veränderung deutscher Aktienkurse und Gewinne seit 2015 in Prozent, ${real ? "nach Abzug der Inflation" : "mit Inflation"}`,
    });
    const now = (key) => change(lines[key][last]);
    $("shares-note").textContent = `Veränderung seit 2015 in Prozent, ${real ? "nach Abzug der Inflation" : "mit Inflation"}. Aktienkurse ohne Dividenden, Gewinne aller Kapitalgesellschaften im In- und Ausland.`;
    $("shares-text").textContent = `Von 2015 bis ${data.years[last]}: Aktienkurse ${now("shares")}, reine Gewinne ${now("world")}. `
      + (real ? `Ohne Inflation und Dividenden sind Aktien also viel weniger gestiegen als der DAX. ${data.years[last]} verdienten die Unternehmen ${number(home[last])}\u00a0Mrd.\u00a0€ im Inland und ${number(abroad[last])}\u00a0Mrd.\u00a0€ im Ausland. Der Anteil des Auslands stieg seit 2015 von ${share(0)} auf ${share(last)}.`
        : `Die Preise stiegen um ${number(data.prices[last] - 100)}\u00a0%. Erst wenn man sie abzieht, sieht man, was wirklich dazukam.`);
  });
}

function longSection(data) {
  const lines = { person: data.gdp_person, worker: data.gdp_worker, wages: data.wage, pensions: data.pension, profits: data.profit };
  for (const key of Object.keys(lines)) lines[key] = grown(lines[key]);
  const rows = data.years.map((y, i) => ({ period: String(y), ...Object.fromEntries(Object.entries(lines).map(([key, values]) => [key, values[i]])) }));
  const now = Object.fromEntries(Object.entries(lines).map(([key, values]) => [key, change(values.at(-1))]));
  onSwitch("long-mode", (mode) => {
    const person = mode === "person";
    panel("long", {
      ...PERCENT, format: change, rows, shortNames: { ...SHORT, person: "Wirtschaft", worker: "Wirtschaft" },
      title: `Liniendiagramm: Veränderung der Wirtschaftsleistung ${person ? "je Einwohner" : "je Erwerbstätigen"}, der Löhne, Renten und Gewinne seit 1970 in Prozent`,
      series: [{ key: mode, name: person ? "Wirtschaft je Einwohner" : "Wirtschaft je Erwerbstätigen", color: COLORS.output }, { key: "wages", name: "Löhne", color: COLORS.wages },
        { key: "profits", name: "Reine Gewinne", color: COLORS.profits }, { key: "pensions", name: "Renten", color: COLORS.pensions }],
    });
    $("long-text").textContent = `Seit 1970 nach Abzug der Inflation: Wirtschaftsleistung ${person ? `je Einwohner ${now.person}` : `je Erwerbstätigen ${now.worker}`}, Löhne ${now.wages}, Standardrente ${now.pensions}, reine Gewinne ${now.profits}. `
      + (person ? "Ein Teil des Abstands zu den Löhnen entsteht, weil heute ein größerer Teil der Bevölkerung arbeitet, oft in Teilzeit. "
        : "Löhne und Wirtschaftsleistung sind heute ähnlich stark gewachsen. In den 2000er-Jahren waren die Löhne deutlich zurückgefallen. ")
      + "Die Gewinne schwanken am stärksten: Mitte der 1970er- und Anfang der 1980er-Jahre lagen sie unter dem Stand von 1970, vor der Finanzkrise stiegen sie kräftig.";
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

  incomeSection(data.income_years, data.income_billion);
  costSection(data.turnover_split);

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
loadData("boerse").then(sharesSection).catch((error) => { $("shares-section").hidden = true; showError(error); });
loadData("rente").then(({ long }) => { longSection(long); shareSection(long); }).catch((error) => { $("long-section").hidden = $("share-section").hidden = true; showError(error); });
