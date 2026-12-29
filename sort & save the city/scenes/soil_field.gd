extends Control 

signal soil_clicked(base_pos)    # posisi tanaman di tengah blok yang diklik # Dipancarkan saat sel diklik kiri.

const CELL_TARGET := Vector2(118, 110)   # ukuran blok yang diinginkan.

var preview_on: bool = false     # sorot blok kosong sebagai calon tempat tanam
@export var tile_color: Color = Color(0.4, 0.26, 0.15) # Warna dasar petak tanah di Inspector.

var _cols: int = 1 # Jumlah kolom grid hasil perhitungan ukuran kontrol.
var _rows: int = 1 # Jumlah baris grid hasil perhitungan ukuran kontrol.
var _cw: float = 118.0 # Lebar aktual tiap sel.
var _ch: float = 110.0 # Tinggi aktual tiap sel.
var _hover_cell: Vector2i = Vector2i(-1, -1) # Koordinat sel yang sedang di-hover (-1,-1 jika di luar).

func _ready(): # Mengatur blokir input, reset hover saat keluar, dan menghitung grid awal saat ukuran berubah.
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_exited.connect(_on_exit)
	resized.connect(_hitung_grid)
	_hitung_grid()

func _on_exit(): # Menghapus highlight hover saat kursor meninggalkan area kontrol.
	_hover_cell = Vector2i(-1, -1)
	queue_redraw()

func _hitung_grid(): # Membagi ukuran kontrol menjadi jumlah kolom/baris proporsional lalu menggambar ulang grid.
	_cols = maxi(1, roundi(size.x / CELL_TARGET.x))
	_rows = maxi(1, roundi(size.y / CELL_TARGET.y))
	_cw = size.x / float(_cols)
	_ch = size.y / float(_rows)
	queue_redraw()

func cell_at(p: Vector2) -> Vector2i: # Mengonversi posisi lokal mouse ke indeks sel (kolom, baris) yang ter-clamp.
	var c := clampi(int(p.x / _cw), 0, _cols - 1)
	var r := clampi(int(p.y / _ch), 0, _rows - 1)
	return Vector2i(c, r)

# Titik pangkal tanaman untuk satu blok (bagian bawah-tengah blok, supaya tanaman tumbuh ke atas)
func base_of(cell: Vector2i) -> Vector2: # Menghitung koordinat pangkal tanaman di dalam sel tertentu.
	return Vector2((cell.x + 0.5) * _cw, cell.y * _ch + _ch * 0.8)

func plant_at_base(base: Vector2) -> Node: # Mencari node tanaman anak yang pangkalnya berjarak < 6px dari titik base.
	for c in get_children():
		if c.has_method("care") and c.base_position().distance_to(base) < 6.0:
			return c
	return null

func is_free(base: Vector2) -> bool: # Mengembalikan true jika belum ada tanaman di titik pangkal tersebut.
	return plant_at_base(base) == null

func _gui_input(event): # Memperbarui sel hover saat mouse bergerak dan memancarkan soil_clicked saat klik kiri.
	if event is InputEventMouseMotion:
		var c := cell_at(event.position)
		if c != _hover_cell:
			_hover_cell = c
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		soil_clicked.emit(base_of(cell_at(event.position)))
		accept_event()

func _draw(): # Menggambar seluruh kotak petak tanah, sorotan hover, dan tanda "+" hijau pada sel kosong saat preview aktif.
	for r in range(_rows):
		for c in range(_cols):
			var rect := Rect2(c * _cw + 3.0, r * _ch + 3.0, _cw - 6.0, _ch - 6.0)
			var sb := StyleBoxFlat.new()
			sb.set_corner_radius_all(14)
			sb.bg_color = Color(tile_color.r, tile_color.g, tile_color.b, 0.5)
			sb.set_border_width_all(2)
			sb.border_color = tile_color.darkened(0.35)
			var cell := Vector2i(c, r)
			if cell == _hover_cell:
				var bebas := is_free(base_of(cell))
				sb.bg_color = Color(tile_color.r, tile_color.g, tile_color.b, 0.75)
				sb.set_border_width_all(4)
				if preview_on and bebas:
					sb.border_color = Color(0.6, 1.0, 0.5, 0.95)
				else:
					sb.border_color = Color(1.0, 0.95, 0.5, 0.9)
			draw_style_box(sb, rect)
			if cell == _hover_cell and preview_on and is_free(base_of(cell)):
				var m := Vector2((c + 0.5) * _cw, (r + 0.5) * _ch)
				draw_line(m + Vector2(-12, 0), m + Vector2(12, 0), Color(0.6, 1.0, 0.5, 0.95), 4.0)
				draw_line(m + Vector2(0, -12), m + Vector2(0, 12), Color(0.6, 1.0, 0.5, 0.95), 4.0)
