extends Control

## Main Menu script for MONG Baca&Tulis
## Handles button interactions and animations on the title screen.

@onready var btn_play: TextureButton = %BtnPlay
@onready var btn_sound: TextureButton = %BtnSound
@onready var btn_settings: TextureButton = %BtnSettings
@onready var btn_trophy: TextureButton = %BtnTrophy
@onready var btn_info: TextureButton = %BtnInfo
@onready var logo: TextureRect = %Logo
@onready var anim_player: AnimationPlayer = %AnimationPlayer

const BGM: AudioStream = preload("res://assets/audio/bgm/menu_utama.mp3") # suara menu lama (tetap dipertahankan)
const BGM_RETRO: AudioStream = preload("res://assets/audio/bgm/bgm_main_menu.mp3") # BGM retro, sama dengan halaman Pilih Level
const SettingsMenuScript = preload("res://scripts/ui/settings_menu.gd")
const InfoPopupsScript = preload("res://scripts/ui/info_popups.gd")
var info_popups # popup Info & Koleksi (dibuat lewat kode)
const LEVEL_SELECT_SCENE: String = "res://scenes/ui/level_select.tscn"

var is_sound_on: bool = true
var bgm_player: AudioStreamPlayer
var bgm_retro_player: AudioStreamPlayer
var _starting: bool = false # true saat transisi MULAI berjalan (cegah klik ganda)
var settings_menu # SettingsMenu (dibuat lewat kode)


func _ready() -> void:
	_start_bgm()
	_connect_signals()
	_setup_hover_animations()
	_build_settings_menu()
	btn_play.set_meta("fx_no_click", true) # tombol MULAI punya bunyi sendiri (ui_start)
	_setup_menu_animations()
	# Play intro animation if available
	if anim_player and anim_player.has_animation("intro"):
		anim_player.play("intro")


# ---------------------------------------------------------------------------
# Animasi menu: latar bernapas, logo memantul masuk lalu melayang, tombol pop-in,
# tombol MULAI berdenyut + gelombang cahaya, partikel daun & kilau.
# ---------------------------------------------------------------------------

var _bg: TextureRect
var _pulse_tw: Tween
var _hover_btn: TextureButton
var _bg_t: float = 0.0


func _center_pivot(c: Control) -> void:
	c.pivot_offset = c.size * 0.5
	if not c.resized.is_connected(_on_pivot_resized.bind(c)):
		c.resized.connect(_on_pivot_resized.bind(c))


func _on_pivot_resized(c: Control) -> void:
	c.pivot_offset = c.size * 0.5


func _setup_menu_animations() -> void:
	# Lapisan partikel (daun jatuh + kilau) di atas latar, di bawah tombol
	var amb: Node = Fx.ambient(self, "menu", false, false)
	move_child(amb, 1)

	# Latar: napas pelan (zoom kecil) + geser mengikuti mouse (paralaks)
	_bg = get_node_or_null("Background") as TextureRect
	if _bg:
		_bg.pivot_offset = _bg.size * 0.5
		_bg.resized.connect(func() -> void: _bg.pivot_offset = _bg.size * 0.5)
		_bg.scale = Vector2(1.04, 1.04)
		var bt := create_tween().set_loops()
		bt.tween_property(_bg, "scale", Vector2(1.075, 1.075), 7.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		bt.tween_property(_bg, "scale", Vector2(1.04, 1.04), 7.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	# Logo: masuk memantul, lalu melayang pelan
	_center_pivot(logo)
	var logo_y: float = logo.position.y
	logo.scale = Vector2(0.2, 0.2)
	logo.modulate.a = 0.0
	logo.position.y = logo_y - 90.0
	var lt := create_tween()
	lt.set_parallel(true)
	lt.tween_interval(0.15)
	lt.chain().set_parallel(true)
	lt.tween_property(logo, "scale", Vector2.ONE, 0.9).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	lt.tween_property(logo, "modulate:a", 1.0, 0.3)
	lt.tween_property(logo, "position:y", logo_y, 0.9).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	lt.chain().tween_callback(func() -> void: _start_logo_float(logo_y))
	get_tree().create_timer(0.35).timeout.connect(func() -> void: Fx.sfx("sparkle"))

	# Tombol: pop-in satu per satu
	var all_btns: Array[TextureButton] = [btn_play, btn_info, btn_trophy, btn_sound, btn_settings]
	for i in all_btns.size():
		var b: TextureButton = all_btns[i]
		_center_pivot(b)
		b.scale = Vector2.ZERO
		var tw := create_tween()
		tw.tween_interval(0.55 + 0.1 * float(i))
		tw.tween_property(b, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if b == btn_play:
			tw.tween_callback(_start_play_pulse)
	get_tree().create_timer(0.6).timeout.connect(func() -> void: Fx.sfx("ui_open"))
	_ring_loop()


func _start_logo_float(base_y: float) -> void:
	var tw := create_tween().set_loops()
	tw.set_parallel(true)
	tw.tween_property(logo, "position:y", base_y - 7.0, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(logo, "rotation", 0.018, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.chain().set_parallel(true)
	tw.tween_property(logo, "position:y", base_y + 5.0, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(logo, "rotation", -0.018, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _start_play_pulse() -> void:
	if _pulse_tw and _pulse_tw.is_valid():
		_pulse_tw.kill()
	if _starting or _hover_btn == btn_play:
		return
	_pulse_tw = create_tween().set_loops()
	_pulse_tw.tween_property(btn_play, "scale", Vector2(1.07, 1.07), 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_pulse_tw.tween_property(btn_play, "scale", Vector2.ONE, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Gelombang cahaya dari tombol MULAI tiap beberapa detik
func _ring_loop() -> void:
	while is_inside_tree() and not _starting:
		await get_tree().create_timer(2.4).timeout
		if not is_inside_tree() or _starting:
			return
		var c: Vector2 = btn_play.global_position + btn_play.size * 0.5 * btn_play.get_global_transform().get_scale()
		Fx.ring(self, c, Color(1.0, 0.95, 0.55, 0.65), 140.0, 1.0)


func _process(delta: float) -> void:
	if _bg == null:
		return
	# paralaks halus mengikuti mouse
	var vp: Vector2 = get_viewport_rect().size
	var m: Vector2 = get_viewport().get_mouse_position()
	var off: Vector2 = ((m / vp) - Vector2(0.5, 0.5)).clamp(Vector2(-0.5, -0.5), Vector2(0.5, 0.5)) * -26.0
	_bg.position = _bg.position.lerp(off, clampf(delta * 3.0, 0.0, 1.0))


func _start_bgm() -> void:
	# BGM main menu (sekali putar, tidak loop). Ikut dimatikan tombol sound karena memakai bus Master.
	var stream: AudioStreamMP3 = BGM as AudioStreamMP3
	if stream:
		stream.loop = false
	bgm_player = AudioStreamPlayer.new()
	bgm_player.stream = BGM
	bgm_player.volume_db = -6.0
	bgm_player.bus = &"Music" # diatur lewat slider Musik di menu pause / AudioSettings
	add_child(bgm_player)
	bgm_player.play()

	# BGM retro (sama seperti di halaman Pilih Level), diputar bersamaan dengan suara di atas
	bgm_retro_player = AudioStreamPlayer.new()
	bgm_retro_player.stream = BGM_RETRO
	bgm_retro_player.volume_db = -6.0
	bgm_retro_player.bus = &"Music"
	add_child(bgm_retro_player)
	bgm_retro_player.play()


func _connect_signals() -> void:
	btn_play.pressed.connect(_on_play_pressed)
	btn_sound.pressed.connect(_on_sound_pressed)
	btn_settings.pressed.connect(_on_settings_pressed)
	btn_trophy.pressed.connect(_on_trophy_pressed)
	btn_info.pressed.connect(_on_info_pressed)


func _build_settings_menu() -> void:
	# Ditambahkan paling akhir supaya tampil di atas semua tombol menu
	settings_menu = SettingsMenuScript.new()
	add_child(settings_menu)
	info_popups = InfoPopupsScript.new()
	add_child(info_popups)


func _setup_hover_animations() -> void:
	# Add hover scale effect for all buttons
	var buttons: Array[TextureButton] = [btn_play, btn_sound, btn_settings, btn_trophy, btn_info]
	for btn in buttons:
		btn.mouse_entered.connect(_on_button_hover.bind(btn))
		btn.mouse_exited.connect(_on_button_unhover.bind(btn))


func _on_button_hover(btn: TextureButton) -> void:
	_hover_btn = btn
	if btn == btn_play and _pulse_tw and _pulse_tw.is_valid():
		_pulse_tw.kill()
	var tween := create_tween()
	tween.tween_property(btn, "scale", Vector2(1.1, 1.1), 0.15).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func _on_button_unhover(btn: TextureButton) -> void:
	if _hover_btn == btn:
		_hover_btn = null
	var tween := create_tween()
	tween.tween_property(btn, "scale", Vector2(1.0, 1.0), 0.15).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	if btn == btn_play and not _starting:
		tween.tween_callback(_start_play_pulse)


func _on_play_pressed() -> void:
	if _starting:
		return
	_starting = true
	if _pulse_tw and _pulse_tw.is_valid():
		_pulse_tw.kill()
	Fx.sfx("ui_start")
	Fx.burst(self, btn_play.global_position + btn_play.size * 0.5, Color(1.0, 0.9, 0.35), 22, 380.0, 0.6, 0.8, 300.0)
	_press_animation(btn_play)
	# BGM menu memudar bersama layar
	var fade := create_tween().set_parallel(true)
	if bgm_player:
		fade.tween_property(bgm_player, "volume_db", -40.0, 0.6)
	if bgm_retro_player:
		fade.tween_property(bgm_retro_player, "volume_db", -40.0, 0.6)
	# Layar memudar menjadi hitam (juga menahan klik berikutnya)
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var black := ColorRect.new()
	black.color = Color(0, 0, 0, 0)
	black.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(black)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tw := create_tween()
	tw.tween_property(black, "color:a", 1.0, 0.6)
	await tw.finished
	# Pertama kali: prolog -> Daftar Level. Sesudahnya langsung Daftar Level (fade in dari hitam).
	if GameState.should_play_prologue():
		get_tree().change_scene_to_file("res://scenes/story/prolog.tscn")
	else:
		GameState.fade_in_pending = true
		get_tree().change_scene_to_file(LEVEL_SELECT_SCENE)


func _on_sound_pressed() -> void:
	is_sound_on = !is_sound_on
	# Toggle master audio bus
	var master_bus_idx := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_mute(master_bus_idx, !is_sound_on)
	
	if is_sound_on:
		btn_sound.modulate = Color.WHITE
	else:
		btn_sound.modulate = Color(1.0, 1.0, 1.0, 0.5)
	
	_press_animation(btn_sound)
	print("Sound toggled: ", "ON" if is_sound_on else "OFF")


func _on_settings_pressed() -> void:
	_press_animation(btn_settings)
	settings_menu.open()


func _on_trophy_pressed() -> void:
	_press_animation(btn_trophy)
	info_popups.open_trophy()


func _on_info_pressed() -> void:
	_press_animation(btn_info)
	info_popups.open_info()


func _press_animation(btn: TextureButton) -> void:
	var tween := create_tween()
	tween.tween_property(btn, "scale", Vector2(0.9, 0.9), 0.08)
	tween.tween_property(btn, "scale", Vector2(1.0, 1.0), 0.08)
