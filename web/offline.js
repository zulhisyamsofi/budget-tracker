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
      // GitHub Pages lets browsers reuse files for ten minutes. Always asking
      // brings updates at once, and never mixes files of two versions.
      const ours = new URL(request.url).origin === self.location.origin;
      const response = await fetch(request, ours ? { cache: 'no-cache' } : undefined);
      if (response.ok) event.waitUntil(cache.put(request, response.clone()));
      return response;
    } catch (error) {
      const copy = await cache.match(request, { ignoreSearch: true });
      if (copy) return copy;
      throw error;
    }
  })());
});

// On the first visit, the page loads its files before this is ready to keep
// them. It says which ones, so that the app opens offline from then on.
self.addEventListener('message', (event) => {
  if (!Array.isArray(event.data)) return;
  event.waitUntil((async () => {
    const cache = await caches.open(saved);
    await Promise.all(event.data.map(async (url) => {
      if (!kept.includes(new URL(url).origin) || await cache.match(url)) return;
      const response = await fetch(url);
      if (response.ok) await cache.put(url, response);
    }).map((done) => done.catch(() => {})));
  })());
});
