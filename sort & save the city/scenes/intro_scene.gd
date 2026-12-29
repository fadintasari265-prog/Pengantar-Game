extends Control

@onready var background_sprite = $Background
@onready var mimo_sprite = $MimoCharacter
@onready var player_sprite = $PlayerCharacter
@onready var speaker_label = $DialogueBox/VBox/SpeakerLabel
@onready var dialogue_label = $DialogueBox/VBox/DialogueLabel
@onready var next_button = $DialogueBox/VBox/NextButton

@onready var dialogue_box = $DialogueBox
@onready var info_panel = $InfoPanel

# Mendukung TextureRect bernama GameTitleTexture (atau fallback ke GameTitleLabel jika ada)
@onready var game_title = get_node_or_null("GameTitleTexture") if has_node("GameTitleTexture") else get_node_or_null("GameTitleLabel")

# Jalur path ScrollContainer dan Tombol di dalam InfoPanel
@onready var scroll_container = $InfoPanel/ScrollContainer
@onready var lanjut_button = $InfoPanel/ScrollContainer/VBoxContainer/LanjutButton

var img_bg_kotor = preload("res://assets/backgrounds/bg_kotor.jpg")
# khusus menampung aset gambar
var img_judul_game: Texture2D = null

var img_mimo_normal = preload("res://assets/maskot/normal.png")
var img_mimo_semangat = preload("res://assets/maskot/semangat.png")
var img_mimo_terkejut = preload("res://assets/maskot/terkejut.png")
var img_mimo_sedih = preload("res://assets/maskot/sedih.png")
var img_mimo_senyum = preload("res://assets/maskot/senyum.png")

var img_player_normal = preload("res://assets/player/PlayerNormal.png")
var img_player_semangat = preload("res://assets/player/PlayerSemangat.png")
var img_player_terkejut = preload("res://assets/player/PlayerTerkejut.png")
var img_player_sedih = preload("res://assets/player/PlayerSedih.png")
var img_player_senyum = preload("res://assets/player/PlayerSenyum.png")

var story_data = [
	{
		"speaker": "Narasi",
		"text": "Seorang pemuda baik hati tiba di Kota Ceria. Impiannya sederhana: menanam sayur dan buah, lalu menjualnya di pasar kota!",
		"image": null,
		"show_mimo": false,
		"show_player": false
	},
	{
		"speaker": "Narasi",
		"text": "Tapi, wah! Kota ini kotor sekali. Botol plastik berserakan, kertas beterbangan, dan sisa makanan menumpuk di mana-mana.",
		"image": null,
		"show_mimo": false,
		"show_player": false
	},
	{
		"speaker": "Narasi",
		"text": "Pasar yang dulu ramai kini sepi. Tidak ada yang mau berbelanja di tempat sekotor ini.",
		"image": null,
		"show_mimo": false,
		"show_player": false
	},
	{
		"speaker": "Mimo",
		"text": "Halo, halo! Kamu orang baru, ya? Aku Mimo, penjaga Kota Ceria!",
		"image": img_mimo_normal,
		"show_mimo": true,
		"show_player": false
	},
	{
		"speaker": "Pemain",
		"text": "Halo, Mimo! Aku datang untuk menanam sayur dan buah. Hasilnya mau kujual di pasar.",
		"image": img_player_normal,
		"show_mimo": false,
		"show_player": true
	},
	{
		"speaker": "Pemain",
		"text": "Tapi kenapa kota ini kotor sekali?",
		"image": img_player_terkejut,
		"show_mimo": false,
		"show_player": true
	},
	{
		"speaker": "Mimo",
		"text": "Dulu orang-orang membuang sampah sembarangan dan mencampur semuanya jadi satu.",
		"image": img_mimo_sedih,
		"show_mimo": true,
		"show_player": false
	},
	{
		"speaker": "Mimo",
		"text": "Plastik tidak bisa membusuk, sisa makanan jadi bau, dan air hujan menyeret semuanya ke tanah dan sungai.",
		"image": img_mimo_sedih,
		"show_mimo": true,
		"show_player": false
	},
	{
		"speaker": "Mimo",
		"text": "Sekarang tanahnya penuh sampah, jadi tanaman tidak bisa tumbuh sehat. Pasar pun kehabisan sayur segar.",
		"image": img_mimo_normal,
		"show_mimo": true,
		"show_player": false
	},
	{
		"speaker": "Pemain",
		"text": "Waduh... kalau begitu aku tidak bisa menanam apa-apa.",
		"image": img_player_sedih,
		"show_mimo": false,
		"show_player": true
	},
	{
		"speaker": "Pemain",
		"text": "Aku hanya ingin menanam dan berjualan di pasar. Aku tidak ingin jadi wali kota, hehe.",
		"image": img_player_normal,
		"show_mimo": false,
		"show_player": true
	},
	{
		"speaker": "Mimo",
		"text": "Tenang! Kamu cukup membantuku memilah sampah dulu. Setelah tanahnya bersih, kamu boleh menanam sepuasnya!",
		"image": img_mimo_senyum,
		"show_mimo": true,
		"show_player": false
	},
	{
		"speaker": "Pemain",
		"text": "Siap! Kalau itu syaratnya supaya aku bisa berjualan di pasar, aku mau!",
		"image": img_player_semangat,
		"show_mimo": false,
		"show_player": true
	},
	{
		"speaker": "Narasi",
		"text": "Mimo mengajarkan bahwa sampah harus dibuang ke tong yang cocok dengan jenisnya.",
		"image": null,
		"show_mimo": false,
		"show_player": false
	},
	{
		"speaker": "Mimo",
		"text": "Ingat ya, setiap sampah punya rumahnya sendiri!",
		"image": img_mimo_semangat,
		"show_mimo": true,
		"show_player": false
	},
	{
		"speaker": "Pemain",
		"text": "Kalau aku memilah dengan benar, apa yang kudapat?",
		"image": img_player_normal,
		"show_mimo": false,
		"show_player": true
	},
	{
		"speaker": "Mimo",
		"text": "Kamu dapat 10 poin untuk setiap sampah yang masuk ke tong yang benar. Poinnya bisa dipakai membeli benih nanti!",
		"image": img_mimo_senyum,
		"show_mimo": true,
		"show_player": false
	},
	{
		"speaker": "Mimo",
		"text": "Tapi hati-hati! Kalau salah tong, satu hati akan hilang. Kamu punya 3 hati.",
		"image": img_mimo_normal,
		"show_mimo": true,
		"show_player": false
	},
	{
		"speaker": "Pemain",
		"text": "Aku sudah tidak sabar menanam! Ayo mulai!",
		"image": img_player_semangat,
		"show_mimo": false,
		"show_player": true
	},
	{
		"speaker": "Mimo",
		"text": "Hore! Ayo bersihkan tanah Kota Ceria supaya pasar ramai lagi!",
		"image": img_mimo_semangat,
		"show_mimo": true,
		"show_player": false
	}
]

var current_index = 0 #melacak posisi baris dialog yang sedang aktif

func _ready():
	Suara.musik("dialog1") 
	if background_sprite:
		background_sprite.texture = img_bg_kotor
		
	if info_panel:
		info_panel.visible = false
		
	_setup_game_title() # Menyiapkan tampilan
	_update_game_title_visibility(true) # Menampilkan layar
		
	if lanjut_button:
		# Tombol berada di dalam kontainer, awalnya dikunci dan transparan
		lanjut_button.disabled = true
		lanjut_button.modulate.a = 0.0
		if not lanjut_button.is_connected("pressed", _on_lanjut_pressed):
			lanjut_button.pressed.connect(_on_lanjut_pressed)
		
	if scroll_container:
		var v_scroll = scroll_container.get_v_scroll_bar()
		v_scroll.value_changed.connect(_on_scroll_value_changed)
		v_scroll.changed.connect(_on_scroll_value_changed.bind(v_scroll.value))
		
	load_story_line(current_index)
	next_button.pressed.connect(_on_next_pressed)
	next_button.grab_focus() # Enter / Spasi juga bisa untuk lanjut

func _setup_game_title(): # Menyiapkan tampilan gambar judul game tersedia.
	if not game_title: # Menghentikan fungsi lebih awal jika referensi node judul belum terisi.
		return
	if game_title is TextureRect and img_judul_game != null: # Memastikan node bertipe TextureRect.
		game_title.texture = img_judul_game # Memasang gambar judul ke komponen TextureRect.
		game_title.expand_mode = TextureRect.EXPAND_IGNORE_SIZE # Gambar mengikuti ukuran kontrol.
		game_title.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED # Menjaga rasio asli.

func _update_game_title_visibility(show_title: bool): # Menampilkan dan menempatkan judul
	if not game_title:
		return
	game_title.visible = show_title # Menampilkan atau menyembunyikan judul.
	if show_title and game_title is Control: # Mengatur layout.
		game_title.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT) # Mengunci kiri atas.
		if game_title.size.x <= 1.0 or game_title.size.y <= 1.0: # Mengecek ukuran judul masih nol .
			game_title.size = Vector2(360.0, 110.0) #ukuran cadangan perhitungan tengah tak meleset.
		await get_tree().process_frame # Menunggu satu frame supaya layout/ukuran UI sempat diperbarui engine.
		if not is_instance_valid(game_title) or not game_title.visible: # Guard agar tidak crash jika node hilang atau disembunyikan saat jeda frame.
			return
		var lebar_judul = game_title.size.x # Mengambil lebar aktual judul setelah frame diproses.
		var lebar_layar = get_viewport_rect().size.x # Mengambil lebar viewport/layar aktif.
		if lebar_layar <= 1.0: # Fallback jika ukuran viewport belum terbaca valid.
			lebar_layar = 1152.0 # Menggunakan lebar desain default (1152 px).
		game_title.position = Vector2((lebar_layar - lebar_judul) / 2.0, 16.0) # Menempatkan judul di tengah horizontal dengan jarak 16 px dari atas.

# Mengambil dialog sesuai index
func load_story_line(index: int):
	var current_data = story_data[index]
	dialogue_label.text = current_data["text"]
	var speaker = current_data["speaker"]

	# Nama pembicara tampil di atas teks dengan warna berbeda
	speaker_label.text = speaker
	if speaker == "Mimo":
		speaker_label.add_theme_color_override("font_color", Color(0.1, 0.6, 0.25))
	elif speaker == "Pemain":
		speaker_label.add_theme_color_override("font_color", Color(0.15, 0.4, 0.85))
	else:
		speaker_label.add_theme_color_override("font_color", Color(0.45, 0.45, 0.45))

	mimo_sprite.visible = current_data["show_mimo"]
	if current_data["show_mimo"]:
		mimo_sprite.texture = current_data["image"]

	player_sprite.visible = current_data["show_player"]
	if current_data["show_player"]:
		player_sprite.texture = current_data["image"]

func _on_next_pressed(): 
	current_index += 1 # Menggeser ke baris dialog berikutnya.
	if current_index < story_data.size(): # Mengecek apakah masih ada dialog yang belum tampil.
		load_story_line(current_index) # Menampilkan teks dan data dialog sesuai indeks baru.
	else: # Dijalankan ketika seluruh baris cerita sudah selesai dibaca.
		if dialogue_box: # Memastikan node kotak dialog ada sebelum disembunyikan.
			dialogue_box.visible = false # Menyembunyikan kotak dialog agar layar lebih bersih.
		_update_game_title_visibility(false) 
		mimo_sprite.visible = false 
		player_sprite.visible = false 

		if info_panel: 
			info_panel.visible = true # Menampilkan panel petunjuk setelah dialog selesai.
			Suara.sfx("page") 
			check_if_bottom_reached() # Mengecek status scroll panel.

# dipanggil otomatis setiap kali posisi scrollbar berubah
func _on_scroll_value_changed(_value: float):
	check_if_bottom_reached()

func check_if_bottom_reached():
	if not scroll_container or not lanjut_button: # belum ada, langsung berhenti agar tidak error.
		return
		
	var v_scroll = scroll_container.get_v_scroll_bar()
	var max_scroll = v_scroll.max_value - v_scroll.page
	
	# Jika kontennya pas atau tidak memerlukan scroll
	if max_scroll <= 1.0: # Cek jarak gulir maksimum
		lanjut_button.disabled = false # Buka kunci tombol Lanjut agar bisa diklik.
		lanjut_button.modulate.a = 1.0 # Mengubah transparan menjadi jelas
		return
		
	# Jika pemain menggulir sampai ke batas paling bawah
	if v_scroll.value >= max_scroll - 5.0:
		lanjut_button.disabled = false
		lanjut_button.modulate.a = 1.0 # Muncul jelas dan bisa diklik
	else:
		# Jika pemain menggulir kembali ke atas, tombol dikunci & disembunyikan
		lanjut_button.disabled = true
		lanjut_button.modulate.a = 0.0

func _on_lanjut_pressed():
	# Berpindah ke scene permainan utama (Main_V1.tscn)
	var err = get_tree().change_scene_to_file("res://scenes/Main_V1.tscn")
	if err != OK:
		print("Gagal berpindah ke scene permainan! Periksa kembali path file-mu.")
