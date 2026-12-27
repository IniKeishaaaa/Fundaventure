@tool
class_name BookTab
extends Control

const BOOK_UI_SCRIPT = preload("res://scripts/features/drawing/book_ui.gd")
const LABEL_COLOR := Color(0.1, 0.1, 0.18)

# Pita di sisi buku (tombol / penanda). Dipakai oleh BookUI (book_ui.gd).

signal pressed

var side := 1                 # -1 = pita di kiri buku, 1 = di kanan buku
var clickable := true
var enabled := true
var base_size := Vector2.ZERO
var tex_default: Texture2D
var tex_hold: Texture2D
var rect: TextureRect
var label: Label
var caption: Label            # keterangan kecil di bawah angka (mis. "INK")
var icon: TextureRect         # ikon kecil di sisi luar pita
var _k := 1.0
var _ky := 1.0
var _hover := false
var _down := false
## true = pita "terpilih" (selalu tampil ditarik), dipakai buku menu di main menu
var pinned := false

## tab_size = ukuran pita (dari kotak Tab* di node Layout scene battle).
func setup(id: int, tab_size: Vector2, tab_side: int, is_clickable: bool, tip: String) -> void:
	side = tab_side
	clickable = is_clickable
	tex_default = GameAssets.get_texture(BOOK_UI_SCRIPT.TAB_DEFAULT % id)
	tex_hold = GameAssets.get_texture(BOOK_UI_SCRIPT.TAB_HOLD % id)
	var width := tab_size.x
	var h := tab_size.y if tab_size.y > 0.0 else width * 0.5
	if tex_default != null:
		_k = width / tex_default.get_width()
		_ky = h / tex_default.get_height()
	base_size = Vector2(width, h)
	size = base_size
	custom_minimum_size = base_size
	pivot_offset = base_size / 2.0

	if clickable:
		mouse_filter = Control.MOUSE_FILTER_STOP
		tooltip_text = tip
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(func(): _set_hover(true))
		mouse_exited.connect(func(): _set_hover(false))
	else:
		mouse_filter = Control.MOUSE_FILTER_IGNORE   # tidak menghalangi klik ke kartu di bawahnya

	if tex_default == null:
		# Placeholder kalau gambar pita belum ada
		var box := ColorRect.new()
		box.color = Color(0.9, 0.9, 0.9)
		box.size = base_size
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(box)

	rect = TextureRect.new()
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)

	label = Label.new()
	label.size = base_size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", maxi(12, roundi(h * 0.36)))
	label.add_theme_color_override("font_color", LABEL_COLOR)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)

	caption = Label.new()
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size", maxi(11, roundi(h * 0.2)))
	caption.add_theme_color_override("font_color", Color(0.1, 0.1, 0.18, 0.85))
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.visible = false
	add_child(caption)

	_show_texture(false)

# Tampilkan bentuk default atau bentuk "ditarik" (holder).
# Sisi yang menempel ke buku tetap di tempat, bagian luar yang memanjang.
func _show_texture(hold: bool) -> void:
	hold = hold or pinned
	var tex := tex_default
	if hold and tex_hold != null:
		tex = tex_hold
	if tex == null:
		return
	var s := tex.get_size() * Vector2(_k, _ky)
	rect.texture = tex
	rect.size = s
	var y := (base_size.y - s.y) / 2.0
	if side < 0:
		rect.position = Vector2(base_size.x - s.x, y)
	else:
		rect.position = Vector2(0.0, y)

func _set_hover(value: bool) -> void:
	_hover = value and enabled
	if not _down:
		_show_texture(_hover)

func set_pinned(value: bool) -> void:
	pinned = value
	_show_texture(_hover)


func set_enabled(value: bool) -> void:
	enabled = value
	modulate = Color.WHITE if value else Color(1, 1, 1, 0.45)
	if not value:
		_hover = false
		_down = false
		_show_texture(false)

func _gui_input(event: InputEvent) -> void:
	if not clickable or not enabled:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_down = true
			_show_texture(true)
		else:
			var was_down := _down
			_down = false
			if was_down and Rect2(Vector2.ZERO, base_size).has_point(event.position):
				pressed.emit()
			_show_texture(_hover)


## Ikon + keterangan di pita. safe = area badan pita (0-1, relatif ukuran pita) yang tidak terpotong
## bentuk gambarnya. Ikon di sisi luar, keterangan kecil di atas, angka besar di bawahnya.
func set_caption(text: String, icon_path := "", safe := Rect2(0.08, 0.18, 0.84, 0.56)) -> void:
	var area := Rect2(safe.position * base_size, safe.size * base_size)
	var icon_w := 0.0
	if icon_path != "":
		var tex := GameAssets.get_texture(icon_path)
		if tex != null:
			icon = TextureRect.new()
			icon.texture = tex
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			icon_w = minf(area.size.y * 0.95, area.size.x * 0.32)
			icon.size = Vector2(icon_w, area.size.y * 0.95)
			var ix := area.position.x if side < 0 else area.end.x - icon_w
			icon.position = Vector2(ix, area.position.y + area.size.y * 0.025)
			add_child(icon)
	var gap := 4.0 if icon_w > 0.0 else 0.0
	var text_x := area.position.x + icon_w + gap if side < 0 else area.position.x
	var text_w := area.size.x - icon_w - gap
	caption.text = text
	caption.visible = text != ""
	var cap_h := area.size.y * 0.34 if caption.visible else 0.0
	caption.position = Vector2(text_x, area.position.y - 2.0)
	caption.size = Vector2(text_w, cap_h)
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size", maxi(11, roundi(area.size.y * 0.27)))
	caption.add_theme_color_override("font_color", Color(0.2, 0.2, 0.3))
	caption.clip_text = true
	label.position = Vector2(text_x, area.position.y + cap_h - 4.0)
	label.size = Vector2(text_w, area.size.y - cap_h + 4.0)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_constant_override("line_spacing", -6)
	var big := roundi(area.size.y * (0.6 if caption.visible else 0.5))
	label.add_theme_font_size_override("font_size", maxi(14, big))
