extends Area2D

## Jamur pegas: kalau Mong menyentuhnya, dia terpental tinggi.
## Dipakai di dekat akhir level supaya bisa mencapai platform yang jauh/tinggi.

@export var bounce_power: float = -1200.0

var on_cooldown: bool = false

@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if on_cooldown or not body is Player:
		return
	on_cooldown = true
	body.bounce(bounce_power)

	var base := sprite.scale
	var tween := create_tween()
	tween.tween_property(sprite, "scale", Vector2(base.x * 1.35, base.y * 0.6), 0.08)
	tween.tween_property(sprite, "scale", base, 0.2).set_trans(Tween.TRANS_BACK)

	await get_tree().create_timer(0.35).timeout
	on_cooldown = false
