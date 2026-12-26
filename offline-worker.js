// Cache only the public app shell. Private library data stays in IndexedDB.
const SHELL_CACHE = 'reading-tracker-shell-2026.12.16.10';
const SHELL_URL = new URL('./index.html', self.location.href).href;
self.addEventListener('install', event => {
  event.waitUntil(caches.open(SHELL_CACHE).then(cache => cache.add(new Request(SHELL_URL, {cache:'reload'}))));
});
self.addEventListener('activate', event => {
  event.waitUntil(caches.keys().then(keys => Promise.all(keys
    .filter(key => key.startsWith('reading-tracker-shell-') && key !== SHELL_CACHE)
    .map(key => caches.delete(key)))).then(() => self.clients.claim()));
});
self.addEventListener('fetch', event => {
  const url = new URL(event.request.url);
  if (event.request.method !== 'GET' || event.request.mode !== 'navigate' ||
      url.origin !== self.location.origin ||
      ![new URL('./', self.location.href).pathname, new URL(SHELL_URL).pathname].includes(url.pathname)) return;
  const network = url.searchParams.has('_site_update')
    ? fetch(event.request, {cache:'reload'})
    : fetch(event.request);
  event.respondWith(network.catch(async () => {
    const cached = await caches.match(SHELL_URL);
    return cached || Response.error();
  }));
});
