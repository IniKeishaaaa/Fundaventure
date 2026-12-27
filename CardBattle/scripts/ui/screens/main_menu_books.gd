class_name MainMenuBooks
## Isi buku-buku main menu rak buku (lihat MenuBook & LibraryMenu).
## PLAY: Story / Arcade.  COLLECTION: Kartu / Drawing Tool / Status / Musuh.
## SHOP: Max HP / Deck Advance (Pure Ink).  SETTING: Suara / Profil.
## Helper tampilan (section, info_row, chips, note) ada di MenuBook.

const INK := PaperUI.INK
const MUTED := PaperUI.MUTED_INK
const PURE_INK_COLOR := Color(0.4, 0.25, 0.7)
const GOOD_COLOR := Color(0.18, 0.5, 0.25)
const BAD_COLOR := Color(0.7, 0.2, 0.18)


# ============================================================
# PLAY
# ============================================================
static func play(menu: MainMenu) -> MenuBook:
	var tabs := [
		{"label": "Story", "build": func(left: VBoxContainer, right: VBoxContainer): _play_story(menu, left, right)},
		{"label": "Arcade", "build": func(left: VBoxContainer, right: VBoxContainer): _play_arcade(menu, left, right)},
	]
	return MenuBook.open(menu, "Main", tabs)


static func _play_story(menu: MainMenu, left: VBoxContainer, right: VBoxContainer) -> void:
	var book := _book_of(left)
	left.add_child(MenuBook.gap(6))
	left.add_child(MenuBook.note("Daki kembali dari dasar Abyss mengikuti peta Morren, kalahkan Voura, dan kembalikan warna dunia.", 26))
	left.add_child(MenuBook.gap(18))
	if RunSave.has_save():
		left.add_child(MenuBook.paper_button("Lanjutkan Run", func():
			if RunSave.load_run():
				GameTransition.go(BattleConfig.MAP_SCENE), 32, true))
		left.add_child(_ctext("Ada run tersimpan. Run baru akan menimpanya.", 22, MUTED))
		left.add_child(MenuBook.gap(8))
	left.add_child(MenuBook.paper_button("Run Baru", func():
		book.close()
		menu.start_new_run("story"), 32, not RunSave.has_save()))
	left.add_child(MenuBook.gap(10))
	left.add_child(MenuBook.section("Penguasa Abyss", 26))
	var pic := _portrait(VOURA_LAYERS, VOURA_CROP, Vector2(420, 220))
	pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	left.add_child(pic)
	_profile_stats(right)


static func _play_arcade(menu: MainMenu, left: VBoxContainer, right: VBoxContainer) -> void:
	var book := _book_of(left)
	left.add_child(MenuBook.gap(6))
	if not StoryFlow.arcade_unlocked():
		left.add_child(_ctext("Terkunci", 38, BAD_COLOR))
		left.add_child(MenuBook.note("Tamatkan story sekali untuk membuka mode Arcade.", 26))
	else:
		left.add_child(MenuBook.note("Run tanpa cerita. Setelah Voura kalah, kamu boleh lanjut ke putaran berikutnya yang makin sulit.", 26))
		left.add_child(MenuBook.gap(12))
		left.add_child(MenuBook.info_row("Rekor", "putaran %d" % MetaProgress.arcade_best_loop, _tex(GameAssets.ICON_END_TURN), 28))
		left.add_child(MenuBook.gap(12))
		left.add_child(MenuBook.paper_button("Mulai Arcade", func():
			book.close()
			menu.start_new_run("arcade"), 32, true))
	right.add_child(MenuBook.section("Tiap putaran", 30))
	right.add_child(MenuBook.info_row("HP musuh", "+25%", null, 28))
	right.add_child(MenuBook.info_row("Damage musuh", "+15%", null, 28))
	right.add_child(MenuBook.info_row("HP Nira pulih", "30%", null, 28))
	right.add_child(MenuBook.gap(10))
	right.add_child(MenuBook.note("Putaran bertambah tiap kali kamu memilih lanjut setelah Voura kalah.", 23, MUTED))


static func _profile_stats(page: VBoxContainer) -> void:
	MetaProgress.ensure_loaded()
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_portrait(NIRA_LAYERS, NIRA_CROP, Vector2(190, 200)))
	var who := VBoxContainer.new()
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	who.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name_l := MenuBook.text_label(MetaProgress.profile_name if MetaProgress.profile_name != "" else "Profil", 44, INK, false)
	who.add_child(name_l)
	who.add_child(MenuBook.text_label("Murid gambar dari Abyss", 23, MUTED))
	var badges: Array = ["Story tamat" if MetaProgress.story_cleared else "Story berjalan"]
	if StoryFlow.arcade_unlocked():
		badges.append("Arcade")
	var chip_row := MenuBook.chips(badges, 21, PaperUI.ACCENT.darkened(0.3))
	chip_row.alignment = FlowContainer.ALIGNMENT_BEGIN
	who.add_child(chip_row)
	top.add_child(who)
	page.add_child(top)
	page.add_child(MenuBook.section("Catatan petualang", 26))
	page.add_child(MenuBook.info_row("Pure Ink", str(MetaProgress.pure_ink), _tex(GameAssets.ICON_INK), 28, PURE_INK_COLOR.lightened(0.2)))
	page.add_child(MenuBook.info_row("Story", "tamat" if MetaProgress.story_cleared else "belum tamat", _tex(GameAssets.ICON_DECK), 28))
	page.add_child(MenuBook.info_row("Arcade", "terbuka" if StoryFlow.arcade_unlocked() else "terkunci", _tex(GameAssets.ICON_END_TURN), 28))
	if StoryFlow.arcade_unlocked():
		page.add_child(MenuBook.info_row("Rekor Arcade", "putaran %d" % MetaProgress.arcade_best_loop, null, 28))
	page.add_child(MenuBook.info_row("Max HP bonus", "+%d" % MetaProgress.bonus_max_hp(), null, 28))


# ============================================================
# COLLECTION
# ============================================================
static func collection(host: Node) -> MenuBook:
	var tabs := [
		{"label": "Kartu", "build": _col_cards},
		{"label": "Alat", "tip": "Drawing tool", "build": _col_tools},
		{"label": "Status", "tip": "Status effect", "build": _col_status},
		{"label": "Musuh", "build": _col_enemies},
	]
	return MenuBook.open(host, "Koleksi", tabs)


static func _col_cards(left: VBoxContainer, right: VBoxContainer) -> void:
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	MenuBook.scroll(left, grid)
	var list := CardDatabase.all_templates()
	list.sort_custom(func(a: CardData, b: CardData) -> bool:
		return a.type < b.type if a.type != b.type else a.display_name < b.display_name)
	for c in list:
		var ui := CardUI.new()
		ui.setup(c, true, 0.92)
		ui.pressed.connect(_show_card.bind(c, right))
		grid.add_child(ui)
	if not list.is_empty():
		_show_card(list[0], right)


static func _show_card(c: CardData, right: VBoxContainer) -> void:
	_clear(right)
	var big := CardUI.new()
	big.setup(c, true, 1.75)
	big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.add_child(_center(big))
	right.add_child(MenuBook.heading(c.display_name, 38))
	var tags: Array = [CardData.type_label(c.type), Rarity.label(c.rarity), "%d Ink" % c.ink_cost]
	if c.fundalized:
		tags.append("Fundalized")
	if c.remained:
		tags.append("Remained")
	right.add_child(MenuBook.chips(tags, 22))
	right.add_child(MenuBook.note(c.description, 25))


static func _col_tools(left: VBoxContainer, right: VBoxContainer) -> void:
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	MenuBook.scroll(left, grid)
	var tools := DrawingToolDB.all_tools()
	for t in tools:
		var b := Button.new()
		b.custom_minimum_size = Vector2(140, 128)
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = t.display_name
		b.icon = t.icon
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		PaperUI.style_button(b, 16)
		b.add_theme_constant_override("icon_max_width", 92)
		b.pressed.connect(_show_tool.bind(t, right))
		grid.add_child(b)
	if not tools.is_empty():
		_show_tool(tools[0], right)


static func _show_tool(t: DrawingToolData, right: VBoxContainer) -> void:
	_clear(right)
	const SCALE := 1.6
	var ui := ToolCardUI.new()
	ui.setup(t, "", 0, true)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.scale = Vector2(SCALE, SCALE)
	var wrap := Control.new()
	wrap.custom_minimum_size = ToolCardUI.BOX_SIZE * SCALE
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(ui)
	right.add_child(_center(wrap))
	right.add_child(MenuBook.gap(6))
	var info: Array = [Rarity.label(t.rarity)]
	info.append("stack maks %d" % t.max_stack if t.is_stackable() else "tidak bisa di-stack")
	if t.is_evolved:
		info.append("versi evolve")
	right.add_child(MenuBook.chips(info, 22))
	if not t.shapes.is_empty():
		right.add_child(MenuBook.gap(6))
		right.add_child(MenuBook.section("Pola", 26))
		right.add_child(MenuBook.chips(Array(t.shapes).map(RunState.shape_label), 22, PaperUI.ACCENT.darkened(0.3)))


static func _col_status(left: VBoxContainer, right: VBoxContainer) -> void:
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	MenuBook.scroll(left, list)
	for key in StatusManager.STATUS_NAMES:
		var bad := StatusManager.DEBUFF_KEYS.has(key)
		var row := Button.new()
		row.custom_minimum_size = Vector2(0, 62)
		row.focus_mode = Control.FOCUS_NONE
		PaperUI.style_button(row, 28)
		var h := HBoxContainer.new()
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		h.offset_left = 14
		h.offset_right = -26
		h.offset_bottom = -6          # bayangan bawah tombol
		h.add_theme_constant_override("separation", 14)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(h)
		var icon := StatusIcon.new()
		icon.setup(str(key))
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(icon)
		var name_l := MenuBook.text_label(str(StatusManager.STATUS_NAMES[key]), 28, INK, false)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_l.size_flags_vertical = Control.SIZE_FILL
		h.add_child(name_l)
		var tag := MenuBook.text_label("buruk" if bad else "bagus", 21, BAD_COLOR if bad else GOOD_COLOR, false)
		tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tag.size_flags_vertical = Control.SIZE_FILL
		h.add_child(tag)
		row.pressed.connect(_show_status.bind(str(key), right))
		list.add_child(row)
	if not StatusManager.STATUS_NAMES.is_empty():
		_show_status(str(StatusManager.STATUS_NAMES.keys()[0]), right)


static func _show_status(key: String, right: VBoxContainer) -> void:
	_clear(right)
	const SCALE := 2.8
	var icon := StatusIcon.new()
	icon.setup(key)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.pivot_offset = Vector2.ZERO
	icon.scale = Vector2(SCALE, SCALE)
	var holder := Control.new()
	holder.custom_minimum_size = icon.size * SCALE
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(icon)
	right.add_child(MenuBook.gap(8))
	right.add_child(_center(holder))
	right.add_child(MenuBook.heading(str(StatusManager.STATUS_NAMES.get(key, key)), 40))
	var bad := StatusManager.DEBUFF_KEYS.has(key)
	right.add_child(MenuBook.chips(["Efek buruk" if bad else "Efek bagus"], 22, BAD_COLOR if bad else GOOD_COLOR))
	right.add_child(MenuBook.gap(4))
	var friendly := str(TutorialDirector.STATUS_TUTORIAL.get(key, ""))
	if friendly != "":
		right.add_child(MenuBook.note(friendly, 25))
	var detail := str(StatusManager.STATUS_DESC.get(key, ""))
	if detail != "":
		right.add_child(MenuBook.section("Detail", 26))
		right.add_child(MenuBook.text_label(detail, 24, MUTED))
	var sources := _cards_giving(key)
	if not sources.is_empty():
		right.add_child(MenuBook.section("Didapat dari kartu", 26))
		right.add_child(MenuBook.chips(sources.slice(0, 3) + (["+%d lagi" % (sources.size() - 3)] if sources.size() > 3 else []), 21, PaperUI.ACCENT.darkened(0.3)))


## Nama kartu yang memberi status `key` (fx[key] atau pasif "<key>_...").
static func _cards_giving(key: String) -> Array:
	var out: Array = []
	for c in CardDatabase.all_templates():
		if c.fx.has(key) or str(c.fx.get("passive", "")).begins_with(key):
			out.append(c.display_name)
	out.sort()
	return out


static func _col_enemies(left: VBoxContainer, right: VBoxContainer) -> void:
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	MenuBook.scroll(left, list)
	var first: EnemyData = null
	for cat in [EnemyData.Category.NORMAL, EnemyData.Category.ELITE, EnemyData.Category.BOSS]:
		var group := EnemyDatabase.by_category(cat, false)
		if group.is_empty():
			continue
		list.add_child(MenuBook.section(EnemyData.category_label(cat), 28))
		for e in group:
			var b := MenuBook.paper_button(e.display_name, _show_enemy.bind(e, right), 27)
			b.custom_minimum_size.y = 58
			list.add_child(b)
			if first == null:
				first = e
	if first != null:
		_show_enemy(first, right)


static func _show_enemy(e: EnemyData, right: VBoxContainer) -> void:
	_clear(right)
	if e.sprite != null:
		var pic := MenuBook.icon_rect(e.sprite, 250)
		pic.custom_minimum_size.x = 0
		right.add_child(pic)
	right.add_child(MenuBook.heading(e.display_name, 38))
	right.add_child(MenuBook.chips([EnemyData.category_label(e.category), "HP %d" % e.max_hp, "Serangan %d" % e.attack], 22))
	if e.description != "":
		right.add_child(MenuBook.note(e.description, 24))
	var names: Array = []
	for a in e.actions:
		if a != null and not names.has(a.display_name):
			names.append(a.display_name)
	if not names.is_empty():
		right.add_child(MenuBook.section("Aksi", 26))
		right.add_child(MenuBook.chips(names, 21, PaperUI.ACCENT.darkened(0.3)))


# ============================================================
# SHOP (upgrade permanen)
# ============================================================
static func shop(menu: MainMenu) -> MenuBook:
	var tabs := [
		{"label": "Max HP", "build": func(left: VBoxContainer, right: VBoxContainer): _shop_hp(left, right)},
		{"label": "Deck", "tip": "Deck Advance", "build": func(left: VBoxContainer, right: VBoxContainer): _shop_decks(menu, left, right)},
	]
	return MenuBook.open(menu, "Upgrade", tabs)


static func _shop_hp(left: VBoxContainer, right: VBoxContainer) -> void:
	MetaProgress.ensure_loaded()
	var book := _book_of(left)
	var mc := MetaProgress.config()
	var base := RunState.config().player_max_hp
	left.add_child(_pure_ink_label())
	left.add_child(MenuBook.section("Max HP", 28))
	left.add_child(MenuBook.info_row("Level", "%d / %d" % [MetaProgress.max_hp_level, mc.max_hp_max_level], null, 28))
	left.add_child(MenuBook.info_row("Max HP awal run", "%d  (+%d)" % [base + MetaProgress.bonus_max_hp(), MetaProgress.bonus_max_hp()], null, 28))
	left.add_child(MenuBook.info_row("Tambahan per level", "+%d HP" % mc.max_hp_per_level, null, 28))
	left.add_child(MenuBook.gap(14))
	var b: Button
	if MetaProgress.max_hp_maxed():
		b = MenuBook.paper_button("Sudah maksimal", func(): pass)
		b.disabled = true
	else:
		b = MenuBook.paper_button("Beli level %d  (%d Pure Ink)" % [MetaProgress.max_hp_level + 1, MetaProgress.max_hp_upgrade_cost()], func():
			if MetaProgress.buy_max_hp():
				GameAudio.sfx("coin")
				book.refresh(), 28, true)
		b.disabled = not MetaProgress.can_buy_max_hp()
	left.add_child(b)
	right.add_child(MenuBook.heading("Pure Ink", 38))
	right.add_child(_center(MenuBook.icon_rect(_tex(GameAssets.ICON_INK), 120)))
	right.get_child(-1).get_child(0).modulate = PURE_INK_COLOR.lightened(0.2)
	right.add_child(MenuBook.note("Pure Ink didapat dari menjelajah ruangan dan menang battle. Tetap tersimpan walau kalah, jadi tiap run membuatmu makin kuat.", 25))


static func _shop_decks(menu: MainMenu, left: VBoxContainer, right: VBoxContainer) -> void:
	MetaProgress.ensure_loaded()
	var book := _book_of(left)
	left.add_child(_pure_ink_label())
	left.add_child(_ctext("Dibeli sekali, lalu bisa dicentang saat memilih deck.", 22, MUTED))
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	MenuBook.scroll(left, list)
	var first: DeckPack = null
	for pack in RunState.config().deck_packs:
		if pack == null or pack.unlocked_by_default:
			continue
		var pk: DeckPack = pack
		var b: Button
		if MetaProgress.is_pack_unlocked(pk):
			b = MenuBook.paper_button("%s  -  sudah dibeli" % pk.display_name, _show_pack.bind(pk, right), 25)
		else:
			b = MenuBook.paper_button("%s  (%d Pure Ink)" % [pk.display_name, pk.price_pure_ink], func():
				_show_pack(pk, right)
				if MetaProgress.buy_pack(pk):
					GameAudio.sfx("coin")
					menu.refresh_deck_locks()
					book.refresh(), 25, MetaProgress.can_buy_pack(pk))
		b.mouse_entered.connect(_show_pack.bind(pk, right))
		list.add_child(b)
		if first == null:
			first = pk
	if first != null:
		_show_pack(first, right)


static func _show_pack(pk: DeckPack, right: VBoxContainer) -> void:
	_clear(right)
	right.add_child(MenuBook.heading(pk.display_name, 38))
	var state := "Sudah dibeli" if MetaProgress.is_pack_unlocked(pk) else "%d Pure Ink" % pk.price_pure_ink
	right.add_child(MenuBook.chips([state], 22, PURE_INK_COLOR))
	right.add_child(MenuBook.note(pk.description, 25))
	right.add_child(MenuBook.section("Isi kartu", 26))
	right.add_child(MenuBook.text_label(MainMenu._card_names(pk.cards), 23, MUTED))


static func _pure_ink_label() -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	var ic := MenuBook.icon_rect(_tex(GameAssets.ICON_INK), 48)
	ic.modulate = PURE_INK_COLOR.lightened(0.2)
	row.add_child(ic)
	var l := MenuBook.text_label("Pure Ink: %d" % MetaProgress.pure_ink, 36, PURE_INK_COLOR, false)
	row.add_child(l)
	return row


# ============================================================
# SETTING
# ============================================================
static func setting(menu: MainMenu) -> MenuBook:
	var tabs := [
		{"label": "Suara", "build": func(left: VBoxContainer, right: VBoxContainer): _set_audio(left, right)},
		{"label": "Profil", "build": func(left: VBoxContainer, right: VBoxContainer): _set_profile(menu, left, right)},
	]
	return MenuBook.open(menu, "Pengaturan", tabs)


static func _set_audio(left: VBoxContainer, right: VBoxContainer) -> void:
	var am: Node = Engine.get_main_loop().root.get_node_or_null("/root/AudioManager")
	left.add_child(MenuBook.gap(10))
	for kind in ["music", "sfx"]:
		left.add_child(MenuBook.section("Musik" if kind == "music" else "Efek Suara", 30))
		var s := _ink_slider()
		if am != null:
			s.value = am.music_level if kind == "music" else am.sfx_level
		var k: String = kind
		var pct := _ctext("%d%%" % roundi(s.value * 100.0), 26, MUTED)
		s.value_changed.connect(func(v: float):
			pct.text = "%d%%" % roundi(v * 100.0)
			if am == null:
				return
			if k == "music":
				am.set_music_level(v)
			else:
				am.set_sfx_level(v)
				am.play_sfx("card")
			am.save_settings())
		left.add_child(s)
		left.add_child(pct)
		left.add_child(MenuBook.gap(16))
	right.add_child(MenuBook.heading("Suara", 38))
	right.add_child(MenuBook.note("Volume tersimpan otomatis dan berlaku untuk semua profil.", 25))
	right.add_child(MenuBook.gap(6))
	right.add_child(MenuBook.info_row("Musik", "menu, map, battle", null, 24))
	right.add_child(MenuBook.info_row("Efek suara", "kartu, serangan, VN", null, 24))


## Slider bergaya tinta: garis gelap tebal, isi oranye.
static func _ink_slider() -> HSlider:
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.custom_minimum_size = Vector2(0, 44)
	s.focus_mode = Control.FOCUS_NONE
	var track := StyleBoxFlat.new()
	track.bg_color = Color(INK, 0.18)
	track.set_corner_radius_all(6)
	track.content_margin_top = 6
	track.content_margin_bottom = 6
	var fill := track.duplicate() as StyleBoxFlat
	fill.bg_color = PaperUI.ACCENT
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
	return s


static func _set_profile(menu: MainMenu, left: VBoxContainer, right: VBoxContainer) -> void:
	_profile_stats(left)
	var book := _book_of(left)
	right.add_child(MenuBook.gap(10))
	var entries := [
		["Ganti Profil", "Pilih atau buat profil lain.", func():
			book.close()
			menu.go_title(true)],
		["Ke Layar Judul", "Kembali ke layar awal.", func():
			book.close()
			menu.go_title(false)],
		["Keluar Game", "Progres sudah tersimpan otomatis.", func(): menu.get_tree().quit()],
	]
	for e in entries:
		right.add_child(MenuBook.paper_button(e[0], e[2], 30))
		right.add_child(_ctext(e[1], 22, MUTED))
		right.add_child(MenuBook.gap(12))


# ============================================================
const NIRA_LAYERS := ["res://assets/textures/story/nira/nira_base.png", "res://assets/textures/story/nira/face_neutral.png"]
const NIRA_CROP := Rect2(330, 90, 500, 520)
const VOURA_LAYERS := ["res://assets/textures/story/voura/voura_vn.png"]
const VOURA_CROP := Rect2(160, 40, 820, 560)


## Potret berbingkai: layer gambar VN (ukuran kanvas sama) dipotong ke `crop` (px sumber).
static func _portrait(layers: Array, crop: Rect2, box: Vector2) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", PaperUI.flat_box(8, Color(0.93, 0.9, 0.84), INK, 3))
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var holder := Control.new()
	holder.custom_minimum_size = box
	holder.clip_contents = true
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(holder)
	for path in layers:
		var tex := _tex(str(path))
		if tex == null:
			continue
		var at := AtlasTexture.new()
		at.atlas = tex
		at.region = crop
		var r := TextureRect.new()
		r.texture = at
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(r)
	return frame


static func _book_of(page: Control) -> MenuBook:
	return page.get_parent().get_parent() as MenuBook


static func _tex(path: String) -> Texture2D:
	return GameAssets.get_texture(path)


static func _clear(box: Container) -> void:
	for c in box.get_children():
		c.queue_free()


## Label teks rata tengah (melar selebar halaman, jadi tidak terlipat per huruf).
static func _ctext(text: String, font_size := 24, color := INK) -> Label:
	var l := MenuBook.text_label(text, font_size, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static func _center(c: Control) -> CenterContainer:
	var cc := CenterContainer.new()
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.add_child(c)
	return cc
