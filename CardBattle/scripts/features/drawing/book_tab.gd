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
var _k := 1.0
var _ky := 1.0
var _hover := false
var _down := false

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

	_show_texture(false)

# Tampilkan bentuk default atau bentuk "ditarik" (holder).
# Sisi yang menempel ke buku tetap di tempat, bagian luar yang memanjang.
func _show_texture(hold: bool) -> void:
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
