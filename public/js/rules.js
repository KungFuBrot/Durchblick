/* Rules for the benefits check. Pure functions: no DOM, no network, no storage.
 *
 * check(input) returns one entry per benefit:
 *   status  "likely" | "maybe" | "have" | "unlikely"  ("have": already received)
 *   amount  short text or "" (only fixed rates and rough monthly estimates)
 *   reasons list of short German sentences
 *
 * The result is an orientation, not a legal calculation. Whenever a rule is
 * simplified, the code prefers "maybe" over a clear answer.
 * Amounts and sources: PARAMS below; how to maintain them: docs/technical.md
 */

export const PARAMS = {
  asOf: "2026-12-25",
  validFor: "Januar 2027",
  // SGB XII, Anlage zu § 28; frozen until 30 June 2028 (Haushaltsbegleitgesetz 2027)
  standardRate: { single: 563, partner: 506, adultChild: 451, age14to17: 471, age6to13: 390, age0to5: 357 },
  childBonus: 25, // § 72 SGB II
  singleParentExtra: { low: 0.36, perChild: 0.12, max: 0.6 }, // § 21 (3) SGB II
  pregnancyExtra: 0.17, // § 21 (2) SGB II, from week 13
  assetsSgb2: [[0, 5000], [30, 10000], [40, 12500], [50, 20000]], // § 12 (2) SGB II, [from completed age, euro]
  assetsSgb12: { adult: 10000, child: 500 }, // VO zu § 90 (2) Nr. 9 SGB XII
  childBenefit: 259, // § 6 BKGG / § 66 EStG
  childSupplement: { max: 304, minIncomeCouple: 900, minIncomeSingle: 600, taper: 0.45, assetsFirst: 40000, assetsNext: 15000 }, // § 6a BKGG
  advanceMaintenance: { age0to5: 238, age6to11: 312, age12to17: 410, minIncome: 600 }, // § 2 UhVorschG: 497/571/669 minus 259
  copayment: { usual: 0.02, chronic: 0.01 }, // § 62 (1) SGB V; (2): with basic income support only the single rate counts
  careAllowance: { 2: 347, 3: 599, 4: 800, 5: 990 }, // § 37 SGB XI
  parentalAllowance: { min: 300, max: 1800, incomeLimit: 175000 }, // §§ 1, 2 BEEG
  housing: {
    minimum: 15,
    assetsFirst: 60000, assetsNext: 30000, assetsMax: 120000,
    // Anlage 1 WoGG: maximum rent by household size (1-5, then per extra person), levels I-VII
    maxRent: [
      [361, 408, 456, 511, 562, 615, 677],
      [437, 493, 551, 619, 680, 745, 820],
      [521, 587, 657, 737, 809, 887, 975],
      [608, 686, 766, 858, 946, 1035, 1139],
      [694, 782, 875, 982, 1080, 1183, 1302],
    ],
    maxRentExtra: [82, 94, 106, 119, 129, 149, 163],
    heating: [110.4, 142.6, 170.2, 197.8, 225.4], heatingExtra: 27.6, // § 12 (6)
    climate: [19.2, 24.8, 29.6, 34.4, 39.2], climateExtra: 4.8, // § 12 (7)
    // Anlage 2 WoGG
    a: [4e-2, 3e-2, 2e-2, 1e-2, 0, -1e-2, -2e-2, -3e-2],
    b: [4.797e-4, 3.571e-4, 2.917e-4, 2.163e-4, 1.907e-4, 1.722e-4, 1.592e-4, 1.583e-4],
    c: [4.08e-5, 3.04e-5, 2.45e-5, 1.76e-5, 1.72e-5, 1.66e-5, 1.65e-5, 1.65e-5],
    singleParentAllowance: 1320 / 12, // § 17 Nr. 3
    workExpenses: 1230 / 12, pensionExpenses: 102 / 12, // § 9a EStG
    minRent: [54, 67, 79, 92, 103, 103, 115, 128], // Anlage 3: smaller values are replaced
    minIncome: [396, 679, 906, 1132, 1358, 1585, 1811, 2037],
    // § 16 depends on whether tax and contributions are due. Approximation by gross pay:
    minijob: 633, taxFrom: 1450,
  },
};

const sum = (list) => list.reduce((a, b) => a + b, 0);
const euro = (value) => `${Math.round(value).toLocaleString("de-DE")} €`;
const roughly = (value) => `grob ${euro(Math.max(10, Math.round(value / 10) * 10))} im Monat`;

/** Fill gaps so that every rule can rely on numbers and lists. */
export function normalize(raw) {
  const number = (v) => (Number.isFinite(Number(v)) && Number(v) > 0 ? Number(v) : 0);
  const adults = raw.partner ? 2 : 1;
  return {
    age: number(raw.age),
    partnerAge: raw.partner ? number(raw.partnerAge) : 0,
    adults,
    children: (raw.children ?? []).map(childAge).filter((age) => age !== null && age < 25),
    situation: new Set(raw.situation ?? []),
    maintenanceMissing: Boolean(raw.maintenanceMissing),
    careLevel: Math.min(5, number(raw.careLevel)),
    housing: raw.housing === "own" ? "own" : raw.housing === "none" ? "none" : "rent",
    coldRent: number(raw.coldRent),
    heating: number(raw.heating),
    rentLevel: Math.min(7, number(raw.rentLevel)), // 0 = unknown
    // Up to two earners; the allowance for earned income counts per person.
    earners: [
      { gross: number(raw.gross), net: Math.min(number(raw.net) || number(raw.gross), number(raw.gross)) },
      ...(raw.partner ? [{ gross: number(raw.partnerGross), net: Math.min(number(raw.partnerNet) || number(raw.partnerGross), number(raw.partnerGross)) }] : []),
    ],
    pension: number(raw.pension),
    otherIncome: number(raw.otherIncome),
    assets: number(raw.assets),
  };
}
/** Ages of children: 0 is a valid age, empty fields are not. */
function childAge(value) {
  const n = Number(value);
  return value === "" || value === null || !Number.isFinite(n) || n < 0 ? null : Math.floor(n);
}

/** § 11b (2) and (3) SGB II: 100 € plus a share of further earnings. */
export function earnedIncomeAllowance(gross, hasMinorChild) {
  if (gross <= 0) return 0;
  const cap = hasMinorChild ? 1500 : 1200;
  const part = (from, to, share) => Math.max(0, Math.min(gross, to) - from) * share;
  return Math.min(gross, 100) + part(100, 520, 0.2) + part(520, 1000, 0.3) + part(1000, cap, 0.1);
}

export function childRate(age) {
  const r = PARAMS.standardRate;
  if (age >= 18) return r.adultChild;
  return age >= 14 ? r.age14to17 : age >= 6 ? r.age6to13 : r.age0to5;
}

/** § 21 (2) SGB II */
const pregnancyExtra = (x) => (x.situation.has("pregnant") ? PARAMS.pregnancyExtra * (x.adults === 2 ? PARAMS.standardRate.partner : PARAMS.standardRate.single) : 0);

function singleParentExtra(x) {
  const minors = x.children.filter((a) => a < 18);
  if (x.adults !== 1 || !minors.length) return 0;
  const p = PARAMS.singleParentExtra;
  const under16 = minors.filter((a) => a < 16).length;
  const low = minors.some((a) => a < 7) || under16 === 2 || under16 === 3 ? p.low : 0;
  return PARAMS.standardRate.single * Math.min(p.max, Math.max(low, minors.length * p.perChild));
}

/** Needs and countable income under SGB II, split so that Kinderzuschlag can reuse them. */
export function basicNeeds(x) {
  const r = PARAMS.standardRate;
  const minor = x.children.some((a) => a < 18);
  const rent = x.coldRent + x.heating;
  let adultNeeds = x.adults === 2 ? 2 * r.partner : r.single;
  adultNeeds += singleParentExtra(x);
  adultNeeds += pregnancyExtra(x);
  const childNeeds = sum(x.children.map((a) => childRate(a) + PARAMS.childBonus));
  const earned = sum(x.earners.map((e) => Math.max(0, e.net - earnedIncomeAllowance(e.gross, minor))));
  const other = Math.max(0, x.pension + x.otherIncome - (earned ? 0 : 30)); // flat 30 € insurance allowance
  const childBenefit = x.children.length * PARAMS.childBenefit;
  return { rent, adultNeeds, childNeeds, total: adultNeeds + childNeeds + rent, earned, other, childBenefit, income: earned + other + childBenefit };
}

export function assetLimitSgb2(x) {
  const limit = (age) => PARAMS.assetsSgb2.findLast(([fromAge]) => age >= fromAge)[1];
  return sum([x.age, ...(x.adults === 2 ? [x.partnerAge || x.age] : []), ...x.children].map(limit));
}

/** § 19 WoGG for one rent level (0-6). Returns the monthly amount before the minimum applies. */
export function housingBenefit(x, level) {
  const h = PARAMS.housing;
  const n = Math.min(8, x.adults + x.children.length);
  const pick = (list, extra) => (n <= 5 ? list[n - 1] : list[4] + (n - 5) * extra);
  const maxRent = (n <= 5 ? h.maxRent[n - 1][level] : h.maxRent[4][level] + (n - 5) * h.maxRentExtra[level]) + pick(h.climate, h.climateExtra);
  const rent = Math.max(h.minRent[n - 1], Math.min(x.coldRent, maxRent) + pick(h.heating, h.heatingExtra));

  // § 16: 10 % each for income tax, health and pension insurance, if they have to be paid.
  const taxed = sum(x.earners.map((e) => e.gross)) > h.taxFrom * x.adults;
  const earned = sum(x.earners.map((e) => (e.gross <= h.minijob ? e.gross
    : Math.max(0, e.gross - h.workExpenses) * (taxed ? 0.7 : 0.8))));
  const pension = Math.max(0, x.pension - h.pensionExpenses) * 0.9;
  const single = x.adults === 1 && x.children.some((a) => a < 18) ? h.singleParentAllowance : 0;
  const income = Math.max(0, earned + pension + x.otherIncome - single);

  const [a, b, c] = [h.a[n - 1], h.b[n - 1], h.c[n - 1]];
  const y = Math.max(income, h.minIncome[n - 1]);
  const amount = 1.15 * (rent - (a + b * rent + c * y) * y);
  return { amount: Math.min(Math.max(0, amount), rent), income, rent };
}

const RETIREMENT_AGE = 67; // § 41 SGB XII; people born before 1964 reach it a little earlier

const entry = (id, name, law, link, status, reasons, amount = "") => ({ id, name, law, link, status, reasons, amount });

export function check(raw) {
  const x = normalize(raw);
  const has = (key) => x.situation.has(key);
  const minors = x.children.filter((a) => a < 18);
  const ages = x.adults === 2 ? [x.age, x.partnerAge || x.age] : [x.age];
  const allRetired = ages.every((age) => age >= RETIREMENT_AGE);
  const anyRetired = ages.some((age) => age >= RETIREMENT_AGE);
  const mixed = anyRetired && !allRetired; // one partner under SGB II, the other under SGB XII
  const nearRetirement = !anyRetired && ages.some((age) => age >= 65);
  const needs = basicNeeds(x);
  const gap = needs.total - needs.income;
  const recipient = has("recipient"); // already gets basic income support ...
  const sgb12 = allRetired || (has("disabled") && x.adults === 1); // ... under SGB XII instead of SGB II
  const deducted = "Es wird auf die Grundsicherung angerechnet.";
  const results = [];

  /* ---- Wohngeld is needed first: it is one way out of Grundsicherung ---- */
  const levels = x.rentLevel ? [x.rentLevel - 1] : [0, 2, 6];
  const housing = levels.map((l) => housingBenefit(x, l));
  const [lowest, highest] = [housing[0].amount, housing.at(-1).amount];
  const members = x.adults + x.children.length;
  const h = PARAMS.housing;
  const housingAssets = Math.min(h.assetsMax, h.assetsFirst + (members - 1) * h.assetsNext);
  const housingOk = x.housing !== "none" && x.coldRent > 0 && x.assets <= housingAssets;

  /* ---- Kinderzuschlag amount ---- */
  const ks = PARAMS.childSupplement;
  const grossIncome = sum(x.earners.map((e) => e.gross)) + x.pension + x.otherIncome;
  const minIncome = x.adults === 2 ? ks.minIncomeCouple : ks.minIncomeSingle;
  // Parents' share of the rent (12th report on the subsistence minimum): simplified fixed shares.
  const share = (x.adults === 2 ? [1, 0.83, 0.71, 0.62, 0.55, 0.5] : [1, 0.77, 0.63, 0.53, 0.46, 0.4])[Math.min(5, x.children.length)];
  const parentNeeds = needs.adultNeeds + needs.rent * share;
  const over = needs.earned + needs.other - parentNeeds;
  const fromEarnings = Math.max(0, Math.min(over, needs.earned));
  const supplement = Math.max(0, x.children.length * ks.max - fromEarnings * ks.taper - Math.max(0, over - fromEarnings));
  const supplementAssets = ks.assetsFirst + (members - 1) * ks.assetsNext;
  const supplementOpen = x.children.length > 0 && grossIncome >= minIncome && supplement > 0 && x.assets <= supplementAssets;

  /* ---- Unterhaltsvorschuss amount ---- */
  const am = PARAMS.advanceMaintenance;
  const teens = minors.filter((age) => age >= 12);
  const advanceOpen = x.adults === 1 && minors.length > 0 && x.maintenanceMissing;
  const advance = !advanceOpen ? 0
    : sum(minors.map((age) => (age < 6 ? am.age0to5 : age < 12 ? am.age6to11 : grossIncome >= am.minIncome ? am.age12to17 : 0)));
  const gapAfterAdvance = gap - advance;

  const alternatives = (housingOk ? highest : 0) + (supplementOpen ? supplement : 0) + advance;
  const alternativesCover = alternatives > 0 && gap > 0 && gap <= alternatives;

  /* ---- Grundsicherungsgeld (SGB II) ---- */
  {
    const reasons = [];
    let status = "unlikely";
    let amount = "";
    const limit = assetLimitSgb2(x);
    if (recipient && !sgb12) {
      status = "have";
      reasons.push(gap > 0 ? `Nach deinen Angaben liegt der Bedarf bei etwa ${euro(needs.total)}, das anrechenbare Einkommen bei ${euro(needs.income)}. Weicht dein Bescheid stark ab, lass ihn kostenlos prüfen.`
        : "Nach deinen Angaben deckt dein Einkommen den Bedarf. Dann passen Wohngeld oder Kinderzuschlag vielleicht besser.");
      reasons.push("Melde dem Jobcenter, wenn sich Einkommen, Miete oder Haushalt ändern.");
    } else if (allRetired) {
      reasons.push("Diese Leistung gibt es nur bis zur Regelaltersgrenze. Danach ist die Grundsicherung im Alter zuständig.");
    } else if (has("disabled")) {
      status = gap > 0 && !recipient ? "maybe" : "unlikely";
      reasons.push("Bei dauerhaft voller Erwerbsminderung ist meist die Grundsicherung bei Erwerbsminderung zuständig.");
    } else if (gap <= 0) {
      reasons.push(`Dein anrechenbares Einkommen (${euro(needs.income)}) deckt den Bedarf (${euro(needs.total)}).`);
      if (gap > -100) { status = "maybe"; reasons.push("Es ist aber knapp. Eine genaue Berechnung kann anders ausfallen."); }
    } else if (x.assets > limit) {
      reasons.push(`Dein Vermögen liegt über den Freibeträgen von zusammen ${euro(limit)}.`);
      reasons.push("Auto, selbst genutzte Wohnung und Altersvorsorge zählen oft nicht mit.");
      status = x.assets > limit * 1.5 ? "unlikely" : "maybe";
    } else {
      reasons.push(`Dein Bedarf liegt bei etwa ${euro(needs.total)}, dein anrechenbares Einkommen bei ${euro(needs.income)}.`);
      if (has("student")) {
        status = "maybe";
        reasons.push("In Studium und Ausbildung gelten Ausschlüsse. Meist geht BAföG vor.");
      } else if (mixed) {
        status = "maybe";
        reasons.push("Bei euch ist eine Person über der Altersgrenze. Dann werden Grundsicherungsgeld und Grundsicherung im Alter getrennt berechnet.");
      } else if (alternativesCover) {
        status = "maybe";
        reasons.push("Wohngeld, Kinderzuschlag oder Unterhaltsvorschuss könnten die Lücke schließen. Sie gehen vor.");
      } else {
        status = gapAfterAdvance > 50 ? "likely" : "maybe";
        amount = roughly(gapAfterAdvance);
        if (advance) reasons.push("Der mögliche Unterhaltsvorschuss ist im Betrag schon abgezogen.");
        reasons.push("Bei hoher Miete übernimmt das Jobcenter unter Umständen nur einen Teil.");
      }
    }
    results.push(entry("grundsicherungsgeld", "Grundsicherungsgeld (früher Bürgergeld)", "SGB II, §§ 7–12, 20–22",
      "https://www.arbeitsagentur.de/grundsicherung", status, reasons, amount));
  }

  /* ---- Grundsicherung im Alter und bei Erwerbsminderung (SGB XII) ---- */
  {
    const reasons = [];
    let status = "unlikely";
    let amount = "";
    const limit = x.adults * PARAMS.assetsSgb12.adult + x.children.length * PARAMS.assetsSgb12.child;
    if (recipient && sgb12) {
      status = "have";
      reasons.push("Ab der Regelaltersgrenze und bei dauerhaft voller Erwerbsminderung ist das Sozialamt zuständig, nicht das Jobcenter.");
    } else if (!(anyRetired || nearRetirement || has("disabled"))) {
      reasons.push("Voraussetzung ist die Regelaltersgrenze oder eine dauerhafte volle Erwerbsminderung.");
    } else if (x.assets > limit) {
      reasons.push(`Dein Vermögen liegt über der Grenze von ${euro(limit)}.`);
    } else if (gap > 0) {
      status = (nearRetirement && !has("disabled")) || mixed ? "maybe" : "likely";
      if (status === "likely") amount = roughly(gap);
      reasons.push(`Dein Bedarf liegt bei etwa ${euro(needs.total)}, dein anrechenbares Einkommen bei ${euro(needs.income)}.`);
      if (mixed) reasons.push("Der Anspruch gilt nur für die Person, die die Altersgrenze erreicht hat.");
      else if (status === "maybe") reasons.push("Ob du die Altersgrenze schon erreicht hast, hängt vom Geburtsjahr ab.");
      if (housingOk && gap <= highest) { status = "maybe"; amount = ""; reasons.push("Wohngeld könnte für dich reichen oder günstiger sein."); }
    } else {
      status = gap > -300 && x.pension > 0 ? "maybe" : "unlikely";
      reasons.push(`Dein Einkommen (${euro(needs.income)}) deckt den Bedarf (${euro(needs.total)}).`);
      if (status === "maybe") reasons.push("Mit mindestens 33 Jahren Grundrentenzeiten bleibt ein Teil der Rente anrechnungsfrei. Dann kann doch ein Anspruch bestehen.");
    }
    results.push(entry("grundsicherung-alter", "Grundsicherung im Alter und bei Erwerbsminderung", "SGB XII, §§ 41–43, 82a, 90",
      "https://www.deutsche-rentenversicherung.de/DRV/DE/Rente/In-der-Rente/Grundsicherung/grundsicherung_node.html", status, reasons, amount));
  }

  /* ---- Wohngeld ---- */
  {
    const reasons = [];
    let status = "unlikely";
    let amount = "";
    if (x.housing === "none" || !x.coldRent) {
      reasons.push("Ohne eigene Wohnkosten gibt es kein Wohngeld.");
    } else if (x.assets > housingAssets) {
      reasons.push(`Dein Vermögen liegt über der Grenze von ${euro(housingAssets)}.`);
    } else if (highest < h.minimum) {
      reasons.push("Dein Einkommen ist für deine Haushaltsgröße und Wohnkosten zu hoch.");
    } else if (recipient && gap > 0 && !alternativesCover) {
      reasons.push("Wer Grundsicherung mit Wohnkosten bekommt, ist vom Wohngeld ausgeschlossen.");
    } else if (recipient) {
      status = "maybe";
      reasons.push("Beides gleichzeitig ist nicht möglich. Nach deinen Angaben könnte Wohngeld die Grundsicherung aber ersetzen.");
      reasons.push("Lass dir beides ausrechnen, bevor du wechselst.");
    } else if (gap > 0 && !alternativesCover) {
      status = "maybe";
      reasons.push("Dein Einkommen reicht wahrscheinlich auch mit Wohngeld nicht zum Leben. Dann geht Grundsicherung vor.");
      reasons.push("Beides gleichzeitig ist nicht möglich.");
    } else if (has("student") && x.adults === 1 && !x.children.length) {
      status = "maybe";
      reasons.push("Wer dem Grunde nach BAföG bekommen kann, ist allein lebend meist ausgeschlossen.");
    } else {
      status = lowest >= h.minimum ? "likely" : "maybe";
      amount = lowest >= h.minimum && Math.round(highest) !== Math.round(lowest)
        ? `grob ${euro(Math.round(lowest / 10) * 10)} bis ${euro(Math.round(highest / 10) * 10)} im Monat`
        : status === "likely" ? roughly(highest) : "";
      reasons.push("Dein Einkommen passt zu Haushaltsgröße und Wohnkosten.");
      if (!x.rentLevel) reasons.push("Der Betrag hängt von der Mietenstufe deines Wohnorts ab.");
    }
    if (x.housing === "own" && status !== "unlikely") reasons.push("Für selbst genutztes Eigentum heißt die Leistung Lastenzuschuss.");
    results.push(entry("wohngeld", "Wohngeld", "WoGG, §§ 3–8, 12, 14–21",
      "https://www.bmwsb.bund.de/DE/wohnen/wohngeld/wohngeld_node.html", status, reasons, amount));
  }

  /* ---- Kindergeld ---- */
  {
    const eligible = x.children.length;
    const adultsAmong = x.children.filter((a) => a >= 18).length;
    const reasons = [];
    let status = "unlikely";
    if (!eligible) reasons.push("Kindergeld gibt es nur mit Kindern im Haushalt.");
    else {
      status = minors.length ? "likely" : "maybe";
      reasons.push("Kindergeld gibt es unabhängig vom Einkommen.");
      if (adultsAmong) reasons.push("Ab 18 Jahren nur in Ausbildung, Studium oder unter weiteren Bedingungen, höchstens bis 25.");
      if (recipient) reasons.push(deducted);
    }
    results.push(entry("kindergeld", "Kindergeld", "EStG, §§ 62–78; BKGG", "https://www.arbeitsagentur.de/familie-und-kinder/kindergeld",
      status, reasons, minors.length ? `${euro(minors.length * PARAMS.childBenefit)} im Monat` : ""));
  }

  /* ---- Kinderzuschlag ---- */
  {
    const reasons = [];
    let status = "unlikely";
    let amount = "";
    if (!x.children.length) {
      reasons.push("Den Kinderzuschlag gibt es nur mit Kindern im Haushalt.");
    } else if (grossIncome < minIncome) {
      reasons.push(`Nötig ist ein Mindesteinkommen von ${euro(minIncome)} brutto im Monat.`);
    } else if (x.assets > supplementAssets) {
      reasons.push(`Dein Vermögen liegt über der Grenze von ${euro(supplementAssets)}.`);
    } else if (supplement <= 0) {
      reasons.push("Dein Einkommen ist für den Kinderzuschlag zu hoch.");
      if (supplement === 0 && over * ks.taper < x.children.length * ks.max * 1.15) { status = "maybe"; reasons.push("Es ist aber knapp."); }
    } else if (recipient && gap > alternatives + 100) {
      reasons.push("Kinderzuschlag gibt es nur, wenn damit keine Grundsicherung mehr nötig ist.");
    } else if (gap > alternatives + 100) {
      status = "maybe";
      reasons.push("Auch mit Kinderzuschlag und Wohngeld bliebe wahrscheinlich eine Lücke. Dann geht Grundsicherung vor.");
    } else {
      status = supplement > 30 ? "likely" : "maybe";
      amount = roughly(supplement);
      reasons.push(`Dein Einkommen liegt über dem Minimum und ist nicht zu hoch. Möglich sind bis zu ${euro(ks.max)} je Kind.`);
      if (recipient) reasons.push("Beides gleichzeitig ist nicht möglich. Kinderzuschlag und Wohngeld können die Grundsicherung aber ersetzen.");
    }
    results.push(entry("kinderzuschlag", "Kinderzuschlag", "BKGG, § 6a",
      "https://www.arbeitsagentur.de/familie-und-kinder/kinderzuschlag-verstehen", status, reasons, amount));
  }

  /* ---- Bildung und Teilhabe ---- */
  {
    const base = results.filter((r) => ["grundsicherungsgeld", "wohngeld", "kinderzuschlag"].includes(r.id)).map((r) => r.status);
    const status = !x.children.length ? "unlikely" : recipient || base.includes("likely") ? "likely" : base.includes("maybe") ? "maybe" : "unlikely";
    results.push(entry("bildung-teilhabe", "Bildung und Teilhabe", "SGB II, § 28; BKGG, § 6b",
      "https://www.bmas.de/DE/Arbeit/Grundsicherung-fuer-Arbeitsuchende/Bildungspaket/bildungspaket.html", status,
      [!x.children.length ? "Das Bildungspaket ist für Kinder, Jugendliche und junge Erwachsene in Schule oder Kita."
        : status === "unlikely" ? "Voraussetzung ist Grundsicherung, Wohngeld oder Kinderzuschlag."
        : "Wer Grundsicherung, Wohngeld oder Kinderzuschlag bekommt, erhält Zuschüsse für Schulbedarf, Ausflüge, Mittagessen, Nachhilfe und Vereine."]));
  }

  /* ---- Unterhaltsvorschuss ---- */
  {
    const reasons = [];
    let status = "unlikely";
    let amount = "";
    if (!minors.length || x.adults !== 1) {
      reasons.push("Unterhaltsvorschuss ist für Kinder von Alleinerziehenden.");
    } else if (!x.maintenanceMissing) {
      reasons.push("Voraussetzung ist, dass der andere Elternteil keinen, zu wenig oder unregelmäßig Unterhalt zahlt.");
    } else {
      status = advance ? "likely" : "maybe";
      amount = advance ? `bis zu ${euro(advance)} im Monat` : "";
      reasons.push("Der Staat springt ein, wenn der andere Elternteil nicht zahlt. Unterhalt, der doch kommt, wird abgezogen.");
      if (teens.length && grossIncome < am.minIncome) reasons.push(`Ab 12 Jahren sind bei Bezug von Grundsicherung mindestens ${euro(am.minIncome)} brutto Einkommen nötig.`);
      if (recipient) reasons.push(deducted);
    }
    results.push(entry("unterhaltsvorschuss", "Unterhaltsvorschuss", "UhVorschG, §§ 1–2",
      "https://familienportal.de/familienportal/familienleistungen/unterhaltsvorschuss", status, reasons, amount));
  }

  /* ---- Elterngeld ---- */
  {
    const p = PARAMS.parentalAllowance;
    const baby = x.children.some((a) => a < 1);
    const toddler = x.children.some((a) => a >= 1 && a < 3);
    const expecting = has("pregnant");
    const rich = grossIncome * 12 > p.incomeLimit * 1.15;
    const status = rich || !(baby || toddler || expecting) ? "unlikely" : baby || expecting ? "likely" : "maybe";
    const reasons = rich ? [`Über ${euro(p.incomeLimit)} zu versteuerndem Jahreseinkommen gibt es kein Elterngeld.`]
      : baby || expecting ? [`${expecting && !baby ? "Nach der Geburt" : "Für dein Baby"}: 65 bis 100 % des wegfallenden Nettoeinkommens, auch ohne vorherige Arbeit mindestens ${euro(p.min)}.`, "Es wird nur drei Monate rückwirkend gezahlt. Stelle den Antrag also bald nach der Geburt."]
      : toddler ? ["Basiselterngeld gibt es bis zum 14. Lebensmonat, ElterngeldPlus unter Bedingungen bis zum 32."]
      : ["Elterngeld gibt es für Eltern von Babys und Kleinkindern."];
    if (recipient && status !== "unlikely") reasons.push(`Auf die Grundsicherung wird es angerechnet. Wer vor der Geburt gearbeitet hat, behält bis zu ${euro(p.min)}.`);
    results.push(entry("elterngeld", "Elterngeld", "BEEG, §§ 1–4", "https://familienportal.de/familienportal/familienleistungen/elterngeld",
      status, reasons, status === "likely" ? `${euro(p.min)} bis ${euro(p.max)} im Monat` : ""));
  }

  /* ---- Arbeitslosengeld ---- */
  {
    const reasons = [];
    let status = "unlikely";
    if (!has("unemployed")) reasons.push("Arbeitslosengeld setzt voraus, dass du arbeitslos bist oder es bald wirst.");
    else if (allRetired) reasons.push("Ab der Regelaltersgrenze gibt es kein Arbeitslosengeld mehr.");
    else if (has("insured12")) {
      status = "likely";
      reasons.push(`Du warst mindestens 12 der letzten 30 Monate versichert. Es gibt ${minors.length ? "67" : "60"} % des pauschalierten Nettolohns.`);
      reasons.push("Melde dich spätestens am ersten Tag der Arbeitslosigkeit arbeitslos.");
    } else {
      status = "maybe";
      reasons.push("Nötig sind 12 Versicherungsmonate in den letzten 30 Monaten. Bei vielen kurzen Jobs reichen manchmal sechs.");
    }
    results.push(entry("arbeitslosengeld", "Arbeitslosengeld", "SGB III, §§ 136–151",
      "https://www.arbeitsagentur.de/arbeitslos-arbeit-finden/arbeitslosengeld", status, reasons));
  }

  /* ---- BAföG ---- */
  {
    const student = has("student");
    const status = student ? "maybe" : "unlikely";
    results.push(entry("bafoeg", "BAföG", "BAföG, §§ 1–11", "https://www.bafög.de", status,
      !student ? ["BAföG ist für Schule, Studium und manche Ausbildungen."]
        : x.age >= 45 ? ["Zu Beginn der Ausbildung darfst du höchstens 44 Jahre alt gewesen sein. Es gibt Ausnahmen."]
        : ["Meist zählt auch das Einkommen deiner Eltern. Das fragt dieser Check nicht ab.", "Ein Antrag lohnt sich oft auch dann, wenn du unsicher bist."]));
  }

  /* ---- Pflege ---- */
  {
    const amount = PARAMS.careAllowance[x.careLevel];
    const status = x.careLevel >= 2 ? "likely" : x.careLevel === 1 || has("care") ? "maybe" : "unlikely";
    results.push(entry("pflege", "Pflegegeld und Pflegeleistungen", "SGB XI, §§ 14–15, 28a, 36–45b",
      "https://www.bundesgesundheitsministerium.de/themen/pflege.html", status,
      x.careLevel >= 2 ? ["Pflegegeld gibt es, wenn Angehörige oder andere dich zu Hause pflegen.", "Stattdessen oder kombiniert sind Sachleistungen durch einen Pflegedienst möglich."]
        : x.careLevel === 1 ? ["Bei Pflegegrad 1 gibt es kein Pflegegeld, aber Beratung, Hilfsmittel und Zuschüsse zum Umbau."]
        : has("care") ? ["Beantrage einen Pflegegrad bei deiner Pflegekasse. Danach richten sich alle Leistungen."]
        : ["Voraussetzung ist ein Pflegegrad."],
      amount ? `${euro(amount)} Pflegegeld im Monat` : ""));
  }

  /* ---- Rundfunkbeitrag ---- */
  {
    // Where housing benefit and child supplement come first, there will be no notice that exempts.
    const base = results.filter((r) => ["grundsicherungsgeld", "grundsicherung-alter", "bafoeg"].includes(r.id)
      && !(r.id === "grundsicherungsgeld" && r.status === "maybe" && alternativesCover)).map((r) => r.status);
    const status = recipient || base.includes("likely") ? "likely" : base.includes("maybe") ? "maybe" : "unlikely";
    results.push(entry("rundfunkbeitrag", "Befreiung vom Rundfunkbeitrag", "RBStV, § 4",
      "https://www.rundfunkbeitrag.de/buergerinnen-und-buerger/formulare/befreiung-oder-ermaessigung-beantragen", status,
      [status === "unlikely" ? "Befreit wird vor allem, wer Grundsicherung oder BAföG bekommt." : "Mit einem Bescheid über Grundsicherung oder BAföG kannst du dich befreien lassen. Wohngeld allein reicht nicht."]));
  }

  if (recipient) results.push(...extrasForRecipients(x, sgb12));

  const order = { likely: 0, maybe: 1, have: 2, unlikely: 3 };
  return { results: results.sort((p, q) => order[p.status] - order[q.status]), needs };
}

/** What people with basic income support often do not know. Only shown to them. */
function extrasForRecipients(x, sgb12) {
  const pregnant = x.situation.has("pregnant");
  const [pregnancy, single] = [pregnancyExtra(x), singleParentExtra(x)];
  const year = 12 * PARAMS.standardRate.single;
  const office = "https://www.arbeitsagentur.de/grundsicherung";
  return [
    entry("mehrbedarf", "Mehrbedarf", sgb12 ? "SGB XII, § 30" : "SGB II, § 21", office, pregnancy + single > 0 ? "likely" : "maybe", [
      ...(pregnancy ? ["Ab der 13. Schwangerschaftswoche gibt es 17 % des Regelbedarfs zusätzlich."] : []),
      ...(single ? ["Wer Kinder allein erzieht, bekommt einen Zuschlag. Er hängt von Zahl und Alter der Kinder ab."] : []),
      `Einen Zuschlag gibt es${pregnancy + single > 0 ? " auch" : ""}, wenn Boiler oder Durchlauferhitzer das Wasser erwärmen, und bei teurer Ernährung aus medizinischen Gründen.`,
      "Sieh im Bescheid nach, ob dein Mehrbedarf schon enthalten ist.",
    ], pregnancy + single > 0 ? roughly(pregnancy + single) : ""),
    entry("einmalige-hilfen", "Erstausstattung und einmalige Hilfen", sgb12 ? "SGB XII, § 31" : "SGB II, § 24", office, pregnant ? "likely" : "maybe", [
      ...(pregnant ? ["Für Schwangerschaft und Geburt gibt es Geld für Kleidung und Babyausstattung."] : []),
      "Extra bezahlt wird die erste Einrichtung einer Wohnung mit Haushaltsgeräten, zum Beispiel nach einer Trennung.",
      "Stelle den Antrag, bevor du etwas kaufst.",
      "Geht etwas Nötiges kaputt, ist ein Darlehen möglich.",
    ]),
    entry("zuzahlungen", "Weniger Zuzahlungen bei der Krankenkasse", "SGB V, § 62", "https://www.gesetze-im-internet.de/sgb_5/__62.html", "likely", [
      `Gesetzlich Versicherte zahlen für Medikamente und Behandlungen zusammen höchstens ${euro(year * PARAMS.copayment.usual)} im Jahr, bei schwerer chronischer Krankheit ${euro(year * PARAMS.copayment.chronic)}. Das gilt für den ganzen Haushalt.`,
      "Sammle die Belege und beantrage bei deiner Krankenkasse die Befreiung.",
    ]),
    entry("sozialpass", "Sozialpass und Sozialticket", "", "", "maybe", [
      "Viele Städte und Kreise bieten freiwillig günstigere Fahrkarten, Schwimmbäder, Büchereien und Kurse an. Frag dort nach.",
    ]),
  ];
}
