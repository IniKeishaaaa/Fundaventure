extends Control

## Menu awal minimal agar proyek dapat dijalankan dari project.godot.
## Sistem pemilihan pola lanjutan dapat ditambahkan tanpa mengubah battle controller.

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 18)
	center.add_child(layout)

	var title := Label.new()
	title.text = "FUNDAVENTURE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 42)
	layout.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "A drawing-based deckbuilding adventure"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(subtitle)

	var start := Button.new()
	start.text = "Mulai"
	start.custom_minimum_size = Vector2(220, 56)
	start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start.pressed.connect(_start_run)
	layout.add_child(start)


func _start_run() -> void:
	GameAssets.selected_shapes = ["line", "square", "triangle", "circle"]
	GameAssets.shapes_chosen = true
	get_tree().change_scene_to_file("res://scenes/battle/battle.tscn")
