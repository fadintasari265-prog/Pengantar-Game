extends Control 

signal uang_berubah # Dipancarkan setelah transaksi penjualan berhasil mengubah uang pemain.
signal minta_skill # Dipancarkan untuk meminta pembukaan panel skill dari parent scene.

const NPC_DIR := "res://assets/npc/" # Direktori sprite avatar pelanggan.
const MARKUP := 1.5 # harga jual = harga benih per biji x 1,5 #

# Pelanggan (hewan penghuni Kota Ceria, seperti di game pilah sampah)
# Resep: tiap tanaman di Toko Benih dipakai oleh paling sedikit satu masakan
var skill_kebun: Node # diisi oleh kebun_v_2.gd 
var crop_data: Dictionary = {} # Data metadata tanaman dari KebunV2.
var crop_keys: Array = [] # Daftar kunci ID tanaman.
var soil_names: Dictionary = {} # Pemetaan kode tanah ke nama tampilan.

var resep: Dictionary = {} # Data pesanan/resep pelanggan aktif.
var npc: Dictionary = {} # Data karakter pelanggan aktif.
var tray := {} # bahan di nampan: nama tanaman -> jumlah # Isi nampan sementara sebelum diserahkan.
var pelanggan_ke: int = 0 # Nomor urut pelanggan yang sudah dilayani/datang.
var menunggu: bool = false # sedang jeda antar pelanggan # Mengunci aksi saat transisi/jeda.
var dikosongkan: bool = false # tombol Kosongkan ditekan -> pelanggan ditahan saat pemain pergi mencari poin 
var _last_resep: int = -1 # Indeks resep terakhir agar tidak langsung berulang.
var _last_npc: int = -1 # Indeks NPC terakhir agar tidak langsung berulang.

@onready var rak_box: VBoxContainer = %RakBox # Kontainer papan rak hasil panen.
@onready var avatar: TextureRect = %Avatar # Gambar avatar pelanggan.
@onready var nama_label: Label = %NamaLabel # Nama pelanggan.
@onready var ke_label: Label = %KeLabel # Label urutan pelanggan ke-N.
@onready var ucapan_label: Label = %UcapanLabel # Balon/teks dialog pelanggan.
@onready var daftar_box: VBoxContainer = %DaftarBox # Kontainer daftar bahan pesanan.
@onready var kurang_label: Label = %KurangLabel # Ringkasan bahan yang belum dimiliki di stok.
@onready var hadiah_label: Label = %HadiahLabel # Total bayaran pesanan.
@onready var uang_label: Label = %UangLabel # Saldo uang pemain saat ini.
@onready var pesan_label: Label = %PesanLabel # Feedback status/error transaksi.
@onready var serahkan_btn: Button = %SerahkanBtn # Tombol serahkan pesanan.
@onready var kosong_btn: Button = %KosongBtn # Tombol kosongkan nampan & tahan pelanggan.
@onready var lewati_btn: Button = %LewatiBtn # Tombol lewati pelanggan saat ini.

# Data pelanggan, resep, dan rak ada di data/lapak.tres
const DATA := preload("res://data/lapak.tres") # Resource data lapak.
var NPC: Array = DATA.npc # Daftar data pelanggan.
var RESEP: Array = DATA.resep # Daftar resep masakan.
var KATEGORI: Array = DATA.kategori # Pengelompokan rak per kategori.


func _ready(): # Menghubungkan 4 tombol baris bahan ke pengembalian lalu memulihkan pelanggan tersimpan jika ada.
	for i in 4:
		get_node("%%Bahan%d" % i).pressed.connect(_klik_bahan.bind(i))
	_pulihkan()


func setup(data: Dictionary, keys: Array, soils: Dictionary): # Menerima referensi data tanaman, daftar kunci, dan nama tanah dari KebunV2.
	crop_data = data
	crop_keys = keys
	soil_names = soils

# ---------- pembantu tampilan ----------
func _sb(warna: Color, radius: int, border: Color = Color(0, 0, 0, 0), border_w: int = 0) -> StyleBoxFlat: # Membuat StyleBoxFlat kustom untuk baris bahan.
	var sb := StyleBoxFlat.new()
	sb.bg_color = warna
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(border_w)
	sb.border_color = border
	return sb

func _harga_jual(crop: String) -> int: # Menghitung nilai jual per buah panen berdasarkan harga benih dan MARKUP.
	var per_biji: float = float(crop_data[crop]["harga"]) / 5.0
	return maxi(10, int(round(per_biji * MARKUP)))

func _stok(crop: String) -> int: # Mengambil jumlah stok hasil panen tersimpan di MainGame.
	return int(MainGame.stok.get(crop, 0))

func _di_nampan(crop: String) -> int: # Mengambil jumlah bahan tertentu yang sudah masuk nampan.
	return int(tray.get(crop, 0))

# ---------- membangun UI ----------
# ---------- buka / tutup ----------
func buka(): # Memutar musik lapak, memunculkan pelanggan, menyegarkan UI, lalu menampilkan lapak.
	Suara.musik("lapak") # Lapak Pasar: ceria
	if resep.is_empty():
		_pelanggan_baru()
	else:
		_segarkan()
	visible = true

func tutup_lapak(): # Menyembunyikan lapak dan mengembalikan musik ke kebun.
	visible = false
	Suara.musik("kebun")

# Apakah semua bahan pesanan pelanggan saat ini ada di stok? (dipakai untuk tanda "!" di foto kebun)
func bisa_dipenuhi() -> bool: # Mengecek apakah stok panen mencukupi seluruh bahan resep aktif.
	if resep.is_empty() or menunggu:
		return false
	for c in resep["bahan"].keys():
		if _stok(c) < int(resep["bahan"][c]):
			return false
	return true

# ---------- menahan pelanggan saat pergi mencari poin ----------
# Dipanggil sebelum pemain pergi ke Pilah Sampah. Pelanggan hanya ditahan jika Kosongkan sudah ditekan;
# kalau tidak, pelanggan akan berganti saat pemain kembali.
func simpan_pelanggan(): # Menyimpan data pelanggan aktif ke MainGame jika tombol Kosongkan sempat ditekan.
	if dikosongkan and not resep.is_empty() and not menunggu:
		MainGame.pelanggan_simpan = {"npc": _last_npc, "resep": _last_resep, "ke": pelanggan_ke, "ucapan": ucapan_label.text}
	else:
		MainGame.pelanggan_simpan = {}

func _pulihkan() -> bool: # Memulihkan pelanggan yang ditahan dari MainGame.pelanggan_simpan saat scene dimuat.
	var d: Dictionary = MainGame.pelanggan_simpan
	if d.is_empty():
		return false
	var ni: int = int(d.get("npc", -1))
	var ri: int = int(d.get("resep", -1))
	MainGame.pelanggan_simpan = {}
	if ni < 0 or ni >= NPC.size() or ri < 0 or ri >= RESEP.size():
		return false
	_last_npc = ni
	_last_resep = ri
	npc = NPC[ni]
	resep = RESEP[ri]
	pelanggan_ke = int(d.get("ke", 1))
	tray.clear()
	menunggu = false
	dikosongkan = false
	avatar.texture = load(NPC_DIR + str(npc["file"]) + ".png")
	nama_label.text = str(npc["nama"])
	ke_label.text = "Pelanggan ke-%d" % pelanggan_ke
	ucapan_label.text = str(d.get("ucapan", ""))
	_pesan("Pelanggan ini masih menunggu pesanannya.", true)
	_segarkan()
	return true

# ---------- pelanggan ----------
func _pelanggan_baru(): # Mengacak NPC & resep baru, menganimasikan avatar, dan menyegarkan UI.
	Suara.sfx("pelanggan_datang", 0.0, 1.0, false)
	menunggu = false
	dikosongkan = false
	tray.clear()
	pelanggan_ke += 1

	var ni := randi() % NPC.size()
	if ni == _last_npc:
		ni = (ni + 1) % NPC.size()
	var ri := randi() % RESEP.size()
	if ri == _last_resep:
		ri = (ri + 1) % RESEP.size()
	_last_npc = ni
	_last_resep = ri
	npc = NPC[ni]
	resep = RESEP[ri]

	avatar.texture = load(NPC_DIR + str(npc["file"]) + ".png")
	nama_label.text = str(npc["nama"])
	ke_label.text = "Pelanggan ke-%d" % pelanggan_ke

	var masakan: String = str(resep["nama"]).to_lower()
	var kalimat := [
		"Halo! Aku mau membuat %s." % masakan,
		"Hari ini aku mau memasak %s. Bisa bantu siapkan bahannya?" % masakan,
		"Aku mau membuat %s untuk keluargaku!" % masakan,
	]
	ucapan_label.text = kalimat[randi() % kalimat.size()]
	pesan_label.text = ""

	# Pelanggan datang: avatar muncul sambil membesar
	avatar.modulate.a = 0.0
	avatar.scale = Vector2(0.6, 0.6)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(avatar, "modulate:a", 1.0, 0.35)
	tw.tween_property(avatar, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	_segarkan()

func _segarkan(): # Menyegarkan rak dagangan, daftar bahan pesanan, dan status tombol/bayaran.
	_isi_rak()
	_isi_daftar()
	_perbarui_status()

# ---------- rak dagangan ----------
func _ambil(crop: String): # Memindahkan 1 unit bahan dari stok ke nampan jika dibutuhkan dan masih tersedia.
	if menunggu or resep.is_empty():
		return
	var butuh: int = int(resep["bahan"].get(crop, 0))
	if butuh <= 0:
		Suara.sfx("belum")
		_pesan("%s tidak dibutuhkan untuk pesanan ini." % crop_data[crop]["nama"], false)
		return
	if _di_nampan(crop) >= butuh:
		Suara.sfx("belum")
		_pesan("%s sudah cukup di nampan." % crop_data[crop]["nama"], false)
		return
	if _stok(crop) - _di_nampan(crop) <= 0:
		return
	Suara.sfx("tambah_nampan")
	tray[crop] = _di_nampan(crop) + 1
	_pesan("", true)
	_segarkan()

func _kembalikan(crop: String): # Mengembalikan 1 unit bahan dari nampan ke rak.
	if menunggu:
		return
	if _di_nampan(crop) > 0:
		Suara.sfx("kembalikan")
		tray[crop] = _di_nampan(crop) - 1
		_pesan("", true)
		_segarkan()

func _kosongkan_nampan(): # Mengosongkan nampan & menandai pelanggan agar ditahan saat pemain keluar mencari poin.
	if menunggu:
		return
	Suara.sfx("kosongkan", 0.0, 1.0, false)
	tray.clear()
	dikosongkan = true
	_pesan("Nampan dikosongkan. Pelanggan ini akan menunggumu kalau kamu pergi mencari poin.", true)
	_segarkan()

# ---------- daftar bahan ----------
# ---------- rak dagangan ----------
# Semua barang sudah ada sebagai node di Lapak.tscn, di sini hanya ditampilkan / disembunyikan
func _isi_rak(): # Memperbarui visibilitas, sisa stok, tooltip, dan highlight Sorot tiap item di rak.
	for i in KATEGORI.size():
		var alir: Node = rak_box.get_node("Papan%d" % i).get_child(0).get_node("Alir")
		var ada := false
		for c in KATEGORI[i][1]:
			var b: Button = alir.get_node(str(c))
			var sisa: int = _stok(c) - _di_nampan(c)
			b.visible = sisa > 0
			b.text = "%s\nx%d" % [crop_data[c]["nama"], sisa]
			b.tooltip_text = "%s - dijual %d poin per buah" % [crop_data[c]["nama"], _harga_jual(c)]
			b.get_node("Sorot").visible = resep.has("bahan") and resep["bahan"].has(c) and _di_nampan(c) < int(resep["bahan"][c])
			ada = ada or b.visible
		alir.get_node("Kosong").visible = not ada


# ---------- daftar bahan (4 baris: Bahan0 sampai Bahan3) ----------
func _isi_daftar(): # Merender bahan nampan vs kebutuhan resep, gaya warna, ikon crop, dan info kekurangan stok.
	if resep.is_empty():
		return
	var bahan: Array = resep["bahan"].keys()
	var kurang := PackedStringArray()
	for i in 4:
		var row: Button = get_node("%%Bahan%d" % i)
		row.visible = i < bahan.size()
		if not row.visible:
			continue
		var crop: String = bahan[i]
		var butuh: int = int(resep["bahan"][crop])
		var ada: int = _di_nampan(crop)
		var lengkap: bool = ada >= butuh
		row.text = "%s    %d / %d" % [crop_data[crop]["nama"], ada, butuh]
		if lengkap:
			row.text += "   (lengkap)"
		var gaya := _sb(Color(0.8, 0.95, 0.8) if lengkap else Color(1, 1, 1, 0.8), 8, crop_data[crop]["warna"], 3)
		gaya.content_margin_left = 46
		for nm in ["normal", "hover", "pressed"]:
			row.add_theme_stylebox_override(nm, gaya)
		for f in row.get_children():
			f.atur(crop, crop_data[crop]["warna"], 34)
		if _stok(crop) < butuh:
			var tanah := PackedStringArray()
			for t in crop_data[crop]["tanah"]:
				tanah.append(str(soil_names[t]))
			kurang.append("%s (tanam di %s)" % [crop_data[crop]["nama"], " / ".join(tanah)])
	if kurang.is_empty():
		kurang_label.text = "Semua bahan tersedia di rak!"
		kurang_label.add_theme_color_override("font_color", Color(0.1, 0.4, 0.15))
	else:
		kurang_label.text = "Belum punya: " + ", ".join(kurang)
		kurang_label.add_theme_color_override("font_color", Color(0.6, 0.2, 0.1))


func _klik_bahan(i: int): # Handler klik baris bahan ke-i untuk mengembalikan bahan dari nampan.
	_kembalikan(resep["bahan"].keys()[i])


func _minta_skill(): # Memancarkan sinyal minta_skill ke scene induk.
	minta_skill.emit()

# Bayaran dalam rupiah (1 poin nilai jual = Rp 100)
func _total_uang() -> int: # Mengonversi total nilai hadiah pesanan ke satuan rupiah.
	return _total_hadiah() * 100

func _total_hadiah() -> int: # Menghitung total nilai jual seluruh bahan dalam resep.
	var total := 0
	for crop in resep["bahan"].keys():
		total += int(resep["bahan"][crop]) * _harga_jual(crop)
	return total

func _perbarui_status(): # Memperbarui label bayaran/uang dan status aktif tombol Serahkan, Kosongkan, dan Lewati.
	if resep.is_empty():
		return
	hadiah_label.text = "Bayaran: " + MainGame.rupiah(_total_uang())
	uang_label.text = "Uang: " + MainGame.rupiah(MainGame.uang)
	var lengkap := true
	for crop in resep["bahan"].keys():
		if _di_nampan(crop) < int(resep["bahan"][crop]):
			lengkap = false
	serahkan_btn.disabled = menunggu or not lengkap
	kosong_btn.disabled = menunggu
	lewati_btn.disabled = menunggu

func _pesan(teks: String, baik: bool): # Menampilkan pesan status dengan warna hijau (sukses) atau merah (peringatan).
	pesan_label.text = teks
	pesan_label.add_theme_color_override("font_color", Color(0.15, 0.4, 0.15) if baik else Color(0.65, 0.2, 0.1))

# ---------- melayani ----------
func _serahkan(): # Validasi kelengkapan nampan, mengurangi stok, menambah uang (+bonus skill), menyimpan, lalu memanggil pelanggan baru.
	if menunggu or resep.is_empty():
		return
	for crop in resep["bahan"].keys():
		if _di_nampan(crop) < int(resep["bahan"][crop]):
			Suara.sfx("belum")
			return
	Suara.sfx("serahkan", 0.0, 1.0, false)
	Suara.duck(1.6, -6.0)
	menunggu = true
	for crop in resep["bahan"].keys():
		MainGame.stok[crop] = _stok(crop) - int(resep["bahan"][crop])
	var bonus: int = skill_kebun.bonus_lapak(_total_uang()) if skill_kebun else 0
	var uang_didapat := _total_uang() + bonus
	MainGame.uang += uang_didapat
	MainGame.simpan()
	tray.clear()
	ucapan_label.text = "Terima kasih banyak! Ini bayarannya %s. Sampai jumpa lagi!" % MainGame.rupiah(uang_didapat)
	_pesan("Pesanan selesai! Kamu mendapat %s." % MainGame.rupiah(uang_didapat) + (" (bonus %s)" % MainGame.rupiah(bonus) if bonus > 0 else ""), true)
	uang_berubah.emit()
	_segarkan()
	await get_tree().create_timer(2.0).timeout
	if is_inside_tree():
		_pelanggan_baru()

func _lewati(): # Melewati pelanggan aktif dengan jeda singkat lalu memanggil pelanggan baru.
	if menunggu or resep.is_empty():
		return
	Suara.sfx("skip", 0.0, 1.0, false)
	menunggu = true
	ucapan_label.text = "Baiklah, mungkin lain kali ya. Sampai jumpa!"
	_pesan("", true)
	_perbarui_status()
	await get_tree().create_timer(1.0).timeout
	if is_inside_tree():
		_pelanggan_baru()
