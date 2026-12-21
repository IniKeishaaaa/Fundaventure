class_name HpBar
extends Control
## Bar HP (bingkai + isi dari folder healt) dengan angka HP di tengah. Dipakai Nira dan musuh.
## Kalau punya shield (set_block > 0): lapisan biru menutupi isi bar dan angka shield (biru) ikut
## tampil di teks bar, contoh "120 / 160  +25".

const SHIELD_TINT := Color(0.3, 0.55, 1.0, 0.9)
const SHIELD_TEXT := "#8ec5ff"
## Ketebalan bar dibanding proporsi asli gambar bingkai (1.0 = asli)
const THICKNESS := 1.6
const SHIELD_ICON := "res://assets/textures/ui/status/shield.png"

var bar_width := 200.0
var _fill: TextureRect
var _text: RichTextLabel
var _block := 0
var _hp := 0
var _max_hp := 1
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
		h = width * frame_tex.get_height() / frame_tex.get_width() * THICKNESS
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
	# Teks HP (+ shield) di tengah bar. Boleh lebih tinggi dari bar supaya angkanya tetap besar.
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.scroll_active = false
	_text.autowrap_mode = TextServer.AUTOWRAP_OFF
	_text.clip_contents = false
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var th := font_size * 1.5
	_text.size = Vector2(width + 80.0, th)
	_text.position = Vector2(-40.0, (h - th) / 2.0)
	_text.add_theme_font_size_override("normal_font_size", font_size)
	_text.add_theme_color_override("default_color", Color.WHITE)
	_text.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08))
	_text.add_theme_constant_override("outline_size", 5)
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_text)


## Shield saat ini. 0 = bar merah biasa.
func set_block(n: int) -> void:
	_block = n
	_shield_fill.visible = n > 0
	_update_shield_fill()
	_update_text()


func _update_text() -> void:
	var t := "%d / %d" % [_hp, _max_hp]
	if _block > 0:
		var fs := int(_text.get_theme_font_size("normal_font_size"))
		t += "  [img=%dx%d]%s[/img][color=%s] %d[/color]" % [fs + 4, fs + 4, SHIELD_ICON, SHIELD_TEXT, _block]
	_text.text = "[center]%s[/center]" % t


func set_value(hp: int, max_hp: int) -> void:
	_hp = hp
	_max_hp = max_hp
	_update_text()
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
	var ky := area.size.y / used.size.y   # bar lebih tebal: isi ikut diregang vertikal
	_fill.texture = tex
	_fill.size = tex.get_size() * Vector2(k, ky)
	_fill.position = Vector2(
		area.position.x - used.position.x * k,
		area.get_center().y - (used.position.y + used.size.y * 0.5) * ky)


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
