extends Node

## Autoload "GameState": menyimpan progres game (level selesai, bintang, level terbuka)
## ke user://progress.json supaya tetap ada setelah game ditutup.

const SAVE_PATH: String = "user://progress.json"

var unlocked_level: int = 1

# Prolog hanya diputar sekali per sesi game (tidak disimpan ke file).
# Restart level / kembali ke menu lalu MULAI lagi tidak memutar prolog lagi.
var prologue_seen: bool = false
# true = scene berikutnya (Level 1) mulai dari layar hitam lalu fade in.
var fade_in_pending: bool = false
var items: Dictionary = {} # benda koleksi yang sudah ditemukan: "PETI" -> true
var levels: Dictionary = {} # "1" -> {completed, stars, time, bananas, total_bananas}

# Cutscene antar level: scene tujuan -> daftar gambar. Tiap gambar punya baris dialog
# [speaker, teks] yang diputar satu per satu (tap untuk lanjut). Teks bisa diedit di sini.
const CUTSCENE_BEFORE: Dictionary = {
	"res://scenes/levels/level_2.tscn": [
		{"image": "res://assets/story/l1_ke_l2/1.png", "lines": [
			["MONG", "Akhirnya! Level pertama selesai!"],
			["MONG", "Gua di depan itu sepertinya jalan menuju tempat berikutnya."],
		]},
		{"image": "res://assets/story/l1_ke_l2/2.png", "lines": [
			["MONG", "Baiklah, aku masuk ke sana!"],
		]},
		{"image": "res://assets/story/l1_ke_l2/3.png", "lines": [
			["MONG", "Wah... panas sekali di sini!"],
			["MONG", "Tapi aku tidak boleh menyerah. Aku harus terus maju!"],
		]},
		{"image": "res://assets/story/l1_ke_l2/4.png", "lines": [
			["MONG", "Itu lava? Hati-hati, Mong..."],
		]},
	],
	"res://scenes/levels/level_3.tscn": [
		{"image": "res://assets/story/l2_ke_l3/1.png", "lines": [
			["MONG", "Wah, gua ini indah sekali! Warnanya biru dan penuh karang!"],
		]},
		{"image": "res://assets/story/l2_ke_l3/2.png", "lines": [
			["MONG", "Ayo kita masuk!"],
		]},
		{"image": "res://assets/story/l2_ke_l3/3.png", "lines": [
			["MONG", "Eh?! Airnya dingin sekali!"],
			["MONG", "Ternyata gua ini ada di dalam laut!"],
		]},
		{"image": "res://assets/story/l2_ke_l3/4.png", "lines": [
			["MONG", "Wah, banyak ikan lucu! Aku harus cari jalan ke tempat berikutnya!"],
		]},
	],
	"res://scenes/levels/level_4.tscn": [
		{"image": "res://assets/story/l3_ke_l4/1.png", "lines": [
			["MONG", "Akhirnya level ketiga selesai! Gua ini ternyata punya jalan keluar lagi."],
		]},
		{"image": "res://assets/story/l3_ke_l4/2.png", "lines": [
			["MONG", "Wah... ini bukan di laut lagi! Langitnya ungu, dan ada planet-planet!"],
			["MONG", "Ini angkasa? Keren sekali!"],
		]},
		{"image": "res://assets/story/l3_ke_l4/3.png", "lines": [
			["MONG", "Eh? Itu apa?!"],
			["ALIEN", "Hehehe... akhirnya ada yang datang juga."],
			["ALIEN", "Kamu sudah masuk ke wilayahku, Mong. Tidak ada jalan kembali sekarang!"],
		]},
		{"image": "res://assets/story/l3_ke_l4/4.png", "lines": [
			["MONG", "Hei, jangan mendekat!"],
			["ALIEN", "Lari saja sejauh yang kamu bisa. Kamu tetap tidak akan bisa lolos. Hahaha!"],
		]},
	],
}
# Epilog: diputar setelah Mong masuk portal di level 4, lalu kembali ke menu utama.
const EPILOG_FRAMES: Array = [
	{"image": "res://assets/story/epilog/1.png", "lines": [
		["MONG", "Portal ini... akhirnya aku bisa pulang!"],
		["Sosok Misterius", "Terima kasih, Mong. Kamu sudah menyelesaikan semua tugasmu."],
		["Sosok Misterius", "Sekarang kembalilah ke duniamu. Sampai jumpa!"],
	]},
	{"image": "res://assets/story/epilog/2.png", "lines": [
		["MONG", "Wah, aku masuk!"],
	]},
	{"image": "res://assets/story/epilog/3.png", "lines": [
		["MONG", "Aaaaaah!"],
	]},
	{"image": "res://assets/story/epilog/4.png", "lines": [
		["MONG", "Hah? Ini kamarku? Tapi tadi aku ada di angkasa..."],
	]},
	{"image": "res://assets/story/epilog/5.png", "lines": [
		["MONG", "Ohh... ternyata tadi cuma mimpi. Aku ketiduran sambil membaca buku ini."],
		["MONG", "Mimpi masuk ke dalam buku tentang dunia lain... seru banget!"],
		["MONG", "Ah, aku lanjut baca lagi ya!"],
	]},
]
const MAIN_MENU_SCENE: String = "res://scenes/ui/main_menu.tscn"

# Data cutscene yang sedang dimainkan (dibaca scripts/cutscene.gd)
var cutscene_next: String = ""
var cutscene_frames: Array = []
var cutscene_fade_in: bool = true


## Putar epilog, lalu kembali ke menu utama.
func play_epilog() -> void:
	get_tree().paused = false
	cutscene_next = MAIN_MENU_SCENE
	cutscene_frames = EPILOG_FRAMES
	cutscene_fade_in = false
	get_tree().change_scene_to_file("res://scenes/story/cutscene.tscn")


## Pindah ke scene level. Kalau ada cutscene untuk tujuan ini, putar dulu.
func go_to_scene(scene_path: String) -> void:
	get_tree().paused = false
	if CUTSCENE_BEFORE.has(scene_path):
		cutscene_next = scene_path
		cutscene_frames = CUTSCENE_BEFORE[scene_path]
		get_tree().change_scene_to_file("res://scenes/story/cutscene.tscn")
	else:
		get_tree().change_scene_to_file(scene_path)


func _ready() -> void:
	load_data()


func load_data() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		unlocked_level = int(parsed.get("unlocked_level", 1))
		var it: Variant = parsed.get("items", {})
		if it is Dictionary:
			items = it
		var lv: Variant = parsed.get("levels", {})
		if lv is Dictionary:
			levels = lv


func save_data() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("GameState: gagal menyimpan progres")
		return
	f.store_string(JSON.stringify({"unlocked_level": unlocked_level, "levels": levels, "items": items}))


## Catat benda koleksi (peti, berlian, mutiara, roket) yang berhasil ditemukan.
func collect_item(item_key: String) -> void:
	if item_key == "" or items.get(item_key, false):
		return
	items[item_key] = true
	save_data()


func has_item(item_key: String) -> bool:
	return bool(items.get(item_key, false))


func total_stars() -> int:
	var t: int = 0
	for k in levels:
		t += int((levels[k] as Dictionary).get("stars", 0))
	return t


## Catat hasil level. Bintang & rekor terbaik dipertahankan kalau main ulang.
func complete_level(level_id: int, time_s: float, bananas: int, total_bananas: int, stars: int) -> void:
	var key := str(level_id)
	var old: Dictionary = levels.get(key, {})
	var best_stars: int = maxi(int(old.get("stars", 0)), stars)
	var best_time: float = time_s
	if old.has("time") and int(old.get("stars", 0)) >= stars:
		best_time = minf(float(old["time"]), time_s)
	levels[key] = {
		"completed": true,
		"stars": best_stars,
		"time": best_time,
		"bananas": maxi(int(old.get("bananas", 0)), bananas),
		"total_bananas": total_bananas,
		"last_stars": stars,
		"last_time": time_s,
		"last_bananas": bananas,
	}
	unlocked_level = maxi(unlocked_level, level_id + 1)
	save_data()


func should_play_prologue() -> bool:
	return not prologue_seen


func is_level_completed(level_id: int) -> bool:
	var d: Dictionary = levels.get(str(level_id), {})
	return bool(d.get("completed", false))


func is_level_unlocked(level_id: int) -> bool:
	return level_id <= unlocked_level
