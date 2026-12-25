// REVISION and ASSETS are generated from the release build.
const scope = new URL(self.registration.scope);
const prefix = `lore2026-offline:${scope.pathname}:`;
const cacheName = prefix + REVISION;
const assetUrls = new Map(ASSETS.map(([path, integrity]) => [new URL(path, scope).href, integrity]));
const indexUrl = new URL("index.html", scope).href;

self.addEventListener("install", (event) => {
  event.waitUntil((async () => {
    const cache = await caches.open(cacheName);
    try {
      // Bound concurrent downloads on mobile connections.
      const entries = [...assetUrls];
      for (let start = 0; start < entries.length; start += 12) {
        const requests = entries.slice(start, start + 12)
          .map(([url, integrity]) => new Request(url, { cache: "reload", integrity }));
        await cache.addAll(requests);
      }
    } catch (error) {
      await caches.delete(cacheName);
      throw error;
    }
  })());
});

self.addEventListener("activate", (event) => {
  event.waitUntil((async () => {
    // The browser keeps updates waiting while the previous version is in use.
    const keys = await caches.keys();
    await Promise.all(keys
      .filter((key) => key.startsWith(prefix) && key !== cacheName)
      .map((key) => caches.delete(key)));
    await self.clients.claim();
  })());
});

self.addEventListener("fetch", (event) => {
  if (event.request.method !== "GET") return;
  const url = new URL(event.request.url);
  url.search = "";
  const key = event.request.mode === "navigate" && url.href === scope.href
    ? indexUrl
    : url.href;
  if (!assetUrls.has(key)) return;

  event.respondWith((async () => {
    const cache = await caches.open(cacheName);
    return (await cache.match(key)) || fetch(event.request);
  })());
});
