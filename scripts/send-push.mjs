// The two daily phone notifications (the scheduled job runs this twice a day). Sent to everyone who allowed notifications.
// Needs the ONESIGNAL_REST_KEY secret. Nothing is written to the repository and nothing appears inside the game.
const KEY = process.env.ONESIGNAL_REST_KEY, APP = process.env.ONESIGNAL_APP_ID;
if (!KEY || !APP) { console.log("ONESIGNAL_REST_KEY is missing"); process.exit(1); }
const SITE = "https://master-ludo-w-seven.vercel.app";
const NOON = [   // the first notification of the day
  { h: { ar: "نحن ننتظرك", en: "We are waiting for you", fr: "Nous vous attendons" }, b: { ar: "اللوحة جاهزة. تعال نلعب جولة معاً!", en: "The board is ready. Come and play a round with us!", fr: "Le plateau est prêt. Venez jouer une partie avec nous !" } },
  { h: { ar: "هل أنت مستعد؟", en: "Are you ready?", fr: "Êtes-vous prêt ?" }, b: { ar: "جولة لودو سريعة تنتظرك، وكل فوز يمنحك عملات.", en: "A quick Ludo round is waiting for you, and every win gives you coins.", fr: "Une partie de Ludo rapide vous attend, et chaque victoire vous rapporte des pièces." } },
  { h: { ar: "مكافأتك اليومية بانتظارك", en: "Your daily gift is waiting", fr: "Votre cadeau du jour vous attend" }, b: { ar: "ادخل اليوم لتأخذ مكافأتك وتحافظ على أيامك المتتالية.", en: "Open the game today to get your gift and keep your daily streak.", fr: "Ouvrez le jeu aujourd'hui pour recevoir votre cadeau et garder votre série de jours." } },
];
const EVENING = [   // the second notification of the day
  { h: { ar: "نتشوق للعب معك", en: "We can't wait to play with you", fr: "Nous avons hâte de jouer avec vous" }, b: { ar: "أصدقاؤك في الانتظار. ادخل وابدأ تحدياً جديداً.", en: "Your friends are waiting. Open the game and start a new challenge.", fr: "Vos amis vous attendent. Ouvrez le jeu et lancez un nouveau défi." } },
  { h: { ar: "هل تستطيع الفوز الليلة؟", en: "Can you win tonight?", fr: "Pouvez-vous gagner ce soir ?" }, b: { ar: "العب جولة وأثبت أنك الأذكى.", en: "Play a round and prove you are the smartest.", fr: "Jouez une partie et prouvez que vous êtes le plus malin." } },
  { h: { ar: "صالة الألعاب مفتوحة", en: "The arcade is open", fr: "La salle de jeux est ouverte" }, b: { ar: "11 لعبة في مكان واحد، حاول كسر رقمك القياسي.", en: "11 games in one place. Try to beat your own record.", fr: "11 jeux au même endroit. Essayez de battre votre record." } },
];
const hour = new Date().getUTCHours();
const list = hour < 15 ? NOON : EVENING;
const m = list[Math.floor(Date.now() / 86400000) % list.length];   // one message a day per slot, a different one on the next day
const res = await fetch("https://api.onesignal.com/notifications?c=push", {
  method: "POST",
  headers: { "Content-Type": "application/json", Authorization: "Key " + KEY },
  body: JSON.stringify({
    app_id: APP,
    target_channel: "push",
    included_segments: ["Subscribed Users"],
    headings: { en: m.h.en, ...m.h },
    contents: { en: m.b.en, ...m.b },
    url: SITE + "/",
    chrome_web_icon: SITE + "/icon-512.png",      // the game logo
    chrome_web_badge: SITE + "/badge-96.png",     // the white logo in the phone's status bar
    web_push_topic: "daily",                      // the new one replaces the old one in the tray
    ttl: 43200,
  }),
});
console.log("OneSignal status", res.status, await res.text());
if (!res.ok) process.exit(1);
