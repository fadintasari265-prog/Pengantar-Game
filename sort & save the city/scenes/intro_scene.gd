extends Control

@onready var background_sprite = $Background
@onready var mimo_sprite = $MimoCharacter
@onready var player_sprite = $PlayerCharacter
@onready var speaker_label = $DialogueBox/SpeakerLabel
@onready var mimo_name_label = $MimoNameLabel
@onready var player_name_label = $PlayerNameLabel
@onready var dialogue_label = $DialogueBox/DialogueLabel
@onready var next_button = $DialogueBox/NextButton

@onready var dialogue_box = $DialogueBox
@onready var info_panel = $InfoPanel

# Mendukung TextureRect bernama GameTitleTexture (atau fallback ke GameTitleLabel jika ada)
@onready var game_title = get_node_or_null("GameTitleTexture") if has_node("GameTitleTexture") else get_node_or_null("GameTitleLabel")

# Jalur path ScrollContainer dan Tombol di dalam InfoPanel
@onready var scroll_container = $InfoPanel/ScrollContainer
@onready var lanjut_button = $InfoPanel/ScrollContainer/VBoxContainer/LanjutButton

var img_bg_kotor = preload("res://assets/backgrounds/bg_kotor.jpg")
# Isi path gambar judul jika ingin di-load lewat kode, atau biarkan null jika sudah diisi di Inspector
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
		"text": "Pada suatu hari, seorang pedagang datang ke sebuah kota bernama Kota Ceria. Ia memiliki impian untuk membuka usaha kecil dengan menjual bahan yang dia tanam sendiri kepada penduduk kota.",
		"image": null,
		"show_mimo": false,
		"show_player": false
	},
	{
		"speaker": "Narasi",
		"text": "Namun, saat tiba di sana, ia terkejut melihat kondisi kota yang sangat kotor. Sampah plastik berserakan di jalan, kertas beterbangan, dan sisa makanan menumpuk di sudut-sudut kota.",
		"image": null,
		"show_mimo": false,
		"show_player": false
	},
	{
		"speaker": "Narasi",
		"text": "Akibatnya, banyak penduduk enggan keluar rumah dan kawasan pasar menjadi sepi. Meskipun begitu, pedagang tersebut tidak ingin menyerah pada mimpinya.",
		"image": null,
		"show_mimo": false,
		"show_player": false
	},
	{
		"speaker": "Mimo",
		"text": "Hai! Apakah kamu wali kota di sini?",
		"image": img_mimo_normal,
		"show_mimo": true,
		"show_player": false
	},
	{
		"speaker": "Pemain",
		"text": "Bukan!",
		"image": img_player_terkejut,
		"show_mimo": false,
		"show_player": true
	},
	{
		"speaker": "Pemain",
		"text": "Aku datang untuk membuka usaha dan berdagang di kota ini.",
		"image": img_player_semangat,
		"show_mimo": false,
		"show_player": true
	},
	{
		"speaker": "Pemain",
		"text": "memangnya aku kelihatan seperti wali kota?",
		"image": img_player_terkejut,
		"show_mimo": false,
		"show_player": true
	},
	{
		"speaker": "Mimo",
		"text": "Hehe, bukan kok!",
		"image": img_mimo_semangat,
		"show_mimo": true,
		"show_player": false
	},
	{
		"speaker": "Mimo",
		"text": "Tapi kamu tahu, kan, kalau kota ini sedang dalam masalah?",
		"image": img_mimo_terkejut,
		"show_mimo": true,
		"show_player": false
	},
	{
		"speaker": "Pemain",
		"text": "Masalah apa? Aku baru saja sampai.",
		"image": img_player_terkejut,
		"show_mimo": false,
		"show_player": true
	},
	{
		"speaker": "Mimo",
		"text": "Lihat sekelilingmu! Sampah ada di mana-mana. Banyak orang tidak nyaman berbelanja di sini.",
		"image": img_mimo_sedih,
		"show_mimo": true,
		"show_player": false
	},
	{
		"speaker": "Pemain",
		"text": "Wah, pantas saja pasar terlihat sepi. Kalau begini, bagaimana aku bisa memulai usahaku?",
		"image": img_player_sedih,
		"show_mimo": false,
		"show_player": true
	},
	{
		"speaker": "Mimo",
		"text": "Bagaimana kalau kita membersihkan kota ini bersama-sama? Kota yang bersih akan membuat orang lebih nyaman datang ke pasar!",
		"image": img_mimo_semangat,
		"show_mimo": true,
		"show_player": false
	},
	{
		"speaker": "Pemain",
		"text": "Ide bagus! Aku akan membantumu. Ayo, kita mulai dari mengumpulkan dan memilah sampah!",
		"image": img_player_senyum,
		"show_mimo": false,
		"show_player": true
	},
	{
		"speaker": "Narasi",
		"text": "Mimo kemudian menjelaskan bahwa sampah harus dimasukkan ke tong yang sesuai dengan jenisnya.",
		"image": null,
		"show_mimo": false,
		"show_player": false
	},
	{
		"speaker": "Mimo",
		"text": "Ingat, ya! Setiap sampah punya tempatnya sendiri.",
		"image": img_mimo_senyum,
		"show_mimo": true,
		"show_player": false
	},
	{
		"speaker": "Pemain",
		"text": "Kalau aku berhasil memilahnya dengan benar, apa yang akan kudapatkan?",
		"image": img_player_normal,
		"show_mimo": false,
		"show_player": true
	},
	{
		"speaker": "Mimo",
		"text": "Kamu mendapat 10 poin untuk setiap sampah yang berhasil dipilah dengan benar. Tapi hati-hati! Kalau salah memasukkannya, kamu akan kehilangan satu hati.",
		"image": img_mimo_senyum,
		"show_mimo": true,
		"show_player": false
	},
	{
		"speaker": "Pemain",
		"text": "Berapa hati yang kamu berikan padaku?",
		"image": img_player_normal,
		"show_mimo": false,
		"show_player": true
	},
	{
		"speaker": "Mimo",
		"text": "Aku hanya akan memberikan 3 hati padamu, jika kamu gagal menjaga ketiga hati itu maka kamu akan memulai semuanya dari awal, apakah kamu sanggup?",
		"image": img_mimo_terkejut,
		"show_mimo": true,
		"show_player": false
	},
	{
		"speaker": "Pemain",
		"text": "Tentu saja! Aku akan membersihkan kota ini sampai bersih agar bisa berdagang dengan nyaman!",
		"image": img_player_semangat,
		"show_mimo": false,
		"show_player": true
	},
	{
		"speaker": "Mimo",
		"text": "Semangat! Mari kita ubah Kota Ceria menjadi kota yang bersih dan ramai kembali!",
		"image": img_mimo_semangat,
		"show_mimo": true,
		"show_player": false
	}
]

var current_index = 0

func _ready():
	if background_sprite:
		background_sprite.texture = img_bg_kotor
		
	if info_panel:
		info_panel.visible = false
		
	_setup_game_title()
	_update_game_title_visibility(true)
		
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

func _setup_game_title():
	if not game_title:
		return
	if game_title is TextureRect and img_judul_game != null:
		game_title.texture = img_judul_game
		game_title.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		game_title.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED

func _update_game_title_visibility(show_title: bool):
	if not game_title:
		return
	game_title.visible = show_title
	if show_title and game_title is Control:
		game_title.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		if game_title.size.x <= 1.0 or game_title.size.y <= 1.0:
			game_title.size = Vector2(360.0, 110.0)
		await get_tree().process_frame
		if not is_instance_valid(game_title) or not game_title.visible:
			return
		var lebar_judul = game_title.size.x
		var lebar_layar = get_viewport_rect().size.x
		if lebar_layar <= 1.0:
			lebar_layar = 1152.0
		game_title.position = Vector2((lebar_layar - lebar_judul) / 2.0, 16.0)

func load_story_line(index: int):
	var current_data = story_data[index]
	dialogue_label.text = current_data["text"]
	var speaker = current_data["speaker"]
	
	if speaker == "Narasi":
		speaker_label.visible = true
		speaker_label.text = "Narasi"
		mimo_name_label.visible = false
		player_name_label.visible = false
	elif speaker == "Mimo":
		speaker_label.visible = false
		mimo_name_label.visible = true
		mimo_name_label.text = "Mimo"
		player_name_label.visible = false
	elif speaker == "Pemain":
		speaker_label.visible = false
		mimo_name_label.visible = false
		player_name_label.visible = true
		player_name_label.text = "Pemain"
	
	mimo_sprite.visible = current_data["show_mimo"]
	if current_data["show_mimo"]:
		mimo_sprite.texture = current_data["image"]
		
	player_sprite.visible = current_data["show_player"]
	if current_data["show_player"]:
		player_sprite.texture = current_data["image"]

func _on_next_pressed():
	current_index += 1
	if current_index < story_data.size():
		load_story_line(current_index)
	else:
		if dialogue_box:
			dialogue_box.visible = false
		_update_game_title_visibility(false)
		mimo_sprite.visible = false
		player_sprite.visible = false
		mimo_name_label.visible = false
		player_name_label.visible = false
		
		if info_panel:
			info_panel.visible = true
			check_if_bottom_reached()

func _on_scroll_value_changed(_value: float):
	check_if_bottom_reached()

func check_if_bottom_reached():
	if not scroll_container or not lanjut_button:
		return
		
	var v_scroll = scroll_container.get_v_scroll_bar()
	var max_scroll = v_scroll.max_value - v_scroll.page
	
	# Jika kontennya pas atau tidak memerlukan scroll
	if max_scroll <= 1.0:
		lanjut_button.disabled = false
		lanjut_button.modulate.a = 1.0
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
