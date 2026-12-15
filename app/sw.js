// MProject HUD (app do celular): guarda so a "casca" do app para abrir rapido. Os HUDs vem sempre do servidor.
const CACHE = "mp-hud-v1";
const CASCA = ["./", "./index.html", "./manifest.webmanifest", "./icone-192.png", "./icone-512.png",
               "./apple-touch-icon.png"];

self.addEventListener("install", (e) => {
  e.waitUntil(caches.open(CACHE).then((c) => c.addAll(CASCA)).then(() => self.skipWaiting()));
});

self.addEventListener("activate", (e) => {
  e.waitUntil(caches.keys().then((ks) => Promise.all(ks.filter((k) => k !== CACHE).map((k) => caches.delete(k))))
    .then(() => self.clients.claim()));
});

self.addEventListener("fetch", (e) => {
  const url = new URL(e.request.url);
  if (e.request.method !== "GET" || url.origin !== self.location.origin) return;   // servidor: sempre direto
  e.respondWith(fetch(e.request).then((r) => {                                      // rede primeiro (versao nova)
    const copia = r.clone();
    caches.open(CACHE).then((c) => c.put(e.request, copia)).catch(() => {});
    return r;
  }).catch(() => caches.match(e.request).then((r) => r || caches.match("./index.html"))));
});
