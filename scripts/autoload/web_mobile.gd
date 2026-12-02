extends Node

## Autoload "WebMobile": khusus versi web di HP / tablet.
##  1. Layar "Putar HP kamu ke mode landscape" saat HP dipegang tegak (portrait).
##  2. Tap pertama di layar -> otomatis fullscreen + kunci landscape
##     (browser tidak mengizinkan fullscreen tanpa sentuhan pemain).
## Tidak melakukan apa-apa di desktop / editor / layar non-sentuh.
## Catatan: iPhone (Safari) tidak mendukung fullscreen web, jadi hanya layar putar yang aktif.

const JS: String = """
(function () {
  if (window.__mongMobileInit) { return; }
  window.__mongMobileInit = true;
  var touch = ('ontouchstart' in window) || (navigator.maxTouchPoints > 0);
  if (!touch) { return; }

  var css = document.createElement('style');
  css.textContent = [
    '#mong-rotate{position:fixed;left:0;top:0;right:0;bottom:0;z-index:2147483647;display:none;',
    'flex-direction:column;align-items:center;justify-content:center;background:#202858;color:#fff;',
    'font-family:Roboto,Arial,sans-serif;text-align:center;padding:24px;box-sizing:border-box;',
    'touch-action:none;-webkit-user-select:none;user-select:none;}',
    '#mong-rotate svg{margin-bottom:36px;}',
    '#mong-rotate .t{font-size:24px;font-weight:600;line-height:1.35;max-width:420px;}',
    '#mong-rotate .s{font-size:17px;font-weight:600;color:#FFD27F;margin-top:14px;}'
  ].join('');
  document.head.appendChild(css);

  var ov = document.createElement('div');
  ov.id = 'mong-rotate';
  ov.innerHTML =
    '<svg width="124" height="212" viewBox="0 0 124 212">' +
    '<rect x="5" y="5" width="114" height="202" rx="22" fill="#ffffff" stroke="#FFC857" stroke-width="10"/>' +
    '<rect x="17" y="17" width="90" height="150" rx="12" fill="#5AC8FA"/>' +
    '<text x="62" y="106" text-anchor="middle" font-size="38" font-weight="600" font-family="Arial,sans-serif" fill="#ffffff">Aa</text>' +
    '</svg>' +
    '<div class="t">Putar HP kamu ke mode landscape</div>' +
    '<div class="s">Biar kamu bisa mulai bermain</div>';
  document.body.appendChild(ov);

  function check() {
    ov.style.display = (window.innerHeight > window.innerWidth) ? 'flex' : 'none';
  }
  window.addEventListener('resize', check);
  window.addEventListener('orientationchange', check);
  setInterval(check, 500);
  check();

  var done = false;
  function lockLandscape() {
    try {
      if (screen.orientation && screen.orientation.lock) {
        screen.orientation.lock('landscape').catch(function () {});
      }
    } catch (e) {}
  }
  function goFullscreen() {
    if (done) { return; }
    var el = document.documentElement;
    var rq = el.requestFullscreen || el.webkitRequestFullscreen || el.msRequestFullscreen;
    if (!rq) { return; }
    try {
      var r = rq.call(el, { navigationUI: 'hide' });
      var ok = function () {
        done = true;
        lockLandscape();
        ['touchend', 'pointerup', 'click'].forEach(function (t) {
          document.removeEventListener(t, goFullscreen, true);
        });
      };
      if (r && r.then) { r.then(ok).catch(function () {}); } else { ok(); }
    } catch (e) {}
  }
  ['touchend', 'pointerup', 'click'].forEach(function (t) {
    document.addEventListener(t, goFullscreen, true);
  });
})();
"""


func _ready() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval(JS, true)
