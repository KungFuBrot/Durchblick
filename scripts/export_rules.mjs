// Run after every change to public/js/rules.js:  node scripts/export_rules.mjs
//
// The website and the Android app must judge benefits the same way. rules.js is the original.
//  - public/data/leistungen.json: all amounts, which the app downloads like its other data
//  - app/test/rules_vectors.json: random households with the website's answers, for the app's tests
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { PARAMS, check } from "../public/js/rules.js";

const root = new URL("../", import.meta.url);

/** Small, repeatable random numbers (mulberry32), so that the file only changes with the rules. */
function randomNumbers(seed) {
  let a = seed;
  return () => {
    a = (a + 0x6d2b79f5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

export function vectors(count = 600) {
  const random = randomNumbers(20261225);
  const int = (low, high) => low + Math.floor(random() * (high - low + 1));
  const chance = (p) => random() < p;
  const list = [];
  for (let n = 0; n < count; n++) {
    const partner = chance(0.45);
    const age = chance(0.3) ? int(63, 90) : int(16, 62);
    const wage = () => (chance(0.45) ? 0 : chance(0.2) ? int(100, 700) : int(700, 5500));
    const [gross, partnerGross] = [wage(), partner ? wage() : 0];
    const net = (g) => (g ? Math.round(g * (0.6 + random() * 0.25)) : 0);
    const input = {
      age, partner, partnerAge: partner ? Math.max(16, age + int(-15, 15)) : 0,
      children: Array.from({ length: chance(0.5) ? 0 : int(1, 5) }, () => int(0, 24)),
      situation: ["unemployed", "insured12", "student", "pregnant", "disabled", "care", "recipient"].filter(() => chance(0.15)),
      maintenanceMissing: !partner && chance(0.5),
      careLevel: chance(0.2) ? int(1, 5) : 0,
      housing: chance(0.1) ? "none" : chance(0.2) ? "own" : "rent",
      coldRent: int(200, 1600), heating: int(0, 250), rentLevel: chance(0.5) ? int(1, 7) : 0,
      gross, net: net(gross), partnerGross, partnerNet: net(partnerGross),
      pension: age > 60 && chance(0.8) ? int(200, 2600) : 0, otherIncome: chance(0.3) ? int(50, 1500) : 0,
      assets: chance(0.4) ? 0 : chance(0.5) ? int(500, 20000) : int(20000, 200000),
    };
    if (input.housing === "none") input.coldRent = input.heating = 0;
    list.push({ input, results: check(input).results.map((r) => [r.id, r.status, r.amount, r.reasons.join("|")]) });
  }
  return list;
}

function writeParams() {
  const file = new URL("public/data/leistungen.json", root);
  let old = null;
  try { old = JSON.parse(readFileSync(file, "utf8")); } catch { /* first export */ }
  if (JSON.stringify(old?.params) === JSON.stringify(PARAMS)) return "unchanged";
  const stamp = new Date().toISOString().replace(/\.\d+Z$/, "Z");
  writeFileSync(file, `${JSON.stringify({ schema_version: 1, generated_at: stamp, params: PARAMS }, null, 1)}\n`);
  return "updated";
}

/** Reasons repeat a lot: store each text once. */
function writeVectors() {
  const texts = [];
  const index = new Map();
  const ref = (text) => {
    if (!index.has(text)) { index.set(text, texts.length); texts.push(text); }
    return index.get(text);
  };
  const cases = vectors().map(({ input, results }) => JSON.stringify({ input, results: results.map(([id, status, amount, reasons]) => [id, status, amount, ref(reasons)]) }));
  mkdirSync(new URL("app/test/", root), { recursive: true });
  writeFileSync(new URL("app/test/rules_vectors.json", root), `{"texts":${JSON.stringify(texts)},\n"cases":[\n${cases.join(",\n")}\n]}\n`);
  return cases.length;
}

if (process.argv[1]?.endsWith("export_rules.mjs")) {
  console.log(`leistungen.json ${writeParams()}, ${writeVectors()} test cases for the app`);
}
