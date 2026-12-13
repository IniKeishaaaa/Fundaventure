class_name InventoryPopup
extends ModalPanel
## Inventory run (GDD "In dungeon player information"): drawing tool per slot, kartu di deck,
## Ink Droplet, dan HP. Ditutup dengan tombol Tutup atau Esc.


func setup(inventory: RunInventory) -> void:
	var root := open_frame("Inventory", 50)
	root.add_child(make_label("HP %d/%d   -   Ink Droplet %d   -   Pola: %s" % [
		RunState.hp, RunState.max_hp, inventory.droplets, ", ".join(_shape_names())], 18, MUTED, true))

	root.add_child(make_label("Drawing Tool (%d/%d slot)" % [inventory.used_slots(), inventory.max_slots], 22))
	var slots := HBoxContainer.new()
	slots.add_theme_constant_override("separation", 12)
	root.add_child(slots)
	var owned := inventory.owned_tools()
	for i in inventory.max_slots:
		if i < owned.size():
			var ui := ToolCardUI.new()
			ui.setup(owned[i], "", inventory.stacks(owned[i].id))
			slots.add_child(ui)
		else:
			var empty := PanelContainer.new()
			empty.custom_minimum_size = ToolCardUI.BOX_SIZE
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(1, 1, 1, 0.05)
			sb.border_color = Color(1, 1, 1, 0.2)
			sb.set_border_width_all(2)
			sb.set_corner_radius_all(10)
			empty.add_theme_stylebox_override("panel", sb)
			var l := make_label("Slot kosong", 16, MUTED, true)
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			empty.add_child(l)
			slots.add_child(empty)

	root.add_child(make_label("Kartu di deck: %d (tanpa batas)" % inventory.deck.size(), 22))
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 16)
	root.add_child(buttons)
	var deck_btn := make_button("Lihat Semua Kartu", Vector2(220, 44), 18)
	deck_btn.pressed.connect(func():
		var p := PilePopup.new()
		get_parent().add_child(p)
		p.setup("Deck run", inventory.deck, "Semua kartu yang kamu bawa di run ini")
		p.z_index = 60)
	buttons.add_child(deck_btn)
	var close_btn := make_button("Tutup", Vector2(160, 44), 18)
	close_btn.pressed.connect(close)
	buttons.add_child(close_btn)


func _shape_names() -> Array[String]:
	const NAMES := {"line": "Garis", "square": "Kotak", "triangle": "Segitiga", "circle": "Lingkaran"}
	var list: Array[String] = []
	for s in RunState.shapes:
		list.append(NAMES.get(s, s))
	return list


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
