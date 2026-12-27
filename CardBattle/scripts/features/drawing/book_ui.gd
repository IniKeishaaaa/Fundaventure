@tool
class_name BookUI
extends Control

# Buku yang selalu ada di layar battle:
# - Idle (memilih kartu): buku agak tertutup (Bukuclose.png) di bawah, kartu di tangan tampil di ATAS buku
# - Kartu dipilih       : buku naik & terbuka (Bukuopen.png). Kiri = kartu yang dipilih, kanan = gambar pola
# - Selesai menggambar  : kartu dipakai, buku turun & kembali agak tertutup
#
# POSISI & UKURAN diatur dari node "Layout" di scenes/battle/battle.tscn (kotak BookIdle, BookDrawing,
# LeftPage, RightPage, Tab*) -> cukup geser kotaknya di editor, tidak perlu ubah kode.

signal confirmed(score: float)   # gambar dikumpulkan. score = akurasi 0.0 - 1.0 (tier efek dihitung lewat DrawingRules)
signal cancelled                 # buku ditutup tanpa menggambar

signal skip_pressed              # pemain menekan pita End Turn
signal discard_pressed           # pemain menekan pita Discard (lihat Discard pile)
signal deck_pressed              # pemain menekan pita Deck (lihat Card in deck)

const BOOK_CLOSED := "res://assets/textures/ui/book/Bukuclose.png"
const BOOK_OPEN := "res://assets/textures/ui/book/Bukuopen.png"

# ----- Pita di sisi buku -----
# 1 = end turn   2 = kartu discard   3 = ink poin (tidak bisa diklik)   4 = kartu di deck
# Bentuk pita berganti dari btndefault ke btnholder saat disorot / diklik.
const TAB_DEFAULT := "res://assets/textures/ui/book/btndefault/%d.png"
const TAB_HOLD := "res://assets/textures/ui/book/btnholder/%d.png"
## Area badan tiap pita (0-1) yang aman untuk teks & ikon, sesuai bentuk gambar btndefault/<n>.png
const TAB_SAFE := {
	1: Rect2(0.05, 0.2, 0.76, 0.52),
	2: Rect2(0.05, 0.16, 0.78, 0.5),
	3: Rect2(0.16, 0.2, 0.8, 0.58),
	4: Rect2(0.09, 0.14, 0.85, 0.6),
}
const TAB_ICONS := {
	"end_turn": GameAssets.ICON_END_TURN,
	"discard": GameAssets.ICON_DISCARD,
	"ink": GameAssets.ICON_INK,
	"deck": GameAssets.ICON_DECK,
}
const TAB_NODES := {1: "TabEndTurn", 2: "TabDiscard", 3: "TabInk", 4: "TabDeck"}
const TAB_Z := 6               # di atas kartu di tangan (kartu = z 5)

const CLOSED_Z := 0            # buku idle di bawah kartu di tangan (kartu = z 5)
const OPEN_Z := 20             # buku terbuka di atas kartu
const ANIM_TIME := 0.32        # durasi animasi buku naik / turun (detik)
const SLIDE_DISTANCE := 420.0  # seberapa jauh buku bergeser ke bawah saat berganti (px)

const SCORE_TEXT_COLOR := Color(0.1, 0.1, 0.18)
const CARD_FIT := 0.95        # seberapa penuh kartu mengisi halaman kiri (1.0 = pas)
const SHAPE_NAMES := {"line": "garis", "square": "kotak", "triangle": "segitiga", "circle": "lingkaran"}

## Sumber posisi (node Layout di scene battle). Null = pakai posisi bawaan BattleLayout.DEFAULTS.
var layout: BattleLayout

# ----- Kesulitan gambar -----
# drawing_tolerance: toleransi jarak goresan dari garis panduan (persen ukuran bentuk, makin kecil = makin sulit).
#   Diisi controller dari RoomConfig (data/rooms/*.tres): normal 0.24, elite 0.18, boss 0.14.
# shape_pool: pola yang boleh muncul, dari pilihan difficulty di menu (RunState.shapes).
var drawing_tolerance := 0.24
var shape_pool: Array[String] = []

# Jeda (detik) setelah klik dilepas sebelum kartu otomatis terpakai.
# Selama jeda ini pemain masih bisa menambah goresan (untuk kotak/segitiga yang butuh beberapa goresan).
# Isi 0.0 kalau kartu harus langsung terpakai begitu klik dilepas.
const SUBMIT_DELAY := 0.6

var cards: Array[CardData] = []
var pad: DrawPad
var is_open := false
var _closing_book: Control      # halaman yang sedang animasi menutup (dihapus kalau buku dibuka lagi sebelum selesai)
var current_shape := ""   # bentuk panduan kartu yang sedang / terakhir digambar: line, square, triangle, circle

var _closed_book: Control
var _open_book: Control
var _score_label: Label
var _tol_px := 10.0
var _submit_token := 0         # penanda timer kirim otomatis (supaya timer lama diabaikan)

var _tabs: Dictionary = {}     # nomor pita -> BookTab
var _tabs_root: Control
var _tabs_tween: Tween
var _book_tween: Tween


func _r(path: String) -> Rect2:
	return layout.rect(path) if layout != null and is_instance_valid(layout) else BattleLayout.default_rect(path)


# ============================================================
# Bentuk panduan (koordinat -1..1, pusat di 0,0)
# ============================================================
static func _shape_points(kind: String) -> PackedVector2Array:
	var pts := PackedVector2Array()
	match kind:
		"circle":
			for i in 40:
				var a := TAU * i / 40.0
				pts.append(Vector2(cos(a), sin(a)) * 0.95)
		"line":
			# Garis lurus dengan kemiringan acak: datar, tegak, atau diagonal
			var ang := float(randi() % 4) * PI / 4.0
			var d := Vector2(cos(ang), sin(ang)) * 0.9
			pts = PackedVector2Array([-d, d])
		"square":
			pts = PackedVector2Array([Vector2(-0.8, -0.8), Vector2(0.8, -0.8), Vector2(0.8, 0.8), Vector2(-0.8, 0.8)])
		"triangle":
			pts = PackedVector2Array([Vector2(0, -0.9), Vector2(0.95, 0.75), Vector2(-0.95, 0.75)])
		"diamond":
			pts = PackedVector2Array([Vector2(0, -0.95), Vector2(0.7, 0), Vector2(0, 0.95), Vector2(-0.7, 0)])
		"hexagon":
			for i in 6:
				var a := TAU * i / 6.0 - PI / 2.0
				pts.append(Vector2(cos(a), sin(a)) * 0.95)
		"cross":
			pts = PackedVector2Array([
				Vector2(-0.3, -0.9), Vector2(0.3, -0.9), Vector2(0.3, -0.3), Vector2(0.9, -0.3),
				Vector2(0.9, 0.3), Vector2(0.3, 0.3), Vector2(0.3, 0.9), Vector2(-0.3, 0.9),
				Vector2(-0.3, 0.3), Vector2(-0.9, 0.3), Vector2(-0.9, -0.3), Vector2(-0.3, -0.3)])
		"star":
			for i in 10:
				var r := 0.95 if i % 2 == 0 else 0.4
				var a := -PI / 2.0 + i * PI / 5.0
				pts.append(Vector2(cos(a), sin(a)) * r)
		"heart":
			for i in 40:
				var t := TAU * i / 40.0
				var x := 16.0 * pow(sin(t), 3)
				var y := -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
				pts.append(Vector2(x, y + 2.0) / 17.0)
		"bolt":
			pts = PackedVector2Array([
				Vector2(0.2, -0.95), Vector2(-0.6, 0.1), Vector2(-0.05, 0.1),
				Vector2(-0.25, 0.95), Vector2(0.6, -0.15), Vector2(0.05, -0.15)])
	return pts


# ============================================================
# Buku tertutup (dipanggil sekali saat UI dibangun)
# ============================================================
func _ready() -> void:
	setup()


func setup() -> void:
	if _closed_book != null:
		return   # sudah dibuat
	z_index = CLOSED_Z
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var idle := _r("BookIdle")
	var tex := GameAssets.get_texture(BOOK_CLOSED)
	if tex != null:
		var rect := TextureRect.new()
		rect.texture = tex
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_SCALE
		_closed_book = rect
	else:
		# Placeholder kalau gambar buku tertutup belum ada
		var box := ColorRect.new()
		box.color = Color(0.45, 0.3, 0.2)
		_closed_book = box
	_closed_book.name = "ClosedBook"
	_closed_book.mouse_filter = Control.MOUSE_FILTER_IGNORE   # tidak boleh menghalangi klik ke kartu
	_closed_book.position = idle.position
	_closed_book.size = idle.size
	_closed_book.pivot_offset = idle.size / 2.0
	add_child(_closed_book)
	_make_tabs()
	_layout_tabs(false, false)


## Bangun ulang buku dari posisi Layout terbaru (dipakai editor saat kotak Layout digeser).
func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_closed_book = null
	_open_book = null
	_tabs.clear()
	is_open = false
	setup()


# ============================================================
# Buka buku
# ============================================================
# card_list = kartu yang dipilih pemain (tampil di halaman kiri)
func open(card_list: Array[CardData]) -> void:
	if is_open:
		return
	setup()   # jaga-jaga kalau belum dibuat
	# Kartu berikutnya dimainkan saat buku masih menutup: hapus halaman lama sekarang juga,
	# kalau tidak halaman itu (garis gambar + kartu sebelumnya) tertinggal melayang di layar.
	if _closing_book != null and is_instance_valid(_closing_book):
		_closing_book.queue_free()
	_closing_book = null
	is_open = true
	_submit_token += 1
	cards = card_list.duplicate()
	z_index = OPEN_Z   # buku terbuka tampil di atas kartu

	var open_tex := GameAssets.get_texture(BOOK_OPEN)
	var draw := _r("BookDrawing")
	var idle := _r("BookIdle")
	var book_size := draw.size

	_open_book = Control.new()
	_open_book.name = "OpenBook"
	_open_book.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_open_book.size = book_size
	add_child(_open_book)

	if open_tex != null:
		var page := TextureRect.new()
		page.texture = open_tex
		page.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		page.stretch_mode = TextureRect.STRETCH_SCALE
		page.mouse_filter = Control.MOUSE_FILTER_IGNORE
		page.size = book_size
		_open_book.add_child(page)
	else:
		var paper := ColorRect.new()
		paper.color = Color(0.95, 0.92, 0.85)
		paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
		paper.size = book_size
		_open_book.add_child(paper)

	_build_content(book_size)

	# Animasi geser + fade: buku idle turun sambil memudar, buku terbuka naik sambil muncul
	_open_book.position = draw.position + Vector2(0, SLIDE_DISTANCE)
	_open_book.modulate.a = 0.0
	if _book_tween != null:
		_book_tween.kill()
	_book_tween = create_tween()
	_book_tween.set_parallel(true)
	_book_tween.set_trans(Tween.TRANS_CUBIC)
	_book_tween.set_ease(Tween.EASE_OUT)
	_book_tween.tween_property(_closed_book, "position", idle.position + Vector2(0, SLIDE_DISTANCE), ANIM_TIME * 0.6)
	_book_tween.tween_property(_closed_book, "modulate:a", 0.0, ANIM_TIME * 0.6)
	_book_tween.tween_property(_open_book, "position", draw.position, ANIM_TIME)
	_book_tween.tween_property(_open_book, "modulate:a", 1.0, ANIM_TIME * 0.8)
	_book_tween.chain().tween_callback(func(): _closed_book.visible = false)
	_layout_tabs(true, true)


func _build_content(_bs: Vector2) -> void:
	# --- Halaman kiri: kartu yang dipilih (berjajar, sedikit bertumpuk kalau banyak) ---
	var lp := _r("BookDrawing/LeftPage")
	var n := cards.size()
	var csz := CardUI.CARD_SIZE
	var fit := minf(lp.size.y / csz.y, lp.size.x / (csz.x * (1.0 + 0.7 * maxi(0, n - 1)))) * CARD_FIT
	var cw := csz.x * fit
	var step := 0.0
	if n > 1:
		step = minf(cw, (lp.size.x - cw) / (n - 1))
	var total := cw + step * maxi(0, n - 1)
	var x0 := lp.position.x + (lp.size.x - total) / 2.0
	var y0 := lp.position.y + (lp.size.y - csz.y * fit) / 2.0
	for i in n:
		var card_ui := CardUI.new()
		card_ui.setup(cards[i], true)
		card_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_ui.size = csz
		card_ui.pivot_offset = Vector2.ZERO
		card_ui.scale = Vector2.ONE * fit
		card_ui.position = Vector2(x0 + step * i, y0)
		_open_book.add_child(card_ui)

	# --- Halaman kanan: area menggambar + garis panduan ---
	var rp := _r("BookDrawing/RightPage")
	pad = DrawPad.new()
	pad.position = rp.position
	pad.size = rp.size
	pad.changed.connect(_on_pad_changed)
	pad.stroke_started.connect(_on_stroke_started)
	pad.stroke_finished.connect(_on_stroke_finished)
	_open_book.add_child(pad)

	# Pilih bentuk acak dari pola yang dipilih di menu difficulty
	var pool: Array = shape_pool
	if pool.is_empty():
		pool = ["line", "square", "triangle", "circle"]
	var kind: String = pool[randi() % pool.size()]
	current_shape = kind
	var radius := minf(rp.size.x, rp.size.y) / 2.0 * 0.88
	var center := rp.size / 2.0
	var pts := PackedVector2Array()
	for p in _shape_points(kind):
		pts.append(center + p * radius)
	pad.set_shape(pts)
	_tol_px = radius * drawing_tolerance

	# --- Info akurasi di bawah halaman kanan (tidak ada tombol) ---
	_score_label = Label.new()
	_score_label.position = Vector2(rp.position.x, rp.end.y - 44.0)   # di bagian bawah halaman kanan
	_score_label.size = Vector2(rp.size.x, 42)
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_score_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_score_label.add_theme_font_size_override("font_size", 18)
	_score_label.add_theme_color_override("font_color", SCORE_TEXT_COLOR)
	_score_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_open_book.add_child(_score_label)

	_update_score()


# ============================================================
# Tutup buku
# ============================================================
func _close_book(accepted: bool) -> void:
	if not is_open:
		return
	_submit_token += 1   # batalkan timer kirim otomatis yang masih menunggu
	var score := 0.0
	if accepted and pad != null:
		score = pad.score(_tol_px)

	is_open = false
	var closing := _open_book
	_closing_book = closing
	_open_book = null
	pad = null
	_score_label = null
	_layout_tabs(false, true)

	# Geser + fade: buku terbuka turun sambil memudar, buku idle naik kembali sambil muncul
	var idle := _r("BookIdle")
	_closed_book.visible = true
	if _book_tween != null:
		_book_tween.kill()
	_book_tween = create_tween()
	_book_tween.set_parallel(true)
	_book_tween.set_trans(Tween.TRANS_CUBIC)
	if closing != null:
		_book_tween.tween_property(closing, "position", closing.position + Vector2(0, SLIDE_DISTANCE), ANIM_TIME * 0.7).set_ease(Tween.EASE_IN)
		_book_tween.tween_property(closing, "modulate:a", 0.0, ANIM_TIME * 0.6)
	_book_tween.tween_property(_closed_book, "position", idle.position, ANIM_TIME).set_ease(Tween.EASE_OUT).set_delay(ANIM_TIME * 0.3)
	_book_tween.tween_property(_closed_book, "modulate:a", 1.0, ANIM_TIME * 0.7).set_delay(ANIM_TIME * 0.3)
	_book_tween.chain().tween_callback(func():
		if closing != null and is_instance_valid(closing):
			closing.queue_free()
		if _closing_book == closing:
			_closing_book = null
		z_index = CLOSED_Z)   # buku idle kembali di belakang kartu

	if accepted:
		confirmed.emit(score)
	else:
		cancelled.emit()


# ============================================================
# Pita: dibuat, diposisikan, dan diisi teks
# ============================================================
func _make_tabs() -> void:
	_tabs_root = Control.new()
	_tabs_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tabs_root.z_index = TAB_Z
	add_child(_tabs_root)

	# [nomor, sisi (-1 kiri / 1 kanan), bisa diklik, tooltip, teks awal, keterangan]
	var defs := [
		[1, 1, true, "Akhiri giliran (End Turn)", "Akhiri Giliran", "", "end_turn"],
		[2, 1, true, "Kartu yang sudah dipakai (Discard pile)", "0", "BUANG", "discard"],
		[3, -1, false, "", "0/0", "INK", "ink"],
		[4, -1, true, "Kartu di deck", "0", "DECK", "deck"],
	]
	for d in defs:
		var tab := BookTab.new()
		tab.name = TAB_NODES[d[0]]
		tab.setup(d[0], _r("BookIdle/" + TAB_NODES[d[0]]).size, d[1], d[2], d[3])
		tab.label.text = d[4]
		tab.set_caption(d[5], TAB_ICONS[d[6]], TAB_SAFE[d[0]])
		_tabs_root.add_child(tab)
		_tabs[d[0]] = tab
	(_tabs[1] as BookTab).pressed.connect(func(): skip_pressed.emit())
	(_tabs[2] as BookTab).pressed.connect(func(): discard_pressed.emit())
	(_tabs[4] as BookTab).pressed.connect(func(): deck_pressed.emit())


# Tempelkan pita ke tepi buku (idle atau terbuka) sesuai kotak Tab* di Layout. Saat buku berganti, pita ikut bergeser.
func _layout_tabs(book_open: bool, animate: bool) -> void:
	if _tabs.is_empty():
		return
	var book_name := "BookDrawing" if book_open else "BookIdle"
	var book := _r(book_name)
	if _tabs_tween != null:
		_tabs_tween.kill()
	if animate:
		_tabs_tween = create_tween()
		_tabs_tween.set_parallel(true)
		_tabs_tween.set_trans(Tween.TRANS_CUBIC)
		_tabs_tween.set_ease(Tween.EASE_OUT)
	for id in _tabs:
		var tab: BookTab = _tabs[id]
		var tr := _r(book_name + "/" + TAB_NODES[id])
		var target_scale := tr.size / tab.base_size if tab.base_size.x > 0.0 and tab.base_size.y > 0.0 else Vector2.ONE
		# pivot di tengah pita: posisi = pusat kotak - setengah ukuran dasar
		var pos := book.position + tr.position + tr.size / 2.0 - tab.base_size / 2.0
		if animate:
			_tabs_tween.tween_property(tab, "position", pos, ANIM_TIME)
			_tabs_tween.tween_property(tab, "scale", target_scale, ANIM_TIME)
		else:
			tab.position = pos
			tab.scale = target_scale


func _set_tab_text(id: int, text: String) -> void:
	if _tabs.has(id):
		var tab: BookTab = _tabs[id]
		tab.label.text = text


# --- Dipanggil battle.gd untuk memperbarui isi pita ---
func set_ink(current: int, base: int) -> void:
	_set_tab_text(3, "%d/%d" % [current, base])


func set_deck(count: int) -> void:
	_set_tab_text(4, str(count))


func set_discard(count: int) -> void:
	_set_tab_text(2, str(count))


## Titik tengah pita di layar (dipakai animasi kartu: ditarik dari Deck, dibuang ke pita Buang).
func tab_center(id: int) -> Vector2:
	if not _tabs.has(id):
		return global_position
	var tab: BookTab = _tabs[id]
	return tab.global_position + tab.base_size / 2.0   # pivot di tengah, jadi pusat tidak bergeser saat di-scale


## Kotak pita di layar (dipakai sorotan tutorial).
func tab_rect(id: int) -> Rect2:
	if not _tabs.has(id):
		return Rect2()
	var tab: BookTab = _tabs[id]
	return Rect2(tab.global_position, tab.base_size)


## Kotak area menggambar saat buku terbuka (dipakai sorotan tutorial).
func pad_rect() -> Rect2:
	return pad.get_global_rect() if is_open and pad != null and is_instance_valid(pad) else Rect2()


func set_skip_enabled(value: bool) -> void:
	if _tabs.has(1):
		var tab: BookTab = _tabs[1]
		tab.set_enabled(value)


func _on_pad_changed() -> void:
	_update_score()


# Goresan baru dimulai: batalkan timer kirim otomatis yang sedang menunggu
func _on_stroke_started() -> void:
	_submit_token += 1
	GameAudio.draw_start()


# Klik dilepas: kartu otomatis terpakai (langsung kalau Perfect, selain itu setelah jeda SUBMIT_DELAY
# kalau pemain tidak menggores lagi).
func _on_stroke_finished() -> void:
	GameAudio.draw_stop()
	if not is_open or pad == null or pad.strokes.is_empty():
		return
	if SUBMIT_DELAY <= 0.0 or pad.score(_tol_px) >= float(DrawingRules.TIERS[0]["min"]):
		_close_book(true)
		return
	_submit_token += 1
	var token := _submit_token
	await get_tree().create_timer(SUBMIT_DELAY).timeout
	if token != _submit_token or not is_open or pad == null or pad.strokes.is_empty():
		return
	_close_book(true)


func _update_score() -> void:
	if pad == null or _score_label == null:
		return
	var sc := pad.score(_tol_px)
	var t := DrawingRules.tier_for(sc)
	if pad.strokes.is_empty():
		_score_label.text = "Gambar %s. Kartu terpakai saat klik dilepas" % SHAPE_NAMES.get(current_shape, "bentuk")
	else:
		_score_label.text = "Akurasi %d%% - %s\nEfek kartu %d%%" % [roundi(sc * 100.0), t["label"], roundi(float(t["mult"]) * 100.0)]
