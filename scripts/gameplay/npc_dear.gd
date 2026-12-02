extends Node2D

## NPC Sosok Misterius (siluet berjubah): pendamping Mong dari Level 1 sampai Level 4.
## (Nama file masih npc_dear.gd supaya scene lama tidak putus; nama yang tampil di dialog
##  diatur lewat UIStyle.COMPANION_NAME.)
## Hanya ada 1 gambar (tidak ada pose bicara), jadi "hidup"-nya lewat animasi kode:
## melayang naik-turun pelan, dan membal + menyala sebentar saat bicara.
## Menampilkan indikator "!" + [E] saat Mong dalam jarak interaksi.
## Dialog TIDAK terbuka otomatis: pemain harus menekan E (atau klik/tap sosoknya).

signal interacted(dear: Node2D)

const TEX_IDLE: Texture2D = preload("res://assets/ui/dialog/siluet.png")

@export var interact_range: float = 190.0
@export var float_amplitude: float = 6.0 # tinggi melayang (px)

var player: Player = null
var enabled: bool = true
var talking: bool = false

var _in_range: bool = false
var _t: float = 0.0
var _base_scale: Vector2 = Vector2.ONE
var _base_y: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var indicator: Node2D = $Indicator


func _ready() -> void:
	sprite.texture = TEX_IDLE
	_base_scale = sprite.scale
	_base_y = sprite.position.y
	_t = randf() * TAU # supaya dua sosok di satu level tidak melayang serempak
	indicator.visible = false
	var hint := Label.new()
	hint.text = "E"
	hint.position = Vector2(26.0, -34.0)
	hint.add_theme_font_size_override("font_size", 34)
	hint.add_theme_color_override("font_color", Color(1.0, 0.95, 0.8))
	hint.add_theme_color_override("font_outline_color", Color(0.25, 0.09, 0.02))
	hint.add_theme_constant_override("outline_size", 10)
	indicator.add_child(hint)


func setup(p: Player) -> void:
	player = p


func set_talking(value: bool) -> void:
	talking = value
	if value:
		var tw := create_tween()
		tw.tween_property(sprite, "scale", _base_scale * Vector2(1.06, 0.95), 0.08)
		tw.tween_property(sprite, "scale", _base_scale, 0.12)
		# kilau ungu sebentar tiap mulai bicara
		var glow := create_tween()
		glow.tween_property(sprite, "modulate", Color(1.35, 1.1, 1.5, 1.0), 0.12)
		glow.tween_property(sprite, "modulate", Color.WHITE, 0.3)


func _process(delta: float) -> void:
	_t += delta
	# melayang pelan (sedikit lebih kecil saat sedang bicara)
	var amp: float = float_amplitude * (0.5 if talking else 1.0)
	sprite.position.y = _base_y - absf(amp) + sin(_t * 2.2) * amp
	var near: bool = false
	if enabled and not talking and player != null and not player.is_dead:
		var dx: float = absf(player.global_position.x - global_position.x)
		var dy: float = absf(player.global_position.y - global_position.y)
		near = dx <= interact_range and dy < 240.0
	if near and not _in_range:
		Fx.sfx("npc_hello")
		Fx.burst(get_parent(), global_position + Vector2(0.0, -120.0), Color(0.8, 0.7, 1.0), 8, 140.0, 0.35, 0.7, -20.0)
	_in_range = near
	indicator.visible = near
	if near:
		indicator.position.y = -208.0 + sin(_t * 5.0) * 6.0


func _unhandled_input(event: InputEvent) -> void:
	if not _in_range:
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		interacted.emit(self)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		# klik / tap langsung pada sosoknya juga bisa memulai dialog
		var m: Vector2 = get_global_mouse_position()
		if m.distance_to(global_position + Vector2(0.0, -90.0)) < 120.0:
			get_viewport().set_input_as_handled()
			interacted.emit(self)
