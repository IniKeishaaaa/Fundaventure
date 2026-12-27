class_name PaperUI
## Satu gaya "kertas" untuk semua popup, tombol, dan tooltip (sama dengan pause menu).
##   panel.add_theme_stylebox_override("panel", PaperUI.paper_box())
##   PaperUI.style_button(button)       # tombol kertas + bunyi hover
##   label color: PaperUI.ink(warna_lama) mengubah warna terang jadi versi gelap yang terbaca di kertas

const INK := Color(0.12, 0.11, 0.16)
const MUTED_INK := Color(0.12, 0.11, 0.16, 0.68)
const PAPER := Color(0.985, 0.975, 0.94)
const PAPER_HOVER := Color(1.0, 0.93, 0.72)
const PAPER_PRESSED := Color(0.88, 0.84, 0.74)
const ACCENT := Color(0.85, 0.42, 0.1)
const PAPER_TEX := "res://assets/textures/ui/menu/paper_big.png"
## Bagian gambar kertas yang dipakai (sisi kanan gambar kosong/transparan)
const PAPER_REGION := Rect2(0, 8, 768, 846)


## Kertas sobek (tekstur pause menu), melar mengikuti ukuran isi.
static func paper_box(margin := 56.0) -> StyleBox:
	var tex: Texture2D = load(PAPER_TEX)
	if tex == null:
		return flat_box()
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.region_rect = PAPER_REGION
	sb.texture_margin_left = 70
	sb.texture_margin_right = 80
	sb.texture_margin_top = 60
	sb.texture_margin_bottom = 70
	sb.content_margin_left = margin + 16.0   # sisi kiri sobek
	sb.content_margin_right = margin + 12.0
	sb.content_margin_top = margin
	sb.content_margin_bottom = margin + 8.0
	return sb


## Kotak kertas polos (tooltip, slot, tombol): krem dengan garis tinta.
static func flat_box(radius := 12, bg := PAPER, border := INK, width := 3) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(12)
	sb.shadow_color = Color(0, 0, 0, 0.28)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(2, 3)
	return sb


const BTN_IDLE := "res://assets/textures/ui/Map/map/icon/Button idle.PNG"
const BTN_HOVER := "res://assets/textures/ui/Map/map/icon/Button hover or klik.PNG"


## Tombol gambar tangan (sama dengan tombol Inventory di ruangan), melar 9-slice ke ukuran apa pun.
static func button_box(hover := false, modulate := Color.WHITE) -> StyleBox:
	var tex: Texture2D = load(BTN_HOVER if hover else BTN_IDLE)
	if tex == null:
		return flat_box(10)
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = 18
	sb.texture_margin_right = 18
	sb.texture_margin_top = 12
	sb.texture_margin_bottom = 22
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 6
	sb.content_margin_bottom = 14
	sb.modulate_color = modulate
	return sb


static func style_button(b: BaseButton, font_size := 22, accent := false) -> void:
	b.add_theme_stylebox_override("normal", button_box(false, Color(1.0, 0.93, 0.82) if accent else Color.WHITE))
	b.add_theme_stylebox_override("hover", button_box(true, Color(1.0, 0.95, 0.8)))
	b.add_theme_stylebox_override("pressed", button_box(true, Color(0.86, 0.84, 0.8)))
	b.add_theme_stylebox_override("hover_pressed", button_box(true, Color(0.86, 0.84, 0.8)))
	b.add_theme_stylebox_override("disabled", button_box(false, Color(1, 1, 1, 0.45)))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, ACCENT.darkened(0.25) if accent and c == "font_color" else INK)
	b.add_theme_color_override("font_disabled_color", Color(0.12, 0.11, 0.16, 0.4))
	b.add_theme_font_size_override("font_size", font_size)
	var font: Font = load(BattleConfig.GAME_FONT)
	if font != null:
		b.add_theme_font_override("font", font)
	add_hover_blip(b)


## Bunyi "blip" kecil saat kursor masuk tombol.
static func add_hover_blip(c: Control) -> void:
	if c.has_meta("hover_blip"):
		return
	c.set_meta("hover_blip", true)
	c.mouse_entered.connect(func():
		if not (c is BaseButton and (c as BaseButton).disabled):
			GameAudio.sfx("ui_hover", -8.0))


## Warna teks untuk di atas kertas: warna terang (dibuat untuk latar gelap) jadi versi gelapnya.
static func ink(c: Color) -> Color:
	if c.get_luminance() < 0.5:
		return c
	if c.s < 0.18:
		return Color(INK.r, INK.g, INK.b, c.a * (0.68 if c.a < 0.95 or c.v < 0.9 else 1.0))
	return Color.from_hsv(c.h, minf(1.0, c.s + 0.25), 0.42, c.a)


static var _check_cache := {}

## Ikon kotak centang gambar tangan (dibuat sekali lalu disimpan).
static func check_icon(checked: bool, side := 44) -> Texture2D:
	var key := "%s_%d" % [checked, side]
	if _check_cache.has(key):
		return _check_cache[key]
	var img := Image.create(side, side, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var m := side * 0.12
	var w := maxf(2.0, side * 0.075)
	var box := [Vector2(m, m + 1), Vector2(side - m, m), Vector2(side - m + 1, side - m), Vector2(m, side - m + 1)]
	img.fill_rect(Rect2i(Vector2i(int(m), int(m)), Vector2i(int(side - 2 * m), int(side - 2 * m))), PAPER)
	for i in 4:
		_stroke(img, box[i], box[(i + 1) % 4], w, INK)
	if checked:
		var a := Vector2(side * 0.24, side * 0.52)
		var b := Vector2(side * 0.43, side * 0.72)
		var c := Vector2(side * 0.84, side * 0.16)
		_stroke(img, a, b, w * 1.6, ACCENT.darkened(0.15))
		_stroke(img, b, c, w * 1.6, ACCENT.darkened(0.15))
	var tex := ImageTexture.create_from_image(img)
	_check_cache[key] = tex
	return tex


static func _stroke(img: Image, a: Vector2, b: Vector2, width: float, col: Color) -> void:
	var r := width / 2.0
	var steps := maxi(1, ceili(a.distance_to(b)))
	for s in steps + 1:
		var p := a.lerp(b, float(s) / steps)
		for y in range(floori(p.y - r), ceili(p.y + r) + 1):
			for x in range(floori(p.x - r), ceili(p.x + r) + 1):
				if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height() and Vector2(x, y).distance_to(p) <= r:
					img.set_pixel(x, y, col)


## CheckBox dengan kotak centang besar bergaya tinta.
static func style_checkbox(cb: CheckBox, font_size := 30, side := 44) -> void:
	for n in ["checked", "checked_disabled"]:
		cb.add_theme_icon_override(n, check_icon(true, side))
	for n in ["unchecked", "unchecked_disabled"]:
		cb.add_theme_icon_override(n, check_icon(false, side))
	cb.add_theme_constant_override("h_separation", 12)
	cb.add_theme_font_size_override("font_size", font_size)
	for cn in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		cb.add_theme_color_override(cn, INK)
	for sn in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		cb.add_theme_stylebox_override(sn, StyleBoxEmpty.new())
	add_hover_blip(cb)
