extends CanvasLayer

## Layar LATIHAN PENGUCAPAN KATA (muncul setelah kata berhasil disusun).
## Isi: kata besar, tombol speaker (contoh suara), tombol mikrofon (rekam + kenali suara id-ID),
## indikator mikrofon aktif, area feedback. Salah = boleh coba lagi tanpa hukuman.
## Sinyal finished(success): true = berhasil diucapkan (atau dilewati lewat tombol Lewati,
## yang HANYA muncul kalau mikrofon/layanan suara tidak bisa dipakai, supaya pemain tidak macet).
##
## Pemakaian (lihat level_1.gd):
##   var p = SpeechPracticeScript.new(); add_child(p); await p.finished; p.queue_free()

signal finished(success: bool)

const UIStyle = preload("res://scripts/ui/ui_style.gd")
const SpeechRecognizerScript = preload("res://scripts/minigames/speech_recognizer.gd")
const TEX_SILUET: Texture2D = preload("res://assets/ui/dialog/siluet.png")
const TEX_MONG: Texture2D = preload("res://assets/levels/level_1/player/mong.png")
const TEX_MONG_JUMP: Texture2D = preload("res://assets/levels/level_1/player/mong_jump.png")
const SFX_WIN: AudioStream = preload("res://assets/audio/sfx/sfx_win.wav")
const SFX_WRONG: AudioStream = preload("res://assets/audio/sfx/sfx_wrong.wav")
const CARD_TEX: Texture2D = preload("res://assets/ui/speech/speech_card.png")
const CARD_SIZE: Vector2 = Vector2(1672.0, 941.0) # ukuran asli gambar kartu (piksel)
const VIEW_W: float = 1280.0
const VIEW_H: float = 720.0

# Area elemen di dalam gambar kartu (koordinat piksel gambar asli)
const RECT_WORD: Rect2 = Rect2(330.0, 268.0, 1012.0, 88.0)       # kata target, di bawah "Ayo, ucapkan kata"
const RECT_SPEAKER: Rect2 = Rect2(545.0, 367.0, 260.0, 260.0)    # lingkaran biru (dengar contoh)
const RECT_MIC: Rect2 = Rect2(865.0, 367.0, 260.0, 260.0)        # lingkaran hijau (mikrofon)
const RECT_STATUS: Rect2 = Rect2(435.0, 632.0, 800.0, 70.0)      # kapsul kecil di bawah tombol
const RECT_FEEDBACK: Rect2 = Rect2(300.0, 748.0, 1072.0, 90.0)   # bilah bawah (feedback)

## Opsional: kalau file ini ada, tombol speaker memutar rekaman ini (suara manusia)
## dan BUKAN suara bawaan browser. Cukup taruh file-nya, tanpa ubah kode.
const EXAMPLE_AUDIO_PATH: String = "res://assets/audio/contoh_hutan.mp3"

## Tampilkan "Terdengar: ..." kecil di bawah feedback (berguna saat uji coba; ubah ke false untuk anak).
const SHOW_HEARD_TEXT: bool = true

const COL_GOOD: Color = Color(0.13, 0.5, 0.12)
const COL_WARN: Color = Color(0.78, 0.38, 0.05)
const COL_INFO: Color = Color(0.35, 0.13, 0.04)

enum State { IDLE, LISTENING, DONE }

var WORD: String = "HUTAN"

var _root: Control
var _word_panel: Control
var _lbl_feedback: Label
var _lbl_heard: Label
var _lbl_status: Label
var _btn_speaker: HotSpot
var _btn_mic: HotSpot
var _btn_skip: Button
var _card_origin: Vector2
var _card_scale: float = 1.0
var _sr: Node
var _state: State = State.IDLE
var _speaking: bool = false
var _speak_time: float = 0.0
var _example_player: AudioStreamPlayer
var _music_bus_db: float = 0.0
var _music_ducked: bool = false
var _finished: bool = false
var _dots_t: float = 0.0


## Ganti kata target. Panggil SEBELUM add_child().
func configure(cfg: Dictionary) -> void:
	WORD = cfg.get("word", WORD)


## Area klik transparan di atas lingkaran speaker / mikrofon yang sudah ada di gambar kartu.
## Saat aktif, lingkaran berdenyut (merah = merekam, hijau = contoh suara).
class HotSpot extends Control:
	signal pressed

	var kind: String = "mic"
	var active: bool = false
	var enabled: bool = true
	var _t: float = 0.0

	func _init() -> void:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func set_enabled(v: bool) -> void:
		enabled = v
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if v else Control.CURSOR_ARROW
		queue_redraw()

	func set_active(v: bool) -> void:
		active = v
		_t = 0.0
		queue_redraw()

	func _process(delta: float) -> void:
		if active:
			_t += delta
			queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if enabled:
				pressed.emit()
			accept_event()

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.5 - 6.0
		if active:
			var col: Color = Color(0.95, 0.25, 0.2) if kind == "mic" else Color(0.4, 0.8, 0.3)
			for k in 2:
				var ph: float = fmod(_t + float(k) * 0.5, 1.0)
				draw_arc(c, r + ph * 18.0, 0.0, TAU, 48, Color(col.r, col.g, col.b, 0.6 * (1.0 - ph)), 6.0, true)
		if not enabled:
			draw_circle(c, r, Color(0.45, 0.4, 0.35, 0.35))


func _ready() -> void:
	layer = 6
	_sr = SpeechRecognizerScript.new()
	add_child(_sr)
	_sr.listening_started.connect(_on_listening_started)
	_sr.heard.connect(_on_heard)
	_sr.failed.connect(_on_failed)
	_example_player = AudioStreamPlayer.new()
	add_child(_example_player)
	_example_player.finished.connect(_on_example_done)
	_build()
	_duck_music(true)
	_root.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 1.0, 0.25)
	# Browser / perangkat tanpa pengenal suara: beri tahu sejak awal (+ jalan keluar)
	if not _sr.is_supported():
		_btn_mic.set_enabled(false)
		_show_skip()
		if _sr.is_web():
			_set_feedback("Browser ini belum mendukung pengenalan suara. Gunakan Google Chrome ya!", COL_WARN)
		else:
			_set_feedback("Pengenalan suara hanya jalan di versi web (browser). Tekan Lewati untuk lanjut.", COL_WARN)
		_lbl_status.text = "Mikrofon tidak tersedia"


func _exit_tree() -> void:
	_duck_music(false)
	if _sr != null and is_instance_valid(_sr):
		_sr.abort_all()


func _process(delta: float) -> void:
	# Menunggu suara contoh (TTS browser) selesai
	if _speaking and not _example_player.playing:
		_speak_time += delta
		if _speak_time > 0.4 and not _sr.is_speaking():
			_end_speaking()
		elif _speak_time > 6.0:
			_end_speaking()
	# Titik animasi "Mendengarkan..."
	if _state == State.LISTENING and _lbl_status.text.begins_with("Mendengarkan"):
		_dots_t += delta
		_lbl_status.text = "Mendengarkan" + ".".repeat(1 + int(_dots_t * 2.5) % 3)


# ---------------------------------------------------------------------------
# Susunan UI
# ---------------------------------------------------------------------------

func _img(r: Rect2) -> Rect2:
	return Rect2(_card_origin + r.position * _card_scale, r.size * _card_scale)


func _build() -> void:
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.62)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Lapisan gelap melebar ke kiri-kanan: layer ini digeser ke tengah oleh ViewFit di layar lebar (HP),
	# supaya tidak ada strip terang di pinggir layar.
	dim.offset_left = -4000.0
	dim.offset_right = 4000.0

	# Kartu: skala agar muat di layar, di tengah (sedikit ke atas supaya ada ruang untuk keterangan)
	_card_scale = minf(VIEW_W * 0.9 / CARD_SIZE.x, (VIEW_H - 70.0) / CARD_SIZE.y)
	var card_size: Vector2 = CARD_SIZE * _card_scale
	_card_origin = Vector2((VIEW_W - card_size.x) * 0.5, (VIEW_H - card_size.y) * 0.5 - 18.0)
	var card := TextureRect.new()
	card.texture = CARD_TEX
	card.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	card.stretch_mode = TextureRect.STRETCH_SCALE
	card.position = _card_origin
	card.size = card_size
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(card)

	# Kata target, di bawah tulisan "Ayo, ucapkan kata"
	var wr: Rect2 = _img(RECT_WORD)
	_word_panel = Control.new()
	_word_panel.position = wr.position
	_word_panel.size = wr.size
	_word_panel.pivot_offset = wr.size * 0.5
	_word_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_word_panel)
	var lw := Label.new()
	lw.text = WORD
	lw.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lw.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UIStyle.style_outline_label(lw, 60, Color(0.95, 0.55, 0.12))
	lw.add_theme_constant_override("outline_size", 10)
	lw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_word_panel.add_child(lw)
	lw.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Tombol speaker & mikrofon (di atas lingkaran yang sudah ada di kartu)
	var sp: Rect2 = _img(RECT_SPEAKER)
	_btn_speaker = HotSpot.new()
	_btn_speaker.kind = "speaker"
	_btn_speaker.position = sp.position
	_btn_speaker.size = sp.size
	_btn_speaker.pressed.connect(_on_speaker_pressed)
	_root.add_child(_btn_speaker)

	var mc: Rect2 = _img(RECT_MIC)
	_btn_mic = HotSpot.new()
	_btn_mic.kind = "mic"
	_btn_mic.position = mc.position
	_btn_mic.size = mc.size
	_btn_mic.pressed.connect(_on_mic_pressed)
	_root.add_child(_btn_mic)

	# Keterangan kecil di kapsul (status)
	var stt: Rect2 = _img(RECT_STATUS)
	_lbl_status = Label.new()
	_lbl_status.text = "Dengar contoh   •   Tekan mikrofon, lalu bicara"
	_lbl_status.position = stt.position
	_lbl_status.size = stt.size
	_lbl_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_status.add_theme_font_size_override("font_size", 22)
	_lbl_status.add_theme_color_override("font_color", UIStyle.BROWN)
	_lbl_status.clip_text = false
	_lbl_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_lbl_status)

	# Bilah bawah: feedback
	var fbr: Rect2 = _img(RECT_FEEDBACK)
	_lbl_feedback = Label.new()
	_lbl_feedback.position = fbr.position
	_lbl_feedback.size = fbr.size
	_lbl_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_feedback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_feedback.add_theme_font_size_override("font_size", 26)
	_lbl_feedback.add_theme_color_override("font_color", COL_INFO)
	_lbl_feedback.text = "Dengarkan contohnya dulu, lalu tekan mikrofon!"
	_lbl_feedback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_lbl_feedback)

	# Hasil "Terdengar: ..." di bawah kartu (saat uji coba)
	_lbl_heard = Label.new()
	_lbl_heard.position = Vector2(VIEW_W * 0.5 - 400.0, _card_origin.y + card_size.y + 4.0)
	_lbl_heard.size = Vector2(800.0, 24.0)
	_lbl_heard.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_heard.add_theme_font_size_override("font_size", 18)
	_lbl_heard.add_theme_color_override("font_color", Color(0.95, 0.9, 0.8))
	_lbl_heard.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_lbl_heard)

	# Tombol Lewati (hanya muncul kalau mikrofon / layanan suara tidak bisa dipakai)
	_btn_skip = Button.new()
	_btn_skip.text = "Lewati"
	_btn_skip.position = Vector2(VIEW_W - 150.0 - 24.0, 20.0)
	_btn_skip.size = Vector2(150.0, 52.0)
	UIStyle.style_button(_btn_skip, 22)
	_btn_skip.visible = false
	_btn_skip.pressed.connect(_on_skip_pressed)
	_root.add_child(_btn_skip)

# ---------------------------------------------------------------------------
# Interaksi
# ---------------------------------------------------------------------------

func _on_speaker_pressed() -> void:
	if _state != State.IDLE or _speaking:
		return
	_speaking = true
	_speak_time = 0.0
	_btn_speaker.set_active(true)
	_btn_mic.set_enabled(false) # supaya suara contoh tidak terekam mikrofon
	_set_feedback("Dengarkan baik-baik: %s" % WORD, COL_INFO)
	if ResourceLoader.exists(EXAMPLE_AUDIO_PATH):
		_example_player.stream = load(EXAMPLE_AUDIO_PATH)
		_example_player.play()
		return
	var status: String = _sr.speak(WORD.to_lower())
	if status == "novoice":
		_end_speaking()
		_set_feedback("Suara contoh belum tersedia di perangkat ini. Coba ucapkan saja langsung ya!", COL_WARN)
	elif status == "unsupported":
		_end_speaking()
		var msg: String = "Suara contoh belum tersedia di browser ini." if _sr.is_web() else "Suara contoh hanya tersedia di versi web (browser)."
		_set_feedback(msg, COL_WARN)


func _on_example_done() -> void:
	_end_speaking()


func _end_speaking() -> void:
	_speaking = false
	_btn_speaker.set_active(false)
	if _state == State.IDLE and (_sr.is_supported()):
		_btn_mic.set_enabled(true)
	if _lbl_feedback.text.begins_with("Dengarkan baik-baik"):
		_set_feedback("Sekarang tekan mikrofon, lalu ucapkan %s!" % WORD, COL_INFO)


func _on_mic_pressed() -> void:
	if _state == State.LISTENING:
		_sr.stop_listening() # selesai bicara lebih cepat
		return
	if _state != State.IDLE or _speaking:
		return
	_state = State.LISTENING
	_dots_t = 0.0
	_btn_mic.set_active(true)
	_btn_speaker.set_enabled(false)
	_lbl_heard.text = ""
	_lbl_status.text = "Izinkan mikrofon jika browser bertanya..."
	_set_feedback("Aku mendengarkan... ucapkan %s dengan jelas!" % WORD, COL_INFO)
	_sr.start_listening()


func _on_listening_started() -> void:
	if _state == State.LISTENING:
		_lbl_status.text = "Mendengarkan..."
		Fx.sfx("mic_on")


func _on_heard(alts: Array) -> void:
	if _state != State.LISTENING:
		return
	_stop_listening_ui()
	if SHOW_HEARD_TEXT and alts.size() > 0:
		_lbl_heard.text = "Terdengar: " + " / ".join(PackedStringArray(alts.slice(0, 3)))
	if SpeechRecognizerScript.matches(WORD, alts):
		_success()
	else:
		_wrong()


func _on_failed(reason: String) -> void:
	if _state != State.LISTENING:
		return
	_stop_listening_ui()
	match reason:
		"no_speech":
			_set_feedback("Aku belum mendengar suaramu. Tekan mikrofon, lalu ucapkan %s lebih keras ya!" % WORD, COL_WARN)
		"denied":
			_set_feedback("Izin mikrofon ditolak. Izinkan mikrofon lewat ikon di sebelah alamat web, lalu coba lagi.", COL_WARN)
			_show_skip()
		"no_mic":
			_set_feedback("Mikrofon tidak ditemukan. Sambungkan mikrofon, lalu coba lagi.", COL_WARN)
			_show_skip()
		"network", "service":
			_set_feedback("Layanan suara tidak bisa dihubungi. Periksa internetnya, lalu coba lagi.", COL_WARN)
			_show_skip()
		"unsupported":
			_set_feedback("Browser ini belum mendukung pengenalan suara. Gunakan Google Chrome ya!", COL_WARN)
			_btn_mic.set_enabled(false)
			_show_skip()
		_:
			_set_feedback("Ups, tadi kurang pas. Yuk, coba lagi!", COL_WARN)


func _stop_listening_ui() -> void:
	if _state == State.LISTENING:
		Fx.sfx("mic_off")
	_state = State.IDLE
	_btn_mic.set_active(false)
	_btn_speaker.set_enabled(true)
	_lbl_status.text = "Tekan mikrofon, lalu bicara"


func _wrong() -> void:
	# Tanpa hukuman: tidak ada pengurangan nyawa, boleh coba lagi / dengar contoh lagi
	_set_feedback("Hampir benar! Yuk, coba ucapkan sekali lagi!", COL_WARN)
	_play_sfx(SFX_WRONG)
	var tw := create_tween()
	tw.tween_property(_word_panel, "rotation", 0.04, 0.05)
	tw.tween_property(_word_panel, "rotation", -0.04, 0.08)
	tw.tween_property(_word_panel, "rotation", 0.0, 0.05)


func _success() -> void:
	_state = State.DONE
	_btn_mic.set_enabled(false)
	_btn_speaker.set_enabled(false)
	_btn_skip.visible = false
	_lbl_status.text = ""
	_set_feedback("HEBAT SEKALI! Kamu berhasil mengucapkan kata %s!" % WORD, COL_GOOD)
	_play_sfx(SFX_WIN)
	Fx.confetti(self)
	Fx.sfx("sparkle")
	_spawn_sparkles(_word_panel.position + _word_panel.size * 0.5)

	# Kata target membesar sebentar
	var tw := create_tween()
	tw.tween_property(_word_panel, "scale", Vector2(1.18, 1.18), 0.18).set_trans(Tween.TRANS_BACK)
	tw.tween_property(_word_panel, "scale", Vector2.ONE, 0.18)

	await get_tree().create_timer(2.6).timeout
	_finish(true)


func _on_skip_pressed() -> void:
	if _state == State.DONE:
		return
	_sr.abort_all()
	_finish(true)


func _show_skip() -> void:
	_btn_skip.visible = true


func _finish(success: bool) -> void:
	if _finished:
		return
	_finished = true
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.25)
	await tw.finished
	finished.emit(success)


# ---------------------------------------------------------------------------
# Helper
# ---------------------------------------------------------------------------

func _set_feedback(text: String, color: Color) -> void:
	_lbl_feedback.text = text
	_lbl_feedback.add_theme_color_override("font_color", color)


func _play_sfx(stream: AudioStream) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


## Musik latar diredam selama layar ini terbuka supaya tidak ikut terekam mikrofon.
## (Hanya mengubah volume bus sementara; pengaturan volume pemain tidak disentuh.)
func _duck_music(on: bool) -> void:
	var idx: int = AudioServer.get_bus_index(&"Music")
	if idx < 0:
		return
	if on and not _music_ducked:
		_music_bus_db = AudioServer.get_bus_volume_db(idx)
		AudioServer.set_bus_volume_db(idx, -60.0)
		_music_ducked = true
	elif not on and _music_ducked:
		AudioServer.set_bus_volume_db(idx, _music_bus_db)
		_music_ducked = false


func _spawn_sparkles(pos: Vector2) -> void:
	var p := CPUParticles2D.new()
	p.position = pos
	p.amount = 50
	p.lifetime = 1.2
	p.one_shot = true
	p.explosiveness = 0.95
	p.direction = Vector2(0.0, -1.0)
	p.spread = 180.0
	p.initial_velocity_min = 160.0
	p.initial_velocity_max = 380.0
	p.gravity = Vector2(0.0, 420.0)
	p.scale_amount_min = 5.0
	p.scale_amount_max = 10.0
	p.color = Color(1.0, 0.88, 0.25)
	p.emitting = true
	_root.add_child(p)
	get_tree().create_timer(2.5).timeout.connect(p.queue_free)
