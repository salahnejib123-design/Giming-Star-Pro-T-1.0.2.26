/* shows the page in the language chosen inside the game (Arabic, English or French) */
(function () {
  var l = 'ar';
  try { var s = JSON.parse(localStorage.getItem('gs_settings') || '{}'); if (s && (s.lang === 'en' || s.lang === 'fr')) l = s.lang; } catch (e) { /* default Arabic */ }
  var h = document.documentElement; h.lang = l; h.dir = l === 'ar' ? 'rtl' : 'ltr';
  var all = document.querySelectorAll('[data-l]');
  for (var i = 0; i < all.length; i++) all[i].hidden = all[i].getAttribute('data-l') !== l;
  var t = document.querySelector('title[data-' + l + ']') || document.title; if (typeof t !== 'string') t = t.getAttribute('data-' + l);
  var tt = document.documentElement.getAttribute('data-t-' + l); if (tt) document.title = tt;
})();
