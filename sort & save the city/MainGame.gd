extends Node

var score: int = 0
var lives: int = 3
var game_over: bool = false
var game_won: bool = false

func _ready():
	# Jendela boleh dikecilkan/dibesarkan bebas, tapi tidak lebih kecil dari batas ini
	# (Dilewati saat game berjalan di dalam editor Godot / embedded, karena tidak didukung)
	var embedded = Engine.has_method("is_embedded_in_editor") and Engine.call("is_embedded_in_editor")
	if not embedded:
		DisplayServer.window_set_min_size(Vector2i(480, 270))

func _get_main_scene() -> Node:
	var s = get_tree().get_first_node_in_group("main_scene")
	if s == null:
		s = get_tree().current_scene
	return s

func reset_game():
	# Skor TIDAK direset di sini: skor terakumulasi antar-ronde
	# dan baru hilang saat game ditutup (autoload ikut hilang).
	lives = 3
	game_over = false
	game_won = false

	var scene = _get_main_scene()
	if scene:
		for panel_name in ["UI/WinPanel", "UI/GameOverPanel"]:
			var panel = scene.get_node_or_null(panel_name)
			if panel:
				panel.visible = false
	update_ui()

func check_trash(trash_item, bin_type):
	if game_over or game_won:
		return

	if trash_item.trash_type == bin_type:
		score += 10
		trash_item.remove_from_group("trash")
		trash_item.queue_free()

		if get_tree().get_nodes_in_group("trash").is_empty():
			trigger_win()
	else:
		lives -= 1
		trash_item.position = trash_item.original_position

		var scene = _get_main_scene()
		if scene and scene.has_method("notif_salah_kategori"):
			var jenis_sampah = str(trash_item.get("trash_type"))
			scene.notif_salah_kategori(jenis_sampah)

		if lives <= 0:
			lives = 0
			trigger_game_over()

	update_ui()

func trigger_win():
	game_won = true
	print("Menang! Semua sampah bersih dan nyawa aman.")
	var scene = _get_main_scene()
	if scene == null:
		return
	if scene.has_method("change_to_clean_city"):
		scene.change_to_clean_city()
	_show_end_panel(scene, "UI/WinPanel")

func trigger_game_over():
	game_over = true
	print("GAME OVER!")
	var scene = _get_main_scene()
	if scene:
		_show_end_panel(scene, "UI/GameOverPanel")

func _show_end_panel(scene: Node, panel_path: String):
	var panel = scene.get_node_or_null(panel_path)
	if panel == null:
		return
	var score_label = panel.get_node_or_null("CenterContainer/VBoxContainer/ScoreResult")
	if score_label:
		score_label.text = "Skor: " + str(score)
	panel.visible = true

func update_ui():
	var scene = _get_main_scene()
	if scene == null:
		return

	var score_label = scene.get_node_or_null("UI/ScoreLabel")
	if score_label:
		score_label.text = "Skor: " + str(score)

	var container = scene.get_node_or_null("UI/LivesContainer")
	if container:
		var hearts = container.get_children()
		for i in range(hearts.size()):
			hearts[i].visible = (i < lives)
