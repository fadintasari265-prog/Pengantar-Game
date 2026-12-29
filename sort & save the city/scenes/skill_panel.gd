extends Control 

signal uang_berubah # Dipancarkan setelah transaksi skill berhasil mengubah saldo uang pemain.
signal ditutup # Dipancarkan saat panel skill ditutup.

var cari_kata: String = "" # Kata kunci pencarian (lowercase, tanpa spasi berlebih) untuk menyaring kartu skill.

@onready var uang_label: Label = %UangLabel # Label penampil saldo uang pemain saat ini.
@onready var pesan_label: Label = %PesanLabel # Label umpan balik sukses atau gagal saat membeli/meningkatkan skill.
@onready var daftar: VBoxContainer = %Daftar # Kontainer kartu skill dan pesan kosong.
@onready var cari_input: LineEdit = %CariInput # Kolom input pencarian skill.

# Teks tiap skill ada di data/skill.tres
var SKILL: Array = preload("res://data/skill.tres").skill # Daftar definisi skill (kunci, nama, tempat, deskripsi per level).


func buka(): # Mereset pesan & pencarian, menyegarkan daftar kartu, lalu menampilkan panel skill.
	pesan_label.text = ""
	cari_input.text = ""
	cari_kata = ""
	_isi()
	visible = true

func _cari_skill(teks: String): # Memperbarui kata kunci pencarian dan memfilter ulang tampilan kartu skill.
	cari_kata = teks.strip_edges().to_lower()
	_isi()

func _unhandled_input(event): # Menutup panel saat tombol cancel/ESC ditekan dan menandai input sudah ditangani.
	if visible and event.is_action_pressed("ui_cancel"):
		tutup_panel()
		get_viewport().set_input_as_handled()

func tutup_panel(): # Menyembunyikan panel skill dan memancarkan sinyal ditutup.
	visible = false
	ditutup.emit()

# Kartu skill sudah ada di PanelSkill.tscn (Kartu_sorot, Kartu_siram, Kartu_kompos)
func _isi(): # Menyegarkan saldo uang, hasil cari, info level/deskripsi, serta status tombol beli tiap kartu.
	uang_label.text = "Uang: " + MainGame.rupiah(MainGame.uang)
	var ada := false
	for sk in SKILL:
		var key: String = sk["kunci"]
		var kartu: Control = daftar.get_node("Kartu_" + key)
		var semua := ("%s %s %s %s" % [sk["nama"], key, sk["tempat"], " ".join(PackedStringArray(sk["level"]))]).to_lower()
		kartu.visible = cari_kata == "" or semua.contains(cari_kata)
		ada = ada or kartu.visible
		var lv: int = MainGame.level_skill(key)
		var teks: Node = kartu.get_node("Isi/Teks")
		teks.get_node("Nama").text = "%s   (Level %d / %d)" % [sk["nama"], lv, MainGame.SKILL_MAX]
		teks.get_node("Sekarang").text = ("Sekarang: " + str(sk["level"][lv - 1])) if lv > 0 else "Belum dimiliki."
		teks.get_node("Berikutnya").text = ("Berikutnya: " + str(sk["level"][lv])) if lv < MainGame.SKILL_MAX else "Level maksimal!"
		var beli: Button = kartu.get_node("Isi/Beli")
		var harga: int = MainGame.harga_skill(key)
		beli.text = "Maksimal" if harga < 0 else ("Beli" if lv == 0 else "Tingkatkan") + "\n" + MainGame.rupiah(harga)
		beli.disabled = harga < 0 or MainGame.uang < harga
	daftar.get_node("Kosong").visible = not ada


func _beli(key: String): # Memproses pembelian/upgrade skill lewat MainGame, memutar SFX, memberi pesan, emit sinyal, lalu menyegarkan UI.
	if MainGame.beli_skill(key):
		Suara.sfx("skill_beli", 0.0, 1.0, false)
		pesan_label.add_theme_color_override("font_color", Color(0.15, 0.45, 0.15))
		pesan_label.text = "Skill berhasil ditingkatkan!"
		uang_berubah.emit()
	else:
		Suara.sfx("gagal_beli")
		pesan_label.add_theme_color_override("font_color", Color(0.65, 0.2, 0.1))
		pesan_label.text = "Uangmu belum cukup. Jual masakan ke pelanggan di Lapak Pasar!"
	_isi()
