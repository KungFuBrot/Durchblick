/* What companies spend: costs, dividends, board pay, and share prices next to profits. */
import { $, change, loadData, longDate, number, onSwitch, registerApp, showError } from "./common.js";
import { panel, splitBars, WITH_AI } from "./chart.js";

const same = (p) => p;
const billions = (v) => `${number(v, v < 100 ? 1 : 0)}\u00a0Mrd.\u00a0€`;
const COSTS = [
  { key: "purchases", name: "Material, Energie und Dienste", color: "var(--s4)" }, { key: "wages", name: "Löhne", color: "var(--s1)" }, { key: "wear", name: "Verschleiß", color: "var(--s3)" },
  { key: "interest", name: "Gezahlte Zinsen", color: "var(--s5)" }, { key: "taxes", name: "Steuern auf Gewinne", color: "var(--s6)" }, { key: "payouts", name: "An Eigentümer ausgeschüttet", color: "var(--s2)" },
];
const SHORT = { purchases: "Material", interest: "Zinsen", taxes: "Steuern", payouts: "Eigentümer" };

/** Percent of the turnover of the last year. */
function splitSection({ years, turnover, wages, wear, surplus, interest, taxes }) {
  const of = (list) => (list.at(-1) / turnover.at(-1)) * 100;
  const values = { wages: of(wages), wear: of(wear), interest: of(interest), taxes: of(taxes), left: of(surplus) - of(interest) - of(taxes) };
  values.purchases = 100 - of(wages) - of(wear) - of(surplus); // the rest, with taxes on production less subsidies
  const year = years.at(-1);
  splitBars("split", [
    { key: "purchases", name: "Material, Energie und Dienste", color: "#3d4557" }, { key: "wages", name: "Löhne", color: "var(--s1)" }, { key: "wear", name: "Verschleiß", color: "#5f6a80" },
    { key: "interest", name: "Zinsen", color: "var(--s5)" }, { key: "taxes", name: "Steuern", color: "var(--s6)" }, { key: "left", name: "Bleibt übrig", color: "var(--s2)" },
  ], [{ name: `100\u00a0€ Umsatz, ${year}`, values, ends: ["wages", "taxes", "left"] }]);
  const euro = (v) => `${number(v, v < 3 ? 1 : 0)}\u00a0€`;
  $("split-text").textContent = `Von 100\u00a0€ Umsatz gingen ${year} ${euro(values.purchases)} an Lieferanten, ${euro(values.wages)} an die Beschäftigten und ${euro(values.wear)} in den Ersatz von Maschinen und Gebäuden. `
    + `Zinsen kosteten ${euro(values.interest)}, Steuern auf den Gewinn ${euro(values.taxes)}. Am Ende blieben rund ${euro(values.left)} übrig.`;
}

function costSection(costs, priceYear) {
  const { years } = costs;
  const grown = Object.fromEntries([...COSTS.map(({ key }) => key), "turnover"].map((key) => [key, costs[key].map((v) => (v / costs[key][0] - 1) * 100)]));
  const now = (key) => change(grown[key].at(-1));
  onSwitch("costs-mode", (mode) => {
    const euro = mode === "euro";
    const table = euro ? costs : grown;
    panel("costs", {
      rows: years.map((y, i) => ({ period: String(y), ...Object.fromEntries(COSTS.map(({ key }) => [key, table[key][i]])) })), series: COSTS, shortNames: SHORT, zero: euro, label: same, yearOf: same,
      title: `Liniendiagramm: Kosten und Ausschüttungen der Unternehmen seit ${years[0]} ${euro ? "in Milliarden Euro" : "in Prozent"}`,
      ...(euro ? { format: billions } : { format: change, axis: change }),
    });
    $("costs-note").textContent = euro ? `Milliarden Euro im Jahr, in Preisen von ${priceYear}.` : `Veränderung seit ${years[0]} in Prozent, nach Abzug der Inflation.`;
    const last = (key) => billions(costs[key].at(-1));
    $("costs-text").textContent = euro
      ? `${years.at(-1)} zahlten die Unternehmen ${last("purchases")} für Material, Energie und Dienste und ${last("wages")} für Löhne. Der Verschleiß kostete ${last("wear")}, Steuern auf Gewinne ${last("taxes")}, Zinsen ${last("interest")}. An die Eigentümer gingen ${last("payouts")}. Das sind keine Kosten: Dieses Geld kommt aus dem Gewinn.`
      : `Seit ${years[0]} nach Abzug der Inflation: Material, Energie und Dienste ${now("purchases")}, Löhne ${now("wages")}, Verschleiß ${now("wear")}, Steuern auf Gewinne ${now("taxes")}, Zinsen ${now("interest")}. Der Umsatz wuchs um ${now("turnover").slice(1)}. `
        + `Die Ausschüttungen an die Eigentümer stiegen um ${now("payouts").slice(1)}. Sie sind keine Kosten, sondern kommen aus dem Gewinn.`;
  });
}

function dividendSection(data, priceYear) {
  const { years, billion } = data;
  panel("dividends", {
    rows: years.map((y, i) => ({ period: String(y), value: billion[i] })), type: "column", zero: true, series: [{ key: "value", name: "Dividenden der DAX-Konzerne", color: "var(--s2)" }],
    title: "Säulendiagramm: Dividenden der DAX-Konzerne je Jahr in Milliarden Euro", format: (v) => `${number(v, 1)}\u00a0Mrd.\u00a0€`, axis: number, label: same, yearOf: same,
  });
  $("dividends-note").textContent = `Milliarden Euro im Jahr, in Preisen von ${priceYear}.`;
  $("dividends-text").textContent = `${years.at(-1)} zahlten die DAX-Konzerne ${number(billion.at(-1), 1)}\u00a0Mrd.\u00a0€ an ihre Aktionäre, nach Abzug der Inflation das ${number(billion.at(-1) / billion[0], 1)}-Fache von ${years[0]}. `
    + `Für ${data.latest} sind es ${number(data.latest_billion, 1)}\u00a0Mrd.\u00a0€. Ein Teil des Sprungs 2022 kommt daher, dass der DAX seitdem 40 statt 30 Konzerne umfasst.`;
}

function boardSection(data, dividends) {
  const { years, ratio } = data;
  const at = (year) => ratio[years.indexOf(year)];
  const all = (data.pay * data.members) / 1e9;
  panel("board", {
    rows: years.map((y, i) => ({ period: String(y), value: ratio[i] })), type: "column", zero: true, series: [{ key: "value", name: "eines Beschäftigten", color: "var(--s1)" }],
    title: "Säulendiagramm: Vergütung eines DAX-Vorstands als Vielfaches eines Beschäftigten", format: (v) => `${number(v)}-fach`, axis: number, label: same, yearOf: same,
  });
  $("board-text").textContent = `${years.at(-1)} verdiente ein DAX-Vorstand im Schnitt ${number(data.pay / 1e6, 1)} Millionen\u00a0€, das ${ratio.at(-1)}-Fache eines Beschäftigten. ${years[0]} waren es rund ${number(Math.round(data.first_pay / 1000) * 1000)}\u00a0€ und das ${ratio[0]}-Fache. `
    + `Nach Abzug der Inflation stieg die Vergütung damit um ${data.growth}\u00a0%, die Löhne in Deutschland stiegen um ${data.wage_growth}\u00a0%. Alle ${data.members} DAX-Vorstände zusammen kosten rund ${number(all)}\u00a0Milliarde\u00a0€ im Jahr. Die Dividenden der DAX-Konzerne sind gut ${Math.floor(dividends.billion.at(-1) / all / 10) * 10}-mal so hoch.`;
}

function sharesSection({ years, shares, profits }) {
  const LINES = [{ key: "shares", name: "Aktienkurse", color: "var(--s1)" }, { key: "profits", name: "Gewinne", color: "var(--s2)" }];
  panel("shares", {
    events: WITH_AI,
    rows: years.map((y, i) => ({ period: String(y), shares: shares[i] - 100, profits: profits[i] - 100 })), series: LINES, shortNames: { shares: "Aktien" },
    title: "Liniendiagramm: Veränderung deutscher Aktienkurse und Gewinne seit 1970 in Prozent, nach Abzug der Inflation", format: change, axis: change, label: same, yearOf: same,
  });
  $("shares-text").textContent = `Von ${years[0]} bis ${years.at(-1)} nach Abzug der Inflation: Aktienkurse ${change(shares.at(-1) - 100)}, Gewinne ${change(profits.at(-1) - 100)}. Aktien schwanken stark: Mal lagen sie unter den Gewinnen, wie um 1980, mal weit darüber, wie im Jahr 2000. Der DAX selbst steigt noch viel stärker, und das hat vier Gründe:`;
}

function start(data) {
  splitSection(data.costs);
  costSection(data.costs, data.price_year);
  dividendSection(data.dividends, data.price_year);
  boardSection(data.board, data.dividends);
  sharesSection(data.shares);
  $("stand").textContent = `Stand: ${longDate(data.generated_at)}.`;
}

registerApp();
loadData("unternehmen").then(start).catch(showError);
