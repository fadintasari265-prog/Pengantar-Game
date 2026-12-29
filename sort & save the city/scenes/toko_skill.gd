extends Control # Controller UI toko skill: menghubungkan tombol/kartu, menampilkan saldo uang, menyegarkan status skill, dan memberi notifikasi pembelian.

signal skill_berubah # Dipancarkan setelah transaksi skill agar scene induk memperbarui efek/HUD skill.
signal ditutup # Dipancarkan saat panel toko skill ditutup.

func _ready(): # Menghubungkan tombol Tutup dan sinyal `dibeli` dari tiap kartu di dalam `%Daftar`.
	%Tutup.pressed.connect(tutup)
	for kartu in %Daftar.get_children():
		kartu.dibeli.connect(_setelah_beli)

func buka(): # Mengisi pesan sumber uang, menyegarkan uang & semua kartu skill, lalu menampilkan panel.
	%Pesan.text = "Uang didapat dari menjual hasil panen di Lapak Pasar."
	_segarkan()
	show()

func tutup(): # Menyembunyikan panel toko skill dan memancarkan sinyal `ditutup`.
	hide()
	ditutup.emit()

func _segarkan(): # Memperbarui label uang dari `MainGame` dan meminta tiap kartu memperbarui level, harga, serta status tombolnya.
	%Uang.text = "Uang: " + MainGame.rupiah(MainGame.uang)
	for kartu in %Daftar.get_children():
		kartu.segarkan()

func _setelah_beli(berhasil: bool): # Menampilkan pesan sukses/gagal beli, menyegarkan tampilan, lalu memberi tahu scene induk lewat `skill_berubah`.
	%Pesan.text = "Skill berhasil ditingkatkan!" if berhasil else "Uangmu belum cukup."
	_segarkan()
	skill_berubah.emit()
