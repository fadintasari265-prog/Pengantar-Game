extends Node

signal economy_changed

# Penyimpanan Lokal
const SAVE_PATH := "user://sort_save_the_city.cfg"

# Skor tersimpan permanen di perangkat: dipakai untuk membeli benih di Toko Benih.
var score: int = 0:
	set(value):
		score = maxi(0, value)
		if _siap:
			simpan()
		economy_changed.emit()

# Data game menanam yang ikut tersimpan (kunci = nama tanaman)
var seeds: Dictionary = {}     # benih yang dimiliki
var panen: Dictionary = {}     # jumlah hasil panen kumulatif
var stok: Dictionary = {}      # hasil panen siap jual di Lapak Pasar
var starter_diberi: bool = false

# True jika pemain menuju game pilah sampah dari kebun (supaya bisa kembali ke kebun)
var dari_kebun: bool = false

# Pelanggan lapak yang "ditahan" saat pemain pergi mencari poin (hanya jika tombol Kosongkan ditekan)
var pelanggan_simpan: Dictionary = {}

# Katalog tanaman V2 (ringkas, dipakai Toko Benih, Lahan, dan Lapak Pasar)
const TANAMAN_DB := {
	"padi": {"nama": "Benih Padi", "lahan": ["Lahan Basah"], "harga_poin": 150, "isi": 5, "tempo": "tumbuh lama", "harga_jual": 2500, "tumbuh": 14.0},
	"kangkung": {"nama": "Benih Kangkung", "lahan": ["Lahan Basah", "Tanah Kering"], "harga_poin": 60, "isi": 5, "tempo": "tumbuh cepat", "harga_jual": 1200, "tumbuh": 7.0},
	"talas": {"nama": "Benih Talas", "lahan": ["Lahan Basah", "Tanah Lempung"], "harga_poin": 120, "isi": 5, "tempo": "tumbuh lama", "harga_jual": 2100, "tumbuh": 12.0},
	"selada_air": {"nama": "Benih Selada Air", "lahan": ["Lahan Basah"], "harga_poin": 90, "isi": 5, "tempo": "tumbuh cepat", "harga_jual": 1600, "tumbuh": 8.0},
	"jagung": {"nama": "Benih Jagung", "lahan": ["Tanah Lempung"], "harga_poin": 130, "isi": 5, "tempo": "tumbuh sedang", "harga_jual": 2600, "tumbuh": 11.0},
	"kaktus": {"nama": "Benih Kaktus", "lahan": ["Tanah Kering"], "harga_poin": 140, "isi": 5, "tempo": "tumbuh lama", "harga_jual": 2900, "tumbuh": 13.0},
	"kurma": {"nama": "Benih Kurma", "lahan": ["Tanah Berpasir"], "harga_poin": 200, "isi": 5, "tempo": "tumbuh lama", "harga_jual": 4200, "tumbuh": 16.0},
}

# ---------- Uang & skill ----------
# Uang didapat HANYA dari menjual hasil panen/masakan ke pelanggan di Lapak Pasar,
# dan dipakai untuk membeli/meng-upgrade skill (V1 maupun V2).
const SKILL_MAX := 3
const SKILL_HARGA := {
	"sorot": [5000, 10000, 15000],
	"magnet": [6000, 12000, 18000],
	"perlambat": [4000, 8000, 12000],
	"siram": [30000, 75000, 150000],
	"kompos": [30000, 75000, 150000],
	"panen": [25000, 60000, 120000],
	"basmi": [20000, 50000, 100000],
	"obat": [20000, 50000, 100000],
	"sekop": [15000, 40000, 80000],
	"lapak": [40000, 90000, 180000],
}
# Skill Sorot (permainan pilah sampah): lama sampah melayang & jeda antar pemakaian (detik)
const SOROT_DURASI := [0.0, 4.0, 6.0, 8.0]
# Cooldown (detik) untuk SEMUA skill, level 0 - 3: makin tinggi level makin cepat
const SKILL_JEDA := [0.0, 30.0, 20.0, 10.0]
# Skill Siram/Kompos (game menanam): jangkauan area (px) & jeda otomatis (detik, 0 = belum otomatis)
const AREA_RADIUS := [0.0, 135.0, 135.0, 190.0]
const AUTO_INTERVAL := [0.0, 0.0, 20.0, 10.0]

var uang: int = 0:
	set(value):
		uang = maxi(0, value)
		if _siap:
			simpan()
		economy_changed.emit()

var skill: Dictionary = {"sorot": 0, "magnet": 0, "perlambat": 0, "siram": 0, "kompos": 0, "panen": 0, "basmi": 0, "obat": 0, "sekop": 0, "lapak": 0}

var _siap: bool = false
var lives: int = 3
var game_over: bool = false
var game_won: bool = false

func _ready():
	_muat()
	_siap = true

	var embedded = Engine.has_method("is_embedded_in_editor") and Engine.call("is_embedded_in_editor")
	if not embedded:
		DisplayServer.window_set_min_size(Vector2i(480, 270))

func level_skill(key: String) -> int:
	return clampi(int(skill.get(key, 0)), 0, SKILL_MAX)

func harga_skill(key: String) -> int:
	if not SKILL_HARGA.has(key):
		return -1
	var lv := level_skill(key)
	if lv >= SKILL_MAX:
		return -1
	return int(SKILL_HARGA[key][lv])

func beli_skill(key: String) -> bool:
	var h := harga_skill(key)
	if h < 0 or uang < h:
		return false
	uang -= h
	skill[key] = level_skill(key) + 1
	simpan()
	economy_changed.emit()
	return true

# ---------- Helper Ekonomi V2 (Toko Benih, Kebun, Lapak Pasar) ----------
func total_benih() -> int:
	var total := 0
	for v in seeds.values():
		total += maxi(0, int(v))
	return total

func total_panen() -> int:
	var total := 0
	for v in panen.values():
		total += maxi(0, int(v))
	return total

func total_stok() -> int:
	var total := 0
	for v in stok.values():
		total += maxi(0, int(v))
	return total

func beli_benih_dengan_poin(id: String) -> bool:
	if not TANAMAN_DB.has(id):
		return false
	var def: Dictionary = TANAMAN_DB[id]
	var harga := int(def["harga_poin"])
	if score < harga:
		return false
	score -= harga
	seeds[id] = int(seeds.get(id, 0)) + int(def["isi"])
	simpan()
	economy_changed.emit()
	return true

func pakai_benih(id: String, jumlah: int = 1) -> bool:
	var punya := int(seeds.get(id, 0))
	if punya < jumlah:
		return false
	seeds[id] = punya - jumlah
	simpan()
	economy_changed.emit()
	return true

func catat_panen(id: String, jumlah: int = 1) -> void:
	panen[id] = int(panen.get(id, 0)) + jumlah
	stok[id] = int(stok.get(id, 0)) + jumlah
	simpan()
	economy_changed.emit()

func jual_stok_lapak(id: String, jumlah: int = 1, harga_satuan: int = -1) -> int:
	var punya := int(stok.get(id, 0))
	if punya < jumlah or jumlah <= 0:
		return 0
	var harga := harga_satuan
	if harga < 0 and TANAMAN_DB.has(id):
		harga = int(TANAMAN_DB[id]["harga_jual"])
	stok[id] = punya - jumlah
	var dapat := harga * jumlah
	uang += dapat
	simpan()
	economy_changed.emit()
	return dapat

func rupiah(n: int) -> String:
	var s := str(absi(n))
	var hasil := ""
	var hitung := 0
	for i in range(s.length() - 1, -1, -1):
		hasil = s[i] + hasil
		hitung += 1
		if hitung % 3 == 0 and i > 0:
			hasil = "." + hasil
	return "Rp " + ("-" if n < 0 else "") + hasil

func simpan():
	var cfg := ConfigFile.new()
	cfg.set_value("data", "score", score)
	cfg.set_value("data", "seeds", seeds)
	cfg.set_value("data", "panen", panen)
	cfg.set_value("data", "stok", stok)
	cfg.set_value("data", "uang", uang)
	cfg.set_value("data", "skill", skill)
	cfg.set_value("data", "starter_diberi", starter_diberi)
	cfg.save(SAVE_PATH)

func _muat():
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	score = maxi(0, int(cfg.get_value("data", "score", 0)))
	var s = cfg.get_value("data", "seeds", {})
	var p = cfg.get_value("data", "panen", {})
	var st = cfg.get_value("data", "stok", {})
	if s is Dictionary:
		for k in s.keys():
			seeds[k] = maxi(0, int(s[k]))
	if p is Dictionary:
		for k in p.keys():
			panen[k] = maxi(0, int(p[k]))
	if st is Dictionary:
		for k in st.keys():
			stok[k] = maxi(0, int(st[k]))
	elif not panen.is_empty():
		# Kompatibilitas file save lama yang belum punya key `stok`
		stok = panen.duplicate()
	uang = maxi(0, int(cfg.get_value("data", "uang", 0)))
	var sk = cfg.get_value("data", "skill", {})
	if sk is Dictionary:
		for k in skill.keys():
			if sk.has(k):
				skill[k] = clampi(int(sk[k]), 0, SKILL_MAX)
	starter_diberi = bool(cfg.get_value("data", "starter_diberi", false))

func _get_main_scene() -> Node:
	var s = get_tree().get_first_node_in_group("main_scene")
	if s == null:
		s = get_tree().current_scene
	return s

func reset_game():
	lives = 3
	game_over = false
	game_won = false

	var scene = _get_main_scene()
	if scene:
		for panel_name in ["UI/WinPanel", "UI/GameOverPanel"]:
			var panel = scene.get_node_or_null(panel_name)
			if panel:
				panel.visible = false
	update_ui()

func check_trash(trash_item, bin_type):
	if game_over or game_won:
		return

	if trash_item.trash_type == bin_type:
		Suara.sfx("benar_" + str(bin_type).to_lower(), 0.0, 1.0, false)
		score += 10
		trash_item.remove_from_group("trash")
		trash_item.queue_free()

		if get_tree().get_nodes_in_group("trash").is_empty():
			trigger_win()
	else:
		lives -= 1
		if lives <= 0:
			Suara.sfx("kalah", 0.0, 1.0, false)
			Suara.duck(2.5)
		elif lives == 1:
			Suara.sfx("peringatan", 0.0, 1.0, false)
		else:
			Suara.sfx("salah_ringan", 0.0, 1.0, false)
		trash_item.position = trash_item.original_position
		trash_item.mulai_lompat_berulang()

		for b in get_tree().get_nodes_in_group("bins"):
			if b.bin_type == trash_item.trash_type and b.has_method("kedip"):
				b.kedip()

		var scene = _get_main_scene()
		var jenis_sampah = str(trash_item.get("trash_type"))
		if lives == 1 and scene and scene.has_method("tampilkan_peringatan_serius"):
			scene.tampilkan_peringatan_serius(jenis_sampah)
		elif scene and scene.has_method("notif_salah_kategori"):
			scene.notif_salah_kategori(jenis_sampah)

		if lives <= 0:
			lives = 0
			trigger_game_over()

	update_ui()

func trigger_win():
	game_won = true
	Suara.sfx("menang", 0.0, 1.0, false)
	Suara.duck(3.0)
	var scene = _get_main_scene()
	if scene == null:
		return
	if scene.has_method("change_to_clean_city"):
		scene.change_to_clean_city()
	_show_end_panel(scene, "UI/WinPanel")

func trigger_game_over():
	game_over = true
	var scene = _get_main_scene()
	if scene:
		_show_end_panel(scene, "UI/GameOverPanel")

func _show_end_panel(scene: Node, panel_path: String):
	var panel = scene.get_node_or_null(panel_path)
	if panel == null:
		return
	var score_label = panel.get_node_or_null("CenterContainer/VBoxContainer/ScoreResult")
	if score_label:
		score_label.text = "Skor: " + str(score)
	panel.visible = true

func update_ui():
	var scene = _get_main_scene()
	if scene == null:
		return

	var score_label = scene.get_node_or_null("UI/ScoreLabel")
	if score_label:
		score_label.text = "Skor: " + str(score)

	var container = scene.get_node_or_null("UI/LivesContainer")
	if container:
		var hearts = container.get_children()
		for i in range(hearts.size()):
			hearts[i].visible = (i < lives)
