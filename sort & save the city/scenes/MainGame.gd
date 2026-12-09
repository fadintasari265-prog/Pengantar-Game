extends Node

var score: int = 0
var lives: int = 3  # Nyawa diatur maksimal 3 di awal
var game_over: bool = false

# Fungsi untuk memeriksa kecocokan sampah dan tempat sampah
func add_score(amount: int):
	score += amount
	print("Skor bertambah! Total Skor: ", score)

func lose_life():
	lives -= 1
	print("Nyawa tersisa: ", lives)
	if lives <= 0:
		lives = 0
		game_over = true
		print("GAME OVER!")

func check_trash(trash_item, bin_type):
	# Jika game sudah over, abaikan semua interaksi
	if game_over:
		return
		
	if trash_item.trash_type == bin_type:
		score += 10
		print("Benar! Skor: ", score)
		# Hapus objek sampah yang benar
		trash_item.queue_free()
	else:
		lose_life()
		# Jika salah, kembalikan sampah ke posisi semula
		trash_item.global_position = trash_item.original_position
		
	# Perbarui tampilan UI (skor & nyawa) jika ada node UI di scene utama
	update_ui()

# Fungsi untuk memperbarui tampilan teks di layar
func update_ui():
	# Mencari node Label UI di scene yang sedang aktif
	var current_scene = Engine.get_main_loop().current_scene
	if current_scene:
		if current_scene.has_node("UI/ScoreLabel"):
			current_scene.get_node("UI/ScoreLabel").text = "Skor: " + str(score)
		if current_scene.has_node("UI/LivesLabel"):
			current_scene.get_node("UI/LivesLabel").text = "Nyawa: " + str(lives)
			
		if game_over and current_scene.has_node("UI/GameOverPanel"):
			current_scene.get_node("UI/GameOverPanel").visible = true
