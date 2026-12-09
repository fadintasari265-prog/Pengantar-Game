extends Control

const INTRO_SCENE := "res://scenes/IntroScene.tscn"

@onready var start_button: Button = $StartButton
@onready var howto_button: Button = $HowToButton
@onready var howto_panel: Control = $HowToPanel
@onready var close_button: Button = $HowToPanel/Card/VBox/CloseButton
@onready var mimo: Control = $Mimo
@onready var player: Control = $Player
@onready var title: Control = $Title

var _starting := false

func _ready():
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

func _on_start_pressed():
	if _starting:
		return
	_starting = true
	# Lanjut ke sesi dialog
	var err = get_tree().change_scene_to_file(INTRO_SCENE)
	if err != OK:
		_starting = false
		print("Gagal membuka scene dialog! Periksa kembali path: ", INTRO_SCENE)

func _buka_panduan():
	howto_panel.visible = true
	close_button.grab_focus() # supaya Enter tidak menekan START di belakang panel

func _tutup_panduan():
	howto_panel.visible = false
	start_button.grab_focus()

func _unhandled_input(event):
	# ESC menutup panduan
	if howto_panel.visible and event.is_action_pressed("ui_cancel"):
		_tutup_panduan()
		get_viewport().set_input_as_handled()
