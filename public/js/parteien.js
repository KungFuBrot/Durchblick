import { $, el, link, loadData, longDate, number, registerApp, showError } from "./common.js";

/** Every party has the same topics and the same space; the order follows the last election. */
function start({ topics, parties, generated_at: date }) {
  let byTopic = false;
  let party = parties[0].key;
  let topic = topics[0].key;

  function choices() {
    const list = byTopic ? topics.map((t) => [t.key, t.name]) : parties.map((p) => [p.key, p.name]);
    $("choices").replaceChildren(...list.map(([key, name]) => {
      const button = el("button", { type: "button", class: "chip", "aria-pressed": String(key === (byTopic ? topic : party)) }, name);
      button.addEventListener("click", () => {
        if (byTopic) topic = key; else party = key;
        render();
      });
      return button;
    }));
  }

  const card = (title, text) => el("article", { class: "card point" }, el("h3", {}, title), el("p", {}, text));

  function render() {
    choices();
    if (byTopic) {
      $("view").replaceChildren(el("div", { class: "points" }, ...parties.map((p) => card(p.name, p.points[topic]))));
      return;
    }
    const p = parties.find((x) => x.key === party);
    const share = number(p.votes, p.votes === 4.98 ? 2 : 1);
    $("view").replaceChildren(
      el("div", { class: "section-head" }, el("h2", {}, p.full), el("p", {}, `${share}\u00a0% bei der Bundestagswahl 2025${p.in_bundestag ? "" : ", nicht im Bundestag"}`)),
      el("div", { class: "points" }, ...topics.map((t) => card(t.name, p.points[t.key]))),
      el("p", {}, link(p.url, `Ganzes Programm: „${p.programme}“`)));
  }

  for (const [id, value] of [["by-party", false], ["by-topic", true]]) {
    $(id).addEventListener("click", () => {
      byTopic = value;
      $("by-party").setAttribute("aria-pressed", String(!byTopic));
      $("by-topic").setAttribute("aria-pressed", String(byTopic));
      render();
    });
  }
  $("stand").textContent = `Stand: ${longDate(date)}.`;
  render();
}

registerApp();
loadData("parteien").then(start).catch(showError);
