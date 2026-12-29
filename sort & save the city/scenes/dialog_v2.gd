extends Control 

const TARGET_SCENE := "res://scenes/KebunV2.tscn" 

@onready var background: TextureRect = get_node_or_null("Background") 
@onready var mimo_sprite: TextureRect = get_node_or_null("MimoCharacter") 
@onready var player_sprite: TextureRect = get_node_or_null("PlayerCharacter") 
@onready var speaker_label: Label = get_node_or_null("DialogueBox/VBox/SpeakerLabel") 
@onready var dialogue_label: Label = get_node_or_null("DialogueBox/VBox/DialogueLabel") 
@onready var next_button: Button = get_node_or_null("DialogueBox/VBox/NextButton") 

const IMG_BG_BERSIH := preload("res://assets/backgrounds/bg_bersih.jpg") 
const IMG_MIMO_NORMAL := preload("res://assets/maskot/normal.png") 
const IMG_MIMO_SEMANGAT := preload("res://assets/maskot/semangat.png")
const IMG_MIMO_SENYUM := preload("res://assets/maskot/senyum.png") 
const IMG_PLAYER_NORMAL := preload("res://assets/player/PlayerNormal.png")
const IMG_PLAYER_SEMANGAT := preload("res://assets/player/PlayerSemangat.png")
const IMG_PLAYER_SENYUM := preload("res://assets/player/PlayerSenyum.png")

var story_data: Array[Dictionary] = [ 
	{
		"speaker": "Narasi", 
		"text": "Hore! Berkat kerja keras sang pedagang dan Mimo, Kota Ceria kini bersih dan segar. Jalanannya rapi dan udaranya harum!", 
		"image": null, "show_mimo": false, "show_player": false 
	},
	{
		"speaker": "Mimo",
		"text": "Lihat, lihat! Kota kita sudah bersih! Kamu hebat sekali!", 
		"image": IMG_MIMO_SEMANGAT, "show_mimo": true, "show_player": false 
	},
	{
		"speaker": "Pemain", 
		"text": "Ini karena kita bekerja sama, Mimo! Poinku sudah {skor}, lho!",
		"image": IMG_PLAYER_SENYUM, "show_mimo": false, "show_player": true
	},
	{
		"speaker": "Mimo", 
		"text": "Sekarang orang-orang pasti senang datang ke pasar lagi!", 
		"image": IMG_MIMO_SENYUM, "show_mimo": true, "show_player": false 
	},
	{
		"speaker": "Narasi", 
		"text": "Satu per satu penduduk keluar rumah. Pasar yang tadinya sepi kembali ramai oleh tawa dan senyum para pembeli.", 
		"image": null, "show_mimo": false, "show_player": false 
	},
	{
		"speaker": "Pemain", 
		"text": "Saatnya aku membuka toko! Terima kasih sudah membantuku, Mimo!",
		"image": IMG_PLAYER_SEMANGAT, "show_mimo": false, "show_player": true 
	},
	{
		"speaker": "Mimo", 
		"text": "Sama-sama! Tapi jangan lupa, menjaga kota tetap bersih adalah tugas kita semua.", 
		"image": IMG_MIMO_NORMAL, "show_mimo": true, "show_player": false
	},
	{
		"speaker": "Pemain", 
		"text": "Siap! Mulai sekarang aku akan selalu membuang sampah pada tempatnya!",
		"image": IMG_PLAYER_NORMAL, "show_mimo": false, "show_player": true 
	},
	{
		"speaker": "Mimo", 
		"text": "Hore! Tanah di kota kita sekarang bersih dan subur. Yuk, kita menanam sayur dan buah untuk tokomu!", 
		"image": IMG_MIMO_SEMANGAT, "show_mimo": true, "show_player": false 
	},
	{
		"speaker": "Pemain", 
		"text": "Asyik! Ayo kita menanam!", 
		"image": IMG_PLAYER_SEMANGAT, "show_mimo": false, "show_player": true 
	}
]

var current_index: int = 0 # Indeks dialog yang sedang tampil.
var _is_transitioning: bool = false # Penjaga agar transisi scene tidak terpicu ganda.

func _ready() -> void: 
	get_tree().paused = false
	_is_transitioning = false # Mereset status transisi saat scene dimuat.

	if typeof(Suara) != TYPE_NIL and Suara.has_method("musik"): # Cek autoload Suara sebelum musik.
		Suara.musik("dialog2") 

	if background: 
		background.texture = IMG_BG_BERSIH 

	if next_button == null: 
		next_button = _cari_tombol_lanjut(self) # Mencari tombol lanjut secara otomatis.

	if next_button: 
		next_button.disabled = false # Mengaktifkan tombol.
		next_button.process_mode = Node.PROCESS_MODE_ALWAYS # Tetap responsif meski tree dijeda.
		_putus_koneksi_pressed(next_button) # Membersihkan agar tidak terpanggil dua kali.
		next_button.pressed.connect(_on_next_pressed) # Menghubungkan klik ke handler dialog.
		next_button.grab_focus() # Memberi fokus awal untuk navigasi keyboard.

	load_story_line(current_index) # Menampilkan baris dialog pertama.

func _cari_tombol_lanjut(root: Node) -> Button: 
	if root == null: # Pengaman node kosong.
		return null
	if root is Button: # Mengecek apakah node saat ini adalah Button.
		var b := root as Button # Cast ke tipe Button.
		var teks := b.text.to_lower() 
		var nama := b.name.to_lower()
		if "lanjut" in teks or "menanam" in teks or "next" in nama: # Cocokkan tombol lanjut.
			return b
	for child in root.get_children(): # Telusuri anak-anak node secara rekursif.
		var found := _cari_tombol_lanjut(child) # Cari di subtree anak.
		if found != null: # Kembalikan jika ketemu.
			return found
	return null # Tidak ada tombol yang cocok.

func _putus_koneksi_pressed(btn: Button) -> void: # Memutus koneksi pressed lama agar tidak dobel.
	if btn == null: # Pengaman tombol null.
		return
	for conn in btn.pressed.get_connections(): 
		btn.pressed.disconnect(conn["callable"]) 

func load_story_line(index: int) -> void: 
	if story_data.is_empty(): # Lewati jika daftar dialog kosong.
		return
	current_index = clampi(index, 0, story_data.size() - 1) # Membatasi agar tetap dalam rentang.
	var data: Dictionary = story_data[current_index] # Mengambil dictionary baris aktif.

	if speaker_label: # Memperbarui label nama & warna pembicara.
		var speaker := String(data.get("speaker", "")) # Mengambil nama pembicara.
		speaker_label.text = speaker # Menampilkan nama pembicara.
		match speaker: # Menyesuaikan warna teks per tokoh.
			"Mimo":
				speaker_label.add_theme_color_override("font_color", Color(0.1, 0.6, 0.25)) 
			"Pemain":
				speaker_label.add_theme_color_override("font_color", Color(0.15, 0.4, 0.85)) 
			_:
				speaker_label.add_theme_color_override("font_color", Color(0.45, 0.45, 0.45))

	var skor_val: int = 0 # Nilai default skor bila MainGame tidak tersedia.
	if typeof(MainGame) != TYPE_NIL and "score" in MainGame: # Mengambil skor V1 dari MainGame.
		skor_val = int(MainGame.score) # Konversi ke integer.

	if dialogue_label: # Menampilkan teks dialog yang sudah mengganti {skor}.
		dialogue_label.text = String(data.get("text", "")).replace("{skor}", str(skor_val))

	var show_mimo := bool(data.get("show_mimo", false)) # Status tampil sprite Mimo.
	if mimo_sprite: # Mengatur visibilitas dan tekstur Mimo.
		mimo_sprite.visible = show_mimo
		if show_mimo:
			mimo_sprite.texture = data.get("image")

	var show_player := bool(data.get("show_player", false)) # Status tampil sprite Pemain.
	if player_sprite: # Mengatur visibilitas dan tekstur Pemain.
		player_sprite.visible = show_player
		if show_player:
			player_sprite.texture = data.get("image")

	if next_button: # Mengubah label tombol pada baris terakhir.
		next_button.text = "Ayo Menanam >" if current_index == story_data.size() - 1 else "Lanjut >"

func _siapkan_data_awal_kebun() -> void: 
	if typeof(MainGame) == TYPE_NIL: # Peringatan jika MainGame tidak ditemukan.
		push_warning("[DialogV2] Autoload MainGame tidak terdeteksi.")
		return

	if "dari_kebun" in MainGame: # Menandai bahwa pemain sudah memasuki alur kebun V2.
		MainGame.dari_kebun = true
	if "game_over" in MainGame: # Membersihkan status kalah dari sesi sebelumnya.
		MainGame.game_over = false
	if "game_won" in MainGame: # Membersihkan status menang dari sesi sebelumnya.
		MainGame.game_won = false

	var sudah_diberi := false # Cek apakah benih awal sudah pernah dibagikan.
	if "starter_diberi" in MainGame:
		sudah_diberi = bool(MainGame.starter_diberi)

	if not sudah_diberi and "seeds" in MainGame and MainGame.seeds is Dictionary: # Menambah sekali.
		var starter := { # Paket benih awal untuk mulai menanam di V2.
			"kangkung": 5,
			"jagung": 5,
			"kaktus": 5,
			"kurma": 5,
		}
		for id in starter.keys(): # Menambahkan jumlah tiap benih ke inventori seeds.
			MainGame.seeds[id] = int(MainGame.seeds.get(id, 0)) + int(starter[id])
		if "starter_diberi" in MainGame: # Mengunci agar tidak dobel saat kembali ke dialog.
			MainGame.starter_diberi = true

	if MainGame.has_method("simpan"): # Menyimpan perubahan state ke penyimpanan.
		MainGame.simpan()
	if MainGame.has_signal("economy_changed"): # menginfo UI/sistem lain bahwa stok/ekonomi berubah.
		MainGame.economy_changed.emit()

func _on_next_pressed() -> void: 
	if _is_transitioning: # Cegah eksekusi ganda saat proses pindah scene berjalan.
		return

	if current_index + 1 < story_data.size(): # Masih ada baris dialog berikutnya.
		load_story_line(current_index + 1) # Lanjut ke baris berikutnya.
		return

	_is_transitioning = true # Mengunci transisi scene.
	if next_button: # Menonaktifkan tombol selama pindah scene.
		next_button.disabled = true

	get_tree().paused = false # Pastikan tidak dalam keadaan pause.
	_siapkan_data_awal_kebun() 

	if not ResourceLoader.exists(TARGET_SCENE): # Validasi keberadaan scene tujuan di proyek.
		_is_transitioning = false
		if next_button:
			next_button.disabled = false
		push_error("[DialogV2] Scene %s tidak ditemukan di FileSystem." % TARGET_SCENE)
		return

	var err := get_tree().change_scene_to_file(TARGET_SCENE) # Memulai ke KebunV2.tscn.
	if err != OK: # pengaman jika gagal berpindah scene.
		_is_transitioning = false
		if next_button:
			next_button.disabled = false
		push_error("[DialogV2] Gagal membuka %s (kode error: %d)" % [TARGET_SCENE, err])
