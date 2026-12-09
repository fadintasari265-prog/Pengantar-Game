extends TextureRect

# Membuat gambar latar selalu memenuhi seluruh jendela (saat maximize / minimize / resize),
# walaupun parent-nya hanya berukuran area desain 1152x648.
# Node top_level akan digambar di ATAS parent-nya, jadi z_index dibuat sangat negatif
# (tidak relatif) agar latar tetap berada di paling belakang.

func _ready():
	top_level = true
	z_as_relative = false
	z_index = -100
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	get_viewport().size_changed.connect(_fit)
	_fit()

func _fit():
	position = Vector2.ZERO
	size = get_viewport_rect().size
