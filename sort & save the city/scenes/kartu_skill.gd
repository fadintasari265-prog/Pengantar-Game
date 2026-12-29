extends PanelContainer # Komponen kartu UI untuk satu item skill di toko (TokoSkill.tscn).

# Satu kartu skill. Isi teksnya lewat Inspector (lihat TokoSkill.tscn).

signal dibeli(berhasil: bool) # Dipancarkan setelah percobaan beli/upgrade skill selesai.

@export var kunci: String = "sorot" # nama skill di MainGame.SKILL_HARGA # ID kunci skill untuk akses data & transaksi di MainGame.
@export var nama: String = "Sorot Sampah" # Label judul skill yang tampil di kartu.
@export var ikon: Texture2D # Gambar ikon skill yang dimuat ke kartu.
@export var keterangan: PackedStringArray # isi untuk level 1, 2, 3 # Deskripsi efek per level skill.

func _ready(): # Mengisi ikon/nama awal, menghubungkan tombol beli, dan menyegarkan tampilan kartu.
	$Isi/Ikon.texture = ikon
	$Isi/Nama.text = nama
	$Isi/Beli.pressed.connect(_beli)
	segarkan()

func segarkan(): # Memperbarui indikator level, deskripsi, status tombol, dan label harga/maksimal.
	var lv: int = MainGame.level_skill(kunci)
	var harga: int = MainGame.harga_skill(kunci) # -1 berarti sudah maksimal
	$Isi/Level.text = "● ".repeat(lv) + "○ ".repeat(MainGame.SKILL_MAX - lv)
	$Isi/Keterangan.text = keterangan[mini(lv, keterangan.size() - 1)]
	$Isi/Beli.disabled = harga < 0 or MainGame.uang < harga
	if harga < 0:
		$Isi/Beli.text = "Sudah Maksimal"
	else:
		$Isi/Beli.text = ("Beli" if lv == 0 else "Tingkatkan") + "\n" + MainGame.rupiah(harga)

func _beli(): # Memproses pembelian/upgrade skill, memutar SFX sesuai hasil, dan memancarkan sinyal dibeli.
	var berhasil: bool = MainGame.beli_skill(kunci)
	Suara.sfx("skill_beli" if berhasil else "gagal_beli")
	dibeli.emit(berhasil)
