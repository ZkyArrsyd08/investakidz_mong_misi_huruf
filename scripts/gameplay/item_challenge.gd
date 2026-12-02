extends Node

## Tantangan benda di level (peti / berlian / mutiara):
##   1. Mong mendekati benda -> tekan E (atau klik benda)
##   2. Mong menebak nama benda lewat pilihan jawaban (salah = boleh coba lagi)
##   3. Mong mengucapkan nama benda (latihan suara, id-ID) -> benda selesai
## Benda hanya bisa selesai sekali. Setelah selesai, indikatornya disembunyikan.
## Dipasang oleh level controller lewat setup(); tidak mengubah tata letak scene.

const UIStyle = preload("res://scripts/ui/ui_style.gd")
const SpeechPracticeScript = preload("res://scripts/minigames/speech_practice.gd")

const INTERACT_RANGE: float = 170.0
const HEIGHT_TOLERANCE: float = 240.0

var level: Node = null
var item: Node2D = null
var player: Player = null
var dialog = null
## cfg: item_name (untuk dialog), question, choices (Array String), answer (String, salah satu choices),
##      word (kata yang diucapkan, HURUF BESAR), intro, reveal, reward
var cfg: Dictionary = {}

var done: bool = false
var _running: bool = false
var _in_range: bool = false


func setup(p_level: Node, p_item: Node2D, p_player: Player, p_dialog, p_cfg: Dictionary) -> void:
	level = p_level
	item = p_item
	player = p_player
	dialog = p_dialog
	cfg = p_cfg
	_idle_animation()


## Benda tantangan "bernapas" pelan dan berkilau, supaya anak tahu itu bisa disentuh.
func _idle_animation() -> void:
	var spr := item.get_node_or_null("Sprite2D") as Sprite2D
	if spr != null:
		var b: Vector2 = spr.scale
		var tw := spr.create_tween().set_loops()
		tw.tween_property(spr, "scale", b * Vector2(1.04, 0.97), 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(spr, "scale", b * Vector2(0.98, 1.03), 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_sparkle_loop()


func _sparkle_loop() -> void:
	while not done and is_inside_tree() and is_instance_valid(item):
		await get_tree().create_timer(randf_range(0.7, 1.3)).timeout
		if done or not is_inside_tree() or not is_instance_valid(item) or player == null:
			return
		if absf(player.global_position.x - item.global_position.x) < 900.0:
			var off := Vector2(randf_range(-60.0, 60.0), randf_range(-70.0, 30.0))
			Fx.burst(item.get_parent(), item.global_position + off, Color(1.0, 0.95, 0.5), 2, 30.0, 0.4, 0.8, -15.0)


func _process(_delta: float) -> void:
	if done or _running or item == null or player == null:
		_in_range = false
		return
	var dx: float = absf(player.global_position.x - item.global_position.x)
	var dy: float = absf(player.global_position.y - item.global_position.y)
	_in_range = dx <= INTERACT_RANGE and dy < HEIGHT_TOLERANCE and not player.is_dead


func _unhandled_input(event: InputEvent) -> void:
	if done or _running or not _in_range:
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_start()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var m: Vector2 = item.get_global_mouse_position()
		if m.distance_to(item.global_position) < 120.0:
			get_viewport().set_input_as_handled()
			_start()


func _start() -> void:
	if not bool(level.call("_can_start_interaction")):
		return
	_running = true
	level.call("_set_busy", true)
	player.controls_locked = true
	await _run()
	_running = false
	level.call("_set_busy", false)
	player.controls_locked = false


func _run() -> void:
	await dialog.open()
	await dialog.say(UIStyle.COMPANION_NAME, str(cfg.get("intro", "")))

	# 1. Tebak nama bendanya (pilihan diacak, salah boleh coba lagi tanpa hukuman)
	var choices: Array = (cfg.get("choices", []) as Array).duplicate()
	choices.shuffle()
	var answer: String = str(cfg.get("answer", ""))
	var correct_index: int = choices.find(answer)
	if correct_index < 0:
		correct_index = 0 # konfigurasi salah: jangan macet
	while true:
		var pick: int = await dialog.ask(UIStyle.COMPANION_NAME, str(cfg.get("question", "")), choices)
		if pick == correct_index:
			break
		Fx.sfx("lose", -6.0)
		await dialog.say(UIStyle.COMPANION_NAME, "Hampir! Coba perhatikan lagi, lalu tebak sekali lagi ya.")

	Fx.sfx("letter")
	await dialog.say(UIStyle.COMPANION_NAME, str(cfg.get("reveal", "")))
	await dialog.say(UIStyle.COMPANION_NAME, "Sekarang ucapkan namanya dengan suaramu, Mong!")
	await dialog.close()

	# 2. Latihan mengucapkan nama benda (suara)
	await get_tree().create_timer(0.2).timeout
	var practice = SpeechPracticeScript.new()
	practice.configure({"word": str(cfg.get("word", answer.to_upper()))})
	level.add_child(practice)
	await practice.finished
	practice.queue_free()

	# 3. Selesai
	done = true
	GameState.collect_item(str(cfg.get("word", "")))
	Fx.sfx("chest_open")
	Fx.ring(level, item.global_position, Color(1.0, 0.95, 0.5, 0.9), 120.0, 0.6)
	Fx.burst(level, item.global_position + Vector2(0.0, -30.0), Color(1.0, 0.9, 0.35), 26, 380.0, 0.6, 0.9, 400.0)
	var ind := item.get_node_or_null("Sprite2D/Indicator") as CanvasItem
	if ind != null:
		ind.visible = false
	await dialog.open()
	await dialog.say(UIStyle.COMPANION_NAME, str(cfg.get("reward", "Hebat, Mong!")))
	await dialog.close()
	await get_tree().create_timer(0.2).timeout
