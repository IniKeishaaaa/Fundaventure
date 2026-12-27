class_name MenuBook
extends Control
## Buku terbuka (aset buku battle) dengan pembatas buku di sisi kanan sebagai tab.
##   MenuBook.open(host, "Koleksi", [{"label": "Kartu", "build": func(left, right): ...}, ...])
## build dipanggil tiap tab dipilih; left/right = VBoxContainer halaman kiri & kanan (sudah kosong).
## Tutup: tombol Tutup, Esc, atau klik di luar buku.

signal closed

const BOOK_TEX := "res://assets/textures/ui/book/Bukuopen.png"
const BOOK_SRC := Vector2(836, 469)
const LEFT_PAGE := Rect2(52, 44, 352, 360)     # px gambar sumber
const RIGHT_PAGE := Rect2(428, 44, 348, 360)
const BOOK_WIDTH := 1480.0
## Pita pembatas buku (gambar ui/book/btndefault/<TAB_ID>.png), ukuran & jarak antar pita
const TAB_ID := 1
const TAB_SIZE := Vector2(300, 132)
const TAB_STEP := 158.0
const INK := PaperUI.INK

var _book: TextureRect
var _left: VBoxContainer
var _right: VBoxContainer
var _tabs: Array = []
var _defs: Array = []
var _title := ""
var _current := -1
var _k := 1.0


static func open(host: Node, title: String, tabs: Array, start := 0) -> MenuBook:
	var b := MenuBook.new()
	b._title = title
	b._defs = tabs
	host.add_child(b)
	b._build()
	b.select(clampi(start, 0, maxi(0, tabs.size() - 1)))
	return b


func _build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 20
	var font: Font = load(BattleConfig.GAME_FONT)
	if font != null:
		var th := Theme.new()
		th.default_font = font
		theme = th
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			close())
	add_child(dim)

	_k = BOOK_WIDTH / BOOK_SRC.x
	var book_size := BOOK_SRC * _k
	var origin := Vector2((1920.0 - book_size.x) / 2.0 - 70.0, (1080.0 - book_size.y) / 2.0 - 10.0)
	_book = TextureRect.new()
	_book.texture = GameAssets.get_texture(BOOK_TEX)
	_book.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_book.stretch_mode = TextureRect.STRETCH_SCALE
	_book.position = origin
	_book.size = book_size
	_book.mouse_filter = Control.MOUSE_FILTER_STOP   # klik di buku tidak menutup
	_book.pivot_offset = book_size / 2.0
	add_child(_book)

	# pembatas buku (tab) di sisi kanan: semua pakai pita yang sama, pangkalnya menempel ke buku
	for i in _defs.size():
		var tab := BookTab.new()
		tab.setup(TAB_ID, TAB_SIZE, 1, true, str(_defs[i].get("tip", "")))
		tab.position = origin + Vector2(book_size.x - 50.0, 64.0 + i * TAB_STEP)
		tab.label.text = str(_defs[i]["label"])
		tab.label.add_theme_font_size_override("font_size", 36)
		tab.label.position.x = 46.0
		tab.label.size.x = TAB_SIZE.x - 96.0
		tab.pressed.connect(func():
			GameAudio.sfx("page")
			select(i))
		PaperUI.add_hover_blip(tab)
		add_child(tab)
		_tabs.append(tab)
	move_child(_book, -1)   # buku di depan pangkal pita

	_left = _page(LEFT_PAGE, origin)
	_right = _page(RIGHT_PAGE, origin)

	var close_btn := Button.new()
	close_btn.text = "Tutup"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.custom_minimum_size = Vector2(150, 50)
	close_btn.size = close_btn.custom_minimum_size
	close_btn.position = origin + Vector2(book_size.x - 170.0, book_size.y + 6.0)
	PaperUI.style_button(close_btn, 24)
	close_btn.pressed.connect(close)
	add_child(close_btn)

	modulate.a = 0.0
	_book.scale = Vector2(0.94, 0.94)
	var t := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "modulate:a", 1.0, 0.18)
	t.tween_property(_book, "scale", Vector2.ONE, 0.22)
	GameAudio.sfx("page")


func _page(r: Rect2, origin: Vector2) -> VBoxContainer:
	var holder := MarginContainer.new()
	holder.position = origin + r.position * _k
	holder.size = r.size * _k
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		holder.add_theme_constant_override("margin_" + side, 14)
	add_child(holder)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(box)
	return box


func select(i: int) -> void:
	if i < 0 or i >= _defs.size():
		return
	_current = i
	for j in _tabs.size():
		(_tabs[j] as BookTab).set_pinned(j == i)
	for c in _left.get_children() + _right.get_children():
		c.queue_free()
	_left.add_child(heading("%s - %s" % [_title, _defs[i]["label"]] if _defs.size() > 1 else _title, 42))
	var cb: Callable = _defs[i]["build"]
	if cb.is_valid():
		cb.call(_left, _right)


## Bangun ulang tab yang sedang terbuka (setelah membeli sesuatu, dll.)
func refresh() -> void:
	select(_current)


func close() -> void:
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.15)
	t.tween_callback(func():
		closed.emit()
		queue_free())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


# ============================================================
# Helper isi halaman
# ============================================================
static func heading(text: String, font_size := 40) -> Label:
	var l := text_label(text, font_size, INK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


static func text_label(text: String, font_size := 26, color := INK, wrap := true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func paper_button(text: String, cb: Callable, font_size := 28, accent := false) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 62)
	PaperUI.style_button(b, font_size, accent)
	b.pressed.connect(cb)
	return b


## ScrollContainer yang mengisi sisa halaman; isinya dikembalikan.
static func scroll(page: VBoxContainer, child: Control) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.mouse_filter = Control.MOUSE_FILTER_PASS
	child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(child)
	page.add_child(sc)
	return sc


## Judul bagian dengan garis tinta di kiri & kanan:  ——  Judul  ——
static func section(text: String, font_size := 26) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_rule())
	var l := text_label(text, font_size, PaperUI.ACCENT.darkened(0.25), false)
	row.add_child(l)
	row.add_child(_rule())
	return row


static func _rule() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.custom_minimum_size = Vector2(16, 2)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line := ColorRect.new()
	line.color = Color(INK, 0.45)
	line.anchor_right = 1.0
	line.anchor_top = 0.5
	line.anchor_bottom = 0.5
	line.offset_top = -1.0
	line.offset_bottom = 1.0
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(line)
	return c


## Baris info:  [ikon]  label .......... nilai
static func info_row(label: String, value: String, icon: Texture2D = null, font_size := 26, icon_tint := Color.WHITE) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if icon != null:
		var ic := icon_rect(icon, font_size * 1.5)
		ic.modulate = icon_tint
		row.add_child(ic)
	var l := text_label(label, font_size, PaperUI.MUTED_INK, false)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)
	var v := text_label(value, font_size + 2, INK, false)
	v.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(v)
	return row


static func icon_rect(tex: Texture2D, side: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(side, side)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## Label-label kecil berbingkai bulat (rarity, tipe, harga...), rata tengah.
static func chips(tags: Array, font_size := 21, color := INK) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for t in tags:
		var pc := PanelContainer.new()
		pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(color, 0.07)
		sb.border_color = Color(color, 0.55)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(16)
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		sb.content_margin_top = 3
		sb.content_margin_bottom = 5
		pc.add_theme_stylebox_override("panel", sb)
		pc.add_child(text_label(str(t), font_size, color, false))
		flow.add_child(pc)
	return flow


## Kotak catatan (latar krem, garis aksen di kiri) untuk penjelasan.
static func note(text: String, font_size := 24, color := INK) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.93, 0.87, 0.72, 0.45)
	sb.border_color = Color(PaperUI.ACCENT, 0.8)
	sb.border_width_left = 5
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 18
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 12
	pc.add_theme_stylebox_override("panel", sb)
	pc.add_child(text_label(text, font_size, color))
	return pc


static func gap(h: float) -> Control:
	var g := Control.new()
	g.custom_minimum_size = Vector2(0, h)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return g
