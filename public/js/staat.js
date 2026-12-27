/* Government budget: what comes in, what it is spent on, and what is built. */
import { $, el, loadData, longDate, number, registerApp, showError, signed } from "./common.js";
import { chart, dataTable } from "./chart.js";
import { debtSection } from "./schulden.js";
import { taxSection } from "./steuerlast.js";

/* ---------- Names and explanations ---------- */

const SPENDING = {
  pensions: ["Renten und Pensionen", "Altersrenten, Pensionen von Beamten und Renten für Hinterbliebene. Das meiste zahlt die gesetzliche Rentenversicherung."],
  health: ["Gesundheit", "Behandlungen, Krankenhäuser und Medikamente. Das meiste zahlen die gesetzlichen Krankenkassen."],
  administration: ["Politik, Verwaltung, Forschung", "Parlamente, Regierungen, Finanzämter und Botschaften, dazu gemeinsame Dienste wie Personal, Gebäude und Statistik. Auch die Grundlagenforschung an Instituten und Hochschulen zählt hierher."],
  education: ["Bildung", "Kindergärten, Schulen und die Lehre an Hochschulen. Forschung steht bei der Verwaltung, Krippen stehen bei den Familien."],
  care: ["Krankheit, Pflege, Behinderung", "Hilfen, wenn jemand länger krank, pflegebedürftig oder behindert ist: zum Beispiel Pflegeversicherung, Krankengeld und Renten wegen Erwerbsminderung."],
  economy: ["Wirtschaft, Energie, Landwirtschaft", "Förderung von Betrieben, Energie und Landwirtschaft. In den Jahren 2020 bis 2023 stehen hier auch die Corona-Hilfen und die Energiepreisbremsen."],
  poverty: ["Arbeitslosigkeit, Grundsicherung, Wohnen", "Arbeitslosengeld, Grundsicherungsgeld (früher Bürgergeld), Wohngeld, Sozialhilfe und Leistungen für Geflüchtete."],
  transport: ["Verkehr", "Straßen, Schienen, Busse und Bahnen, Wasserwege und Flughäfen."],
  family: ["Familien und Kinder", "Zum Beispiel Kindergeld, Elterngeld, Unterhaltsvorschuss, Krippen und Jugendhilfe."],
  safety: ["Polizei, Justiz, Feuerwehr", "Polizei, Gerichte, Gefängnisse, Feuerwehr und Katastrophenschutz."],
  defence: ["Verteidigung", "Bundeswehr und militärische Hilfe für andere Länder. Waffen zählen erst bei der Lieferung, nicht bei der Bestellung. Die Nato rechnet anders und kommt auf höhere Werte."],
  interest: ["Zinsen", "Zinsen auf die Schulden von Bund, Ländern und Gemeinden, dazu Kosten der Kreditaufnahme. Das Zurückzahlen von Schulden zählt in dieser Statistik nicht als Ausgabe."],
  culture: ["Kultur, Sport, Rundfunk", "Theater, Museen, Büchereien, Sportstätten und der öffentlich-rechtliche Rundfunk."],
  environment: ["Umwelt und Wohnungsbau", "Müll und Abwasser, Naturschutz, Wohnungsbau und Stadtentwicklung."],
  social: ["Sozialverwaltung", "Verwaltung der sozialen Sicherung und Leistungen, die zu keinem anderen Bereich passen."],
  abroad: ["Hilfe für andere Länder", "Entwicklungszusammenarbeit und humanitäre Hilfe. Militärische Hilfe steht bei der Verteidigung."],
};
const PARTS = {
  GF1002: "Alter", GF1003: "Hinterbliebene",
  GF0701: "Medikamente und Hilfsmittel", GF0702: "Arzt- und Zahnarztpraxen", GF0703: "Krankenhäuser", GF0704: "öffentlicher Gesundheitsdienst", GF0706: "Verwaltung und Übriges",
  GF0101: "Parlamente, Regierungen, Finanzen, Auswärtiges", GF0103: "gemeinsame Dienste", GF0104: "Grundlagenforschung",
  GF0901: "Kindergärten und Grundschulen", GF0902: "weiterführende Schulen", GF0904: "Hochschulen (Lehre)", GF0906: "Schulwege, Essen, Wohnheime",
  GF0403: "Energie", GF0401: "Wirtschaft und Arbeitsmarkt allgemein", GF0402: "Land- und Forstwirtschaft", GF0404: "Industrie und Bau", GF0408: "angewandte Forschung",
  GF1005: "Arbeitslosigkeit", GF1006: "Wohnen", GF1007: "Sozialhilfe, Asyl und Ähnliches",
  GF0201: "Bundeswehr", GF0203: "militärische Hilfe für andere Länder",
  GF0301: "Polizei", GF0303: "Gerichte", GF0302: "Feuerwehr", GF0304: "Gefängnisse",
  GF0501: "Abfall", GF0502: "Abwasser", GF0503: "Schutz von Luft, Boden und Klima", GF0504: "Natur und Landschaft", GF0601: "Wohnungsbau", GF0602: "Stadtentwicklung",
  GF0802: "Kultur", GF0801: "Sport und Freizeit", GF0803: "Rundfunk und Verlage",
};
const REVENUE = {
  insured: ["Sozialbeiträge der Versicherten", "Beiträge zur Renten-, Kranken-, Pflege- und Arbeitslosenversicherung, die vom Lohn oder von der Rente abgehen oder die Selbstständige zahlen."],
  income_tax: ["Lohn- und Einkommensteuer", "Steuern der Haushalte auf Löhne, Einkommen aus Selbstständigkeit, Mieten und Kapitalerträge."],
  employers: ["Sozialbeiträge der Arbeitgeber", "Der Anteil, den Arbeitgeber zusätzlich zum Bruttolohn zahlen."],
  vat: ["Mehrwertsteuer", "19 oder 7 % auf fast alles, was man kauft."],
  fees: ["Gebühren und Verkäufe", "Zum Beispiel Verwaltungsgebühren, Kita-Beiträge und Eintritte. Auch Anlagen und Software, die der Staat selbst herstellt, zählen hier mit, obwohl dafür kein Geld fließt."],
  company_tax: ["Unternehmensteuern", "Vor allem Körperschaftsteuer und Gewerbesteuer."],
  excise: ["Steuern auf Energie, Tabak, Alkohol", "Steuern auf Benzin, Diesel, Gas, Strom, Tabak, Kaffee und Alkohol. Bis 2022 zählt auch die EEG-Umlage auf Strom mit."],
  civil_servants: ["Rechnerische Beiträge für Beamte", "Für Beamte werden keine Rentenbeiträge gezahlt. Die Statistik setzt dafür einen Gegenwert an. Geld fließt dabei nicht."],
  transactions: ["Steuern auf Versicherungen, Grundstückskäufe, Wetten", "Versicherungsteuer, Grunderwerbsteuer und Steuern auf Lotterien und Wetten."],
  property_income: ["Zinsen und Gewinnanteile", "Zinsen, Gewinne aus Beteiligungen an Unternehmen und Pachten."],
  co2: ["CO₂-Preis", "Einnahmen aus dem Verkauf von CO₂-Rechten, also dem Preis auf Heizen und Tanken und dem europäischen Emissionshandel."],
  land_tax: ["Grundsteuer", "Steuer auf Grundstücke und Gebäude. Vermieter können sie auf die Miete umlegen."],
  inheritance: ["Erbschaft- und Schenkungsteuer", "Steuer auf größere Erbschaften und Geschenke. Für nahe Angehörige gelten hohe Freibeträge."],
  vehicles: ["Kfz-Steuer", "Jährliche Steuer auf Autos, Motorräder und Lastwagen."],
  other: ["Übriges", "Kleinere Steuern und Abgaben, Bußgelder, Erstattungen und Überweisungen der EU."],
};

/* ---------- Three ways to compare years ---------- */

let data;
const METRICS = {
  real: {
    of: (v, i) => (v / data.deflator[i]) * 100, text: (v) => `${number(v, v < 100 ? 1 : 0)}\u00a0Mrd.\u00a0€`, axis: number,
    note: () => `In Milliarden Euro und Preisen von ${data.years.at(-1)}. Die Inflation ist also herausgerechnet.`,
  },
  person: {
    of: (v, i) => ((v / data.deflator[i]) * 100 * 1000) / data.people[i], text: (v) => `${number(Math.round(v / 10) * 10)}\u00a0€`, axis: number,
    note: () => `Je Einwohner und Jahr, in Preisen von ${data.years.at(-1)}. Inflation und Bevölkerungswachstum sind herausgerechnet.`,
  },
  share: {
    of: (v, i) => (v / data.gdp[i]) * 100, text: (v) => `${number(v, 1)}\u00a0%`, axis: (v, digits) => `${number(v, digits)}\u00a0%`,
    note: () => "In Prozent der Wirtschaftsleistung des jeweiligen Jahres. So sieht man, ob der Anteil des Staates wächst.",
  },
};
let metric = METRICS.real;
const convert = (values) => values.map((v, i) => (v === null ? null : metric.of(v, i)));
const texts = { format: (v) => metric.text(v), axis: (v, digits) => metric.axis(v, digits) };
const rowsOf = (series) => data.years.map((y, i) => ({ period: String(y), ...Object.fromEntries(Object.entries(series).map(([k, v]) => [k, v[i]])) }));
const same = (p) => p;

function renderTotals() {
  const options = {
    rows: rowsOf({ spending: convert(data.spending_total), revenue: convert(data.revenue_total) }), zero: true,
    series: [{ key: "spending", name: "Ausgaben", color: "var(--s2)" }, { key: "revenue", name: "Einnahmen", color: "var(--s1)" }],
    ...texts, label: same, yearOf: same, title: "Liniendiagramm: Einnahmen und Ausgaben des Staates je Jahr",
  };
  chart($("totals"), options);
  dataTable($("totals-table"), options);
  $("metric-note").textContent = metric.note();
  const last = data.years.length - 1;
  const gap = metric.of(data.spending_total[last] - data.revenue_total[last], last);
  const deficits = data.years.filter((_, i) => data.spending_total[i] > data.revenue_total[i]).length;
  $("totals-text").textContent = `Liegen die Ausgaben über den Einnahmen, muss der Staat neue Schulden machen. ${data.years[last]} ${gap > 0 ? "fehlten" : "blieben"} ${metric.text(Math.abs(gap))}${gap > 0 ? "" : " übrig"}. `
    + `In ${deficits} der ${data.years.length} Jahre seit ${data.years[0]} gab er mehr aus, als er einnahm.`;
}

/** Bars by size; each opens to its explanation, its parts and its development. */
function renderGroups(host, groups, names, index) {
  const open = new Set([...host.querySelectorAll("details[open]")].map((d) => d.dataset.key));
  const items = groups.map((g) => ({ ...g, now: metric.of(g.values[index], index) })).sort((a, b) => b.now - a.now);
  const total = items.reduce((sum, g) => sum + g.now, 0);
  const past = index - 10;
  host.replaceChildren(...items.map((g) => {
    const [name, explanation] = names[g.key];
    const bar = el("i", {});
    bar.style.width = `${(g.now / items[0].now) * 100}%`;
    const box = el("details", { class: "item", "data-key": g.key, open: open.has(g.key) },
      el("summary", {}, el("span", { class: "name" }, name), el("span", { class: "number" }, metric.text(g.now)), el("span", { class: "track" }, bar)));
    const body = el("div", { class: "item-body" }, el("p", {}, explanation));
    if (g.parts) {
      body.append(el("ul", { class: "parts" }, ...[...g.parts].sort((a, b) => b.value - a.value)
        .map((p) => el("li", {}, el("span", {}, PARTS[p.key]), el("span", {}, metric.text(metric.of(p.value, index)))))));
    }
    const before = metric.of(g.values[past], past);
    const change = metric === METRICS.share ? `${data.years[past]} waren es ${metric.text(before)}.`
      : before < 0.5 ? "" : `Das sind ${signed((g.now / before - 1) * 100, 0)}\u00a0% gegenüber ${data.years[past]}${metric === METRICS.person ? " je Einwohner" : ""}, nach Abzug der Inflation.`;
    const plot = el("div", {});
    body.append(el("p", { class: "small" }, `${number((g.now / total) * 100, 1)}\u00a0% von allem. ${change}`), plot);
    box.append(body);
    const draw = () => box.open && chart(plot, {
      rows: rowsOf({ value: convert(g.values) }).slice(0, index + 1), zero: true, series: [{ key: "value", name, color: "var(--s1)" }],
      ...texts, label: same, yearOf: same, title: `Liniendiagramm: ${name} je Jahr`, shortNames: { value: "" },
    });
    box.addEventListener("toggle", draw);
    return box;
  }));
}

/** The largest groups in one sentence, for the explanation below the bars. */
function largest(groups, names, index) {
  const total = groups.reduce((sum, g) => sum + g.values[index], 0);
  const top = [...groups].sort((a, b) => b.values[index] - a.values[index]).slice(0, 3);
  return { names: top.map((g) => names[g.key][0]), share: number((top.reduce((sum, g) => sum + g.values[index], 0) / total) * 100) };
}

function explainGroups() {
  const out = largest(data.spending, SPENDING, data.years.indexOf(data.detailed_year));
  $("spending-text").textContent = `Je länger der Balken, desto mehr Geld fließt in den Bereich. Die drei größten sind ${out.names[0]}, ${out.names[1]} sowie ${out.names[2]}. Sie machen zusammen ${out.share}\u00a0% aller Ausgaben aus.`;
  const into = largest(data.revenue, REVENUE, data.years.length - 1);
  $("revenue-text").textContent = `Je länger der Balken, desto mehr nimmt der Staat dort ein. Am meisten bringen ${into.names[0]}, ${into.names[1]} sowie ${into.names[2]}: zusammen ${into.share}\u00a0% aller Einnahmen.`;
}

function renderInvestment() {
  const last = data.years.length - 1;
  chart($("investment"), {
    rows: rowsOf({ built: convert(data.investment), worn: convert(data.wear) }), zero: true,
    series: [{ key: "built", name: "Investitionen", color: "var(--s1)" }, { key: "worn", name: "Verschleiß", color: "var(--s2)" }],
    ...texts, label: same, yearOf: same, title: "Liniendiagramm: Investitionen des Staates und Verschleiß je Jahr",
  });
  const below = data.years.filter((_, i) => data.investment[i] < data.wear[i]);
  const net = metric.of(data.investment[last], last) - metric.of(data.wear[last], last);
  $("investment-text").textContent = `${data.years[last]} investierte der Staat ${metric.text(Math.abs(net))} ${net < 0 ? "weniger" : "mehr"}, als an Wert verloren ging.`
    + (below.length ? ` In ${below.length} der ${data.years.length} Jahre seit ${data.years[0]} war es umgekehrt, zuletzt ${below.at(-1)}.` : "");
}

function render() {
  renderTotals();
  renderGroups($("spending"), data.spending, SPENDING, data.years.indexOf(data.detailed_year));
  renderGroups($("revenue"), data.revenue, REVENUE, data.years.length - 1);
  renderInvestment();
}

function tile(label, value, note) {
  return el("div", { class: "card tile" }, el("div", { class: "label" }, label), el("div", { class: "value" }, value), el("div", { class: "note" }, note));
}

function start(budget) {
  data = budget;
  const last = data.years.length - 1;
  const [out, into, gdp] = [data.spending_total[last], data.revenue_total[last], data.gdp[last]];
  const billions = (v) => `${number(v)}\u00a0Mrd.\u00a0€`;
  $("tiles").append(
    tile("Einnahmen", billions(into), `${data.years[last]}, je Einwohner ${number((into * 1000) / data.people[last])}\u00a0€`),
    tile("Ausgaben", billions(out), `${data.years[last]}, je Einwohner ${number((out * 1000) / data.people[last])}\u00a0€`),
    tile(out > into ? "Es fehlten" : "Es blieben übrig", billions(Math.abs(out - into)), `${number((Math.abs(out - into) / gdp) * 100, 1)}\u00a0% der Wirtschaftsleistung`),
    tile("Anteil des Staates", `${number((out / gdp) * 100, 1)}\u00a0%`, "Ausgaben gemessen an der Wirtschaftsleistung"));
  for (const button of document.querySelectorAll("#metric button")) {
    button.addEventListener("click", () => {
      metric = METRICS[button.value];
      for (const b of document.querySelectorAll("#metric button")) b.setAttribute("aria-pressed", b === button);
      render();
    });
  }
  for (const node of document.querySelectorAll("[data-detailed]")) node.textContent = data.detailed_year;
  for (const node of document.querySelectorAll("[data-last]")) node.textContent = data.years[last];
  render();
  explainGroups();
  $("stand").textContent = `Stand: ${longDate(data.generated_at)}.`;
}

registerApp();
loadData("haushalt").then(start).catch(showError);
loadData("steuerlast").then(taxSection).catch((error) => { $("taxes").hidden = true; showError(error); });
loadData("schulden").then(debtSection).catch((error) => { $("debt").hidden = true; showError(error); });
