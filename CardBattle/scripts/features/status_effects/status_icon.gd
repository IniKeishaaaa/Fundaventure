class_name StatusIcon
extends Control
## Ikon satu status effect (bulatan warna + singkatan) dengan angka stack kecil di pojok.
## Hover: ikon membesar dan tooltip menampilkan nama + penjelasan status.
## Ikon sementara digambar kode; nanti bisa diganti gambar lewat ICON_PATHS.

const SIZE := 40.0
## Isi path gambar kalau ikon sudah ada, contoh "piercing": "res://assets/textures/ui/status/<nama>.png"
const ICON_PATHS := {
	"piercing": "res://assets/textures/ui/status/piercing.png",
	"fortified": "res://assets/textures/ui/status/fortified.png",
	"counter": "res://assets/textures/ui/status/counter.png",
	"new_ink": "res://assets/textures/ui/status/new_ink.png",
	"inked": "res://assets/textures/ui/status/inked.png",
	"dried": "res://assets/textures/ui/status/dried.png",
	"painted": "res://assets/textures/ui/status/painted.png",
	"vulnerable": "res://assets/textures/ui/status/vulnerable.png",
}
const COLORS := {
	"piercing": Color(0.86, 0.33, 0.25),
	"fortified": Color(0.36, 0.55, 0.82),
	"counter": Color(0.93, 0.6, 0.2),
	"new_ink": Color(0.3, 0.72, 0.4),
	"inked": Color(0.32, 0.22, 0.45),
	"dried": Color(0.62, 0.48, 0.3),
	"vulnerable": Color(0.95, 0.45, 0.2),
	"painted": Color(0.8, 0.3, 0.7),
}
const SHORT := {
	"piercing": "Pi", "fortified": "Fo", "counter": "Co", "new_ink": "NI",
	"inked": "In", "dried": "Dr", "vulnerable": "Re", "painted": "Pa",
}

var key := ""
var stacks := 0
var _tex: Texture2D
var _tween: Tween


func setup(p_key: String) -> void:
	key = p_key
	custom_minimum_size = Vector2(SIZE, SIZE)
	size = custom_minimum_size
	pivot_offset = custom_minimum_size / 2.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_HELP
	tooltip_text = " "   # supaya _make_custom_tooltip dipanggil
	if ICON_PATHS.has(key):
		_tex = GameAssets.get_texture(ICON_PATHS[key])
	mouse_entered.connect(_hover.bind(true))
	mouse_exited.connect(_hover.bind(false))


func set_stacks(n: int) -> void:
	stacks = n
	queue_redraw()


func _hover(on: bool) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "scale", Vector2.ONE * (1.3 if on else 1.0), 0.12)
	z_index = 5 if on else 0


func _draw() -> void:
	var r := SIZE / 2.0
	var c := Vector2(r, r)
	var col: Color = COLORS.get(key, Color.GRAY)
	draw_circle(c, r, Color(0.05, 0.05, 0.08))
	if _tex != null:
		# ikon gambar tangan (garis gelap) di atas lingkaran kertas, cincin = warna status
		draw_circle(c, r - 1.5, col)
		draw_circle(c, r - 4.5, Color(0.96, 0.95, 0.91))
		var box := (r - 6.0) * 1.45
		var ts := _tex.get_size()
		var k := minf(box / ts.x, box / ts.y)
		var dsz := ts * k
		draw_texture_rect(_tex, Rect2(c - dsz / 2.0, dsz), false)
	else:
		draw_circle(c, r - 2.5, col)
		var font := get_theme_default_font()
		var txt: String = SHORT.get(key, "?")
		var fs := 18
		var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, Vector2(c.x - w / 2.0, c.y + fs * 0.35), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	# angka stack kecil di pojok kanan bawah
	if key != "painted":
		var font2 := get_theme_default_font()
		var s := str(stacks)
		var fs2 := 15
		var tw := font2.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x
		var badge := Vector2(SIZE - 6, SIZE - 6)
		draw_circle(badge, maxf(8.0, tw / 2.0 + 4.0), Color(0.97, 0.95, 0.9))
		draw_arc(badge, maxf(8.0, tw / 2.0 + 4.0), 0, TAU, 20, Color(0.05, 0.05, 0.08), 1.5)
		draw_string(font2, Vector2(badge.x - tw / 2.0, badge.y + fs2 * 0.35), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Color(0.1, 0.1, 0.18))


func _make_custom_tooltip(_for_text: String) -> Object:
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.13, 0.11, 0.18, 0.96)
	sb.border_color = COLORS.get(key, Color.GRAY)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(8)
	panel.add_theme_stylebox_override("panel", sb)
	var box := VBoxContainer.new()
	panel.add_child(box)
	var title := Label.new()
	title.text = "%s%s" % [StatusManager.STATUS_NAMES.get(key, key), "" if key == "painted" else "  x%d" % stacks]
	title.add_theme_color_override("font_color", COLORS.get(key, Color.WHITE).lightened(0.35))
	title.add_theme_font_size_override("font_size", 21)
	box.add_child(title)
	var desc := Label.new()
	desc.text = StatusManager.STATUS_DESC.get(key, "")
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(300, 0)
	desc.add_theme_font_size_override("font_size", 17)
	box.add_child(desc)
	return panel
