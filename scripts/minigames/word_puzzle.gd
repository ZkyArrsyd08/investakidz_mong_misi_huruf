extends CanvasLayer

## Minigame menyusun kata (default HUTAN) dengan drag & drop.
## Level lain cukup memanggil configure() sebelum add_child() (lihat level_2.gd).
## Huruf benar -> menetap di slot. Huruf salah -> kembali ke posisi awal.
## Sinyal finished(success): true kalau tersusun benar, false kalau pemain menutup minigame.

signal finished(success: bool)

const UIStyle = preload("res://scripts/ui/ui_style.gd")
const TEX_PANEL: Texture2D = preload("res://assets/levels/level_1/ui/a3353865-a1ba-4baa-a8e4-669bee49ffd6 1.png")
const TILE_TEX: Dictionary = {
	"H": preload("res://assets/levels/level_1/ui/Glossy Cartoon Letter H Tile 2.png"),
	"U": preload("res://assets/levels/level_1/ui/Glossy Orange U Letter Tile 2.png"),
	"T": preload("res://assets/levels/level_1/ui/Glossy Chocolate T Game Tile 2.png"),
	"A": preload("res://assets/levels/level_1/ui/Glossy Cartoon Letter A Tile 2.png"),
	"N": preload("res://assets/levels/level_1/ui/Glossy Candy-Style Letter N Tile 2.png"),
}
const SFX_CORRECT: AudioStream = preload("res://assets/audio/sfx/sfx_correct.wav")
const SFX_WRONG: AudioStream = preload("res://assets/audio/sfx/sfx_wrong.wav")
const SFX_WIN: AudioStream = preload("res://assets/audio/sfx/sfx_win.wav")

# ---- Konfigurasi (default = Level 1 / HUTAN, 5 slot) ----
var WORD: String = "HUTAN"
var tile_tex: Dictionary = TILE_TEX
var panel_tex: Texture2D = TEX_PANEL
var PANEL_W: float = 980.0
var PANEL_H: float = 384.5
var PANEL_POS: Vector2 = Vector2(150.0, 62.0)
# posisi tengah slot pada gambar panel (dinormalisasi terhadap lebar/tinggi panel)
var SLOT_NX: Array = [0.1608, 0.3295, 0.4992, 0.6694, 0.8396]
var SLOT_NY: float = 0.6235
var TILE_SIZE: float = 140.0
var LETTER_SCALE: Dictionary = {} # skala manual per huruf dari cfg "letter_scale" (1.0 = normal)
const VISIBLE_FILL: float = 0.8 # tinggi huruf yang terlihat = 80% kotak
var TILE_PITCH: float = 175.0 # jarak antar huruf acak di bagian bawah
var SLOT_SNAP_DIST: float = 105.0
var HINT_Y: float = 462.0
var TILES_Y: float = 515.0
var CANCEL_Y: float = 668.0


## Ganti kata / gambar / tata letak. Panggil SEBELUM add_child().
## cfg: word, tile_tex, panel_tex, panel_w, panel_h, panel_pos, slot_nx, slot_ny,
##      tile_size, tile_pitch, snap_dist, hint_y, tiles_y, cancel_y
func configure(cfg: Dictionary) -> void:
	WORD = cfg.get("word", WORD)
	tile_tex = cfg.get("tile_tex", tile_tex)
	panel_tex = cfg.get("panel_tex", panel_tex)
	PANEL_W = cfg.get("panel_w", PANEL_W)
	PANEL_H = cfg.get("panel_h", PANEL_H)
	PANEL_POS = cfg.get("panel_pos", PANEL_POS)
	SLOT_NX = cfg.get("slot_nx", SLOT_NX)
	SLOT_NY = cfg.get("slot_ny", SLOT_NY)
	TILE_SIZE = cfg.get("tile_size", TILE_SIZE)
	LETTER_SCALE = cfg.get("letter_scale", {})
	TILE_PITCH = cfg.get("tile_pitch", TILE_PITCH)
	SLOT_SNAP_DIST = cfg.get("snap_dist", SLOT_SNAP_DIST)
	HINT_Y = cfg.get("hint_y", HINT_Y)
	TILES_Y = cfg.get("tiles_y", TILES_Y)
	CANCEL_Y = cfg.get("cancel_y", CANCEL_Y)


var _root: Control
var _panel: TextureRect
var _tiles: Array = []
var _slot_centers: Array = []
var _slot_filled: Array = []
var _placed: int = 0
var _drag: TextureRect = null
var _drag_off: Vector2 = Vector2.ZERO
var _finished: bool = false
var _btn_cancel: Button
var _hint: Label


func _ready() -> void:
	layer = 6
	_slot_filled.resize(WORD.length())
	_slot_filled.fill(false)
	_build()
	_root.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 1.0, 0.25)
	Fx.sfx("ui_open")


func _build() -> void:
	_root = Control.new()
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP # blok klik ke game di belakang

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Lapisan gelap melebar ke kiri-kanan: layer ini digeser ke tengah oleh ViewFit di layar lebar (HP),
	# supaya tidak ada strip terang di pinggir layar.
	dim.offset_left = -4000.0
	dim.offset_right = 4000.0

	# Panel: ukuran asli gambar dijaga (tidak di-stretch), dimuat muat di kotak PANEL_W x PANEL_H, di tengah.
	var tex_sz: Vector2 = panel_tex.get_size()
	var sc: float = minf(PANEL_W / maxf(tex_sz.x, 1.0), PANEL_H / maxf(tex_sz.y, 1.0))
	var panel_size: Vector2 = tex_sz * sc
	var panel_at: Vector2 = PANEL_POS + (Vector2(PANEL_W, PANEL_H) - panel_size) * 0.5
	_panel = TextureRect.new()
	_panel.texture = panel_tex
	_panel.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_panel.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_panel.position = panel_at
	_panel.size = panel_size
	_panel.pivot_offset = panel_size * 0.5
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_panel)

	# Posisi slot dihitung dari area panel yang sebenarnya (sudah proporsional)
	for i in WORD.length():
		_slot_centers.append(panel_at + Vector2(float(SLOT_NX[i]) * panel_size.x, SLOT_NY * panel_size.y))

	_hint = Label.new()
	_hint.text = "Seret setiap huruf ke kotak yang benar"
	_hint.position = Vector2(0.0, HINT_Y)
	_hint.size = Vector2(1280.0, 44.0)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIStyle.style_outline_label(_hint, 30)
	_root.add_child(_hint)

	# Huruf diacak (dipastikan bukan urutan kata aslinya)
	var order: Array = []
	for ch in WORD:
		order.append(ch)
	order.shuffle()
	while _join(order) == WORD:
		order.shuffle()

	for i in order.size():
		var letter: String = order[i]
		var tile := TextureRect.new()
		tile.texture = tile_tex[letter]
		tile.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tile.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tile.size = Vector2(TILE_SIZE, TILE_SIZE)
		tile.pivot_offset = Vector2(TILE_SIZE, TILE_SIZE) * 0.5
		var home := Vector2(640.0 + (float(i) - (order.size() - 1) * 0.5) * TILE_PITCH - TILE_SIZE * 0.5, TILES_Y)
		tile.position = home
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.set_meta("letter", letter)
		var m: float = _letter_scale(letter, tile.texture)
		tile.scale = Vector2(m, m)
		tile.set_meta("base", Vector2(m, m))
		tile.set_meta("home", home)
		tile.set_meta("locked", false)
		_root.add_child(tile)
		_tiles.append(tile)

	_btn_cancel = Button.new()
	_btn_cancel.text = "Nanti dulu"
	_btn_cancel.position = Vector2(540.0, CANCEL_Y)
	_btn_cancel.size = Vector2(200.0, 44.0)
	UIStyle.style_button(_btn_cancel, 22)
	_btn_cancel.pressed.connect(_on_cancel)
	_root.add_child(_btn_cancel)


## Skala tile per huruf: tinggi gambar yang terlihat (tanpa area transparan) dibuat sama.
func _letter_scale(letter: String, tex: Texture2D) -> float:
	var manual: float = float(LETTER_SCALE.get(letter, 1.0))
	if tex == null:
		return manual
	var img: Image = tex.get_image()
	if img == null or img.get_used_rect().size.y <= 0:
		return manual
	var fit: float = TILE_SIZE / float(max(tex.get_width(), tex.get_height()))
	var vis_h: float = float(img.get_used_rect().size.y) * fit
	return manual * (TILE_SIZE * VISIBLE_FILL / vis_h)


func _join(arr: Array) -> String:
	var s: String = ""
	for item in arr:
		s += str(item)
	return s


func _input(event: InputEvent) -> void:
	if _finished:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if _try_pick(event.position):
				get_viewport().set_input_as_handled()
		elif _drag != null:
			_drop()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _drag != null:
		_drag.position = event.position + _drag_off
		get_viewport().set_input_as_handled()


func _try_pick(pos: Vector2) -> bool:
	for i in range(_tiles.size() - 1, -1, -1):
		var tile: TextureRect = _tiles[i]
		if tile.get_meta("locked"):
			continue
		if Rect2(tile.position, tile.size).has_point(pos):
			_kill_tile_tween(tile)
			_drag = tile
			_drag_off = tile.position - pos
			tile.z_index = 10
			Fx.sfx("tile_pop", 0.0, randf_range(0.95, 1.1))
			var tw := create_tween()
			tw.tween_property(tile, "scale", tile.get_meta("base") * 1.1, 0.08)
			return true
	return false


func _kill_tile_tween(tile: TextureRect) -> void:
	if tile.has_meta("tw"):
		var old: Tween = tile.get_meta("tw")
		if old and old.is_valid():
			old.kill()


func _drop() -> void:
	var tile: TextureRect = _drag
	_drag = null
	tile.z_index = 0
	var center: Vector2 = tile.position + tile.size * 0.5
	var best: int = -1
	var best_d: float = 1.0e9
	for i in _slot_centers.size():
		var d: float = center.distance_to(_slot_centers[i])
		if d < best_d:
			best_d = d
			best = i
	var letter: String = tile.get_meta("letter")
	if best_d > SLOT_SNAP_DIST:
		_send_home(tile)
		return
	if WORD[best] == letter and not _slot_filled[best]:
		_place(tile, best)
	else:
		_wrong(tile)


func _place(tile: TextureRect, slot: int) -> void:
	_slot_filled[slot] = true
	_placed += 1
	tile.set_meta("locked", true)
	tile.z_index = 1
	_play(SFX_CORRECT)
	Fx.sfx("tile_place")
	Fx.ring(_root, _slot_centers[slot], Color(0.6, 1.0, 0.6, 0.9), 70.0, 0.4)
	Fx.burst(_root, _slot_centers[slot], Color(1.0, 0.92, 0.35), 10, 220.0, 0.4, 0.55, 300.0)
	var target: Vector2 = _slot_centers[slot] - tile.size * 0.5
	var tw := create_tween()
	tile.set_meta("tw", tw)
	tw.tween_property(tile, "position", target, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(tile, "scale", tile.get_meta("base") * 1.2, 0.12)
	tw.tween_property(tile, "scale", tile.get_meta("base"), 0.12)
	if _placed >= WORD.length():
		_victory()


func _wrong(tile: TextureRect) -> void:
	_play(SFX_WRONG)
	Fx.shake_node(_panel, 6.0, 0.25)
	_kill_tile_tween(tile)
	var home: Vector2 = tile.get_meta("home")
	var tw := create_tween()
	tile.set_meta("tw", tw)
	tw.tween_property(tile, "modulate", Color(1.0, 0.45, 0.45), 0.06)
	tw.tween_property(tile, "scale", tile.get_meta("base"), 0.06)
	tw.tween_property(tile, "modulate", Color.WHITE, 0.2)
	tw.parallel().tween_property(tile, "position", home, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _send_home(tile: TextureRect) -> void:
	_kill_tile_tween(tile)
	var home: Vector2 = tile.get_meta("home")
	var tw := create_tween()
	tile.set_meta("tw", tw)
	tw.tween_property(tile, "scale", tile.get_meta("base"), 0.1)
	tw.parallel().tween_property(tile, "position", home, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _victory() -> void:
	_finished = true
	_btn_cancel.visible = false
	_hint.text = "Hebat! Kata %s berhasil disusun!" % WORD
	await get_tree().create_timer(0.35).timeout
	_play(SFX_WIN)
	Fx.confetti(self)
	Fx.sfx("fanfare", -3.0)
	# huruf melompat bergantian
	var tw := create_tween()
	for tile in _tiles:
		tw.tween_property(tile, "scale", tile.get_meta("base") * 1.3, 0.10).set_trans(Tween.TRANS_BACK)
		tw.tween_property(tile, "scale", tile.get_meta("base"), 0.10)
	var tw2 := create_tween()
	tw2.tween_property(_panel, "scale", Vector2(1.04, 1.04), 0.25).set_trans(Tween.TRANS_BACK)
	tw2.tween_property(_panel, "scale", Vector2.ONE, 0.25)
	var last: int = _slot_centers.size() - 1
	_burst(_slot_centers[0] + Vector2(-60.0, -40.0))
	_burst(_slot_centers[int(last * 0.5)] + Vector2(0.0, -80.0))
	_burst(_slot_centers[last] + Vector2(60.0, -40.0))
	await get_tree().create_timer(1.7).timeout
	var tw3 := create_tween()
	tw3.tween_property(_root, "modulate:a", 0.0, 0.3)
	await tw3.finished
	finished.emit(true)


func _burst(pos: Vector2) -> void:
	var p := CPUParticles2D.new()
	p.position = pos
	p.amount = 36
	p.lifetime = 1.0
	p.one_shot = true
	p.explosiveness = 0.95
	p.direction = Vector2(0.0, -1.0)
	p.spread = 180.0
	p.initial_velocity_min = 140.0
	p.initial_velocity_max = 340.0
	p.gravity = Vector2(0.0, 420.0)
	p.scale_amount_min = 5.0
	p.scale_amount_max = 9.0
	p.color = Color(1.0, 0.85, 0.2)
	p.emitting = true
	add_child(p)


func _on_cancel() -> void:
	if _finished:
		return
	_finished = true
	finished.emit(false)


func _play(stream: AudioStream) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
