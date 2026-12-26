// Run: node --test "tests/*.test.mjs"
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";
import { PARAMS, assetLimitSgb2, basicNeeds, check, childRate, earnedIncomeAllowance, housingBenefit, normalize } from "../public/js/rules.js";

const run = (input) => Object.fromEntries(check({ housing: "rent", ...input }).results.map((r) => [r.id, r]));
const near = (actual, expected, tolerance = 0.01) =>
  assert.ok(Math.abs(actual - expected) <= tolerance, `${actual} is not ${expected}`);

test("earned income allowance, § 11b SGB II", () => {
  assert.equal(earnedIncomeAllowance(0, false), 0);
  assert.equal(earnedIncomeAllowance(80, false), 80);
  near(earnedIncomeAllowance(520, false), 184); // 100 + 20 % of 420
  near(earnedIncomeAllowance(1000, false), 328); // + 30 % of 480
  near(earnedIncomeAllowance(1200, false), 348); // + 10 % of 200
  near(earnedIncomeAllowance(3000, false), 348);
  near(earnedIncomeAllowance(3000, true), 378); // cap 1500 with a child
});

test("standard rates by age", () => {
  assert.deepEqual([0, 5, 6, 13, 14, 17, 18, 24].map(childRate), [357, 357, 390, 390, 471, 471, 451, 451]);
});

test("extra needs of single parents, § 21 (3) SGB II", () => {
  const extra = (children) => basicNeeds(normalize({ age: 35, children })).adultNeeds - 563;
  near(extra([3]), 563 * 0.36);
  near(extra([10]), 563 * 0.12);
  near(extra([8, 10]), 563 * 0.36);
  near(extra([8, 10, 12, 14]), 563 * 0.48);
  near(extra([1, 2, 3, 4, 5, 6]), 563 * 0.6);
  near(extra([19]), 0);
});

test("asset limits, § 12 (2) SGB II", () => {
  const limit = (input) => assetLimitSgb2(normalize(input));
  assert.deepEqual([29, 30, 39, 40, 49, 50].map((age) => limit({ age })), [5000, 10000, 10000, 12500, 12500, 20000]);
  assert.equal(limit({ age: 41, partner: true, partnerAge: 52, children: [4, 9] }), 12500 + 20000 + 10000);
});

test("housing benefit matches published income limits", () => {
  // Highest total income with 10 € benefit at maximum rent, 2025/2026 tables (rounded to 1 €)
  const limitFor = (persons, level) => {
    let y = 300;
    while (housingBenefit(normalize({ age: 40, children: Array(persons - 1).fill(18), coldRent: 5000, otherIncome: y + 1 }), level).amount >= 9.5) y++;
    return y;
  };
  assert.deepEqual([1, 2, 3, 4].map((n) => limitFor(n, 0)), [1443, 1953, 2453, 3324]);
  assert.equal(limitFor(1, 6), 1619);
});

test("housing benefit: worked example by hand", () => {
  // 1 person, level IV, rent 500, other income 1000: M = 500 + 110.40 = 610.40, Y = 1000
  const m = 610.4;
  const expected = 1.15 * (m - (0.04 + 4.797e-4 * m + 4.08e-5 * 1000) * 1000);
  near(housingBenefit(normalize({ age: 40, coldRent: 500, otherIncome: 1000 }), 3).amount, expected);
  near(expected, 272.3, 0.1);
});

test("no income: basic income support likely, housing benefit not on top", () => {
  const r = run({ age: 35, coldRent: 450, heating: 80 });
  assert.equal(r.grundsicherungsgeld.status, "likely");
  assert.match(r.grundsicherungsgeld.amount, /1\.090\s€/); // 563 + 530, rounded to tens
  assert.notEqual(r.wohngeld.status, "likely");
  assert.equal(r.rundfunkbeitrag.status, "likely");
  assert.equal(r.kindergeld.status, "unlikely");
});

test("good income: nothing means-tested", () => {
  const r = run({ age: 35, coldRent: 800, heating: 100, gross: 5000, net: 3100 });
  for (const id of ["grundsicherungsgeld", "wohngeld", "kinderzuschlag", "bildung-teilhabe", "rundfunkbeitrag"]) assert.equal(r[id].status, "unlikely", id);
});

test("working family: child supplement and housing benefit instead of basic income support", () => {
  const r = run({ age: 38, partner: true, partnerAge: 36, children: [4, 8], coldRent: 850, heating: 120, gross: 2700, net: 2080, rentLevel: 4 });
  assert.equal(r.kinderzuschlag.status, "likely");
  assert.equal(r.wohngeld.status, "likely");
  assert.equal(r["bildung-teilhabe"].status, "likely");
  assert.notEqual(r.grundsicherungsgeld.status, "likely");
  assert.equal(r.kindergeld.amount, "518\u00a0€ im Monat");
});

test("child supplement needs a minimum income", () => {
  assert.equal(run({ age: 30, children: [3], coldRent: 500, otherIncome: 599 }).kinderzuschlag.status, "unlikely");
  assert.equal(run({ age: 30, partner: true, partnerAge: 30, children: [3], coldRent: 500, otherIncome: 899 }).kinderzuschlag.status, "unlikely");
});

test("advance maintenance: only single parents without maintenance, from 12 with income", () => {
  const base = { age: 35, coldRent: 500, maintenanceMissing: true };
  assert.match(run({ ...base, children: [4, 7] }).unterhaltsvorschuss.amount, /550\s€/); // 238 + 312
  assert.equal(run({ ...base, children: [14] }).unterhaltsvorschuss.status, "maybe");
  assert.match(run({ ...base, children: [14], gross: 700, net: 600 }).unterhaltsvorschuss.amount, /410\s€/);
  assert.equal(run({ ...base, children: [4], maintenanceMissing: false }).unterhaltsvorschuss.status, "unlikely");
  assert.equal(run({ ...base, children: [4], partner: true, partnerAge: 30 }).unterhaltsvorschuss.status, "unlikely");
});

test("pensioners: SGB XII instead of SGB II", () => {
  const poor = run({ age: 72, coldRent: 480, heating: 90, pension: 700 });
  assert.equal(poor["grundsicherung-alter"].status, "likely");
  assert.equal(poor.grundsicherungsgeld.status, "unlikely");
  assert.equal(run({ age: 72, coldRent: 480, heating: 90, pension: 700, assets: 15000 })["grundsicherung-alter"].status, "unlikely");
  const middle = run({ age: 72, coldRent: 480, heating: 90, pension: 1180, rentLevel: 4 });
  assert.equal(middle.wohngeld.status, "likely");
});

test("mixed couple is never counted twice", () => {
  const r = run({ age: 70, partner: true, partnerAge: 55, coldRent: 500, heating: 80, pension: 500 });
  assert.equal(r.grundsicherungsgeld.status, "maybe");
  assert.equal(r["grundsicherung-alter"].status, "maybe");
  assert.equal(r.grundsicherungsgeld.amount + r["grundsicherung-alter"].amount, "");
});

test("order of partners does not matter", () => {
  const a = run({ age: 70, partner: true, partnerAge: 55, coldRent: 500, pension: 500 });
  const b = run({ age: 55, partner: true, partnerAge: 70, coldRent: 500, pension: 500 });
  for (const id of Object.keys(a)) assert.equal(a[id].status, b[id].status, id);
});

test("unemployment, study, care, parental allowance", () => {
  assert.equal(run({ age: 40, coldRent: 1, situation: ["unemployed", "insured12"] }).arbeitslosengeld.status, "likely");
  assert.equal(run({ age: 40, coldRent: 1, situation: ["unemployed"] }).arbeitslosengeld.status, "maybe");
  assert.equal(run({ age: 22, coldRent: 1, situation: ["student"] }).bafoeg.status, "maybe");
  assert.match(run({ age: 80, coldRent: 1, situation: ["care"], careLevel: 3 }).pflege.amount, /599\s€/);
  assert.equal(run({ age: 80, coldRent: 1, situation: ["care"], careLevel: 1 }).pflege.amount, "");
  assert.equal(run({ age: 30, coldRent: 1, children: [0] }).elterngeld.status, "likely");
  assert.equal(run({ age: 30, coldRent: 1, children: [5] }).elterngeld.status, "unlikely");
});

test("robust: empty, odd and extreme input never crashes or yields NaN", () => {
  const inputs = [{}, { age: "", children: ["", "x", -3, 99] }, { age: "abc", gross: "-5", assets: "1e9" },
    { age: 40, partner: true, children: Array(12).fill(3), coldRent: 99999, gross: 99999, net: 1 }];
  for (const input of inputs) {
    const { results } = check(input);
    assert.equal(results.length, 12);
    assert.doesNotMatch(JSON.stringify(results), /NaN|undefined|Infinity/);
  }
});

test("broad sweep: statuses valid, reasons present, more income never adds basic support", () => {
  const rank = { unlikely: 0, maybe: 1, likely: 2 };
  for (const children of [[], [2], [5, 9], [13, 16, 19]]) for (const partner of [false, true]) {
    let last = 2;
    for (let gross = 0; gross <= 6000; gross += 150) {
      const r = run({ age: 40, partner, partnerAge: 40, children, coldRent: 700, heating: 100, gross, net: gross * 0.72 });
      for (const b of Object.values(r)) assert.ok(b.status in rank && b.reasons.length && b.reasons.every(Boolean), b.id);
      const now = rank[r.grundsicherungsgeld.status];
      assert.ok(now <= last, `more income raised basic support at ${gross}, ${children}, ${partner}`);
      last = now;
    }
  }
});

test("privacy: check page has no way to send or store data", () => {
  const page = readFileSync(new URL("../public/leistungen.html", import.meta.url), "utf8");
  const csp = page.match(/Content-Security-Policy" content="([^"]+)"/)[1];
  assert.match(csp, /default-src 'none'/);
  assert.match(csp, /connect-src 'none'/);
  assert.match(csp, /form-action 'none'/);
  for (const file of ["leistungen.js", "rules.js"]) {
    const code = readFileSync(new URL(`../public/js/${file}`, import.meta.url), "utf8").replace(/\/\*[\s\S]*?\*\/|\/\/.*$/gm, "");
    assert.doesNotMatch(code, /fetch|XMLHttp|sendBeacon|WebSocket|localStorage|sessionStorage|indexedDB|cookie|history\.|location\s*=|\.src\s*=/, file);
  }
  assert.doesNotMatch(page, /<script(?![^>]*src="js\/)/);
});

test("parameters are not outdated", () => {
  const age = (Date.now() - Date.parse(PARAMS.asOf)) / 864e5;
  assert.ok(age < 370, `benefit rules were last checked ${Math.round(age)} days ago - see docs/technical.md`);
});

test("exported amounts and app test cases are up to date (node scripts/export_rules.mjs)", async () => {
  const { vectors } = await import("../scripts/export_rules.mjs");
  const read = (path) => JSON.parse(readFileSync(new URL(path, import.meta.url), "utf8"));
  assert.deepEqual(read("../public/data/leistungen.json").params, JSON.parse(JSON.stringify(PARAMS)));
  const { texts, cases } = read("../app/test/rules_vectors.json");
  const stored = cases.map((c) => ({ input: c.input, results: c.results.map(([id, status, amount, text]) => [id, status, amount, texts[text]]) }));
  assert.deepEqual(stored, JSON.parse(JSON.stringify(vectors())));
});

test("people who already get basic income support: extras instead of an estimate", () => {
  const r = run({ age: 35, children: [4], situation: ["recipient", "pregnant"], coldRent: 500, heating: 80 });
  assert.equal(r.grundsicherungsgeld.status, "have");
  assert.equal(r.wohngeld.status, "unlikely"); // § 7 WoGG
  assert.equal(r.mehrbedarf.status, "likely");
  assert.match(r.mehrbedarf.amount, /^grob 300\s€ im Monat$/); // 563 x (17 % + 36 %)
  for (const id of ["rundfunkbeitrag", "bildung-teilhabe", "zuzahlungen", "einmalige-hilfen"]) assert.equal(r[id].status, "likely", id);
  assert.match(r.zuzahlungen.reasons[0], /135\s€ im Jahr.* 68\s€/); // 2 % and 1 % of 12 x 563
});

test("recipients above pension age or unable to work belong to SGB XII", () => {
  for (const input of [{ age: 70, pension: 500 }, { age: 50, situation: ["disabled"] }]) {
    const r = run({ coldRent: 400, ...input, situation: ["recipient", ...(input.situation ?? [])] });
    assert.deepEqual([r["grundsicherung-alter"].status, r.grundsicherungsgeld.status, r.mehrbedarf.law], ["have", "unlikely", "SGB XII, § 30"]);
  }
});

test("recipients whose income would do with housing benefit are told so", () => {
  const r = run({ age: 38, partner: true, partnerAge: 38, children: [5, 8], situation: ["recipient"], coldRent: 800, heating: 120, gross: 2600, net: 2000 });
  assert.deepEqual([r.wohngeld.status, r.kinderzuschlag.status], ["maybe", "likely"]);
  assert.match(r.wohngeld.reasons[0], /ersetzen/);
});

test("the extras are only shown to recipients", () => {
  assert.equal(Object.keys(run({ age: 40, coldRent: 400 })).length, 12);
});
