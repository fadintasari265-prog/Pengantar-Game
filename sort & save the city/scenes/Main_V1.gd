extends Node2D

@onready var background = $Background
@onready var bg_kotor: Sprite2D = $BgKotor
@export var clean_background_texture: Texture2D

@onready var info_panel = $UI/InfoPanel
@onready var sampah_image = $UI/SampahImage
@onready var category_label = $UI/CategoryLabel
@onready var next_button: Button = $UI/InfoPanel/NextButton
@onready var info_text_label: RichTextLabel = $UI/InfoPanel/VBoxContainer/HBoxContainer/InfoTextLabel
@onready var popup_info = $UI/PopupInfo
@onready var timer_label: Label = $UI/TimerLabel
@onready var pause_button: Button = $UI/PauseButton
@onready var pause_panel: Control = $UI/PausePanel
@onready var resume_button: Button = $UI/PausePanel/CenterContainer/VBoxContainer/ResumeButton
@onready var restart_button: Button = $UI/PausePanel/CenterContainer/VBoxContainer/RestartButton

var elapsed_time: float = 0.0

var is_info_open: bool = false
var _popup_tween: Tween = null

var pos_awal = Vector2(1085, 50)
var pos_terbuka = Vector2(200, 140)
var pos_kategori_awal = Vector2(1033, 101)
var pos_info_panel = Vector2(170, 70)

# Ukuran area desain game. Saat jendela lebih besar / beda rasio, area ini
# dipusatkan, latar memenuhi layar, dan HUD kanan menempel ke tepi kanan.
const DESIGN_SIZE := Vector2(1152, 648)

func _ready():
	add_to_group("main_scene")
	get_tree().paused = false

	pause_button.pressed.connect(toggle_pause)
	resume_button.pressed.connect(toggle_pause)
	restart_button.pressed.connect(_on_button_pressed)

	var next_dialog_button = get_node_or_null("UI/WinPanel/CenterContainer/VBoxContainer/NextButton")
	if next_dialog_button:
		next_dialog_button.pressed.connect(_on_next_dialog_pressed)
	MainGame.reset_game() # Pastikan skor, nyawa, dan panel akhir selalu mulai bersih
	
	# Perbarui tata letak pop-up otomatis saat ukuran jendela berubah (maximize/minimize/resize)
	var vp = get_viewport()
	if vp and not vp.size_changed.is_connected(_atur_layout_popup):
		vp.size_changed.connect(_atur_layout_popup)
	if vp and not vp.size_changed.is_connected(_atur_layout):
		vp.size_changed.connect(_atur_layout)
	
	if info_panel:
		info_panel.visible = false
		info_panel.modulate.a = 0.0
		
	if popup_info:
		_atur_layout_popup()
		popup_info.visible = false
		popup_info.modulate.a = 0.0
		
	if sampah_image:
		if not sampah_image.is_connected("pressed", _toggle_info_panel):
			sampah_image.pressed.connect(_toggle_info_panel)
			
	if next_button:
		next_button.pressed.connect(_on_next_button_pressed)

	_atur_layout()

func _atur_layout():
	# Menyesuaikan tampilan dengan ukuran jendela (maximize / minimize / resize)
	var vp_size = get_viewport_rect().size
	var tengah = ((vp_size - DESIGN_SIZE) / 2.0).max(Vector2.ZERO)
	var kanan = Vector2(maxf(vp_size.x - DESIGN_SIZE.x, 0.0), 0.0)

	# Area permainan (sampah & tong) dipusatkan
	position = tengah

	# Latar memenuhi seluruh layar
	if bg_kotor and bg_kotor.texture:
		var tex = bg_kotor.texture.get_size()
		var s = maxf(0.85, maxf(vp_size.x / tex.x, vp_size.y / tex.y) * 1.01)
		bg_kotor.scale = Vector2(s, s)

	# HUD & panel info
	if sampah_image:
		sampah_image.position = (pos_terbuka + tengah) if is_info_open else (pos_awal + kanan)
	if category_label:
		category_label.position = pos_kategori_awal + kanan
	if info_panel and is_info_open:
		info_panel.position = pos_info_panel + tengah

func _process(delta):
	# Timer hanya berjalan di scene permainan ini; berhenti saat menang/kalah
	# dan dijeda saat panel info dibuka.
	if not MainGame.game_over and not MainGame.game_won and not is_info_open:
		elapsed_time += delta
	_update_timer_label()

	# Tombol Lanjut aktif setelah teks digulir sampai bawah
	if not is_info_open or not next_button.disabled:
		return
	var scroll_bar = info_text_label.get_v_scroll_bar()
	if scroll_bar.max_value <= 0.0:
		return # layout belum siap
	if scroll_bar.value >= scroll_bar.max_value - scroll_bar.page - 10:
		next_button.disabled = false
		next_button.text = "Lanjut >"

func _update_timer_label():
	if not timer_label:
		return
	var total = int(elapsed_time)
	timer_label.text = "Waktu: %02d:%02d" % [total / 60, total % 60]

func change_to_clean_city():
	if clean_background_texture:
		background.texture = clean_background_texture
		print("Selamat! Kota kini bersih dan asri!")
	else:
		print("Perhatian: Gambar background bersih belum dimasukkan di Inspector!")

func _on_button_pressed():
	# Tombol restart baru mereset game
	get_tree().paused = false
	MainGame.reset_game()
	get_tree().reload_current_scene()

# --- FUNGSI PAUSE ---
func toggle_pause():
	# Tidak bisa dijeda saat game sudah selesai (menang / kalah)
	if MainGame.game_over or MainGame.game_won:
		return
	var akan_pause = not get_tree().paused
	if akan_pause:
		# Lepaskan sampah yang sedang diseret agar tidak "menempel" ke kursor
		for item in get_tree().get_nodes_in_group("trash"):
			if item.get("is_dragging"):
				item.is_dragging = false
				item.position = item.original_position
				item.mulai_lompat_berulang()
	get_tree().paused = akan_pause
	pause_panel.visible = akan_pause
	pause_button.visible = not akan_pause

func _on_next_dialog_pressed():
	# Lanjut ke dialog V2 (skor tetap terbawa karena disimpan di autoload MainGame)
	get_tree().paused = false
	var err = get_tree().change_scene_to_file("res://scenes/Dialog_V2.tscn")
	if err != OK:
		print("Gagal membuka Dialog_V2! Periksa kembali path file-nya.")

func _toggle_info_panel():
	print("DEBUG: Tombol Mimo berhasil diklik!")
	if is_info_open:
		tutup_info_panel()
	else:
		buka_info_panel()
		
func buka_info_panel():
	is_info_open = true
	next_button.disabled = true
	next_button.text = "Baca sampai bawah..."
	info_text_label.scroll_to_line(0)
	info_panel.visible = true
	info_panel.modulate.a = 1.0
	
	if info_panel.has_method("move_to_front"):
		info_panel.move_to_front()
	
	_atur_layout()
	
	# Sembunyikan label teks saat panel terbuka
	if category_label:
		category_label.visible = false

func tutup_info_panel():
	is_info_open = false
	info_panel.visible = false
	info_panel.modulate.a = 0.0
	_atur_layout()
	
	# Munculkan kembali label teks saat panel ditutup
	if category_label:
		category_label.visible = true

func _on_next_button_pressed():
	# Dipanggil saat tombol Lanjut ditekan setelah membaca sampai bawah
	tutup_info_panel()

# --- FUNGSI POP-UP INFORMASI KATEGORI SAAT SALAH ---
func notif_salah_kategori(trash_type: String):
	var jenis = trash_type.strip_edges().to_lower()
	var pesan = ""
	match jenis:
		"organic", "organik":
			pesan = "Ini sampah organik, masuk tong sampah hijau"
		"anorganik", "inorganic", "anorganic", "non_organik", "non_organic":
			pesan = "Ini sampah anorganik, masuk tong sampah biru"
		"recycle", "daur_ulang", "daur ulang":
			pesan = "Ini sampah recycle, masuk tong sampah kuning"
		"b3":
			pesan = "Ini sampah B3, masuk tong sampah merah"
		_:
			pesan = "Ini sampah %s, perhatikan warna tongnya ya" % trash_type.strip_edges()
			
	tampilkan_popup_salah(pesan)

func _atur_layout_popup():
	if not popup_info:
		return
	popup_info.set_anchors_preset(Control.PRESET_TOP_LEFT)
	popup_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	popup_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	popup_info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	
	var viewport_size = get_viewport_rect().size
	var lebar_popup = min(760.0, viewport_size.x - 40.0)
	var tinggi_popup = 80.0
	popup_info.reset_size()
	popup_info.size = Vector2(lebar_popup, tinggi_popup)
	popup_info.position = Vector2((viewport_size.x - lebar_popup) / 2.0, viewport_size.y * 0.32)

func tampilkan_popup_salah(pesan: String):
	if not popup_info:
		print("Peringatan: Node PopupInfo tidak ditemukan!")
		return
		
	_atur_layout_popup()
	popup_info.text = pesan
	popup_info.visible = true
	popup_info.modulate.a = 1.0
	
	if _popup_tween and _popup_tween.is_valid():
		_popup_tween.kill()
		
	_popup_tween = create_tween()
	_popup_tween.tween_interval(1.5)
	_popup_tween.tween_property(popup_info, "modulate:a", 0.0, 0.5)
	_popup_tween.tween_callback(func(): popup_info.visible = false)

# --- FUNGSI TAMBAHAN: Efek Getar untuk Objek Sampah di Game ---
func efek_getar_objek_sampah(target_node: Node2D):
	if not target_node or not is_instance_valid(target_node):
		return
		
	var posisi_asli = target_node.position
	var tween = create_tween()
	
	tween.tween_property(target_node, "position", posisi_asli + Vector2(-6, 0), 0.04)
	tween.tween_property(target_node, "position", posisi_asli + Vector2(6, 0), 0.04)
	tween.tween_property(target_node, "position", posisi_asli + Vector2(-4, 0), 0.04)
	tween.tween_property(target_node, "position", posisi_asli + Vector2(4, 0), 0.04)
	tween.tween_property(target_node, "position", posisi_asli + Vector2(-2, 0), 0.04)
	tween.tween_property(target_node, "position", posisi_asli, 0.04)
