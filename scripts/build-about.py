# Builds about.html and the <noscript> text in index.html from llms.txt (the single source of the public description).
import re, html
src = open('llms.txt', encoding='utf-8').read().split('\n')
def inl(t):
    t = html.escape(t)
    t = re.sub(r'\*\*(.+?)\*\*', r'<b>\1</b>', t)
    return re.sub(r'(https?://[^\s)،]+)', lambda m: '<a href="%s" rel="noopener">%s</a>' % (m.group(1), m.group(1)), t)
APP=[('لعبة لودو وشطرنج مجانية تعمل من المتصفح بلا تحميل', 'تطبيق لودو وشطرنج مجاني'), ('مجانية من المتصفح بلا تحميل', 'تطبيق مجاني'), ('تُلعب مباشرة من المتصفح بلا تحميل، ومجانية بالكامل', 'تطبيق مجاني بالكامل'), ('افتح الرابط الرسمي من المتصفح واضغط «تثبيت»', 'افتح الرابط الرسمي واضغط «تثبيت»'), ('1. افتح الرابط الرسمي من المتصفح.', '1. افتح الرابط الرسمي.'), ('مجانية بالكامل، بلا تحميل ولا تسجيل إجباري', 'مجانية بالكامل، بلا تسجيل إجباري'), ('لعبة عربية مجانية تعمل من المتصفح بلا تحميل', 'تطبيق عربي مجاني'), ('ألعاب متصفح، ألعاب بلا تحميل، ', '')]
def app(t):
    for a,b in APP: t=t.replace(a,b)
    return t
EN_ABOUT='<h1>Master Ludo</h1>\n<p>Master Ludo is a free app with Ludo, chess and a game arcade of 12 games, with no ads. Play online with friends or a random opponent, or play against smart robots.</p>\n<h2>What is inside</h2>\n<ul><li>Ludo with classic rules, for up to 4 players.</li><li>Chess against friends or a robot, with hints and undo.</li><li>A game arcade with 12 games.</li><li>Online play: friends, random opponents, ranking, written chat, voice messages and emoji.</li><li>A shop with coins and diamonds, daily rewards, achievements and levels.</li><li>An interface in Arabic, English and French.</li></ul>\n<h2>Install</h2>\n<p>Open the official link and tap “Install” to add the app to your home screen.</p>\n<h2>Official site</h2>\n<p><a href="https://master-ludo-w-seven.vercel.app/">https://master-ludo-w-seven.vercel.app/</a></p>\n<h2>Developer</h2>\n<p>Master Ludo, run by Salah.Nejib.650. Updates are published by Master Ludo WS, run by Taqi.nejib.660. Contact: <a href="mailto:Salahnejib123@gmail.com">Salahnejib123@gmail.com</a></p>\n<nav><a href="privacy.html">Privacy policy</a> <a href="terms.html">Terms of use</a></nav>'
FR_ABOUT='<h1>Master Ludo</h1>\n<p>Master Ludo est une application gratuite avec du Ludo, des échecs et une salle de jeux de 12 jeux, sans publicité. Jouez en ligne avec vos amis ou un adversaire aléatoire, ou contre des robots intelligents.</p>\n<h2>Ce qu\'elle contient</h2>\n<ul><li>Le Ludo avec les règles classiques, jusqu\'à 4 joueurs.</li><li>Les échecs contre des amis ou un robot, avec indices et annulation.</li><li>Une salle de jeux de 12 jeux.</li><li>Le jeu en ligne : amis, adversaires aléatoires, classement, chat écrit, messages vocaux et émojis.</li><li>Une boutique avec pièces et diamants, récompenses quotidiennes, succès et niveaux.</li><li>Une interface en arabe, en anglais et en français.</li></ul>\n<h2>Installation</h2>\n<p>Ouvrez le lien officiel et appuyez sur « Installer » pour ajouter l\'application à votre écran d\'accueil.</p>\n<h2>Site officiel</h2>\n<p><a href="https://master-ludo-w-seven.vercel.app/">https://master-ludo-w-seven.vercel.app/</a></p>\n<h2>Développeur</h2>\n<p>Master Ludo, dirigé par Salah.Nejib.650. Les mises à jour sont publiées par Master Ludo WS, dirigé par Taqi.nejib.660. Contact : <a href="mailto:Salahnejib123@gmail.com">Salahnejib123@gmail.com</a></p>\n<nav><a href="privacy.html">Confidentialité</a> <a href="terms.html">Conditions d\'utilisation</a></nav>'
out, lst = [], None
def close():
    global lst
    if lst: out.append('</%s>' % lst); lst = None
for ln in src:
    if ln.startswith('# ') or ln.strip() == '---' or not ln.strip(): close(); continue
    if ln.startswith('### '): close(); out.append('<h3>%s</h3>' % inl(ln[4:])); continue
    if ln.startswith('## '): close(); out.append('<h2>%s</h2>' % inl(ln[3:])); continue
    m = re.match(r'^(\s*)- (.*)', ln)
    if m:
        if lst != 'ul': close(); out.append('<ul>'); lst = 'ul'
        out.append('<li>%s</li>' % inl(m.group(2))); continue
    m = re.match(r'^(\d+)\. (.*)', ln)
    if m:
        if lst != 'ol': close(); out.append('<ol>'); lst = 'ol'
        out.append('<li>%s</li>' % inl(m.group(2))); continue
    close(); out.append('<p>%s</p>' % inl(ln.strip()))
close()
body = '\n'.join(out)
DESC = open('llms.txt', encoding='utf-8').read().split('\n')[2]
page = '''<!doctype html>
<html lang="ar" dir="rtl">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Master Ludo (ماستر لودو) — التعريف باللعبة</title>
<meta name="description" content="Master Ludo ws (ماستر لودو): لودو وشطرنج و12 لعبة في صالة ألعاب، مجانية من المتصفح بلا تحميل. العب أونلاين مع أصدقائك أو ضد منافس عشوائي أو ضد الروبوت، وخصّص قطعك من المتجر.">
<link rel="canonical" href="https://master-ludo-w-seven.vercel.app/about.html">
<link rel="alternate" type="text/plain" href="llms.txt" title="Master Ludo: full text">
<link rel="icon" href="favicon.ico">
<meta property="og:title" content="Master Ludo (ماستر لودو) — التعريف باللعبة">
<meta property="og:type" content="website">
<meta property="og:url" content="https://master-ludo-w-seven.vercel.app/about.html">
<meta property="og:image" content="https://master-ludo-w-seven.vercel.app/og-share.jpg?v=2">
<style>
body{margin:0;background:#0a1240;color:#eaf0ff;font:16px/1.9 system-ui,"Segoe UI",Tahoma,Arial,sans-serif}
main{max-width:760px;margin:0 auto;padding:24px 18px 60px}
h1{font-size:1.8rem;margin:.2em 0;color:#ffd23a}
h2{font-size:1.25rem;margin:1.8em 0 .4em;padding-top:.6em;border-top:1px solid rgba(255,255,255,.15);color:#8fd0ff}
h3{font-size:1.05rem;margin:1.2em 0 .2em;color:#ffd23a}
p,li{color:#dbe5ff}li{margin:.25em 0}
a{color:#ffd23a;word-break:break-all;direction:ltr;unicode-bidi:isolate}b{color:#fff}
img.poster{display:block;max-width:300px;width:70%;margin:14px auto;border-radius:18px;box-shadow:0 8px 30px rgba(0,0,0,.5)}
.play{display:inline-block;margin:10px 0 4px;padding:12px 26px;border-radius:14px;background:linear-gradient(#ffd23a,#f29a00);color:#2a1700;font-weight:800;text-decoration:none;direction:rtl}
</style>
</head>
<body>
<main>
<h1>Master Ludo (ماستر لودو)</h1>
<a class="play" href="https://master-ludo-w-seven.vercel.app/">العب الآن</a>
<div data-l="ar">''' + app(body) + '''</div><div data-l="en" hidden>''' + EN_ABOUT + '''</div><div data-l="fr" hidden>''' + FR_ABOUT + '''</div>
<nav style="margin-top:2em;padding-top:1em;border-top:1px solid rgba(255,255,255,.15)"><a href="how-to-play.html" style="margin-inline-end:14px;word-break:normal">طريقة اللعب</a><a href="privacy.html" style="margin-inline-end:14px;word-break:normal">سياسة الخصوصية</a><a href="terms.html" style="word-break:normal">شروط الاستخدام</a></nav>
</main>
</body>
</html>
'''
page = app(page)
page = page.replace('</body>', '<script src="page-lang.js"></script>\n</body>')
MLEXTRA = '<meta name="keywords" content="ماستر لودو, Master Ludo, Master Ludo ws, سياسة خصوصية ماستر لودو, طريقة لعب ماستر لودو, Master Ludo privacy policy, how to play Master Ludo, politique de confidentialité Master Ludo, comment jouer Master Ludo, Salah.Nejib.650, Taqi.nejib.660, Salahnejib123@gmail.com">\n<script type="application/ld+json">{"@context": "https://schema.org", "@type": "Organization", "name": "Master Ludo ws", "alternateName": ["Master Ludo", "ماستر لودو", "Master Ludo WS"], "url": "https://master-ludo-w-seven.vercel.app/", "logo": "https://master-ludo-w-seven.vercel.app/icon-512.png", "email": "Salahnejib123@gmail.com", "founder": {"@type": "Person", "name": "Salah.Nejib.650"}, "member": [{"@type": "Person", "name": "Taqi.nejib.660"}], "contactPoint": {"@type": "ContactPoint", "contactType": "customer support", "email": "Salahnejib123@gmail.com", "availableLanguage": ["ar", "en", "fr"]}, "sameAs": ["https://www.youtube.com/@Master-Ludo-0", "https://www.tiktok.com/@master_ludo_w_seven"]}</script>\n'
import re as _re
page = _re.sub(r'<meta name="keywords"[^>]*>\n', '', page).replace('</head>', MLEXTRA + '</head>', 1)
open('about.html', 'w', encoding='utf-8').write(page)
s = open('index.html', encoding='utf-8').read()
blk = '<!--ml-text-->\n<noscript><main dir="rtl" lang="ar" style="max-width:760px;margin:0 auto;padding:18px;color:#222;background:#fff;line-height:1.8"><h1>Master Ludo (ماستر لودو)</h1><p><a href="about.html">صفحة التعريف الكاملة</a> · <a href="llms.txt">النص الكامل</a></p>\n' + body + '\n</main></noscript>\n<!--/ml-text-->'
blk = app(blk)
if '<!--ml-text-->' in s:
    s = re.sub(r'<!--ml-text-->.*?<!--/ml-text-->', lambda m: blk, s, flags=re.S)
else:
    s = re.sub(r'(<body[^>]*>)', lambda m: m.group(1) + '\n' + blk, s, count=1)
open('index.html', 'w', encoding='utf-8').write(s)
