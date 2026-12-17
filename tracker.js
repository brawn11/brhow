// tracker.js - كود تتبع الزيارات الدقيق لمواقع GitHub Pages
(async function () {
  if (typeof SUPABASE_CONFIG === 'undefined') {
    console.error('ملف config.js غير محمّل.');
    return;
  }

  const SUPABASE_URL = SUPABASE_CONFIG.URL;
  const SUPABASE_ANON_KEY = SUPABASE_CONFIG.ANON_KEY;

  if (!SUPABASE_URL || SUPABASE_URL.includes('YOUR_PROJECT_ID')) return;

  // تجنب تتبع الزيارات من الجهاز المحلي أثناء التطوير
  if (location.hostname === 'localhost' || location.hostname === '127.0.0.1') return;

  // توليد معرف جلسة فريد للزائر في الجلسة الحالية
  let sessionId = sessionStorage.getItem('_analytics_sid');
  if (!sessionId) {
    sessionId = crypto.randomUUID();
    sessionStorage.setItem('_analytics_sid', sessionId);
  }

  // منع تسجيل نفس الصفحة مرتين في نفس الجلسة خلال 5 دقائق
  const visitKey = `_visited_${location.pathname}`;
  const lastVisit = sessionStorage.getItem(visitKey);
  if (lastVisit && Date.now() - parseInt(lastVisit, 10) < 300000) return;
  sessionStorage.setItem(visitKey, Date.now().toString());

  // تحديد نوع الجهاز والمتصفح بدقة
  const ua = navigator.userAgent;
  const deviceType = /Mobi|Android|iPhone|iPad/i.test(ua)
    ? (/iPad|Tablet/i.test(ua) ? 'جهاز لوحي' : 'جوال')
    : 'كمبيوتر';

  let browser = 'أخرى';
  if (ua.includes('Edg')) browser = 'Edge';
  else if (ua.includes('Chrome')) browser = 'Chrome';
  else if (ua.includes('Safari')) browser = 'Safari';
  else if (ua.includes('Firefox')) browser = 'Firefox';

  // جلب الدولة والمدينة من واجهة خارجية مجانية سريعة
  let country = 'غير معروف';
  let city = 'غير معروف';
  try {
    const geoRes = await fetch('https://ipapi.co/json/');
    if (geoRes.ok) {
      const geo = await geoRes.json();
      country = geo.country_name || 'غير معروف';
      city = geo.city || 'غير معروف';
    }
  } catch (e) {
    // يستمر التسجيل حتى في حال حظر الطلب الجغرافي
  }

  // مصدر الزيارة
  let referrer = 'مباشر (Direct)';
  if (document.referrer) {
    try {
      const refUrl = new URL(document.referrer);
      if (refUrl.hostname !== location.hostname) {
        referrer = refUrl.hostname.replace('www.', '');
      }
    } catch (e) {}
  }

  // إرسال البيانات إلى Supabase
  try {
    await fetch(`${SUPABASE_URL}/rest/v1/page_views`, {
      method: 'POST',
      keepalive: true,
      headers: {
        'apikey': SUPABASE_ANON_KEY,
        'Authorization': `Bearer ${SUPABASE_ANON_KEY}`,
        'Content-Type': 'application/json',
        'Prefer': 'return=minimal'
      },
      body: JSON.stringify({
        page_path: location.pathname,
        referrer,
        country,
        city,
        device_type: deviceType,
        browser,
        session_id: sessionId
      })
    });
  } catch (err) {
    console.error('Analytics error:', err);
  }
})();
