extends Area2D

@export var trash_type: String = "organic"
@export var tinggi_lompat: float = 12.0
@export var jeda_lompat: float = 2.2

# Pakai jalur aman agar tidak crash jika nama node gambar berbeda
@onready var sprite_visual = get_node_or_null("Sprite2D")

var is_dragging: bool = false
var original_position: Vector2 = Vector2.ZERO
var sprite_base_position: Vector2 = Vector2.ZERO
var sprite_base_scale: Vector2 = Vector2.ONE
var drag_offset: Vector2 = Vector2.ZERO
var jump_tween: Tween

func _ready():
	original_position = position
	if sprite_visual:
		sprite_base_position = sprite_visual.position
		sprite_base_scale = sprite_visual.scale
		
	add_to_group("trash")
	if not input_event.is_connected(_on_input_event):
		input_event.connect(_on_input_event)
	
	mulai_lompat_berulang()

func _on_input_event(_viewport, event, _shape_idx):
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			is_dragging = true
			drag_offset = global_position - get_global_mouse_position()
			hentikan_lompat()
		elif is_dragging:
			is_dragging = false
			check_drop_on_bin()

func _input(event):
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if is_dragging:
			is_dragging = false
			check_drop_on_bin()

func _process(_delta):
	if is_dragging:
		global_position = get_global_mouse_position() + drag_offset

func check_drop_on_bin():
	var overlapping_areas = get_overlapping_areas()
	var dropped_on_bin = false
	
	for area in overlapping_areas:
		if area.is_in_group("bins"):
			dropped_on_bin = true
			MainGame.check_trash(self, area.bin_type)
			break
			
	if not dropped_on_bin:
		position = original_position
		mulai_lompat_berulang()

# --- EFEK MELOMPAT-LOMPAT ---
func mulai_lompat_berulang():
	if not sprite_visual or not is_instance_valid(sprite_visual) or is_dragging:
		return
		
	if jump_tween and jump_tween.is_valid():
		jump_tween.kill()
		
	sprite_visual.position = sprite_base_position
	sprite_visual.scale = sprite_base_scale
	
	await get_tree().create_timer(randf_range(0.0, 0.8)).timeout
	if not is_inside_tree() or is_dragging or not is_instance_valid(sprite_visual):
		return
		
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

func hentikan_lompat():
	if jump_tween and jump_tween.is_valid():
		jump_tween.kill()
	if sprite_visual and is_instance_valid(sprite_visual):
		sprite_visual.position = sprite_base_position
		sprite_visual.scale = sprite_base_scale
