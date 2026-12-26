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
  const second = read("staat.html"); // second page of "Wirtschaft"
  assert.deepEqual(menu(second), menu(read("wirtschaft.html")));
  assert.match(second, /default-src 'none'; script-src 'self'/);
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
