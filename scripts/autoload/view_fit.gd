extends Node

## Autoload "ViewFit": layar penuh tanpa bar hitam kiri-kanan di HP layar lebar (20:9 dsb).
##
##  - Menu utama & gameplay Level 1-4 memakai aspek EXPAND: area pandang melebar mengikuti
##    layar (tinggi tetap 720), jadi tidak ada bar hitam lagi.
##  - Prolog & cutscene juga memakai EXPAND: gambar latar menutup layar penuh (di-crop, tidak
##    ditarik) dan kotak dialog tetap di tengah.
##  - Layar yang lebih "kotak" dari 16:9 (tablet 4:3 dsb) memakai aspek KEEP: bar hitam rapi di
##    atas-bawah, karena dunia game hanya setinggi 720 (kalau di-expand muncul area kosong).
##  - Layar hasil / puzzle kata / latihan bicara (tata letak 1280 lebar) otomatis digeser
##    ke tengah saat area pandang melebar.

const EXPAND_SCENES: Array = ["main_menu.tscn", "level_select.tscn", "prolog.tscn", "cutscene.tscn", "level_1.tscn", "level_2.tscn", "level_3.tscn", "level_4.tscn"]
const CENTER_OVERLAYS: Array = ["level_result.gd", "speech_practice.gd", "word_puzzle.gd"]
const BASE_W: float = 1280.0
const BASE_H: float = 720.0

var _last_scene: Node = null
var _overlays: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_on_node_added)
	get_viewport().size_changed.connect(_refresh)
	get_window().size_changed.connect(_on_window_resized)
	_apply_aspect(null)


func _process(_delta: float) -> void:
	var sc: Node = get_tree().current_scene
	if sc != _last_scene:
		_last_scene = sc
		_apply_aspect(sc)


## Layar selebar 16:9 atau lebih (semua HP landscape) -> boleh melebar. Lebih kotak -> letterbox.
func _screen_is_wide() -> bool:
	var ws: Vector2i = get_window().size
	if ws.y <= 0:
		return true
	return float(ws.x) / float(ws.y) >= (BASE_W / BASE_H) - 0.01


func _on_window_resized() -> void:
	_apply_aspect(get_tree().current_scene)


func _apply_aspect(sc: Node) -> void:
	var mode: int = Window.CONTENT_SCALE_ASPECT_KEEP
	var want_expand: bool = false
	if sc == null:
		want_expand = true # adegan pertama = menu utama
	else:
		for f in EXPAND_SCENES:
			if sc.scene_file_path.ends_with(f):
				want_expand = true
				break
	if want_expand and _screen_is_wide():
		mode = Window.CONTENT_SCALE_ASPECT_EXPAND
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
