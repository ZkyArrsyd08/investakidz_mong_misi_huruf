extends Node

## Autoload "DisplaySettings": mengatur layar penuh (fullscreen).
## - Otomatis fullscreen saat game dibuka (desktop). Di web browser, fullscreen
##   baru boleh setelah pemain klik sesuatu, jadi dimulai lewat tombol Pengaturan.
## - Tombol F11 = bolak-balik fullscreen / jendela.
## - Dipakai menu Pengaturan lewat: DisplaySettings.set_fullscreen(true / false)

signal fullscreen_changed(is_full: bool)

const WINDOW_SIZE: Vector2i = Vector2i(1280, 720)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # F11 tetap jalan saat game di-pause
	# Desktop saja (HP selalu fullscreen, web butuh klik dulu)
	if OS.has_feature("pc") and not is_fullscreen():
		set_fullscreen(true)


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_F11:
		get_viewport().set_input_as_handled()
		set_fullscreen(not is_fullscreen())


func is_fullscreen() -> bool:
	var mode: DisplayServer.WindowMode = DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


func set_fullscreen(on: bool) -> void:
	if on:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		if OS.has_feature("pc"):
			_center_window()
	# Mode jendela baru benar-benar berubah di frame berikutnya
	await get_tree().process_frame
	fullscreen_changed.emit(is_fullscreen())


func toggle_fullscreen() -> void:
	set_fullscreen(not is_fullscreen())


func _center_window() -> void:
	var screen: int = DisplayServer.window_get_current_screen()
	var screen_pos: Vector2i = DisplayServer.screen_get_position(screen)
	var screen_size: Vector2i = DisplayServer.screen_get_size(screen)
	# Jangan lebih besar dari layar (laptop kecil)
	var target: Vector2i = Vector2i(mini(WINDOW_SIZE.x, screen_size.x), mini(WINDOW_SIZE.y, screen_size.y))
	DisplayServer.window_set_size(target)
	DisplayServer.window_set_position(screen_pos + (screen_size - target) / 2)
