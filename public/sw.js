/* Makes the site installable and usable offline: network first, last copy as fallback.
   Only GET requests to this site are touched. The benefits check sends no data at all. */
const CACHE = "durchblick-v12";
const PAGES = ["./", "index.html", "parteien.html", "wirtschaft.html", "arbeit.html", "staat.html", "rente.html", "verteilung.html", "unternehmen.html", "leistungen.html", "style.css", "icon.svg",
  "js/common.js", "js/chart.js", "js/politik.js", "js/parteien.js", "js/wirtschaft.js", "js/arbeit.js", "js/leistungen.js", "js/rules.js", "js/schulden.js", "js/staat.js", "js/steuerlast.js", "js/rente.js", "js/verteilung.js", "js/unternehmen.js",
  "data/politik.json", "data/aktuell.json", "data/parteien.json", "data/wirtschaft.json", "data/arbeit.json", "data/software.json", "data/ki.json", "data/ki_stellen.json", "data/ki_entlassungen.json", "data/gewinne.json", "data/boerse.json", "data/rente.json", "data/verteilung.json", "data/unternehmen.json", "data/haushalt.json", "data/schulden.json", "data/steuerlast.json"];

self.addEventListener("install", (event) => {
  event.waitUntil(caches.open(CACHE).then((cache) => cache.addAll(PAGES)).then(() => self.skipWaiting()));
});

self.addEventListener("activate", (event) => {
  event.waitUntil(caches.keys()
    .then((keys) => Promise.all(keys.filter((k) => k.startsWith("durchblick-") && k !== CACHE).map((k) => caches.delete(k))))
    .then(() => self.clients.claim()));
});

self.addEventListener("fetch", (event) => {
  const url = new URL(event.request.url);
  if (event.request.method !== "GET" || url.origin !== location.origin) return;
  event.respondWith(fetch(event.request).then((response) => {
    if (response.ok) {
      const copy = response.clone();
      event.waitUntil(caches.open(CACHE).then((cache) => cache.put(event.request, copy)));
    }
    return response;
  }).catch(async () => (await caches.match(event.request, { ignoreSearch: true })) ?? Response.error()));
});
