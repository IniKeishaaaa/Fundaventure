class_name MainMenu
extends Control
## Menu utama sederhana: Start -> pilih fundamental yang ingin dilatih -> mulai run (battle room normal).
## Pola yang dipilih memengaruhi battle: hanya pola itu yang muncul di buku gambar, dan drawing tool
## yang memperkuat pola lain (misal Compass untuk lingkaran) tidak muncul di reward.
## Setelah pilih pola: halaman deck (Deck Dasar + paket tambahan, data/decks/*.tres).

const SHAPES := [
	{"id": "line", "label": "Garis", "desc": "Goresan lurus. Diperkuat Ruler."},
	{"id": "square", "label": "Kotak", "desc": "Empat sisi lurus. Diperkuat Ruler."},
	{"id": "triangle", "label": "Segitiga", "desc": "Tiga sisi. Diperkuat Triangle Ruler."},
	{"id": "circle", "label": "Lingkaran", "desc": "Lengkungan penuh. Diperkuat Drawing Compass."},
]
const TEXT := Color("#f2eee5")
const MUTED := Color("#b9b4aa")

## Diset sebelum pindah ke scene ini supaya langsung membuka halaman difficulty (tombol "Run Baru").
static var open_on_difficulty := false

var _title_page: Control
var _difficulty_page: Control
var _upgrade_page: Control
var _upgrade_info: Label
var _upgrade_button: Button
var _pure_ink_label: Label
var _shape_checks: Dictionary = {}
var _status_label: Label
var _deck_page: Control
var _pack_checks: Dictionary = {}      # id paket -> CheckBox
var _deck_count_label: Label
var _pack_buy_buttons := {}           # id paket -> {"button", "pack"}
var _pack_boxes := {}                 # id paket -> panel di halaman deck
var _selected_shapes: Array[String] = []


func _ready() -> void:
	GameAudio.music("main_menu")   # kosong di data/audio_config.tres = hening
	_build_screen()
	_show_page(open_on_difficulty)
	open_on_difficulty = false


func _build_screen() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var font: Font = load(BattleConfig.GAME_FONT)
	if font != null:
		var t := Theme.new()
		t.default_font = font
		theme = t

	var background := ColorRect.new()
	background.color = Color("#17171d")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var bg_tex := GameAssets.get_texture(GameAssets.BG_TOP)
	if bg_tex != null:
		var bg := TextureRect.new()
		bg.texture = bg_tex
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.modulate = Color(0.35, 0.35, 0.4)
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(bg)

	_title_page = _build_title_page()
	add_child(_title_page)
	_difficulty_page = _build_difficulty_page()
	add_child(_difficulty_page)
	_upgrade_page = _build_upgrade_page()
	add_child(_upgrade_page)
	_upgrade_page.visible = false
	_deck_page = _build_deck_page()
	add_child(_deck_page)
	_deck_page.visible = false


func _page() -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var content := VBoxContainer.new()
	content.custom_minimum_size = Vector2(640, 0)
	content.add_theme_constant_override("separation", 18)
	center.add_child(content)
	center.set_meta("content", content)
	return content


func _label(text: String, font_size: int, color := TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


func _button(text: String, height := 56, font_size := 26) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, height)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font_size)
	return b


# ============================================================
# HALAMAN JUDUL
# ============================================================
func _build_title_page() -> Control:
	var content := _page()
	content.add_child(_label("FUNDAVENTURE", 84))
	content.add_child(_label("Learn To Draw From the Depth of Abyss", 26, MUTED))
	content.add_child(Control.new())
	if RunSave.has_save():
		var cont := _button("Lanjutkan Run")
		cont.pressed.connect(func():
			if RunSave.load_run():
				GameTransition.go(BattleConfig.MAP_SCENE))
		content.add_child(cont)
	var start := _button("Start" if not RunSave.has_save() else "Run Baru", 64 if not RunSave.has_save() else 54, 30 if not RunSave.has_save() else 26)
	start.pressed.connect(func(): _show_page(true))
	content.add_child(start)
	var upgrade := _button("Upgrade (Pure Ink)", 50, 24)
	upgrade.pressed.connect(_show_upgrade)
	content.add_child(upgrade)
	var quit := _button("Keluar", 46, 22)
	quit.pressed.connect(func(): get_tree().quit())
	content.add_child(quit)
	return content.get_parent()


# ============================================================
# HALAMAN DIFFICULTY: pilih fundamental yang ingin dilatih
# ============================================================
func _build_difficulty_page() -> Control:
	var content := _page()
	content.add_child(_label("Pilih fundamental yang ingin dilatih", 40))
	content.add_child(_label("Hanya pola yang dicentang yang muncul saat memainkan kartu. Drawing tool untuk pola lain tidak akan muncul di run ini.", 19, MUTED))

	var options := GridContainer.new()
	options.columns = 2
	options.add_theme_constant_override("h_separation", 24)
	options.add_theme_constant_override("v_separation", 12)
	content.add_child(options)
	for shape in SHAPES:
		var box := VBoxContainer.new()
		box.custom_minimum_size = Vector2(300, 0)
		var check := CheckBox.new()
		check.text = str(shape["label"])
		check.button_pressed = true
		check.focus_mode = Control.FOCUS_NONE
		check.add_theme_font_size_override("font_size", 26)
		check.add_theme_color_override("font_color", TEXT)
		box.add_child(check)
		var desc := Label.new()
		desc.text = str(shape["desc"])
		desc.add_theme_font_size_override("font_size", 16)
		desc.add_theme_color_override("font_color", MUTED)
		box.add_child(desc)
		options.add_child(box)
		_shape_checks[str(shape["id"])] = check

	_status_label = _label("", 18, Color("#e3a36d"))
	content.add_child(_status_label)

	var start := _button("Lanjut: Pilih Deck")
	start.pressed.connect(_on_start_pressed)
	content.add_child(start)
	var back := _button("Kembali", 46, 22)
	back.pressed.connect(func(): _show_page(false))
	content.add_child(back)
	return content.get_parent()


func _show_page(difficulty: bool) -> void:
	_title_page.visible = not difficulty
	_difficulty_page.visible = difficulty
	if _upgrade_page != null:
		_upgrade_page.visible = false
	if _deck_page != null:
		_deck_page.visible = false
	if _status_label != null:
		_status_label.text = ""


# ============================================================
# HALAMAN UPGRADE PERMANEN (Pure Ink)
# ============================================================
func _build_upgrade_page() -> Control:
	MetaProgress.ensure_loaded()
	var content := _page()
	content.add_child(_label("Upgrade Permanen", 48))
	_pure_ink_label = _label("", 28, Color("#b8a0ff"))
	content.add_child(_pure_ink_label)
	content.add_child(_label("Pure Ink didapat dari menjelajah room dan menang battle, tetap tersimpan walau kalah.", 18, MUTED))
	content.add_child(Control.new())
	content.add_child(_label("Max HP", 32))
	_upgrade_info = _label("", 20, TEXT)
	content.add_child(_upgrade_info)
	_upgrade_button = _button("Beli")
	_upgrade_button.pressed.connect(func():
		MetaProgress.buy_max_hp()
		_refresh_upgrade())
	content.add_child(_upgrade_button)
	content.add_child(_label("Deck Advance", 32))
	content.add_child(_label("Dibeli sekali, lalu bisa dicentang di halaman Pilih Deck.", 18, MUTED))
	_pack_buy_buttons.clear()
	for pack in RunState.config().deck_packs:
		if pack == null or pack.unlocked_by_default:
			continue
		var b := _button("", 50, 22)
		var pk: DeckPack = pack
		b.pressed.connect(func():
			if MetaProgress.buy_pack(pk):
				_refresh_upgrade()
				_refresh_deck_locks())
		_pack_buy_buttons[pack.id] = {"button": b, "pack": pack}
		content.add_child(b)
	var back := _button("Kembali", 46, 22)
	back.pressed.connect(func(): _show_page(false))
	content.add_child(back)
	return content.get_parent()


func _show_upgrade() -> void:
	_title_page.visible = false
	_difficulty_page.visible = false
	_upgrade_page.visible = true
	_refresh_upgrade()


func _refresh_upgrade() -> void:
	var mc := MetaProgress.config()
	_pure_ink_label.text = "Pure Ink: %d" % MetaProgress.pure_ink
	var base := RunState.config().player_max_hp
	_upgrade_info.text = "Level %d / %d   -   Max HP awal run: %d (+%d)\n+%d HP per level" % [
		MetaProgress.max_hp_level, mc.max_hp_max_level, base + MetaProgress.bonus_max_hp(),
		MetaProgress.bonus_max_hp(), mc.max_hp_per_level]
	for id in _pack_buy_buttons:
		var b: Button = _pack_buy_buttons[id]["button"]
		var pk: DeckPack = _pack_buy_buttons[id]["pack"]
		if MetaProgress.is_pack_unlocked(pk):
			b.text = "%s  -  sudah dibeli" % pk.display_name
			b.disabled = true
		else:
			b.text = "Beli %s  (%d Pure Ink)" % [pk.display_name, pk.price_pure_ink]
			b.disabled = not MetaProgress.can_buy_pack(pk)
	if MetaProgress.max_hp_maxed():
		_upgrade_button.text = "Sudah maksimal"
		_upgrade_button.disabled = true
	else:
		_upgrade_button.text = "Beli level %d  (%d Pure Ink)" % [MetaProgress.max_hp_level + 1, MetaProgress.max_hp_upgrade_cost()]
		_upgrade_button.disabled = not MetaProgress.can_buy_max_hp()


func _on_start_pressed() -> void:
	var selected: Array[String] = []
	for shape in SHAPES:
		var shape_id := str(shape["id"])
		var check: CheckBox = _shape_checks[shape_id]
		if check.button_pressed:
			selected.append(shape_id)
	if selected.is_empty():
		_status_label.text = "Pilih minimal satu pola gambar."
		return
	_selected_shapes = selected
	_difficulty_page.visible = false
	_deck_page.visible = true
	_refresh_deck_locks()
	_update_deck_count()


# ============================================================
# HALAMAN DECK: Deck Dasar selalu ikut + paket tambahan (boleh beberapa / semua)
# Paket diatur di data/decks/*.tres dan didaftarkan di run_config.tres -> deck_packs.
# ============================================================
func _build_deck_page() -> Control:
	var content := _page()
	content.custom_minimum_size = Vector2(1640, 0)
	content.add_theme_constant_override("separation", 10)
	content.add_child(_label("Pilih deck", 44))
	if RunSave.has_save():
		content.add_child(_label("Ada run tersimpan. Memulai run baru akan menghapus run tersimpan itu.", 18, Color("#e3a96d")))
	content.add_child(_label("Deck Dasar selalu dipakai. Centang paket tambahan (boleh beberapa) sesuai build-mu. Paket kiri: beginner (terbuka). Paket kanan: Advance (beli dengan Pure Ink).", 19, MUTED))

	var cfg := RunState.config()
	var base_box := _pack_box("Deck Dasar (selalu ikut)", "Serangan, shield, ambil kartu, dan 1 kartu standar tiap buff / debuff. Tidak bisa diganti.", _card_names(cfg.starter_deck))
	var base_check: CheckBox = base_box.get_meta("check")
	base_check.button_pressed = true
	base_check.disabled = true
	base_check.toggled.emit(true)
	content.add_child(base_box)

	# 2 kolom: paket beginner (kiri) & versi Advance-nya (kanan)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 10)
	content.add_child(grid)
	var beginners: Array = []
	var advances: Array = []
	for pk in cfg.deck_packs:
		if pk != null:
			(beginners if pk.unlocked_by_default else advances).append(pk)
	var ordered: Array = []
	for i in maxi(beginners.size(), advances.size()):
		ordered.append(beginners[i] if i < beginners.size() else null)
		ordered.append(advances[i] if i < advances.size() else null)
	for pack in ordered:
		if pack == null:
			grid.add_child(Control.new())
			continue
		var box := _pack_box("Paket %s" % pack.display_name, pack.description, _card_names(pack.cards))
		var check: CheckBox = box.get_meta("check")
		check.button_pressed = false
		box.set_meta("title", "Paket %s" % pack.display_name)
		box.set_meta("pack", pack)
		_pack_boxes[pack.id] = box
		check.toggled.connect(func(_on): _update_deck_count())
		_pack_checks[pack.id] = check
		box.custom_minimum_size = Vector2(810, 0)
		grid.add_child(box)

	_deck_count_label = _label("", 20, Color("#e3c88d"))
	content.add_child(_deck_count_label)
	var start := _button("Mulai Run")
	start.pressed.connect(_on_deck_start_pressed)
	content.add_child(start)
	var back := _button("Kembali", 46, 22)
	back.pressed.connect(func():
		_deck_page.visible = false
		_difficulty_page.visible = true)
	content.add_child(back)
	return content.get_parent()


func _pack_box(title: String, desc: String, cards: String) -> Control:
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.11, 0.15, 0.85)
	sb.border_color = Color(0.45, 0.42, 0.38)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", sb)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	panel.add_child(box)
	var check := CheckBox.new()
	check.text = title
	check.focus_mode = Control.FOCUS_NONE
	check.add_theme_font_size_override("font_size", 24)
	check.add_theme_color_override("font_color", TEXT)
	check.add_theme_color_override("font_disabled_color", TEXT)
	box.add_child(check)
	for t in [desc, cards]:
		var l := Label.new()
		l.text = t
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", 19)
		l.add_theme_color_override("font_color", MUTED)
		box.add_child(l)
	panel.set_meta("check", check)
	# Panel dipilih = bingkai emas + latar lebih terang. Klik di mana saja pada panel = centang.
	var paint := func(on: bool):
		sb.border_color = Color("#e3c88d") if on else Color(0.45, 0.42, 0.38)
		sb.set_border_width_all(3 if on else 1)
		sb.bg_color = Color(0.22, 0.2, 0.15, 0.92) if on else Color(0.12, 0.11, 0.15, 0.85)
		check.text = ("[v] " if on else "[  ] ") + title
	check.toggled.connect(paint)
	paint.call(false)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and not check.disabled:
			check.button_pressed = not check.button_pressed)
	return panel


static func _card_names(cards: Array) -> String:
	var counts := {}
	var order: Array[String] = []
	for c in cards:
		if c == null:
			continue
		var n: String = (c as CardData).display_name
		if not counts.has(n):
			order.append(n)
		counts[n] = int(counts.get(n, 0)) + 1
	var parts: Array[String] = []
	for n in order:
		parts.append(n if counts[n] == 1 else "%s x%d" % [n, counts[n]])
	return "Kartu: " + ", ".join(parts)


## Paket Advance yang belum dibeli: tidak bisa dicentang & ditandai terkunci.
func _refresh_deck_locks() -> void:
	for id in _pack_boxes:
		var box: Control = _pack_boxes[id]
		var pack: DeckPack = box.get_meta("pack")
		var check: CheckBox = box.get_meta("check")
		var open := MetaProgress.is_pack_unlocked(pack)
		check.disabled = not open
		if not open:
			check.button_pressed = false
			check.text = "[terkunci] %s - beli di Upgrade (%d Pure Ink)" % [box.get_meta("title"), pack.price_pure_ink]
		else:
			check.toggled.emit(check.button_pressed)
		box.modulate = Color.WHITE if open else Color(1, 1, 1, 0.55)


func _selected_packs() -> Array[String]:
	var ids: Array[String] = []
	for id in _pack_checks:
		if (_pack_checks[id] as CheckBox).button_pressed:
			ids.append(id)
	return ids


func _update_deck_count() -> void:
	if _deck_count_label == null:
		return
	var cfg := RunState.config()
	var n := cfg.starter_deck.size()
	for pack in cfg.deck_packs:
		if pack != null and _selected_packs().has(pack.id):
			n += pack.cards.size()
	_deck_count_label.text = "Deck awal: %d kartu" % n


func _on_deck_start_pressed() -> void:
	RunSave.delete_save()   # run baru menimpa run yang tersimpan
	RunState.start_new_run(_selected_shapes, _selected_packs())   # juga mereset peta (RunStateMap.new_run)
	GameTransition.go(BattleConfig.MAP_SCENE)
