extends Control 

const MENU_SCENE := "res://scenes/MainMenu.tscn" 
const V1_SCENE := "res://scenes/Main_V1.tscn" 
const DESIGN := Vector2(1152, 648) # Resolusi desain.
const IMG_SIZE := Vector2(1344, 756) # Ukuran asli foto kebun.
const PAKET := 5 # satu pembelian = 1 paket berisi 5 biji

const BENIH_AWAL := ["padi", "kangkung", "bayam", "tomat", "wortel", "jagung"] 
const JUMLAH_AWAL := 5 
const PLANT_BASE := Vector2(55, 108) # titik pangkal di dalam kontrol tanaman 

const ST_GROWING := 1 # Konstanta status tanaman sedang tumbuh.
const ST_RIPE := 3 # Konstanta status tanaman siap panen.
const ST_DEAD := 4 # Konstanta status tanaman mati.

const Ancaman = preload("res://scenes/ancaman.gd") 
const NAMA_ALAT := {"basmi": "Basmi Hama", "obat": "Obat", "sekop": "Sekop"} 

# Jenis tanah (tiap blok di kebun = satu jenis tanah)
var SOIL_NAMA := {"basah": "Lahan Basah", "biasa": "Tanah Kering", "berpasir": "Tanah Berpasir", "lempung": "Tanah Lempung"} 

var hotspots: Array = [] # (untuk masuk/zoom ke blok kebun tertentu).
var soil_bgs: Array = [] # (menampilkan tekstur/bingkai blok).
var fields: Array = [] # (tempat node tanaman ditanam).
var bag_buttons := {} # (mapping id tanaman -> Button untuk pilih benih).
var shop_filter: String = "semua" # (menyaring daftar benih yang tampil).
var shop_filter_buttons := {} # (mapping nama filter -> Button agar status aktif/sorot mudah diatur).
var shop_rows := {} # (untuk update harga, stok, atau status tombol beli).
var shop_kata: String = "" # (dipakai memfilter benih berdasarkan ketikan pemain).
var panen_rows := {} # (untuk update jumlah stok panen di panel).
var _toast_tween: Tween # (mengatur muncul/hilang notifikasi panen).
var _hint_tween: Tween # (menjadwalkan fade-out petunjuk).

# Status permainan
var tool_buttons := {} # Tombol alat perawatan/panen/ancaman.
var current_tool: String = "tanam" # Alat yang sedang aktif.
var mode: String = "overview" # Mode layar saat ini ("overview" atau "blok").
var aktif: int = -1 # Indeks blok yang sedang dibuka (-1 jika di overview).
var busy: bool = false # Pengunci saat animasi transisi/zoom berlangsung.
var seeds: Dictionary = {} # diambil dari MainGame (tersimpan di perangkat) # Referensi stok benih pemain.
var selected_seed: String = "tomat" # Benih terpilih untuk ditanam.
var _alert_timer: float = 0.0 # Timer throttle pembaruan tanda peringatan "!".
var _sebar_timer: float = 0.0 # Timer periodik cek penularan ancaman dari tanaman mati.
var _tahu_ancaman: bool = false # penjelasan tentang hama hanya diberikan sekali # Flag edukasi ancaman pertama.

@onready var lapak: Control = %Lapak # Kontrol sistem jual hasil panen / lapak.
@onready var skill_kebun: Node = %SkillKebun # Node logika efek skill kebun (area, auto, label).
@onready var skill_panel: Control = %PanelSkill # Panel toko/upgrade skill.
@onready var lapak_hotspot: Control = %HotspotLapak # Area klik lapak di overview.
@onready var tas_button: Button = %Alat_tanam # Tombol buka tas benih.
@onready var overview: Control = %Overview # Kontainer foto kebun & hotspot.
@onready var hotspot_layer: Control = %HotspotLayer # Layer semua hotspot blok.
@onready var stage: Control = %Stage # Kontainer utama stage.
@onready var blok_ui: Control = %BlokUi # HUD/alat saat berada di dalam blok.
@onready var title_label: Label = %TitleLabel # Judul layar overview.
@onready var hint_label: Label = %HintLabel # Teks petunjuk/edukasi pemain.
@onready var hint_panel: Panel = %HintPanel # Panel pembungkus petunjuk.
@onready var progress_label: Label = %ProgressLabel # Label progres/panen.
@onready var score_label: Label = %ScoreLabel # Label skor/poin dari MainGame.
@onready var seed_info_label: Label = %SeedInfoLabel # Ringkasan jumlah benih & uang.
@onready var toko_button: Button = %TokoButton # Tombol buka toko benih.
@onready var selesai_button: Button = %SelesaiButton # Tombol kembali ke MainMenu.
@onready var pilah_button: Button = %PilahButton # Tombol ke game pilah sampah (V1).
@onready var konfirm_panel: Control = %KonfirmPanel # Dialog konfirmasi sebelum pindah ke V1.
@onready var skill_button: Button = %SkillButton # Tombol buka panel skill.
@onready var auto_label: Label = %AutoLabel # Label status fitur otomatis.
@onready var back_button: Button = %BackButton # Tombol keluar blok ke overview.
@onready var bag_panel: Control = %BagPanel # Panel tas benih.
@onready var bag_empty_label: Label = %BagEmptyLabel # Pesan jika tas kosong untuk tanah ini.
@onready var bag_title: Label = %BagTitle # Judul tas benih.
@onready var shop_panel: Control = %ShopPanel # Panel toko benih.
@onready var shop_poin_label: Label = %ShopPoinLabel # Label poin di toko.
@onready var shop_pesan_label: Label = %ShopPesanLabel # Pesan sukses/gagal beli benih.
@onready var shop_search: LineEdit = %ShopSearch # Input pencarian benih/tanah.
@onready var shop_kosong: Label = %ShopKosong # Pesan jika hasil filter/cari kosong.
@onready var hasil_button: Button = %HasilButton # Tombol buka panel hasil panen.
@onready var toast_panel: PanelContainer = %ToastPanel # Notifikasi singkat saat panen.
@onready var toast_label: Label = %ToastLabel # Teks notifikasi panen.
@onready var panen_panel: Control = %PanenPanel # Panel rincian hasil panen.
@onready var panen_total_label: Label = %PanenTotalLabel # Total hasil panen.

var PlantScene = preload("res://scenes/foto/Tanaman.tscn") # Scene prefab satu tanaman.
var CROP: Dictionary = preload("res://data/tanaman.tres").isi # Kamus data semua tanaman.
var CROPS: Array = CROP.keys() # Daftar kunci jenis tanaman.
var BLOK: Dictionary = preload("res://data/blok.tres").isi # Kamus data blok lahan & poligon.


func _ready(): # Inisialisasi data MainGame, referensi node UI/baris, layout overview, benih awal.
	Suara.musik("kebun")
	seeds = MainGame.seeds
	for c in CROPS:
		if not seeds.has(c):
			seeds[c] = 0
		if not MainGame.panen.has(c):
			MainGame.panen[c] = 0
	var baru := _beri_benih_awal()
	for i in BLOK.size(): 
		hotspots.append(get_node("%%Hotspot%d" % i)) # Menyimpan klik/interaksi blok ke hotspots.
		soil_bgs.append(get_node("%%Tanah%d" % i)) # Menyimpan latar belakang tanah blok ke soil_bgs.
		fields.append(get_node("%%Petak%d" % i)) # Menyimpan grid/petak tanam blok ke fields.
	for k in ["tanam", "air", "kompos", "panen", "basmi", "obat", "sekop"]: # alat di toolbar kebun.
		tool_buttons[k] = get_node("%Alat_" + k) # Mengambil referensi tombol alat sesuai namanya.
		var suara: String = "pilih_tas" if k == "tanam" else "pilih_" + k # SFX khusus.
		tool_buttons[k].pressed.connect(func(): Suara.sfx(suara)) # efek suara saat alat ditekan.
	for k in ["semua"] + SOIL_NAMA.keys(): # Menyiapkan tombol filter kategori di Toko Benih.
		shop_filter_buttons[k] = get_node("%Filter_" + k) # Menyimpan referensi tombol filter.
	for c in CROPS: # Mengambil referensi UI per jenis tanaman (tas, toko, dan hasil panen).
		bag_buttons[c] = get_node("%Tas_" + c) # Menyimpan tombol benih di tas pemain.
		var toko: Node = get_node("%Toko_" + c) # Mengambil baris item tanaman di Toko Benih.
		shop_rows[c] = {"row": toko, "punya": toko.get_node("Punya"), "beli": toko.get_node("Beli")} # Menyimpan baris, label stok, dan tombol beli.
		var hasil: Node = get_node("%Panen_" + c) # Mengambil baris hasil panen di inventori/rak.
		panen_rows[c] = {"row": hasil, "jumlah": hasil.get_node("Jumlah")} # baris dan label panen.
	lapak.setup(CROP, CROPS, SOIL_NAMA) # data tanaman, daftar kunci, nama tanah ke scene Lapak.
	lapak.skill_kebun = skill_kebun # Menghubungkan sistem skill kebun ke Lapak.
	get_viewport().size_changed.connect(_on_resized) # Menata ulang tampilan saat ukuran layar beda.
	_fit_overview() # Menyesuaikan skala/posisi tampilan peta kebun keseluruhan.
	_set_mode_overview() # Mengatur mode awal ke tampilan keseluruhan (overview).
	if baru: # Jika ini pertama kali masuk kebun (pemain baru), tampilkan info benih awal.
		_set_hint("Kamu mendapat paket benih awal: %d biji untuk padi, kangkung, bayam, tomat, wortel, dan jagung. Benih lain dibeli di Toko Benih!" % JUMLAH_AWAL)
		
func _process(delta): # menjalankan cek penularan ancaman berkala dan pembaruan tanda peringatan.
	# Penolong otomatis (skill Siram/Kompos level 2+): bergantian, tidak pernah bersamaan
	_sebar_timer += delta
	if _sebar_timer >= 4.0:
		_sebar_timer = 0.0
		_sebarkan_ancaman()
	_alert_timer += delta
	if _alert_timer >= 0.4:
		_alert_timer = 0.0
		_perbarui_peringatan()

# Tanda "!" di foto kebun jika ada tanaman butuh perawatan / siap panen
func _perbarui_peringatan(): # Memperbarui (!) pada blok kebun dan lapak pasar.
	for i in range(fields.size()): # Cek setiap blok kebun satu per satu.
		var perlu := false # blok belum butuh perhatian sampai tanaman yang bermasalah/siap panen.
		for c in fields[i].get_children(): # Periksa semua isi di dalam blok ke-i.
			if c.has_method("care") and (c.need != "" or c.state == ST_RIPE or c.state == ST_DEAD or c.threat != ""): # tanaman butuh air/kompos, siap panen, mati, atau kena ancaman
				perlu = true # blok ini perlu perhatian.
				break # 1 tanaman saja yang memicu, tidak perlu cek sisanya di blok ini.
		hotspots[i].alert = perlu and not (mode == "blok" and aktif == i) # Nyalakan blok, kecuali pemain berada di dalam blok itu sendiri.
	if lapak_hotspot and lapak: # Pastikan node lapak dan hotspot-nya sudah ada.
		lapak_hotspot.alert = lapak.bisa_dipenuhi() and not lapak.visible # lapak jika stok cukup untuk pesanan, selama panel lapak sedang tertutup.

func _atur_label(l: Label, ukuran: int, rata: int, warna: Color, outline: int): # gaya teks & Label.
	l.horizontal_alignment = rata # Mengatur teks ke kiri, tengah, atau kanan sesuai nilai `rata`.
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER # Menempatkan teks di tengah secara vertikal.
	l.add_theme_font_size_override("font_size", ukuran) # Mengubah huruf label sesuai `ukuran`.
	l.add_theme_color_override("font_color", warna) # Memberi warna utama pada teks label.
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1)) # warna garis tepi.
	l.add_theme_constant_override("outline_size", outline) # ketebalan garis tepi sesuai `outline`.
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE # tembus klik: tidak menghalangi interaksi mouse.

# Membuat dan menambahkan Label dinamis ke parent.
func _buat_label(teks: String, ukuran: int, pos: Vector2, sz: Vector2, rata: int, warna: Color = Color.WHITE, outline: int = 6, induk: Control = null) -> Label: 
	var l := Label.new() # Membuat node Label baru di memori (belum tampil di layar).
	l.text = teks # Mengisi tulisan yang akan ditampilkan pada label.
	l.position = pos # Menentukan koordinat posisi label.
	l.size = sz # Menentukan lebar dan tinggi kotak label.
	_atur_label(l, ukuran, rata, warna, outline) # Menerapkan gaya tampilan.
	(induk if induk else stage).add_child(l) # msk label ke node `induk` atau ke `stage` sebagai cadangan agar muncul di layar.
	return l # Mengembalikan referensi label agar bisa dipakai/diubah lagi oleh pemanggil fungsi.

# ---------- Foto kebun & transisi zoom ----------
func _fit_values() -> Dictionary: # Menghitung skala & posisi agar foto overview memenuhi viewport.
	var vp := get_viewport_rect().size # Mengambil ukuran layar/viewport saat ini (lebar x tinggi).
	var s := maxf(vp.x / IMG_SIZE.x, vp.y / IMG_SIZE.y) # Cari zoom terbesar untk menutup penuh layar.
	return {"scale": Vector2(s, s), "pos": (vp - IMG_SIZE * s) * 0.5} # proporsional & posisi tengah.

func _fit_overview(): # Menyesuaikan ukuran dan posisi tampilan peta/ringkasan kebun agar pas.
	var v := _fit_values() # Menghitung nilai skala dan posisi ideal, lalu menyimpan ke variabel v.
	overview.scale = v["scale"] # Mengubah (zoom) node overview sesuai hasil perhitungan.
	overview.position = v["pos"] # Menggeser posisi node overview ke titik yang sudah dihitung.

func _zoom_values(i: int) -> Dictionary: # Menghitung skala & posisi zoom ke poligon blok i.
	var vp := get_viewport_rect().size # Mengambil ukuran layar saat ini.
	var poly: PackedVector2Array = BLOK[i]["poly"] # Mengambil bentuk poligon blok ke-i.
	var mn: Vector2 = poly[0] # Titik pojok kiri-atas awal.
	var mx: Vector2 = poly[0] # Titik pojok kanan-bawah awal.
	for p in poly: # Mencari batas minimum & maksimum dari seluruh titik poligon.
		mn = Vector2(minf(mn.x, p.x), minf(mn.y, p.y))
		mx = Vector2(maxf(mx.x, p.x), maxf(mx.y, p.y))
	var c := (mn + mx) * 0.5 # Titik tengah area blok.
	var s := minf(vp.x / (mx.x - mn.x), vp.y / (mx.y - mn.y)) # Skala zoom agar pas memenuhi layar.
	return {"scale": Vector2(s, s), "pos": vp * 0.5 - c * s} # Mengembalikan skala & posisi kamera.

func _on_resized(): # Menyesuaikan ulang overview saat ukuran viewport berubah.
	if mode == "overview" and not busy: # Hanya ubah layout jika di peta kebun & tidak beranimasi.
		_fit_overview()

func _atur_hud_mode(): # Mengatur visibilitas HUD dan panel petunjuk sesuai mode overview/blok.
	var blok := (mode == "blok") # Cek apakah sedang berada di dalam salah satu blok tanah.
	title_label.visible = not blok # Judul hanya tampil di overview.
	toko_button.visible = not blok # Tombol toko benih hanya tampil di overview.
	selesai_button.visible = not blok # Tombol selesai/lapak hanya tampil di overview.
	pilah_button.visible = not blok # Tombol pindah ke Pilah Sampah hanya tampil di overview.
	skill_button.visible = not blok # Tombol skill hanya tampil di overview.
	skill_kebun.perbarui_label() # Segarkan teks status skill.
	seed_info_label.visible = not blok # Info benih ringkas hanya tampil di overview.
	# Di area menanam, petunjuk selalu tampil di bawah supaya tanah terlihat luas.
	if _hint_tween and _hint_tween.is_valid(): # Hentikan animasi hint lama bila masih jalan.
		_hint_tween.kill()
	hint_panel.modulate.a = 1.0 # Kembalikan transparansi penuh.
	hint_panel.position = Vector2(176, 506) if blok else Vector2(176, 470) # Geser sesuai mode.
	hint_panel.visible = blok # Tampilkan panel hint saat di dalam blok.

func _set_mode_overview(): # Mengembalikan state UI ke tampilan peta kebun keseluruhan.
	mode = "overview" # Set mode aktif ke overview.
	aktif = -1 # Tidak ada blok yang sedang dipilih.
	blok_ui.visible = false # Sembunyikan UI alat blok.
	bag_panel.visible = false # Sembunyikan tas benih.
	for f in fields: # Sembunyikan semua petak tanah aktif.
		f.visible = false
	overview.visible = true # Tampilkan kembali gambar peta kebun.
	hotspot_layer.modulate.a = 1.0 # Munculkan kembali area klik blok.
	title_label.text = "Pilih Jenis Tanah" # Perbarui judul layar.
	_atur_hud_mode() # Atur visibilitas HUD untuk overview.
	_perbarui_info() # Segarkan informasi uang/poin/stok.

func _on_blok_dipilih(i: int): # Handler saat hotspot blok diklik di mode overview.
	if busy or mode != "overview" or _overlay_terbuka(): # Abaikan klik jika sibuk / popup terbuka.
		return
	_masuk_blok(i) # Mulai animasi masuk ke blok i.

func _masuk_blok(i: int): # Animasi zoom masuk ke blok i lalu menampilkan tanah & UI blok.
	busy = true # Kunci input selama transisi.
	aktif = i # Catat indeks blok yang dibuka.
	toko_button.visible = false # Sembunyikan tombol-tombol HUD overview.
	selesai_button.visible = false
	pilah_button.visible = false
	skill_button.visible = false
	seed_info_label.visible = false
	var target := _zoom_values(i) # Hitung skala & posisi zoom blok.

	# Kamera zoom ke blok yang dipilih
	var tw := create_tween().set_parallel(true) # Jalankan fade hotspot & zoom bersamaan.
	tw.tween_property(hotspot_layer, "modulate:a", 0.0, 0.35)
	tw.tween_property(overview, "scale", target["scale"], 0.95).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(overview, "position", target["pos"], 0.95).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await tw.finished # Tunggu animasi zoom selesai.
	if not is_inside_tree(): # Cegah error jika scene sudah berpindah.
		return

	# Tanah blok muncul memenuhi layar
	soil_bgs[i].modulate.a = 0.0 # Mulai dari transparan.
	soil_bgs[i].visible = true # Tampilkan latar tanah blok.
	var tw2 := create_tween() # Fade-in latar tanah.
	tw2.tween_property(soil_bgs[i], "modulate:a", 1.0, 0.45)
	await tw2.finished # Tunggu fade-in selesai.
	if not is_inside_tree():
		return
	overview.visible = false # Sembunyikan overview agar tidak membebani/menutupi.

	mode = "blok" # Masuk ke mode blok.
	_siapkan_ui_blok(i) # Siapkan petak, alat, dan tas benih.
	busy = false # Lepas kunci transisi.

func _siapkan_ui_blok(i: int): # Menyiapkan petak tanaman, alat default, tas benih, dan hint blok.
	_atur_hud_mode() # Sesuaikan HUD untuk mode blok.
	fields[i].modulate.a = 0.0 # Fade-in grid tanaman.
	fields[i].visible = true
	create_tween().tween_property(fields[i], "modulate:a", 1.0, 0.35)
	blok_ui.modulate.a = 0.0 # Fade-in panel alat blok.
	blok_ui.visible = true
	create_tween().tween_property(blok_ui, "modulate:a", 1.0, 0.35)
	bag_panel.visible = false # Tutup tas benih di awal masuk.
	_pastikan_benih_valid() # Pastikan benih terpilih masih ada/valid.
	_pilih_alat("tanam", false) # Set alat awal ke tanam tanpa suara tambahan.
	_perbarui_tas() # Segarkan isi tas benih.
	_set_hint("%s: tanah yang %s. Ada %d jenis benih yang cocok di sini. Buka Tas Benih, lalu klik salah satu blok tanah untuk menanam!" % [BLOK[i]["nama"], BLOK[i]["ciri"], _benih_cocok_di(BLOK[i]["tanah"]).size()]) # Tampilkan panduan blok.
	_perbarui_info() # Segarkan info HUD.

func _keluar_blok(): # Animasi fade-out tanah & zoom keluar kembali ke overview.
	if busy or mode != "blok": # Hanya bisa keluar saat di mode blok & tidak sibuk.
		return
	busy = true # Kunci transisi keluar.
	var i := aktif # Simpan indeks blok aktif.
	blok_ui.visible = false # Sembunyikan UI blok.
	bag_panel.visible = false
	fields[i].visible = false

	# Kembali ke foto kebun (zoom keluar)
	var target := _zoom_values(i) # Posisikan overview di titik zoom blok sebelum keluar.
	overview.scale = target["scale"]
	overview.position = target["pos"]
	overview.visible = true
	hotspot_layer.modulate.a = 0.0 # Sembunyikan hotspot dulu saat fade-out tanah.

	var tw := create_tween() # Fade-out latar tanah blok.
	tw.tween_property(soil_bgs[i], "modulate:a", 0.0, 0.4)
	await tw.finished
	if not is_inside_tree():
		return
	soil_bgs[i].visible = false # Matikan latar tanah setelah hilang.

	var fit := _fit_values() # Hitung ukuran & posisi overview normal.
	var tw2 := create_tween().set_parallel(true) # Zoom keluar & munculkan kembali hotspot.
	tw2.tween_property(overview, "scale", fit["scale"], 0.95).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw2.tween_property(overview, "position", fit["pos"], 0.95).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw2.tween_property(hotspot_layer, "modulate:a", 1.0, 0.5).set_delay(0.45)
	await tw2.finished
	if not is_inside_tree():
		return

	_set_mode_overview() # Kembalikan state ke overview.
	busy = false # Lepas kunci transisi.

# ---------- Toko benih & tas benih ----------
func _buka_toko(): # Mereset pencarian/filter lalu membuka panel toko benih.
	if busy or mode != "overview": # Toko hanya bisa dibuka dari overview.
		return
	shop_pesan_label.text = "" # Bersihkan pesan sebelumnya.
	shop_search.text = "" # Kosongkan kolom cari.
	shop_kata = "" # Reset kata kunci pencarian.
	_terapkan_filter_toko() # Tampilkan semua item sesuai filter aktif.
	_perbarui_toko() # Segarkan poin, stok, dan tombol beli.
	shop_panel.visible = true # Buka panel toko.

func _tutup_toko(): # Menutup toko benih dan menyegarkan info HUD.
	shop_panel.visible = false # Sembunyikan panel toko.
	_perbarui_info() # Perbarui tampilan info kebun.

func _perbarui_toko(): # Memperbarui poin, stok benih, dan status tombol beli tiap tanaman.
	shop_poin_label.text = "Poinmu: %d" % MainGame.score # Tampilkan poin saat ini.
	for crop in CROPS: # Loop semua jenis tanaman di toko.
		var row: Dictionary = shop_rows[crop]
		row["punya"].text = "Punya: %d" % seeds[crop] # Tampilkan jumlah benih dimiliki.
		row["beli"].disabled = MainGame.score < int(CROP[crop]["harga"]) # Nonaktif poin kurang.

func _beli_benih(crop: String): # (mengurangi skor, menambah stok, menyimpan).
	var harga: int = CROP[crop]["harga"] # Ambil harga paket benih.
	if MainGame.score < harga: # Jika poin tidak cukup, beri feedback gagal.
		shop_pesan_label.add_theme_color_override("font_color", Color(0.75, 0.2, 0.15))
		shop_pesan_label.text = "Poinmu belum cukup. Main game memilah sampah dulu untuk mendapat poin, ya!"
		Suara.sfx("gagal_beli")
		return
	Suara.sfx("beli") # Mainkan suara berhasil beli.
	MainGame.score -= harga # Kurangi poin pemain.
	seeds[crop] += PAKET # Tambah stok benih sesuai ukuran paket.
	MainGame.simpan() # Simpan progres ke penyimpanan.
	if selected_seed == "" or seeds[selected_seed] <= 0: # Pilih benih ini jika belum ada yang aktif.
		selected_seed = crop
	shop_pesan_label.add_theme_color_override("font_color", Color(0.15, 0.45, 0.15))
	shop_pesan_label.text = "Berhasil membeli 1 paket benih %s (%d biji)!" % [CROP[crop]["nama"], PAKET]
	_perbarui_toko() # Segarkan UI toko.
	_perbarui_info() # Segarkan info HUD.

func _filter_toko(kunci: String): # Mengubah filter jenis tanah di toko dan menerapkannya.
	shop_filter = kunci # Simpan kategori tanah terpilih.
	_terapkan_filter_toko() # Saring ulang daftar toko.

func _cari_toko(teks: String): # Memperbarui kata kunci pencarian toko dan menerapkannya.
	shop_kata = teks.strip_edges().to_lower() # Bersihkan spasi & ubah ke huruf kecil.
	_terapkan_filter_toko() # Saring ulang daftar toko.

# Gabungan filter jenis tanah + kata pencarian (nama benih / nama jenis tanah)
func _terapkan_filter_toko(): # Menyaring baris toko berdasarkan filter tanah dan kata kunci.
	var ada := false # Penanda apakah ada minimal 1 hasil yang tampil.
	for crop in CROPS:
		var tampil: bool = (shop_filter == "semua") or CROP[crop]["tanah"].has(shop_filter) # Cek tanah.
		if tampil and shop_kata != "": # Jika ada kata cari, cek nama benih, ID, dan jenis tanah.
			var sasaran := ("%s %s %s" % [CROP[crop]["nama"], crop.replace("_", " "), _nama_tanah_crop(crop)]).to_lower()
			tampil = sasaran.contains(shop_kata)
		shop_rows[crop]["row"].visible = tampil # Atur tampil/sembunyi baris.
		if tampil:
			ada = true
	shop_kosong.visible = not ada # Tampilkan pesan kosong jika tidak ada hasil.

func _nama_tanah_crop(crop: String) -> String: # Menggabungkan nama jenis tanah cocok untuk crop.
	var n := PackedStringArray()
	for t in CROP[crop]["tanah"]:
		n.append(SOIL_NAMA[t])
	return ", ".join(n)

# Hadiah benih awal (hanya sekali seumur data tersimpan)
func _beri_benih_awal() -> bool: # Memberikan benih starter satu kali jika belum pernah diberikan.
	if MainGame.starter_diberi: # Lewati jika benih awal sudah pernah diberikan.
		return false
	for c in BENIH_AWAL: # Tambah stok benih awal.
		seeds[c] += JUMLAH_AWAL
	MainGame.starter_diberi = true # Tandai sudah pernah diterima.
	MainGame.simpan() # Simpan perubahan.
	return true

func _lama_tumbuh(crop: String) -> String: # Mengklasifikasikan tumbuh tanaman (cepat/sedang/lama).
	var w: float = CROP[crop]["waktu"]
	if w < 30.0:
		return "cepat"
	if w <= 55.0:
		return "sedang"
	return "lama"

func _harga_termurah() -> int: # Mencari harga paket benih terendah di CROP.
	var m := 999999
	for c in CROPS:
		m = mini(m, int(CROP[c]["harga"]))
	return m

# Panen tidak memberi poin, jadi jangan sampai pemain buntu tanpa benih sama sekali
func _cek_benih_darurat(): # Memberi 3 benih termurah gratis jika tas kosong & skor tdk cukup beli.
	if _jumlah_benih() > 0 or MainGame.score >= _harga_termurah(): # jk pnya benih / ckup poin beli.
		return
	var termurah: String = CROPS[0] # Cari tanaman dengan harga paket paling murah.
	for c in CROPS:
		if int(CROP[c]["harga"]) < int(CROP[termurah]["harga"]):
			termurah = c
	seeds[termurah] += 3 # Beri 3 benih gratis sebagai penyelamat.
	MainGame.simpan() # Simpan stok darurat.
	_perbarui_tas() # Perbarui isi tas.
	_perbarui_info() # Perbarui info HUD.
	_set_hint("Tas benihmu kosong dan poinmu belum cukup, jadi kamu mendapat 3 benih %s gratis dari kebun!" % CROP[termurah]["nama"])
	
# Selama panel Toko / Rincian terbuka, tanaman dan tanah tidak bisa diakses
func _overlay_terbuka() -> bool: # Cek ada panel modal (toko, panen, skill) yang sedang terbuka.
	return shop_panel.visible or panen_panel.visible or skill_panel.visible

func _jumlah_benih() -> int: # Hitung total seluruh benih yang dimiliki pemain.
	var n := 0
	for c in CROPS:
		n += int(seeds[c])
	return n

func _benih_cocok_di(tanah: String) -> Array: # Ambil benih yang cocok dengan jenis tanah tertentu.
	var out := []
	for c in CROPS:
		if CROP[c]["tanah"].has(tanah):
			out.append(c)
	return out

func _nama_benih_cocok(tanah: String, maks: int = 6) -> String: # Susun benih untuk tanah tersebut.
	var daftar := _benih_cocok_di(tanah)
	var n := PackedStringArray()
	for c in daftar:
		if n.size() >= maks:
			break
		n.append(CROP[c]["nama"])
	var teks := ", ".join(n)
	if daftar.size() > maks:
		teks += " dan %d jenis lainnya" % (daftar.size() - maks)
	return teks

# Pastikan benih terpilih cocok dengan tanah blok yang sedang dibuka & masih ada
func _pastikan_benih_valid(): # Jaga benih tetap cocok kalau tidak, cari pengganti yang cocok.
	var tanah := ""
	if aktif >= 0:
		tanah = BLOK[aktif]["tanah"]
	if selected_seed != "" and seeds[selected_seed] > 0 and CROP[selected_seed]["tanah"].has(tanah):
		return
	selected_seed = ""
	for c in CROPS:
		if seeds[c] > 0 and CROP[c]["tanah"].has(tanah):
			selected_seed = c
			break

func _perbarui_tas(): # Perbarui tas benih sesuai blok aktif, label tombol tas, dan preview tanam.
	var tanah := ""
	if aktif >= 0:
		tanah = BLOK[aktif]["tanah"]
	var ada := false
	for crop in CROPS:
		var b: Button = bag_buttons[crop]
		b.text = "%s\nx%d" % [CROP[crop]["nama"], seeds[crop]]
		# Tas hanya menampilkan benih yang cocok untuk tanah ini dan masih dimiliki
		b.visible = CROP[crop]["tanah"].has(tanah) and seeds[crop] > 0
		if b.visible:
			ada = true
	bag_empty_label.visible = not ada
	if aktif >= 0:
		bag_title.text = "Benih untuk %s (gulir untuk melihat semuanya)" % BLOK[aktif]["nama"]
	if selected_seed != "" and seeds[selected_seed] > 0:
		tas_button.text = "Benih: %s (%d)" % [CROP[selected_seed]["nama"], seeds[selected_seed]]
	else:
		tas_button.text = "Tas Benih"
	_perbarui_preview()

func _perbarui_preview(): # Nyalakan petak tanam pada blok aktif saat alat tanam & benih siap.
	for i in range(fields.size()):
		fields[i].preview_on = (i == aktif and current_tool == "tanam" and selected_seed != "" and seeds[selected_seed] > 0)

func _on_tas_pressed(): # Buka/tutup tas benih dan tampilkan panduan sesuai stok benih yang cocok.
	_pilih_alat("tanam", false)
	_pastikan_benih_valid()
	_perbarui_tas()
	bag_panel.visible = not bag_panel.visible
	if bag_panel.visible:
		if bag_empty_label.visible:
			_set_hint("Kamu belum punya benih untuk %s. Benih yang cocok: %s. Beli di Toko Benih, ya!" % [BLOK[aktif]["nama"], _nama_benih_cocok(BLOK[aktif]["tanah"])])
		else:
			_set_hint("Pilih benih yang mau ditanam. Tas ini hanya menampilkan benih yang cocok untuk %s." % BLOK[aktif]["nama"])

func _pilih_benih(crop: String): # Pilih benih dari tas, tutup tas, lalu aktifkan mode tanam.
	if aktif < 0 or seeds[crop] <= 0 or not CROP[crop]["tanah"].has(BLOK[aktif]["tanah"]):
		return
	selected_seed = crop
	Suara.sfx("pilih_benih")
	bag_panel.visible = false
	_pilih_alat("tanam", false)
	_perbarui_tas()
	_set_hint("Benih %s dipilih! Klik salah satu blok tanah yang kosong untuk menanamnya." % CROP[crop]["nama"])

# ---------- Logika menanam ----------
func _set_hint(teks: String): # Tampilkan pesan petunjuk; otomatis memudar setelah 6 detik.
	hint_label.text = teks
	if mode == "overview":
		# Di foto kebun pesan hanya tampil sebentar
		hint_panel.visible = true
		hint_panel.modulate.a = 1.0
		if _hint_tween and _hint_tween.is_valid():
			_hint_tween.kill()
		_hint_tween = create_tween()
		_hint_tween.tween_interval(6.0)
		_hint_tween.tween_property(hint_panel, "modulate:a", 0.0, 0.5)
		_hint_tween.tween_callback(hint_panel.hide)

func _pilih_alat(kunci: String, beri_hint: bool = true): # Ganti alat aktif, tutup tas jika bukan tanam, dan beri petunjuk cara pakai.
	current_tool = kunci # Menyimpan alat yang dipakai pemain (air, kompos, panen, dll.).
	if tool_buttons.has(kunci): # Mengecek apakah tombol untuk alat tersebut ada di dictionary.
		tool_buttons[kunci].set_pressed_no_signal(true) # Menyalakan tombol tanpa klik berulang.
	if kunci != "tanam": # Jika alat yang dipilih bukan mode tanam...
		bag_panel.visible = false # ...tutup panel tas benih agar layar tidak penuh.
	_perbarui_preview() # Memperbarui tampilan preview/sorotan sesuai alat aktif.
	if not beri_hint or aktif < 0: # Berhenti jika dimatikan atau belum ada blok kebun yang aktif.
		return
	if kunci == "air": # Petunjuk cara memakai alat siram.
		_set_hint("Siram air! Klik tanaman yang gelembungnya bergambar tetes air.")
	elif kunci == "kompos": # Petunjuk cara memakai kompos.
		_set_hint("Kompos dibuat dari sampah organik, lho! Klik tanaman yang gelembungnya bergambar kompos.")
	elif kunci == "panen": # Petunjuk cara memanen tanaman.
		_set_hint("Alat Panen dipilih! Klik tanaman yang sudah siap (ada tulisan Panen!).")
	elif kunci == "basmi": # Petunjuk cara membasmi hama.
		_set_hint("Basmi Hama! Klik tanaman yang gelembungnya bergambar hama (ulat, kutu, keong, tikus). Hama harus diklik beberapa kali.")
	elif kunci == "obat": # Petunjuk cara mengobati penyakit tanaman.
		_set_hint("Obat tanaman! Klik tanaman yang daunnya berbercak atau layu karena penyakit (jamur, bakteri, virus).")
	elif kunci == "sekop": # Petunjuk cara memakai sekop.
		_set_hint("Sekop! Pakai untuk mencabut tanaman yang sudah mati dan menyiangi gulma (rumput liar) di sekitar tanaman.")

func _perbarui_info(): # Perbarui teks skor, jumlah panen, blok aktif, benih, dan uang di HUD.
	score_label.text = "Skor: %d" % MainGame.score # Menampilkan skor terbaru dari MainGame.
	var total := _total_panen() # Menghitung total stok hasil panen yang dimiliki.
	hasil_button.text = "Hasil Panen (%d)" % total # Memperbarui angka pada tombol hasil panen.
	if mode == "blok" and aktif >= 0: # Jika pemain sedang melihat satu blok tertentu...
		progress_label.text = "%s - Panen: %d" % [BLOK[aktif]["nama"], total] # nama blok & panen.
	else: # Jika sedang di tampilan overview atau blok belum dipilih...
		progress_label.text = "Panen: %d" % total # ...tampilkan total panen saja.
	seed_info_label.text = "Benih di tas: %d biji     |     Uang: %s" % [_jumlah_benih(), MainGame.rupiah(MainGame.uang)] # Menampilkan jumlah benih dan saldo uang (format Rupiah).

# Klik pada sebuah blok tanah
func _on_soil_clicked(base_pos: Vector2, i: int): # Tangani klik tanah: jika ada tanaman oper ke klik tanaman, jika kosong tanam benih.
	if busy or mode != "blok" or aktif != i or _overlay_terbuka(): # Abaikan klik jika sedang transisi, bukan di mode blok, blok tidak aktif, atau ada panel overlay terbuka.
		return
	bag_panel.visible = false # Tutup tas benih agar layar kembali bersih setelah mengklik tanah.
	# Blok yang sudah terisi: perlakukan seperti mengklik tanamannya
	var ada = fields[i].plant_at_base(base_pos) # Cek di titik klik tersebut sudah ada tanaman.
	if ada != null: # Jika sudah ada tanaman, arahkan ke logika klik tanaman lalu hentikan.
		_on_plant_clicked(ada)
		return
	if current_tool == "panen": # Jika memakai alat panen di tanah kosong, beri petunjuk dan batal.
		_set_hint("Blok ini masih kosong, belum ada yang bisa dipanen.")
		return
	if current_tool != "tanam": # Jika alat bukan mode tanam, arahkan pemain ke Tas Benih.
		_set_hint("Blok ini masih kosong. Buka Tas Benih dan pilih benih untuk menanam, ya!")
		return
	_tanam(fields[i], base_pos) # Tanam benih terpilih di petak dan posisi yang diklik.

func _tanam(field, pos: Vector2): # Buat node tanaman, sambung sinyal, kurangi stok benih, simpan.
	_pastikan_benih_valid() # Cek dulu agar benih yang terpilih masih valid/sesuai blok.
	if selected_seed == "": # Tidak punya benih yang cocok, tampilkan saran lalu batal menanam.
		_set_hint("Kamu belum punya benih untuk %s. Contoh benih yang cocok: %s. Beli di Toko Benih, ya!" % [BLOK[aktif]["nama"], _nama_benih_cocok(BLOK[aktif]["tanah"])])
		return

	var crop := selected_seed # Simpan ID benih yang akan ditanam.
	var soil_col: Color = soil_bgs[aktif].palette["base"] # Ambil warna tanah yang sedang aktif.

	var p = PlantScene.instantiate() # Buat instance node tanaman baru.
	p.setup(crop, float(CROP[crop]["waktu"]), soil_col.lightened(0.1), CROP[crop]) # Isi data tanaman, durasi tumbuh, warna tanah, dan visual.
	p.position = pos - PLANT_BASE # Sesuaikan posisi agar pangkal tanaman pas di titik klik.
	p.z_index = int(pos.y) # Atur urutan tumpuk (depth) berdasarkan posisi vertikal.
	field.add_child(p) # Masukkan tanaman ke dalam petak kebun.
	p.plant_clicked.connect(_on_plant_clicked) # Dengarkan saat tanaman diklik.
	p.need_started.connect(_on_need_started) # Dengarkan saat tanaman butuh air/kompos.
	p.became_ripe.connect(_on_ripe) # Dengarkan saat tanaman siap panen.
	p.threat_started.connect(_on_threat_started) # Dengarkan saat muncul hama/penyakit/gulma.
	p.threat_cleared.connect(_on_threat_cleared) # Dengarkan saat ancaman berhasil dibasmi.
	p.died.connect(_on_tanaman_mati) # Dengarkan saat tanaman mati.

	Suara.sfx("tanam") # Mainkan efek suara menanam.
	seeds[crop] -= 1 # Kurangi stok benih yang dipakai sebanyak 1.
	MainGame.simpan() # Simpan perubahan data game.
	_perbarui_tas() # Perbarui tampilan jumlah benih di tas.
	_perbarui_info() # Perbarui informasi/HUD kebun.
	_set_hint("Benih %s ditanam di %s! Biji perlu air supaya bisa bangun. Pilih Siram Air, lalu klik tanamannya." % [CROP[crop]["nama"], BLOK[aktif]["nama"]]) # Beri petunjuk langkah berikutnya.
	_cek_benih_darurat() # Cek apakah stok benih kritis/habis untuk antisipasi darurat.

func _on_plant_clicked(plant): # Proses klik: kondisi (mati/matang) dan alat yang sedang dipakai.
	if busy or mode != "blok" or _overlay_terbuka():
		return
	bag_panel.visible = false

	# Tanaman mati hanya bisa dicabut dengan Sekop
	if plant.state == ST_DEAD:
		if current_tool == "sekop":
			_cabut(plant)
			skill_kebun.area(plant, "sekop")
		else:
			_set_hint("Tanaman ini sudah mati. Pilih alat Sekop, lalu klik untuk mencabutnya supaya lahannya bisa ditanami lagi.")
		return

	# Alat melawan hama, penyakit, dan gulma
	if current_tool == "basmi" or current_tool == "obat" or current_tool == "sekop":
		_pakai_alat_ancaman(plant)
		return

	# Memanen harus memakai tombol Panen
	if current_tool == "panen":
		if plant.state == ST_RIPE:
			_panen(plant)
			skill_kebun.area(plant, "panen")
		else:
			Suara.sfx("belum")
			_set_hint("Belum siap dipanen. Tunggu sampai ada tulisan Panen! di atas tanamannya.")
		return
	if plant.state == ST_RIPE:
		_set_hint("Tanaman ini sudah siap! Pilih tombol Panen di bawah, lalu klik tanamannya.")
		return

	if current_tool == "air" or current_tool == "kompos":
		var pertama: bool = (plant.need_idx == 0)
		var hasil: String = plant.care(current_tool)
		match hasil:
			"ok":
				Suara.sfx("siram" if current_tool == "air" else "kompos")
				var tambahan: int = skill_kebun.area(plant, "siram" if current_tool == "air" else "kompos")
				if current_tool == "air":
					if pertama:
						_set_hint("Bijinya disiram! Tanah yang lembap membantu biji berkecambah dan mulai tumbuh.")
					else:
						_set_hint("Segar! Tanahnya lembap lagi. Menyiram secukupnya membantu akar menyerap air dan makanan.")
				else:
					_set_hint("Kompos dari sampah organik menyuburkan tanah, lho! Tanamanmu jadi lebih kuat dan tumbuh lebih cepat.")
				if tambahan > 0:
					hint_label.text += " (Skill: %d tanaman di sekitarnya ikut dirawat!)" % tambahan
			"salah":
				Suara.sfx("salah_ringan", 0.0, 1.0, false)
				if current_tool == "air":
					_set_hint("Tanahnya masih lembap. Terlalu banyak air bisa membuat akar busuk. Tanaman ini butuh kompos, bukan air!")
				else:
					_set_hint("Tanaman ini haus dulu! Kompos belum cukup tanpa air. Siram supaya tanahnya lembap, ya.")
			"idle":
				Suara.sfx("belum")
				_set_hint("Tanaman ini belum butuh apa-apa. Tunggu sampai muncul gelembung di atasnya, ya!")
	else:
		_set_hint("Sudah ada tanaman di sini. Pilih Siram Air atau Kompos untuk merawatnya, atau tanam di tempat yang kosong.")

# ---------- Tantangan: hama, penyakit, gulma, tanaman mati ----------
func _pakai_alat_ancaman(plant): # Serang ancaman aktif tanaman (kena, selesai, salah alat, atau tidak ada ancaman).
	var nama_tanaman: String = CROP[plant.crop]["nama"]
	if plant.state == ST_RIPE:
		_set_hint("%s ini sudah siap dipanen dan aman. Pilih Panen untuk mengambilnya." % nama_tanaman)
		return
	var id: String = plant.threat
	var hasil: String = plant.hit(current_tool)
	var pos: Vector2 = plant.base_position()
	match hasil:
		"kena":
			Suara.sfx(current_tool + "_kena")
			_pop_teks(pos + Vector2(-85, -85), "Kena!", Color(1, 0.85, 0.3), fields[aktif])
			_set_hint("Kena! %s masih ada. Klik %d kali lagi." % [Ancaman.info(id)["nama"], plant.threat_taps_left])
		"selesai":
			skill_kebun.area(plant, current_tool) # pesan ditampilkan oleh _on_threat_cleared
		"salah":
			Suara.sfx("salah_ringan", 0.0, 1.0, false)
			var info := Ancaman.info(id)
			var jenis: String = info["jenis"]
			var sebutan: String = jenis
			_set_hint("Itu %s (%s), alat ini kurang tepat. Pakai alat %s untuk mengatasinya!" % [info["nama"], sebutan, NAMA_ALAT[Ancaman.alat(id)]])
		_:
			Suara.sfx("belum")
			if current_tool == "sekop":
				_set_hint("%s ini masih sehat, jangan dicabut! Sekop dipakai untuk tanaman mati dan gulma." % nama_tanaman)
			else:
				_set_hint("%s ini aman, tidak ada hama atau penyakit. Perhatikan gelembung merah di atas tanaman yang sedang diserang." % nama_tanaman)

func _blok_dari(plant) -> int: # Cari indeks blok tempat tanaman berada.
	return fields.find(plant.get_parent())

func _on_threat_started(plant, id: String): # Beri SFX & peringatan hama/penyakit/gulma mulai menyerang.
	Suara.sfx("ancaman")
	var info := Ancaman.info(id)
	var nama_tanaman: String = CROP[plant.crop]["nama"]
	var alat: String = NAMA_ALAT[Ancaman.alat(id)]
	var teks := "Awas! %s menyerang %s. %s Pakai alat %s sebelum tanamannya mati!" % [info["nama"], nama_tanaman, info["gejala"], alat]
	var idx := _blok_dari(plant)
	if idx != aktif or mode != "blok":
		teks = "Ada serangan di %s! %s menyerang %s. Segera ke sana dan pakai alat %s." % [BLOK[idx]["nama"], info["nama"], nama_tanaman, alat]
	elif not _tahu_ancaman:
		_tahu_ancaman = true
		teks += " (Hama dibasmi dengan Basmi Hama, penyakit diobati dengan Obat, gulma disiangi dengan Sekop.)"
	_set_hint(teks)
	if mode == "blok" and idx == aktif:
		_pop_teks(plant.base_position() + Vector2(-85, -85), "Awas! " + String(info["nama"]), Color(1, 0.4, 0.3), fields[aktif])

func _on_threat_cleared(plant, id: String): # Putar SFX aman, tampilkan tips, dan munculkan teks "Aman!".
	Suara.sfx(current_tool if current_tool in ["basmi", "obat", "sekop"] else "basmi")
	Suara.sfx("aman")
	var info := Ancaman.info(id)
	_set_hint("Berhasil! %s dikalahkan. %s" % [info["nama"], info["tips"]])
	if mode == "blok" and aktif >= 0 and plant.get_parent() == fields[aktif]:
		_pop_teks(plant.base_position() + Vector2(-85, -85), "Aman!", Color(0.5, 1, 0.5), fields[aktif])

func _on_tanaman_mati(plant, id: String): # Beri info SFX, hint, dan teks "Mati!" saat tanaman mati.
	Suara.sfx("mati", 0.0, 1.0, false)
	var info := Ancaman.info(id)
	var nama_tanaman: String = CROP[plant.crop]["nama"]
	var idx := _blok_dari(plant)
	var lokasi := ""
	if idx != aktif or mode != "blok":
		lokasi = " di %s" % BLOK[idx]["nama"]
	_set_hint("Yah, %s%s mati karena %s yang tidak segera ditangani. Cabut dengan Sekop supaya hama dan penyakitnya tidak menular!" % [nama_tanaman, lokasi, String(info["nama"]).to_lower()])
	if mode == "blok" and idx == aktif:
		_pop_teks(plant.base_position() + Vector2(-85, -85), "Mati!", Color(0.9, 0.3, 0.3), fields[aktif])

func _cabut(plant): # Hapus tanaman mati dari lahan agar petak bisa dipakai lagi.
	Suara.sfx("sekop")
	var pos: Vector2 = plant.base_position()
	var induk = plant.get_parent()
	plant.queue_free()
	_pop_teks(pos + Vector2(-85, -70), "Dicabut", Color(0.85, 0.85, 0.85), induk)
	_set_hint("Tanaman mati sudah dicabut. Tanaman mati sebaiknya segera dicabut supaya hama dan penyakitnya tidak menular ke tanaman lain. Lahan ini boleh ditanami lagi!")

# Tanaman mati yang dibiarkan bisa menularkan penyakit/hama ke tanaman di dekatnya
func _sebarkan_ancaman(): # Tularkan ancaman dari tanaman mati lama ke tanaman sehat di dekatnya.
	for f in fields:
		for c in f.get_children():
			if not c.has_method("care") or c.state != ST_DEAD or c.dead_time < 25.0 or c.last_threat == "":
				continue
			if randf() > 0.5:
				continue
			for t in f.get_children():
				if t == c or not t.has_method("care") or t.state != ST_GROWING or t.threat != "":
					continue
				if t.base_position().distance_to(c.base_position()) > 150.0:
					continue
				if c.last_threat == "gulma" or Ancaman.daftar(t.crop).has(c.last_threat):
					t.start_threat(c.last_threat)
					c.dead_time = 0.0
					var nm: String = Ancaman.info(c.last_threat)["nama"]
					_set_hint("%s menular dari tanaman mati ke %s di sebelahnya! Cabut tanaman mati dengan Sekop." % [nm, CROP[t.crop]["nama"]])
					break

func _on_need_started(plant, kind: String): # Beri tahu saat tanaman mulai haus atau butuh kompos.
	if mode != "blok" or aktif < 0 or plant.get_parent() != fields[aktif]:
		return
	if plant.need_idx == 0:
		return # permintaan siram yang pertama sudah dijelaskan saat menanam
	var nama: String = CROP[plant.crop]["nama"]
	if kind == "air":
		_set_hint("%s mulai haus! Tanahnya mulai kering. Pilih Siram Air, lalu klik tanamannya (paling baik pagi atau sore hari)." % nama)
	else:
		_set_hint("%s butuh makanan! Pilih Kompos dan taburkan di dekat akarnya supaya daun dan batangnya kuat." % nama)

func _on_ripe(plant): # Bunyikan SFX siap panen dan beri hint jika sedang di blok aktif.
	Suara.sfx("siap_panen")
	if mode == "blok" and aktif >= 0 and plant.get_parent() == fields[aktif]:
		_set_hint("Yeay, ada tanaman yang siap dipanen! Pilih tombol Panen, lalu klik tanamannya.")

func _panen(plant): # Panen tanaman, tambah panen & stok ke MainGame, simpan, lalu tampilkan notifikasi.
	Suara.sfx("panen", 0.0, 1.0, false)
	var jenis: String = plant.crop
	var pos: Vector2 = plant.base_position()
	plant.queue_free()
	MainGame.panen[jenis] += 1
	MainGame.stok[jenis] = int(MainGame.stok.get(jenis, 0)) + 1
	MainGame.simpan()
	_pop_teks(pos + Vector2(-85, -70), "+1 " + CROP[jenis]["nama"], Color(1, 0.92, 0.3), fields[aktif])
	_tampilkan_hasil(jenis)
	_perbarui_info()
	_set_hint("Tanah ini boleh ditanami lagi!")

func _pop_teks(pos: Vector2, teks: String, warna: Color, induk: Control): # Munculkan teks melayang ke atas lalu menghilang dan terhapus (saat panen).
	var l := _buat_label(teks, 34, pos, Vector2(170, 44), HORIZONTAL_ALIGNMENT_CENTER, warna, 8, induk) # Membuat label teks di posisi awal.
	l.z_index = 2500 # Menaikkan urutan lapis agar teks tampil di paling depan.
	var t := create_tween().set_parallel(true) # Menjalankan animasi gerak secara bersamaan.
	t.tween_property(l, "position:y", pos.y - 55.0, 0.9) # Menganimasikan teks naik selama 0,9 detik.
	t.tween_property(l, "modulate:a", 0.0, 0.9) # Memudarkan teks hingga hilang selama 0,9 detik.
	t.chain().tween_callback(l.queue_free) # Menghapus node label dari memori setelah animasi selesai.

func _on_selesai_pressed(): # Keluar dari kebun dan kembali ke menu utama.
	MainGame.dari_kebun = false
	var err = get_tree().change_scene_to_file(MENU_SCENE)
	if err != OK:
		print("Gagal membuka scene: ", MENU_SCENE)

# ---------- Hasil panen ----------
func _total_panen() -> int: # Hitung total akumulasi hasil panen di MainGame.
	var n := 0
	for c in CROPS:
		n += int(MainGame.panen.get(c, 0))
	return n

func _tampilkan_hasil(jenis: String): # Tampilkan notifikasi kecil "+1 <tanaman>" yang hilang otomatis.
	toast_label.text = "Hasil panen: %s +1" % CROP[jenis]["nama"]
	toast_panel.modulate.a = 1.0
	toast_panel.visible = true
	if _toast_tween and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(3.5)
	_toast_tween.tween_property(toast_panel, "modulate:a", 0.0, 0.5)
	_toast_tween.tween_callback(toast_panel.hide)

func _buka_panen(): # Isi rincian hasil panen per tanaman lalu buka panel hasil panen.
	if busy:
		return
	var total := 0
	for crop in CROPS:
		var n: int = int(MainGame.panen.get(crop, 0))
		total += n
		var row: Dictionary = panen_rows[crop]
		row["jumlah"].text = "x %d" % n
		row["row"].visible = n > 0
	if total > 0:
		panen_total_label.text = "Total hasil panen: %d" % total
	else:
		panen_total_label.text = "Belum ada hasil panen. Ayo menanam!"
	toast_panel.hide()
	panen_panel.visible = true

func _tutup_panen(): # Tutup panel hasil panen.
	panen_panel.visible = false

# ---------- Ke game pilah sampah (V1) untuk mencari poin ----------
func _ada_tanaman() -> bool: # Cek apakah masih ada tanaman yang sedang tumbuh/ada di kebun.
	for f in fields:
		for c in f.get_children():
			if c.has_method("care"):
				return true
	return false

func _ke_pilah_sampah(): # Minta konfirmasi jika ada tanaman aktif sebelum pindah ke V1.
	if busy:
		return
	# Tanaman yang sedang tumbuh tidak ikut tersimpan, jadi tanyakan dulu kalau ada
	if _ada_tanaman():
		konfirm_panel.visible = true
	else:
		_pergi_pilah()

func _pergi_pilah(): # Simpan status pelanggan & MainGame, lalu pindah ke game V1.
	if lapak:
		lapak.simpan_pelanggan()
	MainGame.dari_kebun = true
	MainGame.simpan()
	var err = get_tree().change_scene_to_file(V1_SCENE)
	if err != OK:
		MainGame.dari_kebun = false
		print("Gagal membuka scene: ", V1_SCENE)

func _batal_pilah(): # Tutup panel konfirmasi pindah ke V1.
	konfirm_panel.visible = false

# ---------- Lapak pasar (jual hasil panen ke pelanggan) ----------
func _buka_lapak(_i = 0): # Buka layar Lapak Pasar saat berada di tampilan overview.
	if busy or mode != "overview":
		return
	lapak.buka()

# ---------- Skill: penolong siram & kompos ----------
func _buka_skill(): # Buka panel skill kebun saat berada di overview dan tidak sedang sibuk.
	if busy or mode != "overview":
		return
	skill_panel.buka()
