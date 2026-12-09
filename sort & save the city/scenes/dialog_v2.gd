extends Control

# Dialog setelah Main_V1 (kota sudah bersih).
# {skor} akan diganti dengan total skor pemain.

const MENU_SCENE := "res://scenes/MainMenu.tscn"

@onready var background: TextureRect = $Background
@onready var mimo_sprite: TextureRect = $MimoCharacter
@onready var player_sprite: TextureRect = $PlayerCharacter
@onready var speaker_label: Label = $DialogueBox/VBox/SpeakerLabel
@onready var dialogue_label: Label = $DialogueBox/VBox/DialogueLabel
@onready var next_button: Button = $DialogueBox/VBox/NextButton

var img_bg_bersih = preload("res://assets/backgrounds/bg_bersih.jpg")

var img_mimo_normal = preload("res://assets/maskot/normal.png")
var img_mimo_semangat = preload("res://assets/maskot/semangat.png")
var img_mimo_senyum = preload("res://assets/maskot/senyum.png")

var img_player_normal = preload("res://assets/player/PlayerNormal.png")
var img_player_semangat = preload("res://assets/player/PlayerSemangat.png")
var img_player_senyum = preload("res://assets/player/PlayerSenyum.png")

var story_data = [
	{
		"speaker": "Narasi",
		"text": "Berkat kerja keras sang pedagang dan Mimo, Kota Ceria perlahan menjadi bersih. Jalanan kembali rapi dan udara terasa segar.",
		"image": null, "show_mimo": false, "show_player": false
	},
	{
		"speaker": "Mimo",
		"text": "Lihat! Kota kita sudah bersih! Kamu hebat sekali!",
		"image": img_mimo_semangat, "show_mimo": true, "show_player": false
	},
	{
		"speaker": "Pemain",
		"text": "Semua ini berkat kerja sama kita, Mimo. Total poinku sudah {skor}!",
		"image": img_player_senyum, "show_mimo": false, "show_player": true
	},
	{
		"speaker": "Mimo",
		"text": "Sekarang orang-orang pasti mau datang lagi ke pasar.",
		"image": img_mimo_senyum, "show_mimo": true, "show_player": false
	},
	{
		"speaker": "Narasi",
		"text": "Satu per satu penduduk keluar rumah. Pasar yang tadinya sepi kembali ramai oleh tawa dan para pembeli.",
		"image": null, "show_mimo": false, "show_player": false
	},
	{
		"speaker": "Pemain",
		"text": "Saatnya aku membuka daganganku! Terima kasih sudah membantuku, Mimo.",
		"image": img_player_semangat, "show_mimo": false, "show_player": true
	},
	{
		"speaker": "Mimo",
		"text": "Sama-sama! Tapi ingat, menjaga kota tetap bersih adalah tugas kita semua.",
		"image": img_mimo_normal, "show_mimo": true, "show_player": false
	},
	{
		"speaker": "Pemain",
		"text": "Betul. Mulai sekarang aku akan selalu membuang sampah pada tempatnya!",
		"image": img_player_normal, "show_mimo": false, "show_player": true
	},
	{
		"speaker": "Mimo",
		"text": "Hore! Sampai jumpa di petualangan berikutnya, Pahlawan Kota Ceria!",
		"image": img_mimo_semangat, "show_mimo": true, "show_player": false
	}
]

var current_index := 0

func _ready():
	background.texture = img_bg_bersih
	next_button.pressed.connect(_on_next_pressed)
	next_button.grab_focus() # Enter / Spasi juga bisa untuk lanjut
	load_story_line(current_index)

func load_story_line(index: int):
	var data = story_data[index]
	speaker_label.text = data["speaker"]
	dialogue_label.text = String(data["text"]).replace("{skor}", str(MainGame.score))

	mimo_sprite.visible = data["show_mimo"]
	if data["show_mimo"]:
		mimo_sprite.texture = data["image"]

	player_sprite.visible = data["show_player"]
	if data["show_player"]:
		player_sprite.texture = data["image"]

	# Dialog terakhir: tombol berubah jadi "Selesai"
	next_button.text = "Selesai" if index == story_data.size() - 1 else "Lanjut >"

func _on_next_pressed():
	current_index += 1
	if current_index < story_data.size():
		load_story_line(current_index)
	else:
		var err = get_tree().change_scene_to_file(MENU_SCENE)
		if err != OK:
			print("Gagal membuka scene: ", MENU_SCENE)
