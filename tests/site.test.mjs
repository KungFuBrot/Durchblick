// Run: node --test "tests/*.test.mjs"
import assert from "node:assert/strict";
import { readFileSync, readdirSync } from "node:fs";
import { test } from "node:test";

const read = (path) => readFileSync(new URL(`../public/${path}`, import.meta.url), "utf8");

test("every page has the same menu and allows no foreign sources", () => {
  const menu = (html) => [...html.match(/<nav[\s\S]*?<\/nav>/)[0].matchAll(/href="([^"]+)"/g)].map((m) => m[1]);
  for (const page of ["index.html", "parteien.html", "wirtschaft.html", "leistungen.html"]) {
    const html = read(page);
    assert.deepEqual(menu(html), ["index.html", "parteien.html", "wirtschaft.html", "leistungen.html"], page);
    assert.match(html, new RegExp(`href="${page}" aria-current="page"`), page);
    assert.match(html, /default-src 'none'; script-src 'self'/, page);
  }
  const tabs = (html) => [...html.match(/<div class="switch tabs">[\s\S]*?<\/div>/)[0].matchAll(/href="([^"]+)"/g)].map((m) => m[1]);
  for (const page of ["wirtschaft.html", "unternehmen.html", "verteilung.html", "staat.html", "rente.html"]) { // the pages of "Wirtschaft"
    const html = read(page);
    assert.deepEqual(menu(html), menu(read("wirtschaft.html")), page);
    assert.deepEqual(tabs(html), ["wirtschaft.html", "unternehmen.html", "verteilung.html", "staat.html", "rente.html"], page);
    assert.match(html, new RegExp(`href="${page}" aria-current="page"`), page);
    assert.match(html, /default-src 'none'; script-src 'self'/, page);
  }
});

test("every chart has a short explanation", () => {
  const charts = {
    "wirtschaft.html": ["long", "share", "growth", "labour"], "unternehmen.html": ["split", "costs", "dividends", "board", "shares"], "rente.html": ["people"], "verteilung.html": ["people", "trend", "firms", "sizes"],
    "staat.html": ["totals", "spending", "revenue", "investment", "whale", "debt-trend", "debt-ranking", "debt-country-chart"],
  };
  for (const [page, ids] of Object.entries(charts)) {
    const html = read(page);
    for (const id of ids) {
      const after = html.slice(html.indexOf(`id="${id}"`));
      const next = after.search(/<\/section>|<div class="sub">/);
      assert.match(after.slice(0, next < 0 ? undefined : next), /class="reading"/, `${page} #${id}`);
    }
  }
  assert.match(read("index.html"), /class="reading"/);
  const ai = read("wirtschaft.html").split('id="h-ai"')[1].replace(/<[^>]+>/g, " "); // the answer comes first, before any figure
  assert.match(ai.slice(0, ai.search(/\d/)), /Eine verlässliche Zahl für Deutschland gibt es nicht/);
});

test("offline copy contains every file of the site", () => {
  const listed = [...read("sw.js").match(/PAGES = \[([\s\S]*?)\]/)[1].matchAll(/"([^"]+)"/g)].map((m) => m[1]);
  const files = [...readdirSync(new URL("../public/", import.meta.url)).filter((f) => f.endsWith(".html")),
    ...readdirSync(new URL("../public/js/", import.meta.url)).map((f) => `js/${f}`),
    ...readdirSync(new URL("../public/data/", import.meta.url)).filter((f) => f !== "leistungen.json").map((f) => `data/${f}`)]; // only for the app
  assert.deepEqual(files.filter((f) => !listed.includes(f)), []);
});

test("website and app offer the same groups", () => {
  const site = [...read("js/politik.js").match(/GROUPS = \{([\s\S]*?)\n\};/)[1].matchAll(/(\w+): "([^"]+)"/g)].map((m) => [m[1], m[2]]);
  const app = readFileSync(new URL("../app/lib/profile.dart", import.meta.url), "utf8");
  assert.deepEqual(new Map(site), new Map([...app.matchAll(/Trait\('(\w+)', [\w.]+, '([^']+)'/g)].map((m) => [m[1], m[2]])));
});

test("axes: enough decimals for every step, round years", async () => {
  globalThis.document ??= {};
  const { decimals, labelledYears } = await import("../public/js/chart.js");
  assert.deepEqual([20, 2.5, 0.5, 0.25, 0.1, 2.5e6 / 1e6].map(decimals), [0, 1, 1, 2, 1, 1]);
  const years = (first, last) => Array.from({ length: last - first + 1 }, (_, i) => String(first + i));
  const shown = (list, room) => list.filter((_, i) => labelledYears(list, room)[i]);
  assert.deepEqual(shown(years(1960, 2070), 6), ["1960", "1980", "2000", "2020", "2040", "2060"]);
  assert.deepEqual(shown(years(2015, 2025), 4), ["2015", "2020", "2025"]);
  assert.deepEqual(shown(years(2015, 2025), 6), ["2015", "2017", "2019", "2021", "2023", "2025"]);
  assert.deepEqual(shown(years(2015, 2025), 12), years(2015, 2025));
  assert.deepEqual(shown(["1", "2", "3", "4"], 2), ["1", "3"]);
});

test("changes in percent have a sign, zero has none", async () => {
  globalThis.document ??= {};
  const { change, signed } = await import("../public/js/common.js");
  assert.deepEqual([0, 7.2, -8.7].map((v) => change(v)), ["0\u00a0%", "+7\u00a0%", "−9\u00a0%"]);
  assert.equal(signed(-0.2, 0), "±0");
});

test("smooth lines pass through every value and never beyond", async () => {
  globalThis.document ??= {};
  const { smoothPath } = await import("../public/js/chart.js");
  const points = [[0, 10], [10, 10], [20, 90], [30, 20], [40, 60]];
  const numbers = smoothPath(points).match(/-?[\d.]+/g).map(Number);
  const ys = numbers.filter((_, i) => i % 2 === 1);
  assert.ok(Math.min(...ys) >= 10 && Math.max(...ys) <= 90);
  for (const [x, y] of points) assert.ok(numbers.some((n, i) => i % 2 === 0 && n === x && numbers[i + 1] === y));
});

test("budget: every group and part from the data has a name", () => {
  const js = read("js/staat.js");
  const data = JSON.parse(read("data/haushalt.json"));
  const block = (name) => js.match(new RegExp(`const ${name} = \\{([\\s\\S]*?)\\n\\};`))[1];
  for (const [name, keys] of [["SPENDING", data.spending.map((g) => g.key)], ["REVENUE", data.revenue.map((g) => g.key)], ["PARTS", data.spending.flatMap((g) => (g.parts ?? []).map((p) => p.key))]]) {
    for (const key of keys) assert.match(block(name), new RegExp(`\\b${key}: `), `${name} ${key}`);
  }
});

test("tax burden: the parts add up to the published totals", () => {
  const data = JSON.parse(read("data/steuerlast.json"));
  assert.equal(data.taxes.length, 7);
  data.total.groups.forEach((total, i) => {
    const sum = data.taxes.reduce((s, t) => s + t.groups[i], 0);
    assert.ok(Math.abs(sum - total) < 0.25, `group ${i + 1}: ${sum} instead of ${total}`);
  });
});
