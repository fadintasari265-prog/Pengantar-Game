extends Resource # Menjadikan skrip ini tipe Resource kustom (.tres) agar data terpisah dari kode.

# Data permainan. Ubah isinya lewat Inspector (klik file .tres). # Petunjuk edit nilai resource langsung di Inspector.
@export var isi: Dictionary = {} # Menyimpan data utama pasangan kunci-nilai (default kosong).
@export var npc: Array = [] 
@export var resep: Array = [] 
@export var kategori: Array = []
@export var skill: Array = [] 
