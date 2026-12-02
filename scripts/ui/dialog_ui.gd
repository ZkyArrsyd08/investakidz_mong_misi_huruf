extends CanvasLayer

## Kotak dialog bertema hutan (pakai asset "Woodland Cartoon Dialogue Box UI").
## Gaya: potret Sosok Misterius (siluet pendamping Mong) di kiri, nama di papan kayu,
## segitiga kuning di pojok kanan bawah kotak = tanda "lanjut".
## Potret hanya muncul saat Sosok Misterius bicara (Mong tidak punya potret).
##
## Cara pakai (di dalam fungsi async):
##   await dialog.open()
##   await dialog.say(UIStyle.COMPANION_NAME, "Halo!")
##   var pilihan: int = await dialog.ask(UIStyle.COMPANION_NAME, "Siap?", ["Ya", "Belum"])
##   await dialog.close()
## Lanjut: klik kotak dialog, atau tekan E / Enter / Spasi.
## Balasan Mong (gaya Genshin): bar bertumpuk di kanan atas kotak dialog.
##   var i: int = await dialog.reply(["Balasan A", "Balasan B"])
## Pilih dengan klik, atau panah atas/bawah + E / Enter / Spasi.

signal opened
signal closed
signal _advance
signal _choice_made(index: int)

const TEX_BOX: Texture2D = preload("res://assets/ui/dialog/dialog_box.png")
const TEX_PORTRAIT: Texture2D = preload("res://assets/ui/dialog/siluet.png")
const SFX_BLIP: AudioStream = preload("res://assets/audio/sfx/sfx_dialog.wav")
const UIStyle = preload("res://scripts/ui/ui_style.gd")

const PORTRAIT_SPEAKER: String = UIStyle.COMPANION_NAME # hanya pembicara ini yang punya potret

# Kotak dialog menempel di bawah layar (gaya Genshin). Potret siluet di kiri, utuh
# (tidak tertimpa kotak) dan ada jarak ke kotak. Balasan Mong di KANAN ATAS kotak.
const BOX_W: float = 780.0
const BOX_H: float = 273.0 # rasio sama dengan gambar kotak dialog
const BOX_BOTTOM: float = 6.0 # jarak kotak dari tepi bawah layar
const BOX_MARGIN_RIGHT: float = 50.0

const CHOICE_W: float = 560.0
const CHOICE_GAP: float = 10.0 # jarak balasan ke tepi atas kotak

# Kiri layar: x 30..430, kotak mulai di x 450 -> ada jarak, tidak saling menimpa
const PORTRAIT_POS: Vector2 = Vector2(24.0, 276.0)
const PORTRAIT_SIZE: Vector2 = Vector2(420.0, 436.0) # rasio sama dengan gambar siluet
const TALK_FLAP_TIME: float = 0.16 # denyut kecil selama teks mengetik

var is_open: bool = false

var _root: Control
var _box: TextureRect
var _portrait: TextureRect
var _name_label: Label
var _text_label: Label
var _choice_box: VBoxContainer
var _choice_buttons: Array[Button] = []
var _choice_index: int = 0
var _answered: bool = false # jawaban sudah dipilih -> tombol terkunci (tidak bisa dipencet lagi)
var _bubble_icon: ImageTexture
var _sfx: AudioStreamPlayer
var _typing: bool = false
var _waiting: bool = false
var _type_tween: Tween
var _talk_tween: Tween
var _portrait_tween: Tween
var _portrait_shown: bool = false


func _ready() -> void:
	layer = 5
	_build()
	_root.visible = false


func _build() -> void:
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Potret siluet (digambar SEBELUM kotak supaya kotak menimpa tepinya)
	_portrait = TextureRect.new()
	_portrait.texture = TEX_PORTRAIT
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.position = PORTRAIT_POS
	_portrait.size = PORTRAIT_SIZE
	_portrait.pivot_offset = Vector2(PORTRAIT_SIZE.x * 0.5, PORTRAIT_SIZE.y)
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait.modulate.a = 0.0
	_root.add_child(_portrait)

	_box = TextureRect.new()
	_box.texture = TEX_BOX
	_box.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_box.stretch_mode = TextureRect.STRETCH_SCALE
	_box.anchor_left = 1.0
	_box.anchor_right = 1.0
	_box.anchor_top = 1.0
	_box.anchor_bottom = 1.0
	_box.offset_left = -BOX_MARGIN_RIGHT - BOX_W
	_box.offset_right = -BOX_MARGIN_RIGHT
	_box.offset_top = -BOX_BOTTOM - BOX_H
	_box.offset_bottom = -BOX_BOTTOM
	_box.mouse_filter = Control.MOUSE_FILTER_STOP
	_box.gui_input.connect(_on_box_gui_input)
	_root.add_child(_box)

	# Nama pembicara di papan kayu
	_name_label = Label.new()
	_name_label.position = Vector2(BOX_W * 0.12, BOX_H * 0.13)
	_name_label.size = Vector2(BOX_W * 0.34, BOX_H * 0.20)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIStyle.style_outline_label(_name_label, 28)
	_box.add_child(_name_label)

	# Isi dialog (segitiga "lanjut" ada di gambar kotak, pojok kanan bawah)
	_text_label = Label.new()
	_text_label.position = Vector2(BOX_W * 0.11, BOX_H * 0.37)
	_text_label.size = Vector2(BOX_W * 0.76, BOX_H * 0.48)
	_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_label.clip_text = true
	_text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text_label.add_theme_font_size_override("font_size", 26)
	_text_label.add_theme_color_override("font_color", UIStyle.BROWN)
	_box.add_child(_text_label)

	# Balasan Mong: bar bertumpuk di kanan atas kotak dialog (tumbuh ke atas)
	_bubble_icon = _make_bubble_icon()
	_choice_box = VBoxContainer.new()
	_choice_box.anchor_left = 1.0
	_choice_box.anchor_right = 1.0
	_choice_box.anchor_top = 1.0
	_choice_box.anchor_bottom = 1.0
	_choice_box.offset_left = -BOX_MARGIN_RIGHT - CHOICE_W
	_choice_box.offset_right = -BOX_MARGIN_RIGHT
	_choice_box.offset_top = -BOX_BOTTOM - BOX_H - CHOICE_GAP
	_choice_box.offset_bottom = -BOX_BOTTOM - BOX_H - CHOICE_GAP
	_choice_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_choice_box.add_theme_constant_override("separation", 8)
	_choice_box.visible = false
	_root.add_child(_choice_box)

	_sfx = AudioStreamPlayer.new()
	_sfx.stream = SFX_BLIP
	_sfx.volume_db = -8.0
	add_child(_sfx)


func open() -> void:
	is_open = true
	_choice_box.visible = false
	_root.visible = true
	_portrait_shown = false
	_portrait.modulate.a = 0.0
	_box.pivot_offset = Vector2(BOX_W * 0.5, BOX_H * 0.5)
	_box.modulate.a = 0.0
	_box.scale = Vector2(0.92, 0.92)
	opened.emit()
	Fx.sfx("ui_open", -4.0)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_box, "modulate:a", 1.0, 0.18)
	tw.tween_property(_box, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw.finished


func close() -> void:
	is_open = false
	_waiting = false
	_clear_choices()
	_stop_talk_anim()
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_box, "modulate:a", 0.0, 0.15)
	tw.tween_property(_portrait, "modulate:a", 0.0, 0.15)
	await tw.finished
	_root.visible = false
	_portrait_shown = false
	closed.emit()


## Tampilkan satu baris dialog, tunggu pemain menekan lanjut.
func say(speaker: String, text: String) -> void:
	_set_line(speaker, text)
	_waiting = true
	await _advance


## Tampilkan pertanyaan + pilihan jawaban. Mengembalikan index pilihan (0, 1, ...).
func ask(speaker: String, text: String, choices: Array) -> int:
	_set_line(speaker, text)
	return await reply(choices)


## Balasan Mong (kotak dialog tetap menampilkan ucapan terakhir). Mengembalikan index pilihan.
## Kunci pilihan: hanya satu jawaban yang dihitung, sisanya diabaikan.
func _pick(index: int) -> void:
	if _answered:
		return
	_answered = true
	for b in _choice_buttons:
		b.disabled = true
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_choice_made.emit(index)


func reply(choices: Array) -> int:
	_waiting = false
	_answered = false
	_clear_choices()
	for i in choices.size():
		var b := Button.new()
		b.text = str(choices[i])
		b.custom_minimum_size = Vector2(0.0, 46.0)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.icon = _bubble_icon
		b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_constant_override("h_separation", 12)
		b.add_theme_constant_override("icon_max_width", 28)
		b.add_theme_font_size_override("font_size", 21)
		for col in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(col, Color(1.0, 0.97, 0.88))
		b.add_theme_color_override("font_outline_color", Color(0.1, 0.07, 0.04, 0.9))
		b.add_theme_constant_override("outline_size", 4)
		b.add_theme_stylebox_override("pressed", _choice_style(true))
		b.add_theme_stylebox_override("hover", _choice_style(true))
		b.mouse_entered.connect(_select_choice.bind(i))
		b.pressed.connect(func() -> void: _pick(i))
		_choice_box.add_child(b)
		_choice_buttons.append(b)
	_choice_box.visible = true
	_select_choice(0)
	var picked: int = await _choice_made
	_clear_choices()
	return picked


func _select_choice(index: int) -> void:
	if _answered:
		return
	Fx.sfx("prompt")
	_choice_index = index
	for i in _choice_buttons.size():
		_choice_buttons[i].add_theme_stylebox_override("normal", _choice_style(i == index))


func _choice_style(selected: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.22, 0.18, 0.3, 0.92) if selected else Color(0.1, 0.08, 0.14, 0.78)
	sb.border_color = Color(1.0, 0.85, 0.4, 0.95) if selected else Color(1.0, 1.0, 1.0, 0.3)
	sb.set_border_width_all(3 if selected else 2)
	sb.set_corner_radius_all(24)
	sb.content_margin_left = 18.0
	sb.content_margin_right = 22.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	return sb


## Ikon gelembung percakapan (digambar lewat kode).
func _make_bubble_icon() -> ImageTexture:
	var d: int = 40
	var img := Image.create(d, d, false, Image.FORMAT_RGBA8)
	var c := Vector2(20.0, 17.0)
	for y in d:
		for x in d:
			var p := Vector2(x, y)
			if p.distance_to(c) <= 16.0:
				img.set_pixel(x, y, Color(1, 1, 1, 1))
			elif p.x >= 8.0 and p.x <= 18.0 and p.y >= 28.0 and p.y <= 37.0 and (p.y - 28.0) <= (18.0 - p.x) * 0.9 + 4.0:
				img.set_pixel(x, y, Color(1, 1, 1, 1))
	for dx in [-8, 0, 8]:
		for y in range(-3, 4):
			for x in range(-3, 4):
				if Vector2(x, y).length() <= 3.0:
					img.set_pixel(int(c.x) + dx + x, int(c.y) + y, Color(0.25, 0.22, 0.3, 1.0))
	return ImageTexture.create_from_image(img)


func _clear_choices() -> void:
	_choice_box.visible = false
	_choice_buttons.clear()
	for c in _choice_box.get_children():
		_choice_box.remove_child(c)
		c.queue_free()


func _set_line(speaker: String, text: String) -> void:
	_name_label.text = speaker
	_text_label.text = text
	_text_label.visible_ratio = 0.0
	_typing = true
	if _type_tween and _type_tween.is_valid():
		_type_tween.kill()
	var dur: float = clampf(text.length() * 0.022, 0.25, 2.2)
	_type_tween = create_tween()
	_type_tween.tween_property(_text_label, "visible_ratio", 1.0, dur)
	_type_tween.tween_callback(_on_typing_done)
	_sfx.play()
	_update_portrait(speaker == PORTRAIT_SPEAKER)


func _on_typing_done() -> void:
	_typing = false
	_stop_talk_anim()


func _finish_typing() -> void:
	if _type_tween and _type_tween.is_valid():
		_type_tween.kill()
	_text_label.visible_ratio = 1.0
	_on_typing_done()


# ---------------------------------------------------------------------------
# Potret siluet: muncul hanya saat Sosok Misterius bicara; berdenyut selama teks mengetik
# ---------------------------------------------------------------------------

func _update_portrait(show_it: bool) -> void:
	if show_it:
		if not _portrait_shown:
			if _portrait_tween and _portrait_tween.is_valid():
				_portrait_tween.kill()
			_portrait.position = PORTRAIT_POS + Vector2(-30.0, 0.0)
			_portrait_tween = create_tween()
			_portrait_tween.set_parallel(true)
			_portrait_tween.tween_property(_portrait, "modulate:a", 1.0, 0.18)
			_portrait_tween.tween_property(_portrait, "position", PORTRAIT_POS, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_portrait_shown = true
		_start_talk_anim()
	else:
		if _portrait_tween and _portrait_tween.is_valid():
			_portrait_tween.kill()
		_portrait_shown = false
		_stop_talk_anim()
		_portrait_tween = create_tween()
		_portrait_tween.tween_property(_portrait, "modulate:a", 0.0, 0.12)


func _start_talk_anim() -> void:
	_stop_talk_anim()
	_talk_tween = create_tween().set_loops()
	_talk_tween.tween_callback(_set_portrait_pose.bind(true))
	_talk_tween.tween_interval(TALK_FLAP_TIME)
	_talk_tween.tween_callback(_set_portrait_pose.bind(false))
	_talk_tween.tween_interval(TALK_FLAP_TIME)


func _stop_talk_anim() -> void:
	if _talk_tween and _talk_tween.is_valid():
		_talk_tween.kill()
	_portrait.modulate.r = 1.0
	_portrait.modulate.b = 1.0
	_portrait.scale = Vector2.ONE


func _set_portrait_pose(talk: bool) -> void:
	# Hanya ada 1 gambar siluet: "bicara" = membal kecil + sedikit bersinar ungu
	_portrait.scale = Vector2(1.025, 1.03) if talk else Vector2.ONE
	_portrait.modulate.r = 1.15 if talk else 1.0
	_portrait.modulate.b = 1.2 if talk else 1.0


# ---------------------------------------------------------------------------
# Input
# ---------------------------------------------------------------------------

func _request_advance() -> void:
	if _typing:
		_finish_typing()
	elif _waiting:
		_waiting = false
		_advance.emit()


func _on_box_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_request_advance()


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if _choice_box.visible and not _choice_buttons.is_empty():
		if event.is_action_pressed("ui_down"):
			get_viewport().set_input_as_handled()
			_select_choice((_choice_index + 1) % _choice_buttons.size())
		elif event.is_action_pressed("ui_up"):
			get_viewport().set_input_as_handled()
			_select_choice((_choice_index - 1 + _choice_buttons.size()) % _choice_buttons.size())
		elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
			get_viewport().set_input_as_handled()
			_pick(_choice_index)
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_request_advance()
