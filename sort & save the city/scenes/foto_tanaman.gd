@tool # Menjalankan skrip ini langsung di editor Godot agar pratinjau Panel terlihat saat diedit.
extends Panel # Menjadikan node ini Panel UI yang bisa diberi gaya kotak/bingkai.

# Bingkai foto satu tanaman matang. Ganti "crop" di Inspector untuk melihat tanaman lain.

@export var crop: String = "tomat" # Nama tanaman untuk memilih tekstur.
@export var warna: Color = Color(0.85, 0.22, 0.18) # Warna dasar tema bingkai.
@export var ukuran: float = 60.0 # Ukuran sisi bingkai.

func _ready(): # Dipanggil saat node siap; menerapkan pengaturan awal bingkai dan tanaman.
	atur(crop, warna, ukuran)

func atur(c: String, w: Color, u: float): # Membangun ulang gaya bingkai serta ukuran/posisi gambar tanaman.
	custom_minimum_size = Vector2(u, u) # Menetapkan batas ukuran minimum panel agar tidak mengecil di layout.
	size = Vector2(u, u) # Menetapkan ukuran kotak panel saat ini menjadi persegi u x u.
	var sb := StyleBoxFlat.new() # Membuat gaya kotak datar baru untuk panel.
	sb.bg_color = Color(0.99, 0.97, 0.9) # Mengisi latar belakang bingkai.
	sb.set_corner_radius_all(int(u * 0.26)) # Membulatkan keempat sudut bingkai.
	sb.set_border_width_all(3) # Memberi ketebalan garis tepi 3 piksel di semua sisi.
	sb.border_color = w.darkened(0.15) # Mewarnai garis tepi dengan versi 15% lebih gelap dari warna input.
	add_theme_stylebox_override("panel", sb) # Menerapkan StyleBoxFlat sebagai override tampilan panel ini.
	var skala := u / 105.0 # Menghitung faktor skala relatif terhadap ukuran referensi 105.
	$Gambar.texture = load("res://assets/tanaman/%s_6.png" % c) # Memuat sprite tanaman tahap matang.
	$Gambar.size = Vector2(140, 130) * skala # Menyesuaikan ukuran node $Gambar mengikuti skala bingkai.
	$Gambar.position = Vector2(u * 0.5, u * 0.86) - Vector2(70, 100) * skala # Memposisikan visualnya pas di bingkai.
