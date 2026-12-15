// Phone (external) notifications for one player, sent through OneSignal.
// Needs ONESIGNAL_REST_KEY in the Vercel environment variables; without it every call quietly does nothing,
// so the game itself never depends on it. A failure here never changes the answer the player gets.
const APP_ID = process.env.ONESIGNAL_APP_ID || "a65eeca1-05fa-40ae-a172-ddbd75fc14f0";
const SITE = "https://master-ludo-w-seven.vercel.app";
const ICON = SITE + "/icon-512.png";       // the game logo, shown big in the notification
const BADGE = SITE + "/badge-96.png";      // white logo on transparent: the small icon in the phone's status bar

const GAME = { friends: { ar: "لودو", en: "Ludo", fr: "Ludo" }, chess: { ar: "الشطرنج", en: "chess", fr: "aux échecs" } };
const g = (t) => GAME[t] || GAME.friends;

// every text in the three game languages; OneSignal shows the one that matches the player's language
export const TEXTS = {
  friendRequest: (n) => ({
    h: { ar: "طلب صداقة جديد", en: "New friend request", fr: "Nouvelle demande d'ami" },
    b: { ar: `${n} يريد أن يكون صديقك في Master Ludo.`, en: `${n} wants to be your friend in Master Ludo.`, fr: `${n} veut devenir votre ami dans Master Ludo.` },
  }),
  friendAccepted: (n) => ({
    h: { ar: "أصبحتما صديقين", en: "You are now friends", fr: "Vous êtes amis" },
    b: { ar: `${n} قبل صداقتك. هيا نلعب معاً!`, en: `${n} accepted your friendship. Let's play together!`, fr: `${n} a accepté votre amitié. Jouons ensemble !` },
  }),
  friendCancelled: (n) => ({
    h: { ar: "أُلغي طلب الصداقة", en: "Friend request cancelled", fr: "Demande d'ami annulée" },
    b: { ar: `${n} ألغى طلب الصداقة.`, en: `${n} cancelled the friend request.`, fr: `${n} a annulé la demande d'ami.` },
  }),
  challenge: (n, t) => ({
    h: { ar: "تحدٍّ جديد", en: "New challenge", fr: "Nouveau défi" },
    b: { ar: `${n} يتحداك في ${g(t).ar}. ادخل اللعبة وأجب خلال 30 ثانية.`, en: `${n} challenges you to ${g(t).en}. Open the game and answer within 30 seconds.`, fr: `${n} vous défie ${t === "chess" ? g(t).fr : "au " + g(t).fr}. Ouvrez le jeu et répondez en 30 secondes.` },
  }),
  challengeCancelled: (n) => ({
    h: { ar: "أُلغي التحدي", en: "Challenge cancelled", fr: "Défi annulé" },
    b: { ar: `${n} ألغى التحدي.`, en: `${n} cancelled the challenge.`, fr: `${n} a annulé le défi.` },
  }),
  challengeAccepted: (n) => ({
    h: { ar: "قُبل تحدّيك", en: "Challenge accepted", fr: "Défi accepté" },
    b: { ar: `${n} قبل التحدي. ادخل اللعبة الآن.`, en: `${n} accepted your challenge. Open the game now.`, fr: `${n} a accepté votre défi. Ouvrez le jeu maintenant.` },
  }),
  challengeDeclined: (n) => ({
    h: { ar: "رُفض التحدي", en: "Challenge declined", fr: "Défi refusé" },
    b: { ar: `${n} رفض التحدي.`, en: `${n} declined the challenge.`, fr: `${n} a refusé le défi.` },
  }),
};

// topic: a new notice with the same topic replaces the earlier one in the phone's tray (this is how a cancel clears it)
export async function pushTo(uid, text, { topic, ttl = 86400, kind = "event" } = {}) {
  const key = process.env.ONESIGNAL_REST_KEY;
  if (!key || !uid || !text) return false;
  try {
    const ctl = new AbortController();
    const timer = setTimeout(() => ctl.abort(), 2500);
    const res = await fetch("https://api.onesignal.com/notifications?c=push", {
      method: "POST",
      headers: { "Content-Type": "application/json", Authorization: "Key " + key },
      body: JSON.stringify({
        app_id: APP_ID,
        target_channel: "push",
        include_aliases: { external_id: [String(uid)] },
        headings: { en: text.h.en, ...text.h },
        contents: { en: text.b.en, ...text.b },
        url: SITE + "/",
        chrome_web_icon: ICON,
        chrome_web_badge: BADGE,
        web_push_topic: topic ? String(topic).slice(0, 64) : undefined,
        ttl,
        data: { kind },
      }),
      signal: ctl.signal,
    });
    clearTimeout(timer);
    if (!res.ok) console.error("push", res.status);
    return res.ok;
  } catch (e) {
    console.error("push failed", String(e?.name ?? e));
    return false;
  }
}
