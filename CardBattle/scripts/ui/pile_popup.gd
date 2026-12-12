class_name PilePopup
extends Control
# Popup daftar kartu dalam satu pile (Card in deck, Discard pile, atau Fundalized).
# Pakai: var p := PilePopup.new(); add_child(p); p.setup("Card in deck", cards, "catatan")
# Ditutup dengan tombol Tutup, klik area gelap, atau tombol Esc.

const COLUMNS := 8
const CARD_GAP := 12

signal closed


func setup(title_text: String, cards: Array, note: String = "", sort_cards: bool = true) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 45
	mouse_filter = Control.MOUSE_FILTER_STOP

	# Latar gelap, klik di luar panel menutup popup
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_close())
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.13, 0.11, 0.18, 0.97)
	style.border_color = Color(0.85, 0.75, 0.5)
	style.set_border_width_all(3)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	panel.add_child(root)

	var title := Label.new()
	title.text = "%s (%d)" % [title_text, cards.size()]
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	root.add_child(title)

	if note != "":
		var note_label := Label.new()
		note_label.text = note
		note_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		note_label.modulate = Color(1, 1, 1, 0.65)
		root.add_child(note_label)

	var list: Array = cards.duplicate()
	if sort_cards:
		# Diurutkan (bukan urutan tarik) supaya isi deck tidak bisa ditebak
		list.sort_custom(func(a: CardData, b: CardData) -> bool:
			if a.type != b.type:
				return a.type < b.type
			if a.display_name != b.display_name:
				return a.display_name < b.display_name
			return a.ink_cost < b.ink_cost)

	var vp := get_viewport_rect().size
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var width := COLUMNS * (CardUI.CARD_SIZE.x + CARD_GAP) + 20.0
	var rows := ceili(float(maxi(1, list.size())) / COLUMNS)
	var content_h := rows * (CardUI.CARD_SIZE.y + CARD_GAP) + 10.0
	scroll.custom_minimum_size = Vector2(width, minf(content_h, vp.y - 200.0))
	root.add_child(scroll)

	if list.is_empty():
		var empty := Label.new()
		empty.text = "Belum ada kartu"
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		empty.custom_minimum_size = Vector2(width, 120)
		empty.add_theme_font_size_override("font_size", 22)
		scroll.add_child(empty)
	else:
		var grid := GridContainer.new()
		grid.columns = COLUMNS
		grid.add_theme_constant_override("h_separation", CARD_GAP)
		grid.add_theme_constant_override("v_separation", CARD_GAP)
		scroll.add_child(grid)
		for c in list:
			var ui := CardUI.new()
			ui.setup(c, true)
			ui.mouse_filter = Control.MOUSE_FILTER_PASS   # hanya untuk dilihat (tooltip), tidak bisa dimainkan
			grid.add_child(ui)

	var close := Button.new()
	close.text = "Tutup"
	close.custom_minimum_size = Vector2(160, 40)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(_close)
	root.add_child(close)


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	closed.emit()
	queue_free()
