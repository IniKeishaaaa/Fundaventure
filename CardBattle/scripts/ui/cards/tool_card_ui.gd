class_name ToolCardUI
extends Button
## Kotak satu drawing tool: nama (warna rarity), rarity, stack, dan deskripsi efek.
## Dipakai di popup reward dan inventory.

const BOX_SIZE := Vector2(240, 230)


## show_desc = false: versi ringkas tanpa deskripsi (toko: deskripsi tampil di panel detail).
func setup(t: DrawingToolData, status_text := "", stacks := 0, show_desc := true) -> void:
	custom_minimum_size = BOX_SIZE
	focus_mode = Control.FOCUS_NONE
	text = ""
	tooltip_text = t.description
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.96, 0.94, 0.88)
	sb.border_color = Rarity.color(t.rarity)
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(10)
	var hover := sb.duplicate() as StyleBoxFlat
	hover.bg_color = Color(1.0, 0.98, 0.9)
	hover.set_border_width_all(6)
	add_theme_stylebox_override("normal", sb)
	add_theme_stylebox_override("hover", hover)
	add_theme_stylebox_override("pressed", hover)
	add_theme_stylebox_override("disabled", sb)

	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 2)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 10
	box.offset_right = -10
	box.offset_top = 8
	box.offset_bottom = -8
	add_child(box)
	var ink := Color(0.1, 0.1, 0.18)
	if t.icon != null:
		var icon := TextureRect.new()
		icon.texture = t.icon
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(0, 62)
		box.add_child(icon)
	var title := ModalPanel.make_label(t.display_name, 20, Rarity.color(t.rarity).darkened(0.35), true)
	box.add_child(title)
	var sub := Rarity.label(t.rarity)
	if t.is_evolved:
		sub += " - Evolve"
	elif t.is_stackable():
		sub += " - Stack %d/%d" % [stacks, t.max_stack] if stacks > 0 else " - Max stack %d" % t.max_stack
	else:
		sub += " - Tidak bisa di-stack"
	box.add_child(ModalPanel.make_label(sub, 14, ink.lightened(0.3), true))
	var desc := ModalPanel.make_label(t.description, 15, ink, true)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if show_desc:
		box.add_child(desc)
	else:
		desc.free()
	if status_text != "":
		box.add_child(ModalPanel.make_label(status_text, 16, Color(0.75, 0.35, 0.1), true))
	for l in box.get_children():
		(l as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
