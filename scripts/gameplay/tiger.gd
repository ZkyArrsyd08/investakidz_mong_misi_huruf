extends CharacterBody2D
class_name TigerEnemy

## Musuh patroli bolak-balik. Dipakai untuk:
##   - Harimau (Level 1): jalan di tanah, pakai 4 gambar jalan.
##   - Kelelawar (Level 2) & ikan (Level 3): mode `flying` (tanpa gravitasi, melayang/berenang
##     naik-turun pelan), pakai 1 gambar dari scene.
## Diinjak dari atas -> musuh kalah. Disentuh dari samping -> player mati.

@export var speed: float = 90.0
@export var patrol_distance: float = 200.0
@export var gravity: float = 1600.0
## -1 = mulai jalan ke kiri, 1 = mulai jalan ke kanan
@export var direction: int = -1
## Mode terbang/berenang: tidak jatuh, melayang naik-turun.
@export var flying: bool = false
@export var bob_amplitude: float = 14.0
@export var bob_speed: float = 2.2
## true = pakai 4 gambar harimau. false = pakai gambar Sprite2D yang sudah ada di scene.
@export var use_tiger_frames: bool = true
## Arah hadap gambar Sprite2D (mode satu gambar): true = gambar menghadap kanan.
@export var sprite_faces_right: bool = false
## Auman saat Mong mendekat (hanya harimau).
@export var roar_enabled: bool = true

# Gambar tiger_walk_1 & 2 menghadap KIRI, tiger_walk_3 menghadap KANAN.
const FRAME_1 := preload("res://assets/levels/level_1/enemies/tiger_walk_1.png")
const FRAME_2 := preload("res://assets/levels/level_1/enemies/tiger_walk_2.png")
const FRAME_3 := preload("res://assets/levels/level_1/enemies/tiger_walk_3.png")
const SFX_ROAR: AudioStream = preload("res://assets/audio/sfx/sfx_tiger.mp3")

# Auman bunyi saat Mong mendekat (sekali per pertemuan)
const NOTICE_DIST_X: float = 480.0
const NOTICE_DIST_Y: float = 280.0
const FORGET_DIST_X: float = 1000.0

var frames: Array[Texture2D] = []
var frame_faces_right: Array[bool] = []

var left_limit: float = 0.0
var right_limit: float = 0.0
var limits_ready: bool = false
var is_stomped: bool = false
var anim_timer: float = 0.0
var current_frame: int = 0
var _roared: bool = false
var _player_ref: Node2D
var _base_y: float = 0.0
var _flight_t: float = 0.0
var _descending: bool = false # true = lagi turun lurus ke bawah (setelah muncul dari blok)
var _descend_target_y: float = 0.0
const DESCEND_SPEED: float = 160.0
const HOVER_ABOVE_GROUND: float = 55.0
const DESCEND_FALLBACK: float = 260.0
var _base_scale: Vector2 = Vector2.ONE # skala asli sprite (dari scene), dipakai efek injak

@onready var sprite: Sprite2D = $Sprite2D
@onready var stomp_area: Area2D = $StompArea
@onready var body_area: Area2D = $BodyArea


func _ready() -> void:
	_base_scale = sprite.scale
	stomp_area.body_entered.connect(_on_stomp_area_body_entered)
	body_area.body_entered.connect(_on_body_area_body_entered)
	_widen_body_area()
	_ignore_player_body()
	if use_tiger_frames:
		frames = [FRAME_1, FRAME_2, FRAME_3, FRAME_2]
		frame_faces_right = [false, false, true, false]
	else:
		frames = [sprite.texture]
		frame_faces_right = [sprite_faces_right]
	_update_facing()


## Dipanggil saat harimau muncul dari blok: pop-in kecil, aman selama 0.5 detik.
func emerge() -> void:
	_roared = true
	_roar()
	stomp_area.set_deferred("monitoring", false)
	body_area.set_deferred("monitoring", false)
	scale = Vector2(0.2, 0.2)
	Fx.sfx("item_pop")
	Fx.ring(get_parent(), global_position, Color(1, 1, 1, 0.8), 70.0, 0.4)
	Fx.burst(get_parent(), global_position, _kind_color(), 10, 220.0, 0.4, 0.5, 300.0)
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK)
	await get_tree().create_timer(0.5).timeout
	if not is_stomped:
		stomp_area.set_deferred("monitoring", true)
		body_area.set_deferred("monitoring", true)


## Musuh terbang yang keluar dari blok: turun lurus ke bawah sampai melayang di atas
## tanah/platform terdekat, baru patroli. Tidak lagi nyangkut di samping blok.
func start_descend() -> void:
	_descending = true
	var from := global_position + Vector2(0.0, 40.0)
	var to := global_position + Vector2(0.0, 1400.0)
	var query := PhysicsRayQueryParameters2D.create(from, to, collision_mask)
	query.exclude = [get_rid()]
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		_descend_target_y = global_position.y + DESCEND_FALLBACK
	else:
		_descend_target_y = maxf(global_position.y + 60.0, float(hit["position"].y) - HOVER_ABOVE_GROUND)


func _physics_process(delta: float) -> void:
	if is_stomped:
		return

	_check_player_nearby()
	_idle_sfx(delta)

	if flying and _descending:
		# Turun lurus ke bawah dulu (tanpa geser kiri-kanan)
		velocity.x = 0.0
		velocity.y = DESCEND_SPEED
		move_and_slide()
		if global_position.y >= _descend_target_y or is_on_floor():
			_descending = false
			limits_ready = false # hitung ulang batas patroli dari posisi baru
		_animate(delta)
		return

	if flying and not limits_ready:
		_init_flight() # posisi sudah final (sudah masuk scene)

	if flying:
		_flight_motion(delta)
	else:
		_ground_motion(delta)

	move_and_slide()

	# Nabrak dinding -> putar balik
	if is_on_wall():
		var n := get_wall_normal().x
		if n != 0.0:
			direction = 1 if n > 0.0 else -1

	_animate(delta)


func _ground_motion(delta: float) -> void:
	if is_on_floor():
		velocity.y = 0.0
		if not limits_ready:
			limits_ready = true # sudah menapak: mulai jalan
	else:
		velocity.y += gravity * delta
	if limits_ready and is_on_floor() and _ledge_ahead():
		direction = -direction # ujung tanah: putar balik, jangan jatuh
	velocity.x = direction * speed if limits_ready else 0.0


## true kalau di depan kaki tidak ada tanah (dicek dengan raycast ke bawah)
func _ledge_ahead() -> bool:
	var ahead: float = direction * 70.0
	var from := global_position + Vector2(ahead, 40.0)
	var to := global_position + Vector2(ahead, 110.0)
	var query := PhysicsRayQueryParameters2D.create(from, to, collision_mask)
	query.exclude = [get_rid()]
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func _init_flight() -> void:
	limits_ready = true
	left_limit = global_position.x - patrol_distance
	right_limit = global_position.x + patrol_distance
	_base_y = global_position.y


func _flight_motion(delta: float) -> void:
	_flight_t += delta
	# Kalau di bawahnya ada pijakan/lantai (gua, dsb): putar balik di ujung pijakan itu,
	# persis seperti musuh darat (jangan sampai terbang keluar area platform-nya).
	# Kalau tidak ada lantai di bawah sama sekali (misal ikan di tengah laut terbuka):
	# tetap pakai batas patrol_distance dari titik munculnya (perilaku lama).
	if _has_ground_below() and _flying_ledge_ahead():
		direction = -direction
	_apply_patrol_direction() # jaga-jaga / batas aman
	velocity.x = direction * speed
	var target_y: float = _base_y + sin(_flight_t * bob_speed) * bob_amplitude
	velocity.y = (target_y - global_position.y) * 4.0


func _apply_patrol_direction() -> void:
	if global_position.x <= left_limit:
		direction = 1
	elif global_position.x >= right_limit:
		direction = -1


## true kalau ada tanah/platform di bawah posisi sekarang (dalam jangkauan wajar).
func _has_ground_below() -> bool:
	var from := global_position + Vector2(0.0, -20.0)
	var to := global_position + Vector2(0.0, 400.0)
	var query := PhysicsRayQueryParameters2D.create(from, to, collision_mask)
	query.exclude = [get_rid()]
	return not get_world_2d().direct_space_state.intersect_ray(query).is_empty()


## true kalau di depan (searah gerak sekarang) tidak ada tanah dalam jangkauan di bawah
## -> sudah sampai ujung pijakan, waktunya putar balik.
func _flying_ledge_ahead() -> bool:
	var ahead: float = direction * 60.0
	var from := global_position + Vector2(ahead, -20.0)
	var to := global_position + Vector2(ahead, 260.0)
	var query := PhysicsRayQueryParameters2D.create(from, to, collision_mask)
	query.exclude = [get_rid()]
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


## Jenis musuh dari nama scene-nya: "tiger" | "bat" | "fish" | "alien"
func _kind() -> String:
	var path: String = scene_file_path
	if path.contains("bat"):
		return "bat"
	if path.contains("fish"):
		return "fish"
	if path.contains("alien"):
		return "alien"
	return "tiger"


func _kind_color() -> Color:
	match _kind():
		"bat":
			return Color(0.75, 0.5, 1.0)
		"fish":
			return Color(0.5, 0.9, 1.0)
		"alien":
			return Color(0.6, 1.0, 0.5)
	return Color(1.0, 0.7, 0.3)


var _idle_sfx_t: float = 0.0


## Suara khas musuh terbang saat dekat Mong (kepak sayap / gelembung).
func _idle_sfx(delta: float) -> void:
	if not flying or _player_ref == null or not is_instance_valid(_player_ref):
		return
	if absf(_player_ref.global_position.x - global_position.x) > 650.0:
		return
	_idle_sfx_t -= delta
	if _idle_sfx_t > 0.0:
		return
	match _kind():
		"bat":
			_idle_sfx_t = randf_range(0.9, 1.5)
			Fx.sfx_var("bat_flap", 0.0, 0.1)
		"fish":
			_idle_sfx_t = randf_range(2.0, 3.5)
			Fx.sfx_var("bubble_pop", 0.0, 0.2)
		_:
			_idle_sfx_t = randf_range(2.5, 4.0)
			Fx.sfx_var("alien_spawn", -4.0, 0.15)


func _roar() -> void:
	if not roar_enabled:
		match _kind():
			"bat":
				Fx.sfx_var("bat_screech", 0.0, 0.08)
			"fish":
				Fx.sfx_var("fish_blub", 0.0, 0.08)
			"alien":
				Fx.sfx_var("alien_zap", 0.0, 0.08)
		return
	var snd := AudioStreamPlayer.new()
	snd.stream = SFX_ROAR
	add_child(snd)
	snd.finished.connect(snd.queue_free)
	snd.play()


## Bunyi saat bertemu Mong (mendekat). Bunyi lagi setelah Mong menjauh lalu kembali.
func _check_player_nearby() -> void:
	if _player_ref == null or not is_instance_valid(_player_ref):
		var par := get_parent()
		if par == null:
			return
		_player_ref = par.get_node_or_null("Player") as Node2D
		if _player_ref == null:
			return
	var d: Vector2 = _player_ref.global_position - global_position
	if _roared:
		if absf(d.x) > FORGET_DIST_X:
			_roared = false
	elif absf(d.x) < NOTICE_DIST_X and absf(d.y) < NOTICE_DIST_Y:
		_roared = true
		_roar()


func _animate(delta: float) -> void:
	if frames.size() > 1:
		anim_timer += delta
		if anim_timer >= 0.18:
			anim_timer = 0.0
			current_frame = (current_frame + 1) % frames.size()
			sprite.texture = frames[current_frame]
	_update_facing()


func _update_facing() -> void:
	# Mirror sprite sesuai arah jalan (frame yang gambarnya kebalik ikut dikoreksi)
	var faces_right: bool = frame_faces_right[current_frame] if current_frame < frame_faces_right.size() else false
	sprite.flip_h = (direction > 0) != faces_right


func _on_stomp_area_body_entered(body: Node2D) -> void:
	if is_stomped:
		return
	if body is Player and body.velocity.y > 0.0:
		is_stomped = true
		add_collision_exception_with(body)
		body.bounce(-650.0)
		_die()


func _on_body_area_body_entered(body: Node2D) -> void:
	if is_stomped:
		return
	if body is Player:
		# Jatuh dari atas tapi kena area badan -> tetap dihitung injakan
		if body.velocity.y > 0.0 and body.global_position.y + 70.0 < global_position.y + 10.0:
			is_stomped = true
			add_collision_exception_with(body)
			body.bounce(-650.0)
			_die()
		else:
			# Kena badan musuh = mati, bukan didorong
			add_collision_exception_with(body)
			body.die("tiger")


# Musuh dan Mong tidak saling menghalangi secara fisik (supaya tidak terdorong).
# Kontak dihitung lewat area: kena badan = mati, jatuh dari atas = injak.
func _ignore_player_body() -> void:
	var p := _find_player()
	if p == null:
		return
	add_collision_exception_with(p)
	p.add_collision_exception_with(self)


## Area "kena" dibuat sedikit lebih lebar dari tubuh fisik. Dengan begitu Mong selalu masuk
## area ini (dan mati) sebelum tubuh musuh sempat menghalanginya, di level mana pun.
const HIT_WIDEN_X: float = 16.0

func _widen_body_area() -> void:
	var cs := body_area.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if cs == null or not (cs.shape is RectangleShape2D):
		return
	var r := (cs.shape as RectangleShape2D).duplicate() as RectangleShape2D
	r.size.x += HIT_WIDEN_X * 2.0
	cs.shape = r


## Cari node Player dengan naik ke atas dari enemy sampai ketemu yang punya anak "Player".
func _find_player() -> PhysicsBody2D:
	var n: Node = get_parent()
	while n != null:
		var p := n.get_node_or_null("Player") as PhysicsBody2D
		if p != null:
			return p
		n = n.get_parent()
	return null


func _die() -> void:
	Fx.sfx_var("stomp", 0.0, 0.06)
	get_tree().create_timer(0.08).timeout.connect(func() -> void: Fx.sfx_var("enemy_pop"))
	Fx.burst(get_parent(), global_position, _kind_color(), 16, 320.0, 0.5, 0.65, 600.0)
	Fx.burst(get_parent(), global_position, Color(1, 1, 1), 6, 200.0, 0.35, 0.5, 500.0)
	Fx.ring(get_parent(), global_position + Vector2(0.0, -10.0), Color(1, 1, 0.8, 0.8), 70.0, 0.35)
	Fx.dust(get_parent(), global_position + Vector2(0.0, 20.0), 6)
	if _player_ref and is_instance_valid(_player_ref):
		Fx.shake_camera(_player_ref.get_node_or_null("Camera2D") as Camera2D, 5.0, 0.2)
	stomp_area.set_deferred("monitoring", false)
	body_area.set_deferred("monitoring", false)
	set_physics_process(false)

	var tween := create_tween()
	tween.tween_property(sprite, "scale", Vector2(_base_scale.x * 1.25, _base_scale.y * 0.2), 0.15)
	tween.tween_property(sprite, "modulate:a", 0.0, 0.25)
	await tween.finished
	queue_free()
