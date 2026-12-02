extends Control

## Popup menu utama: INFO (tombol "i") dan TROFI / KOLEKSI (tombol piala).
## Dibuat lewat kode dengan gaya kayu-oranye yang sama seperti UI game lainnya.
##
## Pemakaian:
##   var p := InfoPopupsScript.new(); add_child(p)
##   p.open_info()      # atau p.open_trophy()

signal closed

const UIStyle = preload("res://scripts/ui/ui_style.gd")

const COL_BROWN: Color = Color(0.35, 0.13, 0.04)
const COL_ORANGE: Color = Color(0.95, 0.55, 0.14)
const COL_ORANGE_DARK: Color = Color(0.82, 0.38, 0.08)
const COL_CREAM: Color = Color(1.0, 0.96, 0.84)
const COL_CARD: Color = Color(1.0, 0.99, 0.93)
const COL_GREEN: Color = Color(0.36, 0.72, 0.2)

## Benda koleksi per level (kunci = kata di ITEM_CFG tiap level).
const COLLECTION: Array = [
	{"key": "PETI", "name": "Peti Harta", "level": "Level 1 - Hutan",
		"tex": "res://assets/levels/level_1/objects/Glossy Woodland Treasure Chest.png"},
	{"key": "BERLIAN", "name": "Berlian", "level": "Level 2 - Batuan",
		"tex": "res://assets/levels/level_2/objects/Gleaming Blue Diamond in Stone.png"},
	{"key": "MUTIARA", "name": "Mutiara", "level": "Level 3 - Karang",
		"tex": "res://assets/levels/level_3/objects/Lembar Aset Game Bawah Laut Ceria (1) 3.png"},
	{"key": "ROKET", "name": "Roket", "level": "Level 4 - Angkasa",
		"tex": "res://assets/levels/level_4/objects/Glossy Cartoon Rocket Icon.png"},
]

var _dim: ColorRect
var _box: Control
var _open: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	z_index = 50


func _unhandled_key_input(event: InputEvent) -> void:
	if _open and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------------------
# Kerangka umum (latar gelap + panel kayu + pita judul + tombol X)
# ---------------------------------------------------------------------------

func _build_frame(title: String, box_size: Vector2) -> Control:
	_clear()
	_dim = ColorRect.new()
	_dim.color = Color(0.05, 0.03, 0.0, 0.62)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			close())
	add_child(_dim)

	var vp: Vector2 = get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1280.0, 720.0)
	_box = Control.new()
	_box.size = box_size
	_box.position = (vp - box_size) * 0.5 + Vector2(0.0, 18.0)
	_box.pivot_offset = box_size * 0.5
	_box.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_box)

	# panel luar (oranye + garis cokelat)
	var outer := Panel.new()
	outer.size = box_size
	outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb_o := UIStyle.make_box(COL_ORANGE, COL_BROWN, 34, 8)
	sb_o.shadow_color = Color(0, 0, 0, 0.35)
	sb_o.shadow_size = 14
	sb_o.shadow_offset = Vector2(0.0, 8.0)
	outer.add_theme_stylebox_override("panel", sb_o)
	_box.add_child(outer)
	# panel dalam (krem)
	var inner := Panel.new()
	inner.position = Vector2(20.0, 54.0)
	inner.size = box_size - Vector2(40.0, 76.0)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_theme_stylebox_override("panel", UIStyle.make_box(COL_CREAM, COL_ORANGE_DARK, 24, 5))
	_box.add_child(inner)

	# pita judul
	var ribbon := Label.new()
	ribbon.text = title
	ribbon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ribbon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ribbon.size = Vector2(440.0, 78.0)
	ribbon.position = Vector2((box_size.x - 440.0) * 0.5, -40.0)
	ribbon.add_theme_stylebox_override("normal", UIStyle.make_box(Color(1.0, 0.72, 0.15), COL_BROWN, 30, 6))
	UIStyle.style_outline_label(ribbon, 38, Color.WHITE)
	ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(ribbon)

	# tombol X
	var x := Button.new()
	x.name = "BtnClose"
	x.text = "X"
	x.size = Vector2(64.0, 64.0)
	x.position = Vector2(box_size.x - 52.0, -26.0)
	x.focus_mode = Control.FOCUS_NONE
	x.add_theme_font_size_override("font_size", 34)
	x.add_theme_color_override("font_color", Color.WHITE)
	x.add_theme_color_override("font_hover_color", Color.WHITE)
	x.add_theme_color_override("font_pressed_color", Color.WHITE)
	x.add_theme_color_override("font_outline_color", COL_BROWN)
	x.add_theme_constant_override("outline_size", 8)
	x.add_theme_stylebox_override("normal", UIStyle.make_box(Color(0.95, 0.3, 0.25), COL_BROWN, 32, 6))
	x.add_theme_stylebox_override("hover", UIStyle.make_box(Color(1.0, 0.42, 0.35), COL_BROWN, 32, 6))
	x.add_theme_stylebox_override("pressed", UIStyle.make_box(Color(0.8, 0.22, 0.18), COL_BROWN, 32, 6))
	x.pressed.connect(close)
	_box.add_child(x)
	return inner


func _clear() -> void:
	for c in get_children():
		c.queue_free()


func _show_animated() -> void:
	visible = true
	_open = true
	_dim.modulate.a = 0.0
	_box.scale = Vector2(0.7, 0.7)
	_box.modulate.a = 0.0
	Fx.sfx("ui_open")
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_dim, "modulate:a", 1.0, 0.2)
	tw.tween_property(_box, "modulate:a", 1.0, 0.15)
	tw.tween_property(_box, "scale", Vector2.ONE, 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func close() -> void:
	if not _open:
		return
	_open = false
	Fx.sfx("ui_close")
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_box, "scale", Vector2(0.8, 0.8), 0.15).set_ease(Tween.EASE_IN)
	tw.tween_property(_box, "modulate:a", 0.0, 0.15)
	tw.tween_property(_dim, "modulate:a", 0.0, 0.15)
	tw.chain().tween_callback(func() -> void:
		visible = false
		closed.emit())


# ---------------------------------------------------------------------------
# Helper teks
# ---------------------------------------------------------------------------

func _label(text: String, size: int, color: Color = COL_BROWN, wrap: bool = true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _chip(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.custom_minimum_size = Vector2(150.0, 44.0)
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", COL_BROWN)
	l.add_theme_stylebox_override("normal", UIStyle.make_box(Color(1.0, 0.86, 0.45), COL_BROWN, 12, 3))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


# ---------------------------------------------------------------------------
# INFO
# ---------------------------------------------------------------------------

func open_info() -> void:
	var inner: Control = _build_frame("TENTANG GAME", Vector2(940.0, 620.0))
	var sc := ScrollContainer.new()
	sc.position = Vector2(26.0, 10.0)
	sc.size = inner.size - Vector2(52.0, 20.0)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	inner.add_child(sc)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(sc.size.x - 14.0, 0.0)
	v.add_theme_constant_override("separation", 8)
	sc.add_child(v)

	v.add_child(_label("MONG: Misi Huruf adalah game petualangan belajar membaca dari InvestaKids. "
		+ "Bantu Mong si monyet menjelajah hutan, gua, laut, dan angkasa untuk menemukan huruf-huruf yang hilang!", 21))

	v.add_child(_label("Cara Bermain", 28, COL_ORANGE_DARK, false))
	var rows: Array = [
		["A / D  atau  panah", "Berjalan ke kiri dan kanan"],
		["Spasi  atau  panah atas", "Melompat"],
		["E", "Berbicara dan membuka benda"],
	]
	for r in rows:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		var chip := _chip(String(r[0]))
		chip.custom_minimum_size = Vector2(290.0, 44.0)
		h.add_child(chip)
		var d := _label(String(r[1]), 22, COL_BROWN, false)
		d.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(d)
		v.add_child(h)

	v.add_child(_label("Tujuan", 28, COL_ORANGE_DARK, false))
	v.add_child(_label("1. Kumpulkan semua huruf di level, lalu susun menjadi kata.\n"
		+ "2. Injak musuh dari atas untuk mengalahkannya, hindari lava dan jangan sampai nyawamu habis.\n"
		+ "3. Jawab pertanyaan sahabat misterius dan temukan benda tersembunyi di setiap level.\n"
		+ "4. Kumpulkan pisang untuk mendapat bintang, lalu masuk ke pintu untuk lanjut!", 21))
	_show_animated()


# ---------------------------------------------------------------------------
# TROFI / KOLEKSI
# ---------------------------------------------------------------------------

func open_trophy() -> void:
	var inner: Control = _build_frame("KOLEKSIKU", Vector2(980.0, 560.0))
	var owned: int = 0
	for c in COLLECTION:
		if GameState.has_item(String(c["key"])):
			owned += 1

	var sub := _label("Temukan benda tersembunyi di setiap level!  (%d / %d)" % [owned, COLLECTION.size()], 24, COL_BROWN, false)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.position = Vector2(0.0, 18.0)
	sub.size = Vector2(inner.size.x, 34.0)
	inner.add_child(sub)

	var card_w: float = 196.0
	var gap: float = 20.0
	var total_w: float = card_w * 4.0 + gap * 3.0
	var x0: float = (inner.size.x - total_w) * 0.5
	for i in COLLECTION.size():
		var data: Dictionary = COLLECTION[i]
		var have: bool = GameState.has_item(String(data["key"]))
		var card := _make_card(data, have, card_w)
		card.position = Vector2(x0 + (card_w + gap) * float(i), 70.0)
		inner.add_child(card)
		# kartu muncul bergantian
		card.pivot_offset = card.size * 0.5
		card.scale = Vector2.ZERO
		var tw := create_tween()
		tw.tween_interval(0.25 + 0.1 * float(i))
		tw.tween_property(card, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if have:
			tw.tween_callback(func() -> void:
				Fx.sfx("sparkle", -4.0, 1.0 + 0.1 * float(i))
				Fx.burst(card, card.global_position + card.size * 0.5, Color(1.0, 0.9, 0.35), 8, 160.0, 0.35, 0.6, 150.0))

	var stars := _label("Total bintang:  %d / 12" % GameState.total_stars(), 26, COL_ORANGE_DARK, false)
	stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stars.position = Vector2(0.0, inner.size.y - 62.0)
	stars.size = Vector2(inner.size.x, 40.0)
	inner.add_child(stars)
	_show_animated()


func _make_card(data: Dictionary, have: bool, w: float) -> Control:
	var card := Panel.new()
	card.size = Vector2(w, 300.0)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", UIStyle.make_box(COL_CARD if have else Color(0.9, 0.86, 0.76), COL_GREEN if have else Color(0.68, 0.6, 0.5), 22, 5))

	var tr := TextureRect.new()
	tr.texture = load(String(data["tex"])) as Texture2D
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.position = Vector2(14.0, 16.0)
	tr.size = Vector2(w - 28.0, 140.0)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not have:
		tr.modulate = Color(0.0, 0.0, 0.0, 0.42)  # siluet: belum ditemukan
	card.add_child(tr)
	if not have:
		var q := _label("?", 64, Color(1, 1, 1, 0.9), false)
		q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		q.position = Vector2(0.0, 52.0)
		q.size = Vector2(w, 80.0)
		q.add_theme_color_override("font_outline_color", COL_BROWN)
		q.add_theme_constant_override("outline_size", 10)
		card.add_child(q)
	else:
		# benda yang sudah dimiliki bergoyang pelan
		var tw := tr.create_tween().set_loops()
		tr.pivot_offset = tr.size * 0.5
		tw.tween_property(tr, "rotation", 0.06, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(tr, "rotation", -0.06, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	var nm := _label(String(data["name"]) if have else "???", 28, COL_BROWN, false)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.position = Vector2(0.0, 166.0)
	nm.size = Vector2(w, 38.0)
	card.add_child(nm)
	var lv := _label(String(data["level"]), 19, Color(0.55, 0.35, 0.2), false)
	lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv.position = Vector2(0.0, 206.0)
	lv.size = Vector2(w, 28.0)
	card.add_child(lv)

	var chip := Label.new()
	chip.text = "Dimiliki" if have else "Belum ditemukan"
	chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	chip.size = Vector2(w - 28.0, 36.0)
	chip.position = Vector2(14.0, 248.0)
	chip.add_theme_font_size_override("font_size", 19)
	chip.add_theme_color_override("font_color", Color.WHITE if have else Color(0.4, 0.32, 0.25))
	chip.add_theme_stylebox_override("normal", UIStyle.make_box(COL_GREEN if have else Color(0.8, 0.74, 0.64), COL_BROWN if have else Color(0.6, 0.52, 0.42), 14, 3))
	card.add_child(chip)
	return card
