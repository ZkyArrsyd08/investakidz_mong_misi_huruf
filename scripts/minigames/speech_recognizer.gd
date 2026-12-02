extends Node

## Pengenal suara + suara contoh untuk versi WEB, memakai Web Speech API bawaan browser
## (SpeechRecognition untuk suara -> teks, SpeechSynthesis untuk suara contoh).
## Dipanggil lewat JavaScriptBridge. Tidak ada API key, tidak ada plugin, dan rekaman
## TIDAK disimpan oleh game (audio ditangani browser; di Chrome, suara diproses layanan Google).
##
## Di luar web (editor / desktop) is_supported() = false, jadi pemanggil harus menyediakan jalan keluar.
##
## Pemakaian:
##   var sr := SpeechRecognizerScript.new(); add_child(sr)
##   sr.heard.connect(func(alts: Array) -> void: ...)   # alts = daftar kemungkinan teks (String)
##   sr.failed.connect(func(reason: String) -> void: ...)
##   sr.start_listening()
##
## Alasan failed: "unsupported", "denied" (izin mic ditolak), "no_mic", "network",
##                "service", "no_speech" (tidak ada suara terdengar), "aborted", "error".

signal listening_started
signal heard(alternatives: Array)
signal failed(reason: String)

const LANG: String = "id-ID"
const POLL_INTERVAL: float = 0.1
const MAX_LISTEN_SECONDS: float = 10.0 # batas rekam setelah mic benar-benar aktif

const JS_SETUP: String = """
(function(){
  if (window.__mongSR) { return; }
  var SR = window.SpeechRecognition || window.webkitSpeechRecognition;
  var o = { supported: !!SR, state: 'idle', alts: '', err: '', rec: null, speaking: false };
  o.start = function(lang){
    if (!SR) { o.state = 'error'; o.err = 'unsupported'; return; }
    try { if (o.rec) { o.rec.abort(); } } catch(e) {}
    o.alts = ''; o.err = ''; o.state = 'starting';
    var r = new SR(); o.rec = r;
    r.lang = lang; r.interimResults = false; r.continuous = false; r.maxAlternatives = 5;
    r.onstart = function(){ o.state = 'listening'; };
    r.onresult = function(ev){
      var out = [];
      var res = ev.results[ev.results.length - 1];
      for (var i = 0; i < res.length; i++) { out.push(res[i].transcript); }
      o.alts = JSON.stringify(out);
    };
    r.onerror = function(ev){ o.err = ev.error || 'unknown'; };
    r.onend = function(){
      if (o.alts !== '') { o.state = 'result'; }
      else if (o.err !== '') { o.state = 'error'; }
      else { o.state = 'error'; o.err = 'no-speech'; }
    };
    try { r.start(); } catch(e) { o.state = 'error'; o.err = 'start-failed'; }
  };
  o.stop = function(){ try { if (o.rec) { o.rec.stop(); } } catch(e) {} };
  o.abort = function(){ try { if (o.rec) { o.rec.abort(); } } catch(e) {} o.state = 'idle'; };
  o.speak = function(t, lang, rate){
    if (!('speechSynthesis' in window) || typeof SpeechSynthesisUtterance === 'undefined') { return 'unsupported'; }
    var status = 'unknown';
    try {
      var vs = window.speechSynthesis.getVoices();
      var v = null;
      if (vs && vs.length) {
        status = 'novoice';
        for (var i = 0; i < vs.length; i++) {
          var l = (vs[i].lang || '').toLowerCase().replace('_', '-');
          if (l === 'id-id' || l === 'id' || l.indexOf('id-') === 0) { v = vs[i]; status = 'ok'; break; }
        }
      }
      if (status === 'novoice') { return status; }
      window.speechSynthesis.cancel();
      var u = new SpeechSynthesisUtterance(t);
      u.lang = lang; u.rate = rate; u.pitch = 1.1;
      if (v) { u.voice = v; }
      u.onstart = function(){ o.speaking = true; };
      u.onend = function(){ o.speaking = false; };
      u.onerror = function(){ o.speaking = false; };
      o.speaking = true;
      window.speechSynthesis.speak(u);
    } catch(e) { o.speaking = false; return 'unsupported'; }
    return status;
  };
  o.stopSpeak = function(){ try { window.speechSynthesis.cancel(); } catch(e) {} o.speaking = false; };
  try { if ('speechSynthesis' in window) { window.speechSynthesis.getVoices(); } } catch(e) {}
  window.__mongSR = o;
})();
"""

var _ready_js: bool = false
var _listening: bool = false
var _last_state: String = "idle"
var _poll: float = 0.0
var _listen_time: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func is_web() -> bool:
	return OS.has_feature("web")


## Apakah browser ini punya SpeechRecognition (Chrome/Edge: ya; Firefox: tidak).
func is_supported() -> bool:
	if not is_web():
		return false
	_ensure_js()
	return bool(JavaScriptBridge.eval("window.__mongSR.supported", true))


func start_listening() -> void:
	if not is_supported():
		failed.emit("unsupported")
		return
	_listening = true
	_last_state = "starting"
	_listen_time = 0.0
	JavaScriptBridge.eval("window.__mongSR.start('%s')" % LANG, true)


## Hentikan rekaman lebih awal (hasil tetap diproses browser).
func stop_listening() -> void:
	if _listening and is_web():
		JavaScriptBridge.eval("window.__mongSR.stop()", true)


## Batalkan semua (dipanggil saat layar ditutup).
func abort_all() -> void:
	_listening = false
	if is_web() and _ready_js:
		JavaScriptBridge.eval("window.__mongSR.abort(); window.__mongSR.stopSpeak();", true)


## Ucapkan teks dengan suara browser (id-ID). Mengembalikan:
## "ok" / "unknown" (jalan), "novoice" (perangkat tidak punya suara Indonesia), "unsupported".
func speak(text: String) -> String:
	if not is_web():
		return "unsupported"
	_ensure_js()
	var res = JavaScriptBridge.eval("window.__mongSR.speak(%s, '%s', 0.7)" % [JSON.stringify(text), LANG], true)
	return str(res)


func is_speaking() -> bool:
	if not is_web() or not _ready_js:
		return false
	return bool(JavaScriptBridge.eval("window.__mongSR.speaking", true))


func stop_speaking() -> void:
	if is_web() and _ready_js:
		JavaScriptBridge.eval("window.__mongSR.stopSpeak()", true)


func _ensure_js() -> void:
	if _ready_js:
		return
	JavaScriptBridge.eval(JS_SETUP, true)
	_ready_js = true


func _process(delta: float) -> void:
	if not _listening:
		return
	_poll += delta
	if _poll < POLL_INTERVAL:
		return
	_poll = 0.0
	var st: String = str(JavaScriptBridge.eval("window.__mongSR.state", true))
	if st == "listening":
		_listen_time += POLL_INTERVAL
		if _listen_time > MAX_LISTEN_SECONDS:
			stop_listening()
	if st == _last_state:
		return
	_last_state = st
	match st:
		"listening":
			listening_started.emit()
		"result":
			_listening = false
			var raw: String = str(JavaScriptBridge.eval("window.__mongSR.alts", true))
			var parsed = JSON.parse_string(raw)
			var alts: Array = []
			if parsed is Array:
				for a in parsed:
					alts.append(str(a))
			heard.emit(alts)
		"error":
			_listening = false
			var err: String = str(JavaScriptBridge.eval("window.__mongSR.err", true))
			failed.emit(_map_error(err))


func _map_error(err: String) -> String:
	match err:
		"not-allowed", "service-not-allowed":
			return "denied"
		"audio-capture":
			return "no_mic"
		"network":
			return "network"
		"no-speech":
			return "no_speech"
		"aborted":
			return "aborted"
		"language-not-supported", "bad-grammar":
			return "service"
		"unsupported":
			return "unsupported"
	return "error"


# ---------------------------------------------------------------------------
# Pencocokan jawaban (longgar, supaya suara anak kecil tetap diterima)
# ---------------------------------------------------------------------------

## true kalau salah satu kemungkinan teks mengandung kata `target`
## (selisih paling banyak 1 huruf, mis. "hutang", "utan", "hu tan", "hutam" tetap diterima).
static func matches(target: String, alternatives: Array) -> bool:
	var t: String = target.to_lower()
	for alt in alternatives:
		var n: String = _normalize(str(alt))
		if n == "":
			continue
		var joined: String = n.replace(" ", "")
		if joined.length() <= t.length() + 1 and _lev(joined, t) <= 1:
			return true
		for tok in n.split(" ", false):
			if _lev(tok, t) <= 1:
				return true
	return false


static func _normalize(s: String) -> String:
	var out: String = ""
	for ch in s.to_lower():
		if (ch >= "a" and ch <= "z") or ch == " ":
			out += ch
		else:
			out += " "
	return out.strip_edges()


static func _lev(a: String, b: String) -> int:
	var la: int = a.length()
	var lb: int = b.length()
	if la == 0:
		return lb
	if lb == 0:
		return la
	var prev := PackedInt32Array()
	prev.resize(lb + 1)
	for j in range(lb + 1):
		prev[j] = j
	for i in range(1, la + 1):
		var cur := PackedInt32Array()
		cur.resize(lb + 1)
		cur[0] = i
		for j in range(1, lb + 1):
			var cost: int = 0 if a[i - 1] == b[j - 1] else 1
			cur[j] = mini(mini(cur[j - 1] + 1, prev[j] + 1), prev[j - 1] + cost)
		prev = cur
	return prev[lb]
