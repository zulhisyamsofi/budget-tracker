// Uses the network first, so updates arrive, and the saved copy when offline.
const saved = 'budget-tracker-app';
const kept = [self.location.origin, 'https://fonts.gstatic.com'];

self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (event) => event.waitUntil(self.clients.claim()));
self.addEventListener('fetch', (event) => {
  const { request } = event;
  if (request.method !== 'GET' || !kept.includes(new URL(request.url).origin)) return;
  event.respondWith((async () => {
    const cache = await caches.open(saved);
    try {
      const response = await fetch(request);
      if (response.ok) event.waitUntil(cache.put(request, response.clone()));
      return response;
    } catch (error) {
      const copy = await cache.match(request, { ignoreSearch: true });
      if (copy) return copy;
      throw error;
    }
  })());
});
