extends StaticBody2D
class_name BrickBlock

## Blok "?" ala Mario. Kalau dipukul dari bawah oleh player:
## - spawns_tiger = true  -> musuh keluar dari blok (sesuai level: harimau / kelelawar / ikan)
## - contains_banana      -> player dapat pisang

const TEX_BANANA: Texture2D = preload("res://assets/levels/level_1/collectibles/banana.png")
const UIStyle = preload("res://scripts/ui/ui_style.gd")
const BAT_SCENE: PackedScene = preload("res://scenes/entities/bat_left.tscn")
const FISH_SCENE: PackedScene = preload("res://scenes/entities/fish.tscn")
const ALIEN_SCENE: PackedScene = preload("res://scenes/entities/alien.tscn")

@export var contains_banana: bool = true
@export var spawns_tiger: bool = false
## Musuh untuk Level 1 (harimau). Level 2 dan 3 otomatis memakai musuh levelnya sendiri.
@export var tiger_scene: PackedScene = preload("res://scenes/entities/tiger.tscn")

var is_hit: bool = false
var original_pos: Vector2 = Vector2.ZERO

@onready var bump_area: Area2D = $BumpArea
@onready var sprite: Sprite2D = $Sprite2D


## Titik tengah blok yang terlihat. Di beberapa level (mis. laut) origin node blok
## digeser jauh dari gambarnya, jadi semua perhitungan harus pakai posisi Sprite2D.
func _center() -> Vector2:
	return sprite.global_position if sprite else global_position


func _ready() -> void:
	original_pos = position
	if bump_area:
		bump_area.body_entered.connect(_on_bump_area_body_entered)


func _on_bump_area_body_entered(body: Node2D) -> void:
	if is_hit:
		return
	if body is Player and body.global_position.y > _center().y and body.velocity.y <= 0.0: # player di bawah blok & lagi naik
		is_hit = true
		body.velocity.y = 80.0 # Hentikan lompatan player

		var tween := create_tween()
		tween.tween_property(self, "position:y", original_pos.y - 14.0, 0.08).set_trans(Tween.TRANS_QUAD)
		tween.tween_property(self, "position:y", original_pos.y, 0.1).set_trans(Tween.TRANS_BOUNCE)
		sprite.modulate = Color(0.65, 0.65, 0.65, 1.0) # tanda blok sudah dipakai
		Fx.sfx_var("block_hit", 0.0, 0.05)
		Fx.dust(get_parent(), _center() + Vector2(0.0, 36.0), 7)
		Fx.burst(get_parent(), _center() + Vector2(0.0, 34.0), Color(1.0, 0.85, 0.4), 8, 180.0, 0.35, 0.45, 400.0)
		Fx.ring(get_parent(), _center() + Vector2(0.0, 34.0), Color(1.0, 0.95, 0.7, 0.8), 55.0, 0.3)

		if spawns_tiger:
			_spawn_enemy.call_deferred() # aman dipanggil di tengah callback fisika
		elif contains_banana:
			body.collect_banana()
			_spawn_banana_pop.call_deferred()


## Musuh yang keluar dari blok ditentukan dari scene level saat ini.
func _enemy_scene_for_level() -> PackedScene:
	var current: Node = get_tree().current_scene
	var path: String = current.scene_file_path if current else ""
	if path.contains("level_2"):
		return BAT_SCENE
	if path.contains("level_3"):
		return FISH_SCENE
	if path.contains("level_4"):
		return ALIEN_SCENE
	return tiger_scene


func _spawn_enemy() -> void:
	var scene: PackedScene = _enemy_scene_for_level()
	if scene == null:
		return
	var enemy := scene.instantiate() as TigerEnemy
	if enemy == null:
		return
	enemy.direction = 1 # jalan/terbang menjauh dari player dulu
	get_parent().add_child(enemy)
	if enemy.flying:
		# Musuh terbang (kelelawar/ikan): munculnya sejajar blok, jangan didorong ke bawah
		# supaya tidak kelihatan "jatuh" nyemplung ke platform di bawah blok.
		enemy.global_position = _center() + Vector2(170.0, 0.0)
	else:
		enemy.global_position = _center() + Vector2(170.0, 50.0)
	enemy.emerge()
	if enemy.flying:
		enemy.start_descend() # kelelawar/ikan turun ke bawah, bukan menggantung di blok


## Pisang muncul dari blok: melonjak ke atas, "+1", lalu hilang.
func _spawn_banana_pop() -> void:
	var holder := Node2D.new()
	holder.z_index = 10
	get_parent().add_child(holder)
	holder.global_position = _center() + Vector2(0.0, -90.0)

	var banana := Sprite2D.new()
	banana.texture = TEX_BANANA
	banana.scale = Vector2(0.15, 0.15)
	holder.add_child(banana)

	var plus := Label.new()
	plus.text = "+1"
	plus.position = Vector2(34.0, -34.0)
	UIStyle.style_outline_label(plus, 32, Color(1.0, 0.92, 0.3))
	plus.modulate.a = 0.0
	holder.add_child(plus)

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(banana, "scale", Vector2(0.55, 0.55), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(holder, "position:y", holder.position.y - 90.0, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(plus, "modulate:a", 1.0, 0.15)
	tw.chain().tween_interval(0.25)
	tw.chain().tween_property(holder, "modulate:a", 0.0, 0.25)
	tw.chain().tween_callback(holder.queue_free)
