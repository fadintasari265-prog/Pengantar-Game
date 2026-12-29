extends Control 

const INTRO_SCENE := "res://scenes/IntroScene.tscn" # Path scene pembuka/dialog setelah menekan Start.

@onready var start_button: Button = $StartButton 
@onready var howto_button: Button = $HowToButton # Tombol untuk membuka panel panduan bermain.
@onready var howto_panel: Control = $HowToPanel # Panel overlay panduan cara bermain.
@onready var close_button: Button = $HowToPanel/Card/VBox/CloseButton #
@onready var mimo: Control = $Mimo 
@onready var player: Control = $Player
@onready var title: Control = $Title 

var _starting := false # pengaman agar kalo tidak sengaja memencet start berkali kali tidak pindah pindsah scene

func _ready(): 
	Suara.musik("menu")   # Memutar musik latar khusus menu.
	start_button.set_meta("no_click", true)   # START punya suara sendiri sehingga tidak bertabrakan dengan SFX bawaan.
	var tombol_suara := Suara.buat_tombol_suara() # kontrol audio (mute/unmute).
	add_child(tombol_suara) # tombol suara agar tampil dan bisa diklik.
	tombol_suara.set_anchors_preset(Control.PRESET_TOP_RIGHT) # Menempelkan tombol suara ke pojok kanan atas.
	tombol_suara.offset_left = -210.0
	tombol_suara.offset_right = -20.0 
	tombol_suara.offset_top = 16.0 
	tombol_suara.offset_bottom = 58.0
	tombol_suara.grow_horizontal = Control.GROW_DIRECTION_BEGIN # saat ukuran berubah agar tetap menempel ke kanan.
	start_button.pressed.connect(_on_start_pressed)
	howto_button.pressed.connect(_buka_panduan)
	close_button.pressed.connect(_tutup_panduan)
	start_button.grab_focus() # Enter / Spasi juga bisa untuk mulai

	_animasi_masuk()
	_goyang(mimo, 0.0)
	_goyang(player, 0.4)

func _animasi_masuk(): 
	# Judul muncul pelan dari atas, tombol memudar masuk
	title.modulate.a = 0.0
	start_button.modulate.a = 0.0
	howto_button.modulate.a = 0.0
	var t = create_tween().set_parallel(true)
	t.tween_property(title, "modulate:a", 1.0, 0.7)
	t.tween_property(start_button, "modulate:a", 1.0, 0.7).set_delay(0.4)
	t.tween_property(howto_button, "modulate:a", 1.0, 0.7).set_delay(0.5)

func _goyang(node: Control, delay: float): 
	# Karakter naik-turun pelan agar menu terasa hidup
	await get_tree().create_timer(delay).timeout
	if not is_inside_tree():
		return
	var y0 = node.position.y
	var tw = create_tween().set_loops()
	tw.tween_property(node, "position:y", y0 - 10.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(node, "position:y", y0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _on_start_pressed(): # Mencegah klik ganda, memutar SFX mulai, lalu berpindah ke IntroScene (dengan rollback jika gagal).
	if _starting:
		return
	_starting = true
	Suara.sfx("mulai", 0.0, 1.0, false)
	# Lanjut ke sesi dialog
	var err = get_tree().change_scene_to_file(INTRO_SCENE)
	if err != OK:
		_starting = false
		print("Gagal membuka scene dialog! Periksa kembali path: ", INTRO_SCENE)

func _buka_panduan(): 
	Suara.sfx("buka_panel")
	howto_panel.visible = true
	close_button.grab_focus() # supaya Enter tidak menekan START di belakang panel

func _tutup_panduan(): # Menyembunyikan panel panduan dan mengembalikan fokus ke tombol Start.
	howto_panel.visible = false
	start_button.grab_focus()

func _unhandled_input(event): 
	# ESC menutup panduan
	if howto_panel.visible and event.is_action_pressed("ui_cancel"):
		_tutup_panduan()
		get_viewport().set_input_as_handled()
