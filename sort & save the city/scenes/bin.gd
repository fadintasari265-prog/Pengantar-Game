extends Area2D 

@export var bin_type: String = "organic" # Jenis kategori tong (misal: organic, anorganic, recycle, b3)

var _kedip_tween: Tween # Menyimpan tween aktif untuk animasi kedip tong
var _sprite: Sprite2D # Referensi opsional ke node Sprite2D anak tong
var _sprite_base_scale: Vector2 = Vector2.ONE # Ukuran skala awal sprite sebelum membesar saat berkedip

func _ready():
	add_to_group("bins") # Mendaftarkan tong ke grup "bins" agar mudah dicari dari scene lain
	_sprite = get_node_or_null("Sprite2D") # Mengambil Sprite2D jika ada (aman jika tidak ada)
	if _sprite:
		_sprite_base_scale = _sprite.scale # Menyimpan skala awal untuk keperluan reset

# Tong berkedip terang sebagai petunjuk tong yang benar
func kedip(jumlah: int = 6):
	if _kedip_tween and _kedip_tween.is_valid():
		_kedip_tween.kill() # Menghentikan animasi kedip sebelumnya agar tidak bertabrakan
	_reset_kedip() # Mengembalikan warna dan skala ke kondisi awal sebelum mulai

	_kedip_tween = create_tween() # Membuat tween baru untuk urutan kedipan
	for i in range(jumlah):
		# Fase terang & sedikit membesar (nilai > 1 pada modulate memberi efek glow/terang)
		_kedip_tween.tween_property(self, "modulate", Color(2.4, 2.4, 1.3), 0.14)
		if _sprite:
			_kedip_tween.parallel().tween_property(_sprite, "scale", _sprite_base_scale * 1.1, 0.14)
		# Fase kembali ke warna normal & skala awal
		_kedip_tween.tween_property(self, "modulate", Color(1, 1, 1), 0.14)
		if _sprite:
			_kedip_tween.parallel().tween_property(_sprite, "scale", _sprite_base_scale, 0.14)
	_kedip_tween.tween_callback(_reset_kedip) # Memastikan kondisi akhir selalu bersih setelah loop selesai

func _reset_kedip():
	modulate = Color(1, 1, 1) # Mengembalikan warna modulasinya ke normal
	if _sprite:
		_sprite.scale = _sprite_base_scale # Mengembalikan ukuran sprite ke skala awal

# Klik tong (bukan saat menyeret sampah): minta skill Sorot Sampah
func _input_event(_viewport, event, _shape_idx):
	# Mengecek klik kiri mouse yang baru ditekan pada area tong
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var main = get_tree().get_first_node_in_group("main_scene") # Mengambil scene utama (Main_V1)
		if main and main.has_method("aktifkan_sorot"):
			main.aktifkan_sorot(self) # Memicu skill Sorot untuk sampah yang cocok dengan tong ini
