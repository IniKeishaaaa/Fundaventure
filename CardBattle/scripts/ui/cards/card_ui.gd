@tool
class_name CardUI
extends Button

# Ukuran kartu. Gambar bingkai akan memenuhi seluruh ukuran ini.
const CARD_SIZE := Vector2(90, 180)

# Gambar bingkai yang dipakai SEMUA kartu. Ganti path ini kalau nama filenya beda.
const CARD_FRAME := "res://assets/textures/cards/tebas.png"

# ============================================================
# PENGATURAN PER KARTU (SEMUANYA DI SINI, SATU TEMPAT)
# ============================================================
# Tiap kartu bisa punya ikon, ukuran ikon, dan ukuran teks sendiri-sendiri.
# Kunci = nama kartu persis seperti di game (huruf besar-kecil harus sama).
# Isi yang tidak ditulis akan memakai DEFAULT_STYLE.
#
#   icon        : path gambar ikon. "" = pakai ikon bawaan tipe kartu (lihat TYPE_ICONS)
#   icon_area   : Rect2(x, y, lebar, tinggi) tempat ikon di kartu. Mau ikon lebih besar? besarkan lebar & tinggi,
#                 lalu kurangi x & y setengah selisihnya supaya tetap di tengah
#   name_size   : ukuran huruf nama kartu
#   desc_size   : ukuran huruf deskripsi kartu
#   text_height : tinggi kotak teks dari dasar kartu. Naikkan kalau teks besar mulai terpotong
const DEFAULT_STYLE := {
	"icon": "",
	"icon_area": Rect2(27, 44, 46, 46),
	"name_size": 13,
	"desc_size": 10,
	"text_height": 84,
}

const CARD_STYLE := {
	"Tebas": {
		"icon": "res://assets/textures/cards/iconcard/tebas.png",
		"icon_area": Rect2(27, 44, 46, 46),
		"name_size": 13,
		"desc_size": 10,
		"text_height": 84,
	},
	"Tusukan": {
		"icon": "",
		"icon_area": Rect2(27, 44, 46, 46),
		"name_size": 13,
		"desc_size": 10,
		"text_height": 84,
	},
	"Semangat": {
		"icon": "",
		"icon_area": Rect2(27, 44, 46, 46),
		"name_size": 13,
		"desc_size": 10,
		"text_height": 84,
	},
	"Kutukan": {
		"icon": "",
		"icon_area": Rect2(27, 44, 46, 46),
		"name_size": 13,
		"desc_size": 10,
		"text_height": 84,
	},
	"Perisai Tinta": {
		"icon": "",
		"icon_area": Rect2(27, 44, 46, 46),
		"name_size": 13,
		"desc_size": 10,
		"text_height": 84,
	},
	"Dinding Tinta": {
		"icon": "",
		"icon_area": Rect2(27, 44, 46, 46),
		"name_size": 13,
		"desc_size": 10,
		"text_height": 84,
	},
}

# Ikon bawaan per tipe kartu (dipakai kalau "icon" di kartu itu kosong)
const TYPE_ICONS := {
	CardData.Type.OFFENSIVE: "res://assets/textures/cards/iconcard/note.png",
	CardData.Type.DEFENSIVE: "res://assets/textures/cards/iconcard/shield.png",
	CardData.Type.BUFF: "res://assets/textures/cards/iconcard/note.png",
	CardData.Type.DEBUFF: "res://assets/textures/cards/iconcard/dis.png",
}

# Warna teks kartu (gelap, karena bingkai kartu terang dan teks tanpa outline)
const TEXT_COLOR := Color(0.1, 0.1, 0.18)
const NAME_DARKEN := 0.35   # nama kartu = warna tipe kartu yang digelapkan (0 = warna asli, 1 = hitam)

# ===== PENGATURAN ANIMASI (bebas kamu ubah) =====
const HOVER_LIFT := 35.0     # seberapa tinggi kartu naik saat disorot (px)
const HOVER_SCALE := 1.15    # pembesaran saat disorot
const PRESS_SCALE := 0.95    # ukuran saat tombol mouse ditekan
const ANIM_TIME := 0.12      # durasi animasi (detik)
const SELECT_LIFT := 30.0    # seberapa tinggi kartu naik saat DIPILIH (px)
const SELECT_TINT := Color(1.0, 1.0, 0.7)   # warna kartu yang dipilih
const FUNDALIZED_COLOR := Color(1.0, 0.82, 0.25)   # penanda kartu Fundalized
const REMAINED_COLOR := Color(0.6, 0.85, 1.0)      # penanda kartu Remained

var data: CardData
var visual: Control          # semua tampilan kartu ada di sini (yang dianimasikan)
var selected := false        # kartu sedang ditandai (dipilih)
var scale_k := 1.0           # pembesaran kartu (kartu di tangan mengikuti tinggi kotak Hand di Layout)
## true = kartu bisa di-drag (kartu di tangan saat battle). Popup reward / pile tidak memakai drag.
var draggable := false
var was_dragged := false     # klik terakhir berubah jadi drag (supaya "pressed" diabaikan)
var _tween: Tween
var _hovering := false
var _press_pos := Vector2.ZERO
var _pressing := false
var _dragging := false

const DRAG_THRESHOLD := 12.0   # jarak (px) mouse bergerak sebelum klik dianggap drag

signal drag_started(card_ui: CardUI)
signal drag_moved(card_ui: CardUI, global_pos: Vector2)
signal drag_released(card_ui: CardUI, global_pos: Vector2)


# Gabungan DEFAULT_STYLE + pengaturan khusus kartu ini
func _style_of(card: CardData) -> Dictionary:
	var s: Dictionary = DEFAULT_STYLE.duplicate()
	s.merge(CARD_STYLE.get(card.display_name, {}), true)
	return s


func setup(card: CardData, affordable: bool, card_scale := 1.0) -> void:
	data = card
	text = ""
	focus_mode = Control.FOCUS_NONE
	scale_k = card_scale
	custom_minimum_size = CARD_SIZE * scale_k
	size = custom_minimum_size

	# Tombol sendiri dibuat transparan, hanya jadi area klik
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, empty)

	# Node "visual": inilah yang naik/membesar saat animasi
	visual = Control.new()
	visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	visual.size = CARD_SIZE
	visual.pivot_offset = CARD_SIZE / 2.0
	visual.scale = Vector2.ONE * scale_k
	visual.position = _base_pos()
	add_child(visual)

	# Lapisan 1: gambar bingkai (sama untuk semua kartu)
	var frame_tex := GameAssets.get_texture(CARD_FRAME)
	if frame_tex != null:
		var frame := TextureRect.new()
		frame.texture = frame_tex
		frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		frame.stretch_mode = TextureRect.STRETCH_SCALE   # penuhi seluruh kartu
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.size = CARD_SIZE
		visual.add_child(frame)

	var style := _style_of(card)

	# Lapisan 2: ikon di dalam bingkai
	_add_icon(card, style)

	# Lapisan 3: teks (cost, nama, deskripsi)
	_add_texts(card, style)

	# Lapisan 4: penanda rarity (garis warna di atas kartu)
	_add_rarity_strip(card)

	# Tooltip: rarity + efek lengkap kartu
	tooltip_text = "%s - %s" % [Rarity.label(card.rarity), CardData.type_label(card.type)]
	if card.detail != "":
		tooltip_text += "\n" + card.detail

	# Kartu redup kalau ink tidak cukup
	modulate = Color(1, 1, 1, 1) if affordable else Color(0.5, 0.5, 0.5, 1)

	# Sinyal untuk animasi
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	button_down.connect(_on_button_down)
	button_up.connect(_on_button_up)


# Tandai / lepas tanda kartu terpilih (kartu naik sedikit dan berwarna kekuningan)
func set_selected(value: bool) -> void:
	selected = value
	if visual == null:
		return
	visual.position.y = _base_pos().y - _base_lift()
	visual.modulate = SELECT_TINT if selected else Color.WHITE


# Posisi visual supaya kartu yang diperbesar (scale_k) tetap memenuhi kotak tombol.
func _base_pos() -> Vector2:
	return CARD_SIZE * (scale_k - 1.0) / 2.0


func _base_lift() -> float:
	return SELECT_LIFT if selected else 0.0


func _add_icon(card: CardData, style: Dictionary) -> void:
	var path: String = style["icon"]
	if path == "":
		path = TYPE_ICONS.get(card.type, "")
	if path == "":
		return
	var tex := GameAssets.get_texture(path)
	if tex == null:
		return
	var area: Rect2 = style["icon_area"]
	var icon := TextureRect.new()
	icon.texture = tex
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED   # proporsi gambar tetap, muat di area
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.position = area.position
	icon.size = area.size
	visual.add_child(icon)


func _add_texts(card: CardData, style: Dictionary) -> void:
	# Cost ink di pojok kiri atas
	var cost := Label.new()
	cost.text = str(card.ink_cost)
	cost.add_theme_font_size_override("font_size", 20)
	cost.add_theme_color_override("font_color", TEXT_COLOR)
	cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cost.position = Vector2(8, 12)
	visual.add_child(cost)

	# Penanda kartu Fundalized (emas, pojok kanan atas) supaya beda dari kartu normal
	if card.fundalized:
		_add_badge("F", FUNDALIZED_COLOR, Vector2(CARD_SIZE.x - 26, 10))
	# Penanda kartu Remained (biru muda, di bawah penanda Fundalized / pojok kanan atas)
	if card.remained:
		_add_badge("R", REMAINED_COLOR, Vector2(CARD_SIZE.x - 26, 36 if card.fundalized else 10))

	# Teks nama & deskripsi langsung di atas kartu (tanpa strip hitam dan tanpa outline)
	var text_h: float = style["text_height"]
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.position = Vector2(4, CARD_SIZE.y - text_h)
	box.size = Vector2(CARD_SIZE.x - 8, text_h)
	visual.add_child(box)

	var name_label := Label.new()
	name_label.text = card.display_name
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", style["name_size"])
	name_label.add_theme_color_override("font_color", CardData.type_color(card.type).darkened(NAME_DARKEN))
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(name_label)

	var desc_label := Label.new()
	desc_label.text = card.description
	desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_label.add_theme_font_size_override("font_size", style["desc_size"])
	desc_label.add_theme_color_override("font_color", TEXT_COLOR)
	desc_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(desc_label)


func _add_rarity_strip(card: CardData) -> void:
	var strip := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Rarity.color(card.rarity)
	sb.set_corner_radius_all(3)
	sb.border_color = Color(0.1, 0.1, 0.18, 0.8)
	sb.set_border_width_all(1)
	strip.add_theme_stylebox_override("panel", sb)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.size = Vector2(CARD_SIZE.x * 0.4, 7)
	strip.position = Vector2((CARD_SIZE.x - strip.size.x) / 2.0, 4)
	visual.add_child(strip)


func _add_badge(letter: String, color: Color, pos: Vector2) -> void:
	var bg := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(9)
	sb.border_color = Color(0.1, 0.1, 0.18)
	sb.set_border_width_all(1)
	bg.add_theme_stylebox_override("panel", sb)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.position = pos
	bg.size = Vector2(18, 18)
	visual.add_child(bg)
	var l := Label.new()
	l.text = letter
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", TEXT_COLOR)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.size = Vector2(18, 18)
	bg.add_child(l)


# ============================================================
# ANIMASI
# ============================================================
func _animate(lift: float, target_scale: float) -> void:
	if visual == null:
		return
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.set_trans(Tween.TRANS_BACK)
	_tween.set_ease(Tween.EASE_OUT)
	_tween.tween_property(visual, "position", _base_pos() - Vector2(0, lift), ANIM_TIME)
	_tween.tween_property(visual, "scale", Vector2.ONE * target_scale * scale_k, ANIM_TIME)


func _on_mouse_entered() -> void:
	if _dragging:
		return
	_hovering = true
	z_index = 10   # tampil di atas kartu lain yang bertumpuk
	_animate(maxf(HOVER_LIFT, _base_lift()), HOVER_SCALE)


func _on_mouse_exited() -> void:
	if _dragging:
		return
	_hovering = false
	z_index = 0
	_animate(_base_lift(), 1.0)


func _on_button_down() -> void:
	if _dragging:
		return
	_animate(maxf(HOVER_LIFT, _base_lift()), PRESS_SCALE)


func _on_button_up() -> void:
	if _dragging:
		return
	if _hovering:
		_animate(maxf(HOVER_LIFT, _base_lift()), HOVER_SCALE)


# ============================================================
# DRAG (kartu di tangan): tahan klik lalu geser. Kartu mengikuti mouse,
# lepas di atas musuh untuk menarget (dibaca BattleController lewat sinyal).
# ============================================================
func _gui_input(event: InputEvent) -> void:
	if not draggable or disabled:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pressing = true
			was_dragged = false
			_press_pos = event.global_position
		else:
			_pressing = false
			if _dragging:
				_dragging = false
				drag_released.emit(self, event.global_position)
	elif event is InputEventMouseMotion and _pressing:
		if not _dragging and event.global_position.distance_to(_press_pos) > DRAG_THRESHOLD:
			_dragging = true
			was_dragged = true
			if _tween:
				_tween.kill()
			z_index = 50
			visual.scale = Vector2.ONE * scale_k * HOVER_SCALE
			drag_started.emit(self)
		if _dragging:
			# visual mengikuti mouse (tombolnya sendiri tetap di tangan)
			# (visual diskalakan dari titik tengahnya, jadi tengah kartu = posisi + CARD_SIZE / 2)
			visual.global_position = event.global_position - CARD_SIZE / 2.0
			drag_moved.emit(self, event.global_position)


## Kembalikan kartu ke tangan (drag dibatalkan).
func snap_back() -> void:
	_dragging = false
	_pressing = false
	_hovering = false
	z_index = 0
	_animate(_base_lift(), 1.0)
