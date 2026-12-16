// The three daily phone notifications (the scheduled job runs this at three times a day).
// They go to players who allowed notifications and have not opened the game for some hours.
// Needs the ONESIGNAL_REST_KEY secret. Nothing is written to the repository and nothing appears inside the game.
const KEY = process.env.ONESIGNAL_REST_KEY, APP = process.env.ONESIGNAL_APP_ID;
if (!KEY || !APP) { console.log("ONESIGNAL_REST_KEY is missing"); process.exit(1); }
const SITE = "https://master-ludo-w-seven.vercel.app";
const SLOTS = {   // morning, afternoon, evening (UTC hours of the three runs: 10, 15, 19)
  morning: [
    { h: { ar: "🌅 صباح الخير، نحن ننتظرك", en: "🌅 Good morning, we are waiting for you", fr: "🌅 Bonjour, nous vous attendons" }, b: { ar: "اللوحة جاهزة. ادخل واحصل على مكافأتك اليومية!", en: "The board is ready. Open the game and get your daily gift!", fr: "Le plateau est prêt. Ouvrez le jeu et récupérez votre cadeau du jour !" } },
    { h: { ar: "🎁 مكافأتك اليومية بانتظارك", en: "🎁 Your daily gift is waiting", fr: "🎁 Votre cadeau du jour vous attend" }, b: { ar: "ادخل اليوم للحفاظ على أيامك المتتالية وزيادة عملاتك.", en: "Open the game today to keep your streak and earn more coins.", fr: "Ouvrez le jeu aujourd'hui pour garder votre série et gagner des pièces." } },
    { h: { ar: "🎲 جولة لودو سريعة؟", en: "🎲 A quick Ludo round?", fr: "🎲 Une partie de Ludo rapide ?" }, b: { ar: "كل فوز يمنحك عملات جديدة. هيا نبدأ!", en: "Every win gives you new coins. Let's go!", fr: "Chaque victoire vous rapporte des pièces. C'est parti !" } },
  ],
  afternoon: [
    { h: { ar: "⭐ نتشوق للعب معك", en: "⭐ We can't wait to play with you", fr: "⭐ Nous avons hâte de jouer avec vous" }, b: { ar: "أصدقاؤك في الانتظار. ابدأ تحدياً جديداً الآن.", en: "Your friends are waiting. Start a new challenge now.", fr: "Vos amis vous attendent. Lancez un nouveau défi maintenant." } },
    { h: { ar: "♟️ هل تجيد الشطرنج؟", en: "♟️ Are you good at chess?", fr: "♟️ Êtes-vous fort aux échecs ?" }, b: { ar: "تحدَّ صديقاً أو الروبوت وأثبت مهارتك.", en: "Challenge a friend or the robot and show your skill.", fr: "Défiez un ami ou le robot et montrez votre talent." } },
    { h: { ar: "🕹️ صالة الألعاب مفتوحة", en: "🕹️ The arcade is open", fr: "🕹️ La salle de jeux est ouverte" }, b: { ar: "11 لعبة في مكان واحد. حاول كسر رقمك القياسي!", en: "11 games in one place. Try to beat your own record!", fr: "11 jeux au même endroit. Essayez de battre votre record !" } },
  ],
  evening: [
    { h: { ar: "🌙 لا تفوّت لعبة الليلة", en: "🌙 Don't miss tonight's game", fr: "🌙 Ne manquez pas la partie de ce soir" }, b: { ar: "جولة قبل النوم؟ نحن ننتظرك في Master Ludo.", en: "A round before bed? We are waiting for you in Master Ludo.", fr: "Une partie avant de dormir ? On vous attend dans Master Ludo." } },
    { h: { ar: "🏆 هل تستطيع الفوز الليلة؟", en: "🏆 Can you win tonight?", fr: "🏆 Pouvez-vous gagner ce soir ?" }, b: { ar: "العب جولة وارتقِ في ترتيب اللاعبين.", en: "Play a round and climb the player ranking.", fr: "Jouez une partie et grimpez dans le classement." } },
    { h: { ar: "💫 اشتقنا لك", en: "💫 We miss you", fr: "💫 Vous nous manquez" }, b: { ar: "عد إلى اللعبة، فهناك مباريات وأصدقاء بانتظارك.", en: "Come back to the game, matches and friends are waiting for you.", fr: "Revenez dans le jeu, des parties et des amis vous attendent." } },
  ],
};
const hour = new Date().getUTCHours();
const slot = hour < 13 ? "morning" : hour < 17 ? "afternoon" : "evening";
const list = SLOTS[slot];
const m = list[Math.floor(Date.now() / 86400000) % list.length];   // a different message on the next day
const base = {
  app_id: APP,
  target_channel: "push",
  headings: { en: m.h.en, ...m.h },
  contents: { en: m.b.en, ...m.b },
  url: SITE + "/",
  chrome_web_icon: SITE + "/icon-512.png",      // the game logo
  chrome_web_badge: SITE + "/badge-96.png",     // the white logo in the phone's status bar
  chrome_web_image: SITE + "/og-image.png",     // the game banner under the text
  web_push_topic: "daily",                      // the new one replaces the old one in the tray
  ttl: 14400,
  priority: 10,
};
async function send(extra) {
  const res = await fetch("https://api.onesignal.com/notifications?c=push", {
    method: "POST",
    headers: { "Content-Type": "application/json", Authorization: "Key " + KEY },
    body: JSON.stringify({ ...base, ...extra }),
  });
  return { res, text: await res.text() };
}
// only players who have not opened the game for 5 hours or more; if that filter is refused, everyone who allowed notifications
let r = await send({ filters: [{ field: "last_session", relation: ">", hours_ago: "5" }] });
if (r.res.status === 400) { console.log("filter refused:", r.text); r = await send({ included_segments: ["Subscribed Users"] }); }
console.log(slot, "OneSignal status", r.res.status, r.text);
if (!r.res.ok) process.exit(1);
