extends Control

## Layar PILIH LEVEL. Semua gambar (background, judul, kartu, tombol) dan posisinya sudah ada di
## scenes/level_select.tscn. Script ini hanya:
##   - memasang kartu GEMBOK pada level yang belum terbuka (dari progres GameState)
##   - menampilkan bintang hasil di bawah kartu level yang sudah selesai
##   - membuka scene level, atau kembali ke menu utama
## Aturan buka: Level 1 selalu terbuka; level N terbuka kalau level N-1 sudah selesai.
## Level 4 ditahan dulu (belum dibuka) sampai levelnya siap.

const BGM: AudioStream = preload("res://assets/audio/bgm/bgm_main_menu.mp3")
const SFX_LOCKED: AudioStream = preload("res://assets/audio/sfx/sfx_wrong.wav")
const MENU_SCENE: String = "res://scenes/ui/main_menu.tscn"
const UIStyle = preload("res://scripts/ui/ui_style.gd")

# Kartu terbuka (Group 30-33) dan kartu gembok (Group 43-45) untuk Level 1..4
const TEX_OPEN: Array = [
	preload("res://assets/ui/level_select/Group 30.png"),
	preload("res://assets/ui/level_select/Group 31.png"),
	preload("res://assets/ui/level_select/Group 32.png"),
	preload("res://assets/ui/level_select/Group 33.png"),
]
const TEX_LOCK: Array = [
	preload("res://assets/ui/level_select/Group 30.png"),
	preload("res://assets/ui/level_select/Group 43.png"),
	preload("res://assets/ui/level_select/Group 44.png"),
	preload("res://assets/ui/level_select/Group 45.png"),
]
const LEVEL_SCENES: Array = [
	"res://scenes/levels/level_1.tscn",
	"res://scenes/levels/level_2.tscn",
	"res://scenes/levels/level_3.tscn",
	"res://scenes/levels/level_4.tscn",
]
const HOLD_LEVELS: Array = [] # semua level sudah dibuka
const STAR_SIZE: float = 34.0
const STAR_GAP: float = 6.0

@onready var level_buttons: Array = [$Level1, $Level2, $Level3, $Level4]
@onready var btn_back: TextureButton = $BtnKembali
@onready var btn_settings: TextureButton = $BtnPause

const SettingsMenuScript = preload("res://scripts/ui/settings_menu.gd")
var _settings_menu: Control

var _notice: Label
var _notice_tw: Tween
var _sfx: AudioStreamPlayer
var _bgm: AudioStreamPlayer
var _leaving: bool = false
var _fade: ColorRect


## Ikon bintang hasil level (digambar lewat kode).
class StarIcon extends Control:
	var filled: bool = false

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r_out: float = minf(size.x, size.y) * 0.5 - 2.0
		var r_in: float = r_out * 0.48
		var pts := PackedVector2Array()
		for i in 10:
			var ang: float = -PI * 0.5 + float(i) * PI / 5.0
			var rad: float = r_out if i % 2 == 0 else r_in
			pts.append(c + Vector2(cos(ang), sin(ang)) * rad)
		var fill := Color(1.0, 0.82, 0.12) if filled else Color(0.3, 0.22, 0.16, 0.55)
		var edge := Color(0.42, 0.2, 0.04) if filled else Color(0.2, 0.14, 0.1, 0.7)
		draw_colored_polygon(pts, fill)
		pts.append(pts[0])
		draw_polyline(pts, edge, 4.0)


func _ready() -> void:
	_sfx = AudioStreamPlayer.new()
	_sfx.stream = SFX_LOCKED
	_sfx.volume_db = -10.0
	add_child(_sfx)

	_build_notice()
	_setup_levels()

	btn_back.pressed.connect(_on_back_pressed)
	# Tombol gerigi (kanan atas) membuka popup Pengaturan
	_settings_menu = SettingsMenuScript.new()
	add_child(_settings_menu)
	btn_settings.pressed.connect(func() -> void:
		if not _leaving:
			_settings_menu.open())
	_start_bgm()
	_setup_animations()

	# Datang dari prolog / menu: mulai dari layar hitam lalu fade in
	if GameState.fade_in_pending:
		GameState.fade_in_pending = false
		_fade_in_from_black()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_back_pressed()


# ---------------------------------------------------------------------------
# Kartu level: terbuka / gembok + bintang
# ---------------------------------------------------------------------------

func _setup_levels() -> void:
	for i in level_buttons.size():
		var btn := level_buttons[i] as TextureButton
		var level_id: int = i + 1
		var locked: bool = _is_locked(level_id)
		btn.texture_normal = TEX_LOCK[i] if locked else TEX_OPEN[i]
		btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		btn.pressed.connect(_on_level_pressed.bind(level_id))
		if not locked:
			_add_stars(btn, _stars_of(level_id))


func _is_locked(level_id: int) -> bool:
	if HOLD_LEVELS.has(level_id):
		return true
	if level_id == 1:
		return false
	return not GameState.is_level_completed(level_id - 1)


func _stars_of(level_id: int) -> int:
	var data: Dictionary = GameState.levels.get(str(level_id), {})
	return int(data.get("stars", 0))


func _add_stars(btn: Control, stars: int) -> void:
	var row_w: float = STAR_SIZE * 3.0 + STAR_GAP * 2.0
	var x0: float = (btn.size.x - row_w) * 0.5
	for s in 3:
		var st := StarIcon.new()
		st.filled = s < stars
		st.size = Vector2(STAR_SIZE, STAR_SIZE)
		st.position = Vector2(x0 + float(s) * (STAR_SIZE + STAR_GAP), btn.size.y + 4.0)
		st.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(st)


# ---------------------------------------------------------------------------
# Interaksi
# ---------------------------------------------------------------------------

func _on_level_pressed(level_id: int) -> void:
	if _leaving:
		return
	if HOLD_LEVELS.has(level_id):
		_show_notice("Level %d segera hadir!" % level_id)
		return
	if _is_locked(level_id):
		_sfx.play()
		var lb := level_buttons[level_id - 1] as TextureButton
		Fx.shake_node(lb, 10.0, 0.35)
		_show_notice("Selesaikan Level %d dulu ya!" % (level_id - 1))
		return
	_leaving = true
	GameState.fade_in_pending = true
	# Kartu melonjak + percikan, lalu layar memudar
	var card := level_buttons[level_id - 1] as TextureButton
	Fx.sfx("ui_start")
	Fx.burst(self, card.global_position + card.size * 0.5, Color(1.0, 0.9, 0.4), 26, 420.0, 0.6, 0.8, 300.0)
	var pop := create_tween()
	pop.tween_property(card, "scale", Vector2(1.18, 1.18), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(card, "scale", Vector2(1.05, 1.05), 0.12)
	_fade_out_then_change(LEVEL_SCENES[level_id - 1])


func _on_back_pressed() -> void:
	if _leaving:
		return
	_leaving = true
	_fade_out_then_change(MENU_SCENE)


func _fade_out_then_change(scene_path: String) -> void:
	var tw := create_tween()
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tw.tween_property(_fade, "color:a", 1.0, 0.35)
	tw.tween_callback(func() -> void: GameState.go_to_scene(scene_path))


func _fade_in_from_black() -> void:
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(black)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tw := create_tween()
	tw.tween_property(black, "color:a", 0.0, 0.9)
	tw.tween_callback(black.queue_free)



# ---------------------------------------------------------------------------
# Animasi: latar bernapas, judul jatuh memantul, kartu masuk bergantian lalu
# melayang pelan, kartu level berikutnya berdenyut + bercahaya, hover membesar.
# ---------------------------------------------------------------------------

var _bg: TextureRect


func _setup_animations() -> void:
	move_child(Fx.ambient(self, "menu", false, false), 1)
	Fx.sfx("whoosh", -4.0)

	# Latar
	_bg = get_node_or_null("Background") as TextureRect
	if _bg:
		_bg.pivot_offset = _bg.size * 0.5
		_bg.resized.connect(func() -> void: _bg.pivot_offset = _bg.size * 0.5)
		_bg.scale = Vector2(1.03, 1.03)
		var bt := create_tween().set_loops()
		bt.tween_property(_bg, "scale", Vector2(1.07, 1.07), 8.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		bt.tween_property(_bg, "scale", Vector2(1.03, 1.03), 8.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	# Judul "Pilih Level"
	var judul := get_node_or_null("Judul") as Control
	if judul:
		judul.pivot_offset = judul.size * 0.5
		var jy: float = judul.position.y
		judul.position.y = jy - 160.0
		judul.modulate.a = 0.0
		var jt := create_tween()
		jt.set_parallel(true)
		jt.tween_property(judul, "position:y", jy, 0.8).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		jt.tween_property(judul, "modulate:a", 1.0, 0.25)
		jt.chain().tween_callback(func() -> void:
			var sw := judul.create_tween().set_loops()
			sw.tween_property(judul, "rotation", 0.015, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			sw.tween_property(judul, "rotation", -0.015, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT))

	# Tombol kembali: geser masuk
	btn_back.pivot_offset = btn_back.size * 0.5
	btn_back.scale = Vector2.ZERO
	var bb := create_tween()
	bb.tween_interval(0.6)
	bb.tween_property(btn_back, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	btn_settings.pivot_offset = btn_settings.size * 0.5
	btn_settings.scale = Vector2.ZERO
	var bs := create_tween()
	bs.tween_interval(0.7)
	bs.tween_property(btn_settings, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	btn_settings.mouse_entered.connect(func() -> void:
		create_tween().tween_property(btn_settings, "scale", Vector2(1.1, 1.1), 0.12))
	btn_settings.mouse_exited.connect(func() -> void:
		create_tween().tween_property(btn_settings, "scale", Vector2.ONE, 0.12))

	# Kartu level
	var next_level: int = _next_playable_level()
	for i in level_buttons.size():
		var card := level_buttons[i] as TextureButton
		var level_id: int = i + 1
		var locked: bool = _is_locked(level_id)
		card.set_meta("fx_no_click", true) # bunyi klik diatur sendiri
		card.pivot_offset = card.size * 0.5
		var base_y: float = card.position.y
		card.position.y = base_y + 260.0
		card.modulate.a = 0.0
		card.scale = Vector2(0.7, 0.7)
		var delay: float = 0.35 + 0.13 * float(i)
		var tw := create_tween()
		tw.tween_interval(delay)
		tw.tween_callback(func() -> void: Fx.sfx("tile_pop", -2.0, 0.85 + 0.1 * float(i)))
		tw.tween_property(card, "modulate:a", 1.0, 0.2)
		tw.parallel().tween_property(card, "position:y", base_y, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(card, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if not locked:
			tw.tween_callback(func() -> void: _start_card_float(card, base_y, float(i) * 0.6))
		card.mouse_entered.connect(_on_card_hover.bind(card, true))
		card.mouse_exited.connect(_on_card_hover.bind(card, false))
		# Bintang hasil: muncul memantul
		var stars: Array = []
		for ch in card.get_children():
			if ch is StarIcon:
				stars.append(ch)
		for k in stars.size():
			var st: Control = stars[k]
			st.pivot_offset = st.size * 0.5
			st.scale = Vector2.ZERO
			var sw := create_tween()
			sw.tween_interval(delay + 0.75 + 0.14 * float(k))
			sw.tween_property(st, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			if st.filled:
				sw.tween_callback(func() -> void:
					Fx.sfx("sparkle", -4.0, 1.0 + 0.12 * float(k))
					Fx.burst(self, st.global_position + st.size * 0.5, Color(1.0, 0.85, 0.2), 8, 160.0, 0.3, 0.5, 200.0))
	if next_level > 0:
		_highlight_loop(level_buttons[next_level - 1] as TextureButton)


## Level pertama yang sudah terbuka tapi belum selesai (tujuan berikutnya pemain).
func _next_playable_level() -> int:
	for i in level_buttons.size():
		var id: int = i + 1
		if not _is_locked(id) and not GameState.is_level_completed(id):
			return id
	return 0


func _start_card_float(card: TextureButton, base_y: float, phase: float) -> void:
	if not is_instance_valid(card):
		return
	var tw := card.create_tween().set_loops()
	tw.tween_interval(phase * 0.3)
	tw.tween_property(card, "position:y", base_y - 6.0, 1.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(card, "position:y", base_y + 3.0, 1.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _on_card_hover(card: TextureButton, entered: bool) -> void:
	if _leaving:
		return
	var tw := create_tween()
	tw.set_parallel(true)
	var locked: bool = _is_locked(level_buttons.find(card) + 1)
	tw.tween_property(card, "scale", Vector2(1.08, 1.08) if entered else Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "self_modulate", (Color(1.12, 1.12, 1.05) if not locked else Color(1.0, 1.0, 1.0)) if entered else Color.WHITE, 0.15)


func _highlight_loop(card: TextureButton) -> void:
	await get_tree().create_timer(1.4).timeout
	while is_inside_tree() and not _leaving and is_instance_valid(card):
		var c: Vector2 = card.global_position + card.size * 0.5
		Fx.ring(self, c, Color(1.0, 0.9, 0.4, 0.7), 190.0, 1.1)
		Fx.burst(self, c + Vector2(randf_range(-90.0, 90.0), randf_range(-60.0, 40.0)), Color(1.0, 0.95, 0.5), 5, 80.0, 0.35, 0.8, -30.0)
		await get_tree().create_timer(2.2).timeout


# ---------------------------------------------------------------------------
# Pesan & musik
# ---------------------------------------------------------------------------

func _build_notice() -> void:
	_notice = Label.new()
	_notice.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_notice.offset_left = 0.0
	_notice.offset_right = 0.0
	_notice.offset_top = -80.0
	_notice.offset_bottom = -30.0
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIStyle.style_outline_label(_notice, 34, Color(1.0, 0.9, 0.6))
	_notice.modulate.a = 0.0
	add_child(_notice)


func _show_notice(text: String) -> void:
	_notice.text = text
	if _notice_tw and _notice_tw.is_valid():
		_notice_tw.kill()
	_notice.modulate.a = 1.0
	_notice_tw = create_tween()
	_notice_tw.tween_interval(1.4)
	_notice_tw.tween_property(_notice, "modulate:a", 0.0, 0.5)


func _start_bgm() -> void:
	_bgm = AudioStreamPlayer.new()
	_bgm.stream = BGM
	_bgm.bus = &"Music"
	add_child(_bgm)
	_bgm.play()


func _exit_tree() -> void:
	if _bgm and is_instance_valid(_bgm):
		_bgm.stop()
