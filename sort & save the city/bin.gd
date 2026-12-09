extends Area2D

@export_enum("organic", "anorganic", "recycle", "b3") var bin_type: String = "organic"

func _ready():
	
	add_to_group("bins")
