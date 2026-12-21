@tool
class_name CardUI
extends Button

# Ukuran kartu. Gambar bingkai akan memenuhi seluruh ukuran ini.
const CARD_SIZE := Vector2(110, 180)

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
	"icon_area": Rect2(25, 39, 60, 56),
	"name_size": 16,
	"desc_size": 14,
	"text_height": 80,
}

const CARD_STYLE := {
	"Tebas": {
		"icon": "res://assets/textures/cards/iconcard/tebas.png",
		"icon_area": Rect2(25, 39, 60, 56),
		"name_size": 16,
		"desc_size": 14,
		"text_height": 80,
	},
	"Tusukan": {
		"icon": "",
		"icon_area": Rect2(25, 39, 60, 56),
		"name_size": 16,
		"desc_size": 14,
		"text_height": 80,
	},
	"Semangat": {
		"icon": "",
		"icon_area": Rect2(25, 39, 60, 56),
		"name_size": 16,
		"desc_size": 14,
		"text_height": 80,
	},
	"Kutukan": {
		"icon": "",
		"icon_area": Rect2(25, 39, 60, 56),
		"name_size": 16,
		"desc_size": 14,
		"text_height": 80,
	},
	"Perisai Tinta": {
		"icon": "",
		"icon_area": Rect2(25, 39, 60, 56),
		"name_size": 16,
		"desc_size": 14,
		"text_height": 80,
	},
	"Dinding Tinta": {
		"icon": "",
		"icon_area": Rect2(25, 39, 60, 56),
		"name_size": 16,
		"desc_size": 14,
		"text_height": 80,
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
const TEXT_MARGIN_X := 13.0       # jarak teks dari tepi kiri/kanan kartu (supaya tidak kena garis bingkai)
const NAME_MAX_SIZE := 13     # ukuran nama kartu maksimum (sama untuk semua kartu supaya rapi)
const DESC_MAX_SIZE := 13     # ukuran teks efek maksimum
const TEXT_MARGIN_BOTTOM := 7.0   # jarak teks deskripsi dari tepi bawah kartu
const NAME_DARKEN := 0.5    # nama kartu = warna tipe kartu yang digelapkan (0 = warna asli, 1 = hitam)

# ===== PENGATURAN ANIMASI (bebas kamu ubah) =====
const HOVER_LIFT := 35.0     # seberapa tinggi kartu naik saat disorot (px)
const HOVER_SCALE := 1.15    # pembesaran saat disorot
var hover_lift_mult := 1.0   # kartu di popup / toko naik lebih sedikit supaya tidak menabrak judul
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
const ARROW_LIFT := 46.0       # kartu sedikit naik saat menarget dengan panah
## true selama drag kartu serangan 1 musuh: kartu tetap di tangan, BattleController menggambar panah.
var arrow_mode := false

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


## Ikon kartu berdasarkan tipe & cost (cost 0 pakai ikon cost 1, cost 4+ pakai cost 3).
const COST_ICON_DIR := "res://assets/textures/cards/icons/"
const COST_ICON_PREFIX := {
	CardData.Type.OFFENSIVE: "offensive",
	CardData.Type.DEFENSIVE: "defensive",
	CardData.Type.BUFF: "buff",
	CardData.Type.DEBUFF: "debuff",
}


static func cost_icon_path(card: CardData) -> String:
	var prefix: String = COST_ICON_PREFIX.get(card.type, "")
	if prefix == "":
		return ""
	return COST_ICON_DIR + "%s_cost%d.png" % [prefix, clampi(card.ink_cost, 1, 3)]


func _add_icon(card: CardData, style: Dictionary) -> void:
	var path: String = card.icon_path if card.icon_path != "" else cost_icon_path(card)
	if path == "" or not ResourceLoader.exists(path):
		path = style["icon"]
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

	# Teks nama & deskripsi di area putih dalam bingkai (tidak menyentuh garis bingkai).
	# Ukuran huruf dikecilkan otomatis sampai muat: nama 1 baris, deskripsi maks. beberapa baris.
	var text_h: float = style["text_height"]
	var inner_w := CARD_SIZE.x - TEXT_MARGIN_X * 2.0
	var top := CARD_SIZE.y - text_h
	var font: Font = ThemeDB.fallback_font

	var name_label := Label.new()
	name_label.text = card.display_name
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var name_size := _fit_single(font, card.display_name, inner_w, mini(int(style["name_size"]), NAME_MAX_SIZE), 9)
	name_label.add_theme_font_size_override("font_size", name_size)
	name_label.add_theme_color_override("font_color", CardData.type_color(card.type).darkened(NAME_DARKEN))
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_label.clip_text = true   # tanpa ini lebar minimum label bisa lebih lebar dari kartu
	name_label.position = Vector2(TEXT_MARGIN_X, top)
	name_label.size = Vector2(inner_w, 18)
	visual.add_child(name_label)

	# garis tipis pemisah nama & efek
	var sep := ColorRect.new()
	sep.color = Color(TEXT_COLOR, 0.18)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sep.position = Vector2(CARD_SIZE.x * 0.25, top + 18)
	sep.size = Vector2(CARD_SIZE.x * 0.5, 1)
	visual.add_child(sep)

	var desc_top := top + 20.0
	var desc_h := CARD_SIZE.y - TEXT_MARGIN_BOTTOM - desc_top
	var desc_size := _fit_multi(font, card.description, inner_w, desc_h, mini(int(style["desc_size"]), DESC_MAX_SIZE), 9)
	var desc_label := Label.new()
	desc_label.text = card.description
	desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_label.add_theme_font_size_override("font_size", desc_size)
	desc_label.add_theme_constant_override("line_spacing", -2)
	desc_label.add_theme_color_override("font_color", TEXT_COLOR)
	desc_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desc_label.position = Vector2(TEXT_MARGIN_X, desc_top)
	desc_label.size = Vector2(inner_w, desc_h)
	visual.add_child(desc_label)


## Ukuran huruf terbesar (max..min) supaya teks muat 1 baris selebar w.
static func _fit_single(font: Font, t: String, w: float, max_size: int, min_size: int) -> int:
	for fs in range(max_size, min_size - 1, -1):
		if font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= w:
			return fs
	return min_size


## Ukuran huruf terbesar supaya teks (dibungkus per kata) muat di kotak w x h.
static func _fit_multi(font: Font, t: String, w: float, h: float, max_size: int, min_size: int) -> int:
	for fs in range(max_size, min_size - 1, -1):
		var line_h := font.get_height(fs) - 2.0
		var lines := 0
		var ok := true
		for para in t.split("\n"):
			var cur := ""
			for word in para.split(" ", false):
				if font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
					ok = false
					break
				var trial := word if cur == "" else cur + " " + word
				if font.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
					lines += 1
					cur = word
				else:
					cur = trial
			lines += 1
			if not ok:
				break
		if ok and lines * line_h + 2.0 <= h:
			return fs
	return min_size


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
	_tween.tween_property(visual, "position", _base_pos() - Vector2(0, lift * hover_lift_mult), ANIM_TIME)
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
			# Kartu serangan 1 musuh: kartu diam di tangan, yang bergerak panahnya
			arrow_mode = data != null and data.needs_target()
			if _tween:
				_tween.kill()
			z_index = 50
			if arrow_mode:
				_animate(maxf(ARROW_LIFT, _base_lift()), HOVER_SCALE)
			else:
				visual.scale = Vector2.ONE * scale_k * HOVER_SCALE
			drag_started.emit(self)
		if _dragging:
			if not arrow_mode:
				# visual mengikuti mouse (tombolnya sendiri tetap di tangan)
				# (visual diskalakan dari titik tengahnya, jadi tengah kartu = posisi + CARD_SIZE / 2)
				visual.global_position = event.global_position - CARD_SIZE / 2.0
			drag_moved.emit(self, event.global_position)


## Pangkal panah target: tengah atas kartu.
func arrow_origin() -> Vector2:
	var r := visual.get_global_rect()
	return Vector2(r.get_center().x, r.position.y + 10.0)


## Kembalikan kartu ke tangan (drag dibatalkan).
func snap_back() -> void:
	_dragging = false
	arrow_mode = false
	_pressing = false
	_hovering = false
	z_index = 0
	_animate(_base_lift(), 1.0)
