class_name LootPopup
extends Control
# Popup hadiah setelah menang battle (sesuai GDD, bagian "After battle"):
# - Ink droplet : otomatis masuk
# - Drawing tool: tekan Ambil -> langsung masuk ke koleksi
# - Kartu       : tekan Pilih Kartu -> muncul 3 kartu random, pilih salah satu
# Hadiah yang tidak diambil hangus saat menekan Selesai.
# Pakai: var p := LootPopup.new(); add_child(p); p.setup(loot); p.claimed.connect(...)

signal claimed   # dipanggil saat pemain menekan Selesai

const CARD_SCALE := 1.4

var _loot: Dictionary
var _main_view: Control
var _choice_view: Control
var _card_btn: Button
var _card_status: Label
var _tool_btn: Button
var _tool_status: Label
var _card_done := false
var _tool_done := false


# loot = {"ink": int, "tool": String, "tool_new": bool, "card_choices": Array[CardData]}
func setup(loot: Dictionary) -> void:
	_loot = loot
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 40   # di atas buku dan kartu
	mouse_filter = Control.MOUSE_FILTER_STOP

	# Latar gelap, menahan klik ke bawahnya
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.65)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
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
	style.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var root := VBoxContainer.new()
	panel.add_child(root)

	_main_view = _build_main_view()
	root.add_child(_main_view)
	_choice_view = _build_choice_view()
	_choice_view.visible = false
	root.add_child(_choice_view)

	# Animasi muncul: membesar sambil memudar masuk
	panel.pivot_offset = panel.get_combined_minimum_size() / 2.0
	panel.scale = Vector2(0.8, 0.8)
	modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, 0.2)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ============================================================
# Tampilan utama: daftar hadiah
# ============================================================
func _build_main_view() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	box.custom_minimum_size = Vector2(420, 0)

	var title := Label.new()
	title.text = "LOOT!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	box.add_child(title)

	# Ink droplet: otomatis diambil
	var ink_row := _make_row("Ink Droplet", "+%d" % int(_loot.get("ink", 0)), Color(0.3, 0.5, 1.0))
	var ink_status := Label.new()
	ink_status.text = "Diambil"
	ink_status.modulate = Color(1, 1, 1, 0.6)
	ink_row.add_child(ink_status)
	box.add_child(ink_row)

	# Drawing tool
	var tool_name := str(_loot.get("tool_name", _loot.get("tool", "")))
	var tool_detail := "Baru!" if _loot.get("tool_new", false) else "Stack +1"
	var tool_row := _make_row("Drawing Tool", "%s (%s)" % [tool_name, tool_detail], Color(0.5, 0.85, 0.5))
	_tool_btn = Button.new()
	_tool_btn.text = "Ambil"
	_tool_btn.custom_minimum_size = Vector2(130, 36)
	_tool_btn.pressed.connect(_on_tool_pressed)
	tool_row.add_child(_tool_btn)
	_tool_status = Label.new()
	_tool_status.text = "Diambil"
	_tool_status.modulate = Color(1, 1, 1, 0.6)
	_tool_status.visible = false
	tool_row.add_child(_tool_status)
	box.add_child(tool_row)

	# Kartu
	var choices: Array = _loot.get("card_choices", [])
	var card_row := _make_row("Kartu", "Pilih 1 dari %d kartu" % choices.size(), Color(0.9, 0.7, 0.3))
	_card_btn = Button.new()
	_card_btn.text = "Pilih Kartu"
	_card_btn.custom_minimum_size = Vector2(130, 36)
	_card_btn.disabled = choices.is_empty()
	_card_btn.pressed.connect(_show_choices)
	card_row.add_child(_card_btn)
	_card_status = Label.new()
	_card_status.visible = false
	_card_status.modulate = Color(1, 1, 1, 0.6)
	card_row.add_child(_card_status)
	box.add_child(card_row)

	var done := Button.new()
	done.text = "Selesai"
	done.custom_minimum_size = Vector2(200, 46)
	done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	done.pressed.connect(_on_done_pressed.bind(done))
	box.add_child(done)
	return box


# Satu baris hadiah: ikon warna + judul/nama di kiri. Tombol/status ditambahkan pemanggil di kanan.
func _make_row(heading: String, item_name: String, color: Color) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)

	var icon := GameAssets.make_visual("", color, Vector2(40, 40))
	row.add_child(icon)

	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h := Label.new()
	h.text = heading
	h.modulate = Color(1, 1, 1, 0.7)
	texts.add_child(h)
	var n := Label.new()
	n.text = item_name
	n.add_theme_font_size_override("font_size", 20)
	texts.add_child(n)
	row.add_child(texts)
	return row


# ============================================================
# Tampilan pilih kartu: 3 kartu random
# ============================================================
func _build_choice_view() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)

	var title := Label.new()
	title.text = "Pilih 1 kartu"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	box.add_child(title)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	box.add_child(row)

	for card in _loot.get("card_choices", []):
		var data: CardData = card
		# Pembungkus seukuran kartu yang diperbesar, kartunya di-scale dari pojok kiri atas
		var holder := Control.new()
		holder.custom_minimum_size = CardUI.CARD_SIZE * CARD_SCALE
		var ui := CardUI.new()
		ui.setup(data, true)
		ui.size = CardUI.CARD_SIZE
		ui.pivot_offset = Vector2.ZERO
		ui.scale = Vector2.ONE * CARD_SCALE
		ui.pressed.connect(_on_card_chosen.bind(data))
		holder.add_child(ui)
		row.add_child(holder)

	var back := Button.new()
	back.text = "Kembali"
	back.custom_minimum_size = Vector2(160, 40)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func():
		_choice_view.visible = false
		_main_view.visible = true)
	box.add_child(back)
	return box


func _show_choices() -> void:
	if _card_done:
		return
	_main_view.visible = false
	_choice_view.visible = true


# ============================================================
# Klaim
# ============================================================
func _on_card_chosen(card: CardData) -> void:
	if _card_done:
		return
	_card_done = true
	LootStore.add_card(card.display_name)
	_card_btn.visible = false
	_card_status.text = "Diambil: %s" % card.display_name
	_card_status.visible = true
	_choice_view.visible = false
	_main_view.visible = true


func _on_tool_pressed() -> void:
	if _tool_done:
		return
	_tool_done = true
	LootStore.add_tool(str(_loot.get("tool", "")))
	_tool_btn.visible = false
	_tool_status.visible = true


func _on_done_pressed(btn: Button) -> void:
	btn.disabled = true
	claimed.emit()
	queue_free()
