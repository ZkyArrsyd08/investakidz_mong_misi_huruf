extends Node

## Autoload "Fx": pusat efek suara & efek visual game.
##
##  SUARA
##    Fx.sfx("land")                      -> mainkan SFX (otomatis masuk bus SFX)
##    Fx.sfx_var("step", -4.0)            -> SFX dengan pitch acak sedikit (biar tidak monoton)
##    Fx.sfx_throttled("step", 180)       -> SFX yang tidak boleh terlalu sering
##    Fx.make_bgm(parent, "bgm_level_2")  -> pemutar BGM looping (bus Music), fade-in
##    Fx.make_ambience(parent, "amb_cave")-> suasana latar looping
##    Semua tombol (Button / TextureButton) otomatis dapat bunyi hover + klik.
##
##  VISUAL
##    Fx.burst / Fx.ring / Fx.dust / Fx.float_text / Fx.confetti / Fx.shake_node /
##    Fx.shake_camera / Fx.flash / Fx.ambient(parent, "forest"|"cave"|"sea"|"space")

const SFX_DIR: String = "res://assets/audio/sfx/"
const BGM_DIR: String = "res://assets/audio/bgm/"
const AMB_DIR: String = "res://assets/audio/amb/"

## Volume dasar (dB) tiap SFX supaya seimbang dengan SFX bawaan game.
const SFX_VOL: Dictionary = {
	"ui_hover": -16.0, "ui_click": -7.0, "ui_back": -7.0, "ui_open": -8.0, "ui_close": -8.0,
	"ui_start": -5.0, "whoosh": -9.0, "page": -10.0, "step": -17.0, "land": -9.0, "dust": -14.0,
	"stomp": -5.0, "enemy_pop": -7.0, "hurt": -5.0, "respawn": -7.0, "bounce": -6.0,
	"block_hit": -6.0, "item_pop": -8.0, "letter": -5.0, "heart": -8.0, "lose": -4.0,
	"confetti": -6.0, "fanfare": -6.0, "level_start": -6.0, "sparkle": -10.0,
	"bat_flap": -14.0, "bat_screech": -12.0, "fish_blub": -12.0, "bubble_pop": -13.0,
	"alien_zap": -12.0, "alien_spawn": -9.0, "lava_rise": -9.0, "lava_hiss": -12.0,
	"chest_open": -6.0, "portal": -5.0, "rocket": -7.0, "splash": -8.0, "npc_hello": -8.0,
	"prompt": -12.0, "tile_place": -8.0, "tile_pop": -9.0, "mic_on": -8.0, "mic_off": -8.0,
}

const CONFETTI_COLORS: Array = [
	Color(1.0, 0.35, 0.4), Color(1.0, 0.8, 0.2), Color(0.35, 0.85, 0.5),
	Color(0.35, 0.65, 1.0), Color(0.85, 0.45, 1.0), Color(1.0, 0.6, 0.2),
]

var _stream_cache: Dictionary = {}
var _tex_cache: Dictionary = {}
var _last_play_ms: Dictionary = {}
var _playing: Dictionary = {}  # nama sfx -> jumlah yang sedang bunyi


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_on_node_added)


# ===========================================================================
# SUARA
# ===========================================================================

func _stream(path: String, looped: bool = false) -> AudioStream:
	var key: String = path + ("#loop" if looped else "")
	if _stream_cache.has(key):
		return _stream_cache[key]
	if not ResourceLoader.exists(path):
		push_warning("Fx: audio tidak ditemukan: " + path)
		return null
	var s: AudioStream = load(path) as AudioStream
	if looped and s != null:
		if s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = true
		elif s is AudioStreamMP3:
			(s as AudioStreamMP3).loop = true
	_stream_cache[key] = s
	return s


func sfx(sfx_name: String, volume_db: float = 0.0, pitch: float = 1.0) -> AudioStreamPlayer:
	var s: AudioStream = _stream(SFX_DIR + sfx_name + ".wav")
	if s == null:
		return null
	if int(_playing.get(sfx_name, 0)) >= 4:
		return null  # jangan numpuk terlalu banyak
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = float(SFX_VOL.get(sfx_name, -4.0)) + volume_db
	p.pitch_scale = pitch
	p.bus = AudioSettings.BUS_SFX
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(p)
	_playing[sfx_name] = int(_playing.get(sfx_name, 0)) + 1
	p.finished.connect(func() -> void:
		_playing[sfx_name] = maxi(0, int(_playing.get(sfx_name, 1)) - 1)
		p.queue_free())
	p.play()
	return p


func sfx_var(sfx_name: String, volume_db: float = 0.0, variation: float = 0.08) -> AudioStreamPlayer:
	return sfx(sfx_name, volume_db, 1.0 + randf_range(-variation, variation))


func sfx_throttled(sfx_name: String, min_gap_ms: int, volume_db: float = 0.0, variation: float = 0.06) -> void:
	var now: int = Time.get_ticks_msec()
	if now - int(_last_play_ms.get(sfx_name, -100000)) < min_gap_ms:
		return
	_last_play_ms[sfx_name] = now
	sfx_var(sfx_name, volume_db, variation)


## Pemutar BGM looping di bus Music. Dipasang ke `parent` (hilang otomatis bersama scene).
func make_bgm(parent: Node, bgm_name: String, volume_db: float = -10.0, fade_in: float = 1.2) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = _stream(BGM_DIR + bgm_name + ".ogg", true)
	p.bus = AudioSettings.BUS_MUSIC
	parent.add_child(p)
	if fade_in > 0.0:
		p.volume_db = -40.0
		p.play()
		var tw := p.create_tween()
		tw.tween_property(p, "volume_db", volume_db, fade_in)
	else:
		p.volume_db = volume_db
		p.play()
	return p


func make_ambience(parent: Node, amb_name: String, volume_db: float = -16.0) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = _stream(AMB_DIR + amb_name + ".ogg", true)
	p.bus = AudioSettings.BUS_SFX
	p.volume_db = -40.0
	parent.add_child(p)
	p.play()
	var tw := p.create_tween()
	tw.tween_property(p, "volume_db", volume_db, 2.0)
	return p


## Pakai stream BGM looping (untuk skrip level yang punya pemutar sendiri).
func bgm_stream(bgm_name: String) -> AudioStream:
	return _stream(BGM_DIR + bgm_name + ".ogg", true)


func fade_out(player: AudioStreamPlayer, duration: float = 0.8) -> void:
	if player == null or not is_instance_valid(player):
		return
	var tw := player.create_tween()
	tw.tween_property(player, "volume_db", -45.0, duration)


# --- Bunyi otomatis untuk semua tombol -------------------------------------

func _on_node_added(node: Node) -> void:
	if not (node is BaseButton):
		return
	if node.has_meta("fx_skip"):
		return
	var b := node as BaseButton
	b.mouse_entered.connect(_on_btn_hover.bind(b))
	b.pressed.connect(_on_btn_pressed.bind(b))


func _on_btn_hover(b: BaseButton) -> void:
	if b.disabled or not is_instance_valid(b):
		return
	sfx_throttled("ui_hover", 60, 0.0, 0.0)


func _on_btn_pressed(b: BaseButton) -> void:
	if not is_instance_valid(b) or b.has_meta("fx_no_click"):
		return
	var nm: String = b.name.to_lower()
	if nm.contains("kembali") or nm.contains("back") or nm.contains("close") or nm.contains("tutup"):
		sfx("ui_back")
	else:
		sfx("ui_click")


# ===========================================================================
# TEKSTUR PROSEDURAL (dibuat sekali lalu disimpan)
# ===========================================================================

func tex_soft() -> Texture2D:
	if _tex_cache.has("soft"):
		return _tex_cache["soft"]
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	_tex_cache["soft"] = t
	return t


func _make_image_tex(size: int, painter: Callable) -> Texture2D:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var u: float = (float(x) + 0.5) / float(size) * 2.0 - 1.0
			var v: float = (float(y) + 0.5) / float(size) * 2.0 - 1.0
			img.set_pixel(x, y, painter.call(u, v))
	return ImageTexture.create_from_image(img)


## Kilau 4 sudut (bintang kecil)
func tex_star() -> Texture2D:
	if _tex_cache.has("star"):
		return _tex_cache["star"]
	var t: Texture2D = _make_image_tex(48, func(u: float, v: float) -> Color:
		var d: float = pow(absf(u), 0.55) + pow(absf(v), 0.55)
		var a: float = clampf((1.0 - d) * 2.2, 0.0, 1.0)
		var core: float = clampf(1.0 - sqrt(u * u + v * v) * 2.2, 0.0, 1.0)
		return Color(1, 1, 1, clampf(a + core * 0.6, 0.0, 1.0)))
	_tex_cache["star"] = t
	return t


## Cincin tipis (dipakai efek gelombang)
func tex_ring() -> Texture2D:
	if _tex_cache.has("ring"):
		return _tex_cache["ring"]
	var t: Texture2D = _make_image_tex(128, func(u: float, v: float) -> Color:
		var r: float = sqrt(u * u + v * v)
		var a: float = clampf(1.0 - absf(r - 0.86) / 0.1, 0.0, 1.0)
		return Color(1, 1, 1, a * a))
	_tex_cache["ring"] = t
	return t


## Gelembung: cincin + isi tipis + kilau kecil
func tex_bubble() -> Texture2D:
	if _tex_cache.has("bubble"):
		return _tex_cache["bubble"]
	var t: Texture2D = _make_image_tex(64, func(u: float, v: float) -> Color:
		var r: float = sqrt(u * u + v * v)
		var rim: float = clampf(1.0 - absf(r - 0.88) / 0.12, 0.0, 1.0)
		var fill: float = 0.16 if r < 0.88 else 0.0
		var hl: float = clampf(1.0 - sqrt(pow(u + 0.38, 2.0) + pow(v + 0.38, 2.0)) / 0.2, 0.0, 1.0)
		return Color(1, 1, 1, clampf(rim * 0.9 + fill + hl * 0.9, 0.0, 1.0)))
	_tex_cache["bubble"] = t
	return t


## Daun / kelopak (oval runcing)
func tex_leaf() -> Texture2D:
	if _tex_cache.has("leaf"):
		return _tex_cache["leaf"]
	var t: Texture2D = _make_image_tex(48, func(u: float, v: float) -> Color:
		var d: float = (u * u) / 0.16 + (v * v) / 0.9
		var a: float = clampf((1.0 - d) * 3.0, 0.0, 1.0)
		var vein: float = 0.82 if absf(u) < 0.05 else 1.0
		return Color(vein, vein, vein, a))
	_tex_cache["leaf"] = t
	return t


func tex_square() -> Texture2D:
	if _tex_cache.has("square"):
		return _tex_cache["square"]
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	var t := ImageTexture.create_from_image(img)
	_tex_cache["square"] = t
	return t


func _add_material(item: CanvasItem) -> void:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	item.material = m


# ===========================================================================
# EFEK PARTIKEL SEKALI PAKAI
# ===========================================================================

## Ledakan percikan (bintang kecil) di posisi dunia `pos`.
func burst(parent: Node, pos: Vector2, color: Color = Color(1.0, 0.9, 0.35), amount: int = 14,
		speed: float = 260.0, size: float = 0.45, life: float = 0.6, gravity: float = 500.0,
		additive: bool = true) -> CPUParticles2D:
	if parent == null or not is_instance_valid(parent):
		return null
	var p := CPUParticles2D.new()
	p.texture = tex_star()
	p.one_shot = true
	p.amount = amount
	p.lifetime = life
	p.explosiveness = 1.0
	p.direction = Vector2(0.0, -1.0)
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.45
	p.initial_velocity_max = speed
	p.gravity = Vector2(0.0, gravity)
	p.scale_amount_min = size * 0.5
	p.scale_amount_max = size
	p.angular_velocity_min = -300.0
	p.angular_velocity_max = 300.0
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(color.r, color.g, color.b, 1.0), Color(color.r, color.g, color.b, 0.0)])
	ramp.offsets = PackedFloat32Array([0.0, 1.0])
	p.color_ramp = ramp
	p.z_index = 20
	if additive:
		_add_material(p)
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	get_tree().create_timer(life + 0.5).timeout.connect(p.queue_free)
	return p


## Gelombang cincin yang melebar lalu hilang.
func ring(parent: Node, pos: Vector2, color: Color = Color(1, 1, 1, 0.9), radius: float = 90.0, dur: float = 0.45) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var s := Sprite2D.new()
	s.texture = tex_ring()
	s.modulate = color
	s.z_index = 19
	var base: float = radius * 2.0 / 128.0
	s.scale = Vector2(base * 0.15, base * 0.15)
	_add_material(s)
	parent.add_child(s)
	s.global_position = pos
	var tw := s.create_tween()
	tw.set_parallel(true)
	tw.tween_property(s, "scale", Vector2(base, base), dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(s, "modulate:a", 0.0, dur)
	tw.chain().tween_callback(s.queue_free)


## Kepulan debu kecil (lari / lompat / mendarat).
func dust(parent: Node, pos: Vector2, count: int = 6, spread_dir: float = 0.0) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var p := CPUParticles2D.new()
	p.texture = tex_soft()
	p.one_shot = true
	p.amount = count
	p.lifetime = 0.45
	p.explosiveness = 0.95
	p.direction = Vector2(spread_dir, -0.4)
	p.spread = 70.0 if spread_dir != 0.0 else 160.0
	p.initial_velocity_min = 40.0
	p.initial_velocity_max = 120.0
	p.gravity = Vector2(0.0, -20.0)
	p.scale_amount_min = 0.25
	p.scale_amount_max = 0.5
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.0)])
	ramp.offsets = PackedFloat32Array([0.0, 1.0])
	p.color_ramp = ramp
	p.color = Color(0.9, 0.84, 0.72)
	p.z_index = 4
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)


## Teks melayang naik lalu hilang ("+1", "Bagus!", dst).
func float_text(parent: Node, pos: Vector2, text: String, color: Color = Color(1.0, 0.92, 0.3), font_size: int = 34, rise: float = 70.0) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var UIStyle = preload("res://scripts/ui/ui_style.gd")
	var lbl := Label.new()
	lbl.text = text
	lbl.z_index = 30
	UIStyle.style_outline_label(lbl, font_size, color)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(lbl)
	lbl.reset_size()
	lbl.pivot_offset = lbl.size * 0.5
	lbl.global_position = pos - lbl.size * 0.5
	lbl.scale = Vector2(0.3, 0.3)
	var tw := lbl.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "position:y", lbl.position.y - rise, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(lbl, "modulate:a", 0.0, 0.25)
	tw.chain().tween_callback(lbl.queue_free)


## Confetti layar penuh: dua meriam dari bawah + hujan dari atas. `parent` = CanvasLayer / Control.
func confetti(parent: Node, view: Vector2 = Vector2(1280.0, 720.0)) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	if view == Vector2(1280.0, 720.0):
		view = get_viewport().get_visible_rect().size
	sfx("confetti")
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray(CONFETTI_COLORS)
	var offs := PackedFloat32Array()
	for i in CONFETTI_COLORS.size():
		offs.append(float(i) / float(CONFETTI_COLORS.size() - 1))
	ramp.offsets = offs
	for side in 2:
		var p := CPUParticles2D.new()
		p.texture = tex_square()
		p.one_shot = true
		p.amount = 46
		p.lifetime = 2.8
		p.explosiveness = 0.92
		p.direction = Vector2(0.55 if side == 0 else -0.55, -1.0)
		p.spread = 28.0
		p.initial_velocity_min = 650.0
		p.initial_velocity_max = 1000.0
		p.gravity = Vector2(0.0, 1100.0)
		p.damping_min = 120.0
		p.damping_max = 220.0
		p.angular_velocity_min = -520.0
		p.angular_velocity_max = 520.0
		p.scale_amount_min = 0.8
		p.scale_amount_max = 1.7
		p.color_initial_ramp = ramp
		p.position = Vector2(30.0 if side == 0 else view.x - 30.0, view.y + 10.0)
		parent.add_child(p)
		p.emitting = true
		get_tree().create_timer(4.0).timeout.connect(p.queue_free)
	# hujan lembut dari atas
	var rain := CPUParticles2D.new()
	rain.texture = tex_square()
	rain.one_shot = true
	rain.amount = 50
	rain.lifetime = 3.4
	rain.explosiveness = 0.35
	rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	rain.emission_rect_extents = Vector2(view.x * 0.5, 8.0)
	rain.direction = Vector2(0.0, 1.0)
	rain.spread = 12.0
	rain.initial_velocity_min = 120.0
	rain.initial_velocity_max = 260.0
	rain.gravity = Vector2(0.0, 160.0)
	rain.angular_velocity_min = -300.0
	rain.angular_velocity_max = 300.0
	rain.scale_amount_min = 0.7
	rain.scale_amount_max = 1.4
	rain.color_initial_ramp = ramp
	rain.position = Vector2(view.x * 0.5, -20.0)
	parent.add_child(rain)
	rain.emitting = true
	get_tree().create_timer(5.0).timeout.connect(rain.queue_free)


# ===========================================================================
# GETAR LAYAR & KILATAN
# ===========================================================================

## Getarkan node (Node2D / Control). Posisi dikembalikan di akhir.
func shake_node(node: CanvasItem, magnitude: float = 8.0, dur: float = 0.3) -> void:
	if node == null or not is_instance_valid(node):
		return
	if node.has_meta("fx_shaking"):
		return
	node.set_meta("fx_shaking", true)
	var base: Vector2 = node.position
	var tw := node.create_tween()
	var steps: int = maxi(2, int(dur / 0.04))
	for i in steps:
		var k: float = 1.0 - float(i) / float(steps)
		tw.tween_property(node, "position", base + Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * magnitude * k, 0.04)
	tw.tween_property(node, "position", base, 0.04)
	tw.finished.connect(func() -> void:
		if is_instance_valid(node):
			node.remove_meta("fx_shaking"))


func shake_camera(cam: Camera2D, magnitude: float = 10.0, dur: float = 0.3) -> void:
	if cam == null or not is_instance_valid(cam):
		return
	var tw := cam.create_tween()
	var steps: int = maxi(2, int(dur / 0.04))
	for i in steps:
		var k: float = 1.0 - float(i) / float(steps)
		tw.tween_property(cam, "offset", Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * magnitude * k, 0.04)
	tw.tween_property(cam, "offset", Vector2.ZERO, 0.05)


## Kilatan warna layar penuh (mis. putih saat portal, merah saat kena).
func flash(color: Color = Color(1, 1, 1, 0.8), dur: float = 0.35) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 90
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child(layer)
	var r := ColorRect.new()
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(r)
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tw := r.create_tween()
	tw.tween_property(r, "modulate:a", 0.0, dur)
	tw.tween_callback(layer.queue_free)


# ===========================================================================
# SUASANA LATAR (partikel layar + vinyet) PER TEMA
# ===========================================================================

## Pasang lapisan suasana ke `parent`. Tema: "forest", "cave", "sea", "space", "sparkle", "mystic".
## Lapisan ini ada di bawah HUD (urutan pertama) dan tidak menerima klik.
func ambient(parent: Node, theme: String, with_vignette: bool = true, as_layer: bool = true) -> Node:
	var layer: Node
	if as_layer:
		var cl := CanvasLayer.new()
		cl.layer = 1
		layer = cl
	else:
		layer = Node2D.new() # ikut urutan gambar scene induk (bisa disisipkan di bawah UI)
	layer.name = "AmbientFx"
	parent.add_child(layer)
	parent.move_child(layer, 0)
	var view: Vector2 = get_viewport().get_visible_rect().size
	match theme:
		"forest":
			_fireflies(layer, view, Color(1.0, 0.95, 0.5), 22)
			_falling(layer, view, tex_leaf(), [Color(0.45, 0.8, 0.3), Color(0.95, 0.7, 0.25), Color(0.6, 0.85, 0.4)], 9, 0.28)
			if with_vignette:
				_vignette(layer, Color(0.02, 0.12, 0.02, 0.45))
		"cave":
			_rising(layer, view, tex_soft(), [Color(1.0, 0.55, 0.15), Color(1.0, 0.75, 0.3)], 26, 0.16, 70.0, true)
			_falling(layer, view, tex_soft(), [Color(1, 1, 1, 0.35)], 12, 0.14, 6.0)
			if with_vignette:
				_vignette(layer, Color(0.18, 0.04, 0.0, 0.55))
		"sea":
			_rising(layer, view, tex_bubble(), [Color(0.85, 0.95, 1.0, 0.7)], 20, 0.45, 55.0, false)
			_light_shafts(layer, view)
			_fireflies(layer, view, Color(0.6, 0.95, 1.0), 14, 0.22)
			if with_vignette:
				_vignette(layer, Color(0.0, 0.1, 0.25, 0.5))
		"space":
			_twinkle(layer, view, 46)
			_shooting_stars(layer, view)
			if with_vignette:
				_vignette(layer, Color(0.1, 0.0, 0.2, 0.5))
		"menu":
			_falling(layer, view, tex_leaf(), [Color(0.5, 0.85, 0.3), Color(1.0, 0.85, 0.3), Color(0.95, 0.6, 0.25)], 8, 0.26)
			_sparkle_stars(layer, view, 16, [Color(1.0, 0.95, 0.5), Color(1.0, 1.0, 1.0), Color(1.0, 0.8, 0.4)])
		"sparkle":
			_fireflies(layer, view, Color(1.0, 0.9, 0.5), 18, 0.25)
		"mystic":
			_fireflies(layer, view, Color(0.7, 0.75, 1.0), 20, 0.25)
			_falling(layer, view, tex_soft(), [Color(1, 1, 1, 0.3)], 14, 0.18, 8.0)
	return layer


func _vignette(layer: Node, color: Color) -> void:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(color.r, color.g, color.b, 0.0), Color(color.r, color.g, color.b, 0.0), color])
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 1.0)
	t.width = 256
	t.height = 144
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(r)
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _base_emitter(layer: Node, view: Vector2, tex: Texture2D, amount: int, life: float, additive: bool) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = tex
	p.amount = amount
	p.lifetime = life
	p.preprocess = life  # langsung penuh saat scene mulai
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = view * 0.5
	p.position = view * 0.5
	p.local_coords = true
	if additive:
		_add_material(p)
	layer.add_child(p)
	return p


func _fade_ramp(peak: float = 1.0) -> Gradient:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, peak), Color(1, 1, 1, peak), Color(1, 1, 1, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.2, 0.75, 1.0])
	return g


func _color_ramp_from(colors: Array) -> Gradient:
	var g := Gradient.new()
	var cols := PackedColorArray()
	var offs := PackedFloat32Array()
	for i in colors.size():
		cols.append(colors[i])
		offs.append(0.0 if colors.size() == 1 else float(i) / float(colors.size() - 1))
	if colors.size() == 1:
		cols.append(colors[0])
		offs = PackedFloat32Array([0.0, 1.0])
	g.colors = cols
	g.offsets = offs
	return g


func _fireflies(layer: Node, view: Vector2, color: Color, amount: int, size: float = 0.3) -> void:
	var p := _base_emitter(layer, view, tex_soft(), amount, 6.0, true)
	p.direction = Vector2(0.0, -1.0)
	p.spread = 180.0
	p.initial_velocity_min = 6.0
	p.initial_velocity_max = 22.0
	p.gravity = Vector2.ZERO
	p.scale_amount_min = size * 0.5
	p.scale_amount_max = size
	p.color = color
	p.color_ramp = _fade_ramp(0.95)
	p.emitting = true


func _falling(layer: Node, view: Vector2, tex: Texture2D, colors: Array, amount: int, size: float, life: float = 11.0) -> void:
	var p := _base_emitter(layer, view, tex, amount, life, false)
	p.emission_rect_extents = Vector2(view.x * 0.6, 10.0)
	p.position = Vector2(view.x * 0.5, -30.0)
	p.direction = Vector2(0.25, 1.0)
	p.spread = 18.0
	p.initial_velocity_min = 30.0
	p.initial_velocity_max = 70.0
	p.gravity = Vector2(10.0, 22.0)
	p.angular_velocity_min = -90.0
	p.angular_velocity_max = 90.0
	p.scale_amount_min = size * 0.6
	p.scale_amount_max = size
	p.color_initial_ramp = _color_ramp_from(colors)
	p.emitting = true


func _rising(layer: Node, view: Vector2, tex: Texture2D, colors: Array, amount: int, size: float, speed: float, additive: bool) -> void:
	var p := _base_emitter(layer, view, tex, amount, 8.0, additive)
	p.emission_rect_extents = Vector2(view.x * 0.55, 10.0)
	p.position = Vector2(view.x * 0.5, view.y + 30.0)
	p.direction = Vector2(0.0, -1.0)
	p.spread = 16.0
	p.initial_velocity_min = speed * 0.6
	p.initial_velocity_max = speed
	p.gravity = Vector2.ZERO
	p.scale_amount_min = size * 0.5
	p.scale_amount_max = size
	p.color_initial_ramp = _color_ramp_from(colors)
	p.color_ramp = _fade_ramp(1.0)
	p.emitting = true


func _twinkle(layer: Node, view: Vector2, amount: int) -> void:
	var p := _base_emitter(layer, view, tex_star(), amount, 3.2, true)
	p.direction = Vector2(0.0, 1.0)
	p.spread = 180.0
	p.initial_velocity_min = 0.0
	p.initial_velocity_max = 4.0
	p.gravity = Vector2.ZERO
	p.scale_amount_min = 0.12
	p.scale_amount_max = 0.38
	p.color_initial_ramp = _color_ramp_from([Color(1, 1, 1), Color(0.8, 0.9, 1.0), Color(1.0, 0.9, 0.7)])
	p.color_ramp = _fade_ramp(1.0)
	p.emitting = true


## Kilau bintang biasa (tidak additive) supaya terlihat di latar terang.
func _sparkle_stars(layer: Node, view: Vector2, amount: int, colors: Array) -> void:
	var p := _base_emitter(layer, view, tex_star(), amount, 3.0, false)
	p.direction = Vector2(0.0, -1.0)
	p.spread = 180.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 10.0
	p.gravity = Vector2.ZERO
	p.scale_amount_min = 0.2
	p.scale_amount_max = 0.5
	p.angular_velocity_min = -40.0
	p.angular_velocity_max = 40.0
	p.color_initial_ramp = _color_ramp_from(colors)
	p.color_ramp = _fade_ramp(1.0)
	p.emitting = true


func _light_shafts(layer: Node, view: Vector2) -> void:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.7, 0.95, 1.0, 0.0), Color(0.7, 0.95, 1.0, 0.5), Color(0.7, 0.95, 1.0, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_LINEAR
	t.fill_from = Vector2(0.0, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 128
	t.height = 8
	for i in 3:
		var r := TextureRect.new()
		r.texture = t
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_SCALE
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.size = Vector2(150.0 + 60.0 * float(i), 1000.0)
		r.pivot_offset = Vector2(r.size.x * 0.5, 0.0)
		r.position = Vector2(180.0 + 380.0 * float(i), -120.0)
		r.rotation = -0.28
		r.modulate.a = 0.0
		_add_material(r)
		layer.add_child(r)
		var tw := r.create_tween().set_loops()
		tw.tween_interval(float(i) * 0.9)
		tw.tween_property(r, "modulate:a", 0.22, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(r, "modulate:a", 0.04, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		var sw := r.create_tween().set_loops()
		sw.tween_property(r, "rotation", -0.22, 5.0 + float(i)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		sw.tween_property(r, "rotation", -0.34, 5.0 + float(i)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _shooting_stars(layer: Node, view: Vector2) -> void:
	_shooting_loop(layer, view)


func _shooting_loop(layer: Node, view: Vector2) -> void:
	while is_instance_valid(layer):
		await get_tree().create_timer(randf_range(3.5, 8.0)).timeout
		if not is_instance_valid(layer):
			return
		var s := Sprite2D.new()
		s.texture = tex_soft()
		s.modulate = Color(1.0, 0.95, 0.85, 0.95)
		s.scale = Vector2(2.4, 0.16)
		var start := Vector2(randf_range(view.x * 0.35, view.x * 1.0), randf_range(-20.0, view.y * 0.35))
		s.position = start
		s.rotation = Vector2(-520.0, 290.0).angle()
		_add_material(s)
		layer.add_child(s)
		var tw := s.create_tween()
		tw.set_parallel(true)
		tw.tween_property(s, "position", start + Vector2(-520.0, 290.0), 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(s, "modulate:a", 0.0, 0.7)
		tw.chain().tween_callback(s.queue_free)
