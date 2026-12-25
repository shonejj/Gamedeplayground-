// Up to version 0.3.0 a helper in the browser handed out the old game again and again, also after a
// new release. Browsers which still have it fetch this file as its newest version: it clears up,
// leaves for good, and opens the page again with the newest game.
self.addEventListener("install", () => self.skipWaiting());
self.addEventListener("activate", (event) => {
  event.waitUntil((async () => {
    for (const name of await caches.keys()) if (/sw-cache/.test(name)) await caches.delete(name);
    await self.registration.unregister();
    for (const page of await self.clients.matchAll({ type: "window" })) page.navigate(page.url);
  })());
});
