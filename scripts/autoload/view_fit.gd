extends Node

## Autoload "ViewFit": layar penuh tanpa bar hitam kiri-kanan di HP layar lebar (20:9 dsb).
##
##  - Menu utama & gameplay Level 1-4 memakai aspek EXPAND: area pandang melebar mengikuti
##    layar (tinggi tetap 720), jadi tidak ada bar hitam lagi.
##  - Layar lain (prolog, cutscene cerita, pilih level) tata letaknya dibuat tetap 1280x720,
##    jadi tetap memakai aspek KEEP (di tengah) supaya tampilannya tidak berubah.
##  - Layar hasil / puzzle kata / latihan bicara (tata letak 1280 lebar) otomatis digeser
##    ke tengah saat area pandang melebar.

const EXPAND_SCENES: Array = ["main_menu.tscn", "level_select.tscn", "level_1.tscn", "level_2.tscn", "level_3.tscn", "level_4.tscn"]
const CENTER_OVERLAYS: Array = ["level_result.gd", "speech_practice.gd", "word_puzzle.gd"]
const BASE_W: float = 1280.0

var _last_scene: Node = null
var _overlays: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_on_node_added)
	get_viewport().size_changed.connect(_refresh)
	_apply_aspect(null)


func _process(_delta: float) -> void:
	var sc: Node = get_tree().current_scene
	if sc != _last_scene:
		_last_scene = sc
		_apply_aspect(sc)


func _apply_aspect(sc: Node) -> void:
	var mode: int = Window.CONTENT_SCALE_ASPECT_KEEP
	if sc == null:
		mode = Window.CONTENT_SCALE_ASPECT_EXPAND # adegan pertama = menu utama
	else:
		for f in EXPAND_SCENES:
			if sc.scene_file_path.ends_with(f):
				mode = Window.CONTENT_SCALE_ASPECT_EXPAND
				break
	var w: Window = get_window()
	if w.content_scale_aspect != mode:
		w.content_scale_aspect = mode
	_refresh.call_deferred()


func _on_node_added(node: Node) -> void:
	# Scene baru masuk ke root -> atur aspek SEKARANG (sebelum _ready scene itu), supaya
	# partikel & latar langsung memakai lebar layar yang benar (bukan 1280).
	if node.get_parent() == get_tree().root and node.scene_file_path != "":
		_last_scene = node
		_apply_aspect(node)
		return
	if not (node is CanvasLayer):
		return
	var scr: Script = node.get_script() as Script
	if scr == null:
		return
	for f in CENTER_OVERLAYS:
		if scr.resource_path.ends_with(f):
			_overlays.append(node)
			_center(node)
			return


func _refresh() -> void:
	var alive: Array = []
	for n in _overlays:
		if is_instance_valid(n):
			alive.append(n)
			_center(n)
	_overlays = alive


func _center(layer: CanvasLayer) -> void:
	var vw: float = get_viewport().get_visible_rect().size.x
	layer.offset = Vector2(maxf(0.0, (vw - BASE_W) * 0.5), 0.0)
