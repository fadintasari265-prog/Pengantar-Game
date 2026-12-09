extends Node

# Node ini berjalan terus (process_mode = Always) agar bisa menangkap ESC saat game dijeda.
func _unhandled_input(event):
	if event.is_action_pressed("ui_cancel"):
		var main = get_tree().get_first_node_in_group("main_scene")
		if main and main.has_method("toggle_pause"):
			main.toggle_pause()
			get_viewport().set_input_as_handled()
