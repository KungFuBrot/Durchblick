/* Two small SVG charts (lines, columns) with crosshair, tooltip and keyboard control. */
import { $, el, number, svg } from "./common.js";

const HEIGHT = 300;
const PAD = { top: 14, bottom: 28, left: 44 };

function ticks(low, high, count = 5) {
  const raw = (high - low) / count;
  const power = 10 ** Math.floor(Math.log10(raw));
  const step = [1, 2, 2.5, 5, 10].map((f) => f * power).find((s) => s >= raw);
  const first = Math.floor(low / step + 1e-9) * step;
  const list = [];
  for (let v = first; v < high + step * 0.999; v += step) list.push(Number(v.toFixed(6)));
  return list;
}

/** Decimals a step needs, so that an axis never shows 63 for 62.5. */
export function decimals(step) {
  for (let digits = 0; digits < 4; digits++) if (Math.abs(step * 10 ** digits - Math.round(step * 10 ** digits)) < 1e-6) return digits;
  return 4;
}

/** Which years get a label: all, every 2nd back from the latest, or round years (every 5th, 10th ...). */
export function labelledYears(years, room) {
  const every = [1, 2, 5, 10, 20, 25, 50].find((n) => years.length / n <= room) ?? 100;
  const calendar = years.every((y) => /^\d{4}$/.test(y));
  return years.map((y, i) => (!calendar ? i % every : every < 5 ? (years.length - 1 - i) % every : Number(y) % every) === 0);
}

/** Move end labels apart so they never overlap; they stay in the order of their lines. */
function spread(labels, gap, low, high) {
  labels.sort((a, b) => a.y - b.y);
  for (let i = 1; i < labels.length; i++) labels[i].y = Math.max(labels[i].y, labels[i - 1].y + gap);
  const overflow = labels.length ? labels.at(-1).y - high : 0;
  if (overflow > 0) for (const l of labels) l.y -= overflow;
  for (let i = labels.length - 2; i >= 0; i--) labels[i].y = Math.min(labels[i].y, labels[i + 1].y - gap);
  for (const l of labels) l.y = Math.max(low, l.y);
}

/**
 * options: rows [{period, ...}], series [{key, name, color}], type "line" | "column",
 *          format(value) for readouts, axis(value, decimals) for the scale, unit (what the scale counts in, such as 1e6),
 *          label(period), yearOf(period), zero (axis starts at 0), title,
 *          projected: last known period; lines are dashed after it
 */
const drawn = new WeakMap(); // host -> its current options, so that a chart can be replaced

export function chart(host, options) {
  const known = drawn.get(host);
  if (known) {
    known.options = options;
    render(host, options);
    return;
  }
  const state = { options, width: host.clientWidth };
  drawn.set(host, state);
  render(host, options);
  new ResizeObserver(() => {
    if (Math.abs(host.clientWidth - state.width) < 2) return;
    state.width = host.clientWidth;
    render(host, state.options);
  }).observe(host);
}

/** Smooth path that never swings beyond the values (monotone cubic, Fritsch and Carlson). */
export function smoothPath(points) {
  const f = (v) => v.toFixed(1);
  let d = `M${f(points[0][0])} ${f(points[0][1])}`;
  if (points.length < 3) return d + points.slice(1).map(([x, y]) => `L${f(x)} ${f(y)}`).join("");
  const slope = points.slice(1).map(([x, y], i) => (y - points[i][1]) / (x - points[i][0]));
  const tangent = points.map((_, i) => {
    if (i === 0) return slope[0];
    if (i === points.length - 1) return slope.at(-1);
    return slope[i - 1] * slope[i] <= 0 ? 0 : (2 * slope[i - 1] * slope[i]) / (slope[i - 1] + slope[i]);
  });
  for (let i = 0; i < points.length - 1; i++) {
    const [[x0, y0], [x1, y1]] = [points[i], points[i + 1]];
    const third = (x1 - x0) / 3;
    d += `C${f(x0 + third)} ${f(y0 + tangent[i] * third)} ${f(x1 - third)} ${f(y1 - tangent[i + 1] * third)} ${f(x1)} ${f(y1)}`;
  }
  return d;
}

let gradients = 0;
const missing = (v) => v === null || v === undefined;

function render(host, { rows, series, type = "line", format, axis = number, unit = 1, label, yearOf, zero = false, title, shortNames = {}, projected }) {
  const width = Math.max(280, host.clientWidth);
  const narrow = width < 560;
  const direct = type === "line" && !narrow;
  // Room for the longest end label, about 7 px per character
  const longest = Math.max(...series.map((s) => `${shortNames[s.key] ?? s.name} ${format(rows.at(-1)[s.key] ?? 0)}`.length));
  const right = direct ? Math.max(118, 28 + longest * 7) : 12;
  const plot = { x0: PAD.left, x1: width - right, y0: PAD.top, y1: HEIGHT - PAD.bottom };

  const values = rows.flatMap((r) => series.map((s) => r[s.key]).filter((v) => !missing(v)));
  const scale = ticks(zero ? Math.min(0, ...values) : Math.min(...values), Math.max(...values));
  const [low, high] = [scale[0], scale.at(-1)];
  const digits = decimals((scale[1] - scale[0]) / unit);
  const y = (v) => plot.y1 - ((v - low) / (high - low)) * (plot.y1 - plot.y0);
  const band = (plot.x1 - plot.x0) / rows.length;
  const x = type === "column" ? (i) => plot.x0 + band * (i + 0.5)
    : (i) => plot.x0 + (i / (rows.length - 1)) * (plot.x1 - plot.x0);

  const root = svg("svg", { viewBox: `0 0 ${width} ${HEIGHT}`, role: "img", "aria-label": title, tabindex: 0 });
  for (const t of scale) {
    root.append(svg("line", { class: t === 0 && low < 0 ? "axis" : "grid", x1: plot.x0, x2: plot.x1, y1: y(t), y2: y(t) }),
      svg("text", { x: plot.x0 - 9, y: y(t) + 4, "text-anchor": "end" }, axis(t, digits)));
  }
  // Year labels: first period of each year, thinned out until they fit
  const years = rows.map((r, i) => ({ i, year: yearOf(r.period) })).filter((r, i, all) => i === 0 || all[i - 1].year !== r.year);
  const wide = Math.max(...years.map(({ year }) => year.length)) > 2 ? 52 : 24;
  const named = labelledYears(years.map(({ year }) => year), Math.max(2, (plot.x1 - plot.x0) / wide));
  years.filter((_, n) => named[n]).forEach(({ i, year }, n, all) => {
    const crowded = n === 0 && all[1] && x(all[1].i) - x(i) < wide * 0.75; // series starting late in a year
    if (!crowded) root.append(svg("text", { x: x(i), y: HEIGHT - 8, "text-anchor": "middle" }, year));
  });

  const cross = svg("line", { class: "cross", y1: plot.y0, y2: plot.y1, visibility: "hidden" });
  root.append(cross);

  const bars = [];
  if (type === "column") {
    const w = Math.min(24, Math.max(2, band - 2));
    rows.forEach((r, i) => {
      const v = r[series[0].key];
      const h = Math.abs(y(v) - y(0));
      const radius = Math.min(4, w / 2, h);
      const [left, zeroY, dir] = [x(i) - w / 2, y(0), v < 0 ? 1 : -1];
      const d = `M${left} ${zeroY}v${dir * (h - radius)}q0 ${dir * radius} ${radius} ${dir * radius}h${w - 2 * radius}q${radius} 0 ${radius} ${-dir * radius}v${-dir * (h - radius)}z`;
      bars.push(svg("path", { d, fill: v < 0 ? "var(--s2)" : series[0].color }));
    });
    root.append(...bars);
  } else {
    const cut = projected ? rows.findIndex((r) => r.period === projected) : rows.length;
    if (cut < rows.length) {
      root.append(svg("line", { class: "axis", x1: x(cut), x2: x(cut), y1: plot.y0, y2: plot.y1, "stroke-dasharray": "2 4" }),
        svg("text", { x: x(cut) + 7, y: plot.y0 + 8 }, "Vorausberechnung"));
    }
    const ends = [];
    for (const s of series) {
      const runs = []; // years without a value interrupt the line
      rows.slice(0, cut + 1).forEach((r, i) => {
        if (missing(r[s.key])) return;
        if (i === 0 || missing(rows[i - 1][s.key])) runs.push([]);
        runs.at(-1).push([x(i), y(r[s.key])]);
      });
      if (cut < rows.length - 1) {
        root.append(svg("path", { d: smoothPath(rows.slice(cut).map((r, i) => [x(cut + i), y(r[s.key])])), fill: "none", stroke: s.color, "stroke-width": 2.4, "stroke-dasharray": "2 6", "stroke-linecap": "round" }));
      }
      const d = runs.map(smoothPath).join("");
      if (zero && series.length <= 2) { // an area only means something above zero, and many of them mix into a murky colour
        const id = `wash${++gradients}`;
        root.append(svg("defs", {}, svg("linearGradient", { id, x1: 0, y1: 0, x2: 0, y2: 1 },
          svg("stop", { offset: 0, "stop-color": s.color, "stop-opacity": 0.28 }), svg("stop", { offset: 1, "stop-color": s.color, "stop-opacity": 0 }))));
        for (const run of runs) {
          root.append(svg("path", { d: `${smoothPath(run)}L${run.at(-1)[0]} ${plot.y1}L${run[0][0]} ${plot.y1}Z`, fill: `url(#${id})`, class: "wash" }));
        }
      }
      const end = rows.findLastIndex((r) => !missing(r[s.key]));
      if (end < 0) continue;
      const last = rows[end][s.key];
      root.append(svg("path", { d, class: "line", pathLength: 1, fill: "none", stroke: s.color, "stroke-width": 2.4, "stroke-linejoin": "round", "stroke-linecap": "round" }),
        svg("circle", { cx: x(end), cy: y(last), r: 9, fill: s.color, opacity: 0.22 }),
        svg("circle", { cx: x(end), cy: y(last), r: 4.5, fill: s.color, stroke: "var(--surface)", "stroke-width": 2 }));
      ends.push({ from: y(last), y: y(last), text: `${shortNames[s.key] ?? s.name} ${format(last)}`, color: s.color });
    }
    if (direct) {
      spread(ends, 17, plot.y0 + 4, plot.y1);
      for (const e of ends) {
        root.append(svg("line", { x1: plot.x1 + 7, x2: plot.x1 + 17, y1: e.from, y2: e.y, stroke: e.color, "stroke-width": 1 }),
          svg("text", { class: "end", x: plot.x1 + 21, y: e.y + 4 }, e.text));
      }
    }
  }

  const tip = el("div", { class: "tip", hidden: true });
  let active = -1;
  const show = (i) => {
    active = Math.max(0, Math.min(rows.length - 1, i));
    const px = x(active);
    cross.setAttribute("x1", px);
    cross.setAttribute("x2", px);
    cross.setAttribute("visibility", type === "column" ? "hidden" : "visible");
    bars.forEach((b, n) => b.setAttribute("opacity", n === active ? 1 : 0.55));
    tip.replaceChildren(el("div", {}, el("span", {}, label(rows[active].period))), ...series.filter((s) => !missing(rows[active][s.key])).map((s) => {
      const key = el("i", { class: "swatch line" });
      const v = rows[active][s.key];
      key.style.background = type === "column" && v < 0 ? "var(--s2)" : s.color;
      return el("div", {}, key, el("b", {}, format(v)), el("span", {}, s.name));
    }));
    tip.hidden = false;
    const w = tip.offsetWidth;
    tip.style.left = `${px + 14 + w > width ? Math.max(0, px - w - 14) : px + 14}px`;
  };
  const hide = () => {
    active = -1;
    tip.hidden = true;
    cross.setAttribute("visibility", "hidden");
    bars.forEach((b) => b.removeAttribute("opacity"));
  };
  root.addEventListener("pointermove", (event) => {
    const px = (event.clientX - root.getBoundingClientRect().left) * (width / root.getBoundingClientRect().width);
    show(type === "column" ? Math.floor((px - plot.x0) / band) : Math.round(((px - plot.x0) / (plot.x1 - plot.x0)) * (rows.length - 1)));
  });
  root.addEventListener("pointerleave", hide);
  root.addEventListener("focus", () => { if (root.matches(":focus-visible")) show(rows.length - 1); });
  root.addEventListener("blur", hide);
  root.addEventListener("keydown", (event) => {
    const step = { ArrowLeft: -1, ArrowRight: 1 }[event.key];
    if (step) { event.preventDefault(); show(active < 0 ? rows.length - 1 : active + step); }
    if (event.key === "Escape") hide();
  });

  const legend = series.length > 1 ? el("ul", { class: "legend" }, ...series.map((s) => {
    const key = el("i", { class: "swatch line" });
    key.style.background = s.color;
    return el("li", {}, key, s.name);
  })) : "";
  // Draw the lines only the first time, not after every change of size or selection.
  const first = !host.firstChild;
  host.replaceChildren(...[legend, el("div", { class: first ? "chart draw" : "chart" }, root, tip)].filter(Boolean));
}

export function dataTable(host, { rows, series, format, label, first = "Zeitraum" }) {
  host.replaceChildren(el("table", {},
    el("thead", {}, el("tr", {}, el("th", {}, first), ...series.map((s) => el("th", {}, s.name)))),
    el("tbody", {}, ...rows.toReversed().map((r) => el("tr", {}, el("td", {}, label(r.period)),
      ...series.map((s) => el("td", {}, missing(r[s.key]) ? "–" : format(r[s.key]))))))));
}

/** Chart in #name and the same values as a table in #name-table. */
export function panel(name, options) {
  chart($(name), options);
  dataTable($(`${name}-table`), options);
}

/** One digit after the point only where it matters. */
export const sharePercent = (v) => `${number(v, v < 10 && v % 1 ? 1 : 0)}\u00a0%`;

/** Bars of equal length, each split into the same groups. rows: [{name, values: {group: percent}}] */
export function splitBars(name, groups, rows) {
  const swatch = (color) => {
    const key = el("i", { class: "swatch" });
    key.style.background = color;
    return key;
  };
  $(name).replaceChildren(
    el("ul", { class: "legend" }, ...groups.map((g) => el("li", {}, swatch(g.color), g.name))),
    ...rows.map((row) => {
      const bar = el("div", { class: "split", role: "img", "aria-label": `${row.name}: ${groups.map((g) => `${g.name} ${sharePercent(row.values[g.key])}`).join(", ")}` },
        ...groups.map((g) => {
          const value = row.values[g.key];
          const part = el("i", { title: `${g.name}: ${sharePercent(value)}` }, value >= 9 ? sharePercent(value) : "");
          part.style.flexGrow = value;
          part.style.background = g.color;
          if (g.color.startsWith("var")) part.className = "end"; // dark figures on the bright colours
          return part;
        }));
      const ends = groups.filter((g) => (row.ends ?? [groups[0].key, groups.at(-1).key]).includes(g.key)).map((g) => el("span", {}, swatch(g.color), sharePercent(row.values[g.key])));
      return el("div", { class: "split-row" }, el("div", { class: "split-head" }, el("b", {}, row.name), el("span", { class: "ends" }, ...ends)), bar);
    }));
  dataTable($(`${name}-table`), { rows: rows.map((r) => ({ period: r.name, ...r.values })).reverse(), series: groups, format: sharePercent, label: (p) => p, first: "" });
}
