extends Area2D
class_name Collectible

## Collectible item: Letters (H, U, T, A, N), Bananas, Mushrooms.
## Has a gentle floating bob animation and triggers collection on Player touch.

enum ItemType { LETTER, BANANA, MUSHROOM }

@export var item_type: ItemType = ItemType.LETTER
@export var letter_char: String = "H"

var initial_y: float = 0.0
var time_passed: float = 0.0
var is_collected: bool = false

@onready var sprite: Sprite2D = $Sprite2D

var _base_scale: Vector2 = Vector2.ONE
var _sparkle_t: float = 0.0


func _ready() -> void:
	initial_y = position.y
	_base_scale = sprite.scale
	_sparkle_t = randf_range(0.3, 1.8)
	# Randomize phase so not all items bob in sync
	time_passed = randf() * TAU
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	if is_collected:
		return
	time_passed += delta * 3.0
	position.y = initial_y + sin(time_passed) * 8.0
	# Huruf berdenyut + bergoyang pelan, dan berkilau tiap beberapa detik
	if item_type == ItemType.LETTER:
		var k: float = 1.0 + 0.07 * sin(time_passed * 0.9)
		sprite.scale = _base_scale * k
		sprite.rotation = sin(time_passed * 0.55) * 0.07
		_sparkle_t -= delta
		if _sparkle_t <= 0.0 and _on_screen():
			_sparkle_t = randf_range(0.9, 1.8)
			var off := Vector2(randf_range(-34.0, 34.0), randf_range(-34.0, 30.0))
			Fx.burst(get_parent(), global_position + off, Color(1.0, 0.95, 0.5), 2, 25.0, 0.3, 0.7, -10.0)
	elif item_type == ItemType.BANANA:
		_sparkle_t -= delta
		if _sparkle_t <= 0.0 and _on_screen():
			_sparkle_t = randf_range(2.0, 4.0)
			Fx.burst(get_parent(), global_position + Vector2(randf_range(-22.0, 22.0), randf_range(-22.0, 18.0)), Color(1.0, 1.0, 0.7), 1, 15.0, 0.25, 0.6, -5.0)


func _on_screen() -> bool:
	var cam := get_viewport().get_camera_2d()
	return cam != null and absf(cam.global_position.x - global_position.x) < 760.0


func _on_body_entered(body: Node2D) -> void:
	if is_collected:
		return
	if body is Player:
		is_collected = true
		set_deferred("monitoring", false)
		
		match item_type:
			ItemType.LETTER:
				body.collect_letter(letter_char)
			ItemType.BANANA:
				body.collect_banana()
			ItemType.MUSHROOM:
				body.collect_banana() # Or extra bonus
		
		# Pop & fade animation
		var tween := create_tween()
		tween.tween_property(self, "scale", scale * 1.4, 0.12).set_trans(Tween.TRANS_BACK)
		tween.parallel().tween_property(self, "position:y", position.y - 25.0, 0.2)
		tween.parallel().tween_property(self, "modulate:a", 0.0, 0.2)
		await tween.finished
		queue_free()
