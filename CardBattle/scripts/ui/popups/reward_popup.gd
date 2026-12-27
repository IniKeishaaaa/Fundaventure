class_name RewardPopup
extends ModalPanel
## Popup hadiah serbaguna: dipakai setelah battle, treasure, event, dan safe room.
##
## Isi "bundle" (Dictionary):
##   title    : String               judul popup
##   droplets : int                  Ink Droplet yang SUDAH ditambahkan / dikurangi (hanya ditampilkan)
##   granted  : Array[String]        hadiah yang langsung didapat, contoh "Kartu: Tebas"
##   groups   : Array[Dictionary]    pilihan hadiah, tiap grup:
##              {"kind": "card" / "tool", "choices": Array, "picks": int, "label": String}
## Pilihan yang tidak diambil hangus saat menekan Lanjut.
## Drawing tool: slot penuh -> pemain memilih tool yang dibuang, atau batal.

signal finished

var _bundle: Dictionary
var _inv: RunInventory
var _main: VBoxContainer
var _sub: VBoxContainer
var _group_left: Array[int] = []        # sisa jumlah pilihan per grup
var _group_taken: Array = []            # Array[Array[String]] nama yang sudah diambil per grup
var _group_buttons: Array[Button] = []
var _group_status: Array[Label] = []


## Ubah hasil RewardManager.roll_battle_reward() jadi bundle popup ini.
static func from_battle_reward(reward: Dictionary, title := "MENANG! Hadiah") -> Dictionary:
	var groups: Array = []
	if not (reward.get("card_choices", []) as Array).is_empty():
		groups.append({"kind": "card", "choices": reward["card_choices"], "picks": int(reward.get("card_picks", 1)), "label": "Kartu"})
	if not (reward.get("tool_choices", []) as Array).is_empty():
		groups.append({"kind": "tool", "choices": reward["tool_choices"], "picks": int(reward.get("tool_picks", 1)), "label": "Drawing Tool"})
	return {"title": title, "droplets": int(reward.get("droplets", 0)), "granted": [], "groups": groups}


## Lama (dipakai battle): setup(reward_dari_RewardManager, inventory)
func setup(reward: Dictionary, inventory: RunInventory) -> void:
	setup_bundle(from_battle_reward(reward) if not reward.has("groups") else reward, inventory)


func setup_bundle(bundle: Dictionary, inventory: RunInventory) -> void:
	_bundle = bundle
	_inv = inventory
	for g in bundle.get("groups", []):
		_group_left.append(mini(int(g.get("picks", 1)), (g.get("choices", []) as Array).size()))
		_group_taken.append([])
	var root := open_frame("")
	_main = VBoxContainer.new()
	_main.add_theme_constant_override("separation", 16)
	_main.custom_minimum_size = Vector2(700, 0)
	root.add_child(_main)
	_sub = VBoxContainer.new()
	_sub.add_theme_constant_override("separation", 14)
	_sub.visible = false
	root.add_child(_sub)
	_build_main()
	_ready_sfx()


func _ready_sfx() -> void:
	GameAudio.sfx("reward")
	if int(_bundle.get("droplets", 0)) > 0:
		GameAudio.sfx("coin", -2.0)


func _build_main() -> void:
	_main.add_child(make_label(str(_bundle.get("title", "Hadiah")), 42, Color(1.0, 0.9, 0.6), true))
	_main.add_child(Divider.new())
	var drops := int(_bundle.get("droplets", 0))
	if drops != 0:
		var txt := "+%d  (otomatis masuk)" % drops if drops > 0 else "%d  (berkurang)" % drops
		_add_row(_row("Ink Droplet", txt, Badge.make(GameAssets.ICON_INK, Color(0.2, 0.2, 0.28))))
	for line in _bundle.get("granted", []):
		_add_row(_row("Didapat", str(line), _granted_badge(str(line))))

	var groups: Array = _bundle.get("groups", [])
	for i in groups.size():
		var g: Dictionary = groups[i]
		var is_card: bool = g.get("kind", "card") == "card"
		var detail := "Pilih %d dari %d" % [_group_left[i], (g["choices"] as Array).size()]
		if not is_card:
			detail += "  (slot %d/%d)" % [_inv.used_slots(), _inv.max_slots]
		var badge := Badge.make(GameAssets.ICON_DECK, Color(0.85, 0.55, 0.15)) if is_card \
			else Badge.make_tex(_tool_icon(g["choices"]), Color(0.3, 0.6, 0.35))
		var row := _row(str(g.get("label", "Kartu" if is_card else "Drawing Tool")), detail, badge)
		var status := make_label("", 18, MUTED)
		status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(status)
		var btn := make_button("Pilih", Vector2(150, 50), 22)
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btn.pressed.connect(_show_group.bind(i))
		row.add_child(btn)
		var pad := Control.new()   # jarak dari tepi kanan kertas yang sobek
		pad.custom_minimum_size = Vector2(16, 0)
		row.add_child(pad)
		_add_row(row)
		_group_buttons.append(btn)
		_group_status.append(status)

	if (_bundle.get("granted", []) as Array).is_empty() and groups.is_empty() and drops == 0:
		_main.add_child(make_label("Tidak ada hadiah.", 22, MUTED, true))

	var done := make_button("Lanjut", Vector2(240, 54), 24)
	done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	done.pressed.connect(func():
		done.disabled = true
		finished.emit()
		close())
	_main.add_child(done)


## Baris hadiah + garis putus-putus di bawahnya.
func _add_row(row: Control) -> void:
	_main.add_child(row)
	_main.add_child(Divider.new())


func _row(heading: String, detail: String, badge: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.add_child(badge)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override("separation", 0)
	texts.add_child(make_label(heading, 19, MUTED))
	var d := make_label(detail, 26)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(360, 0)
	texts.add_child(d)
	row.add_child(texts)
	return row


func _granted_badge(line: String) -> Control:
	if line.begins_with("Kartu"):
		return Badge.make(GameAssets.ICON_DECK, Color(0.85, 0.55, 0.15))
	if line.begins_with("Pulih") or line.contains("HP"):
		return Badge.make_glyph("+", Color(0.8, 0.2, 0.2))
	return Badge.make_glyph("*", Color(0.55, 0.45, 0.25))


func _tool_icon(choices: Array) -> Texture2D:
	for t in choices:
		if t is DrawingToolData and t.icon != null:
			return t.icon
	return null


## Ikon bulat bergaya status: cincin warna + kertas + gambar (atau huruf).
class Badge extends Control:
	const SIDE := 58.0
	var tex: Texture2D
	var col := Color.GRAY
	var glyph := ""

	static func make(path: String, c: Color) -> Badge:
		return make_tex(GameAssets.get_texture(path), c)

	static func make_tex(t: Texture2D, c: Color) -> Badge:
		var b := Badge.new()
		b.tex = t
		b.col = c
		b.custom_minimum_size = Vector2(SIDE, SIDE)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return b

	static func make_glyph(g: String, c: Color) -> Badge:
		var b := make_tex(null, c)
		b.glyph = g
		return b

	func _draw() -> void:
		var r := SIDE / 2.0
		var c := Vector2(r, r)
		draw_circle(c, r, PaperUI.INK)
		draw_circle(c, r - 2.0, col)
		draw_circle(c, r - 6.0, PaperUI.PAPER)
		if tex != null:
			var box := (r - 9.0) * 1.5
			var k := minf(box / tex.get_width(), box / tex.get_height())
			var sz := tex.get_size() * k
			draw_texture_rect(tex, Rect2(c - sz / 2.0, sz), false)
		elif glyph != "":
			var font := get_theme_default_font()
			var fs := 38
			var w := font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(font, Vector2(c.x - w / 2.0, c.y + fs * 0.36), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col.darkened(0.2))


## Garis tinta putus-putus pemisah baris.
class Divider extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(0, 6)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var y := size.y / 2.0
		var x := 0.0
		while x < size.x:
			draw_line(Vector2(x, y), Vector2(minf(x + 14.0, size.x), y), Color(PaperUI.INK, 0.3), 2.0)
			x += 22.0


func _clear_sub() -> void:
	for c in _sub.get_children():
		_sub.remove_child(c)
		c.queue_free()


func _back_to_main() -> void:
	_clear_sub()
	_sub.visible = false
	_main.visible = true
	for i in _group_buttons.size():
		_group_buttons[i].visible = _group_left[i] > 0
		var taken: Array = _group_taken[i]
		_group_status[i].text = "Diambil: " + ", ".join(taken) if not taken.is_empty() else ""


func _show_group(i: int) -> void:
	var g: Dictionary = _bundle["groups"][i]
	if g.get("kind", "card") == "card":
		_show_cards(i)
	else:
		_show_tools(i)


# ============================================================
# KARTU
# ============================================================
func _show_cards(gi: int) -> void:
	_clear_sub()
	_main.visible = false
	_sub.visible = true
	_sub.add_child(make_label("Pilih %d kartu" % _group_left[gi], 28, Color.WHITE, true))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 22)
	_sub.add_child(row)
	for c in _bundle["groups"][gi]["choices"]:
		var card: CardData = c
		var big := make_big_card(card, 1.5)
		var ui: CardUI = big["card"]
		if (_group_taken[gi] as Array).has(card.display_name):
			ui.modulate = Color(0.5, 0.5, 0.5)
		else:
			ui.pressed.connect(_on_card_chosen.bind(gi, card))
		row.add_child(big["root"])
	var back := make_button("Kembali", Vector2(160, 40), 18)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(_back_to_main)
	_sub.add_child(back)


func _on_card_chosen(gi: int, card: CardData) -> void:
	GameAudio.sfx("card")
	if _group_left[gi] <= 0:
		return
	_inv.add_card(card)
	(_group_taken[gi] as Array).append(card.display_name)
	_group_left[gi] -= 1
	if _group_left[gi] > 0:
		_show_cards(gi)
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


func _show_tools(gi: int) -> void:
	_clear_sub()
	_main.visible = false
	_sub.visible = true
	_sub.add_child(make_label("Pilih %d drawing tool  (slot %d/%d)" % [_group_left[gi], _inv.used_slots(), _inv.max_slots], 28, Color.WHITE, true))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	_sub.add_child(row)
	for item in _bundle["groups"][gi]["choices"]:
		var t: DrawingToolData = item
		var ui := ToolCardUI.new()
		var taken := (_group_taken[gi] as Array).has(t.display_name)
		ui.setup(t, "Diambil" if taken else _status_text(t), _inv.stacks(t.id))
		ui.disabled = taken or _inv.check_tool(t.id) == RunInventory.ToolResult.MAXED
		ui.pressed.connect(_on_tool_chosen.bind(gi, t))
		row.add_child(ui)
	var back := make_button("Kembali", Vector2(160, 40), 18)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(_back_to_main)
	_sub.add_child(back)


func _on_tool_chosen(gi: int, t: DrawingToolData) -> void:
	if _group_left[gi] <= 0:
		return
	var result := _inv.add_tool(t.id)
	if result == RunInventory.ToolResult.SLOTS_FULL:
		_show_replace(gi, t)
		return
	if result == RunInventory.ToolResult.MAXED or result == RunInventory.ToolResult.INVALID:
		return
	_took_tool(gi, t)


func _took_tool(gi: int, t: DrawingToolData) -> void:
	(_group_taken[gi] as Array).append(t.display_name)
	_group_left[gi] -= 1
	if _group_left[gi] > 0:
		_show_tools(gi)
	else:
		_back_to_main()


## Slot penuh: pilih tool lama yang dibuang untuk diganti tool baru.
func _show_replace(gi: int, new_tool: DrawingToolData) -> void:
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
			_took_tool(gi, new_tool))
		row.add_child(ui)
	var cancel := make_button("Batal", Vector2(160, 40), 18)
	cancel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cancel.pressed.connect(_show_tools.bind(gi))
	_sub.add_child(cancel)
