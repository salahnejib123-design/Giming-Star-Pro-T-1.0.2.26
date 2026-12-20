// Phone (external) notifications for one player, sent through OneSignal.
// Needs ONESIGNAL_REST_KEY in the Vercel environment variables; without it every call quietly does nothing,
// so the game itself never depends on it. A failure here never changes the answer the player gets.
const APP_ID = process.env.ONESIGNAL_APP_ID || "5028cc5a-ef4e-43c1-9d48-5411082e4bc3";
const SITE = "https://master-ludo-w-seven.vercel.app";
const ICON = SITE + "/icon-notify-512.png";       // the game logo, shown big in the notification
const BADGE = SITE + "/badge-96.png";      // white logo on transparent: the small icon in the phone's status bar

const GAME = { friends: { ar: "لودو", en: "Ludo", fr: "Ludo" }, chess: { ar: "الشطرنج", en: "chess", fr: "aux échecs" } };
const g = (t) => GAME[t] || GAME.friends;

// every text in the three game languages; OneSignal shows the one that matches the player's language
export const TEXTS = {
  friendRequest: (n) => ({
    h: { ar: "👥 طلب صداقة جديد", en: "👥 New friend request", fr: "👥 Nouvelle demande d'ami" },
    b: { ar: `${n} يريد أن يصبح صديقك في Master Ludo.\nافتح اللعبة واقبل الطلب لتبدآ اللعب معاً.`, en: `${n} wants to be your friend in Master Ludo.\nOpen the game and accept to start playing together.`, fr: `${n} veut devenir votre ami dans Master Ludo.\nOuvrez le jeu et acceptez pour jouer ensemble.` },
  }),
  friendAccepted: (n) => ({
    h: { ar: "🤝 أصبحتما صديقين", en: "🤝 You are now friends", fr: "🤝 Vous êtes amis" },
    b: { ar: `${n} قبل صداقتك.\nأرسل له تحدياً وابدأ المباراة الآن!`, en: `${n} accepted your friendship.\nSend a challenge and start a match now!`, fr: `${n} a accepté votre amitié.\nEnvoyez un défi et lancez une partie !` },
  }),
  friendCancelled: (n) => ({
    h: { ar: "↩️ أُلغي طلب الصداقة", en: "↩️ Friend request cancelled", fr: "↩️ Demande d'ami annulée" },
    b: { ar: `${n} سحب طلب الصداقة. لا شيء مطلوب منك.`, en: `${n} took back the friend request. Nothing to do.`, fr: `${n} a retiré la demande d'ami. Rien à faire.` },
  }),
  challenge: (n, t) => ({
    h: { ar: t === "chess" ? "♟️ تحدٍّ في الشطرنج" : "🎲 تحدٍّ في لودو", en: t === "chess" ? "♟️ Chess challenge" : "🎲 Ludo challenge", fr: t === "chess" ? "♟️ Défi aux échecs" : "🎲 Défi au Ludo" },
    b: { ar: `${n} يتحداك الآن في ${g(t).ar}!\nادخل اللعبة وأجب خلال 30 ثانية.`, en: `${n} is challenging you to ${g(t).en} right now!\nOpen the game and answer within 30 seconds.`, fr: `${n} vous défie ${t === "chess" ? g(t).fr : "au " + g(t).fr} !\nOuvrez le jeu et répondez en 30 secondes.` },
  }),
  challengeInvite: (n, t) => ({
    h: { ar: t === "chess" ? "♟️ " + n + " يريد تحديك" : "🎲 " + n + " يريد تحديك", en: (t === "chess" ? "♟️ " : "🎲 ") + n + " wants to challenge you", fr: (t === "chess" ? "♟️ " : "🎲 ") + n + " veut vous défier" },
    b: { ar: `يدعوك صديقك إلى ${g(t).ar}.\nادخل اللعبة الآن وابدأ المباراة معه!`, en: `Your friend invites you to play ${g(t).en}.\nOpen the game now and start the match!`, fr: `Votre ami vous invite à jouer ${t === "chess" ? g(t).fr : "au " + g(t).fr}.\nOuvrez le jeu et lancez la partie !` },
  }),
  challengeCancelled: (n) => ({
    h: { ar: "↩️ أُلغي التحدي", en: "↩️ Challenge cancelled", fr: "↩️ Défi annulé" },
    b: { ar: `${n} ألغى التحدي. لا شيء مطلوب منك.`, en: `${n} cancelled the challenge. Nothing to do.`, fr: `${n} a annulé le défi. Rien à faire.` },
  }),
  challengeAccepted: (n) => ({
    h: { ar: "✅ قُبل تحدّيك", en: "✅ Challenge accepted", fr: "✅ Défi accepté" },
    b: { ar: `${n} قبل التحدي.\nادخل اللعبة الآن، المباراة تبدأ!`, en: `${n} accepted your challenge.\nOpen the game now, the match is starting!`, fr: `${n} a accepté votre défi.\nOuvrez le jeu, la partie commence !` },
  }),
  challengeDeclined: (n) => ({
    h: { ar: "❌ رُفض التحدي", en: "❌ Challenge declined", fr: "❌ Défi refusé" },
    b: { ar: `${n} رفض التحدي هذه المرة. جرّب لاحقاً.`, en: `${n} declined the challenge this time. Try again later.`, fr: `${n} a refusé le défi cette fois. Réessayez plus tard.` },
  }),
};

// topic: a new notice with the same topic replaces the earlier one in the phone's tray (this is how a cancel clears it)
export async function pushTo(uid, text, { topic, ttl = 86400, kind = "event" } = {}) {
  const key = (process.env.ONESIGNAL_REST_KEY || process.env.ONESIGNAL_REST_API_KEY || "").trim();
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
        priority: 10,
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

// Account deleted: remove the phone record linked to this player in OneSignal (best effort, never blocks the deletion)
export async function pushForget(uid) {
  const key = (process.env.ONESIGNAL_REST_KEY || process.env.ONESIGNAL_REST_API_KEY || "").trim();
  if (!key || !uid) return false;
  try {
    const ctl = new AbortController();
    const timer = setTimeout(() => ctl.abort(), 2500);
    const res = await fetch("https://api.onesignal.com/apps/" + APP_ID + "/users/by/external_id/" + encodeURIComponent(String(uid)), {
      method: "DELETE",
      headers: { Authorization: "Key " + key },
      signal: ctl.signal,
    });
    clearTimeout(timer);
    return res.ok;
  } catch (e) {
    return false;
  }
}
