class_name ToolSlot
extends PanelContainer
## Satu kotak drawing tool di HUD kiri atas: ikon tool + jumlah stack. Hover = nama & efek.

const BG := Color(0.96, 0.96, 0.97)
const EMPTY_BG := Color(1, 1, 1, 0.18)

var tool: DrawingToolData
## true = kotak sudah digambar di frame HUD, slot ini hanya ikon + angka (tanpa latar)
var framed := false
var stacks := 0
var _icon: TextureRect
var _count: Label


func setup(p_size: Vector2) -> void:
	custom_minimum_size = p_size
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = " "
	_icon = TextureRect.new()
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_icon)
	_count = Label.new()
	_count.add_theme_font_size_override("font_size", int(p_size.y * 0.42))
	_count.add_theme_color_override("font_color", Color.WHITE)
	_count.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08))
	_count.add_theme_constant_override("outline_size", 5)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_count.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_count)
	set_tool(null, 0)


func set_tool(t: DrawingToolData, n: int) -> void:
	tool = t
	stacks = n
	var sb := StyleBoxFlat.new()
	sb.bg_color = BG if t != null else EMPTY_BG
	sb.border_color = Color(0.25, 0.25, 0.3) if t != null else Color(1, 1, 1, 0.35)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(2)
	if framed:
		sb.bg_color = Color(0, 0, 0, 0)
		sb.border_color = Color(0, 0, 0, 0)
		sb.set_content_margin_all(maxf(3.0, custom_minimum_size.y * 0.1))
	add_theme_stylebox_override("panel", sb)
	_icon.texture = t.icon if t != null else null
	_count.text = ("x%d" % n) if t != null and t.is_stackable() and n > 1 else ""
	mouse_default_cursor_shape = Control.CURSOR_HELP if t != null else Control.CURSOR_ARROW


func _make_custom_tooltip(_for_text: String) -> Object:
	if tool == null:
		return null
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())   # kertas dari tema tooltip global
	var box := VBoxContainer.new()
	panel.add_child(box)
	var title := Label.new()
	title.text = tool.display_name + (" x%d" % stacks if tool.is_stackable() else "")
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", PaperUI.ink(Color(1.0, 0.9, 0.6)))
	box.add_child(title)
	var desc := Label.new()
	desc.text = tool.description
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(420, 0)
	desc.add_theme_font_size_override("font_size", 22)
	desc.add_theme_color_override("font_color", PaperUI.INK)
	box.add_child(desc)
	return panel
