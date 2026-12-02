extends Control

## Menu PAUSE (dibuat lewat kode, sama seperti dialog_ui / level_result).
## Tampilan memakai gambar desain "UI Pause"; kode hanya menempelkan area klik di atas
## tombol Lanjutkan / Restart / Menu Utama / X. Restart & Menu Utama ada konfirmasi.
## (Pengaturan volume Audio/SFX sekarang ada di popup Pengaturan di menu utama, sesuai desain.)
## Dipakai lewat: add_child(PauseMenuScript.new()) di dalam CanvasLayer HUD.

signal resume_pressed
signal restart_confirmed
signal menu_confirmed

const UIStyle = preload("res://scripts/ui/ui_style.gd")
const TEX_PANEL: Texture2D = preload("res://assets/ui/pause/ui_pause.png")

# Koordinat dalam piksel GAMBAR desain (1672 x 941)
const IMG_SIZE: Vector2 = Vector2(1672.0, 941.0)
const IMG_CENTER: Vector2 = Vector2(835.5, 461.0) # pusat isi panel pada gambar
const PANEL_SCALE: float = 0.66
const RECT_RESUME: Rect2 = Rect2(480.0, 282.0, 725.0, 148.0)
const RECT_RESTART: Rect2 = Rect2(480.0, 468.0, 725.0, 150.0)
const RECT_MENU: Rect2 = Rect2(480.0, 652.0, 725.0, 160.0)
const RECT_CLOSE: Rect2 = Rect2(1244.0, 89.0, 156.0, 156.0)

var _confirm_layer: Control
var _confirm_label: Label
var _confirm_action: Callable


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # tetap bisa diklik saat game di-pause
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func open() -> void:
	_center_stage()
	_confirm_layer.visible = false
	visible = true
	Fx.sfx("ui_open")
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.18)


func close() -> void:
	_confirm_layer.visible = false
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	# Esc: tutup konfirmasi dulu kalau sedang tampil, kalau tidak -> lanjutkan game
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _confirm_layer.visible:
			_confirm_layer.visible = false
		else:
			resume_pressed.emit()


# ---------------------------------------------------------------------------
# Susunan UI
# ---------------------------------------------------------------------------

var _stage: Control


## Taruh panel tepat di tengah layar, berapa pun lebar/tinggi layarnya (HP 20:9, tablet, desktop).
func _center_stage() -> void:
	if _stage == null:
		return
	var vp: Vector2 = size if size.x > 1.0 and size.y > 1.0 else Vector2(1280.0, 720.0)
	_stage.scale = Vector2(PANEL_SCALE, PANEL_SCALE)
	_stage.position = vp * 0.5 - IMG_CENTER * PANEL_SCALE


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Stage seukuran gambar desain, diskalakan & ditaruh supaya isi panel tepat di tengah layar
	var stage := Control.new()
	stage.size = IMG_SIZE
	stage.scale = Vector2(PANEL_SCALE, PANEL_SCALE)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)
	_stage = stage
	_center_stage()
	if not resized.is_connected(_center_stage):
		resized.connect(_center_stage) # layar berubah (putar HP, fullscreen) -> panel tetap di tengah

	var panel := TextureRect.new()
	panel.texture = TEX_PANEL
	panel.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	panel.stretch_mode = TextureRect.STRETCH_SCALE
	panel.size = IMG_SIZE
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(panel)

	var btn_resume := _make_hit_button(RECT_RESUME, 70)
	btn_resume.pressed.connect(func() -> void: resume_pressed.emit())
	stage.add_child(btn_resume)

	var btn_restart := _make_hit_button(RECT_RESTART, 70)
	btn_restart.pressed.connect(_ask_confirm.bind("Yakin ingin restart?", func() -> void: restart_confirmed.emit()))
	stage.add_child(btn_restart)

	var btn_menu := _make_hit_button(RECT_MENU, 70)
	btn_menu.pressed.connect(_ask_confirm.bind("Yakin ingin kembali ke menu utama?", func() -> void: menu_confirmed.emit()))
	stage.add_child(btn_menu)

	var btn_close := _make_hit_button(RECT_CLOSE, 78)
	btn_close.pressed.connect(func() -> void: resume_pressed.emit())
	stage.add_child(btn_close)

	_build_confirm()


## Tombol transparan di atas gambar tombol desain (sedikit bersinar saat disorot).
func _make_hit_button(rect: Rect2, radius: int) -> Button:
	var btn := Button.new()
	btn.position = rect.position
	btn.size = rect.size
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	var empty := StyleBoxEmpty.new()
	btn.add_theme_stylebox_override("normal", empty)
	btn.add_theme_stylebox_override("focus", empty)
	btn.add_theme_stylebox_override("disabled", empty)
	btn.add_theme_stylebox_override("hover", UIStyle.make_box(Color(1, 1, 1, 0.18), Color(0, 0, 0, 0), radius, 0))
	btn.add_theme_stylebox_override("pressed", UIStyle.make_box(Color(0, 0, 0, 0.18), Color(0, 0, 0, 0), radius, 0))
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return btn


func _build_confirm() -> void:
	_confirm_layer = Control.new()
	_confirm_layer.visible = false
	_confirm_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_confirm_layer)
	_confirm_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_confirm_layer.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	_confirm_layer.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	var sb := UIStyle.make_box(Color(1.0, 0.93, 0.74), UIStyle.ORANGE, 24, 6)
	sb.set_content_margin_all(28)
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.custom_minimum_size = Vector2(440, 0)
	vbox.add_theme_constant_override("separation", 22)
	panel.add_child(vbox)

	_confirm_label = Label.new()
	_confirm_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_label.add_theme_font_size_override("font_size", 34)
	_confirm_label.add_theme_color_override("font_color", UIStyle.BROWN)
	vbox.add_child(_confirm_label)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	vbox.add_child(row)

	var btn_no := _make_button("Batal")
	btn_no.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_no.pressed.connect(func() -> void: _confirm_layer.visible = false)
	row.add_child(btn_no)

	var btn_yes := _make_button("Ya")
	btn_yes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_yes.pressed.connect(_on_confirm_yes)
	row.add_child(btn_yes)


func _ask_confirm(message: String, action: Callable) -> void:
	_confirm_label.text = message
	_confirm_action = action
	_confirm_layer.visible = true


func _on_confirm_yes() -> void:
	_confirm_layer.visible = false
	if _confirm_action.is_valid():
		_confirm_action.call()


# ---------------------------------------------------------------------------
# Helper kecil (dipakai dialog konfirmasi)
# ---------------------------------------------------------------------------

func _make_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 58)
	UIStyle.style_button(b, 28)
	return b
