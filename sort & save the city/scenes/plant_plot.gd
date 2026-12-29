extends Control # Node UI/interaktif untuk satu tanaman di petak lahan (dibuat saat tanam, dihapus saat panen).


signal plant_clicked(plant) # Ditampilkan saat tanaman diklik pemain. # Dipancarkan saat tanaman diklik kiri.
signal need_started(plant, kind) # saat tanaman mulai butuh air/kompos. # Dipancarkan saat jadwal perawatan aktif.
signal became_ripe(plant) # saat pertumbuhan mencapai 100% dan siap panen. # Dipancarkan saat tanaman matang.
signal threat_started(plant, id) # hama / penyakit / gulma mulai menyerang # Dipancarkan saat serangan dimulai.
signal threat_cleared(plant, id) # berhasil dibasmi # Dipancarkan saat ancaman selesai dibasmi.
signal died(plant, id) # tanaman mati karena tidak ditangani # Dipancarkan saat kesehatan habis.

const ST_GROWING := 1 # Status tanaman sedang tumbuh.
const ST_RIPE := 3 # Status tanaman matang/siap panen.
const ST_DEAD := 4 # Status tanaman mati.

const Ancaman = preload("res://scenes/ancaman.gd") # Modul data & aturan hama/penyakit/gulma.

# --- Pengaturan tantangan (ubah di sini untuk membuat game lebih mudah / sulit) ---
const PELUANG_ANCAMAN := 0.6 # peluang sebuah tanaman diserang (0 = tidak ada serangan, 1 = selalu)
const KESULITAN := 1.0 # pengali waktu sebelum tanaman mati (>1 = lebih mudah, <1 = lebih sulit)
const GRACE := 6.0 # detik awal setelah serangan sebelum tanaman mulai rusak

const GROW_TIME := 12.0 # detik pertumbuhan penuh (tanpa menunggu perawatan)
const BOOST_SPEED := 1.5 # tumbuh lebih cepat setelah diberi kompos
const BASE := Vector2(55, 108) # titik pangkal tanaman di dalam kontrol
const BATAS_TAHAP := [0.0, 0.25, 0.42, 0.6, 0.8, 1.0] # growth minimal untuk foto tahap 1 - 6

var state: int = ST_GROWING # Fase hidup tanaman saat ini.
var crop: String = "" # Nama/ID jenis tanaman.
var growth: float = 0.0 # Progres tumbuh ternormalisasi (0.0 - 1.0).
var grow_time: float = GROW_TIME # lama tumbuh penuh (detik), berbeda tiap tanaman
var grow_mult: float = 1.0 # >1 jika tanahnya cocok dengan tanaman
var boosted: bool = false # Menandai apakah efek kompos sudah aktif.
var visual: Dictionary = {} # data tampilan tanaman (untuk gambar umum)
@onready var foto: AnimatedSprite2D = $Foto # Sprite animasi tahap pertumbuhan tanaman.
@onready var tanah: Sprite2D = $Tanah # Sprite tanah di bawah tanaman.
var soil_base: Color = Color(0.45, 0.29, 0.16) # warna tanah blok

var need: String = "" # "", "air", atau "kompos"
var need_idx: int = 0 # Indeks perawatan aktif berikutnya.
var need_kinds: Array = [] # Urutan jenis perawatan yang dijadwalkan.
var need_at: Array = [] # Ambang growth saat tiap perawatan muncul.

# Tantangan: hama / penyakit / gulma
var threat: String = "" # id ancaman yang sedang menyerang ("" = aman)
var threat_taps_left: int = 0 # Sisa klik/aksi untuk membasmi ancaman.
var threat_plan: Array = [] # rencana serangan acak: [{at, id}]
var threat_idx: int = 0 # Indeks rencana serangan berikutnya.
var health: float = 1.0 # 1 = sehat, 0 = mati
var last_threat: String = "" # penyebab kematian (untuk penularan)
var dead_time: float = 0.0 # Durasi tanaman sudah berada di status mati.
var _threat_time: float = 0.0 # Durasi ancaman aktif berjalan.
var _shake: float = 0.0 # Intensitas getar saat terkena alat.

var _t: float = 0.0 # Waktu akumulasi untuk animasi periodik.
var _hover: bool = false # Status kursor berada di atas tanaman.
var _pop: float = 0.0 # Efek membal saat muncul/dirawat.
var _wet: float = 0.0 # Sisa durasi tanah lembap setelah disiram.

func setup(c: String, waktu: float, soil: Color, vis: Dictionary = {}): # Menginisialisasi tanaman, jadwal perawatan acak, dan rencana ancaman.
	crop = c
	visual = vis
	grow_time = waktu
	soil_base = soil
	_pop = 1.0
	# Rencana perawatan acak: 2-3 kali, selalu bergantian air -> kompos -> air
	var n := randi_range(2, 3)
	need_kinds = ["air", "kompos", "air"].slice(0, n)
	need_at = [0.0]
	if n == 2:
		need_at.append(randf_range(0.35, 0.6))
	else:
		need_at.append(randf_range(0.25, 0.45))
		need_at.append(randf_range(0.6, 0.82))
	_rencana_ancaman()

# Serangan acak: 0-2 kali selama tanaman tumbuh (hama / penyakit khas tanaman ini, kadang gulma)
func _rencana_ancaman(): # Menyusun daftar serangan acak (hama/penyakit/gulma) selama fase tumbuh.
	threat_plan = []
	if randf() > PELUANG_ANCAMAN:
		return
	var n := 1
	if grow_time >= 50.0 and randf() < 0.35:
		n = 2
	var daftar: Array = Ancaman.daftar(crop)
	var at1 := randf_range(0.18, 0.7)
	var ats := [at1]
	if n == 2:
		ats.append(minf(at1 + randf_range(0.2, 0.3), 0.85))
	for a in ats:
		var id: String = "gulma" if randf() < 0.22 else daftar[randi() % daftar.size()]
		threat_plan.append({"at": a, "id": id})

func _ready(): # Menghubungkan sinyal hover mouse, mengacak fase awal animasi, dan menyetel visual awal.
	mouse_entered.connect(_on_enter)
	mouse_exited.connect(_on_exit)
	_t = randf() * 10.0 # supaya goyangan tiap tanaman tidak serempak
	_atur_foto()

func _on_enter(): # Menandai hover aktif saat pointer masuk.
	_hover = true

func _on_exit(): # Menghapus status hover saat pointer keluar.
	_hover = false

func base_position() -> Vector2: # Mengembalikan koordinat pangkal tanaman di ruang parent.
	return position + BASE

# Area klik berbentuk elips di sekitar tanaman (bukan seluruh kotak)
func _has_point(point: Vector2) -> bool: # Membatasi deteksi klik/hover ke area elips tanaman.
	var d := (point - Vector2(55, 72)) / Vector2(42, 64)
	return d.length_squared() <= 1.0

func _gui_input(event): # Menangkap klik kiri dan memancarkan sinyal plant_clicked.
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		plant_clicked.emit(self)
		accept_event()

# Perawatan: kind = "air" atau "kompos"
# Hasil: "ok" (tepat), "salah" (bukan itu yang dibutuhkan), "idle" (belum butuh apa-apa), "none"
func care(kind: String) -> String: # Memproses aksi siram/kompos dan mengembalikan status hasilnya.
	if state != ST_GROWING:
		return "none"
	if need == "":
		return "idle"
	if need != kind:
		return "salah"
	need = ""
	need_idx += 1
	_pop = 1.0
	if kind == "air":
		_wet = 6.0
	else:
		boosted = true
	return "ok"

func _process(delta): # Loop utama: memperbarui timer, progres tumbuh, ancaman, kesehatan, dan redraw.
	_t += delta
	if _pop > 0.0:
		_pop = maxf(_pop - delta * 3.0, 0.0)
	if _wet > 0.0:
		_wet = maxf(_wet - delta, 0.0)

	if _shake > 0.0:
		_shake = maxf(_shake - delta * 2.5, 0.0)

	if state == ST_DEAD:
		dead_time += delta
		_atur_foto()
		queue_redraw()
		return

	if state == ST_GROWING:
		var terancam := threat != ""
		if need == "" and need_idx < need_at.size() and growth >= float(need_at[need_idx]):
			need = need_kinds[need_idx]
			need_started.emit(self, need)
		elif need == "":
			# Serangan hama / penyakit / gulma datang pada saat yang acak
			if not terancam and threat_idx < threat_plan.size() and growth >= float(threat_plan[threat_idx]["at"]):
				start_threat(String(threat_plan[threat_idx]["id"]))
				threat_idx += 1
				terancam = true
			var speed := grow_mult / grow_time
			if boosted:
				speed *= BOOST_SPEED
			if terancam:
				speed *= 0.6 if threat == "gulma" else 0.35
			growth = minf(growth + delta * speed, 1.0)
			if terancam and growth > 0.97:
				growth = 0.97 # belum boleh matang sebelum ancamannya hilang
			if need_idx < need_at.size() and growth > float(need_at[need_idx]):
				growth = float(need_at[need_idx])
			if growth >= 1.0:
				state = ST_RIPE
				became_ripe.emit(self)
		# Ancaman menggerogoti kesehatan tanaman; kalau habis, tanaman mati
		if threat != "":
			_threat_time += delta
			if _threat_time > GRACE:
				health -= delta / (float(Ancaman.info(threat)["mati"]) * KESULITAN)
				if health <= 0.0:
					_mati()
					_atur_foto()
					queue_redraw()
					return
		elif health < 1.0:
			health = minf(health + delta * 0.08, 1.0)
	_atur_foto()
	queue_redraw()

# --- ANCAMAN ---
func start_threat(id: String): # Mengaktifkan ancaman, mengatur sisa tap, tooltip, dan sinyal threat_started.
	if state != ST_GROWING or threat != "":
		return
	threat = id
	threat_taps_left = int(Ancaman.info(id)["taps"])
	_threat_time = 0.0
	_pop = 1.0
	tooltip_text = "%s - pakai alat %s" % [Ancaman.info(id)["nama"], {"basmi": "Basmi Hama", "obat": "Obat", "sekop": "Sekop"}[Ancaman.alat(id)]]
	threat_started.emit(self, id)

# Klik dengan alat: "kena" (masih ada), "selesai" (ancaman hilang), "salah" (alat keliru), "none" (tidak ada ancaman)
func hit(alat: String) -> String: # Menerapkan serangan alat ke ancaman aktif dan mengembalikan statusnya.
	if state != ST_GROWING or threat == "":
		return "none"
	if Ancaman.alat(threat) != alat:
		return "salah"
	_shake = 1.0
	threat_taps_left -= 1
	if threat_taps_left <= 0:
		var id := threat
		threat = ""
		_threat_time = 0.0
		_pop = 1.0
		tooltip_text = ""
		threat_cleared.emit(self, id)
		return "selesai"
	return "kena"

func _mati(): # Mengubah status menjadi mati, mencatat penyebab, membersihkan kebutuhan/ancaman, dan memancarkan died.
	last_threat = threat
	var id := threat
	threat = ""
	need = ""
	state = ST_DEAD
	dead_time = 0.0
	tooltip_text = "Tanaman mati - cabut dengan Sekop"
	died.emit(self, id)

# --- GAMBAR ---
func _ellipse(c: Vector2, rx: float, ry: float, rot: float = 0.0) -> PackedVector2Array: # Menghasilkan titik poligon elips untuk gambar prosedural.
	var pts := PackedVector2Array()
	for i in range(18):
		var a := TAU * i / 18.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry).rotated(rot))
	return pts

func _leaf(origin: Vector2, angle: float, length: float, width: float, col: Color): # Menggambar bentuk daun elips berputar.
	var dir := Vector2.RIGHT.rotated(angle)
	var center := origin + dir * length * 0.5
	draw_colored_polygon(_ellipse(center, length * 0.5, width * 0.5, angle), col)

func _sparkle(c: Vector2, s: float, col: Color): # Menggambar kilau bintang 4 sudut (dipakai saat siap panen).
	var k := s * 0.3
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(0, -s), c + Vector2(k, -k), c + Vector2(s, 0), c + Vector2(k, k),
		c + Vector2(0, s), c + Vector2(-k, k), c + Vector2(-s, 0), c + Vector2(-k, -k)
	]), col)

func _draw_bubble(): # Menggambar gelembung indikator kebutuhan air atau kompos di atas tanaman.
	var c := Vector2(size.x * 0.5, 22.0 + sin(_t * 4.0) * 3.0)
	var warna := Color(0.25, 0.6, 0.95) if need == "air" else Color(0.6, 0.4, 0.2)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.97)
	sb.set_corner_radius_all(16)
	sb.set_border_width_all(3)
	sb.border_color = warna
	draw_style_box(sb, Rect2(c - Vector2(24, 22), Vector2(48, 44)))
	draw_colored_polygon(PackedVector2Array([c + Vector2(-7, 21), c + Vector2(7, 21), c + Vector2(0, 32)]), Color(1, 1, 1, 0.97))
	if need == "air":
		var blue := Color(0.3, 0.65, 0.95)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -15), c + Vector2(-9, 3), c + Vector2(9, 3)]), blue)
		draw_circle(c + Vector2(0, 5), 9.0, blue)
		draw_circle(c + Vector2(-3, 3), 2.5, Color(1, 1, 1, 0.85))
	else:
		var brown := Color(0.55, 0.36, 0.18)
		draw_colored_polygon(_ellipse(c + Vector2(0, 5), 12.0, 11.0), brown)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-6, -4), c + Vector2(6, -4), c + Vector2(3, -9), c + Vector2(-3, -9)]), brown.darkened(0.2))
		_leaf(c + Vector2(1, -8), deg_to_rad(-60.0), 14.0, 7.0, Color(0.3, 0.7, 0.25))

func _draw(): # Menggambar overlay 2D: ancaman, gelembung, bar tumbuh/kesehatan, teks "Panen!", atau status mati.
	var w := size.x
	var h := size.y
	var goyang := Vector2(sin(_t * 70.0) * _shake * 5.0, 0.0)
	if state == ST_DEAD:
		_draw_mati()
		return

	# Hama / penyakit / gulma yang sedang menyerang
	if state == ST_GROWING and threat != "":
		draw_set_transform(BASE + goyang, 0.0, Vector2.ONE)
		_draw_ancaman()
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Gelembung: ancaman lebih penting daripada kebutuhan siram / kompos
	if state == ST_GROWING and threat != "":
		_draw_bubble_ancaman()
	elif state == ST_GROWING and need != "":
		_draw_bubble()

	# Bar pertumbuhan
	if state == ST_GROWING:
		var bar := Rect2(w * 0.18, h - 11.0, w * 0.64, 7.0)
		draw_rect(bar, Color(0, 0, 0, 0.55))
		var fill := Color(0.45, 0.85, 0.3)
		if need != "":
			fill = Color(1.0, 0.65, 0.2)
		elif boosted:
			fill = Color(1.0, 0.85, 0.25)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * growth, bar.size.y)), fill)
		draw_rect(bar, Color(1, 1, 1, 0.8), false, 1.5)
		# Bar kesehatan (muncul saat diserang atau belum pulih)
		if threat != "" or health < 0.999:
			var hb := Rect2(w * 0.18, h - 21.0, w * 0.64, 7.0)
			draw_rect(hb, Color(0, 0, 0, 0.55))
			draw_rect(Rect2(hb.position, Vector2(hb.size.x * health, hb.size.y)), Color(0.9, 0.15, 0.15).lerp(Color(0.3, 0.85, 0.3), health))
			draw_rect(hb, Color(1, 1, 1, 0.8), false, 1.5)

	# Siap panen
	if state == ST_RIPE:
		for i in range(3):
			var pos: Vector2 = [Vector2(w * 0.12, h * 0.4), Vector2(w * 0.88, h * 0.42), Vector2(w * 0.72, h * 0.2)][i]
			_sparkle(pos, 4.0 + 4.0 * absf(sin(_t * 3.0 + i * 1.7)), Color(1, 0.92, 0.35))
		var f := ThemeDB.fallback_font
		var tp := Vector2(0, 22.0 + sin(_t * 5.0) * 3.0)
		draw_string_outline(f, tp, "Panen!", HORIZONTAL_ALIGNMENT_CENTER, w, 22, 6, Color(0, 0, 0))
		draw_string(f, tp, "Panen!", HORIZONTAL_ALIGNMENT_CENTER, w, 22, Color(1, 0.95, 0.4))

func _draw_bubble_ancaman(): # Menggambar gelembung peringatan ancaman (ikon hama, penyakit, atau gulma).
	var c := Vector2(size.x * 0.5, 22.0 + sin(_t * 7.0) * 3.0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 0.96, 0.9, 0.98)
	sb.set_corner_radius_all(16)
	sb.set_border_width_all(3)
	sb.border_color = Color(0.85, 0.12, 0.12)
	draw_style_box(sb, Rect2(c - Vector2(24, 22), Vector2(48, 44)))
	draw_colored_polygon(PackedVector2Array([c + Vector2(-7, 21), c + Vector2(7, 21), c + Vector2(0, 32)]), Color(1, 0.96, 0.9, 0.98))
	var red := Color(0.85, 0.12, 0.12)
	var f := ThemeDB.fallback_font
	match Ancaman.jenis(threat):
		"hama":
			# gambar kumbang kecil
			draw_colored_polygon(_ellipse(c + Vector2(0, 2), 10.0, 12.0), red)
			draw_circle(c + Vector2(0, -10), 5.0, red.darkened(0.3))
			for k in [-1.0, 1.0]:
				draw_line(c + Vector2(k * 9, -2), c + Vector2(k * 16, -6), red.darkened(0.3), 2.0)
				draw_line(c + Vector2(k * 9, 4), c + Vector2(k * 16, 6), red.darkened(0.3), 2.0)
				draw_line(c + Vector2(k * 3, -14), c + Vector2(k * 7, -19), red.darkened(0.3), 1.5)
		"penyakit":
			# gambar daun berbercak
			_leaf(c + Vector2(-12, 8), deg_to_rad(-45.0), 26.0, 16.0, Color(0.4, 0.7, 0.3))
			for sp in [Vector2(-3, -2), Vector2(3, -8), Vector2(5, 0)]:
				draw_circle(c + sp, 3.2, Color(0.45, 0.2, 0.1))
		_:
			# gambar rumput liar
			for k in range(5):
				var ang := deg_to_rad(-90.0 + (k - 2) * 20.0)
				draw_line(c + Vector2(0, 12), c + Vector2(0, 12) + Vector2.RIGHT.rotated(ang) * 24.0, Color(0.35, 0.65, 0.2), 3.0)

# Gambar hama / bercak penyakit / gulma di tanaman (titik asal = pangkal tanaman)
func _draw_ancaman(): # Memilih gambar ancaman sesuai jenisnya (gulma, bercak penyakit, atau hama).
	var info := Ancaman.info(threat)
	var g := growth
	var tinggi := lerpf(14.0, 50.0, g)
	match String(info["jenis"]):
		"gulma":
			for k in range(14):
				var sisi := -1.0 if k % 2 == 0 else 1.0
				var x0 := sisi * (10.0 + float(k) * 1.6)
				var tinggi_g := 14.0 + float((k * 7) % 13)
				var goyang := sin(_t * 2.0 + k) * 3.0
				var warna := Color(0.55, 0.8, 0.25) if k % 3 == 0 else Color(0.35, 0.65, 0.2)
				draw_line(Vector2(x0, 4), Vector2(x0 + sisi * 6.0 + goyang, 4 - tinggi_g), warna, 2.6)
				draw_line(Vector2(x0, 4), Vector2(x0 - sisi * 3.0 + goyang, 4 - tinggi_g * 0.75), warna.darkened(0.15), 2.2)
		"penyakit":
			var warna: Color = info["bercak"]
			for k in range(8):
				var px := sin(float(k) * 2.4) * (8.0 + 12.0 * g)
				var py := -tinggi * (0.25 + 0.09 * float(k))
				var r := 3.0 + float(k % 3) * 1.2
				draw_circle(Vector2(px, py), r + 1.2, warna.darkened(0.35))
				draw_circle(Vector2(px, py), r, warna)
		_:
			_draw_hama(String(info["visual"]), tinggi)

func _draw_hama(jenis: String, tinggi: float): # Menggambar visual spesifik tiap hama (ulat, kutu, lalat, wereng, siput, tikus, belalang, uret).
	var c := Vector2(6.0, -tinggi * 0.7)
	match jenis:
		"ulat":
			for i in range(6, -1, -1):
				var p := c + Vector2(float(i) * 6.0 - 18.0, sin(_t * 7.0 + float(i) * 0.9) * 2.5)
				var col := Color(0.55, 0.82, 0.2) if i % 2 == 0 else Color(0.4, 0.7, 0.15)
				if i == 0:
					col = Color(0.9, 0.5, 0.15)
				draw_circle(p, 5.2 if i > 0 else 5.8, Color(0.12, 0.25, 0.05))
				draw_circle(p, 4.4 if i > 0 else 5.0, col)
			var h := c + Vector2(-18.0, sin(_t * 7.0) * 2.5)
			draw_circle(h + Vector2(-1.5, -1.5), 1.3, Color.WHITE)
			draw_circle(h + Vector2(2.0, -1.5), 1.3, Color.WHITE)
			draw_circle(h + Vector2(-1.5, -1.5), 0.6, Color.BLACK)
			draw_circle(h + Vector2(2.0, -1.5), 0.6, Color.BLACK)
		"kutu":
			for k in range(12):
				var p := c + Vector2(sin(float(k) * 1.9) * 15.0, cos(float(k) * 2.7) * 9.0 + sin(_t * 3.0 + k) * 0.8)
				draw_circle(p, 3.6, Color(0.1, 0.18, 0.05))
				draw_circle(p, 2.9, Color(0.55, 0.78, 0.2) if k % 3 else Color(0.85, 0.85, 0.5))
		"lalat":
			for k in range(3):
				var p := c + Vector2(cos(_t * 2.2 + float(k) * 2.1) * 20.0, sin(_t * 3.1 + float(k) * 2.1) * 12.0 - 4.0)
				var kepak := absf(sin(_t * 30.0 + k)) * 5.0 + 2.0
				draw_colored_polygon(_ellipse(p + Vector2(-3, -4), 3.0, kepak), Color(0.9, 0.95, 1.0, 0.75))
				draw_colored_polygon(_ellipse(p + Vector2(3, -4), 3.0, kepak), Color(0.9, 0.95, 1.0, 0.75))
				draw_colored_polygon(_ellipse(p, 4.5, 3.2), Color(0.15, 0.12, 0.1))
				draw_circle(p + Vector2(4, -1), 2.4, Color(0.55, 0.1, 0.1))
		"wereng":
			for k in range(6):
				var loncat := absf(sin(_t * 3.0 + float(k) * 1.3)) * 5.0
				var p := Vector2(-14.0 + float(k) * 5.5, -8.0 - float(k % 3) * 9.0 - loncat)
				draw_colored_polygon(_ellipse(p, 4.5, 2.6), Color(0.5, 0.33, 0.14))
				draw_line(p, p + Vector2(-5, 4), Color(0.3, 0.2, 0.08), 1.2)
				draw_line(p, p + Vector2(5, 4), Color(0.3, 0.2, 0.08), 1.2)
		"siput":
			var p := Vector2(-4.0 + sin(_t * 0.8) * 8.0, -2.0)
			draw_colored_polygon(_ellipse(p + Vector2(6, 2), 14.0, 4.5), Color(0.82, 0.78, 0.6))
			draw_circle(p + Vector2(-2, -5), 9.0, Color(0.62, 0.4, 0.18))
			draw_arc(p + Vector2(-2, -5), 5.0, 0.4, 5.6, 12, Color(0.4, 0.24, 0.1), 2.0)
			draw_line(p + Vector2(18, 0), p + Vector2(23, -8), Color(0.82, 0.78, 0.6), 2.0)
			draw_line(p + Vector2(15, 0), p + Vector2(18, -9), Color(0.82, 0.78, 0.6), 2.0)
		"tikus":
			var p := Vector2(24.0, -9.0 - absf(sin(_t * 5.0)) * 1.5)
			draw_colored_polygon(_ellipse(p, 14.0, 8.5), Color(0.5, 0.5, 0.55))
			draw_colored_polygon(_ellipse(p + Vector2(-13, 1), 7.0, 6.0), Color(0.55, 0.55, 0.6))
			draw_circle(p + Vector2(-12, -6), 3.6, Color(0.9, 0.6, 0.65))
			draw_circle(p + Vector2(-17, 1), 1.8, Color(0.95, 0.5, 0.55))
			draw_circle(p + Vector2(-14, -1), 1.2, Color.BLACK)
			draw_arc(p + Vector2(14, 2), 9.0, -1.2, 1.6, 12, Color(0.85, 0.6, 0.65), 2.0)
		"belalang":
			var p := c + Vector2(8.0, 12.0 - absf(sin(_t * 2.5)) * 8.0)
			draw_colored_polygon(_ellipse(p, 12.0, 4.0, -0.15), Color(0.45, 0.75, 0.2))
			draw_circle(p + Vector2(-11, -1), 4.0, Color(0.5, 0.8, 0.25))
			draw_circle(p + Vector2(-12, -2), 1.1, Color.BLACK)
			draw_line(p + Vector2(2, 2), p + Vector2(8, -8), Color(0.3, 0.55, 0.12), 2.0)
			draw_line(p + Vector2(8, -8), p + Vector2(15, 5), Color(0.3, 0.55, 0.12), 2.0)
			draw_line(p + Vector2(-4, 3), p + Vector2(-6, 8), Color(0.3, 0.55, 0.12), 1.5)
		"uret":
			var p := Vector2(-18.0, -4.0)
			draw_arc(p, 8.0, deg_to_rad(40.0), deg_to_rad(330.0), 16, Color(0.95, 0.9, 0.75), 8.0)
			draw_arc(p, 8.0, deg_to_rad(40.0), deg_to_rad(330.0), 16, Color(0.75, 0.68, 0.5), 1.5)
			draw_circle(p + Vector2(7, -4), 4.2, Color(0.55, 0.3, 0.12))
		_:
			draw_circle(c, 5.0, Color(0.3, 0.2, 0.1))

# Tanaman mati: layu kecoklatan (cabut dengan Sekop)
func _draw_mati(): # Menggambar tanda silang merah, label "Mati", dan lalat di atas tanaman mati.
	# silang merah: tanda tanaman ini sudah tidak bisa diselamatkan
	var x := BASE + Vector2(0, -52)
	draw_line(x + Vector2(-9, -9), x + Vector2(9, 9), Color(0.85, 0.15, 0.15), 5.0)
	draw_line(x + Vector2(-9, 9), x + Vector2(9, -9), Color(0.85, 0.15, 0.15), 5.0)
	var f := ThemeDB.fallback_font
	var tp := Vector2(0, 28.0 + sin(_t * 3.0) * 2.0)
	draw_string_outline(f, tp, "Mati", HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, 6, Color(0, 0, 0))
	draw_string(f, tp, "Mati", HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, Color(0.95, 0.8, 0.8))
	# Lalat berputar di atas tanaman yang mati
	for k in range(3):
		var p := BASE + Vector2(cos(_t * 2.0 + float(k) * 2.1) * 22.0, -30.0 + sin(_t * 2.6 + float(k)) * 8.0)
		draw_circle(p, 2.0, Color(0.1, 0.1, 0.1))

# Mengatur node Tanah, Cincin, dan Foto. Gambarnya bisa diganti di scenes/foto/Tanaman.tscn
func _atur_foto(): # Menyinkronkan warna tanah/layu, hover, goyangan, skala, dan frame animasi tanaman.
	var tanah_warna := soil_base.lightened(0.05)
	if _wet > 0.0:
		tanah_warna = tanah_warna.darkened(0.3) # lebih gelap setelah disiram
	var layu := Color.WHITE
	if state == ST_GROWING:
		layu = Color.WHITE.lerp(Color(0.85, 0.7, 0.45), (1.0 - health) * 0.8)
	tanah.self_modulate = tanah_warna * layu
	foto.self_modulate = layu
	$Cincin.visible = _hover

	var goyang := sin(_t * 70.0) * _shake * 5.0 + sin(_t * 2.0 + position.x * 0.01) * 1.5 * (0.3 + growth)
	var besar := 1.0 + 0.3 * _pop # efek "membal" saat ditanam / dirawat
	if state == ST_DEAD:
		foto.animation = "mati"
		goyang = 0.0
		besar = 1.0
	elif growth < 0.04 and state == ST_GROWING:
		foto.animation = "benih"
	else:
		foto.animation = crop
		for i in BATAS_TAHAP.size():
			if growth >= BATAS_TAHAP[i]:
				foto.frame = i
	foto.position = BASE + Vector2(goyang, 0)
	foto.scale = Vector2(0.5, 0.5) * besar
