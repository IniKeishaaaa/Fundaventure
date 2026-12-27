class_name MainMenu
extends Control
## Menu utama. Layar judul (Start Game / Load Game, latar hitam + partikel) -> profil ->
## main menu rak buku (LibraryMenu: PLAY / COLLECTION / SHOP / SETTING, tiap tombol membuka MenuBook)
## -> pilih fundamental yang ingin dilatih -> pilih deck -> mulai run.
## Start Game memakai profil yang terakhir di-load. Profil baru: intro + tutorial dulu (StoryFlow).
## Pola yang dipilih memengaruhi battle: hanya pola itu yang muncul di buku gambar, dan drawing tool
## yang memperkuat pola lain (misal Compass untuk lingkaran) tidak muncul di reward.
## Setelah pilih pola: halaman deck (Deck Dasar + paket tambahan, data/decks/*.tres).

const SHAPES := [
	{"id": "line", "desc": "Goresan lurus. Diperkuat Ruler."},
	{"id": "square", "desc": "Empat sisi lurus. Diperkuat Ruler."},
	{"id": "triangle", "desc": "Tiga sisi. Diperkuat Triangle Ruler."},
	{"id": "circle", "desc": "Lengkungan penuh. Diperkuat Drawing Compass."},
]
const TEXT := Color("#f2eee5")
const MUTED := Color("#b9b4aa")
const INK := PaperUI.INK
const INK_MUTED := PaperUI.MUTED_INK

## Diset sebelum pindah ke scene ini supaya langsung membuka halaman difficulty (tombol "Run Baru").
static var open_on_difficulty := false
## Mode run yang akan dimulai dari halaman difficulty / deck ("story" atau "arcade")
static var pending_mode := "story"

var _hub_page: Control
var _difficulty_page: Control
var _shape_checks: Dictionary = {}
var _status_label: Label
var _deck_page: Control
var _pack_checks: Dictionary = {}      # id paket -> CheckBox
var _deck_count_label: Label
var _pack_boxes := {}                 # id paket -> panel di halaman deck
var _selected_shapes: Array[String] = []
var _start_page: Control          # layar judul: Start Game / Load Game / Keluar
var _load_page: Control           # 3 slot profil
var _name_page: Control           # ketik nama profil baru
var _name_edit: LineEdit
var _name_slot := 0
var _slots_box: VBoxContainer
var _title_bg: Control            # latar hitam + partikel (layar judul & profil)
var _library: LibraryMenu         # main menu rak buku
var _book: MenuBook


func _ready() -> void:
	ProfileManager.migrate_legacy()
	_build_screen()
	if ProfileManager.current_slot < 0:
		_show_only(_start_page)          # belum memilih profil: layar judul
	else:
		_show_page(open_on_difficulty)
	open_on_difficulty = false


func _build_screen() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var font: Font = load(BattleConfig.GAME_FONT)
	if font != null:
		var t := Theme.new()
		t.default_font = font
		theme = t

	# Layar judul: latar hitam penuh + partikel putih melayang
	_title_bg = Control.new()
	_title_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var background := ColorRect.new()
	background.color = Color.BLACK
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title_bg.add_child(background)
	_title_bg.add_child(WhiteParticles.new())
	add_child(_title_bg)
	# Main menu rak buku (profil sudah dipilih)
	if ProfileManager.current_slot >= 0:
		_library = LibraryMenu.new()
		_library.button_pressed.connect(_on_library_button)
		add_child(_library)

	_start_page = _build_start_page()
	add_child(_start_page)
	_load_page = _build_load_page()
	add_child(_load_page)
	_name_page = _build_name_page()
	add_child(_name_page)
	_hub_page = _build_hub_page()
	add_child(_hub_page)
	_difficulty_page = _build_difficulty_page()
	add_child(_difficulty_page)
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
	PaperUI.style_button(b, font_size)
	return b


## Halaman di atas kertas (di depan rak buku, latar diredupkan). Isi dikembalikan.
func _paper_page(min_width := 760.0) -> VBoxContainer:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", PaperUI.paper_box(48.0))
	center.add_child(panel)
	var content := VBoxContainer.new()
	content.custom_minimum_size = Vector2(min_width, 0)
	content.add_theme_constant_override("separation", 14)
	panel.add_child(content)
	content.set_meta("root", root)
	return content


# ============================================================
# MAIN MENU RAK BUKU
# ============================================================
func _on_library_button(id: String) -> void:
	if _book != null and is_instance_valid(_book):
		return
	match id:
		"play":
			_book = MainMenuBooks.play(self)
		"collection":
			_book = MainMenuBooks.collection(self)
		"shop":
			_book = MainMenuBooks.shop(self)
		"setting":
			_book = MainMenuBooks.setting(self)


## Dari buku PLAY: pilih fundamental -> deck -> mulai run (story / arcade).
func start_new_run(mode: String) -> void:
	pending_mode = mode
	_show_page(true)


## Dari buku SETTING: kembali ke layar judul (swap = langsung buka daftar profil).
func go_title(swap: bool) -> void:
	ProfileManager.current_slot = -1
	if _library != null:
		_library.queue_free()
		_library = null
	if swap:
		_refresh_slots()
		_show_only(_load_page)
	else:
		_show_only(_start_page)


func refresh_deck_locks() -> void:
	_refresh_deck_locks()


# ============================================================
# HALAMAN JUDUL
# ============================================================
## Hub profil = rak buku (LibraryMenu). Halaman ini hanya penanda kosong untuk _show_only.
## Halaman kosong = "rak buku saja" (tidak ada kertas di depan rak). Tombol rak membuka MenuBook.
func _build_hub_page() -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


# ============================================================
# LAYAR JUDUL & PROFIL (3 slot)
# ============================================================
func _build_start_page() -> Control:
	var content := _page()
	content.add_child(_label("FUNDAVENTURE", 96))
	content.add_child(_label("Learn To Draw From the Depth of Abyss", 26, MUTED))
	content.add_child(Control.new())
	var start := _button("Start Game", 64, 30)
	start.pressed.connect(_on_start_game)
	content.add_child(start)
	if ProfileManager.has_any():
		var load_btn := _button("Load Game", 56, 26)
		load_btn.pressed.connect(func():
			_refresh_slots()
			_show_only(_load_page))
		content.add_child(load_btn)
	var quit := _button("Keluar", 46, 22)
	quit.pressed.connect(func(): get_tree().quit())
	content.add_child(quit)
	return content.get_parent()


## Start Game: pakai profil terakhir. Belum ada profil -> buat baru.
func _on_start_game() -> void:
	var last := ProfileManager.last_slot()
	if last >= 0 and ProfileManager.load_slot(last):
		_enter_profile()
		return
	var empty := ProfileManager.first_empty_slot()
	if empty < 0:
		_refresh_slots()
		_show_only(_load_page)
		return
	_open_name_page(empty)


## Profil siap: intro / tutorial kalau belum, lalu hub.
func _enter_profile() -> void:
	MetaProgress.ensure_loaded()
	if not MetaProgress.intro_seen or not MetaProgress.tutorial_done:
		StoryFlow.continue_profile()
	else:
		GameTransition.go(BattleConfig.MENU_SCENE)   # bangun ulang menu dengan data profil ini


func _build_load_page() -> Control:
	var content := _page()
	content.custom_minimum_size = Vector2(900, 0)
	content.add_child(_label("Pilih Profil", 48))
	_slots_box = VBoxContainer.new()
	_slots_box.add_theme_constant_override("separation", 14)
	content.add_child(_slots_box)
	var back := _button("Kembali", 46, 22)
	back.pressed.connect(func(): _show_only(_start_page))
	content.add_child(back)
	return content.get_parent()


func _refresh_slots() -> void:
	for c in _slots_box.get_children():
		c.queue_free()
	for i in ProfileManager.SLOT_COUNT:
		var info := ProfileManager.slot_info(i)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var desc := _label("", 22)
		desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if bool(info["exists"]):
			var progress := "Tamat" if bool(info["story_cleared"]) else ("Story" if bool(info["tutorial_done"]) else "Tutorial")
			desc.text = "Slot %d  -  %s\n%s  |  Pure Ink %d  |  Menang %d%s" % [i + 1, info["name"], progress,
				int(info["pure_ink"]), int(info["runs_won"]), "  |  ada run tersimpan" if bool(info["has_run"]) else ""]
			var load_btn := _button("Muat", 56, 24)
			load_btn.custom_minimum_size.x = 140
			load_btn.pressed.connect(func():
				if ProfileManager.load_slot(i):
					_enter_profile())
			var del := _button("Hapus", 56, 22)
			del.custom_minimum_size.x = 120
			del.pressed.connect(func(): _confirm_delete(i, str(info["name"])))
			row.add_child(desc)
			row.add_child(load_btn)
			row.add_child(del)
		else:
			desc.text = "Slot %d  -  (kosong)" % (i + 1)
			desc.add_theme_color_override("font_color", MUTED)
			var new_btn := _button("Buat Profil", 56, 24)
			new_btn.custom_minimum_size.x = 272
			new_btn.pressed.connect(func(): _open_name_page(i))
			row.add_child(desc)
			row.add_child(new_btn)
		_slots_box.add_child(row)


func _confirm_delete(slot: int, profile_name: String) -> void:
	var popup := ChoicePopup.new()
	add_child(popup)
	popup.setup("Hapus profil?", "Profil \"%s\" (slot %d) dan semua progresnya akan dihapus permanen." % [profile_name, slot + 1],
		["Hapus", "Batal"])
	var pick: int = await popup.chosen
	if pick == 0:
		ProfileManager.delete(slot)
		_refresh_slots()


func _build_name_page() -> Control:
	var content := _page()
	content.add_child(_label("Profil Baru", 48))
	content.add_child(_label("Siapa namamu?", 24, MUTED))
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "Nira"
	_name_edit.max_length = ProfileManager.MAX_NAME_LENGTH
	_name_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_edit.custom_minimum_size = Vector2(0, 64)
	_name_edit.add_theme_font_size_override("font_size", 32)
	_name_edit.text_submitted.connect(func(_t): _on_create_profile())
	content.add_child(_name_edit)
	var ok := _button("Mulai Petualangan", 60, 28)
	ok.pressed.connect(_on_create_profile)
	content.add_child(ok)
	var back := _button("Kembali", 46, 22)
	back.pressed.connect(func(): _show_only(_start_page))
	content.add_child(back)
	return content.get_parent()


func _open_name_page(slot: int) -> void:
	_name_slot = slot
	_name_edit.text = ""
	_show_only(_name_page)
	_name_edit.grab_focus()


func _on_create_profile() -> void:
	if ProfileManager.create(_name_slot, _name_edit.text):
		StoryFlow.continue_profile()     # profil baru: intro -> tutorial


## Tampilkan satu halaman saja.
func _show_only(page: Control) -> void:
	for p in [_start_page, _load_page, _name_page, _hub_page, _difficulty_page, _deck_page]:
		if p != null:
			p.visible = p == page
	var title_screen := page in [_start_page, _load_page, _name_page]
	_title_bg.visible = title_screen
	if _library != null:
		_library.visible = not title_screen
	GameAudio.music("start_menu" if title_screen else "main_menu")


# ============================================================
# HALAMAN DIFFICULTY: pilih fundamental yang ingin dilatih
# ============================================================
func _build_difficulty_page() -> Control:
	var content := _paper_page(900)
	content.add_child(_label("Pilih fundamental yang ingin dilatih", 40, INK))
	content.add_child(_label("Hanya pola yang dicentang yang muncul saat memainkan kartu. Drawing tool untuk pola lain tidak akan muncul di run ini.", 22, INK_MUTED))

	var options := GridContainer.new()
	options.columns = 2
	options.add_theme_constant_override("h_separation", 24)
	options.add_theme_constant_override("v_separation", 12)
	content.add_child(options)
	for shape in SHAPES:
		# satu kartu pilihan per pola: kotak centang besar + keterangan; klik di mana saja = centang
		var tile := PanelContainer.new()
		tile.custom_minimum_size = Vector2(380, 0)
		tile.add_theme_stylebox_override("panel", PaperUI.flat_box(10, PaperUI.PAPER, Color(INK, 0.5), 2))
		tile.mouse_filter = Control.MOUSE_FILTER_PASS
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 2)
		tile.add_child(box)
		var check := CheckBox.new()
		check.text = RunState.shape_label(str(shape["id"]))
		check.button_pressed = true
		check.focus_mode = Control.FOCUS_NONE
		PaperUI.style_checkbox(check, 32, 46)
		box.add_child(check)
		var desc := _label(str(shape["desc"]), 20, INK_MUTED)
		desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(desc)
		tile.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				check.button_pressed = not check.button_pressed)
		options.add_child(tile)
		_shape_checks[str(shape["id"])] = check

	_status_label = _label("", 20, Color(0.7, 0.3, 0.1))
	content.add_child(_status_label)

	var start := _button("Lanjut: Pilih Deck")
	start.pressed.connect(_on_start_pressed)
	start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start.custom_minimum_size.x = 440
	content.add_child(start)
	var back := _button("Kembali", 46, 22)
	back.pressed.connect(func(): _show_page(false))
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.custom_minimum_size.x = 300
	content.add_child(back)
	return content.get_meta("root")


func _show_page(difficulty: bool) -> void:
	_show_only(_difficulty_page if difficulty else _hub_page)
	if _status_label != null:
		_status_label.text = ""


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
	var content := _paper_page(1560)
	content.add_theme_constant_override("separation", 8)
	content.add_child(_label("Pilih deck", 42, INK))
	if RunSave.has_save():
		content.add_child(_label("Ada run tersimpan. Memulai run baru akan menghapus run tersimpan itu.", 19, Color(0.7, 0.3, 0.1)))
	content.add_child(_label("Deck Dasar selalu dipakai. Centang paket tambahan (boleh beberapa) sesuai build-mu. Paket kiri: beginner (terbuka). Paket kanan: Advance (beli di SHOP dengan Pure Ink).", 19, INK_MUTED))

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
	# daftar paket bisa di-scroll supaya kertas tidak keluar layar
	var pack_scroll := ScrollContainer.new()
	pack_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pack_scroll.custom_minimum_size = Vector2(0, 470)
	pack_scroll.add_child(grid)
	content.add_child(pack_scroll)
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
		box.custom_minimum_size = Vector2(770, 0)
		grid.add_child(box)

	_deck_count_label = _label("", 22, PaperUI.ACCENT.darkened(0.25))
	content.add_child(_deck_count_label)
	var start := _button("Mulai Run")
	start.pressed.connect(_on_deck_start_pressed)
	start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start.custom_minimum_size.x = 440
	content.add_child(start)
	var back := _button("Kembali", 46, 22)
	back.pressed.connect(func():
		_deck_page.visible = false
		_difficulty_page.visible = true)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.custom_minimum_size.x = 300
	content.add_child(back)
	return content.get_meta("root")


func _pack_box(title: String, desc: String, cards: String) -> Control:
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.55)
	sb.border_color = Color(0.12, 0.11, 0.16, 0.35)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", sb)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	panel.add_child(box)
	var check := CheckBox.new()
	check.text = title
	check.focus_mode = Control.FOCUS_NONE
	check.add_theme_font_size_override("font_size", 24)
	for cn in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_disabled_color"]:
		check.add_theme_color_override(cn, INK)
	box.add_child(check)
	for t in [desc, cards]:
		var l := Label.new()
		l.text = t
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", 18)
		l.add_theme_color_override("font_color", INK_MUTED)
		box.add_child(l)
	panel.set_meta("check", check)
	# Panel dipilih = bingkai emas + latar lebih terang. Klik di mana saja pada panel = centang.
	var paint := func(on: bool):
		sb.border_color = PaperUI.ACCENT if on else Color(0.12, 0.11, 0.16, 0.35)
		sb.set_border_width_all(4 if on else 2)
		sb.bg_color = Color(1.0, 0.93, 0.72, 0.9) if on else Color(1, 1, 1, 0.55)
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
			check.text = "[terkunci] %s - beli di SHOP (%d Pure Ink)" % [box.get_meta("title"), pack.price_pure_ink]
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
	RunState.start_new_run(_selected_shapes, _selected_packs(), pending_mode)   # juga mereset peta (RunStateMap.new_run)
	GameTransition.go(BattleConfig.MAP_SCENE)
