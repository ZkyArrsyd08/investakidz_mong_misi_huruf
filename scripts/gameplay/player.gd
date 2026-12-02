extends CharacterBody2D
class_name Player

## Player script for Mong (Mario-style platformer controller)
## Supports smooth movement, responsive jumping, squash & stretch, and enemy stomping.

signal letter_collected(letter_name: String)
signal banana_collected(amount: int)
signal player_died
signal life_lost(lives_left: int)
signal game_over
signal reached_goal

@export var move_speed: float = 320.0
@export var acceleration: float = 1800.0
@export var friction: float = 1400.0
@export var jump_velocity: float = -1000.0
@export var fall_gravity_multiplier: float = 1.35
@export var coyote_time: float = 0.12
@export var jump_buffer_time: float = 0.12

var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity", 980.0) * 1.6
var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var is_dead: bool = false
var is_bouncing: bool = false # lagi terpental (jamur / injak harimau): lompatan tidak dipotong
var respawn_position: Vector2 = Vector2.ZERO
var controls_locked: bool = false # true saat cutscene / dialog / minigame: input pemain diabaikan
var forced_direction: float = 0.0 # dipakai walk_to() agar Mong jalan sendiri (otomatis)
var base_scale: Vector2 = Vector2.ONE # ukuran asli sprite (di-set di scene), dipakai efek squash

# --- Nyawa & respawn ---
const MAX_LIVES: int = 5
const TRAIL_STEP: float = 40.0 # jarak minimal antar titik jejak pijakan
const TRAIL_MAX: int = 60
const RESPAWN_BACK_FALL: float = 160.0 # jatuh ke jurang: mundur sedikit dari tepi
const RESPAWN_BACK_TIGER: float = 230.0 # mati kena harimau: muncul tak jauh dari harimau
const INVINCIBLE_AFTER_RESPAWN: float = 1.8

var lives: int = MAX_LIVES
var invincible_time: float = 0.0
var _trail: Array[Vector2] = [] # jejak posisi pijakan terakhir (untuk titik respawn)

const TEX_IDLE: Texture2D = preload("res://assets/levels/level_1/player/mong.png")
const TEX_WALK: Array[Texture2D] = [
	preload("res://assets/levels/level_1/player/mong_walk_1.png"),
	preload("res://assets/levels/level_1/player/mong_walk_2.png"),
]
const TEX_JUMP: Texture2D = preload("res://assets/levels/level_1/player/mong_jump.png")
const WALK_FRAME_TIME: float = 0.14
const SFX_BANANA: AudioStream = preload("res://assets/audio/sfx/sfx_banana.mp3")
const SFX_JUMP: AudioStream = preload("res://assets/audio/sfx/sfx_jump.mp3")

var walk_timer: float = 0.0
var walk_index: int = 0

@onready var sprite: Sprite2D = $Sprite2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	base_scale = sprite.scale
	respawn_position = global_position


var _step_timer: float = 0.0
var _prev_vy: float = 0.0


## Posisi kaki Mong (untuk debu / percikan).
func _feet() -> Vector2:
	var half_h: float = 30.0
	if collision_shape and collision_shape.shape:
		half_h = collision_shape.shape.get_rect().size.y * 0.5
	var base: Vector2 = collision_shape.global_position if collision_shape else global_position
	return base + Vector2(0.0, half_h)


func _physics_process(delta: float) -> void:
	if is_dead:
		return

	# Kebal sebentar setelah respawn (berkedip)
	if invincible_time > 0.0:
		invincible_time -= delta
		sprite.modulate.a = 0.4 if int(invincible_time * 10.0) % 2 == 0 else 1.0
		if invincible_time <= 0.0:
			sprite.modulate.a = 1.0

	# Handle timers
	if is_on_floor():
		coyote_timer = coyote_time
	else:
		coyote_timer -= delta

	if Input.is_action_just_pressed("jump") and not controls_locked:
		jump_buffer_timer = jump_buffer_time
	else:
		jump_buffer_timer -= delta

	# Apply gravity
	if not is_on_floor():
		var current_gravity := gravity
		# Snappy Mario-style falling: falls faster when descending or when jump is released early
		if velocity.y > 0 or (not Input.is_action_pressed("jump") and not is_bouncing):
			current_gravity *= fall_gravity_multiplier
		velocity.y += current_gravity * delta
		velocity.y = min(velocity.y, 1100.0)

	if velocity.y >= 0.0:
		is_bouncing = false

	# Jump execution
	if jump_buffer_timer > 0.0 and coyote_timer > 0.0:
		velocity.y = jump_velocity
		jump_buffer_timer = 0.0
		coyote_timer = 0.0
		is_bouncing = false
		_play_sfx(SFX_JUMP)
		_squash_and_stretch(Vector2(0.85, 1.25))
		Fx.dust(get_parent(), _feet(), 7)
		Fx.ring(get_parent(), _feet(), Color(1, 1, 1, 0.5), 38.0, 0.3)

	# Horizontal Movement
	var direction: float = 0.0
	if forced_direction != 0.0:
		direction = forced_direction
	elif not controls_locked:
		direction = Input.get_axis("move_left", "move_right")
	if direction != 0.0:
		velocity.x = move_toward(velocity.x, direction * move_speed, acceleration * delta)
		sprite.flip_h = direction < 0
	else:
		velocity.x = move_toward(velocity.x, 0.0, friction * delta)

	var was_in_air := not is_on_floor()
	_prev_vy = velocity.y

	move_and_slide()

	# Langkah kaki + debu saat berlari
	if is_on_floor() and absf(velocity.x) > 90.0 and not controls_locked:
		_step_timer -= delta
		if _step_timer <= 0.0:
			_step_timer = 0.27
			Fx.sfx_var("step", 0.0, 0.12)
			Fx.dust(get_parent(), _feet(), 2, -signf(velocity.x))
	else:
		_step_timer = 0.0

	_update_animation(delta, direction)
	_record_trail()

	# Landing squash effect
	if was_in_air and is_on_floor():
		_squash_and_stretch(Vector2(1.2, 0.8))
		if _prev_vy > 220.0:
			Fx.sfx_var("land", clampf((_prev_vy - 500.0) / 400.0, -3.0, 2.0), 0.08)
			Fx.dust(get_parent(), _feet(), 8)

	# Check falling into bottom pit (below level bounds)
	if global_position.y > 900.0:
		die()


func _update_animation(delta: float, direction: float) -> void:
	# Di udara: pakai gambar lompat
	if not is_on_floor():
		sprite.texture = TEX_JUMP
		walk_timer = 0.0
		return
	# Di tanah & bergerak: gantian 2 frame jalan (kaki kanan-kiri)
	if direction != 0.0 and absf(velocity.x) > 20.0:
		walk_timer += delta
		if walk_timer >= WALK_FRAME_TIME:
			walk_timer = 0.0
			walk_index = (walk_index + 1) % TEX_WALK.size()
		sprite.texture = TEX_WALK[walk_index]
	else:
		walk_timer = 0.0
		walk_index = 0
		sprite.texture = TEX_IDLE


func _squash_and_stretch(target_scale: Vector2) -> void:
	var tween := create_tween()
	tween.tween_property(sprite, "scale", base_scale * target_scale, 0.08)
	tween.tween_property(sprite, "scale", base_scale, 0.12)


func bounce(bounce_power: float = -650.0) -> void:
	velocity.y = bounce_power
	is_bouncing = true
	_squash_and_stretch(Vector2(0.8, 1.25))
	Fx.sfx("bounce")
	Fx.ring(get_parent(), _feet(), Color(0.6, 1.0, 0.5, 0.8), 60.0, 0.4)
	Fx.burst(get_parent(), _feet(), Color(0.7, 1.0, 0.5), 8, 200.0, 0.35, 0.5, 400.0)


func collect_letter(letter_name: String) -> void:
	letter_collected.emit(letter_name)
	_squash_and_stretch(Vector2(1.15, 1.15))
	Fx.sfx("letter")
	var up: Vector2 = global_position + Vector2(0.0, -70.0)
	Fx.burst(get_parent(), up, Color(1.0, 0.9, 0.3), 22, 340.0, 0.6, 0.9, 250.0)
	Fx.ring(get_parent(), up, Color(1.0, 0.95, 0.5, 0.85), 80.0, 0.5)
	Fx.float_text(get_parent(), up + Vector2(0.0, -20.0), "%s!" % letter_name.to_upper(), Color(1.0, 0.95, 0.4), 44, 90.0)


func _play_sfx(stream: AudioStream) -> void:
	var snd := AudioStreamPlayer.new()
	snd.stream = stream
	add_child(snd)
	snd.finished.connect(snd.queue_free)
	snd.play()


func collect_banana() -> void:
	banana_collected.emit(1)
	Fx.burst(get_parent(), global_position + Vector2(0.0, -40.0), Color(1.0, 0.9, 0.2), 7, 170.0, 0.3, 0.45, 300.0)
	var snd := AudioStreamPlayer.new()
	snd.stream = SFX_BANANA
	add_child(snd)
	snd.finished.connect(snd.queue_free)
	snd.play()


## Mong berjalan otomatis ke posisi x tertentu (dipakai saat menuju pintu).
func walk_to(target_x: float, timeout: float = 8.0) -> void:
	var elapsed: float = 0.0
	while elapsed < timeout and not is_dead:
		var dx: float = target_x - global_position.x
		if absf(dx) < 10.0:
			break
		forced_direction = signf(dx)
		await get_tree().physics_frame
		if not get_tree().paused:
			elapsed += get_physics_process_delta_time()
	forced_direction = 0.0
	velocity.x = 0.0


func complete_level(cave_target: Vector2 = Vector2.INF) -> void:
	if is_dead:
		return
	is_dead = true
	velocity = Vector2.ZERO
	sprite.flip_h = false
	sprite.texture = TEX_WALK[0]

	# Animasi masuk goa: monyet jalan ke dalam sambil mengecil & meredup
	var target := cave_target
	if target == Vector2.INF:
		target = sprite.global_position + Vector2(90.0, 0.0)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(sprite, "global_position", target, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(sprite, "scale", base_scale * 0.04, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_property(sprite, "modulate", Color(0.25, 0.2, 0.2, 0.0), 1.1).set_ease(Tween.EASE_IN)
	await tween.finished
	reached_goal.emit()


func _record_trail() -> void:
	if not is_on_floor() or controls_locked:
		return
	if _trail.is_empty() or global_position.distance_to(_trail[_trail.size() - 1]) >= TRAIL_STEP:
		_trail.append(global_position)
		if _trail.size() > TRAIL_MAX:
			_trail.pop_front()


## Cari titik pijakan sebelumnya yang jaraknya (horizontal) minimal `back` dari `ref_x`.
func _find_respawn_point(ref_x: float, back: float) -> Vector2:
	if _trail.is_empty():
		return respawn_position
	var best: Vector2 = _trail[0]
	for i in range(_trail.size() - 1, -1, -1):
		best = _trail[i]
		if absf(best.x - ref_x) >= back:
			break
	return best


## cause: "fall" (jatuh ke jurang) atau "tiger" (kena harimau).
func die(cause: String = "fall") -> void:
	if is_dead:
		return
	# Setelah respawn Mong kebal dari harimau sebentar (jurang tetap mematikan)
	if cause == "tiger" and invincible_time > 0.0:
		return
	is_dead = true
	player_died.emit()
	lives -= 1
	life_lost.emit(lives)

	# Titik respawn: dekat harimau / mundur sedikit dari tepi jurang
	var ref_x: float = global_position.x
	var back: float = RESPAWN_BACK_TIGER
	if cause == "fall":
		back = RESPAWN_BACK_FALL
		if not _trail.is_empty():
			ref_x = _trail[_trail.size() - 1].x
	var spawn_point: Vector2 = _find_respawn_point(ref_x, back)

	# Animasi mati
	velocity = Vector2.ZERO
	Fx.sfx("hurt")
	Fx.burst(get_parent(), global_position, Color(1.0, 0.45, 0.35), 18, 330.0, 0.5, 0.7, 700.0)
	Fx.ring(get_parent(), global_position, Color(1.0, 0.5, 0.4, 0.8), 90.0, 0.4)
	Fx.shake_camera(get_node_or_null("Camera2D") as Camera2D, 12.0, 0.35)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(sprite, "modulate:a", 0.3, 0.4)
	tween.tween_property(sprite, "rotation", 0.6 * (-1.0 if sprite.flip_h else 1.0), 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(0.6).timeout

	if lives <= 0:
		game_over.emit()
		return # tetap mati; level_1 menampilkan layar KALAH
	respawn(spawn_point)


func respawn(point: Vector2 = Vector2.INF) -> void:
	if point == Vector2.INF:
		point = respawn_position
	global_position = point
	velocity = Vector2.ZERO
	is_dead = false
	invincible_time = INVINCIBLE_AFTER_RESPAWN
	sprite.modulate.a = 1.0
	sprite.rotation = 0.0
	Fx.sfx("respawn")
	Fx.burst(get_parent(), point, Color(0.6, 0.95, 1.0), 16, 260.0, 0.5, 0.7, -100.0)
	Fx.ring(get_parent(), point, Color(0.7, 1.0, 1.0, 0.8), 80.0, 0.5)
	var cam := get_node_or_null("Camera2D") as Camera2D
	if cam:
		cam.reset_smoothing()
	_squash_and_stretch(Vector2(1.2, 0.8))
