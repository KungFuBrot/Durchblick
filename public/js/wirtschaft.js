import { $, el, loadData, longDate, number, onSwitch, registerApp, showError, signed } from "./common.js";
import { panel } from "./chart.js";

const quarter = (p) => `${p.slice(6)}. Quartal ${p.slice(0, 4)}`;
const month = (p) => new Date(`${p}-15T12:00:00`).toLocaleDateString("de-DE", { month: "long", year: "numeric" });
const yearOf = (p) => p.slice(0, 4);

function tile(label, value, note) {
  return el("div", { class: "card tile" }, el("div", { class: "label" }, label), el("div", { class: "value" }, value), el("div", { class: "note" }, note));
}

const same = (p) => p;

function incomeSection(years) {
  const last = years.at(-1);
  const LINES = [
    { key: "wages", name: "Löhne", color: "var(--s1)" }, { key: "profits_world", name: "Gewinne", color: "var(--s2)" }, { key: "pensions", name: "Renten", color: "var(--s3)" },
  ];
  onSwitch("income-mode", (mode) => {
    const real = mode === "real";
    const value = (row, key) => (real ? (row[key] / row.prices) * 100 : row[key]);
    panel("income", {
      rows: years.map((r) => ({ period: r.period, prices: r.prices, ...Object.fromEntries(LINES.map(({ key }) => [key, value(r, key)])) })),
      series: real ? LINES : [...LINES, { key: "prices", name: "Preise", color: "var(--s4)" }],
      title: `Liniendiagramm: Löhne, Gewinne und Renten ${real ? "nach Abzug der Inflation" : "und Preise"}, Jahr 2015 gleich 100`,
      format: (v) => number(v, 1), label: same, yearOf: same,
    });
    const change = (key) => `${signed(value(last, key) - 100, 0)}\u00a0%`;
    $("income-note").textContent = real ? "Jahr 2015 = 100, nach Abzug der Inflation. So viel kann man sich davon leisten. Gewinne im In- und Ausland." : "Jahr 2015 = 100, in Euro und Cent ohne Rücksicht auf die Preise. Gewinne im In- und Ausland.";
    $("income-text").textContent = `Von 2015 bis ${last.period}: Löhne ${change("wages")}, Renten ${change("pensions")}, Gewinne ${change("profits_world")}`
      + (real ? `, jeweils nach Abzug der Inflation. Zählt man nur die Gewinne im Inland, sind es ${change("profits")}. Gewinne schwanken von Jahr zu Jahr stark. Warum der DAX trotzdem steigt, zeigt das nächste Bild.`
        : `. Die Preise stiegen um ${number(last.prices - 100)}\u00a0%.`);
  });
}

function sharesSection(data) {
  const last = data.years.length - 1;
  const LINES = [{ key: "shares", name: "Aktienkurse", color: "var(--s1)" }, { key: "world", name: "Gewinne", color: "var(--s2)" }];
  const [home, abroad] = [data.home_billion, data.abroad_billion];
  const share = (i) => `${number((abroad[i] / (home[i] + abroad[i])) * 100)}\u00a0%`;
  onSwitch("shares-mode", (mode) => {
    const real = mode === "real";
    const value = (key, i) => (real ? (data[key][i] / data.prices[i]) * 100 : data[key][i]);
    panel("shares", {
      rows: data.years.map((y, i) => ({ period: String(y), ...Object.fromEntries(LINES.map(({ key }) => [key, value(key, i)])) })), series: LINES,
      title: `Liniendiagramm: deutsche Aktienkurse und Gewinne ${real ? "nach Abzug der Inflation" : "in Euro"}, Jahr 2015 gleich 100`,
      format: (v) => number(v, 1), label: same, yearOf: same, shortNames: { shares: "Aktien" },
    });
    const change = (key) => `${signed(value(key, last) - 100, 0)}\u00a0%`;
    $("shares-note").textContent = `Jahr 2015 = 100, ${real ? "nach Abzug der Inflation" : "ohne Rücksicht auf die Preise"}. Aktienkurse ohne Dividenden, Gewinne aller Kapitalgesellschaften im In- und Ausland.`;
    $("shares-text").textContent = `Von 2015 bis ${data.years[last]}: Aktienkurse ${change("shares")}, Gewinne ${change("world")}. `
      + (real ? `Ohne Inflation und Dividenden sind Aktien also viel weniger gestiegen als der DAX. ${data.years[last]} verdienten die Unternehmen ${number(home[last])}\u00a0Mrd.\u00a0€ im Inland und ${number(abroad[last])}\u00a0Mrd.\u00a0€ im Ausland. Der Anteil des Auslands stieg seit 2015 von ${share(0)} auf ${share(last)}.`
        : `Die Preise stiegen um ${number(data.prices[last] - 100)}\u00a0%. Erst wenn man sie abzieht, sieht man, was wirklich dazukam.`);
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
      format: text, label: same, yearOf: same, shortNames: { small: "Klein" },
    });
    $("sizes-note").textContent = margin ? "So viel Euro Gewinn vor Steuern bleiben von 100 € Umsatz." : `Gewinne vor Steuern in Milliarden Euro, in Preisen von ${data.price_year}.`;
    $("sizes-text").textContent = margin
      ? `Höher heißt: Vom Umsatz bleibt mehr übrig. ${data.years[last]} blieben kleinen und mittleren Unternehmen ${text(value("small", last))} von 100 € Umsatz, großen ${text(value("large", last))}.`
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
    tile("Wirtschaftswachstum", `${signed(growth.value)}\u00a0%`, `${quarter(growth.period)}, zum Vorquartal`),
    tile("Inflation", `${number(inflation.value, 1)}\u00a0%`, `${month(inflation.period)}, zum Vorjahr`),
    tile("Löhne nach Abzug der Inflation", `${signed(real)}\u00a0%`, `vier Quartale bis ${quarter(income.period)}, zum Vorjahr`),
    tile("Arbeitslose je offene Stelle", number(labour.unemployed / labour.vacancies, 1),
      `${month(labour.period)}${yearAgo ? `, vor einem Jahr ${number(yearAgo.unemployed / yearAgo.vacancies, 1)}` : ""}`));

  incomeSection(data.income_years);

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
loadData("gewinne").then(sizesSection).catch((error) => { $("sizes-section").hidden = true; showError(error); });
