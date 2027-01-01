/* Work: people at work, unemployed and vacancies, hours, occupations, an estimate until 2050, and software development. */
import { $, change, el, loadData, longDate, number, onSwitch, registerApp, showError } from "./common.js";
import { dataTable, panel, sharePercent, splitBars, WITH_AI } from "./chart.js";

const same = (p) => p;
const quarter = (p) => `${p.slice(6)}. Quartal ${p.slice(0, 4)}`;
const month = (p) => new Date(`${p}-15T12:00:00`).toLocaleDateString("de-DE", { month: "long", year: "numeric" });
const yearOf = (p) => p.slice(0, 4);
const million = (v, digits = 1) => `${number(v / 1e6, digits)} Millionen`;
const percentAxis = (v, digits) => `${number(v, digits)}\u00a0%`;

function tile(label, value, note) {
  return el("div", { class: "card tile" }, el("div", { class: "label" }, label), el("div", { class: "value" }, value), el("div", { class: "note" }, note));
}

function tiles({ market, latest, hours }) {
  const now = market.at(-1);
  const short = (v, digits) => `${number(v / 1e6, digits)} Mio.`;
  $("tiles").append(
    tile("Beschäftigte", short(now.employed, 1), `${quarter(now.period)}, mit Selbstständigen`),
    tile("Arbeitslose", short(latest.unemployed, 2), `${month(latest.period)}, vor einem Jahr ${number(latest.year_ago.unemployed / 1e6, 2)}`),
    tile("Gemeldete offene Stellen", short(latest.vacancies, 2), `${month(latest.period)}, vor einem Jahr ${number(latest.year_ago.vacancies / 1e6, 2)}`),
    tile("Arbeitszeit im Jahr", `${number(hours.person.at(-1))} Std.`, `je Beschäftigten ${hours.years.at(-1)}, mit Teilzeit`));
}

function marketSection({ market: rows, latest }) {
  const LINES = [{ key: "employed", name: "Beschäftigte", color: "var(--s1)" }, { key: "unemployed", name: "Arbeitslose", color: "var(--s2)" }, { key: "vacancies", name: "Offene Stellen", color: "var(--s3)" }];
  const [first, now] = [rows[0], rows.at(-1)];
  const most = (key) => rows.reduce((best, row) => (row[key] > best[key] ? row : best));
  const per100 = (key) => number((now[key] / now.employed) * 100, 1);
  const shared = { label: quarter, yearOf, events: WITH_AI, zero: true, shortNames: { vacancies: "Stellen" } };
  onSwitch("market-mode", (mode) => {
    if (mode === "change") {
      const grown = (row, key) => (row[key] / first[key] - 1) * 100;
      panel("market", { ...shared, rows: rows.map((r) => ({ period: r.period, ...Object.fromEntries(LINES.map(({ key }) => [key, grown(r, key)])) })), series: LINES, format: change, axis: change,
        title: "Liniendiagramm: Veränderung der Beschäftigten, Arbeitslosen und offenen Stellen seit Anfang 2000 in Prozent" });
      $("market-note").textContent = "Veränderung seit Anfang 2000 in Prozent.";
      $("market-text").textContent = `Seit Anfang 2000: Beschäftigte ${change(grown(now, "employed"))}, Arbeitslose ${change(grown(now, "unemployed"))}, gemeldete offene Stellen ${change(grown(now, "vacancies"))}. `
        + "Am stärksten schwankt die Zahl der offenen Stellen.";
      return;
    }
    const all = mode === "all";
    panel("market", { ...shared, rows, series: all ? LINES : LINES.slice(1), format: (v) => number(v / 1e6, v > 1e7 ? 1 : 2), axis: (v, digits) => number(v / 1e6, digits), unit: 1e6,
      title: `Liniendiagramm: ${all ? "Beschäftigte, Arbeitslose" : "Arbeitslose"} und gemeldete offene Stellen in Deutschland je Quartal in Millionen` });
    $("market-note").textContent = "In Millionen.";
    $("market-text").textContent = all
      ? `Auf 100 Beschäftigte kommen zurzeit rund ${per100("unemployed")} Arbeitslose und ${per100("vacancies")} gemeldete offene Stellen. Die meisten Beschäftigten gab es im ${quarter(most("employed").period)}: ${million(most("employed").employed)}. `
        + `Im ${quarter(now.period)} waren es ${million(now.employed)}.`
      : `Je weiter die Linien auseinanderliegen, desto schwerer ist es, Arbeit zu finden. Im ${month(latest.period)} kamen auf eine gemeldete Stelle ${number(latest.unemployed / latest.vacancies, 1)} Arbeitslose. `
        + `Die meisten Arbeitslosen gab es im ${quarter(most("unemployed").period)} (${million(most("unemployed").unemployed)}), die meisten Stellen im ${quarter(most("vacancies").period)} (${number(Math.round(most("vacancies").vacancies / 1e4) * 1e4)}).`;
  });
  $("insured").textContent = `Sozialversicherungspflichtig beschäftigt waren davon ${million(latest.insured.value)} (${month(latest.insured.period)}).`;
  $("survey").textContent = `Viele werden nicht gemeldet: Nach einer Befragung der Betriebe waren es im ${quarter(latest.all_vacancies.period)} insgesamt rund ${million(latest.all_vacancies.value)}.`;
}

function hoursSection({ years, person, total, week }) {
  const last = years.at(-1);
  const weekly = (v) => `${number(v, 1)} Std.`;
  const [start, end] = [week.years[0], week.years.at(-1)];
  onSwitch("hours-mode", (mode) => {
    if (mode === "year") {
      panel("hours", { events: WITH_AI, rows: years.map((y, i) => ({ period: String(y), value: person[i] })), series: [{ key: "value", name: "Stunden je Beschäftigten", color: "var(--s1)" }], zero: true, shortNames: { value: "" },
        title: "Liniendiagramm: gearbeitete Stunden je Beschäftigten und Jahr seit 1970", format: (v) => `${number(v)} Std.`, axis: (v) => number(v), label: same, yearOf: same });
      $("hours-note").textContent = "Gearbeitete Stunden im Jahr, Durchschnitt aller Beschäftigten.";
      $("hours-text").textContent = `1970 arbeitete ein Beschäftigter im Schnitt ${number(person[0])} Stunden im Jahr, ${last} waren es ${number(person.at(-1))}. Das sind ${number((1 - person.at(-1) / person[0]) * 100)}\u00a0% weniger. `
        + `Seit 1991 liegt das vor allem daran, dass mehr Menschen in Teilzeit arbeiten. Zusammen arbeiten alle trotzdem etwa so viel wie ${total.years[0]}, weil es mehr Beschäftigte gibt: ${number(total.billion.at(-1), 1)} statt ${number(total.billion[0], 1)} Milliarden Stunden.`;
      return;
    }
    const share = mode === "share";
    panel("hours", { events: WITH_AI, rows: week.years.map((y, i) => ({ period: String(y), full: week.full[i], part: week.part[i], share: week.share[i] })), zero: true, label: same, yearOf: same, shortNames: { share: "" },
      series: share ? [{ key: "share", name: "Anteil in Teilzeit", color: "var(--s3)" }] : [{ key: "full", name: "Vollzeit", color: "var(--s1)" }, { key: "part", name: "Teilzeit", color: "var(--s3)" }],
      title: share ? "Liniendiagramm: Anteil der Beschäftigten in Teilzeit in Prozent" : "Liniendiagramm: gewöhnliche Wochenstunden in Vollzeit und Teilzeit",
      format: share ? (v) => `${number(v, 1)}\u00a0%` : weekly, axis: share ? percentAxis : number });
    $("hours-note").textContent = share ? "Anteil der Beschäftigten in Teilzeit in Prozent." : "Gewöhnliche Stunden in der Woche.";
    $("hours-text").textContent = share
      ? `${start} arbeiteten ${number(week.share[0])} von 100 Beschäftigten in Teilzeit, ${end} waren es ${number(week.share.at(-1))}. Deshalb sinkt der Durchschnitt aller Arbeitsstunden, obwohl sich eine Vollzeitwoche nur wenig verkürzt hat.`
      : `Eine Vollzeitwoche hatte ${start} im Schnitt ${number(week.full[0], 1)} Stunden, ${end} waren es ${number(week.full.at(-1), 1)}. Wer in Teilzeit arbeitet, kommt heute auf ${number(week.part.at(-1), 1)} Stunden. Am wenigsten waren es ${week.years[week.part.indexOf(Math.min(...week.part))]} mit ${number(Math.min(...week.part), 1)}.`;
  });
}

const AREAS = {
  office: { name: "Büro, Technik und IT", color: "var(--s1)" },
  service: { name: "Dienstleistung", color: "var(--s3)" },
  craft: { name: "Handwerk, Industrie und Transport", color: "var(--s2)" },
  farming: { name: "Landwirtschaft", color: "var(--s4)" },
};
const JOBS = {
  office: ["Büro, Verwaltung und Finanzen", "Sachbearbeitung, Buchhaltung, Einkauf, Personal, Geschäftsführung"],
  technology: ["Technik und Forschung", "Ingenieurberufe, Labor, Bauleitung, Produktionsleitung"],
  it: ["IT", "Softwareentwicklung, Administration, Support"],
  sales: ["Verkauf, Gastronomie und persönliche Dienste", "Einzelhandel, Küche, Service, Friseursalon, Hausmeisterdienst"],
  health: ["Gesundheit und Pflege", "Pflege, Arztpraxis, Therapie, auch Hilfe in der Kinderbetreuung"],
  education: ["Bildung und Erziehung", "Schule, Kita, Hochschule"],
  social: ["Soziales, Recht und Kultur", "Sozialarbeit, Justiz, Medien, Kunst"],
  cleaning: ["Reinigung und einfache Dienste", "Gebäudereinigung, Müllabfuhr"],
  security: ["Sicherheit und Bundeswehr", "Polizei, Feuerwehr, Wachdienst"],
  craft: ["Handwerk und Facharbeit", "Bau, Metall, Kfz, Elektro, Bäckerei"],
  industry: ["Maschinen, Lager und Fahren", "Produktion, Montage, Lkw, Bus und Bahn"],
  farming: ["Land- und Forstwirtschaft", "Ackerbau, Tierhaltung, Gartenbau"],
};

function jobsSection({ year, total, areas, automation_year: known }) {
  const percent = (v) => (v / total) * 100;
  const sum = (area) => area.groups.reduce((s, g) => s + g.value, 0);
  splitBars("jobs", areas.map((a) => ({ key: a.key, ...AREAS[a.key] })), [{ name: `Alle Beschäftigten ${year}`, values: Object.fromEntries(areas.map((a) => [a.key, percent(sum(a))])), ends: [] }]);
  const groups = areas.flatMap((a) => a.groups.map((g) => ({ ...g, color: AREAS[a.key].color }))).sort((a, b) => b.value - a.value);
  const meter = (share) => { // a filled part of a visible track, unlike the bar above it, which shows a number of people
    const part = el("i");
    part.style.width = `${share}%`;
    return el("div", { class: "auto" }, el("span", {}, "Automatisierbar"), el("div", { class: "whole" }, part), el("span", { class: "number" }, `etwa ${number(share)}\u00a0%`));
  };
  $("jobs-list").replaceChildren(...groups.map((g) => {
    const bar = el("i");
    bar.style.width = `${(g.value / groups[0].value) * 100}%`;
    bar.style.background = g.color;
    return el("li", {}, el("b", {}, JOBS[g.key][0]), el("span", { class: "number" }, `${number(g.value / 1000, 1)} Mio.`, el("span", {}, sharePercent(percent(g.value)))), el("div", { class: "track" }, bar), el("small", {}, JOBS[g.key][1]), meter(g.automatable));
  }));
  dataTable($("jobs-table"), { rows: groups.map((g) => ({ period: JOBS[g.key][0], value: g.value, share: percent(g.value), automatable: g.automatable })).reverse(), first: "Tätigkeit", label: same,
    series: [{ key: "value", name: "Beschäftigte in Tausend" }, { key: "share", name: "Anteil in Prozent" }, { key: "automatable", name: "Automatisierbar in Prozent" }], format: (v) => number(v, v < 100 ? 1 : 0) });
  const ranked = areas.map((a) => ({ name: AREAS[a.key].name, value: percent(sum(a)) }));
  const share = (key) => number(ranked[areas.findIndex((a) => a.key === key)].value);
  $("jobs-note").textContent = `Beschäftigte nach ihrer Tätigkeit, ${year}. Der Balken ist 100\u00a0%.`;
  $("jobs-text").textContent = `Von 100 Beschäftigten arbeiten rund ${share("office")} in Büro, Technik oder IT, ${share("service")} in Dienstleistungen wie Verkauf, Pflege und Schule, und ${share("craft")} in Handwerk, Industrie und Transport. `
    + `Die größte Gruppe ist ${JOBS[groups[0].key][0]} mit ${number(groups[0].value / 1000, 1)} Millionen Menschen.`;
  const ranking = groups.toSorted((a, b) => b.automatable - a.automatable);
  const named = (g) => `${JOBS[g.key][0]} (etwa ${number(g.automatable)}\u00a0%)`;
  $("jobs-auto-text").textContent = `Automatisierbar heißt: Für diesen Anteil der Tätigkeiten gab es ${known} schon Maschinen oder Programme, die sie ganz übernehmen könnten. Besonders hoch ist er bei ${named(ranking[0])} und ${named(ranking[1])}, besonders niedrig bei ${named(ranking.at(-2))} und ${named(ranking.at(-1))}. `
    + "Das heißt nicht, dass diese Stellen wegfallen. Oft ist menschliche Arbeit billiger, flexibler oder besser.";
}

function outlookSection(data) {
  const SCENARIOS = [
    { key: "high", name: "Zuwanderung 400.000 im Jahr", color: "var(--s3)" }, { key: "middle", name: "Zuwanderung 250.000 im Jahr", color: "var(--s1)" }, { key: "none", name: "Ohne Zuwanderung", color: "var(--s2)" },
  ];
  const value = (key, year) => data[key][data.years.indexOf(year)];
  const text = (v) => number(v / 1000, 1);
  const rows = [
    ...data.past.years.map((y, i) => ({ period: String(y), past: data.past.values[i], ...(y === data.last_known && Object.fromEntries(SCENARIOS.map(({ key }) => [key, value(key, y)]))) })),
    ...data.years.slice(1).map((y) => ({ period: String(y), ...Object.fromEntries(SCENARIOS.map(({ key }) => [key, value(key, y)])) })),
  ];
  const [now, soon] = [data.last_known, data.last_known + 10];
  panel("outlook", { events: WITH_AI, rows, series: [{ key: "past", name: "Bisher", color: "var(--muted)" }, ...SCENARIOS], projected: String(now), note: "Schätzung", label: same, yearOf: same, format: text, axis: (v, digits) => number(v / 1000, digits), unit: 1000,
    title: "Liniendiagramm: Beschäftigte seit 1991 und geschätzt bis 2050, ohne Zuwanderung und mit einer Zuwanderung von 250.000 oder 400.000 im Jahr", shortNames: { high: "400.000:", middle: "250.000:", none: "Ohne:" } });
  $("outlook-text").textContent = `Die Zahl der Beschäftigten sinkt in allen drei Rechnungen. Von ${now + 1} bis ${soon} werden ${number(data.leaving / 1000, 1)} Millionen Menschen 67 Jahre alt, aber nur ${number(data.entering / 1000, 1)} Millionen werden 20. `
    + `${now} gab es ${text(value("middle", now))} Millionen Beschäftigte. Ohne Zuwanderung wären es ${soon} noch ${text(value("none", soon))} Millionen, bei einer Zuwanderung von 250.000 im Jahr ${text(value("middle", soon))} und bei 400.000 im Jahr ${text(value("high", soon))} Millionen. `
    + `${data.migration.year} kamen ${number(Math.round(data.migration.value / 1000) * 1000)} Menschen mehr, als gingen.`;
  $("outlook-later").textContent = `In den letzten zehn Jahren ist der Anteil der Beschäftigten unter den 60- bis 69-Jährigen deutlich gestiegen. Ginge das zehn Jahre lang halb so schnell weiter, gäbe es ${soon} rund ${number(Math.round(data.later / 100) * 100000)} Beschäftigte mehr.`;
}

function softwareSection({ months }) {
  const now = months.at(-1);
  const before = months.at(-13);
  const ratio = (r) => r.unemployed / r.vacancies;
  const all = (r) => r.all_unemployed / r.all_vacancies;
  onSwitch("software-mode", (mode) => {
    const count = mode === "count";
    panel("software", { label: month, yearOf, zero: true, shortNames: { vacancies: "Stellen", software: "Software", all: "Alle" },
      rows: count ? months : months.map((r) => ({ period: r.period, software: ratio(r), all: all(r) })),
      series: count ? [{ key: "unemployed", name: "Arbeitslose", color: "var(--s2)" }, { key: "vacancies", name: "Offene Stellen", color: "var(--s3)" }]
        : [{ key: "software", name: "Softwareentwicklung", color: "var(--s1)" }, { key: "all", name: "Alle Berufe", color: "var(--s4)" }],
      title: count ? "Liniendiagramm: Arbeitslose und gemeldete offene Stellen in der Softwareentwicklung je Monat" : "Liniendiagramm: Arbeitslose je gemeldeter Stelle, Softwareentwicklung und alle Berufe",
      format: (v) => number(v, count ? 0 : 1), axis: (v, digits) => number(v, digits) });
    $("software-note").textContent = count ? "Bei der Arbeitsagentur gemeldet, je Monat in Deutschland." : "Wie viele Arbeitslose auf eine gemeldete Stelle kommen.";
    $("software-text").textContent = count
      ? `Im ${month(now.period)} suchten ${number(now.unemployed)} Arbeitslose eine Stelle in der Softwareentwicklung (${change((now.unemployed / before.unemployed - 1) * 100)} zum Vorjahr). Gemeldet waren ${number(now.vacancies)} offene Stellen (${change((now.vacancies / before.vacancies - 1) * 100)}). `
        + `Im ${month(months[0].period)} waren es ${number(months[0].unemployed)} Arbeitslose und ${number(months[0].vacancies)} Stellen.`
      : `In der Softwareentwicklung kommen auf eine gemeldete Stelle ${number(ratio(now), 1)} Arbeitslose, in allen Berufen zusammen ${number(all(now), 1)}. Im ${month(months[0].period)} waren es ${number(ratio(months[0]), 1)} und ${number(all(months[0]), 1)}. Je höher die Linie, desto schwerer ist es, Arbeit zu finden.`;
  });
}

function postingsSection({ postings }) {
  const LINES = [
    { key: "de_software", name: "Software, Deutschland", color: "var(--s1)" }, { key: "us_software", name: "Software, USA", color: "var(--s2)" },
    { key: "de_total", name: "Alle Berufe, Deutschland", color: "var(--s3)" }, { key: "us_total", name: "Alle Berufe, USA", color: "var(--s4)" },
  ];
  const now = Object.fromEntries(LINES.map(({ key }) => [key, change(postings.at(-1)[key] - 100)]));
  panel("postings", { events: WITH_AI, rows: postings.map((r) => ({ period: r.period, ...Object.fromEntries(LINES.map(({ key }) => [key, r[key] - 100])) })), series: LINES, label: month, yearOf, zero: true, format: change, axis: change,
    title: "Liniendiagramm: Stellenanzeigen auf Indeed für Softwareentwicklung und für alle Berufe in Deutschland und den USA seit Februar 2020",
    shortNames: { de_software: "Software DE", us_software: "Software USA", de_total: "Alle DE", us_total: "Alle USA" } });
  const top = postings.reduce((best, r) => (r.de_software > best.de_software ? r : best));
  $("postings-text").textContent = `Anzeigen für Softwareentwicklung im ${month(postings.at(-1).period)}, verglichen mit Februar 2020: in Deutschland ${now.de_software}, in den USA ${now.us_software}. Für alle Berufe zusammen: in Deutschland ${now.de_total}, in den USA ${now.us_total}. `
    + `Am meisten Anzeigen für Softwareentwicklung gab es in Deutschland im ${month(top.period)}.`;
}

function hiringSection({ jobs }) {
  const COMPANIES = [{ key: "openai", name: "OpenAI", color: "var(--s1)" }, { key: "anthropic", name: "Anthropic", color: "var(--s2)" }];
  const [first, now] = [jobs[0], jobs.at(-1)];
  panel("hiring", { rows: jobs, series: COMPANIES, label: month, yearOf, zero: true, events: [], format: (v) => number(v), axis: (v, digits) => number(v, digits),
    title: "Liniendiagramm: ausgeschriebene Stellen für Softwareentwicklung bei OpenAI und Anthropic je Monat" });
  const all = (key) => `${number((now[key] / now[`${key}_all`]) * 100)}\u00a0% der ${number(now[`${key}_all`])}`;
  $("hiring-text").textContent = `Am ${longDate(now.day)} hatte OpenAI ${number(now.openai)} Stellen für Softwareentwicklung ausgeschrieben, Anthropic ${number(now.anthropic)}. Bei OpenAI sind das ${all("openai")} Anzeigen insgesamt, bei Anthropic ${all("anthropic")}. `
    + (jobs.length > 1 ? `Im ${month(first.period)} waren es ${number(first.openai)} und ${number(first.anthropic)}.` : "Das ist die erste Zählung. Jeden Monat kommt eine dazu, erst dann ist eine Entwicklung zu sehen.");
}

function layoffsSection({ layoffs }) {
  const now = layoffs.at(-1);
  const share = (r) => (r.ai / r.all) * 100;
  const top = layoffs.reduce((best, r) => (r.ai > best.ai ? r : best));
  const upTo = (year) => layoffs.filter((r) => yearOf(r.period) === String(year) && r.period.slice(5) <= now.period.slice(5));
  const [thisYear, lastYear] = [upTo(yearOf(now.period)), upTo(yearOf(now.period) - 1)];
  const sum = (rows, key) => rows.reduce((s, r) => s + r[key], 0);
  const span = now.period.endsWith("-01") ? `Im ${month(now.period)}` : `Von Januar bis ${month(now.period)}`;
  onSwitch("layoffs-mode", (mode) => {
    const count = mode === "count";
    panel("layoffs", { type: "column", zero: true, rows: layoffs.map((r) => ({ period: r.period, value: count ? r.ai : share(r) })), label: month, yearOf, events: [],
      series: [{ key: "value", name: count ? "mit KI begründete Entlassungen" : "der angekündigten Entlassungen mit KI begründet", color: "var(--s4)" }],
      title: count ? "Säulendiagramm: in den USA angekündigte Entlassungen, die Unternehmen mit KI begründen, je Monat" : "Säulendiagramm: Anteil der mit KI begründeten an allen in den USA angekündigten Entlassungen in Prozent",
      format: count ? (v) => number(v) : (v) => `${number(v, 1)}\u00a0%`, axis: count ? (v, digits) => number(v, digits) : percentAxis });
    $("layoffs-note").textContent = count ? "Von Unternehmen angekündigt, je Monat." : "Anteil an allen angekündigten Entlassungen in Prozent.";
    $("layoffs-text").textContent = count
      ? `Im ${month(now.period)} haben Unternehmen in den USA ${number(now.ai)} Entlassungen angekündigt und mit KI begründet, am meisten waren es im ${month(top.period)} mit ${number(top.ai)}. ${span} waren es zusammen ${number(sum(thisYear, "ai"))}`
        + (lastYear.length === thisYear.length ? `, im gleichen Zeitraum ein Jahr zuvor ${number(sum(lastYear, "ai"))}.` : ".")
      : `Im ${month(now.period)} wurden ${number(share(now))}\u00a0% der in den USA angekündigten Entlassungen mit KI begründet. ${span} waren es ${number((sum(thisYear, "ai") / sum(thisYear, "all")) * 100)}\u00a0%. Die übrigen hatten andere Gründe, zum Beispiel die Wirtschaftslage oder Schließungen.`;
  });
}

/** Hours as people say them: 36 Sek., 4 Min., 2,0 Std. */
const span = (h) => (h < 1 / 60 ? `${number(h * 3600)} Sek.` : h < 1 ? `${number(h * 60)} Min.` : `${number(h, 1)} Std.`);

function progressSection({ tests, tasks, experts }) {
  const now = tests.at(-1);
  const first = (key) => tests.find((r) => r[key] !== null);
  const percent = (v) => `${number(v)}\u00a0%`;
  const at = (period) => tasks.find((r) => r.period === period).hours;
  onSwitch("progress-mode", (mode) => {
    if (mode === "tests") {
      panel("progress", { rows: tests.map((r) => ({ ...r, experts })), zero: true, events: ["chatgpt"], label: month, yearOf, format: percent, axis: percentAxis,
        series: [{ key: "science", name: "Wissenschaftsfragen", color: "var(--s1)" }, { key: "math", name: "Schwere Mathematik", color: "var(--s2)" }, { key: "experts", name: "Fachleute bei den Wissenschaftsfragen", color: "var(--muted)" }],
        shortNames: { science: "Wissenschaft", math: "Mathematik", experts: "Fachleute" }, title: "Liniendiagramm: richtig gelöste Aufgaben des jeweils besten KI-Systems in Prozent" });
      $("progress-note").textContent = "Richtig gelöste Aufgaben in Prozent, jeweils das beste KI-System bis zu diesem Monat.";
      $("progress-text").textContent = `Im ${month(first("science").period)} löste das beste getestete System ${percent(first("science").science)} der Wissenschaftsfragen, im ${month(now.period)} waren es ${percent(now.science)}. Fachleute mit Doktortitel kamen auf ${percent(experts)}. `
        + `Bei schweren Matheaufgaben stieg der Wert seit ${month(first("math").period)} von ${percent(first("math").math)} auf ${percent(now.math)}. Eine gute Prüfung heißt aber nicht, dass KI einen ganzen Beruf übernehmen kann.`;
      return;
    }
    panel("progress", { rows: tasks, zero: true, events: ["chatgpt"], label: month, yearOf, format: span, axis: (v, digits) => number(v, digits), shortNames: { hours: "" },
      series: [{ key: "hours", name: "Länge der Aufgaben", color: "var(--s1)" }], title: "Liniendiagramm: Länge der Programmieraufgaben, die KI in der Hälfte der Fälle schafft, in Stunden" });
    $("progress-note").textContent = "Länge der Aufgaben, die das beste KI-System in der Hälfte der Fälle schafft, in Stunden.";
    $("progress-text").textContent = `Gemessen wird, wie lange ein Mensch vom Fach für eine Aufgabe braucht. Als ChatGPT erschien, waren es rund ${number(at("2022-11") * 3600)} Sekunden, im ${month("2023-03")} schon ${number(at("2023-03") * 60)} Minuten `
      + `und im ${month(tasks.at(-1).period)} rund ${number(tasks.at(-1).hours)} Stunden. Es geht vor allem um Programmieraufgaben. Werte über 16 Stunden sind unsicher.`;
  });
}

registerApp();
loadData("arbeit").then((data) => {
  tiles(data);
  marketSection(data);
  hoursSection(data.hours);
  jobsSection(data.occupations);
  outlookSection(data.outlook);
  $("stand").textContent = `Stand: ${longDate(data.generated_at)}.`;
}).catch(showError);
loadData("software").then((data) => {
  softwareSection(data);
  postingsSection(data);
}).catch((error) => { $("software-section").hidden = $("postings-section").hidden = true; showError(error); });
loadData("ki_stellen").then(hiringSection).catch((error) => { $("hiring-section").hidden = true; showError(error); });
loadData("ki_entlassungen").then(layoffsSection).catch((error) => { $("layoffs-section").hidden = true; showError(error); });
loadData("ki").then(progressSection).catch((error) => { $("progress-section").hidden = true; showError(error); });
