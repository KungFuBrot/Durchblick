import { $, el, link, loadData, longDate, number, registerApp, shortDate, showError } from "./common.js";

const PAGE = 10;
const NEWS_PAGE = 6;
/* The same groups as in the app (app/lib/profile.dart). The choice is never stored or sent. */
const GROUPS = {
  work: "Angestellt", self: "Selbstständig", retired: "In Rente", jobless: "Arbeitslos oder Grundsicherung", study: "Schule, Studium, Ausbildung",
  kids: "Kinder", rent: "Zur Miete", own: "Eigene Wohnung oder Haus", car: "Auto", insured: "Gesetzlich krankenversichert", care: "Pflege",
  young: "Zwischen 16 und 25", savings: "Geldanlagen, Erbe, Vermietung", foreign: "Ohne deutschen Pass", farm: "Landwirtschaft",
};
const mine = new Set();
let polls = [];
let shown = PAGE;

/* In an "inverted" poll parliament voted on REJECTING a motion: yes = against the motion.
   Everything on the page is then expressed relative to the motion itself. */
const isInverted = (poll) => poll.reading === "inverted";
const passed = (poll) => (isInverted(poll) ? !poll.accepted : poll.accepted);

function sides(poll, counts) {
  const [pro, contra] = isInverted(poll) ? [counts.no, counts.yes] : [counts.yes, counts.no];
  return { pro, contra, abstain: counts.abstain, absent: counts.no_show };
}

const PARTS = [["pro", "dafür"], ["contra", "dagegen"], ["abstain", "enthalten"], ["absent", "nicht abgestimmt"]];

function positionText(poll, party) {
  const s = sides(poll, party);
  const cast = s.pro + s.contra + s.abstain;
  if (!cast) return "nicht abgestimmt";
  const [key, label] = PARTS.slice(0, 3).reduce((best, part) => (s[part[0]] > s[best[0]] ? part : best));
  if (s[key] === cast) return `geschlossen ${label}`;
  if (s[key] / cast >= 0.9) return `fast alle ${label}`;
  return s[key] * 2 > cast ? `mehrheitlich ${label}` : "uneinheitlich";
}

function bar(poll, party) {
  const s = sides(poll, party);
  const text = PARTS.filter(([key]) => s[key]).map(([key, label]) => `${s[key]} ${label}`).join(", ");
  const node = el("div", { class: "bar", role: "img", "aria-label": text, title: text });
  for (const [key] of PARTS) {
    if (!s[key]) continue;
    const part = el("i", { class: key });
    part.style.flexGrow = s[key];
    part.style.flexBasis = "0";
    node.append(part);
  }
  return node;
}

function explanation(poll) {
  if (isInverted(poll)) {
    return "Abgestimmt wurde über die Empfehlung, den Antrag abzulehnen. Ein Ja im Bundestag war also ein Nein zum Antrag. Hier siehst du, wer für und gegen den Antrag selbst war.";
  }
  if (poll.reading === "unclear") {
    return "Abgestimmt wurde über die Ablehnung eines Antrags. „Dafür“ heißt hier: für die Ablehnung.";
  }
  if (poll.reading === "recommendation") {
    return "Abgestimmt wurde über die Empfehlung eines Ausschusses. „Dafür“ heißt: für die Empfehlung.";
  }
  return "";
}

/** Say what the result refers to: the motion, or a recommendation about it. */
function resultText(poll) {
  const thing = isInverted(poll) ? "Antrag" : poll.reading === "direct" ? "" : "Empfehlung";
  const word = passed(poll) ? "angenommen" : "abgelehnt";
  return thing ? `${thing} ${word}` : word[0].toUpperCase() + word.slice(1);
}

function table(poll) {
  const head = el("tr", {}, el("th", {}, "Fraktion"), ...PARTS.map(([, label]) => el("th", {}, label)));
  const row = (name, counts) => {
    const s = sides(poll, counts);
    return el("tr", {}, el("td", {}, name), ...PARTS.map(([key]) => el("td", {}, number(s[key]))));
  };
  return el("div", { class: "table-wrap" }, el("table", {}, el("thead", {}, head),
    el("tbody", {}, ...poll.parties.map((p) => row(p.name, p)), row("Zusammen", poll.total))));
}

function pollCard(poll) {
  const s = sides(poll, poll.total);
  const note = explanation(poll);
  return el("article", { class: "card poll" },
    el("div", { class: "poll-head" },
      el("span", { class: "meta" }, `${longDate(poll.date)} · ${poll.topics.join(", ")}`),
      el("span", { class: "result" }, `${passed(poll) ? "✓" : "✕"} ${resultText(poll)}`, el("span", { class: "meta" }, `${s.pro} : ${s.contra}`))),
    el("h3", {}, poll.title),
    poll.effect ? el("p", { class: "effect" }, reasons(poll), poll.effect) : "",
    note ? el("p", { class: "explain" }, note) : "",
    el("div", { class: "rows" }, ...poll.parties.filter((p) => p.key !== "fraktionslos").map((party) =>
      el("div", { class: "row" }, el("span", {}, party.name), bar(poll, party), el("span", { class: "position" }, positionText(poll, party))))),
    el("details", {}, el("summary", {}, "Worum ging es? Alle Zahlen"),
      el("p", {}, poll.summary), poll.source_title ? el("p", { class: "small" }, `Titel in der Quelle: ${poll.source_title}`) : "", table(poll),
      el("p", {}, link(poll.url, "Einzelne Abgeordnete auf abgeordnetenwatch.de"))));
}

/** With a choice under "Nur Themen, die mich betreffen": why this vote is in the list. */
function reasons(poll) {
  const names = Object.keys(GROUPS).filter((g) => mine.has(g) && poll.affects?.includes(g)).map((g) => GROUPS[g]);
  if (mine.size && poll.affects?.includes("all")) names.push("Betrifft fast alle");
  return names.length ? el("b", {}, `${names.join(", ")}: `) : "";
}

function selection() {
  const words = $("search").value.toLocaleLowerCase("de").split(/\s+/).filter(Boolean);
  const topic = $("topic").value;
  const result = $("result").value;
  return polls.filter((poll) => {
    if (mine.size && !poll.affects?.some((g) => g === "all" || mine.has(g))) return false;
    if (topic && !poll.topics.includes(topic)) return false;
    if (result && passed(poll) !== (result === "yes")) return false;
    const text = `${poll.title} ${poll.summary} ${poll.topics.join(" ")}`.toLocaleLowerCase("de");
    return words.every((word) => text.includes(word));
  });
}

function renderPolls() {
  const found = selection();
  $("count").textContent = found.length === 1 ? "1 Abstimmung" : `${found.length} Abstimmungen`;
  $("polls").replaceChildren(...(found.length ? found.slice(0, shown).map(pollCard)
    : [el("p", { class: "card" }, "Dazu gab es keine namentliche Abstimmung. Versuche ein allgemeineres Wort oder ein anderes Thema.")]));
  $("more").hidden = found.length <= shown;
}

function renderNews(news, count = NEWS_PAGE) {
  $("news").replaceChildren(...news.slice(0, count).map((item) => el("li", {},
    el("span", { class: "meta" }, [shortDate(item.date), item.topic, item.kind].filter(Boolean).join(" · ")),
    el("div", {}, link(item.url, item.title)), el("p", {}, item.text))));
  $("more-news").hidden = news.length <= count;
  $("more-news").onclick = () => renderNews(news, news.length);
}

function renderSessions(sessions) {
  const now = new Date();
  const today = `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, "0")}-${String(now.getDate()).padStart(2, "0")}`;
  const next = sessions.filter((s) => s.date >= today).slice(0, 8);
  $("sessions").replaceChildren(...(next.length ? next.map((s) => el("li", {},
    el("time", { datetime: s.date }, shortDate(s.date)),
    el("span", {}, link(s.url, s.committee), el("br"), el("span", { class: "meta" }, [s.time && `${s.time} Uhr`, s.public ? "öffentlich" : ""].filter(Boolean).join(" · ")))))
    : [el("li", {}, el("span"), "Zurzeit sind keine Sitzungen angekündigt.")]));
}

function start(data) {
  // Largest group first, the same order in every poll: neutral and easy to compare.
  const size = new Map(data.polls[0].parties.map((p) => [p.key, p.yes + p.no + p.abstain + p.no_show]));
  polls = data.polls.map((poll) => ({ ...poll, parties: [...poll.parties].sort((a, b) => (size.get(b.key) ?? 0) - (size.get(a.key) ?? 0)) }));
  const topics = [...new Set(polls.flatMap((p) => p.topics))].sort((a, b) => a.localeCompare(b, "de"));
  $("topic").append(...topics.map((t) => el("option", { value: t }, t)));
  $("groups").append(...Object.entries(GROUPS).map(([key, name]) => {
    const chip = el("button", { type: "button", class: "chip", "aria-pressed": "false" }, name);
    chip.addEventListener("click", () => {
      if (!mine.delete(key)) mine.add(key);
      chip.setAttribute("aria-pressed", String(mine.has(key)));
      shown = PAGE;
      renderPolls();
    });
    return chip;
  }));
  renderPolls();
  $("stand").textContent = `Stand: ${longDate(data.generated_at)}.`;
  for (const id of ["search", "topic", "result"]) $(id).addEventListener("input", () => { shown = PAGE; renderPolls(); });
  $("more").addEventListener("click", () => { shown += PAGE; renderPolls(); });
}

registerApp();
loadData("politik").then(start).catch(showError);
loadData("aktuell").then((data) => { renderNews(data.news); renderSessions(data.sessions); }).catch(showError);
