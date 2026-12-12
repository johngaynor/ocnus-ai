// The web page's service worker, which app.js registers, so that the page,
// added to a phone's home screen as an app (manifest.webmanifest), opens at
// once, and shows its own frame when the Mac that serves it is out of reach,
// in place of the browser's error page.
//
// It keeps the page's own files and nothing else. It never answers a request
// under /api/, nor keeps one: those go to the server as they would with no
// worker, so the questions, the cards, a card's view and its brief are
// always read live, and a page opened with the Mac out of reach shows none of
// them, but says that the Mac is out of reach (app.js's read). Nor does it
// answer anything but a GET of this server's own address.
//
// Each file is asked of the network first, and what the network answers is
// given, and kept when it is good. The copy kept last is given instead only
// when the network fails, answers with an error, as a proxy does, or gives
// nothing within WAIT_MS. So once an update of ocnus changes the page, the
// app shows the new page the first time it is opened while the updated
// server serves it, with no reload and nothing to clear by hand. A
// navigation, which is any load of the page, since a card's view lives in
// the address's hash, is asked for and kept as /.
//
// On install it keeps each of FILES, each asked for alone, so that one an
// older server does not serve fails alone, and takes over at once; on
// activate it deletes the caches of its older copies, and claims the open
// pages. It is a classic script, not a module, as every browser that runs
// service workers takes one, and it loads nothing from anywhere, as the
// server's Content-Security-Policy says (server.mjs).

// Its cache, and what the name of each of its copies' caches starts with.
// A change to what it keeps, or how, takes a new number, so that activate
// deletes the older copy's.
const PREFIX = "ocnus-page-";
const CACHE = `${PREFIX}1`;
// How long to wait for the network before giving the kept copy.
const WAIT_MS = 3000;
// The page's own files, as app.js and index.html ask for them.
const FILES = [
  "/",
  "/app.js",
  "/view.js",
  "/style.css",
  "/order.js",
  "/cpu.js",
  "/memory.js",
  "/manifest.webmanifest",
  "/icon-180.png",
  "/icon-192.png",
  "/icon-512.png",
];

self.addEventListener("install", (event) => {
  event.waitUntil(keepAll().then(() => self.skipWaiting()));
});

self.addEventListener("activate", (event) => {
  event.waitUntil((async () => {
    for (const name of await caches.keys()) {
      if (name.startsWith(PREFIX) && name !== CACHE) await caches.delete(name);
    }
    await self.clients.claim();
  })());
});

self.addEventListener("fetch", (event) => {
  const { request } = event;
  if (request.method !== "GET") return;
  const url = new URL(request.url);
  if (url.origin !== self.location.origin) return;
  if (url.pathname === "/api" || url.pathname.startsWith("/api/")) return;
  const key = request.mode === "navigate" ? "/" : `${url.pathname}${url.search}`;
  const asked = ask(key);
  // The worker is kept until the network has answered, so that the copy is
  // refreshed even when the kept one was given first.
  event.waitUntil(asked.catch(() => null));
  event.respondWith(answer(key, asked));
});

// Each of FILES, kept as the network gives it, and a file it does not give
// left out.
async function keepAll() {
  const cache = await caches.open(CACHE);
  await Promise.all(FILES.map(async (path) => {
    try {
      const r = await fetch(path, { cache: "no-store" });
      if (r.ok) await cache.put(path, r);
    } catch {
      // Left out: the network asks for it again when the page does.
    }
  }));
}

// What the network answers for key, kept once it is good.
async function ask(key) {
  const r = await fetch(key, { cache: "no-store" });
  if (r.ok) {
    try {
      const cache = await caches.open(CACHE);
      await cache.put(key, r.clone());
    } catch {
      // Given all the same, and kept at the next answer.
    }
  }
  return r;
}

// What to answer key with: the network's answer when it is good and comes
// within WAIT_MS, or else the copy kept, or with none kept, whatever the
// network gives, when it gives it.
async function answer(key, asked) {
  const first = await Promise.race([asked.catch(() => null), wait(WAIT_MS)]);
  if (first?.ok) return first;
  const kept = await caches.open(CACHE).then((cache) => cache.match(key)).catch(() => undefined);
  if (kept) return kept;
  return first ?? asked;
}

// Null, once ms have passed.
function wait(ms) {
  return new Promise((resolve) => setTimeout(() => resolve(null), ms));
}
