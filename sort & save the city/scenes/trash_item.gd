extends Area2D 

@export var trash_type: String = "organic" # Kategori sampah yang harus cocok dengan tong.
@export var tinggi_lompat: float = 12.0 # Tinggi maksimum animasi lompat (px).
@export var jeda_lompat: float = 2.2 # Jeda antar siklus lompat (detik).

# Pakai jalur aman agar tidak crash jika nama node gambar berbeda
@onready var sprite_visual = get_node_or_null("Sprite2D") # Referensi visual sampah (bisa null jika berbeda nama).

var is_dragging: bool = false # Status apakah sampah sedang diseret mouse.
var radius_magnet: float = 0.0   # diisi oleh skill Magnet Tong # Jarak tarik otomatis ke tong yang benar.
var original_position: Vector2 = Vector2.ZERO # Posisi awal untuk kembali jika gagal dibuang.
var sprite_base_position: Vector2 = Vector2.ZERO # Posisi lokal awal sprite.
var sprite_base_scale: Vector2 = Vector2.ONE # Skala lokal awal sprite.
var drag_offset: Vector2 = Vector2.ZERO # Selisih posisi saat mulai drag agar tidak meloncat.
var jump_tween: Tween # Tween animasi lompat berulang.
var _sorot_tween: Tween # Tween animasi melayang/berkilau saat skill Sorot aktif.
@onready var bentuk: CollisionShape2D = get_node_or_null("CollisionShape2D") # Area tabrakan/klik sampah.
@onready var bentuk_awal: Vector2 = bentuk.position if bentuk else Vector2.ZERO # Posisi awal collision shape.

func _ready(): # Menyimpan posisi/skala awal, mendaftarkan grup & sinyal input, lalu memulai lompatan.
	original_position = position
	if sprite_visual:
		sprite_base_position = sprite_visual.position
		sprite_base_scale = sprite_visual.scale
		
	add_to_group("trash")
	if not input_event.is_connected(_on_input_event):
		input_event.connect(_on_input_event)
	
	mulai_lompat_berulang()

func _on_input_event(_viewport, event, _shape_idx): # Memulai drag saat klik kiri pada sampah dan memvalidasi drop saat dilepas.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			is_dragging = true
			Suara.sfx("ambil")
			# Kalau sedang mengambang, pindahkan badannya ke posisi gambar supaya tidak "melompat turun"
			if _sorot_tween and _sorot_tween.is_running() and sprite_visual:
				position.y += (sprite_visual.position.y - sprite_base_position.y) * scale.y
			drag_offset = global_position - get_global_mouse_position()
			hentikan_lompat()
		elif is_dragging:
			is_dragging = false
			check_drop_on_bin()

func _input(event): # Cadangan lepas-drag jika mouse dilepas di luar area sampah.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if is_dragging:
			is_dragging = false
			check_drop_on_bin()

func _process(_delta): # Mengikuti posisi kursor selama sampah sedang di-drag.
	if is_dragging:
		global_position = get_global_mouse_position() + drag_offset

func check_drop_on_bin(): # Mengecek overlap tong; jika tidak ada, cek radius Magnet Tong.
	var overlapping_areas = get_overlapping_areas()
	var dropped_on_bin = false
	
	for area in overlapping_areas:
		if area.is_in_group("bins"):
			dropped_on_bin = true
			MainGame.check_trash(self, area.bin_type)
			break
			
	# Skill Magnet Tong: sampah yang dilepas di dekat tong yang BENAR akan tertarik masuk
	if not dropped_on_bin:
		for tong in get_tree().get_nodes_in_group("bins"):
			if tong.bin_type == trash_type and global_position.distance_to(tong.global_position) <= radius_magnet:
				dropped_on_bin = true
				get_tree().call_group("main_scene", "magnet_dipakai")
				MainGame.check_trash(self, tong.bin_type)
				break

	if not dropped_on_bin:
		Suara.sfx("lepas")
		position = original_position
		mulai_lompat_berulang()

# --- EFEK MELOMPAT-LOMPAT ---
func mulai_lompat_berulang(): # Menjalankan animasi squash-and-stretch serta lompat berulang dengan delay acak awal.
	if not sprite_visual or not is_instance_valid(sprite_visual) or is_dragging:
		return
	if _sorot_tween and _sorot_tween.is_running():
		return
		
	if jump_tween and jump_tween.is_valid():
		jump_tween.kill()
		
	sprite_visual.position = sprite_base_position
	sprite_visual.scale = sprite_base_scale
	
	await get_tree().create_timer(randf_range(0.0, 0.8)).timeout
	if not is_inside_tree() or is_dragging or not is_instance_valid(sprite_visual):
		return
	if _sorot_tween and _sorot_tween.is_running():
		return
	if jump_tween and jump_tween.is_valid():
		jump_tween.kill()
		
	jump_tween = create_tween().set_loops()
	
	# 1. Antisipasi (sedikit menekan ke bawah & melebar)
	jump_tween.tween_property(sprite_visual, "scale", sprite_base_scale * Vector2(1.08, 0.90), 0.08).set_trans(Tween.TRANS_SINE)
	jump_tween.parallel().tween_property(sprite_visual, "position:y", sprite_base_position.y + 2.0, 0.08)
	
	# 2. Melompat ke atas
	jump_tween.tween_property(sprite_visual, "position:y", sprite_base_position.y - tinggi_lompat, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	jump_tween.parallel().tween_property(sprite_visual, "scale", sprite_base_scale * Vector2(0.94, 1.06), 0.22)
	
	# 3. Jatuh kembali
	jump_tween.tween_property(sprite_visual, "position:y", sprite_base_position.y, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	jump_tween.parallel().tween_property(sprite_visual, "scale", sprite_base_scale * Vector2(1.06, 0.94), 0.20)
	
	# 4. Kembali normal lalu jeda
	jump_tween.tween_property(sprite_visual, "scale", sprite_base_scale, 0.10)
	jump_tween.tween_interval(jeda_lompat)

func hentikan_lompat(): # Menghentikan tween lompat/sorot dan mereset posisi, skala, serta warna sprite & collision shape.
	if _sorot_tween and _sorot_tween.is_valid():
		_sorot_tween.kill()
	modulate = Color(1, 1, 1)
	if bentuk:
		bentuk.position = bentuk_awal
	if jump_tween and jump_tween.is_valid():
		jump_tween.kill()
	if sprite_visual and is_instance_valid(sprite_visual):
		sprite_visual.position = sprite_base_position
		sprite_visual.scale = sprite_base_scale


# --- SKILL SOROT: sampah melayang & berkilau sebentar sebagai petunjuk ---
func sorot(durasi: float): # Menganimasikan skill Sorot lalu kembali normal.
	if not sprite_visual or not is_instance_valid(sprite_visual) or is_dragging: # Batal jika sprite.
		return
	if _sorot_tween and _sorot_tween.is_valid(): # Hentikan sorot sebelumnya agar tidak bertumpuk.
		_sorot_tween.kill()
	if jump_tween and jump_tween.is_valid(): # Hentikan lompat agar tidak bentrok dengan melayang.
		jump_tween.kill()
	sprite_visual.position = sprite_base_position
	sprite_visual.scale = sprite_base_scale 

	_sorot_tween = create_tween() # Buat Tween baru untuk mengontrol urutan animasi sorot. (node2D)
	_sorot_tween.tween_property(sprite_visual, "position:y", sprite_base_position.y - 42.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT) 
	_sorot_tween.parallel().tween_property(sprite_visual, "scale", sprite_base_scale * 1.15, 0.18) 
	_sorot_tween.parallel().tween_property(self, "modulate", Color(1.8, 1.8, 0.8), 0.18)
	if bentuk: # Jika ada CollisionShape2D, ikutkan ke atas agar hitbox tetap sesuai gambar.
		_sorot_tween.parallel().tween_property(bentuk, "position:y", bentuk_awal.y - 42.0, 0.18)
	_sorot_tween.tween_interval(maxf(durasi - 0.36, 0.1)) 
	_sorot_tween.tween_property(sprite_visual, "position:y", sprite_base_position.y, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN) 
	_sorot_tween.parallel().tween_property(sprite_visual, "scale", sprite_base_scale, 0.18) 
	_sorot_tween.parallel().tween_property(self, "modulate", Color(1, 1, 1), 0.18) 
	if bentuk: # Kembalikan posisi ke titik awal bersamaan saat turun.
		_sorot_tween.parallel().tween_property(bentuk, "position:y", bentuk_awal.y, 0.18)
	_sorot_tween.tween_callback(_selesai_sorot) # Panggil _selesai_sorot setelah animasi selesai.

func _selesai_sorot(): # Membersihkan referensi tween sorot dan melanjutkan animasi lompat.
	_sorot_tween = null
	mulai_lompat_berulang()
