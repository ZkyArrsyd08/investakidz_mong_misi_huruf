extends Node2D

## Level Controller - Misi Huruf (Level 4 (Angkasa))
## Alur: cutscene kamera -> dialog pendamping -> kumpulkan huruf -> pendamping di pintu ->
## minigame susun kata -> tantangan benda (tebak benda + ucapkan namanya) -> pintu terbuka ->
## dialog penutup -> Mong masuk pintu -> LEVEL BERHASIL + bintang.
## Semua data khusus level ada di blok KONFIG. Mekanisme sama untuk Level 1, 2, 3, 4.

const DialogScript = preload("res://scripts/ui/dialog_ui.gd")
const WordPuzzleScript = preload("res://scripts/minigames/word_puzzle.gd")
const LevelResultScript = preload("res://scripts/ui/level_result.gd")
const ItemChallengeScript = preload("res://scripts/gameplay/item_challenge.gd")
const UIStyle = preload("res://scripts/ui/ui_style.gd")
const PauseMenuScript = preload("res://scripts/ui/pause_menu.gd")
const BGM_LEVEL: AudioStream = preload("res://assets/audio/bgm/bgm_level_1.mp3")
const PREVIEW_SFX: AudioStream = preload("res://assets/audio/preview/preview_level_4.mp3")
const SFX_UNLOCK: AudioStream = preload("res://assets/audio/sfx/sfx_unlock.wav")
const SFX_DOOR_OPEN: AudioStream = preload("res://assets/audio/sfx/sfx_door_open.wav")

# Shader lava: bagian lava "naik" dari bawah lalu turun lagi (permukaan bergelombang).
const LAVA_SHADER: String = """
shader_type canvas_item;
uniform float shown : hint_range(0.0, 1.0) = 0.0;
uniform float phase = 0.0;
void fragment() {
	float surface = (1.0 - shown) + 0.025 * sin(UV.x * 22.0 + TIME * 3.0 + phase);
	vec4 base = texture(TEXTURE, UV) * COLOR;
	if (UV.y < surface) {
		base.a = 0.0;
	}
	COLOR = base;
}
"""

# Ritme lava: meletus cepat -> tahan sebentar (berbahaya) -> turun -> diam lama (aman, Mong bisa lewat)
const LAVA_UP_TIME: float = 0.12
const LAVA_HOLD_TIME: float = 1.1
const LAVA_DOWN_TIME: float = 0.45
const LAVA_REST_TIME: float = 2.6
const LAVA_DANGER_LEVEL: float = 0.55 # di atas level ini lava membunuh

# ===================== KONFIG LEVEL (Level 4 (Angkasa)) =====================
const LEVEL_ID: int = 4
const LEVEL_WIDTH: float = 8465.0
const NEXT_LEVEL_SCENE: String = "" # level terakhir: tombol Lanjut diganti pesan khusus (lihat _on_next_level_pressed)
const TIME_3_STAR: float = 600.0 # 10 menit
const WORD: String = "ANGKASA"
const PLACE_NAME: String = "angkasa"
const WORLD_TEXT: String = "Ini wilayah terakhir. Sekarang kita berada di angkasa yang luas!"
const BANNER_TEXT: String = "Tujuan: buka portal galaksi ini!"
const LETTERS_TEXT: String = "A, N, G, K, A, S, dan A"
const INTRO_REPLY_1: String = "Bintang-bintangnya indah sekali, tapi aku belum tahu jalan keluarnya."
const ITEM_INTRO_TEXT: String = "Di angkasa ini ada sebuah roket. Coba dekati, lalu tebak namanya!"
const ITEM_REMINDER: String = "Sebelum portal terbuka, periksa dulu roket di angkasa ini ya, Mong!"
const CAVE_PATH: String = "Platform/CaveEntrance"
const DEAR_START_PATH: String = "SilluetStart"
const DEAR_DOOR_PATH: String = "SilluetDoor"
const ITEM_PATH: String = "Rocket" # benda tebak-tebakan: roket
const DOOR_BLOCKER_DX: float = -175.0
const ENTER_OFFSET: Vector2 = Vector2(40.0, 100.0)
const WALK_IN_DX: float = 60.0
# Huruf pickup di level ini diisi di sini. Urutan kiri -> kanan membentuk ANGKASA.
const PICKUP_LETTERS: Dictionary = {
	"Platform/LetterA3": "A",
	"Platform/LetterA": "N",
	"Platform/LetterR": "G",
	"Platform/LetterA2": "K",
	"Platform/LetterA4": "A",
	"Platform/LetterG": "S",
	"Platform/LetterG2": "A",
}
const LETTER_SLOTS: Array = [
	{"key": "A", "node": "LetterA"},
	{"key": "N", "node": "LetterN"},
	{"key": "G", "node": "LetterG"},
	{"key": "K", "node": "LetterK"},
	{"key": "A", "node": "LetterA2"},
	{"key": "S", "node": "LetterS"},
	{"key": "A", "node": "LetterA3"},
]
const LAVA_PATHS: Array = []
const ITEM_CFG: Dictionary = {
	"intro": "Ada roket di angkasa ini!",
	"question": "Benda yang bisa terbang ke angkasa ini namanya apa?",
	"choices": ["Roket", "Bulan", "Bintang"],
	"answer": "Roket",
	"word": "ROKET",
	"reveal": "Betul sekali! Itu adalah roket.",
	"reward": "Keren! Roket ini akan membantumu pulang nanti.",
}
const PUZZLE_CFG: Dictionary = {
	"word": "ANGKASA",
	"tile_tex": {
		"A": preload("res://assets/levels/level_4/ui/Glossy Cartoon Letter A Tile 12.png"),
		"N": preload("res://assets/levels/level_4/ui/Glossy Candy-Style Letter N Tile 7.png"),
		"G": preload("res://assets/levels/level_4/ui/3f97422e-e1aa-48e3-b7c2-777e19afcbdc 8.png"),
		"K": preload("res://assets/levels/level_4/ui/3f97422e-e1aa-48e3-b7c2-777e19afcbdc 9.png"),
		"S": preload("res://assets/levels/level_4/ui/3f97422e-e1aa-48e3-b7c2-777e19afcbdc 7.png"),
	},
	"panel_tex": preload("res://assets/levels/level_4/ui/ca487efb-2427-481e-b6b1-f68d0534119d 2.png"),
	"panel_w": 1150.0,
	"panel_h": 378.6,
	"panel_pos": Vector2(65.0, 80.0),
	"slot_nx": [0.1309, 0.2583, 0.3839, 0.5098, 0.6352, 0.7605, 0.8858],
	"slot_ny": 0.6797,
	"tile_size": 124.0,
	"tile_pitch": 150.0,
	"snap_dist": 90.0,
	"hint_y": 480.0,
	"tiles_y": 520.0,
	"cancel_y": 680.0,
}
# ===================== AKHIR KONFIG =====================

var slot_done: Array = [] # status tiap huruf di HUD (urutan sesuai LETTER_SLOTS)
var banana_count: int = 0
var total_bananas: int = 0

var play_time: float = 0.0
var timer_running: bool = false
var door_unlocked: bool = false
var level_finished: bool = false
var game_lost: bool = false # true kalau nyawa habis
var intro_dialog_done: bool = false

var _busy: bool = false # true saat cutscene / dialog / minigame / tantangan benda / finale
var _cut_tween: Tween
var _banner: Label
var _skip_btn: Button
var _door_blocker: StaticBody2D
var _status_root: Control # nyawa + timer (dibuat lewat kode)
var _hearts: Array = []
var _lbl_timer: Label
var _last_timer_sec: int = -1
var letter_labels: Array = []

var bgm_player: AudioStreamPlayer
var dialog # DialogUI (dibuat lewat kode)
var pause_menu # PauseMenu (dibuat lewat kode)
var result # LevelResult
var item_challenge # ItemChallenge (dibuat lewat kode)

signal _cutscene_done

@onready var player: Player = $Player
@onready var player_cam: Camera2D = $Player/Camera2D
@onready var hud: CanvasLayer = $HUD
@onready var lbl_bananas: Label = $HUD/MarginContainer/HBoxTop/BananaContainer/Row/LblBananaCount
@onready var btn_pause: TextureButton = $HUD/MarginContainer/HBoxTop/BtnPause
@onready var cave: Area2D = get_node(CAVE_PATH)
@onready var cave_open_sprite: Sprite2D = get_node(CAVE_PATH + "/Sprite2D")
@onready var dear_start: Node2D = get_node(DEAR_START_PATH)
@onready var dear_door: Node2D = get_node(DEAR_DOOR_PATH)
@onready var item_node: Node2D = get_node(ITEM_PATH)


func _ready() -> void:
	# Datang dari prolog / menu: mulai dari layar hitam lalu fade in
	if GameState.fade_in_pending:
		GameState.fade_in_pending = false
		_fade_in_from_black()

	_apply_pickup_letters()
	_normalize_letter_sizes()
	_build_letter_hud()

	if player:
		player.letter_collected.connect(_on_letter_collected)
		player.banana_collected.connect(_on_banana_collected)
		player.life_lost.connect(_on_life_lost)
		player.game_over.connect(_on_game_over)

	if btn_pause:
		# FOCUS_NONE: kalau tidak, setelah diklik tombol ini ikut "fokus" dan
		# tombol Spasi (ui_accept) menekannya lagi -> pause muncul sendiri.
		btn_pause.focus_mode = Control.FOCUS_NONE
		btn_pause.pressed.connect(_toggle_pause)

	_start_bgm()
	_update_hud()
	_build_status_hud()
	_build_pause_menu()

	# Hitung total pisang di level (untuk penilaian bintang)
	total_bananas = _count_bananas(self)

	# Dialog (UI dibuat lewat kode)
	dialog = DialogScript.new()
	add_child(dialog)

	# Pintu: awalnya terkunci
	# Portal tersembunyi dulu; muncul setelah dua minigame selesai
	cave_open_sprite.visible = false
	_create_door_blocker()
	cave.body_entered.connect(_on_cave_entered)

	# Pendamping (siluet): 2 posisi, dekat start & dekat pintu
	dear_start.setup(player)
	dear_door.setup(player)
	dear_start.interacted.connect(_on_dear_start_interacted)
	dear_door.interacted.connect(_on_dear_door_interacted)

	# Tantangan benda (tebak + ucapkan)
	item_challenge = ItemChallengeScript.new()
	add_child(item_challenge)
	item_challenge.setup(self, item_node, player, dialog, ITEM_CFG)

	_setup_lava()
	_play_intro_cutscene()


func _process(delta: float) -> void:
	_check_lava()
	if timer_running:
		play_time += delta
		var sec: int = int(play_time)
		if sec != _last_timer_sec:
			_last_timer_sec = sec
			_lbl_timer.text = "Waktu %s" % _format_time(play_time)


func _fade_in_from_black() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(black)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tw := create_tween()
	tw.tween_property(black, "color:a", 0.0, 0.9)
	tw.tween_callback(layer.queue_free)


func _start_bgm() -> void:
	# BGM unik tiap level (loop). Masuk bus "Music" -> diatur slider Musik di menu pause.
	bgm_player = AudioStreamPlayer.new()
	bgm_player.stream = Fx.bgm_stream("bgm_level_4")
	bgm_player.volume_db = -11.0
	bgm_player.bus = &"Music"
	add_child(bgm_player)
	_bgm_target_db = bgm_player.volume_db
	bgm_player.volume_db = -34.0 # kecil dulu: suara pratinjau peta yang dominan
	bgm_player.play()
	# Pengaman: kalau karena apa pun BGM belum dibesarkan, besarkan setelah 20 detik.
	get_tree().create_timer(20.0).timeout.connect(_start_level_bgm)
	_start_atmosphere()

# --- Suara pratinjau peta: dimainkan saat kamera menyusuri level -------------
# BGM level baru mulai setelah suara ini selesai (atau saat pratinjau dilewati).
var _preview_player: AudioStreamPlayer
var _bgm_target_db: float = -11.0
var _bgm_started: bool = false
var _amb_player: AudioStreamPlayer
var _amb_base_db: float = -18.0


func _start_preview_sound() -> void:
	_preview_player = AudioStreamPlayer.new()
	_preview_player.stream = PREVIEW_SFX
	_preview_player.volume_db = -2.0
	_preview_player.bus = &"Music"
	add_child(_preview_player)
	_preview_player.finished.connect(_start_level_bgm)
	_preview_player.play()
	# redam suara latar sebentar supaya suara pratinjau jelas
	get_tree().create_timer(2.1).timeout.connect(func() -> void:
		if _amb_player and is_instance_valid(_amb_player) and not _bgm_started:
			create_tween().tween_property(_amb_player, "volume_db", _amb_base_db - 14.0, 0.5))


func _stop_preview_sound() -> void:
	if _preview_player and is_instance_valid(_preview_player):
		if _preview_player.finished.is_connected(_start_level_bgm):
			_preview_player.finished.disconnect(_start_level_bgm)
		var p: AudioStreamPlayer = _preview_player
		var tw := create_tween()
		tw.tween_property(p, "volume_db", -40.0, 0.5)
		tw.tween_callback(p.queue_free)
	_preview_player = null


func _start_level_bgm() -> void:
	if _bgm_started or bgm_player == null or not is_instance_valid(bgm_player):
		return
	_bgm_started = true
	# BGM dibesarkan pelan-pelan setelah suara pratinjau selesai
	create_tween().tween_property(bgm_player, "volume_db", _bgm_target_db, 2.0)
	if _amb_player and is_instance_valid(_amb_player):
		create_tween().tween_property(_amb_player, "volume_db", _amb_base_db, 2.0)


func _fade_out_bgm(duration: float = 0.8) -> void:
	if bgm_player and is_instance_valid(bgm_player):
		var tw := create_tween()
		tw.tween_property(bgm_player, "volume_db", -40.0, duration)


## Suasana level: partikel layar, suara latar, dan bunyi "level mulai".
func _start_atmosphere() -> void:
	Fx.ambient(self, "space")
	_amb_player = Fx.make_ambience(self, "amb_space", -19.0)
	_amb_base_db = -19.0


func _format_time(t: float) -> String:
	var total: int = int(t)
	return "%02d:%02d" % [total / 60, total % 60]


# ---------------------------------------------------------------------------
# Persiapan node (huruf pickup, HUD huruf, hitung pisang, lava)
# ---------------------------------------------------------------------------

func _apply_pickup_letters() -> void:
	for path in PICKUP_LETTERS:
		var node := get_node_or_null(path) as Collectible
		if node != null:
			node.letter_char = str(PICKUP_LETTERS[path])


## Semua huruf dunia dibuat setinggi huruf G (tekstur tiap huruf ukuran aslinya beda).
## Semua huruf dunia dibuat setinggi huruf G (diukur dari bagian gambar yang terlihat).
func _normalize_letter_sizes() -> void:
	var ref_h: float = _visible_height(get_node_or_null("Platform/LetterG/Sprite2D") as Sprite2D)
	if ref_h <= 0.0:
		return
	for path in PICKUP_LETTERS:
		var spr := get_node_or_null(str(path) + "/Sprite2D") as Sprite2D
		var h: float = _visible_height(spr)
		if h <= 0.0:
			continue
		var s_val: float = spr.scale.x * (ref_h / h)
		spr.scale = Vector2(s_val, s_val)


## Tinggi gambar yang terlihat (tanpa area transparan), dalam piksel layar.
func _visible_height(spr: Sprite2D) -> float:
	if spr == null or spr.texture == null:
		return 0.0
	var img: Image = spr.texture.get_image()
	if img == null:
		return 0.0
	return float(img.get_used_rect().size.y) * absf(spr.scale.y)


func _build_letter_hud() -> void:
	letter_labels.clear()
	slot_done.clear()
	for s in LETTER_SLOTS:
		letter_labels.append(get_node("HUD/LetterBox/" + str(s["node"])))
		slot_done.append(false)


func _count_bananas(node: Node) -> int:
	var n: int = 0
	for child in node.get_children():
		var c := child as Collectible
		if c != null and c.item_type == Collectible.ItemType.BANANA:
			n += 1
		var b := child as BrickBlock
		if b != null and b.contains_banana and not b.spawns_tiger:
			n += 1 # pisang dari blok kuning (?) juga dihitung
		n += _count_bananas(child)
	return n


var _lava_list: Array = [] # tiap lava: {spr, mat, shown, delay}


func _setup_lava() -> void:
	if LAVA_PATHS.is_empty():
		return
	var sh := Shader.new()
	sh.code = LAVA_SHADER
	var i: int = 0
	for path in LAVA_PATHS:
		var spr := get_node_or_null(path) as Sprite2D
		if spr == null:
			continue
		var mat := ShaderMaterial.new()
		mat.shader = sh
		mat.set_shader_parameter("phase", float(i) * 1.7)
		mat.set_shader_parameter("shown", 0.0)
		spr.material = mat
		var entry := {"spr": spr, "mat": mat, "shown": 0.0, "delay": 1.5 + float(i) * 1.1}
		_lava_list.append(entry)
		_lava_loop(entry)
		i += 1


func _lava_loop(entry: Dictionary) -> void:
	await get_tree().create_timer(float(entry["delay"])).timeout
	while is_inside_tree():
		await _lava_tween(entry, 1.0, LAVA_UP_TIME)
		await get_tree().create_timer(LAVA_HOLD_TIME).timeout
		await _lava_tween(entry, 0.0, LAVA_DOWN_TIME)
		await get_tree().create_timer(LAVA_REST_TIME).timeout


func _lava_tween(entry: Dictionary, to: float, dur: float) -> void:
	if to > 0.5 and player != null:
		var spr_n := entry["spr"] as Sprite2D
		var dist: float = absf(player.global_position.x - spr_n.global_position.x)
		if dist < 1500.0:
			Fx.sfx("lava_rise", -clampf(dist / 120.0, 0.0, 14.0))
			if dist < 600.0:
				Fx.shake_camera(player_cam, 3.0, 0.5)
	elif to < 0.5 and player != null:
		var spr_d := entry["spr"] as Sprite2D
		if absf(player.global_position.x - spr_d.global_position.x) < 1100.0:
			Fx.sfx("lava_hiss")
	var tw := create_tween()
	tw.tween_method(_set_lava_shown.bind(entry), float(entry["shown"]), to, dur)
	await tw.finished


func _set_lava_shown(v: float, entry: Dictionary) -> void:
	entry["shown"] = v
	(entry["mat"] as ShaderMaterial).set_shader_parameter("shown", v)


## Lava naik = Mong mati (jatuh ke titik aman terakhir). Cek posisi Mong terhadap permukaan lava.
func _check_lava() -> void:
	if player == null or player.is_dead or level_finished or game_lost:
		return
	var px: Vector2 = player.global_position
	for e in _lava_list:
		if float(e["shown"]) < LAVA_DANGER_LEVEL:
			continue
		var spr: Sprite2D = e["spr"]
		if spr.texture == null:
			continue
		var w: float = spr.texture.get_width() * absf(spr.global_scale.x)
		var h: float = spr.texture.get_height() * absf(spr.global_scale.y)
		var top: float = spr.global_position.y - h * 0.5 + h * (1.0 - float(e["shown"]))
		var bottom: float = spr.global_position.y + h * 0.5
		if absf(px.x - spr.global_position.x) < w * 0.4 and px.y > top and px.y < bottom:
			player.die("fall")
			return


# ---------------------------------------------------------------------------
# Nyawa (5x) + timer maju + layar KALAH
# ---------------------------------------------------------------------------

## Ikon nyawa (hati) digambar lewat kode.
class HeartIcon extends Control:
	var full: bool = true

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var fill: Color = Color(0.92, 0.16, 0.2) if full else Color(0.5, 0.42, 0.38, 0.55)
		var edge: Color = Color(0.42, 0.04, 0.07) if full else Color(0.28, 0.22, 0.2, 0.6)
		var c1 := Vector2(w * 0.3, h * 0.34)
		var c2 := Vector2(w * 0.7, h * 0.34)
		draw_circle(c1, w * 0.29, edge)
		draw_circle(c2, w * 0.29, edge)
		draw_colored_polygon(PackedVector2Array([Vector2(w * 0.0, h * 0.4), Vector2(w * 1.0, h * 0.4), Vector2(w * 0.5, h * 1.0)]), edge)
		draw_circle(c1, w * 0.24, fill)
		draw_circle(c2, w * 0.24, fill)
		draw_colored_polygon(PackedVector2Array([Vector2(w * 0.06, h * 0.42), Vector2(w * 0.94, h * 0.42), Vector2(w * 0.5, h * 0.92)]), fill)
		if full:
			draw_circle(Vector2(w * 0.25, h * 0.27), w * 0.07, Color(1.0, 1.0, 1.0, 0.7))


func _build_status_hud() -> void:
	_status_root = Control.new()
	_status_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_status_root)
	_status_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Nyawa: kiri atas, tepat di sebelah kanan tombol pause
	var box := HBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.position = Vector2(100.0, 32.0)
	box.add_theme_constant_override("separation", 6)
	_status_root.add_child(box)
	for i in Player.MAX_LIVES:
		var h := HeartIcon.new()
		h.custom_minimum_size = Vector2(44.0, 40.0)
		h.pivot_offset = Vector2(22.0, 20.0)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(h)
		_hearts.append(h)

	# Timer maju dari 00:00: tengah atas, di bawah huruf
	_lbl_timer = Label.new()
	_lbl_timer.text = "Waktu 00:00"
	_lbl_timer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lbl_timer.anchor_left = 0.0
	_lbl_timer.anchor_right = 1.0
	_lbl_timer.offset_top = 88.0
	_lbl_timer.offset_bottom = 136.0
	_lbl_timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_timer.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UIStyle.style_outline_label(_lbl_timer, 34)
	_status_root.add_child(_lbl_timer)


func _on_life_lost(lives_left: int) -> void:
	for i in _hearts.size():
		var h: HeartIcon = _hearts[i]
		var should_be_full: bool = i < lives_left
		if h.full != should_be_full:
			h.full = should_be_full
			h.queue_redraw()
			var tw := create_tween()
			tw.tween_property(h, "scale", Vector2(1.5, 1.5), 0.12)
			tw.tween_property(h, "scale", Vector2.ONE, 0.18)
			Fx.burst(h, h.global_position + h.size * 0.5, Color(1.0, 0.3, 0.35), 10, 160.0, 0.35, 0.5, 300.0, false)
			Fx.shake_node(h, 5.0, 0.3)


func _on_game_over() -> void:
	if game_lost or level_finished:
		return
	game_lost = true
	timer_running = false
	_fade_out_bgm(0.8)
	_set_busy(true)
	result = LevelResultScript.new()
	add_child(result)
	result.menu_pressed.connect(_on_result_menu_pressed)
	result.retry_pressed.connect(_on_btn_restart_pressed)
	result.show_failed(play_time, banana_count, total_bananas)
	get_tree().paused = true # bekukan game (layar GAGAL tetap bisa diklik)


# ---------------------------------------------------------------------------
# HUD / koleksi
# ---------------------------------------------------------------------------

func _on_letter_collected(letter: String) -> void:
	for i in LETTER_SLOTS.size():
		if str(LETTER_SLOTS[i]["key"]) == letter and not slot_done[i]:
			slot_done[i] = true
			_animate_letter_hud(i)
			_update_hud()
			return


var _banana_tween: Tween


func _on_banana_collected(amount: int) -> void:
	banana_count += amount
	if lbl_bananas:
		lbl_bananas.text = "x %d" % banana_count
		lbl_bananas.pivot_offset = lbl_bananas.size * 0.5 # putar dari tengah, bukan pojok kiri atas
		if _banana_tween and _banana_tween.is_valid():
			_banana_tween.kill() # hentikan animasi sebelumnya supaya tidak tumpang tindih
		_banana_tween = create_tween()
		_banana_tween.tween_property(lbl_bananas, "scale", Vector2(1.2, 1.2), 0.1).set_trans(Tween.TRANS_SINE)
		_banana_tween.tween_property(lbl_bananas, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_SINE)


func _update_hud() -> void:
	for i in letter_labels.size():
		var lbl: Label = letter_labels[i]
		if slot_done[i]:
			lbl.modulate = Color(1.0, 0.9, 0.2, 1.0) # Golden yellow
		else:
			lbl.modulate = Color(1.0, 1.0, 1.0, 0.35) # Grayed out


func _animate_letter_hud(i: int) -> void:
	var lbl: Label = letter_labels[i]
	lbl.modulate = Color(1.0, 0.95, 0.1, 1.0)
	var tween := create_tween()
	tween.tween_property(lbl, "scale", Vector2(1.4, 1.4), 0.15).set_trans(Tween.TRANS_BACK)
	tween.tween_property(lbl, "scale", Vector2.ONE, 0.15)
	Fx.burst(lbl, lbl.global_position + lbl.size * 0.5, Color(1.0, 0.95, 0.3), 12, 200.0, 0.4, 0.6, 200.0, true)


func _all_letters_collected() -> bool:
	for d in slot_done:
		if not d:
			return false
	return true


func _set_busy(value: bool) -> void:
	_busy = value
	if btn_pause:
		btn_pause.disabled = value
	dear_start.enabled = not value
	dear_door.enabled = not value


# ---------------------------------------------------------------------------
# 1. Cutscene kamera saat masuk level
# ---------------------------------------------------------------------------

func _play_intro_cutscene() -> void:
	_set_busy(true)
	player.controls_locked = true
	var top_bar: Control = $HUD/MarginContainer
	top_bar.modulate.a = 0.0
	_status_root.modulate.a = 0.0

	var half_w: float = get_viewport_rect().size.x * 0.5
	var cam := Camera2D.new()
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = int(LEVEL_WIDTH)
	cam.limit_bottom = 720
	cam.position_smoothing_enabled = false
	add_child(cam)
	var start_x: float = clampf(player.global_position.x, half_w, LEVEL_WIDTH - half_w)
	cam.global_position = Vector2(start_x, 360.0)
	cam.make_current()

	_make_banner()
	_make_skip_button()
	_start_preview_sound()

	await get_tree().create_timer(0.8).timeout

	var end_x: float = LEVEL_WIDTH - half_w
	_cut_tween = create_tween()
	# ke ujung level
	_cut_tween.tween_property(cam, "global_position:x", end_x, 7.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_cut_tween.tween_callback(_show_banner.bind(true))
	_cut_tween.tween_interval(2.6) # tahan: tunjukkan pintu terkunci
	_cut_tween.tween_callback(_show_banner.bind(false))
	# kembali menyusuri level sampai ketemu Mong
	_cut_tween.tween_property(cam, "global_position:x", start_x, 6.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_cut_tween.tween_callback(func() -> void: _cutscene_done.emit())
	await _cutscene_done
	_stop_preview_sound()
	_start_level_bgm()

	# Serahkan kamera kembali ke Mong
	_banner.queue_free()
	_skip_btn.queue_free()
	player_cam.make_current()
	player_cam.reset_smoothing()
	cam.queue_free()
	var tw := create_tween()
	tw.tween_property(top_bar, "modulate:a", 1.0, 0.4)
	tw.parallel().tween_property(_status_root, "modulate:a", 1.0, 0.4)
	await get_tree().create_timer(0.3).timeout
	player.controls_locked = false
	_set_busy(false)
	timer_running = true
	Fx.sfx("level_start")
	Fx.float_text(hud, Vector2(get_viewport().get_visible_rect().size.x * 0.5, 300.0), "AYO!", Color(1.0, 0.92, 0.3), 76, 70.0)


func _make_banner() -> void:
	_banner = Label.new()
	_banner.text = BANNER_TEXT
	_banner.anchor_left = 0.0
	_banner.anchor_right = 1.0
	_banner.offset_top = 110.0
	_banner.offset_bottom = 170.0
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UIStyle.style_outline_label(_banner, 40)
	_banner.modulate.a = 0.0
	hud.add_child(_banner)


func _show_banner(visible_flag: bool) -> void:
	if _banner == null or not is_instance_valid(_banner):
		return
	var tw := create_tween()
	tw.tween_property(_banner, "modulate:a", 1.0 if visible_flag else 0.0, 0.4)
	if visible_flag:
		# Banner membal masuk
		_banner.pivot_offset = _banner.size * 0.5
		_banner.scale = Vector2(0.4, 0.4)
		tw.parallel().tween_property(_banner, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		Fx.sfx("ui_open")
		Fx.sfx("sparkle", -2.0)


func _make_skip_button() -> void:
	_skip_btn = Button.new()
	_skip_btn.text = "Lewati >>"
	_skip_btn.anchor_left = 1.0
	_skip_btn.anchor_right = 1.0
	_skip_btn.anchor_top = 1.0
	_skip_btn.anchor_bottom = 1.0
	_skip_btn.offset_left = -190.0
	_skip_btn.offset_right = -30.0
	_skip_btn.offset_top = -80.0
	_skip_btn.offset_bottom = -30.0
	UIStyle.style_button(_skip_btn, 22)
	_skip_btn.pressed.connect(_on_skip_cutscene)
	hud.add_child(_skip_btn)


func _on_skip_cutscene() -> void:
	if _cut_tween and _cut_tween.is_valid():
		_cut_tween.kill()
	_cutscene_done.emit()


# ---------------------------------------------------------------------------
# 2. Dialog pertama dengan pendamping (dekat titik awal)
# ---------------------------------------------------------------------------

func _can_start_interaction() -> bool:
	return not _busy and not level_finished and not game_lost and not player.is_dead and player.is_on_floor()


func _on_dear_start_interacted(dear: Node2D) -> void:
	if not _can_start_interaction():
		return
	_set_busy(true)
	player.controls_locked = true
	dear.set_talking(true)
	await dialog.open()
	if not intro_dialog_done:
		await dialog.say(UIStyle.COMPANION_NAME, "Kita sudah sampai di %s, Mong. %s" % [PLACE_NAME, WORLD_TEXT])
		await dialog.reply([INTRO_REPLY_1])
		await dialog.say(UIStyle.COMPANION_NAME, "Tenang, aku akan menemanimu sampai akhir perjalanan!")
		# Mong boleh bertanya dulu sebelum lanjut (pertanyaan opsional kembali ke menu balasan)
		await _reply_menu(
			["Kamu akan terus bersamaku?", "Bagaimana caranya?"], 1,
			{0: "Tentu! Aku akan menemanimu dari %s ini sampai wilayah terakhir. Kamu tidak sendirian, Mong." % PLACE_NAME})
		await dialog.say(UIStyle.COMPANION_NAME, "Untuk membuka pintu di ujung %s, kamu harus mengumpulkan huruf-huruf yang tersebar di sepanjang perjalanan." % PLACE_NAME)
		await _reply_menu(
			["Jadi aku harus mencari huruf-huruf itu?", "Huruf apa saja yang harus kucari?"], 0,
			{1: "Cari huruf %s ya! Semuanya tersebar di sepanjang %s." % [LETTERS_TEXT, PLACE_NAME]})
		await dialog.say(UIStyle.COMPANION_NAME, ITEM_INTRO_TEXT)
		await dialog.say(UIStyle.COMPANION_NAME, "Betul sekali! Kumpulkan semuanya, lalu temui aku kembali di depan pintu. Kita akan menyusun huruf-huruf tersebut agar pintunya bisa terbuka!")
		await dialog.reply(["Baiklah! Aku akan mencarinya!"])
		intro_dialog_done = true
	else:
		# Ngobrol lagi: pengingat singkat
		var got: int = 0
		for d in slot_done:
			if d:
				got += 1
		await dialog.say(UIStyle.COMPANION_NAME, "Kumpulkan huruf %s di sepanjang %s, lalu temui aku di depan pintu ya! Hurufmu sekarang: %d dari %d." % [LETTERS_TEXT, PLACE_NAME, got, slot_done.size()])
		await dialog.reply(["Siap! Aku lanjut mencari."])
	await dialog.close()
	dear.set_talking(false)
	await _release_player()


## Menu balasan Mong. Pilihan `proceed_index` melanjutkan cerita; pilihan lain adalah
## pertanyaan opsional: pendamping menjawab (dari `answers`) lalu menu balasan muncul lagi.
func _reply_menu(options: Array, proceed_index: int, answers: Dictionary) -> void:
	while true:
		var picked: int = await dialog.reply(options)
		if picked == proceed_index:
			return
		await dialog.say(UIStyle.COMPANION_NAME, str(answers.get(picked, "")))


func _release_player() -> void:
	# jeda singkat supaya tombol yang dipakai menutup dialog tidak ikut jadi lompatan
	await get_tree().create_timer(0.2).timeout
	player.controls_locked = false
	_set_busy(false)


# ---------------------------------------------------------------------------
# 3. Pendamping di pintu: pilihan, minigame susun kata, pintu terbuka, masuk pintu
# ---------------------------------------------------------------------------

func _on_dear_door_interacted(dear: Node2D) -> void:
	if not _can_start_interaction() or door_unlocked:
		return
	_set_busy(true)
	player.controls_locked = true
	dear.set_talking(true)
	await dialog.open()
	var choice: int = await dialog.ask(
		UIStyle.COMPANION_NAME,
		"Halo, Mong! Apakah kamu sudah berhasil mengumpulkan semua huruf yang kubutuhkan?",
		["Ya, aku sudah mengumpulkannya!", "Belum, aku masih mencarinya."])

	if choice == 1:
		await dialog.close()
		dear.set_talking(false)
		await _release_player()
		return

	if not _all_letters_collected():
		await dialog.say(UIStyle.COMPANION_NAME, "Sepertinya masih ada huruf yang belum kamu temukan. Coba periksa kembali perjalananmu!")
		await dialog.close()
		dear.set_talking(false)
		await _release_player()
		return

	if not item_challenge.done:
		await dialog.say(UIStyle.COMPANION_NAME, ITEM_REMINDER)
		await dialog.close()
		dear.set_talking(false)
		await _release_player()
		return

	await dialog.say(UIStyle.COMPANION_NAME, "Hebat! Sekarang susun huruf-huruf itu menjadi kata yang benar!")
	await dialog.close()

	var solved: bool = await _run_word_puzzle()
	if not solved:
		dear.set_talking(false)
		await _release_player()
		return

	await _portal_reveal_sequence()
	dear.set_talking(false)

	# Mong berjalan sendiri masuk ke portal (kontrol tetap terkunci selama animasi masuk)
	await get_tree().create_timer(0.2).timeout
	await player.walk_to(cave.global_position.x + WALK_IN_DX)
	_finish_level()


func _run_word_puzzle() -> bool:
	var puzzle = WordPuzzleScript.new()
	puzzle.configure(PUZZLE_CFG)
	add_child(puzzle)
	var success: bool = await puzzle.finished
	puzzle.queue_free()
	return success


const USE_DOOR_BLOCKER: bool = false # dinding tak terlihat di depan pintu: dimatikan


func _create_door_blocker() -> void:
	if not USE_DOOR_BLOCKER:
		return
	# Dinding tak terlihat di depan pintu selama masih terkunci
	_door_blocker = StaticBody2D.new()
	_door_blocker.name = "DoorBlocker"
	_door_blocker.position = Vector2(cave.global_position.x + DOOR_BLOCKER_DX, 400.0)
	var cs := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = Vector2(24.0, 520.0)
	cs.shape = rs
	_door_blocker.add_child(cs)
	add_child(_door_blocker)


## Urutan setelah dua minigame selesai:
## Mong bingung -> pendamping berterima kasih dan menjelaskan hadiahnya -> portal muncul dengan efek.
func _portal_reveal_sequence() -> void:
	await dialog.open() # kotak dialog ditutup sebelum puzzle; say() tidak membukanya sendiri
	await dialog.say("Mong", "Eh? Semua huruf sudah tersusun dan roket sudah kutemukan... kok belum terjadi apa-apa?")
	await dialog.say(UIStyle.COMPANION_NAME, "Terima kasih, Mong! Kamu sudah menyelesaikan semua tugasmu di %s dengan sangat baik." % PLACE_NAME)
	await dialog.say(UIStyle.COMPANION_NAME, "Sebagai hadiahnya, kamu bisa kembali ke duniamu. Lihat itu!")
	await dialog.close()

	await _play_portal_reveal()

	await dialog.open()
	await dialog.say("Mong", "Portal itu... akhirnya aku bisa pulang!")
	await dialog.close()


## Portal (Sprite2D di CaveEntrance) muncul: kilat, cincin cahaya, ledakan percikan, lalu
## portal membesar sambil berputar dan berdenyut. Gaya sama dengan animasi pintu di level lain (Fx).
func _play_portal_reveal() -> void:
	var portal: Sprite2D = cave_open_sprite
	var base_scale: Vector2 = portal.scale
	var center: Vector2 = portal.global_position
	var violet := Color(0.82, 0.58, 1.0)

	# Aba-aba: suara, kilat layar, guncangan kamera
	Fx.sfx("portal")
	Fx.flash(Color(0.85, 0.65, 1.0, 0.55), 0.5)
	Fx.shake_camera(player_cam, 6.0, 0.9)
	_play_sfx(SFX_DOOR_OPEN)

	# Cincin cahaya + ledakan percikan di titik portal
	Fx.ring(self, center, Color(0.85, 0.62, 1.0, 0.9), 230.0, 0.9)
	Fx.burst(self, center, violet, 36, 420.0, 0.6, 1.1, 120.0)
	_spawn_sparkles(center)
	Fx.sfx("sparkle", -2.0)

	# Portal menyala terang lalu membesar sambil berputar
	portal.visible = true
	portal.scale = Vector2.ZERO
	portal.rotation = 0.0
	portal.modulate = Color(2.2, 2.0, 2.4, 0.0)
	var glow := _make_glow(center)
	glow.self_modulate = Color(0.8, 0.55, 1.0)
	glow.modulate.a = 0.0
	add_child(glow)

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(portal, "scale", base_scale, 1.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(portal, "modulate:a", 1.0, 0.6)
	tw.tween_property(portal, "rotation", TAU, 1.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(glow, "modulate:a", 0.9, 0.4)
	var tw_after := tw.chain()
	tw_after.tween_property(portal, "modulate", Color.WHITE, 0.5)
	tw_after.parallel().tween_property(glow, "modulate:a", 0.0, 0.9)

	await tw_after.finished
	glow.queue_free()
	door_unlocked = true

	# Portal berdenyut pelan selama menunggu Mong masuk
	var pulse := create_tween().set_loops()
	pulse.tween_property(portal, "scale", base_scale * 1.05, 0.9).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(portal, "scale", base_scale, 0.9).set_trans(Tween.TRANS_SINE)

func _make_glow(pos: Vector2) -> Sprite2D:
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1.0, 0.95, 0.6, 0.95), Color(1.0, 0.85, 0.3, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 1.0])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 256
	tex.height = 256
	var s := Sprite2D.new()
	s.texture = tex
	s.position = pos
	s.scale = Vector2(1.8, 1.4)
	s.modulate.a = 0.0
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	s.material = mat
	return s


func _spawn_sparkles(pos: Vector2) -> void:
	var p := CPUParticles2D.new()
	p.position = pos
	p.amount = 40
	p.lifetime = 1.0
	p.one_shot = true
	p.explosiveness = 0.95
	p.direction = Vector2(0.0, -1.0)
	p.spread = 180.0
	p.initial_velocity_min = 120.0
	p.initial_velocity_max = 320.0
	p.gravity = Vector2(0.0, 380.0)
	p.scale_amount_min = 4.0
	p.scale_amount_max = 8.0
	p.color = Color(1.0, 0.88, 0.25)
	p.emitting = true
	add_child(p)
	get_tree().create_timer(2.0).timeout.connect(p.queue_free)


func _play_sfx(stream: AudioStream) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func _on_cave_entered(body: Node2D) -> void:
	if body is Player and door_unlocked:
		_finish_level()


func _finish_level() -> void:
	if level_finished or game_lost:
		return
	level_finished = true
	timer_running = false
	player.controls_locked = true
	_fade_out_bgm(1.2)
	Fx.sfx("portal" if 4 == 4 else "whoosh")
	Fx.ring(self, cave.global_position + Vector2(80.0, 50.0), Color(1.0, 1.0, 0.7, 0.9), 150.0, 0.6)
	# Animasi masuk pintu: monyet mengecil & meredup (ada di Player.complete_level)
	player.complete_level(cave.global_position + ENTER_OFFSET)
	await player.reached_goal
	_on_reached_goal()


# ---------------------------------------------------------------------------
# 4. Level berhasil, bintang, lanjut
# ---------------------------------------------------------------------------

func calculate_stars(time_s: float, bananas: int, total: int) -> int:
	if time_s <= TIME_3_STAR:
		return 3 # selesai dalam batas waktu
	if total > 0 and bananas >= total:
		return 2 # semua pisang terkumpul
	return 1 # selesai


func _on_reached_goal() -> void:
	var stars: int = calculate_stars(play_time, banana_count, total_bananas)
	GameState.complete_level(LEVEL_ID, play_time, banana_count, total_bananas, stars)
	print("Level %d selesai | waktu=%.1f s | pisang=%d/%d | bintang=%d" % [LEVEL_ID, play_time, banana_count, total_bananas, stars])
	_after_portal()


## Setelah Mong masuk portal. Scene berikutnya belum dibuat: isi NEXT_SCENE_AFTER_PORTAL nanti.
const NEXT_SCENE_AFTER_PORTAL: String = ""

func _after_portal() -> void:
	GameState.play_epilog()
	return
	# Sementara (scene portal belum ada): layar menggelap dengan tulisan
	var cl := CanvasLayer.new()
	cl.layer = 100
	add_child(cl)
	var black := ColorRect.new()
	black.color = Color(0, 0, 0, 0)
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	cl.add_child(black)
	var lbl := Label.new()
	lbl.text = "Scene portal menyusul..."
	lbl.modulate.a = 0.0
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cl.add_child(lbl)
	var tw := create_tween()
	tw.tween_property(black, "color", Color(0, 0, 0, 1), 1.2)
	tw.tween_property(lbl, "modulate:a", 1.0, 0.6)


func _on_next_level_pressed() -> void:
	# Progres sudah tersimpan (level ini selesai, level berikutnya terbuka)
	GameState.complete_level(LEVEL_ID, play_time, banana_count, total_bananas, calculate_stars(play_time, banana_count, total_bananas))
	if NEXT_LEVEL_SCENE != "" and ResourceLoader.exists(NEXT_LEVEL_SCENE):
		get_tree().paused = false
		get_tree().change_scene_to_file(NEXT_LEVEL_SCENE)
	else:
		result.show_notice("Kamu sudah sampai di akhir petualangan! Terima kasih sudah bermain!")


# ---------------------------------------------------------------------------
# Pause / navigasi
# ---------------------------------------------------------------------------

func _build_pause_menu() -> void:
	pause_menu = PauseMenuScript.new()
	hud.add_child(pause_menu)
	pause_menu.resume_pressed.connect(_toggle_pause)
	pause_menu.restart_confirmed.connect(_on_btn_restart_pressed)
	pause_menu.menu_confirmed.connect(_on_btn_menu_pressed)


func _unhandled_input(event: InputEvent) -> void:
	# Esc membuka menu pause (menutupnya ditangani PauseMenu sendiri)
	if event.is_action_pressed("ui_cancel") and not get_tree().paused:
		_toggle_pause()


func _toggle_pause() -> void:
	if game_lost or level_finished:
		return
	if _busy and not get_tree().paused:
		return # lagi cutscene / dialog / minigame
	var now_paused: bool = not get_tree().paused
	get_tree().paused = now_paused
	if now_paused:
		pause_menu.open()
	else:
		pause_menu.close()


func _on_btn_restart_pressed() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


## Tombol "Menu" di layar hasil (berhasil / gagal) -> kembali ke menu pilih level.
func _on_result_menu_pressed() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/ui/level_select.tscn")


func _on_btn_menu_pressed() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
