/* Master Ludo - service worker: offline-first app shell */
// OneSignal (phone notifications). If the file cannot load, the game keeps working.
try { importScripts('https://cdn.onesignal.com/sdks/web/v16/OneSignalSDK.sw.js'); } catch (e) { /* offline or blocked */ }
const CACHE = 'master-ludo-1.0.4.10';
const SHELL = ['./', './index.html', './offline.html', './about.html', './how-to-play.html', './privacy.html', './trust.html', './terms.html', './page-lang.js', './xp/', './xp/index.html', './icon-192.png', './icon-v2-192.png', './icon-v2-512.png', './favicon-v2-48.png', './favicon-v2-96.png', './favicon-48.png', './favicon-96.png', './assets/logo2.webp', './assets/creatures/bat.png', './assets/creatures/lizard.png', './assets/creatures/octopus.png', './manifest.webmanifest', './assets/bg-board.webp', './assets/bg-main.webp', './assets/bg-play.webp', './assets/sfx/dice1.mp3', './assets/sfx/chat-msg.mp3', './assets/sfx/chat-voice.mp3', './assets/sfx/chat-emoji.mp3', './assets/sfx/dice2.mp3', './assets/sfx/dice3.mp3', './icon-192.png', './icon-512.png', './icon-maskable-512.png', './apple-touch-icon.png', './favicon-32.png', './favicon-48.png', './offline.html', './music.mp3', './game.mp3', './assets/shop/tent-classic.webp', './assets/shop/bishop.webp', './assets/shop/bolt.webp', './assets/shop/btn.webp', './assets/shop/cardb.webp', './assets/shop/cardp.webp', './assets/shop/cardy.webp', './assets/shop/chestc.webp', './assets/shop/chestd.webp', './assets/shop/classic.webp', './assets/shop/close.webp', './assets/shop/clover.webp', './assets/shop/coins.webp', './assets/shop/cone.webp', './assets/shop/crown.webp', './assets/shop/diamond.webp', './assets/shop/disc.webp', './assets/shop/flame.webp', './assets/shop/gem.webp', './assets/shop/hdr.webp', './assets/shop/heart.webp', './assets/shop/hex.webp', './assets/shop/jarc.webp', './assets/shop/jarg.webp', './assets/shop/king.webp', './assets/shop/knight.webp', './assets/shop/moon.webp', './assets/shop/pawn.webp', './assets/shop/plaque.webp', './assets/shop/queen.webp', './assets/shop/rook.webp', './assets/shop/shield.webp', './assets/shop/star.webp', './assets/shop/tagown.webp', './assets/shop/tagprice.webp', './assets/menu/ach.webp', './assets/menu/arcade.webp', './assets/menu/bot.webp', './assets/menu/chess.webp', './assets/menu/daily.webp', './assets/menu/head.webp', './assets/menu/multi.webp', './assets/menu/online.webp', './assets/menu/resume.webp', './assets/menu/rules.webp', './assets/menu/share.webp', './assets/menu/shop.webp', './assets/menu/stats.webp'];
self.addEventListener('install', (e) => { e.waitUntil(caches.open(CACHE).then((c) => c.addAll(SHELL)).then(() => self.skipWaiting())); });
self.addEventListener('activate', (e) => {
  e.waitUntil(caches.keys().then((ks) => Promise.all(ks.filter((k) => k !== CACHE).map((k) => caches.delete(k)))).then(() => self.clients.claim()));
});
self.addEventListener('fetch', (e) => {
  const req = e.request;
  if (req.method !== 'GET') return;
  const url = new URL(req.url);
  if (url.pathname.endsWith('version.json') || url.pathname.endsWith('version.txt') || url.pathname.endsWith('notifications.json')) return;   // always ask the network for these
  const sameOrigin = url.origin === location.origin;
  const fonts = /(^|\.)fonts\.(googleapis|gstatic)\.com$/.test(url.hostname);
  if (!sameOrigin && !fonts) return;
  if (req.mode === 'navigate' && !/^\/(index\.html)?$/.test(url.pathname)) {   // other pages (about, privacy, terms, how to play, the XP site): newest from the network, the saved copy when offline; they never replace the saved game page
    e.respondWith(fetch(req).then((r) => { if (r.ok) { const cp = r.clone(); caches.open(CACHE).then((c) => c.put(req, cp)); } return r; })
      .catch(() => caches.match(req, { ignoreSearch: true }).then((hit) => hit || caches.match(url.pathname.endsWith('/') ? '.' + url.pathname + 'index.html' : './offline.html')).then((hit) => hit || caches.match('./offline.html'))));
    return;
  }
  if (req.mode === 'navigate') {   // 1.0.3.1: the newest page from the network first; the saved copy only when offline
    e.respondWith(fetch(req).then((r) => { if (r.ok) { const cp = r.clone(); caches.open(CACHE).then((c) => c.put('./index.html', cp)); } return r; })
      .catch(() => caches.match('./index.html').then((hit) => hit || caches.match('./offline.html'))));
    return;
  }
  e.respondWith(caches.match(req).then((hit) => hit || fetch(req).then((r) => { if (r.ok || (fonts && r.type === 'opaque')) { const cp = r.clone(); caches.open(CACHE).then((c) => c.put(req, cp)); } return r; }).catch(() => hit)));
});

// phone notifications: tapping one opens the game
self.addEventListener('notificationclick', (e) => {
  e.notification.close();
  e.waitUntil(self.clients.matchAll({ type: 'window', includeUncontrolled: true }).then((list) => {
    for (const c of list) { if ('focus' in c) return c.focus(); }
    return self.clients.openWindow('./');
  }));
});
