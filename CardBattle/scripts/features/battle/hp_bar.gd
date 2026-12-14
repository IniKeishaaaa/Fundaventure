class_name HpBar
extends Control
## Bar HP (bingkai + isi dari folder healt) dengan angka HP di tengah. Dipakai Nira dan musuh.
## Kalau punya shield (set_block > 0): lapisan biru menutupi isi bar dan muncul lencana biru berisi angka shield
## di kiri bar (gaya umum game roguelike deckbuilder).

const SHIELD_TINT := Color(0.3, 0.55, 1.0, 0.9)
const SHIELD_BADGE := Color(0.25, 0.45, 0.9)

var bar_width := 200.0
var _fill: TextureRect
var _text: Label
var _badge: PanelContainer
var _badge_label: Label
var _block := 0
var _ratio := 1.0
var _shield_fill: ColorRect

static var _health_used := Rect2()


func setup(width: float, font_size := 13) -> void:
	bar_width = width
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var h := width * 0.12
	var frame_tex := GameAssets.get_texture(BattleConfig.ENEMY_BAR_FRAME)
	if frame_tex != null:
		h = width * frame_tex.get_height() / frame_tex.get_width()
	custom_minimum_size = Vector2(width, h)
	if frame_tex != null:
		var frame := TextureRect.new()
		frame.texture = frame_tex
		frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		frame.stretch_mode = TextureRect.STRETCH_SCALE
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.size = Vector2(width, h)
		add_child(frame)
	_fill = TextureRect.new()
	_fill.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fill.stretch_mode = TextureRect.STRETCH_SCALE
	_fill.modulate = GameAssets.HEALTH_TINT
	_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fill)
	_shield_fill = ColorRect.new()
	_shield_fill.color = SHIELD_TINT
	_shield_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shield_fill.visible = false
	add_child(_shield_fill)
	_text = Label.new()
	_text.size = Vector2(width, h)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_text.add_theme_font_size_override("font_size", font_size)
	_text.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08))
	_text.add_theme_constant_override("outline_size", 4)
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_text)

	_badge = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = SHIELD_BADGE
	sb.border_color = Color(0.9, 0.95, 1.0)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(2)
	sb.content_margin_left = 7
	sb.content_margin_right = 7
	_badge.add_theme_stylebox_override("panel", sb)
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge_label = Label.new()
	_badge_label.add_theme_font_size_override("font_size", font_size + 2)
	_badge_label.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.15))
	_badge_label.add_theme_constant_override("outline_size", 3)
	_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.add_child(_badge_label)
	_badge.visible = false
	add_child(_badge)


## Shield saat ini. 0 = bar merah biasa.
func set_block(n: int) -> void:
	_block = n
	_shield_fill.visible = n > 0
	_update_shield_fill()
	_badge.visible = n > 0
	if n > 0:
		_badge_label.text = str(n)
		var bs := _badge.get_combined_minimum_size()
		_badge.size = bs
		_badge.position = Vector2(-bs.x * 0.6, (custom_minimum_size.y - bs.y) / 2.0)


func set_value(hp: int, max_hp: int) -> void:
	_text.text = "%d / %d" % [hp, max_hp]
	var percent := float(hp) / float(maxi(1, max_hp))
	_ratio = percent
	_update_shield_fill()
	var tex := GameAssets.get_health_texture(percent)
	if tex == null:
		return
	var holder_size := custom_minimum_size
	var area := Rect2(holder_size * BattleConfig.ENEMY_FILL_AREA.position, holder_size * BattleConfig.ENEMY_FILL_AREA.size)
	var used := _health_used_rect()
	var k := area.size.x / used.size.x
	_fill.texture = tex
	_fill.size = tex.get_size() * k
	_fill.position = Vector2(
		area.position.x - used.position.x * k,
		area.get_center().y - (used.position.y + used.size.y * 0.5) * k)


# Lapisan biru di atas bagian HP yang masih terisi
func _update_shield_fill() -> void:
	if _shield_fill == null:
		return
	var hs := custom_minimum_size
	var area := Rect2(hs * BattleConfig.ENEMY_FILL_AREA.position, hs * BattleConfig.ENEMY_FILL_AREA.size)
	_shield_fill.position = area.position
	_shield_fill.size = Vector2(area.size.x * clampf(_ratio, 0.0, 1.0), area.size.y)


static func _health_used_rect() -> Rect2:
	if _health_used.size.x > 0.0:
		return _health_used
	var full := GameAssets.get_health_texture(1.0)
	var rect := Rect2(Vector2.ZERO, full.get_size()) if full != null else Rect2(0, 0, 1, 1)
	var img := full.get_image() if full != null else null
	if img != null:
		var r := img.get_used_rect()
		if r.size.x > 0:
			rect = Rect2(r)
	_health_used = rect
	return rect
