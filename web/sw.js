// Legacy Workbox service-worker kill-switch for the React/Tauri -> Godot 2.0
// Web/PWA cutover on /WordSprout/.
//
// IMPORTANT: This ONLY clears Cache Storage (stale React/Workbox assets) and
// unregisters the old sw.js worker. It deliberately NEVER touches localStorage
// or IndexedDB so returning players' `word_sprout_save_v1` progress is safely
// preserved for Godot's one-time Web save importer to pick up on first boot.
self.addEventListener("install", () => {
  self.skipWaiting();
});

self.addEventListener("activate", (event) => {
  event.waitUntil(
    (async () => {
      try {
        const cacheNames = await caches.keys();
        await Promise.all(
          cacheNames
            .filter((name) => name.startsWith("word-sprout-") || name.startsWith("workbox-"))
            .map((name) => caches.delete(name))
        );
      } finally {
        await self.registration.unregister();
        const clientsList = await self.clients.matchAll({ type: "window" });
        for (const client of clientsList) {
          client.navigate(client.url);
        }
      }
    })()
  );
});
