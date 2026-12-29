extends Node 

const NAMA := {"siram": "Siram", "kompos": "Kompos", "panen": "Panen", "basmi": "Basmi", "obat": "Obat", "sekop": "Sekop", "lapak": "Lapak"} # Label tampilan tiap skill.
const BONUS_LAPAK := [0.0, 0.25, 0.5, 0.75] # Persentase bonus uang lapak per level skill.
const Ancaman = preload("res://scenes/ancaman.gd") # Modul data & aturan ancaman untuk mencocokkan alat.

var cd := {}                       # sisa cooldown tiap skill (detik)
var _auto_timer := 0.0 # Akumulator waktu untuk tick penolong otomatis.
var _auto_giliran := 0 # Penunjuk giliran jenis perawatan otomatis (bergantian).

@onready var kebun: Control = get_parent() # Referensi controller utama KebunV2.


func _process(delta: float): # Mengurangi cooldown, menjalankan timer, dan menyegarkan skill saat di dalam blok.
	for kunci in cd:
		cd[kunci] = maxf(cd[kunci] - delta, 0.0)
	var interval := _auto_interval()
	if interval > 0.0:
		_auto_timer += delta
		if _auto_timer >= interval:
			_auto_timer = 0.0
			_auto_tick()
	if kebun.mode == "blok":
		perbarui_label()


func siap(kunci: String) -> bool: # Mengecek apakah skill sudah terbuka (level > 0) dan bebas cooldown.
	return MainGame.level_skill(kunci) > 0 and cd.get(kunci, 0.0) <= 0.0


func _mulai_cooldown(kunci: String): # Mengatur sisa cooldown skill sesuai levelnya di MainGame.
	cd[kunci] = MainGame.SKILL_JEDA[MainGame.level_skill(kunci)]


# Jalankan skill pada tanaman di sekitar "pusat". Mengembalikan jumlah tanaman yang kena.
func area(pusat, kunci: String) -> int: # Menerapkan efek skill ke tanaman tetangga dalam radius, lalu memulai cooldown jika ada yang kena.
	if not siap(kunci):
		return 0
	var jangkauan: float = MainGame.AREA_RADIUS[MainGame.level_skill(kunci)]
	var jumlah := 0
	for t in pusat.get_parent().get_children():
		if t == pusat or not t.has_method("care") or t.is_queued_for_deletion():
			continue
		if t.base_position().distance_to(pusat.base_position()) <= jangkauan and _kerjakan(t, kunci):
			jumlah += 1
	if jumlah > 0:
		_mulai_cooldown(kunci)
	return jumlah


func _kerjakan(t, kunci: String) -> bool: # Mengeksekusi aksi skill (siram, kompos, panen, cabut mati, atau basmi ancaman) pada satu tanaman.
	match kunci:
		"siram", "kompos":
			var butuh := "air" if kunci == "siram" else "kompos"
			return t.state == kebun.ST_GROWING and t.need == butuh and t.care(butuh) == "ok"
		"panen":
			if t.state != kebun.ST_RIPE:
				return false
			kebun._panen(t)
			return true
		"sekop":
			if t.state == kebun.ST_DEAD:
				kebun._cabut(t)
				return true
	# basmi, obat, dan sekop (gulma)
	if t.threat == "" or Ancaman.alat(t.threat) != kunci:
		return false
	var hasil: String = t.hit(kunci)
	while hasil == "kena":
		hasil = t.hit(kunci)
	return hasil == "selesai"


# Skill Lapak: bonus uang saat pesanan diserahkan
func bonus_lapak(uang: int) -> int: # Menghitung dan memicu cooldown bonus uang lapak jika skill siap.
	if not siap("lapak"):
		return 0
	var bonus := int(uang * BONUS_LAPAK[MainGame.level_skill("lapak")])
	_mulai_cooldown("lapak")
	return bonus


# ---------- penolong otomatis Siram & Kompos (mulai level 2) ----------
func _jenis_auto() -> Array: # Mengembalikan daftar skill perawatan yang memiliki interval otomatis aktif.
	return ["siram", "kompos"].filter(func(k): return MainGame.AUTO_INTERVAL[MainGame.level_skill(k)] > 0.0)


func _auto_interval() -> float: # Mengambil interval tercepat dari skill otomatis yang aktif (0.0 jika tidak ada).
	var hasil := 0.0
	for k in _jenis_auto():
		var v: float = MainGame.AUTO_INTERVAL[MainGame.level_skill(k)]
		if hasil <= 0.0 or v < hasil:
			hasil = v
	return hasil


# Satu giliran hanya satu jenis perawatan, bergantian
func _auto_tick(): # Merawat satu tanaman yang membutuhkan sesuai giliran lalu memicu efek area di sekitarnya.
	var jenis := _jenis_auto()
	_auto_giliran = (_auto_giliran + 1) % jenis.size()
	var kunci: String = jenis[_auto_giliran]
	var butuh := "air" if kunci == "siram" else "kompos"
	for petak in kebun.fields:
		for t in petak.get_children():
			if t.has_method("care") and t.state == kebun.ST_GROWING and t.need == butuh:
				t.care(butuh)
				area(t, kunci)
				return


# Tulisan status skill di atas petak tanah
func perbarui_label(): # Menyusun dan menampilkan status siap/cooldown skill kebun di auto_label.
	var teks := PackedStringArray()
	for kunci in NAMA:
		if kunci != "lapak" and MainGame.level_skill(kunci) > 0:
			teks.append("%s %s" % [NAMA[kunci], "siap" if siap(kunci) else "%ds" % ceili(cd[kunci])])
	kebun.auto_label.text = "  |  ".join(teks)
	kebun.auto_label.visible = kebun.mode == "blok" and not teks.is_empty()


func _setelah_beli_skill(): # Menyegarkan info HUD kebun dan label status skill setelah pembelian/upgrade.
	kebun._perbarui_info()
	perbarui_label()
