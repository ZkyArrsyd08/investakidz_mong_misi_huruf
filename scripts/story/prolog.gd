extends Control

## Prolog visual novel "MONG: MISI HURUF".
## Alur: layar hitam -> fade in Scene 1 -> dialog (typing) -> Scene 2 -> Scene 3 (guncang) ->
## flash putih -> Scene 4 -> Scene 5 (sosok misterius) -> siluet hilang (kembali ke Scene 4) ->
## fade out -> Daftar Level.
##
## Semua UI dibuat lewat kode. Untuk menambah / mengubah dialog cukup edit konstanta SCENES.
## Input lanjut: klik / tap di layar, Spasi, Enter, atau E. Tombol "Lewati" ada di kanan atas.

const UIStyle = preload("res://scripts/ui/ui_style.gd")

const LEVEL_SCENE: String = "res://scenes/ui/level_select.tscn" # setelah prolog -> Daftar Level
const SFX_BLIP: AudioStream = preload("res://assets/audio/sfx/sfx_dialog.wav")
const SFX_FLASH: AudioStream = preload("res://assets/audio/sfx/sfx_unlock.wav")

const IMG_BOX: String = "res://assets/ui/dialog/dialog_banner.png" # banner kayu daun (baru)
const IMG_PLATE_MONG: String = "res://assets/ui/dialog/prolog_name_mong.png"
const IMG_PLATE_MYSTERY: String = "res://assets/ui/dialog/prolog_name_misterius.png"
const IMG_ARROW: String = "res://assets/ui/dialog/prolog_next_arrow.png"

const SPEAKER_MONG: String = "MONG"
const SPEAKER_MYSTERY: String = "SOSOK MISTERIUS"

## exit: "crossfade" = ganti gambar halus | "flash" = flash putih | "outro" = adegan siluet menghilang
const SCENES: Array[Dictionary] = [
	{
		"image": "res://assets/story/prolog/scene_1.png", # Mong di rumah
		"exit": "crossfade",
		"lines": [
			["MONG", "Hmm... enaknya membaca buku sambil bersantai!"],
			["MONG", "Hari ini sepertinya akan menjadi hari yang menyenangkan."],
		],
	},
	{
		"image": "res://assets/story/prolog/scene_2.png", # portal muncul
		"exit": "crossfade",
		"lines": [
			["MONG", "Eh? Apa itu?!"],
			["MONG", "Kenapa karpetku berubah menjadi seperti itu?"],
			["MONG", "Portal?! Dari mana datangnya?"],
		],
	},
	{
		"image": "res://assets/story/prolog/scene_3.png", # Mong tersedot portal
		"exit": "flash",
		"lines": [
			["MONG", "AAAA! Toloooong!"],
			["MONG", "Aku tidak bisa menahannya!"],
			["MONG", "WOAAAAAH!"],
		],
	},
	{
		"image": "res://assets/story/prolog/scene_4.png", # hutan (sudut pandang Mong)
		"exit": "crossfade",
		"lines": [
			["MONG", "Aduh... kepalaku pusing..."],
			["MONG", "Di mana aku sekarang?"],
			["MONG", "Tempat apa ini? Aku belum pernah melihat hutan seperti ini!"],
			["MONG", "Bagaimana caranya aku bisa kembali ke rumah?"],
		],
	},
	{
		"image": "res://assets/story/prolog/scene_5.png", # sosok misterius
		"exit": "outro",
		"lines": [
			["SOSOK MISTERIUS", "Jangan takut, Mong."],
			["MONG", "Hah?! Siapa kamu?!"],
			["SOSOK MISTERIUS", "Kamu sekarang berada di dunia yang berbeda."],
			["MONG", "Apa?! Bagaimana aku bisa kembali ke rumahku?"],
			["SOSOK MISTERIUS", "Untuk kembali ke duniamu, kamu harus menyelesaikan seluruh rintangan di empat wilayah ini."],
			["MONG", "Empat wilayah?"],
			["SOSOK MISTERIUS", "Benar. Setiap wilayah memiliki tantangan yang harus kamu selesaikan."],
			["SOSOK MISTERIUS", "Jika berhasil melewati semuanya, jalan menuju duniamu akan terbuka."],
			["MONG", "Baiklah! Aku akan menyelesaikan semuanya agar bisa pulang!"],
		],
	},
]

const OUTRO_BG_INDEX: int = 3 # setelah dialog terakhir: kembali ke hutan Scene 4 (tanpa siluet)
const SHAKE_SCENE_INDEX: int = 2 # Scene 3 (Mong tersedot) -> layar bergetar

# Tata letak (layar 1280x720)
var VIEW_W: float = 1280.0 # diisi ulang dari lebar layar saat _ready
var VIEW_H: float = 720.0
const BOX_TEX: Vector2 = Vector2(2102.0, 368.0)
const BOX_SCALE: float = 0.6
# Area krem (tempat teks) di dalam gambar banner, dalam piksel gambar
const CREAM_X0: float = 149.0
const CREAM_X1: float = 1954.0
const CREAM_Y0: float = 160.0
const CREAM_Y1: float = 325.0
const FRAME_X0: float = 104.0 # bingkai di dalam gambar banner
const FRAME_Y0: float = 125.0
const FRAME_Y1: float = 368.0
const FRAME_W: float = 1895.0
const PLATE_SCALE: float = 0.62

const TYPE_CPS: float = 42.0 # karakter per detik
const BLIP_EVERY: int = 3 # bunyi "blip" tiap N karakter
const INPUT_LOCK_MS: int = 220 # jeda anti-lewat-tidak-sengaja

signal next_requested

var _scene_tex: Array[Texture2D] = []
var _tex_plate_mong: Texture2D
var _tex_plate_mystery: Texture2D

var _bg_holder: Control
var _bg_back: TextureRect
var _bg_front: TextureRect
var _catcher: Control
var _dlg: Control
var _plate: TextureRect
var _name_lbl: Label
var _text_lbl: Label
var _arrow: TextureRect
var _arrow_base_x: float = 0.0
var _arrow_tw: Tween
var _skip_btn: Button
var _black: ColorRect
var _white: ColorRect
var _blip: AudioStreamPlayer
var _fx: AudioStreamPlayer
var _shake_tw: Tween

var _typing: bool = false
var _type_pos: float = 0.0
var _total_chars: int = 0
var _lock_until_ms: int = 0
var _busy: bool = true
var _skipping: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for sc in SCENES:
		_scene_tex.append(load(sc["image"]) as Texture2D)
	_tex_plate_mong = load(IMG_PLATE_MONG) as Texture2D
	_tex_plate_mystery = load(IMG_PLATE_MYSTERY) as Texture2D
	var _vs: Vector2 = get_viewport_rect().size
	VIEW_W = _vs.x
	VIEW_H = _vs.y
	_build_ui()
	_bgm = Fx.make_bgm(self, "bgm_prolog", -9.0, 2.0)
	var amb: Node = Fx.ambient(self, "mystic", false, false)
	move_child(amb, _bg_holder.get_index() + 1) # di atas latar, di bawah kotak dialog
	_start_kenburns()
	_run()


var _bgm: AudioStreamPlayer
var _kb_tw: Tween


## Gerak kamera pelan (zoom + geser) supaya gambar diam terasa hidup.
func _start_kenburns() -> void:
	if _kb_tw != null and _kb_tw.is_valid():
		_kb_tw.kill()
	_bg_holder.scale = Vector2(1.02, 1.02)
	_kb_tw = create_tween().set_loops()
	_kb_tw.set_parallel(true)
	_kb_tw.tween_property(_bg_holder, "scale", Vector2(1.08, 1.08), 9.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_kb_tw.tween_property(_bg_holder, "position", Vector2(-14.0, -6.0), 9.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_kb_tw.chain().set_parallel(true)
	_kb_tw.tween_property(_bg_holder, "scale", Vector2(1.02, 1.02), 9.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_kb_tw.tween_property(_bg_holder, "position", Vector2(10.0, 4.0), 9.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


# ---------------------------------------------------------------------------
# Tampilan
# ---------------------------------------------------------------------------

func _build_ui() -> void:
	# Latar (dua lapis supaya bisa crossfade)
	_bg_holder = Control.new()
	_bg_holder.size = Vector2(VIEW_W, VIEW_H)
	_bg_holder.pivot_offset = Vector2(VIEW_W, VIEW_H) * 0.5
	_bg_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg_holder)
	_bg_back = _make_bg()
	_bg_back.texture = _scene_tex[0]
	_bg_front = _make_bg()
	_bg_front.modulate.a = 0.0

	# Penangkap klik (lanjut dialog)
	_catcher = Control.new()
	_catcher.size = Vector2(VIEW_W, VIEW_H)
	_catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	_catcher.gui_input.connect(_on_catcher_input)
	add_child(_catcher)

	# Kotak dialog
	var s: float = BOX_SCALE
	var box_size: Vector2 = BOX_TEX * s
	var box_pos := Vector2((VIEW_W - box_size.x) * 0.5, VIEW_H - 12.0 - FRAME_Y1 * s)
	var frame_left: float = box_pos.x + FRAME_X0 * s
	var frame_top: float = box_pos.y + FRAME_Y0 * s
	var frame_w: float = FRAME_W * s
	var frame_h: float = (FRAME_Y1 - FRAME_Y0) * s

	_dlg = Control.new()
	_dlg.size = Vector2(VIEW_W, VIEW_H)
	_dlg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dlg.modulate.a = 0.0
	add_child(_dlg)

	var box := TextureRect.new()
	box.texture = load(IMG_BOX) as Texture2D
	box.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	box.stretch_mode = TextureRect.STRETCH_SCALE
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.position = box_pos
	box.size = box_size
	_dlg.add_child(box)

	_plate = TextureRect.new()
	_plate.texture = _tex_plate_mong
	_plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_plate.stretch_mode = TextureRect.STRETCH_SCALE
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.size = Vector2(520.0, 128.0) * PLATE_SCALE
	_plate.position = Vector2(frame_left + 120.0, frame_top - _plate.size.y * 0.5 - 22.0)
	_dlg.add_child(_plate)

	_name_lbl = Label.new()
	_name_lbl.position = _plate.position + Vector2(0.0, -4.0)
	_name_lbl.size = _plate.size
	_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIStyle.style_outline_label(_name_lbl, 22)
	_name_lbl.add_theme_constant_override("outline_size", 6)
	_dlg.add_child(_name_lbl)

	_text_lbl = Label.new()
	var cream_l: float = box_pos.x + CREAM_X0 * s
	var cream_r: float = box_pos.x + CREAM_X1 * s
	var cream_t: float = box_pos.y + CREAM_Y0 * s
	var cream_b: float = box_pos.y + CREAM_Y1 * s
	_text_lbl.position = Vector2(cream_l + 26.0, cream_t + 2.0)
	_text_lbl.size = Vector2(cream_r - cream_l - 52.0 - 56.0, cream_b - cream_t - 4.0)
	_text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_text_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text_lbl.add_theme_font_size_override("font_size", 28)
	_text_lbl.add_theme_color_override("font_color", UIStyle.BROWN)
	_dlg.add_child(_text_lbl)

	_arrow = TextureRect.new()
	_arrow.texture = load(IMG_ARROW) as Texture2D
	_arrow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_arrow.stretch_mode = TextureRect.STRETCH_SCALE
	_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrow.size = Vector2(46.0, 46.0)
	_arrow_base_x = cream_r - 18.0 - 46.0
	_arrow.position = Vector2(_arrow_base_x, cream_b - 46.0 - 4.0)
	_arrow.visible = false
	_dlg.add_child(_arrow)

	# Tombol Lewati
	_skip_btn = Button.new()
	_skip_btn.text = "Lewati"
	_skip_btn.position = Vector2(VIEW_W - 150.0 - 24.0, 20.0)
	_skip_btn.size = Vector2(150.0, 52.0)
	UIStyle.style_button(_skip_btn, 22)
	_skip_btn.modulate.a = 0.85
	_skip_btn.pressed.connect(_on_skip_pressed)
	add_child(_skip_btn)

	# Overlay transisi
	_white = ColorRect.new()
	_white.color = Color.WHITE
	_white.size = Vector2(VIEW_W, VIEW_H)
	_white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_white.modulate.a = 0.0
	add_child(_white)

	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.size = Vector2(VIEW_W, VIEW_H)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_black.modulate.a = 1.0
	add_child(_black)

	# Suara
	_blip = AudioStreamPlayer.new()
	_blip.stream = SFX_BLIP
	_blip.volume_db = -8.0
	add_child(_blip)
	_fx = AudioStreamPlayer.new()
	add_child(_fx)


func _make_bg() -> TextureRect:
	var t := TextureRect.new()
	t.size = Vector2(VIEW_W, VIEW_H)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED # penuh layar tanpa mengubah proporsi
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_holder.add_child(t)
	return t


# ---------------------------------------------------------------------------
# Alur utama
# ---------------------------------------------------------------------------

func _run() -> void:
	await get_tree().create_timer(0.3).timeout
	await _fade_node(_black, 0.0, 0.9) # fade in dari hitam ke Scene 1

	for i in SCENES.size():
		if _skipping:
			break
		if i == SHAKE_SCENE_INDEX:
			_start_shake()
		await _play_scene_lines(SCENES[i]["lines"])
		if _skipping:
			break
		await _fade_node(_dlg, 0.0, 0.25)
		match String(SCENES[i]["exit"]):
			"crossfade":
				await _crossfade_to(i + 1)
			"flash":
				await _flash_to(i + 1)
			"outro":
				await _outro()

	await _fade_node(_black, 1.0, 0.5 if _skipping else 0.9)
	_finish()


func _play_scene_lines(lines: Array) -> void:
	var first: bool = true
	for line in lines:
		if _skipping:
			return
		if first:
			_set_speaker(String(line[0]))
			_text_lbl.text = ""
			await _fade_node(_dlg, 1.0, 0.25)
			first = false
		_busy = false
		_show_line(String(line[0]), String(line[1]))
		await next_requested
	_busy = true


## Siluet menghilang: kembali ke latar Scene 4 (tanpa siluet), tahan sebentar tanpa dialog.
func _outro() -> void:
	await _crossfade_to(OUTRO_BG_INDEX)
	await get_tree().create_timer(1.8).timeout


func _finish() -> void:
	_stop_shake()
	if _kb_tw != null and _kb_tw.is_valid():
		_kb_tw.kill()
	Fx.fade_out(_bgm, 0.5)
	GameState.prologue_seen = true
	GameState.fade_in_pending = true
	get_tree().change_scene_to_file(LEVEL_SCENE)


# ---------------------------------------------------------------------------
# Dialog & typing
# ---------------------------------------------------------------------------

func _set_speaker(speaker: String) -> void:
	_name_lbl.text = speaker
	if speaker == SPEAKER_MONG:
		_plate.texture = _tex_plate_mong
		_name_lbl.add_theme_color_override("font_outline_color", Color(0.25, 0.09, 0.02))
	else:
		_plate.texture = _tex_plate_mystery
		_name_lbl.add_theme_color_override("font_outline_color", Color(0.14, 0.05, 0.25))


func _show_line(speaker: String, text: String) -> void:
	_set_speaker(speaker)
	_text_lbl.text = text
	_text_lbl.visible_characters = 0
	_total_chars = text.length()
	_type_pos = 0.0
	_typing = true
	_show_arrow(false)
	_lock_until_ms = Time.get_ticks_msec() + INPUT_LOCK_MS


func _process(delta: float) -> void:
	if not _typing:
		return
	_type_pos += delta * TYPE_CPS
	var n: int = mini(int(_type_pos), _total_chars)
	if n != _text_lbl.visible_characters:
		_text_lbl.visible_characters = n
		if n > 0 and n % BLIP_EVERY == 0 and _text_lbl.text[n - 1] != " ":
			_blip.play()
	if n >= _total_chars:
		_finish_typing()


func _finish_typing() -> void:
	_typing = false
	_text_lbl.visible_characters = -1 # tampilkan semua
	_lock_until_ms = maxi(_lock_until_ms, Time.get_ticks_msec() + 150)
	_show_arrow(true)


func _show_arrow(show_it: bool) -> void:
	if _arrow_tw != null and _arrow_tw.is_valid():
		_arrow_tw.kill()
	_arrow.visible = show_it
	if not show_it:
		return
	_arrow.position.x = _arrow_base_x
	_arrow_tw = create_tween().set_loops()
	_arrow_tw.tween_property(_arrow, "position:x", _arrow_base_x + 10.0, 0.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_arrow_tw.tween_property(_arrow, "position:x", _arrow_base_x, 0.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


# ---------------------------------------------------------------------------
# Input
# ---------------------------------------------------------------------------

func _on_catcher_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		_advance()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_advance()


## Lanjut: kalau teks masih diketik -> tampilkan semua; kalau sudah selesai -> dialog berikutnya.
func _advance() -> void:
	if _busy or _skipping:
		return
	if Time.get_ticks_msec() < _lock_until_ms:
		return
	_lock_until_ms = Time.get_ticks_msec() + INPUT_LOCK_MS
	if _typing:
		_finish_typing()
	else:
		next_requested.emit()


func _on_skip_pressed() -> void:
	if _skipping:
		return
	_skipping = true
	_skip_btn.disabled = true
	_typing = false
	next_requested.emit() # bangunkan dialog yang sedang menunggu


# ---------------------------------------------------------------------------
# Transisi
# ---------------------------------------------------------------------------

func _fade_node(node: CanvasItem, to_alpha: float, dur: float) -> void:
	var tw := create_tween()
	tw.tween_property(node, "modulate:a", to_alpha, dur)
	await tw.finished


func _crossfade_to(idx: int) -> void:
	Fx.sfx("page")
	_bg_front.texture = _scene_tex[idx]
	_bg_front.modulate.a = 0.0
	await _fade_node(_bg_front, 1.0, 0.8)
	_bg_back.texture = _scene_tex[idx]
	_bg_front.modulate.a = 0.0


## Flash putih cepat: Mong berpindah dunia.
func _flash_to(idx: int) -> void:
	_fx.stream = SFX_FLASH
	_fx.play()
	Fx.sfx("portal")
	await _fade_node(_white, 1.0, 0.18)
	_stop_shake()
	_bg_back.texture = _scene_tex[idx]
	await get_tree().create_timer(0.15).timeout
	await _fade_node(_white, 0.0, 0.7)


func _start_shake() -> void:
	if _kb_tw != null and _kb_tw.is_valid():
		_kb_tw.kill()
	Fx.sfx("lava_rise", -2.0)
	var grow := create_tween()
	grow.tween_property(_bg_holder, "scale", Vector2(1.03, 1.03), 0.25)
	_shake_tw = create_tween().set_loops()
	for i in 8:
		_shake_tw.tween_property(_bg_holder, "position", Vector2(randf_range(-8.0, 8.0), randf_range(-6.0, 6.0)), 0.06)
	_shake_tw.tween_property(_bg_holder, "position", Vector2.ZERO, 0.06)


func _stop_shake() -> void:
	if _shake_tw != null and _shake_tw.is_valid():
		_shake_tw.kill()
	_bg_holder.position = Vector2.ZERO
	_bg_holder.scale = Vector2.ONE
	if not _skipping and _bg_holder.is_inside_tree() and is_inside_tree():
		_start_kenburns()
