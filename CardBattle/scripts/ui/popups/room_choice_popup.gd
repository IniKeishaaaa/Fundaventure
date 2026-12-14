class_name RoomChoicePopup
extends ModalPanel
## Sementara (sebelum sistem map selesai): setelah battle, pemain memilih room berikutnya.

signal chosen(room_type: RoomConfig.Type)
signal inventory_requested


func setup() -> void:
	var root := open_frame("Pilih room berikutnya")
	root.add_child(make_label("HP Nira %d/%d   -   Ink Droplet %d   -   Battle dimenangkan: %d" % [
		RunState.hp, RunState.max_hp, RunState.inventory.droplets, RunState.battles_won], 18, MUTED, true))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	root.add_child(row)
	for t in [RoomConfig.Type.NORMAL, RoomConfig.Type.ELITE, RoomConfig.Type.BOSS]:
		var room := RunState.room_config(t)
		var b := Button.new()
		b.custom_minimum_size = Vector2(280, 200)
		b.focus_mode = Control.FOCUS_NONE
		var box := VBoxContainer.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		box.offset_left = 14
		box.offset_right = -14
		box.offset_top = 12
		box.offset_bottom = -12
		b.add_child(box)
		var title := make_label(room.display_name, 26, [Color(0.8, 0.9, 1.0), Color(1.0, 0.75, 0.4), Color(1.0, 0.45, 0.45)][t], true)
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(title)
		var desc := make_label(room.description, 16, Color(0.9, 0.9, 0.9), true)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(desc)
		b.pressed.connect(func():
			chosen.emit(t)
			close())
		row.add_child(b)
	var inv := make_button("Lihat Inventory", Vector2(220, 42), 18)
	inv.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	inv.pressed.connect(func(): inventory_requested.emit())
	root.add_child(inv)
