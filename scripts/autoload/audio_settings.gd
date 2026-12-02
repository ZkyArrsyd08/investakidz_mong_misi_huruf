extends Node

## Autoload "AudioSettings": mengatur volume Musik & SFX lewat bus terpisah,
## dan menyimpannya ke user://settings.cfg supaya tetap ada setelah game ditutup.
##
## - Bus "Music" -> BGM (set  player.bus = "Music"  sebelum add_child)
## - Bus "SFX"   -> semua AudioStreamPlayer lain otomatis dialihkan ke sini
##   (jadi SFX lama yang dibuat lewat kode tidak perlu diubah satu per satu)

const SAVE_PATH: String = "user://settings.cfg"
const BUS_MUSIC: StringName = &"Music"
const BUS_SFX: StringName = &"SFX"

var music_volume: float = 1.0 # 0.0 - 1.0 (linear)
var sfx_volume: float = 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus(BUS_MUSIC)
	_ensure_bus(BUS_SFX)
	_load()
	_apply(BUS_MUSIC, music_volume)
	_apply(BUS_SFX, sfx_volume)
	get_tree().node_added.connect(_on_node_added)


func set_music_volume(v: float) -> void:
	music_volume = clampf(v, 0.0, 1.0)
	_apply(BUS_MUSIC, music_volume)
	_save()


func set_sfx_volume(v: float) -> void:
	sfx_volume = clampf(v, 0.0, 1.0)
	_apply(BUS_SFX, sfx_volume)
	_save()


func _ensure_bus(bus_name: StringName) -> void:
	if AudioServer.get_bus_index(bus_name) != -1:
		return
	AudioServer.add_bus()
	var idx: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, &"Master")


## Posisi slider (0-100%) -> kekerasan. Kurva halus supaya naik-turunnya terasa rata
## (tidak tiba-tiba keras di angka tertentu). 0 = senyap, 100 = penuh.
func _curve(v: float) -> float:
	return pow(clampf(v, 0.0, 1.0), 1.6)


func _apply(bus_name: StringName, slider_value: float) -> void:
	var linear: float = _curve(slider_value)
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	AudioServer.set_bus_mute(idx, linear <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.0001)))


func _on_node_added(node: Node) -> void:
	# Player yang belum diberi bus khusus (masih "Master") dianggap SFX.
	if node is AudioStreamPlayer:
		if (node as AudioStreamPlayer).bus == &"Master":
			(node as AudioStreamPlayer).bus = BUS_SFX
	elif node is AudioStreamPlayer2D:
		if (node as AudioStreamPlayer2D).bus == &"Master":
			(node as AudioStreamPlayer2D).bus = BUS_SFX


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	music_volume = clampf(float(cfg.get_value("audio", "music", 1.0)), 0.0, 1.0)
	sfx_volume = clampf(float(cfg.get_value("audio", "sfx", 1.0)), 0.0, 1.0)
	# Jaga-jaga: slider Musik yang tersimpan di 0 membuat BGM "hilang" selamanya.
	if music_volume <= 0.001:
		music_volume = 1.0


func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.save(SAVE_PATH)
