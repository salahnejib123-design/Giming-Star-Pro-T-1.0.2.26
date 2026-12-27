# Builds privacy.html and terms.html (same look as about.html).
import html
BASE = 'https://master-ludo-w-seven.vercel.app'
YT = 'https://www.youtube.com/@Master-Ludo-0'
TT = 'https://www.tiktok.com/@master_ludo_w_seven'
CSS = '''body{margin:0;background:#0a1240;color:#eaf0ff;font:16px/1.9 system-ui,"Segoe UI",Tahoma,Arial,sans-serif}
main{max-width:760px;margin:0 auto;padding:24px 18px 60px}
h1{font-size:1.8rem;margin:.2em 0;color:#ffd23a}
h2{font-size:1.25rem;margin:1.6em 0 .4em;padding-top:.6em;border-top:1px solid rgba(255,255,255,.15);color:#8fd0ff}
p,li{color:#dbe5ff}li{margin:.25em 0}
a{color:#ffd23a;word-break:break-all}b{color:#fff}
.play{display:inline-block;margin:10px 0 4px;padding:12px 26px;border-radius:14px;background:linear-gradient(#ffd23a,#f29a00);color:#2a1700;font-weight:800;text-decoration:none}
nav{margin-top:2em;padding-top:1em;border-top:1px solid rgba(255,255,255,.15)}nav a{margin-inline-end:14px;word-break:normal}'''
NAV = '<nav><a href="/">اللعبة</a><a href="about.html">التعريف باللعبة</a><a href="privacy.html">سياسة الخصوصية</a><a href="terms.html">شروط الاستخدام</a></nav>'
CONTACT = '<h2>التواصل</h2><p>البريد الإلكتروني الرسمي: <a href="mailto:%s">%s</a></p><p>للأسئلة أو الملاحظات أو طلب حذف الحساب، راسلنا على البريد أو عبر قناة اللعبة على يوتيوب <a href="%s" rel="noopener">%s</a> أو حسابها على تيك توك <a href="%s" rel="noopener">%s</a>، وسنرد عليك.</p>' % ('Salahnejib123@gmail.com', 'Salahnejib123@gmail.com', YT, YT, TT, TT)
WHO = '<p><b>Master Ludo ws</b> (ماستر لودو) لعبة عربية مجانية تعمل من المتصفح بلا تحميل. الشركة الصانعة والناشرة: <b>Master Ludo</b>، ويديرها <b>Salah.Nejib.650</b>. الموقع الرسمي الوحيد للعبة: <a href="%s/">%s/</a></p>' % (BASE, BASE)
PRIVACY = '''<h1>سياسة الخصوصية</h1>
<p>آخر تحديث: 20 ديسمبر 2026</p>
''' + WHO + '''
<h2>ما الذي نحفظه</h2>
<ul>
<li>اسم الحساب ولقب الأونلاين الذي تختاره، وكلمة المرور <b>مشفّرة</b> ولا تُحفظ كنص ظاهر.</li>
<li>تقدّمك في اللعبة: المستوى والخبرة والعملات والماس والإنجازات والإحصاءات وقائمة الأصدقاء ونتائج المباريات الأونلاين، حتى تجدها كما هي عند عودتك.</li>
<li>لا يطلب إنشاء الحساب بريدًا إلكترونيًا ولا رقم هاتف ولا موقعك الجغرافي.</li>
</ul>
<h2>على جهازك</h2>
<p>تحفظ اللعبة على جهازك إعداداتك (الصوت والاهتزاز والسرعة واللغة) والمباراة المحفوظة وبيانات الدخول، لتعمل بسرعة وحتى بلا اتصال بالإنترنت.</p>
<h2>الإشعارات</h2>
<p>لا نرسل إشعارات إلا إذا وافقتَ عليها من نافذة المتصفح. نرسلها عبر خدمة OneSignal، وهي للتحديات والتذكيرات وأخبار التحديثات، ويمكنك إيقافها في أي وقت من إعدادات المتصفح أو الموقع.</p>
<h2>كيف نستخدم بياناتك</h2>
<ul>
<li>نستخدمها فقط لتشغيل اللعبة: حسابك وأصدقاؤك وترتيبك في المتصدرين والتحديات الأونلاين.</li>
<li><b>لا نبيع بياناتك ولا نشاركها</b> مع أي جهة لأغراض تجارية.</li>
<li>تعمل اللعبة على خدمات استضافة موثوقة: Vercel لاستضافة الموقع، وSupabase لبيانات الأونلاين، وOneSignal للإشعارات.</li>
</ul>
<h2>اللاعبون الصغار</h2>
<p>اللعبة مناسبة للجميع، ولا تطلب بيانات شخصية حقيقية. ننصح الأهل بمرافقة الصغار عند اللعب مع لاعبين لا يعرفونهم.</p>
<h2>حقوقك</h2>
<p>يمكنك طلب نسخة من بياناتك أو تعديلها أو حذف حسابك بالكامل في أي وقت، عبر وسائل التواصل أدناه.</p>
<h2>التحديث</h2>
<p>قد نحدّث هذه السياسة مع تطوّر اللعبة، ويظهر تاريخ آخر تحديث في أعلى الصفحة.</p>
''' + CONTACT
TERMS = '''<h1>شروط الاستخدام</h1>
<p>آخر تحديث: 20 ديسمبر 2026</p>
''' + WHO + '''
<h2>الاستخدام</h2>
<p>اللعبة مجانية للجميع. باستخدامك لها فإنك توافق على هذه الشروط البسيطة، التي وُضعت ليبقى اللعب ممتعًا وعادلًا.</p>
<h2>حسابك</h2>
<ul>
<li>أنت مسؤول عن اسم حسابك وكلمة مرورك، فاحتفظ بكلمة المرور لنفسك.</li>
<li>اختر اسمًا ولقبًا محترمين، ولا تنتحل شخصية غيرك.</li>
</ul>
<h2>اللعب النظيف</h2>
<ul>
<li>العب بنزاهة، ولا تستخدم برامج أو ثغرات للغش أو للحصول على عملات أو ماس بطرق غير مقصودة.</li>
<li>احترم اللاعبين الآخرين في التحديات والدردشة والطلبات.</li>
<li>يحق لنا إيقاف الحسابات المخالفة حفاظًا على عدالة اللعب.</li>
</ul>
<h2>العملات والماس</h2>
<p>العملات والماس عناصر افتراضية تُستخدم داخل اللعبة فقط لشراء الأشكال والتلميحات وغيرها، ولا يمكن تحويلها إلى نقود.</p>
<h2>الملكية</h2>
<p>اللعبة وشخصياتها وتصاميمها وشعارها ملك لـ Master Ludo، ولا يجوز نسخها أو إعادة نشرها باسم آخر.</p>
<h2>التحديثات</h2>
<p>نطوّر اللعبة باستمرار، وقد نضيف مزايا أو نعدّل شيئًا منها لتحسين التجربة.</p>
<h2>الخصوصية</h2>
<p>راجع <a href="privacy.html">سياسة الخصوصية</a> لمعرفة كيف نحمي بياناتك.</p>
''' + CONTACT
def page(name, title, desc, body):
    return '''<!doctype html>
<html lang="ar" dir="rtl">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>%s — Master Ludo (ماستر لودو)</title>
<meta name="description" content="%s">
<link rel="canonical" href="%s/%s">
<link rel="icon" href="favicon.ico">
<meta property="og:title" content="%s — Master Ludo">
<meta property="og:type" content="website">
<meta property="og:url" content="%s/%s">
<meta property="og:image" content="%s/og-share.jpg?v=2">
<style>
%s
</style>
</head>
<body>
<main>
<a class="play" href="/">العب الآن</a>
%s
%s
</main>
</body>
</html>
''' % (title, html.escape(desc), BASE, name, title, BASE, name, BASE, CSS, body, NAV)
open('privacy.html', 'w', encoding='utf-8').write(page('privacy.html', 'سياسة الخصوصية', 'سياسة الخصوصية للعبة Master Ludo ws (ماستر لودو): ما نحفظه، وكيف نحمي بياناتك، ولا نبيعها.', PRIVACY))
open('terms.html', 'w', encoding='utf-8').write(page('terms.html', 'شروط الاستخدام', 'شروط استخدام لعبة Master Ludo ws (ماستر لودو): اللعب النظيف والحساب والعملات الافتراضية.', TERMS))
