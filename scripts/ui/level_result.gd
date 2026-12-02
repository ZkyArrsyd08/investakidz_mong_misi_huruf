extends CanvasLayer

## Layar hasil level memakai gambar desain:
## - LEVEL BERHASIL! (1/2/3 bintang): tombol Menu, Lanjut, Main Lagi ada di gambar
## - LEVEL GAGAL (nyawa habis): tombol Lanjut dimatikan (digelapkan)
## Waktu & jumlah pisang ditulis lewat kode di kotak coklat.

signal next_pressed
signal menu_pressed
signal retry_pressed

const UIStyle = preload("res://scripts/ui/ui_style.gd")
const SFX_WIN: AudioStream = preload("res://assets/audio/sfx/sfx_win.wav")
const SFX_STAR: AudioStream = preload("res://assets/audio/sfx/sfx_star.wav")
const SFX_LOSE: AudioStream = preload("res://assets/audio/sfx/sfx_wrong.wav")

# Index 0 = gagal, 1..3 = jumlah bintang
const IMG_PATHS: Array[String] = [
	"res://assets/ui/result/result_fail.png",
	"res://assets/ui/result/result_1star.png",
	"res://assets/ui/result/result_2star.png",
	"res://assets/ui/result/result_3star.png",
]

# Ukuran asli gambar & posisi elemen (piksel gambar asli)
const IMG_W: float = 1536.0
const IMG_H: float = 1024.0
const SHOW_H: float = 715.0 # tinggi gambar saat tampil (layar 1280x720)

# Kotak coklat Waktu & Pisang per gambar (urutan sama dengan IMG_PATHS)
const TIME_BOXES: Array[Rect2] = [
	Rect2(836.0, 483.0, 329.0, 94.0),
	Rect2(831.0, 484.0, 324.0, 96.0),
	Rect2(841.0, 493.0, 335.0, 95.0),
	Rect2(836.0, 493.0, 337.0, 92.0),
]
const BANANA_BOXES: Array[Rect2] = [
	Rect2(836.0, 635.0, 329.0, 93.0),
	Rect2(835.0, 638.0, 321.0, 94.0),
	Rect2(834.0, 645.0, 342.0, 93.0),
	Rect2(837.0, 641.0, 336.0, 94.0),
]

# Tombol pada gambar
const BTN_MENU: Rect2 = Rect2(300.0, 785.0, 300.0, 140.0)
const BTN_NEXT: Rect2 = Rect2(607.0, 785.0, 338.0, 140.0)
const BTN_RETRY: Rect2 = Rect2(950.0, 785.0, 360.0, 140.0)

var _root: Control
var _frame: Control
var _img: TextureRect
var _lbl_time: Label
var _lbl_bananas: Label
var _notice: Label
var _next_btn: Button
var _next_dim: Panel
var _tex: Array[Texture2D] = []
var _scale: float = SHOW_H / IMG_H


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS # tetap jalan walau game di-pause (layar gagal)
	for p in IMG_PATHS:
		_tex.append(load(p) as Texture2D)
	_build()
	_root.visible = false


func _build() -> void:
	var s: float = _scale

	_root = Control.new()
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	_root.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Lapisan gelap melebar ke kiri-kanan: layer ini digeser ke tengah oleh ViewFit di layar lebar (HP),
	# supaya tidak ada strip terang di pinggir layar.
	dim.offset_left = -4000.0
	dim.offset_right = 4000.0

	_frame = Control.new()
	_frame.size = Vector2(IMG_W, IMG_H) * s
	_frame.position = Vector2((1280.0 - _frame.size.x) * 0.5, 4.0)
	_frame.pivot_offset = _frame.size * 0.5
	_root.add_child(_frame)

	_img = TextureRect.new()
	_img.texture = _tex[1]
	_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_img.stretch_mode = TextureRect.STRETCH_SCALE
	_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(_img)
	_img.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_lbl_time = _make_value_label()
	_lbl_bananas = _make_value_label()

	_make_hit_button(BTN_MENU, func() -> void: menu_pressed.emit())
	_next_btn = _make_hit_button(BTN_NEXT, func() -> void: next_pressed.emit())
	_make_hit_button(BTN_RETRY, func() -> void: retry_pressed.emit())

	# Penutup gelap untuk tombol Lanjut saat gagal
	_next_dim = Panel.new()
	_next_dim.position = BTN_NEXT.position * s
	_next_dim.size = BTN_NEXT.size * s
	_next_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_next_dim.add_theme_stylebox_override("panel", UIStyle.make_box(Color(0.0, 0.0, 0.0, 0.5), Color(0, 0, 0, 0), 50, 0))
	_next_dim.visible = false
	_frame.add_child(_next_dim)

	_notice = Label.new()
	_notice.position = Vector2(0.0, 684.0)
	_notice.size = Vector2(1280.0, 32.0)
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIStyle.style_outline_label(_notice, 24, Color(1.0, 0.85, 0.5))
	_notice.modulate.a = 0.0
	_root.add_child(_notice)


func _make_value_label() -> Label:
	var lbl := Label.new()
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIStyle.style_outline_label(lbl, 40)
	_frame.add_child(lbl)
	return lbl


func _place_label(lbl: Label, box: Rect2) -> void:
	lbl.position = box.position * _scale
	lbl.size = box.size * _scale


## Tombol transparan di atas tombol pada gambar (hover = menyala tipis).
func _make_hit_button(rect: Rect2, action: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.position = rect.position * _scale
	b.size = rect.size * _scale
	b.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("hover", UIStyle.make_box(Color(1, 1, 1, 0.18), Color(0, 0, 0, 0), 50, 0))
	b.add_theme_stylebox_override("pressed", UIStyle.make_box(Color(1, 1, 1, 0.3), Color(0, 0, 0, 0), 50, 0))
	b.pressed.connect(action)
	_frame.add_child(b)
	return b


func format_time(t: float) -> String:
	var total: int = int(t)
	return "%02d:%02d" % [total / 60, total % 60]


func _prepare(img_index: int, time_s: float, bananas: int, total_bananas: int) -> void:
	_img.texture = _tex[img_index]
	_place_label(_lbl_time, TIME_BOXES[img_index])
	_place_label(_lbl_bananas, BANANA_BOXES[img_index])
	_lbl_time.text = format_time(time_s)
	_lbl_bananas.text = "%d / %d" % [bananas, total_bananas]
	_root.visible = true
	_root.modulate.a = 0.0
	_frame.scale = Vector2(0.88, 0.88)


func _pop_in() -> void:
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_root, "modulate:a", 1.0, 0.3)
	tw.tween_property(_frame, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw.finished


func show_result(time_s: float, bananas: int, total_bananas: int, stars: int) -> void:
	stars = clampi(stars, 1, 3)
	_next_btn.disabled = false
	_next_dim.visible = false
	_prepare(1, time_s, bananas, total_bananas)
	Fx.sfx("ui_open")
	await _pop_in()
	_play(SFX_WIN)
	Fx.sfx("fanfare", -2.0)
	Fx.confetti(self)
	# bintang menyala satu per satu (gambar 1 -> 2 -> 3 bintang)
	for i in range(1, stars + 1):
		await get_tree().create_timer(0.55).timeout
		if i > 1:
			_img.texture = _tex[i]
			_place_label(_lbl_time, TIME_BOXES[i])
			_place_label(_lbl_bananas, BANANA_BOXES[i])
			_play(SFX_STAR)
			Fx.burst(self, Vector2(640.0, 250.0), Color(1.0, 0.88, 0.25), 18, 420.0, 0.6, 0.8, 350.0)
			Fx.sfx("sparkle")
			if i == 3:
				Fx.confetti(self)
			var p := create_tween()
			p.tween_property(_frame, "scale", Vector2(1.04, 1.04), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			p.tween_property(_frame, "scale", Vector2.ONE, 0.15)
		else:
			_play(SFX_STAR)
			Fx.burst(self, Vector2(640.0, 250.0), Color(1.0, 0.88, 0.25), 12, 320.0, 0.5, 0.7, 350.0)


## Layar LEVEL GAGAL (nyawa habis). Tombol Lanjut dimatikan.
func show_failed(time_s: float, bananas: int, total_bananas: int) -> void:
	_next_btn.disabled = true
	_next_dim.visible = true
	_prepare(0, time_s, bananas, total_bananas)
	Fx.sfx("ui_open")
	await _pop_in()
	_play(SFX_LOSE)
	Fx.sfx("lose")
	Fx.shake_node(_frame, 9.0, 0.45)


func show_notice(text: String) -> void:
	_notice.text = text
	_notice.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(2.5)
	tw.tween_property(_notice, "modulate:a", 0.0, 0.6)


func _play(stream: AudioStream) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
