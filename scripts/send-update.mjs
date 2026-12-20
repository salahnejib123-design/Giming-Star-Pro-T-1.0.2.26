// One-time "the game has an update" notice. Run by hand from GitHub Actions (workflow "Update notice").
const KEY = (process.env.ONESIGNAL_REST_KEY || process.env.ONESIGNAL_REST_API_KEY || "").trim(), APP = process.env.ONESIGNAL_APP_ID;
if (!KEY || !APP) { console.log("ONESIGNAL_REST_KEY is missing"); process.exit(1); }
console.log("key length", KEY.length, "starts", KEY.slice(0, 9));   // never prints the rest of the key
const SITE = "https://master-ludo-w-seven.vercel.app";
const body = {
  app_id: APP,
  target_channel: "push",
  included_segments: ["Subscribed Users"],
  headings: { en: "✨ The game has an update", ar: "✨ تحديث جديد للعبة", fr: "✨ Le jeu a une mise à jour" },
  contents: {
    en: "New things are waiting for you. Open the game to try them!",
    ar: "في انتظارك أشياء جديدة. افتح اللعبة وجرّبها الآن!",
    fr: "Des nouveautés vous attendent. Ouvrez le jeu pour les essayer !",
  },
  url: SITE + "/",
  chrome_web_icon: SITE + "/icon-notify-512.png",
  chrome_web_badge: SITE + "/badge-96.png",
  web_push_topic: "update",
  ttl: 86400,
  priority: 10,
};
const res = await fetch("https://api.onesignal.com/notifications?c=push", {
  method: "POST",
  headers: { "Content-Type": "application/json", Authorization: "Key " + KEY },
  body: JSON.stringify(body),
});
console.log("OneSignal status", res.status, await res.text());
if (!res.ok) process.exit(1);
