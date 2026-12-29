extends Control 

signal chosen(index) # Dipancarkan saat blok diklik kiri dengan indeks bloknya (membuka lahan).

@export var index: int = 0 # Nomor/indeks identifikasi blok.
@export var poly: PackedVector2Array = PackedVector2Array() # Titik-titik poligon batas area blok.
@export var nama: String = "" # Label nama jenis tanah yang ditampilkan di papan blok.
var tanaman: String = "" # Nama/ID tanaman yang dikaitkan dengan blok.
var done: bool = false # Status apakah blok sudah selesai diproses.
var alert: bool = false # Penanda ikon "!" di papan blok.

var _hover: bool = false # Status apakah kursor sedang berada di dalam poligon blok.
var _t: float = 0.0 # Waktu akumulasi untuk animasi denyut, garis, dan papan.

func setup(i: int, p: PackedVector2Array, n: String, t: String): # Mengisi data awal blok.
	index = i
	poly = p
	nama = n
	tanaman = t

func set_done(v: bool): # Mengubah status selesai (`done`) blok.
	done = v

func _ready(): # Mengatur blokir input, kursor tangan, dan koneksi sinyal hover mouse.
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(_on_enter)
	mouse_exited.connect(_on_exit)

func _on_enter(): # Mengaktifkan status hover saat kursor masuk.
	_hover = true

func _on_exit(): # Mematikan status hover saat kursor keluar.
	_hover = false

# Hanya area di dalam poligon yang dianggap bisa diklik
func _has_point(point: Vector2) -> bool: # Membatasi deteksi klik/hover hanya ke dalam poligon.
	return Geometry2D.is_point_in_polygon(point, poly)

func _gui_input(event): # Menangkap klik kiri, memancarkan `chosen`, dan menandai event sudah ditangani.
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		chosen.emit(index)
		accept_event()

func _process(delta): # Memperbarui timer animasi dan menjadwalkan gambar ulang tiap frame.
	_t += delta
	queue_redraw()

func _draw(): # Menggambar isi/garis poligon, papan nama di pusat blok, status "Selesai!", dan lencana "!".
	if poly.size() < 3: # Batal menggambar kalau titik poligon kurang dari 3 (bukan bentuk tertutup).
		return
	var fill := Color(1, 1, 1, 0.05 + 0.05 * sin(_t * 2.5)) # Warna isi default: putih transparan berkedip pelan.
	var line_col := Color(1, 1, 1, 0.6) # Warna garis tepi default: putih agak transparan.
	if done: # Jika blok sudah selesai, ubah jadi hijau agar jelas.
		fill = Color(0.3, 0.9, 0.3, 0.28)
		line_col = Color(0.4, 1.0, 0.4, 0.95)
	elif _hover: # Jika kursor sedang di atas blok, sorot dengan kuning.
		fill = Color(1.0, 0.95, 0.4, 0.30)
		line_col = Color(1.0, 0.95, 0.3, 1.0)
	draw_colored_polygon(poly, fill) # Mewarnai bagian dalam poligon.
	var closed := poly.duplicate() # Gandakan titik poligon agar bisa ditutup kembali.
	closed.append(poly[0]) # Sambungkan titik terakhir ke titik awal.
	draw_polyline(closed, line_col, 5.0 if _hover else 3.5, true) # Gambar garis tepi (lebih tebal saat di-hover).

	# Papan nama di tengah blok (nama jenis tanah, tanpa nama tanaman)
	var c := Vector2.ZERO # Menyiapkan titik pusat papan.
	for p in poly: # Menjumlahkan semua titik sudut area blok.
		c += p
	c /= float(poly.size()) # Membagi jumlah titik agar dapat titik tengah blok.
	var bob := sin(_t * 3.0) * 3.0 if _hover else 0.0 # Efek mengambang naik-turun saat kursor di atas blok.
	var tinggi := 68.0 if done else 46.0 # Tinggi papan: lebih tinggi jika sudah selesai, lebih pendek jika belum.
	var box := Rect2(c + Vector2(-105, -tinggi * 0.5 + bob), Vector2(210, tinggi)) # Menentukan posisi dan ukuran kotak papan di tengah blok.
	var sb := StyleBoxFlat.new() # Membuat gaya kotak UI.
	sb.bg_color = Color(0.97, 0.94, 0.86, 0.97) # Warna latar krem muda.
	sb.set_corner_radius_all(16) # Membulatkan sudut papan.
	sb.set_border_width_all(3) # Ketebalan garis pinggir papan.
	sb.border_color = Color(0.3, 0.7, 0.3) if done else Color(0.4, 0.28, 0.15) # Pinggir hijau jika selesai, cokelat jika belum.
	draw_style_box(sb, box) # Menggambar kotak papan ke layar.
	var f := ThemeDB.fallback_font # Mengambil font bawaan Godot.
	if done: # Jika blok sudah selesai dirawat/dipanen:
		draw_string(f, box.position + Vector2(0, 28), nama, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 26, Color(0.15, 0.1, 0.05)) # Menulis nama tanah di baris atas.
		draw_string(f, box.position + Vector2(0, 54), "Selesai!", HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 20, Color(0.15, 0.55, 0.15)) # Menulis teks "Selesai!" hijau di bawahnya.
	else: # Jika belum selesai:
		draw_string(f, box.position + Vector2(0, 32), nama, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 26, Color(0.15, 0.1, 0.05)) # Menulis nama tanah saja di tengah papan.
		
	# Penanda "!" jika ada tanaman yang perlu perhatian di blok ini
	if alert:
		var pc := box.position + Vector2(box.size.x - 6.0, 2.0) + Vector2(0, sin(_t * 6.0) * 3.0)
		draw_circle(pc, 17.0, Color(1.0, 0.55, 0.1))
		draw_arc(pc, 17.0, 0.0, TAU, 24, Color(1, 1, 1), 3.0)
		draw_string(f, pc + Vector2(-17, 9), "!", HORIZONTAL_ALIGNMENT_CENTER, 34.0, 26, Color(1, 1, 1))
