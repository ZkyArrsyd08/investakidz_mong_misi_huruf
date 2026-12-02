extends Control

## Pemutar cutscene antar level. Tampilannya meniru prolog: latar penuh layar dengan fade silang,
## kotak dialog kayu, papan nama MONG, teks diketik pelan dengan bunyi blip, panah lanjut.
## Data (gambar + baris dialog) diambil dari GameState.cutscene_frames / cutscene_next.
## Kontrol: klik / Enter / Spasi = lanjut (atau tampilkan teks penuh). Tombol Lewati = langsung ke level.

signal next_requested

const UIStyle = preload("res://scripts/ui/ui_style.gd")

const SFX_BLIP: AudioStream = preload("res://assets/audio/sfx/sfx_dialog.wav")
const IMG_BOX: String = "res://assets/ui/dialog/dialog_banner.png" # banner kayu daun (baru)
const IMG_PLATE_MONG: String = "res://assets/ui/dialog/prolog_name_mong.png"
const IMG_PLATE_MYSTERY: String = "res://assets/ui/dialog/prolog_name_misterius.png"
const IMG_ARROW: String = "res://assets/ui/dialog/prolog_next_arrow.png"

var VIEW_W: float = 1280.0 # diisi ulang dari lebar layar saat _ready
var VIEW_H: float = 720.0
const BOX_TEX: Vector2 = Vector2(2102.0, 368.0)
const BOX_SCALE: float = 0.6
# Area krem (tempat teks) di dalam gambar banner, dalam piksel gambar
const CREAM_X0: float = 149.0
const CREAM_X1: float = 1954.0
const CREAM_Y0: float = 160.0
const CREAM_Y1: float = 325.0
const FRAME_X0: float = 120.0
const FRAME_Y0: float = 125.0
const FRAME_Y1: float = 368.0
const FRAME_W: float = 1895.0
const PLATE_SCALE: float = 0.62

const TYPE_CPS: float = 42.0       # karakter per detik (sama dengan prolog)
const BLIP_EVERY: int = 3
const INPUT_LOCK_MS: int = 220
const FADE_IN_TIME: float = 0.9
const CROSSFADE_TIME: float = 0.8

var _frames: Array = []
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
var _blip: AudioStreamPlayer

var _typing: bool = false
var _type_pos: float = 0.0
var _total_chars: int = 0
var _lock_until_ms: int = 0
var _waiting_input: bool = false
var _skipping: bool = false
var _finished: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frames = GameState.cutscene_frames
	if _frames.is_empty():
		_go_to_level()
		return
	for f in _frames:
		var tex := load(str(f["image"])) as Texture2D
		if tex == null:
			push_warning("Cutscene: gambar tidak ditemukan: %s" % f["image"])
		_scene_tex.append(tex)
	_tex_plate_mong = load(IMG_PLATE_MONG) as Texture2D
	_tex_plate_mystery = load(IMG_PLATE_MYSTERY) as Texture2D
	var _vs: Vector2 = get_viewport_rect().size
	VIEW_W = _vs.x
	VIEW_H = _vs.y
	_build_ui()
	_setup_fx()
	_run()


var _bgm: AudioStreamPlayer
var _kb_tw: Tween
var _is_epilog: bool = false


## BGM, partikel suasana (sesuai tujuan level), dan gerak kamera pelan.
func _setup_fx() -> void:
	var target: String = GameState.cutscene_next
	_is_epilog = target == GameState.MAIN_MENU_SCENE
	var theme: String = "sparkle"
	if target.ends_with("level_2.tscn"):
		theme = "cave"
	elif target.ends_with("level_3.tscn"):
		theme = "sea"
	elif target.ends_with("level_4.tscn"):
		theme = "space"
	_bgm = Fx.make_bgm(self, "bgm_epilog" if _is_epilog else "bgm_cutscene", -9.0, 1.5)
	var amb: Node = Fx.ambient(self, theme, false, false)
	move_child(amb, _bg_holder.get_index() + 1) # di atas latar, di bawah kotak dialog
	_kb_tw = create_tween().set_loops()
	_bg_holder.scale = Vector2(1.02, 1.02)
	_kb_tw.set_parallel(true)
	_kb_tw.tween_property(_bg_holder, "scale", Vector2(1.08, 1.08), 8.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_kb_tw.tween_property(_bg_holder, "position", Vector2(-12.0, -5.0), 8.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_kb_tw.chain().set_parallel(true)
	_kb_tw.tween_property(_bg_holder, "scale", Vector2(1.02, 1.02), 8.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_kb_tw.tween_property(_bg_holder, "position", Vector2(10.0, 4.0), 8.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	Fx.sfx("whoosh", -3.0)


# ---------------------------------------------------------------------------
# Tampilan (sama dengan prolog)
# ---------------------------------------------------------------------------

func _build_ui() -> void:
	# Latar dua lapis supaya bisa crossfade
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
	_name_lbl.add_theme_color_override("font_outline_color", Color(0.25, 0.09, 0.02))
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

	# Layar hitam untuk fade masuk / keluar
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.size = Vector2(VIEW_W, VIEW_H)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_black.modulate.a = 1.0
	add_child(_black)

	_blip = AudioStreamPlayer.new()
	_blip.stream = SFX_BLIP
	_blip.volume_db = -8.0
	add_child(_blip)


func _make_bg() -> TextureRect:
	var t := TextureRect.new()
	t.size = Vector2(VIEW_W, VIEW_H)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_holder.add_child(t)
	return t


# ---------------------------------------------------------------------------
# Alur
# ---------------------------------------------------------------------------

func _run() -> void:
	await get_tree().create_timer(0.3).timeout
	await _fade_node(_black, 0.0, FADE_IN_TIME)

	for i in _frames.size():
		if _skipping:
			break
		if i > 0:
			await _crossfade_to(i)
		if _is_epilog and i == _frames.size() - 1 and not _skipping:
			Fx.confetti(self)
			Fx.sfx("fanfare")
		await _fade_node(_dlg, 1.0, 0.25)
		await _play_lines(_frames[i]["lines"])
		if _skipping:
			break
		await _fade_node(_dlg, 0.0, 0.25)

	await _fade_node(_black, 1.0, 0.5 if _skipping else 0.9)
	_go_to_level()


func _play_lines(lines: Array) -> void:
	for line in lines:
		if _skipping:
			return
		_show_line(String(line[0]), String(line[1]))
		_waiting_input = true
		await next_requested
		_waiting_input = false


func _crossfade_to(idx: int) -> void:
	Fx.sfx("page")
	_bg_front.texture = _scene_tex[idx]
	_bg_front.modulate.a = 0.0
	await _fade_node(_bg_front, 1.0, CROSSFADE_TIME)
	_bg_back.texture = _scene_tex[idx]
	_bg_front.modulate.a = 0.0


func _go_to_level() -> void:
	if _finished:
		return
	_finished = true
	var target: String = GameState.cutscene_next
	if _kb_tw != null and _kb_tw.is_valid():
		_kb_tw.kill()
	Fx.fade_out(_bgm, 0.6)
	GameState.cutscene_next = ""
	GameState.cutscene_frames = []
	GameState.fade_in_pending = GameState.cutscene_fade_in # level tujuan mulai dari layar hitam lalu fade in
	GameState.cutscene_fade_in = true
	get_tree().paused = false
	get_tree().change_scene_to_file(target)


# ---------------------------------------------------------------------------
# Dialog & mengetik
# ---------------------------------------------------------------------------

func _show_line(speaker: String, text: String) -> void:
	_plate.texture = _tex_plate_mong if speaker == "MONG" else _tex_plate_mystery
	_name_lbl.text = speaker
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
	_text_lbl.visible_characters = -1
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


## Kalau teks masih diketik: tampilkan semua. Kalau sudah selesai: baris berikutnya.
func _advance() -> void:
	if _skipping or not _waiting_input:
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
	next_requested.emit() # bangunkan baris dialog yang sedang menunggu


# ---------------------------------------------------------------------------
# Util
# ---------------------------------------------------------------------------

func _fade_node(node: CanvasItem, to_alpha: float, dur: float) -> void:
	var tw := create_tween()
	tw.tween_property(node, "modulate:a", to_alpha, dur)
	await tw.finished
