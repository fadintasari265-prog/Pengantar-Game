extends Control 

@export var palette: Dictionary = {} # Kamus warna & parameter tekstur (base, ridge, speck, clumps, pebbles, straw, water).
@export var seed_value: int = 1 # Seed RNG agar pola tekstur tanah konsisten per blok.

func _ready(): # Menonaktifkan tangkapan mouse dan menghubungkan perubahan ukuran kontrol ke redraw.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _ellipse(c: Vector2, rx: float, ry: float, rot: float) -> PackedVector2Array: # Menghasilkan titik poligon elips berputar untuk detail tekstur.
	var pts := PackedVector2Array()
	for i in range(14):
		var a := TAU * i / 14.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry).rotated(rot))
	return pts

func _draw(): # Menggambar guludan, butiran, gumpalan, kerikil, jerami, genangan air, dan bingkai kayu secara deterministik.
	if palette.is_empty():
		return
	var w := size.x
	var h := size.y
	var area := (w * h) / (1152.0 * 648.0) # Faktor skala jumlah elemen relatif terhadap resolusi referensi.
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value

	# Dasar tanah + guludan
	draw_rect(Rect2(0, 0, w, h), palette["base"])
	var y := 0.0
	var i := 0
	while y < h:
		var col: Color = palette["ridge_a"] if i % 2 == 0 else palette["ridge_b"]
		draw_rect(Rect2(0, y, w, 26.0), Color(col.r, col.g, col.b, 0.7))
		y += 26.0
		i += 1

# Butiran halus (berpasir)
	var colors: Array = palette["speck_colors"] # Mengambil daftar warna titik/butiran dari palette tanah.
	for k in range(int(float(palette["speck_count"]) * area)): # Mengulang jumlah butiran disesuaikan luas blok.
		var p := Vector2(rng.randf() * w, rng.randf() * h) # Menentukan posisi acak (x, y) di dalam area blok.
		var r := rng.randf_range(float(palette["speck_min"]), float(palette["speck_max"])) # Mengacak ukuran radius butiran di antara batas min dan max.
		draw_circle(p, r, colors[rng.randi() % colors.size()]) # Menggambar butiran warna acak dari daftar colors.

	# Gumpalan tanah (tanah lempung)
	for k in range(int(float(palette.get("clumps", 0)) * area)):
		var p := Vector2(rng.randf() * w, rng.randf() * h)
		var r := rng.randf_range(7.0, 16.0)
		draw_colored_polygon(_ellipse(p, r, r * 0.7, rng.randf() * PI), palette["clump_dark"])
		draw_colored_polygon(_ellipse(p + Vector2(-r * 0.2, -r * 0.2), r * 0.6, r * 0.4, 0.0), palette["clump_light"])

	# Kerikil kecil (kering)
	for k in range(int(float(palette.get("pebbles", 0)) * area)):
		var p := Vector2(rng.randf() * w, rng.randf() * h)
		var r := rng.randf_range(4.0, 9.0)
		draw_colored_polygon(_ellipse(p, r, r * 0.7, rng.randf() * PI), Color(0.58, 0.56, 0.52))
		draw_circle(p + Vector2(-r * 0.25, -r * 0.25), r * 0.3, Color(0.78, 0.76, 0.72))

	# Serpihan jerami / kompos
	for k in range(int(float(palette.get("straw", 0)) * area)):
		var p := Vector2(rng.randf() * w, rng.randf() * h)
		var d := Vector2.RIGHT.rotated(rng.randf() * TAU) * rng.randf_range(6.0, 14.0)
		draw_line(p, p + d, Color(0.74, 0.62, 0.32), 2.0)

	# Genangan air (lahan basah / sawah)
	for k in range(int(float(palette.get("puddles", 0)) * area)):
		var p := Vector2(rng.randf() * w, rng.randf() * h)
		var rx := rng.randf_range(30.0, 90.0)
		var ry := rx * rng.randf_range(0.18, 0.32)
		draw_colored_polygon(_ellipse(p, rx, ry, 0.0), palette["water"])
		draw_colored_polygon(_ellipse(p + Vector2(-rx * 0.2, -ry * 0.25), rx * 0.6, ry * 0.45, 0.0), Color(1, 1, 1, 0.14))

	# Bingkai kayu 
	var wood := Color(0.55, 0.36, 0.18)
	var wood_d := Color(0.38, 0.23, 0.1)
	var fw := 28.0
	draw_rect(Rect2(0, 0, w, fw), wood)
	draw_rect(Rect2(0, h - fw, w, fw), wood)
	draw_rect(Rect2(0, 0, fw, h), wood)
	draw_rect(Rect2(w - fw, 0, fw, h), wood)
	draw_rect(Rect2(fw, fw, w - fw * 2.0, 5.0), Color(0, 0, 0, 0.35))
	draw_rect(Rect2(fw, h - fw - 5.0, w - fw * 2.0, 5.0), Color(0, 0, 0, 0.2))
	draw_rect(Rect2(fw, fw, 5.0, h - fw * 2.0), Color(0, 0, 0, 0.3))
	draw_rect(Rect2(w - fw - 5.0, fw, 5.0, h - fw * 2.0), Color(0, 0, 0, 0.2))
	var x := 160.0
	while x < w:
		draw_line(Vector2(x, 0), Vector2(x, fw), wood_d, 3.0)
		draw_line(Vector2(x + 70.0, h - fw), Vector2(x + 70.0, h), wood_d, 3.0)
		x += 240.0
	draw_line(Vector2(0, fw * 0.5), Vector2(w, fw * 0.5), wood_d, 2.0)
	draw_line(Vector2(0, h - fw * 0.5), Vector2(w, h - fw * 0.5), wood_d, 2.0)
