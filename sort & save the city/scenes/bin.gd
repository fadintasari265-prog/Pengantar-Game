extends Area2D

@export var bin_type: String = "organic"

func _ready():
	add_to_group("bins")
