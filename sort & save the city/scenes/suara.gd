extends Node # Autoload pengelola audio global (BGM crossfade, SFX pooling, ducking, mute/persistensi, dan tombol suara).

# PENGELOLA SUARA (autoload "Suara")
#   Suara.musik("menu")        -> ganti musik latar (berpindah halus, tidak mengulang jika sama)
#   Suara.sfx("klik")          -> bunyikan efek suara
#   Suara.duck(2.0)            -> musik mengecil sebentar (misalnya saat fanfare)
#   Tombol M di keyboard       -> bisukan / nyalakan suara
# Semua musik & efek berada di assets/audio/.

const MUSIK_DIR := "res://assets/audio/musik/" # Folder file musik latar (.ogg).
const SFX_DIR := "res://assets/audio/sfx/" # Folder file efek suara (.wav).
const MUSIK_DB := -7.0       # volume dasar musik (efek suara dibuat lebih keras agar jelas)
const JUMLAH_PEMUTAR := 16   # banyak efek yang boleh berbunyi bersamaan

# Penyesuaian volume tiap efek (dB) supaya seimbang
const VOL := { # Offset volume spesifik per SFX.
	"klik": -4.0, "page": -3.0, "buka_panel": -4.0, "tutup_panel": -4.0,
	"menang": 1.0, "kalah": -1.0, "serahkan": 0.0, "mulai": -1.0,
	"siram": -2.0, "kompos": -2.0, "pilih_air": -4.0, "pilih_kompos": -4.0, "pilih_panen": -4.0,
	"pilih_basmi": -5.0, "pilih_obat": -4.0, "pilih_sekop": -4.0, "pilih_tas": -4.0, "pilih_benih": -4.0,
	"siap_panen": -5.0, "belum": -3.0, "ambil": -3.0, "lepas": -3.0, "tambah_nampan": -2.0, "kembalikan": -3.0,
}
# Jarak waktu minimum antar efek yang sama (detik) agar tidak berisik
const JEDA := {"siap_panen": 0.7, "ancaman": 0.6, "mati": 0.6, "belum": 0.25, "klik": 0.06, "aman": 0.3, "ambil": 0.1} # Throttle cooldown antar pemutaran SFX yang sama.

var bisu: bool = false # Status mute global audio.
var _bus_musik := -1 # Indeks AudioBus Musik.
var _bus_sfx := -1 # Indeks AudioBus SFX.
var _pemutar_a: AudioStreamPlayer # Player BGM slot A untuk crossfade.
var _pemutar_b: AudioStreamPlayer # Player BGM slot B untuk crossfade.
var _aktif: AudioStreamPlayer # Referensi player BGM yang sedang aktif.
var _nama_musik := "" # Nama BGM yang sedang diputar.
var _musik_cache := {} # Cache stream musik yang sudah dimuat.
var _sfx_cache := {} # Cache stream SFX yang sudah dimuat.
var _pool: Array = [] # Kumpulan AudioStreamPlayer untuk SFX simultan.
var _pool_i := 0 # Indeks round-robin pemutar SFX berikutnya.
var _terakhir := {} # Timestamp pemutaran terakhir per nama SFX.
var _duck_tween: Tween # Tween aktif untuk efek ducking volume BGM.

var _siap := false # Penanda bahwa inisialisasi internal sudah dijalankan.

func _ready(): # Menyiapkan sistem audio dan memasang hook otomatis suara klik pada tombol baru.
	_siapkan()
	# Setiap tombol otomatis berbunyi "klik" kecuali diberi meta "no_click"
	get_tree().node_added.connect(_on_node_added)

func _siapkan(): # Inisialisasi mode pause, bus audio, player BGM/SFX pool, dan pengaturan tersimpan.
	if _siap:
		return
	_siap = true
	process_mode = Node.PROCESS_MODE_ALWAYS   # tetap berbunyi saat game dijeda
	_siapkan_bus()
	_pemutar_a = _buat_pemutar("Musik")
	_pemutar_b = _buat_pemutar("Musik")
	_aktif = _pemutar_a
	for i in range(JUMLAH_PEMUTAR):
		_pool.append(_buat_pemutar("SFX"))
	_muat_pengaturan()

func _siapkan_bus(): # Membuat bus Musik & SFX di AudioServer jika belum ada serta mereset volume ke 0 dB.
	for nama in ["Musik", "SFX"]:
		if AudioServer.get_bus_index(nama) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, nama)
			AudioServer.set_bus_send(idx, "Master")
	_bus_musik = AudioServer.get_bus_index("Musik")
	_bus_sfx = AudioServer.get_bus_index("SFX")
	AudioServer.set_bus_volume_db(_bus_musik, 0.0)
	AudioServer.set_bus_volume_db(_bus_sfx, 0.0)

func _buat_pemutar(bus: String) -> AudioStreamPlayer: # Membuat AudioStreamPlayer baru yang tetap aktif saat pause.
	var p := AudioStreamPlayer.new()
	p.bus = bus
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(p)
	return p

# ---------------- tombol otomatis ----------------
func _on_node_added(n: Node): # Menghubungkan sinyal pressed pada BaseButton baru ke _klik_umum.
	if n is BaseButton and not n.has_meta("_suara_hook"):
		n.set_meta("_suara_hook", true)
		n.pressed.connect(_klik_umum.bind(n))

func _klik_umum(b: BaseButton): # Memainkan SFX klik standar kecuali tombol bertanda no_click, disabled, atau tidak valid.
	if not is_instance_valid(b) or b.has_meta("no_click") or b.disabled:
		return
	sfx("klik")

# ---------------- musik ----------------
func _muat_musik(nama: String): # Memuat dan meng-cache file musik .ogg dengan mode loop aktif.
	if _musik_cache.has(nama):
		return _musik_cache[nama]
	var path := MUSIK_DIR + nama + ".ogg"
	if not ResourceLoader.exists(path):
		push_warning("Musik tidak ditemukan: " + path)
		return null
	var st = load(path)
	if st is AudioStreamOggVorbis:
		st.loop = true   # musik latar berulang terus
	_musik_cache[nama] = st
	return st

func musik(nama: String, durasi: float = 0.9): # Mengganti musik latar dengan crossfade halus jika namanya berbeda.
	_siapkan()
	if nama == _nama_musik:
		return
	_nama_musik = nama
	var st = _muat_musik(nama)
	var lama := _aktif
	var baru := _pemutar_b if _aktif == _pemutar_a else _pemutar_a
	_aktif = baru
	if st == null:
		_pudar_keluar(lama, durasi)
		return
	baru.stream = st
	baru.volume_db = -50.0
	baru.play()
	var tw := create_tween().set_parallel(true)
	tw.tween_property(baru, "volume_db", MUSIK_DB, durasi)
	_pudar_keluar(lama, durasi)

func _pudar_keluar(p: AudioStreamPlayer, durasi: float): # Menganimasikan fade-out musik lalu menghentikannya.
	if not p.playing:
		return
	var tw := create_tween()
	tw.tween_property(p, "volume_db", -50.0, durasi)
	tw.tween_callback(p.stop)

func henti_musik(durasi: float = 0.6): # Mereset nama musik aktif dan memudarkan musik yang sedang jalan.
	_nama_musik = ""
	_pudar_keluar(_aktif, durasi)

# Musik mengecil sebentar (agar fanfare / efek penting terdengar jelas)
func duck(detik: float = 2.0, db: float = -9.0): # Menurunkan volume bus Musik sementara lalu mengembalikannya ke 0 dB.
	if _bus_musik < 0:
		return
	if _duck_tween and _duck_tween.is_valid():
		_duck_tween.kill()
	_duck_tween = create_tween()
	_duck_tween.tween_method(func(v): AudioServer.set_bus_volume_db(_bus_musik, v), AudioServer.get_bus_volume_db(_bus_musik), db, 0.2)
	_duck_tween.tween_interval(detik)
	_duck_tween.tween_method(func(v): AudioServer.set_bus_volume_db(_bus_musik, v), db, 0.0, 0.8)

# ---------------- efek suara ----------------
func _muat_sfx(nama: String): # Memuat dan meng-cache file efek suara .wav.
	if _sfx_cache.has(nama):
		return _sfx_cache[nama]
	var path := SFX_DIR + nama + ".wav"
	if not ResourceLoader.exists(path):
		push_warning("Efek suara tidak ditemukan: " + path)
		_sfx_cache[nama] = null
		return null
	var st = load(path)
	_sfx_cache[nama] = st
	return st

func sfx(nama: String, db: float = 0.0, pitch: float = 1.0, acak: bool = true): # Memutar SFX lewat pool dengan cek mute, cooldown, volume, dan variasi pitch.
	_siapkan()
	if bisu:
		return
	var sekarang := Time.get_ticks_msec() / 1000.0
	var jeda: float = JEDA.get(nama, 0.03)
	if _terakhir.has(nama) and sekarang - float(_terakhir[nama]) < jeda:
		return
	_terakhir[nama] = sekarang
	var st = _muat_sfx(nama)
	if st == null:
		return
	var p: AudioStreamPlayer = _pool[_pool_i]
	_pool_i = (_pool_i + 1) % _pool.size()
	p.stream = st
	p.volume_db = db + float(VOL.get(nama, 0.0))
	p.pitch_scale = pitch * (randf_range(0.97, 1.03) if acak else 1.0)
	p.play()

# ---------------- bisu / nyalakan ----------------
func set_bisu(nilai: bool): # Membisukan/menyalakan bus audio dan menyimpan preferensi ke user://suara.cfg.
	bisu = nilai
	AudioServer.set_bus_mute(_bus_musik, bisu)
	AudioServer.set_bus_mute(_bus_sfx, bisu)
	var cfg := ConfigFile.new()
	cfg.set_value("suara", "bisu", bisu)
	cfg.save("user://suara.cfg")

func toggle_bisu(): # Membalik status bisu dan memainkan SFX notifikasi saat suara dinyalakan.
	set_bisu(not bisu)
	if not bisu:
		sfx("notif")

func _muat_pengaturan(): # Memuat status bisu tersimpan dari user://suara.cfg jika tersedia.
	var cfg := ConfigFile.new()
	if cfg.load("user://suara.cfg") == OK:
		set_bisu(bool(cfg.get_value("suara", "bisu", false)))

func _unhandled_input(event): # Menangani shortcut keyboard tombol M untuk toggle mute.
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M:
		toggle_bisu()

# Tombol "Suara: Nyala / Mati" untuk menu dan jeda
func buat_tombol_suara() -> Button: # Membuat Button toggle suara siap pakai dengan label dinamis dan mode always-process.
	var b := Button.new()
	b.custom_minimum_size = Vector2(190, 42)
	b.add_theme_font_size_override("font_size", 20)
	b.process_mode = Node.PROCESS_MODE_ALWAYS
	b.focus_mode = Control.FOCUS_NONE
	b.set_meta("no_click", true)
	var segarkan := func(): b.text = "Suara: Mati (M)" if bisu else "Suara: Nyala (M)"
	segarkan.call()
	b.pressed.connect(func():
		toggle_bisu()
		segarkan.call())
	return b

func _exit_tree(): # Menghentikan semua pemutar dan membersihkan cache audio saat node keluar dari tree.
	# Lepaskan semua suara saat game ditutup
	for p in _pool:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	for p in [_pemutar_a, _pemutar_b]:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	_musik_cache.clear()
	_sfx_cache.clear()
