extends Control

## Popup PENGATURAN di main menu (dibuat lewat kode).
## Tampilan memakai gambar desain "UI Pengaturan" (slider & saklar bawaan gambar sudah dihapus
## dari PNG-nya, lalu digantikan kontrol hidup yang digambar kode di posisi yang sama).
## Isi: slider Audio (musik), slider SFX, saklar Fullscreen, tombol Keluar (keluar game, ada
## konfirmasi; di web hanya menutup popup), tombol X untuk menutup.
## Dipakai lewat: var m := SettingsMenuScript.new(); add_child(m); m.open()

signal closed

const UIStyle = preload("res://scripts/ui/ui_style.gd")
const TEX_PANEL: Texture2D = preload("res://assets/ui/settings/ui_pengaturan.png")
const SFX_PREVIEW: AudioStream = preload("res://assets/audio/sfx/sfx_dialog.wav")

const EXIT_JS: String = """
(function () {
  try {
    if (document.fullscreenElement && document.exitFullscreen) { document.exitFullscreen(); }
  } catch (e) {}
  try { window.close(); } catch (e) {}
  setTimeout(function () {
    if (window.closed) { return; }
    if (window.history.length > 1) { window.history.back(); }
    else { window.location.replace('about:blank'); }
  }, 300);
})();
"""

# Koordinat dalam piksel GAMBAR desain (1672 x 941)
const IMG_SIZE: Vector2 = Vector2(1672.0, 941.0)
const IMG_CENTER: Vector2 = Vector2(837.0, 459.5)
const PANEL_SCALE: float = 0.63
const RECT_CLOSE: Rect2 = Rect2(1350.0, 93.0, 165.0, 146.0)
const RECT_EXIT: Rect2 = Rect2(583.0, 703.0, 521.0, 175.0)
const SLIDER_X: float = 670.0
const SLIDER_W: float = 572.0
const SLIDER_AUDIO_Y: float = 319.0
const SLIDER_SFX_Y: float = 453.0
const TOGGLE_CENTER: Vector2 = Vector2(969.0, 630.0)


## Slider volume (0..1, langkah 1% -> tampil sebagai angka 0-100) dengan gaya desain: lintasan cokelat, isian kuning, gagang bulat.
class VolumeSlider extends Control:
	signal value_changed(v: float)
	signal drag_ended

	const TRACK_L: float = 10.0
	const TRACK_H: float = 58.0
	const KNOB_R: float = 46.0
	const COL_OUTLINE_KNOB: Color = Color(0.23, 0.1, 0.05)

	var value: float = 0.5
	var _dragging: bool = false

	func _init() -> void:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func set_value_silent(v: float) -> void:
		value = clampf(v, 0.0, 1.0)
		queue_redraw()

	func _knob_x() -> float:
		var x0: float = TRACK_L + KNOB_R - 10.0
		var x1: float = size.x - TRACK_L - KNOB_R + 10.0
		return lerpf(x0, x1, value)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
			if event.pressed:
				_set_from_x(event.position.x)
			else:
				drag_ended.emit()
		elif event is InputEventMouseMotion and _dragging:
			_set_from_x(event.position.x)

	func _set_from_x(px: float) -> void:
		var x0: float = TRACK_L + KNOB_R - 10.0
		var x1: float = size.x - TRACK_L - KNOB_R + 10.0
		var v: float = snappedf(clampf((px - x0) / (x1 - x0), 0.0, 1.0), 0.01)
		if not is_equal_approx(v, value):
			value = v
			value_changed.emit(v)
			queue_redraw()

	func _draw() -> void:
		var cy: float = size.y * 0.5
		var w: float = size.x - TRACK_L * 2.0
		var r: float = TRACK_H * 0.5
		var sb := StyleBoxFlat.new()
		# bayangan lembut di bawah lintasan
		sb.bg_color = Color(0.92, 0.7, 0.43, 0.65)
		sb.set_corner_radius_all(int(r))
		draw_style_box(sb, Rect2(TRACK_L, cy - r + 9.0, w, TRACK_H))
		# garis tepi + lintasan
		sb = StyleBoxFlat.new()
		sb.bg_color = Color(0.23, 0.1, 0.05)
		sb.set_corner_radius_all(int(r))
		draw_style_box(sb, Rect2(TRACK_L, cy - r, w, TRACK_H))
		sb = StyleBoxFlat.new()
		sb.bg_color = Color(0.43, 0.27, 0.21)
		sb.set_corner_radius_all(int(r - 6.0))
		draw_style_box(sb, Rect2(TRACK_L + 6.0, cy - r + 6.0, w - 12.0, TRACK_H - 12.0))
		# isian kuning sampai gagang
		var kx: float = _knob_x()
		var fill_w: float = kx - (TRACK_L + 6.0)
		if fill_w > 4.0:
			sb = StyleBoxFlat.new()
			sb.bg_color = Color(1.0, 0.7, 0.05)
			sb.set_corner_radius_all(int(r - 6.0))
			draw_style_box(sb, Rect2(TRACK_L + 6.0, cy - r + 6.0, fill_w, TRACK_H - 12.0))
			sb = StyleBoxFlat.new()
			sb.bg_color = Color(1.0, 0.86, 0.3, 0.9)
			sb.set_corner_radius_all(6)
			draw_style_box(sb, Rect2(TRACK_L + 18.0, cy - r + 11.0, maxf(fill_w - 28.0, 2.0), 10.0))
		# gagang
		draw_circle(Vector2(kx + 2.0, cy + 8.0), KNOB_R, Color(0.92, 0.7, 0.43, 0.6))
		draw_circle(Vector2(kx, cy), KNOB_R, COL_OUTLINE_KNOB)
		draw_circle(Vector2(kx, cy), KNOB_R - 6.0, Color(1.0, 0.66, 0.05))
		draw_circle(Vector2(kx, cy - 4.0), KNOB_R - 12.0, Color(1.0, 0.76, 0.12))
		draw_circle(Vector2(kx - 12.0, cy - 14.0), 9.0, Color(1.0, 1.0, 0.9, 0.85))
		# angka 0-100 di gagang
		var txt: String = str(int(round(value * 100.0)))
		var font: Font = get_theme_default_font()
		var fs: int = 38 if txt.length() < 3 else 31
		var tsz: Vector2 = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fs)
		var tp := Vector2(kx - tsz.x * 0.5, cy + tsz.y * 0.32)
		draw_string_outline(font, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, Color(0.5, 0.25, 0.02))
		draw_string(font, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1))


## Saklar hijau (nyala) / abu-abu (mati) dengan gagang putih.
class ToggleSwitch extends Control:
	signal toggled_by_user(on: bool)

	var on: bool = false

	func _init() -> void:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func set_on_silent(v: bool) -> void:
		on = v
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			on = not on
			queue_redraw()
			toggled_by_user.emit(on)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var r: float = h * 0.5
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.92, 0.7, 0.43, 0.65)
		sb.set_corner_radius_all(int(r))
		draw_style_box(sb, Rect2(0.0, 8.0, w, h))
		sb = StyleBoxFlat.new()
		sb.bg_color = Color(0.1, 0.45, 0.12) if on else Color(0.42, 0.33, 0.27)
		sb.set_corner_radius_all(int(r))
		draw_style_box(sb, Rect2(0.0, 0.0, w, h))
		sb = StyleBoxFlat.new()
		sb.bg_color = Color(0.36, 0.8, 0.2) if on else Color(0.72, 0.66, 0.58)
		sb.set_corner_radius_all(int(r - 8.0))
		draw_style_box(sb, Rect2(8.0, 8.0, w - 16.0, h - 16.0))
		var kr: float = r - 6.0
		var kx: float = w - r if on else r
		draw_circle(Vector2(kx, r + 2.0), kr, Color(0.1, 0.1, 0.1, 0.18))
		draw_circle(Vector2(kx, r), kr, Color(0.93, 0.88, 0.86))
		draw_circle(Vector2(kx, r), kr - 5.0, Color(0.99, 0.97, 0.96))


var _confirm_layer: Control
var _sld_audio: VolumeSlider
var _sld_sfx: VolumeSlider
var _toggle_full: ToggleSwitch
var _sfx_preview: AudioStreamPlayer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()
	_sfx_preview = AudioStreamPlayer.new()
	_sfx_preview.stream = SFX_PREVIEW
	add_child(_sfx_preview)
	DisplaySettings.fullscreen_changed.connect(_on_fullscreen_changed)


func open() -> void:
	_center_stage()
	_confirm_layer.visible = false
	_sld_audio.set_value_silent(AudioSettings.music_volume)
	_sld_sfx.set_value_silent(AudioSettings.sfx_volume)
	_refresh_fullscreen()
	visible = true
	Fx.sfx("ui_open")
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.18)


func close() -> void:
	_confirm_layer.visible = false
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	# Esc: tutup konfirmasi dulu kalau sedang tampil, kalau tidak -> tutup pengaturan
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _confirm_layer.visible:
			_confirm_layer.visible = false
		else:
			close()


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

	# Slider Audio (musik) & SFX
	_sld_audio = _make_slider(SLIDER_AUDIO_Y, AudioSettings.music_volume)
	_sld_audio.value_changed.connect(func(v: float) -> void: AudioSettings.set_music_volume(v))
	stage.add_child(_sld_audio)

	_sld_sfx = _make_slider(SLIDER_SFX_Y, AudioSettings.sfx_volume)
	_sld_sfx.value_changed.connect(func(v: float) -> void: AudioSettings.set_sfx_volume(v))
	# bunyikan contoh SFX setelah slider dilepas supaya anak tahu seberapa kerasnya
	_sld_sfx.drag_ended.connect(func() -> void: _sfx_preview.play())
	stage.add_child(_sld_sfx)

	# Saklar Fullscreen
	_toggle_full = ToggleSwitch.new()
	_toggle_full.size = Vector2(228.0, 110.0)
	_toggle_full.position = TOGGLE_CENTER - _toggle_full.size * 0.5
	_toggle_full.toggled_by_user.connect(func(v: bool) -> void: DisplaySettings.set_fullscreen(v))
	stage.add_child(_toggle_full)

	# Tombol X & Keluar (area klik transparan di atas gambar tombol)
	var btn_close := _make_hit_button(RECT_CLOSE, 78)
	btn_close.pressed.connect(close)
	stage.add_child(btn_close)

	var btn_exit := _make_hit_button(RECT_EXIT, 70)
	btn_exit.pressed.connect(_on_exit_pressed)
	stage.add_child(btn_exit)

	_build_confirm()
	_refresh_fullscreen()


func _make_slider(center_y: float, start_value: float) -> VolumeSlider:
	var s := VolumeSlider.new()
	s.size = Vector2(SLIDER_W, 110.0)
	s.position = Vector2(SLIDER_X, center_y - s.size.y * 0.5)
	s.set_value_silent(start_value)
	return s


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


func _on_exit_pressed() -> void:
	# Web maupun aplikasi: tanya dulu, baru keluar
	_confirm_layer.visible = true


## Keluar dari game. Aplikasi/desktop -> quit(). Web -> tutup tab; kalau browser menolak
## (tab yang dibuka manual tidak boleh ditutup lewat script) -> kembali ke halaman sebelumnya,
## atau halaman kosong kalau tidak ada.
func _do_exit() -> void:
	if OS.has_feature("web"):
		AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), true) # musik langsung senyap
		JavaScriptBridge.eval(EXIT_JS, true)
	else:
		get_tree().quit()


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

	var lbl := Label.new()
	lbl.text = "Yakin ingin keluar dari game?"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 34)
	lbl.add_theme_color_override("font_color", UIStyle.BROWN)
	vbox.add_child(lbl)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	vbox.add_child(row)

	var btn_no := _make_button("Batal")
	btn_no.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_no.pressed.connect(func() -> void: _confirm_layer.visible = false)
	row.add_child(btn_no)

	var btn_yes := _make_button("Ya")
	btn_yes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_yes.pressed.connect(_do_exit)
	row.add_child(btn_yes)


# ---------------------------------------------------------------------------
# Layar penuh
# ---------------------------------------------------------------------------

func _on_fullscreen_changed(_is_full: bool) -> void:
	_refresh_fullscreen()


func _refresh_fullscreen() -> void:
	if _toggle_full == null:
		return
	_toggle_full.set_on_silent(DisplaySettings.is_fullscreen())


func _make_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 58)
	UIStyle.style_button(b, 28)
	return b
