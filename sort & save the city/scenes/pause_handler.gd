extends Node
# Mewarisi Node biasa (bukan Node2D/Control) karena node ini hanya bertugas sebagai pengontrol logika jeda (pause) global.

# Node ini berjalan terus (process_mode = Always) agar bisa menangkap ESC saat game dijeda.
func _unhandled_input(event):
	# Dipanggil otomatis untuk input yang belum ditangani node UI/kontrol di atasnya.
	if event.is_action_pressed("ui_cancel"):
		# Mengecek apakah tombol batal/ESC ditekan (bukan dilepas atau di-hold berulang).
		var main = get_tree().get_first_node_in_group("main_scene")
		# Mengambil node scene utama yang didaftarkan ke grup "main_scene" (di proyek ini, Main_V1).
		if main and main.has_method("toggle_pause"):
			# Memastikan node ditemukan dan memiliki fungsi toggle_pause() agar tidak error.
			main.toggle_pause()
			# Membalik status pause (sedang jalan -> jeda, atau sedang jeda -> lanjut).
			get_viewport().set_input_as_handled()
			# Menandai event ESC sudah selesai diproses agar tidak bocor ke node lain.
