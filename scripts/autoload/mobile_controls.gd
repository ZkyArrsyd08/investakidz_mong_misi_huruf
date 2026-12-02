extends CanvasLayer

## Autoload "MobileControls": tombol layar sentuh untuk HP / tablet.
## Muncul otomatis HANYA di layar sentuh dan HANYA saat bermain di Level 1-4
## (tersembunyi saat cutscene, dialog, minigame, pause, dan layar hasil).
##
##   Kiri bawah  : tombol mundur (kiri) & maju (kanan)
##   Kanan bawah : tombol LOMPAT (besar) + tombol E (bicara / buka benda)
##
## Memakai multi-touch: bisa menahan "maju" sambil menekan "lompat".
## Tombol mengirim aksi yang sama dengan keyboard (move_left, move_right, jump, interact),
## jadi skrip pemain & level tidak perlu diubah.

const LEVEL_FILES: Array = ["level_1.tscn", "level_2.tscn", "level_3.tscn", "level_4.tscn"]
const HIT_PADDING: float = 16.0

## Posisi tombol relatif ke tepi layar (ax/ay: 0 = kiri/atas, 1 = kanan/bawah),
## jadi tetap menempel di pojok walau layar HP sangat lebar.
const BUTTONS: Array = [
	{"action": "move_left", "ax": 0.0, "x": 100.0, "ay": 1.0, "y": -112.0, "radius": 58.0},
	{"action": "move_right", "ax": 0.0, "x": 236.0, "ay": 1.0, "y": -112.0, "radius": 58.0},
	{"action": "jump", "ax": 1.0, "x": -104.0, "ay": 1.0, "y": -120.0, "radius": 74.0},
	{"action": "interact", "ax": 1.0, "x": -236.0, "ay": 1.0, "y": -84.0, "radius": 48.0},
]

var _canvas: Control
var _fingers: Dictionary = {} # index jari -> nama aksi
var _pressed: Dictionary = {} # nama aksi -> sedang ditekan?
var _touch_seen: bool = false


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.visible = false
	add_child(_canvas)
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_draw_buttons)
	get_viewport().size_changed.connect(_canvas.queue_redraw)


func _process(_delta: float) -> void:
	var show_now: bool = _should_show()
	if show_now != _canvas.visible:
		_canvas.visible = show_now
		if not show_now:
			_release_all()


func _should_show() -> bool:
	if not (_touch_seen or DisplayServer.is_touchscreen_available()):
		return false
	if get_tree().paused:
		return false
	var sc: Node = get_tree().current_scene
	if sc == null:
		return false
	var is_level: bool = false
	for f in LEVEL_FILES:
		if sc.scene_file_path.ends_with(f):
			is_level = true
			break
	if not is_level:
		return false
	if bool(sc.get("_busy")) or bool(sc.get("level_finished")) or bool(sc.get("game_lost")):
		return false
	return true


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		_touch_seen = true
		if not _canvas.visible:
			return
		if t.pressed:
			var a: String = _hit(t.position)
			if a != "":
				_fingers[t.index] = a
		else:
			_fingers.erase(t.index)
		_sync()
	elif event is InputEventScreenDrag and _canvas.visible:
		var d := event as InputEventScreenDrag
		if _fingers.has(d.index):
			var a2: String = _hit(d.position)
			if a2 == "":
				_fingers.erase(d.index)
			else:
				_fingers[d.index] = a2
			_sync()


func _btn_pos(b: Dictionary) -> Vector2:
	var vs: Vector2 = get_viewport().get_visible_rect().size
	return Vector2(vs.x * float(b["ax"]) + float(b["x"]), vs.y * float(b["ay"]) + float(b["y"]))


func _hit(pos: Vector2) -> String:
	for b in BUTTONS:
		if pos.distance_to(_btn_pos(b)) <= float(b["radius"]) + HIT_PADDING:
			return str(b["action"])
	return ""


func _sync() -> void:
	var want: Dictionary = {}
	for a in _fingers.values():
		want[a] = true
	for b in BUTTONS:
		var act: String = b["action"]
		var on: bool = want.has(act)
		if on != bool(_pressed.get(act, false)):
			_pressed[act] = on
			var ev := InputEventAction.new()
			ev.action = act
			ev.pressed = on
			ev.strength = 1.0 if on else 0.0
			Input.parse_input_event(ev)
	_canvas.queue_redraw()


func _release_all() -> void:
	_fingers.clear()
	_sync()


func _draw_buttons() -> void:
	var font: Font = ThemeDB.fallback_font
	for b in BUTTONS:
		var act: String = b["action"]
		var c: Vector2 = _btn_pos(b)
		var r: float = b["radius"]
		var on: bool = bool(_pressed.get(act, false))
		var fill := Color(0.13, 0.16, 0.36, 0.42)
		if act == "jump":
			fill = Color(0.95, 0.62, 0.12, 0.5)
		elif act == "interact":
			fill = Color(0.25, 0.7, 0.95, 0.5)
		if on:
			fill = fill.lightened(0.35)
			fill.a = 0.85
		var rr: float = r * (0.94 if on else 1.0)
		_canvas.draw_circle(c, rr, fill)
		_canvas.draw_arc(c, rr, 0.0, TAU, 48, Color(1, 1, 1, 0.85), 4.0, true)
		var white := Color(1, 1, 1, 0.95)
		match act:
			"move_left":
				_canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(-26, 0), c + Vector2(14, -28), c + Vector2(14, 28)]), white)
			"move_right":
				_canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(26, 0), c + Vector2(-14, -28), c + Vector2(-14, 28)]), white)
			"jump":
				_canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -34), c + Vector2(-34, 20), c + Vector2(34, 20)]), white)
			"interact":
				_canvas.draw_string(font, c + Vector2(-r, 14.0), "E", HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 42, white)
