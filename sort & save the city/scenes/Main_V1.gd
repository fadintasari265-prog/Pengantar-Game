extends Node2D 

const PATH_DIALOG_V2 := "res://scenes/Dialog_V2.tscn"
const PATH_KEBUN := "res://scenes/KebunV2.tscn"
const DESIGN_SIZE := Vector2(1152, 648) # Ukuran desain referensi layar.
const POS_AWAL := Vector2(1085, 50)          # ikon petunjuk (tertutup)
const POS_TERBUKA := Vector2(200, 140)       # ikon petunjuk (terbuka)
const POS_KATEGORI := Vector2(1033, 101) # Posisi label kategori.
const POS_INFO := Vector2(170, 70) # Posisi panel info/petunjuk.

# Kekuatan skill untuk level 0, 1, 2, 3
const LAMA_AKTIF := 8.0                      # Durasi aktif efek skill.
const MAGNET_RADIUS := [0.0, 160.0, 220.0, 300.0] # Jangkauan tarik magnet per level skill.
const REM_LOMPATAN := [1.0, 0.6, 0.3, 0.0]   # 1 = normal, 0 = diam

var elapsed_time := 0.0 # Waktu bermain yang terhitung (detik).
var is_info_open := false # Status apakah panel petunjuk sedang terbuka.
var sorot_cd := 0.0 # Sisa cooldown skill Sorot.
var cd := {"magnet": 0.0, "perlambat": 0.0}       # sisa cooldown 
var aktif := {"magnet": 0.0, "perlambat": 0.0}    # sisa waktu aktif
var _paused_sebelum_toko := false # Menyimpan status pause sebelum membuka toko skill.
var _popup_tween: Tween # Tween animasi popup peringatan salah kategori.
var _finger_tween: Tween # Tween animasi telunjuk pada peringatan.
var _lompatan_asli := {}                     # tinggi & jeda lompat sebelum skill Rem


func _ready(): # Memulai musik, reset state MainGame, menghubungkan tombol, menerapkan skill, dan mengatur layout.
	Suara.musik("game1")
	add_to_group("main_scene")
	get_tree().paused = false
	sorot_cd = 0.0
	MainGame.reset_game()
	_hubungkan_tombol()
	_terapkan_skill()
	_atur_layout()
	get_viewport().size_changed.connect(_atur_layout)


func _hubungkan_tombol(): # Menghubungkan seluruh sinyal UI
	%PauseButton.pressed.connect(toggle_pause)
	%ResumeButton.pressed.connect(toggle_pause)
	%RestartButton.pressed.connect(_main_lagi)
	$UI/GameOverPanel/CenterContainer/VBoxContainer/Button.pressed.connect(_main_lagi)
	$UI/WinPanel/CenterContainer/VBoxContainer/Button.pressed.connect(_main_lagi)
	$UI/WinPanel/CenterContainer/VBoxContainer/NextButton.pressed.connect(_lanjut_cerita)
	%SampahImage.pressed.connect(_toggle_info_panel)
	%NextButton.pressed.connect(tutup_info_panel)
	%TombolSkill.pressed.connect(_buka_toko)
	%TokoSkill.ditutup.connect(_toko_ditutup)
	%TokoSkill.skill_berubah.connect(_terapkan_skill)
	%TombolKebun.pressed.connect(_kembali_ke_kebun)
	# Tombol kembali ke V2 hanya muncul kalau pemain datang dari V2
	%TombolKebun.visible = MainGame.dari_kebun
	%Baca.pressed.connect(_tutup_peringatan.bind(true))
	%Lewati.pressed.connect(_tutup_peringatan.bind(false))
	$UI/PausePanel/CenterContainer/VBoxContainer.add_child(Suara.buat_tombol_suara())
	%InfoPanel.hide()
	%PopupInfo.hide()
	%GameOverPanel.hide()
	$UI/WinPanel.process_mode = Node.PROCESS_MODE_ALWAYS
	%GameOverPanel.process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float): # Memperbarui cooldown/durasi skill, timer permainan, dan mengaktifkan tombol Lanjut setelah scroll habis.
	_hitung_skill(delta)
	if sorot_cd > 0.0:
		sorot_cd = maxf(sorot_cd - delta, 0.0)
		_perbarui_info_skill()
	if not MainGame.game_over and not MainGame.game_won and not is_info_open:
		elapsed_time += delta
	var total := int(elapsed_time)
	%TimerLabel.text = "Waktu: %02d:%02d" % [total / 60, total % 60]
	# Tombol Lanjut baru aktif setelah petunjuk dibaca sampai bawah
	if is_info_open and %NextButton.disabled:
		var sb: VScrollBar = %InfoTextLabel.get_v_scroll_bar()
		if sb.max_value > 0.0 and sb.value >= sb.max_value - sb.page - 10:
			%NextButton.disabled = false
			%NextButton.text = "Lanjut >"


# ---------- TOKO SKILL & EFEKNYA ----------
func _buka_toko(): # Melepas drag aktif, menjeda game, lalu membuka toko skill.
	if %TokoSkill.visible or %PanelPeringatan.visible or MainGame.game_over or MainGame.game_won:
		return
	_paused_sebelum_toko = get_tree().paused
	_lepas_semua_drag()
	get_tree().paused = true
	%TokoSkill.buka()


func _toko_ditutup(): # Mengembalikan status pause sesuai kondisi sebelum toko dibuka.
	get_tree().paused = _paused_sebelum_toko


func _terapkan_skill(): # Menerapkan efek radius Magnet dan perlambatan lompatan Rem ke semua item sampah aktif.
	# Magnet menyala selama tidak cooldown, Rem hanya selama aktif
	var magnet: int = MainGame.level_skill("magnet") if cd["magnet"] <= 0.0 else 0
	var rem: int = MainGame.level_skill("perlambat") if aktif["perlambat"] > 0.0 else 0
	for item in get_tree().get_nodes_in_group("trash"):
		item.radius_magnet = MAGNET_RADIUS[magnet]
		if not _lompatan_asli.has(item):
			_lompatan_asli[item] = Vector2(item.tinggi_lompat, item.jeda_lompat)
		var asli: Vector2 = _lompatan_asli[item]
		var tinggi: float = asli.x * REM_LOMPATAN[rem]
		if not is_equal_approx(item.tinggi_lompat, tinggi):
			item.tinggi_lompat = tinggi
			item.jeda_lompat = asli.y * (1.0 + rem)
			item.mulai_lompat_berulang()
	_perbarui_info_skill()


# Skill berjalan sendiri: Rem langsung aktif, Magnet menunggu sampai dipakai
func _hitung_skill(delta: float): # Mengelola transisi durasi aktif dan cooldown skill Magnet serta Perlambat.
	for kunci in cd:
		var lv: int = MainGame.level_skill(kunci)
		if aktif[kunci] > 0.0:
			aktif[kunci] = maxf(aktif[kunci] - delta, 0.0)
			if aktif[kunci] == 0.0:
				cd[kunci] = MainGame.SKILL_JEDA[lv]
				_terapkan_skill()
		elif cd[kunci] > 0.0:
			cd[kunci] = maxf(cd[kunci] - delta, 0.0)
			if cd[kunci] == 0.0:
				_terapkan_skill()
		elif kunci == "perlambat" and lv > 0:
			aktif[kunci] = LAMA_AKTIF
			_terapkan_skill()


# Dipanggil trash_item.gd saat magnet menarik sampah
func magnet_dipakai(): # Mengaktifkan timer durasi Magnet saat pertama kali menarik sampah.
	if aktif["magnet"] <= 0.0:
		aktif["magnet"] = LAMA_AKTIF


# Penjelasan di sisi kiri: hanya skill yang bisa dipakai, hilang saat cooldown
func _perbarui_info_skill(): # Mengatur visibilitas indikator skill siap pakai/aktif di HUD.
	%InfoSorot.visible = MainGame.level_skill("sorot") > 0 and sorot_cd <= 0.0
	%InfoMagnet.visible = MainGame.level_skill("magnet") > 0 and cd["magnet"] <= 0.0
	%InfoRem.visible = aktif["perlambat"] > 0.0


# Dipanggil oleh tong sampah saat diklik (bin.gd)
func aktifkan_sorot(bin: Node): # Menyorot sampah yang cocok dengan tong, memicu kedip & SFX, lalu memulai cooldown Sorot.
	var lv: int = MainGame.level_skill("sorot")
	if lv <= 0 or sorot_cd > 0.0 or get_tree().paused or MainGame.game_over or MainGame.game_won:
		return
	var jumlah := 0
	for item in get_tree().get_nodes_in_group("trash"):
		if item.trash_type == bin.bin_type:
			item.sorot(MainGame.SOROT_DURASI[lv])
			jumlah += 1
	if jumlah > 0:
		sorot_cd = MainGame.SKILL_JEDA[lv]
		bin.kedip(2)
		Suara.sfx("sorot")
		_perbarui_info_skill()


# ---------- JEDA, MENANG, KALAH ----------
func toggle_pause(): # Mengaktifkan/menonaktifkan pause game dan menampilkan panel pause.
	if %PanelPeringatan.visible or %TokoSkill.visible or MainGame.game_over or MainGame.game_won:
		return
	var akan_pause: bool = not get_tree().paused
	if akan_pause:
		_lepas_semua_drag()
	get_tree().paused = akan_pause
	%PausePanel.visible = akan_pause
	%PauseButton.visible = not akan_pause


func _lepas_semua_drag(): # Mengembalikan posisi sampah yang sedang di-drag dan melanjutkan lompatannya.
	for item in get_tree().get_nodes_in_group("trash"):
		if item.is_dragging:
			item.is_dragging = false
			item.position = item.original_position
			item.mulai_lompat_berulang()


func _main_lagi(): # Menyimpan data MainGame dan memuat ulang scene V1.
	get_tree().paused = false
	MainGame.simpan()
	get_tree().reload_current_scene()


func _lanjut_cerita(): # Mereset flag menang/kalah, menyimpan, lalu pindah ke Dialog_V2.tscn.
	get_tree().paused = false
	MainGame.game_over = false
	MainGame.game_won = false
	MainGame.simpan()
	get_tree().change_scene_to_file(PATH_DIALOG_V2)


# Langsung kembali ke V2 tanpa dialog
func _kembali_ke_kebun(): # Mereset flag menang/kalah, menyimpan, lalu langsung pindah ke KebunV2.tscn.
	get_tree().paused = false
	MainGame.game_over = false
	MainGame.game_won = false
	MainGame.simpan()
	get_tree().change_scene_to_file(PATH_KEBUN)


# ---------- PETUNJUK ----------
func _toggle_info_panel(): # Membuka atau menutup panel petunjuk pilah sampah.
	if is_info_open:
		tutup_info_panel()
	else:
		buka_info_panel()


func buka_info_panel(): # Menampilkan panel petunjuk dan mengunci tombol Lanjut sampai user menggulir ke bawah.
	Suara.sfx("page")
	is_info_open = true
	%NextButton.disabled = true
	%NextButton.text = "Baca sampai bawah..."
	%InfoTextLabel.scroll_to_line(0)
	%InfoPanel.show()
	%InfoPanel.modulate.a = 1.0
	%InfoPanel.move_to_front()
	%CategoryLabel.hide()
	_atur_layout()


func tutup_info_panel(): # Menutup panel petunjuk, menampilkan kembali label kategori, dan menata ulang layout.
	is_info_open = false
	%InfoPanel.hide()
	%CategoryLabel.show()
	_atur_layout()


# ---------- PERINGATAN SALAH KATEGORI (dipanggil MainGame) ----------
func tampilkan_peringatan_serius(trash_type: String): # Menampilkan dialog peringatan saat nyawa tersisa 1 dan menjeda game.
	%Telunjuk.hide()
	%PopupInfo.hide()
	$UI/PanelPeringatan/Tengah/Kartu/Isi/Pesan.text = "Ini sampah %s. Hatimu tinggal 1, baca petunjuk?" % trash_type
	%PanelPeringatan.show()
	get_tree().paused = true


func _tutup_peringatan(baca: bool): # Menutup peringatan, melanjutkan game, dan membuka petunjuk jika dipilih.
	%PanelPeringatan.hide()
	get_tree().paused = false
	if baca and not is_info_open:
		buka_info_panel()


func notif_salah_kategori(_trash_type: String = ""): # Memunculkan popup peringatan singkat & animasi telunjuk saat salah buang sampah.
	var layar := get_viewport_rect().size
	var lebar := minf(760.0, layar.x - 40.0)
	%PopupInfo.set_anchors_preset(Control.PRESET_TOP_LEFT)
	%PopupInfo.size = Vector2(lebar, 80.0)
	%PopupInfo.position = Vector2((layar.x - lebar) / 2.0, layar.y * 0.32)
	%PopupInfo.text = "Sampah ini ga seharusnya masuk ke tempat sampah ini!"
	%PopupInfo.show()
	%PopupInfo.modulate.a = 1.0
	if _popup_tween:
		_popup_tween.kill()
	_popup_tween = create_tween()
	_popup_tween.tween_interval(1.8)
	_popup_tween.tween_property(%PopupInfo, "modulate:a", 0.0, 0.4)
	_popup_tween.tween_callback(%PopupInfo.hide)

	# Telunjuk bergoyang di atas pesan
	%Telunjuk.position = Vector2((layar.x - 104.0) / 2.0, %PopupInfo.position.y - 120.0)
	%Telunjuk.rotation = 0.0
	%Telunjuk.modulate.a = 1.0
	%Telunjuk.show()
	if _finger_tween:
		_finger_tween.kill()
	_finger_tween = create_tween()
	for i in 4:
		_finger_tween.tween_property(%Telunjuk, "rotation", 0.38, 0.15)
		_finger_tween.tween_property(%Telunjuk, "rotation", -0.38, 0.15)
	_finger_tween.tween_property(%Telunjuk, "modulate:a", 0.0, 0.4)
	_finger_tween.tween_callback(%Telunjuk.hide)


func _atur_layout(): # Menyesuaikan posisi/skala background, tombol petunjuk, kategori, dan panel info terhadap ukuran layar.
	var layar := get_viewport_rect().size
	var tengah := ((layar - DESIGN_SIZE) / 2.0).max(Vector2.ZERO)
	var kanan := Vector2(maxf(layar.x - DESIGN_SIZE.x, 0.0), 0.0)
	position = tengah
	var tex: Vector2 = $BgKotor.texture.get_size()
	var s := maxf(0.85, maxf(layar.x / tex.x, layar.y / tex.y) * 1.01)
	$BgKotor.scale = Vector2(s, s)
	%SampahImage.position = (POS_TERBUKA + tengah) if is_info_open else (POS_AWAL + kanan)
	%CategoryLabel.position = POS_KATEGORI + kanan
	if is_info_open:
		%InfoPanel.position = POS_INFO + tengah
