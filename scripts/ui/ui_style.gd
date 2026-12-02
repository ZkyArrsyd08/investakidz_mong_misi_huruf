extends RefCounted

## Helper gaya UI (tombol & label) agar tampilan konsisten dengan tema kayu/hutan.
## Dipakai lewat: const UIStyle = preload("res://scripts/ui/ui_style.gd")

const BROWN: Color = Color(0.35, 0.13, 0.04)
const CREAM: Color = Color(1.0, 0.95, 0.8)
const ORANGE: Color = Color(0.92, 0.52, 0.16)

## Nama pendamping Mong (sosok siluet dari prolog) yang tampil di kotak dialog.
const COMPANION_NAME: String = "Sosok Misterius"


static func make_box(bg: Color, border: Color = ORANGE, radius: int = 16, border_w: int = 4) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(8)
	return sb


static func style_button(btn: Button, font_size: int = 24) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", BROWN)
	btn.add_theme_color_override("font_hover_color", BROWN)
	btn.add_theme_color_override("font_pressed_color", BROWN)
	btn.add_theme_color_override("font_disabled_color", Color(0.5, 0.4, 0.3))
	btn.add_theme_stylebox_override("normal", make_box(Color(1.0, 0.93, 0.74)))
	btn.add_theme_stylebox_override("hover", make_box(Color(1.0, 0.98, 0.86)))
	btn.add_theme_stylebox_override("pressed", make_box(Color(0.98, 0.82, 0.5)))
	btn.add_theme_stylebox_override("disabled", make_box(Color(0.85, 0.8, 0.7)))


static func style_outline_label(lbl: Label, font_size: int, color: Color = CREAM) -> void:
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.25, 0.09, 0.02))
	lbl.add_theme_constant_override("outline_size", 8)
