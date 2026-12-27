/* Who bears which tax: burden by income group, the "whale in the bathtub". */
import { $, el, number, svg } from "./common.js";
import { chart, smoothPath } from "./chart.js";

// Order of the layers from bottom to top; the colours are checked for neighbours.
const TAXES = {
  vat: ["Mehrwert- und Versicherungsteuer", "var(--s1)"],
  energy: ["Energiesteuern und EEG-Umlage", "var(--s2)"],
  tobacco: ["Steuern auf Tabak, Alkohol, Wetten", "var(--s3)"],
  property: ["Grund- und Kfz-Steuer", "var(--s4)"],
  passed_on: ["Steuern der Firmen, die in Preisen stecken", "#7f889b"],
  income: ["Einkommen- und Unternehmensteuern", "var(--s5)"],
  social: ["Sozialbeiträge", "var(--s6)"],
};
const HEIGHT = 330;
const group = (i) => (i === 0 ? "Unterste 10\u00a0%" : i === 9 ? "Oberste 10\u00a0%" : `${i + 1}. Zehntel`);
const percent = (v) => `${number(v, 1)}\u00a0%`;
const swatch = (color) => {
  const key = el("i", { class: "swatch" });
  key.style.background = color;
  return key;
};

export function taxSection(data) {
  const taxes = Object.entries(TAXES).map(([key, [name, color]]) => ({ key, name, color, ...data.taxes.find((t) => t.key === key) }));
  const host = $("whale");
  let width = 0;

  function layers() {
    width = Math.max(280, host.clientWidth);
    const plot = { x0: 40, x1: width - 10, y0: 12, y1: HEIGHT - 42 };
    const x = (i) => plot.x0 + ((i + 0.5) / 10) * (plot.x1 - plot.x0);
    const y = (v) => plot.y1 - (v / 60) * (plot.y1 - plot.y0);
    const root = svg("svg", { viewBox: `0 0 ${width} ${HEIGHT}`, role: "img", tabindex: 0,
      "aria-label": "Flächendiagramm: Steuern und Sozialbeiträge in Prozent des Einkommens, vom untersten zum obersten Zehntel der Einkommen" });
    for (let v = 0; v <= 60; v += 10) {
      root.append(svg("line", { class: "grid", x1: plot.x0, x2: plot.x1, y1: y(v), y2: y(v) }), svg("text", { x: plot.x0 - 8, y: y(v) + 4, "text-anchor": "end" }, `${v}\u00a0%`));
    }
    let below = Array(10).fill(0);
    for (const tax of taxes) {
      const above = below.map((v, i) => v + tax.groups[i]);
      const top = smoothPath(above.map((v, i) => [x(i), y(v)]));
      const bottom = smoothPath(below.map((v, i) => [x(i), y(v)]).reverse());
      root.append(svg("path", { d: `${top}L${bottom.slice(1)}Z`, fill: tax.color, "fill-opacity": 0.88, stroke: "var(--surface)", "stroke-width": 1.5, "stroke-linejoin": "round" }));
      below = above;
    }
    for (let i = 0; i < 10; i++) root.append(svg("text", { x: x(i), y: HEIGHT - 24, "text-anchor": "middle" }, i + 1));
    root.append(svg("text", { x: plot.x0, y: HEIGHT - 5 }, "← niedrige Einkommen"), svg("text", { x: plot.x1, y: HEIGHT - 5, "text-anchor": "end" }, "hohe Einkommen →"));
    const cross = svg("line", { class: "cross", y1: plot.y0, y2: plot.y1, visibility: "hidden" });
    root.append(cross);

    const tip = el("div", { class: "tip", hidden: true });
    let active = -1;
    const show = (i) => {
      active = Math.max(0, Math.min(9, i));
      for (const at of ["x1", "x2"]) cross.setAttribute(at, x(active));
      cross.setAttribute("visibility", "visible");
      tip.replaceChildren(el("div", {}, el("b", {}, percent(data.total.groups[active])), el("span", {}, group(active))),
        ...[...taxes].reverse().map((t) => el("div", {}, swatch(t.color), el("b", {}, percent(t.groups[active])), el("span", {}, t.name))));
      tip.hidden = false;
      tip.style.left = `${Math.max(0, Math.min(width - tip.offsetWidth, x(active) > width / 2 ? x(active) - tip.offsetWidth - 14 : x(active) + 14))}px`;
    };
    const hide = () => { active = -1; tip.hidden = true; cross.setAttribute("visibility", "hidden"); };
    root.addEventListener("pointermove", (event) => {
      const box = root.getBoundingClientRect();
      show(Math.floor((((event.clientX - box.left) * (width / box.width) - plot.x0) / (plot.x1 - plot.x0)) * 10));
    });
    root.addEventListener("pointerleave", hide);
    root.addEventListener("focus", () => { if (root.matches(":focus-visible")) show(0); });
    root.addEventListener("blur", hide);
    root.addEventListener("keydown", (event) => {
      const step = { ArrowLeft: -1, ArrowRight: 1 }[event.key];
      if (step) { event.preventDefault(); show(active < 0 ? 0 : active + step); }
      if (event.key === "Escape") hide();
    });
    host.replaceChildren(el("div", { class: "chart" }, root, tip));
  }

  /* ---------- One tax alone ---------- */

  const pick = $("tax-pick");
  pick.append(el("option", { value: "" }, "alle zusammen"), ...taxes.map((t) => el("option", { value: t.key }, t.name)));
  function render() {
    const tax = taxes.find((t) => t.key === pick.value);
    host.hidden = Boolean(tax);
    $("tax-legend").hidden = Boolean(tax);
    $("tax-single").hidden = !tax;
    if (!tax) return layers();
    chart($("tax-single"), {
      rows: tax.groups.map((value, i) => ({ period: String(i), value })), type: "column", zero: true,
      series: [{ key: "value", name: tax.name, color: tax.color }], format: percent, axis: (v, digits) => `${number(v, digits)}\u00a0%`,
      label: (p) => group(Number(p)), yearOf: (p) => String(Number(p) + 1), title: `Säulendiagramm: ${tax.name} in Prozent des Einkommens je Zehntel`,
    });
  }
  pick.addEventListener("change", render);
  $("tax-legend").replaceChildren(...[...taxes].reverse().map((t) => el("li", {}, swatch(t.color), t.name)));

  /* ---------- What weighs most ---------- */

  $("heaviest").replaceChildren(el("thead", {}, el("tr", {}, ...["Einkommen", "größte Steuer", "zweitgrößte Steuer", "Sozialbeiträge", "zusammen"].map((h) => el("th", {}, h)))),
    el("tbody", {}, ...Array.from({ length: 10 }, (_, i) => {
      const [first, second] = taxes.filter((t) => t.key !== "social").sort((a, b) => b.groups[i] - a.groups[i]);
      const cell = (t) => el("td", {}, el("span", { class: "tax" }, swatch(t.color), `${SHORT[t.key]} ${percent(t.groups[i])}`));
      return el("tr", {}, el("td", {}, group(i)), cell(first), cell(second), el("td", {}, percent(taxes.at(-1).groups[i])), el("td", {}, percent(data.total.groups[i])));
    })));

  render();
  new ResizeObserver(() => { if (!host.hidden && Math.abs(host.clientWidth - width) >= 2 && host.clientWidth) layers(); }).observe(host.parentElement);
}

const SHORT = { vat: "Mehrwertsteuer", energy: "Energiesteuern", tobacco: "Tabak, Alkohol", property: "Grund- und Kfz-Steuer", passed_on: "in Preisen", income: "Einkommensteuer" };
