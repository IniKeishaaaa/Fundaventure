class_name RewardPopup
extends ModalPanel
## Reward setelah menang battle (GDD "After battle" + tab Breakdown Room).
## - Ink Droplet: sudah otomatis masuk (ditambahkan controller)
## - Kartu: pilih N dari pilihan
## - Drawing tool: pilih N dari pilihan. Slot penuh -> pilih tool yang diganti, atau batal.
## Reward yang tidak diambil hangus saat menekan Lanjut.

signal finished

var _reward: Dictionary
var _inv: RunInventory
var _card_left := 0
var _tool_left := 0
var _main: VBoxContainer
var _sub: VBoxContainer
var _card_row_status: Label
var _tool_row_status: Label
var _card_button: Button
var _tool_button: Button
var _taken_cards: Array = []
var _taken_tools: Array = []


func setup(reward: Dictionary, inventory: RunInventory) -> void:
	_reward = reward
	_inv = inventory
	_card_left = int(reward.get("card_picks", 0))
	_tool_left = int(reward.get("tool_picks", 0))
	var root := open_frame("")
	_main = VBoxContainer.new()
	_main.add_theme_constant_override("separation", 16)
	_main.custom_minimum_size = Vector2(560, 0)
	root.add_child(_main)
	_sub = VBoxContainer.new()
	_sub.add_theme_constant_override("separation", 14)
	_sub.visible = false
	root.add_child(_sub)
	_build_main()


func _build_main() -> void:
	_main.add_child(make_label("MENANG! Hadiah", 34, Color(1.0, 0.9, 0.6), true))
	_main.add_child(_row("Ink Droplet", "+%d (otomatis masuk)" % int(_reward.get("droplets", 0)), Color(0.45, 0.65, 1.0)))

	var cards: Array = _reward.get("card_choices", [])
	if not cards.is_empty():
		var row := _row("Kartu", "Pilih %d dari %d kartu" % [_card_left, cards.size()], Color(0.95, 0.75, 0.35))
		_card_button = make_button("Pilih Kartu", Vector2(160, 40), 18)
		_card_button.pressed.connect(_show_cards)
		row.add_child(_card_button)
		_card_row_status = make_label("", 16, MUTED)
		row.add_child(_card_row_status)
		_main.add_child(row)

	var tools: Array = _reward.get("tool_choices", [])
	if not tools.is_empty():
		var row := _row("Drawing Tool", "Pilih %d dari %d (slot %d/%d)" % [_tool_left, tools.size(), _inv.used_slots(), _inv.max_slots], Color(0.5, 0.85, 0.5))
		_tool_button = make_button("Pilih Tool", Vector2(160, 40), 18)
		_tool_button.pressed.connect(_show_tools)
		row.add_child(_tool_button)
		_tool_row_status = make_label("", 16, MUTED)
		row.add_child(_tool_row_status)
		_main.add_child(row)

	var done := make_button("Lanjut")
	done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	done.pressed.connect(RunStateMap.return_to_map)
	#done.pressed.connect(func():
	#	done.disabled = true
	#	finished.emit()
	#	close())
	_main.add_child(done)


func _row(heading: String, detail: String, color: Color) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(GameAssets.make_visual("", color, Vector2(36, 36)))
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_child(make_label(heading, 16, MUTED))
	texts.add_child(make_label(detail, 20))
	row.add_child(texts)
	return row


func _clear_sub() -> void:
	for c in _sub.get_children():
		_sub.remove_child(c)
		c.queue_free()


func _back_to_main() -> void:
	_clear_sub()
	_sub.visible = false
	_main.visible = true
	if _card_button != null:
		_card_button.visible = _card_left > 0
		_card_row_status.text = "Diambil: " + ", ".join(_taken_cards) if not _taken_cards.is_empty() else ""
	if _tool_button != null:
		_tool_button.visible = _tool_left > 0
		_tool_row_status.text = "Diambil: " + ", ".join(_taken_tools) if not _taken_tools.is_empty() else ""


# ============================================================
# KARTU
# ============================================================
func _show_cards() -> void:
	_clear_sub()
	_main.visible = false
	_sub.visible = true
	_sub.add_child(make_label("Pilih %d kartu" % _card_left, 28, Color.WHITE, true))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 22)
	_sub.add_child(row)
	for c in _reward.get("card_choices", []):
		var card: CardData = c
		var big := make_big_card(card, 1.5)
		var ui: CardUI = big["card"]
		if _taken_cards.has(card.display_name):
			ui.modulate = Color(0.5, 0.5, 0.5)
		else:
			ui.pressed.connect(_on_card_chosen.bind(card))
		row.add_child(big["root"])
	var back := make_button("Kembali", Vector2(160, 40), 18)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(_back_to_main)
	_sub.add_child(back)


func _on_card_chosen(card: CardData) -> void:
	if _card_left <= 0:
		return
	_inv.add_card(card)
	_taken_cards.append(card.display_name)
	_card_left -= 1
	if _card_left > 0:
		_show_cards()
	else:
		_back_to_main()


# ============================================================
# DRAWING TOOL
# ============================================================
func _status_text(t: DrawingToolData) -> String:
	match _inv.check_tool(t.id):
		RunInventory.ToolResult.ADDED:
			return "Baru!"
		RunInventory.ToolResult.STACKED:
			return "Stack +1 (%d/%d)" % [_inv.stacks(t.id) + 1, t.max_stack]
		RunInventory.ToolResult.EVOLVED:
			return "Evolve! Menggantikan %s" % _inv.base_of_evolved(t.id).display_name
		RunInventory.ToolResult.SLOTS_FULL:
			return "Slot penuh: ganti tool"
		RunInventory.ToolResult.MAXED:
			return "Sudah maksimal"
	return ""


func _show_tools() -> void:
	_clear_sub()
	_main.visible = false
	_sub.visible = true
	_sub.add_child(make_label("Pilih %d drawing tool  (slot %d/%d)" % [_tool_left, _inv.used_slots(), _inv.max_slots], 28, Color.WHITE, true))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	_sub.add_child(row)
	for item in _reward.get("tool_choices", []):
		var t: DrawingToolData = item
		var ui := ToolCardUI.new()
		var taken := _taken_tools.has(t.display_name)
		ui.setup(t, "Diambil" if taken else _status_text(t), _inv.stacks(t.id))
		ui.disabled = taken or _inv.check_tool(t.id) == RunInventory.ToolResult.MAXED
		ui.pressed.connect(_on_tool_chosen.bind(t))
		row.add_child(ui)
	var back := make_button("Kembali", Vector2(160, 40), 18)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(_back_to_main)
	_sub.add_child(back)


func _on_tool_chosen(t: DrawingToolData) -> void:
	if _tool_left <= 0:
		return
	var result := _inv.add_tool(t.id)
	if result == RunInventory.ToolResult.SLOTS_FULL:
		_show_replace(t)
		return
	if result == RunInventory.ToolResult.MAXED or result == RunInventory.ToolResult.INVALID:
		return
	_took_tool(t)


func _took_tool(t: DrawingToolData) -> void:
	_taken_tools.append(t.display_name)
	_tool_left -= 1
	if _tool_left > 0:
		_show_tools()
	else:
		_back_to_main()


## Slot penuh: pilih tool lama yang dibuang untuk diganti tool baru.
func _show_replace(new_tool: DrawingToolData) -> void:
	_clear_sub()
	_sub.add_child(make_label("Slot drawing tool penuh (%d/%d)" % [_inv.used_slots(), _inv.max_slots], 28, Color.WHITE, true))
	_sub.add_child(make_label("Pilih tool yang dibuang untuk diganti %s" % new_tool.display_name, 18, MUTED, true))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	_sub.add_child(row)
	for owned in _inv.owned_tools():
		var ui := ToolCardUI.new()
		ui.setup(owned, "Buang", _inv.stacks(owned.id))
		ui.pressed.connect(func():
			_inv.replace_tool(owned.id, new_tool.id)
			_took_tool(new_tool))
		row.add_child(ui)
	var cancel := make_button("Batal", Vector2(160, 40), 18)
	cancel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cancel.pressed.connect(_show_tools)
	_sub.add_child(cancel)
