/* Rich and poor: shares of the richest 1 % and the poorer half, and of the largest companies. */
import { $, el, loadData, longDate, number, onSwitch, registerApp, showError } from "./common.js";
import { panel, sharePercent as percent, splitBars } from "./chart.js";

const same = (p) => p;
// Both ends in colour, everything between in grey: the comparison is about the ends.
const [HALF, MIDDLE, NEXT, TOP] = ["var(--s1)", "#3d4557", "#5f6a80", "var(--s2)"];

function peopleSection({ wealth, income, ecb, survey }) {
  const last = (data) => Object.fromEntries(["half", "middle", "next", "top"].map((key) => [key, data[key].at(-1)]));
  const [owned, earned, year] = [last(wealth), last(income), wealth.years.at(-1)];
  splitBars("people", [
    { key: "half", name: "Ärmere Hälfte", color: HALF }, { key: "middle", name: "Nächste 40\u00a0%", color: MIDDLE },
    { key: "next", name: "Nächste 9\u00a0%", color: NEXT }, { key: "top", name: "Reichstes 1\u00a0%", color: TOP },
  ], [{ name: "So viele Menschen sind es", values: { half: 50, middle: 40, next: 9, top: 1 } }, { name: "So viel Einkommen haben sie", values: earned }, { name: "So viel Vermögen haben sie", values: owned }]);
  const money = (v) => (v >= 1e6 ? `${number(v / 1e6, 1)} Millionen\u00a0€` : `${number(v)}\u00a0€`);
  const quarter = `${ecb.period.slice(6)}. Quartal ${ecb.period.slice(0, 4)}`;
  $("people-note").textContent = `Alle Erwachsenen in Deutschland, ${year}. Jeder Balken ist 100\u00a0%.`;
  $("people-text").textContent = `Das reichste 1\u00a0% besitzt ${percent(owned.top)} des Vermögens, die ärmere Hälfte zusammen ${percent(owned.half)}. Beim Einkommen ist der Abstand kleiner: ${percent(earned.top)} zu ${percent(earned.half)}. `
    + `In Euro: Ein Haushalt der ärmeren Hälfte besitzt im Schnitt rund ${money(ecb.bottom50_household)}, einer der reichsten 10\u00a0% rund ${money(ecb.top10_household)}. Genau in der Mitte liegt ein Haushalt mit rund ${money(ecb.median_household)}.`;
  $("people-check").textContent = `Beim Vermögen kommt die Europäische Zentralbank für das ${quarter} auf ähnliche Werte: ${percent(ecb.bottom50)} für die ärmere Hälfte und ${percent(ecb.top10)} für die reichsten 10\u00a0% (hier ${percent(owned.next + owned.top)}). `
    + `Das DIW schätzte das reichste Prozent für 2017 höher, auf 35\u00a0%. Beim Einkommen zeigt die Haushaltsbefragung der EU ${survey.year} kleinere Unterschiede: ${percent(survey.half)} für die ärmere Hälfte und ${percent(survey.top)} für das reichste Prozent. Sie erfasst sehr hohe Einkommen schlecht und lässt Gewinne weg, die in den Firmen bleiben.`;
}

function trendSection(data) {
  onSwitch("trend-mode", (mode) => {
    const { years, half, top } = data[mode];
    const what = mode === "wealth" ? "Vermögen" : "Einkommen";
    panel("trend", {
      rows: years.map((y, i) => ({ period: String(y), top: top[i], half: half[i] })), zero: true, shortNames: { top: "Reichstes 1\u00a0%", half: "Ärmere Hälfte" },
      series: [{ key: "top", name: "Reichstes 1\u00a0%", color: TOP }, { key: "half", name: "Ärmere Hälfte", color: HALF }],
      title: `Liniendiagramm: Anteil des reichsten Prozents und der ärmeren Hälfte am ${what} seit ${years[0]}`,
      format: (v) => `${number(v, 1)}\u00a0%`, axis: (v, digits) => `${number(v, digits)}\u00a0%`, label: same, yearOf: same,
    });
    $("trend-note").textContent = `Anteil am gesamten ${what} in Prozent.`;
    $("trend-text").textContent = `Von ${years[0]} bis ${years.at(-1)} stieg der Anteil des reichsten 1\u00a0% am ${what} von ${percent(top[0])} auf ${percent(top.at(-1))}. Der Anteil der ärmeren Hälfte sank von ${percent(half[0])} auf ${percent(half.at(-1))}. Seit 2015 hat sich wenig verändert.`;
  });
}

function firmsSection(data) {
  splitBars("firms", [
    { key: "half", name: "Gewinn unter 15.000\u00a0€", color: HALF }, { key: "middle", name: "Dazwischen", color: MIDDLE }, { key: "top", name: "Gewinn ab 5 Millionen\u00a0€", color: TOP },
  ], [{ name: "So viele Unternehmen sind es", values: data.companies }, { name: "So viel Gewinn machen sie", values: data.profits }]);
  $("firms-note").textContent = `Unternehmen mit Gewinn, ${data.year}. Jeder Balken ist 100\u00a0%.`;
  $("firms-text").textContent = `${number(data.large_count)} von ${number(data.count)} Unternehmen machten ${data.year} mindestens 5 Millionen Euro Gewinn, das sind ${percent(data.companies.top)}. Auf sie entfielen ${percent(data.profits.top)} aller Gewinne. `
    + `${percent(data.companies.half)} der Unternehmen verdienten weniger als 15.000\u00a0€ und kamen zusammen auf ${percent(data.profits.half)}. Unternehmen mit Verlust fehlen im Bild: Das waren ${percent(data.no_profit)} aller Unternehmen. Große Unternehmen haben auch viel mehr Beschäftigte und Umsatz.`;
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
  peopleSection(data);
  trendSection(data);
  firmsSection(data.companies);
  $("stand").textContent = `Stand: ${longDate(data.generated_at)}.`;
}

registerApp();
loadData("verteilung").then(start).catch(showError);
loadData("gewinne").then(sizesSection).catch((error) => { $("sizes-section").hidden = true; showError(error); });
