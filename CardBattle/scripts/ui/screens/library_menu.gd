class_name LibraryMenu
extends Control
## Main menu "rak buku" (tempat persembunyian Morren). Gambar: assets/textures/menu/library/.
## Rak buku + tombol punggung buku digambar di SubViewport, lalu ditampilkan lewat shader fisheye
## yang pusat lengkungnya mengikuti kursor, ditambah parallax (rak bergeser sedikit berlawanan kursor).
## Lapisan cahaya jendela & vinyet di atasnya (blend multiply) bergeser lebih sedikit -> ada kedalaman.
## Klik di layar diteruskan ke SubViewport lewat rumus lengkung yang sama, jadi tombol tetap pas.

signal button_pressed(id: String)   # "play", "collection", "shop", "setting"

const DIR := "res://assets/textures/menu/library/"
## Posisi gambar di komposisi asli 1920x1080 (Hasil Akhir.png). bg.png dipotong mulai y=344.
const BG_POS := Vector2(-40, -100)
const BUTTONS := [
	{"id": "setting", "file": "btn_setting.png", "pos": Vector2(816, 110), "tip": "Pengaturan suara & profil"},
	{"id": "collection", "file": "btn_collection.png", "pos": Vector2(784, 254), "tip": "Koleksi: kartu, drawing tool, status, musuh"},
	{"id": "shop", "file": "btn_shop.png", "pos": Vector2(922, 396), "tip": "Upgrade permanen (Pure Ink)"},
	{"id": "play", "file": "btn_play.png", "pos": Vector2(806, 510), "tip": "Mulai bermain"},
]
## Geser rak maksimal (px) saat kursor di tepi layar. bg.png hanya 24 px lebih lebar dari layar.
const PAN := Vector2(22, 46)
## Kekuatan lengkung fisheye (0 = datar). Pusat lengkung ikut kursor sejauh FOLLOW (fraksi layar).
@export_range(0.0, 0.4, 0.01) var strength := 0.1
@export_range(0.0, 0.4, 0.01) var follow := 0.14
## Seberapa cepat kamera mengejar kursor (makin besar makin cepat)
@export_range(0.5, 20.0, 0.5) var smooth := 4.0

const WARP_SHADER := "shader_type canvas_item;
uniform vec2 center = vec2(0.5);
uniform float strength = 0.1;
uniform float aspect = 1.7778;
// Lengkung fisheye tanpa keluar tepi: pusat diperbesar, sudut tetap.
vec2 warp(vec2 uv) {
	vec2 d = uv - center;
	d.x *= aspect;
	float fx = aspect * 0.5 + abs(center.x - 0.5) * aspect;
	float fy = 0.5 + abs(center.y - 0.5);
	float k = 1.0 - strength * (1.0 - clamp(dot(d, d) / (fx * fx + fy * fy), 0.0, 1.0));
	d *= k;
	d.x /= aspect;
	return center + d;
}
void fragment() {
	COLOR = texture(TEXTURE, warp(UV));
}"

var _vp: SubViewport
var _view: TextureRect
var _mat: ShaderMaterial
var _world: Control          # isi SubViewport yang digeser (bg + tombol)
var _light: TextureRect
var _buttons := {}
var _m := Vector2.ZERO       # posisi kursor halus (-1..1)
var _target := Vector2.ZERO
var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(black)

	_vp = SubViewport.new()
	_vp.size = Vector2i(1920, 1080)
	_vp.transparent_bg = false
	_vp.handle_input_locally = true
	add_child(_vp)
	_world = Control.new()
	_world.size = Vector2(1920, 1080)
	_world.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vp.add_child(_world)
	var bg := TextureRect.new()
	bg.texture = GameAssets.get_texture(DIR + "bg.png")
	bg.position = BG_POS
	bg.size = bg.texture.get_size() if bg.texture != null else Vector2(1968, 1280)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_world.add_child(bg)
	for b in BUTTONS:
		var tb := TextureButton.new()
		tb.texture_normal = GameAssets.get_texture(DIR + str(b["file"]))
		tb.position = b["pos"]
		tb.size = tb.texture_normal.get_size() if tb.texture_normal != null else Vector2(500, 150)
		tb.pivot_offset = tb.size / 2.0
		tb.tooltip_text = str(b["tip"])
		tb.focus_mode = Control.FOCUS_NONE
		tb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var id := str(b["id"])
		var home: Vector2 = b["pos"]
		tb.mouse_entered.connect(_hover.bind(tb, home, true))
		tb.mouse_exited.connect(_hover.bind(tb, home, false))
		tb.pressed.connect(func():
			GameAudio.sfx("page")
			button_pressed.emit(id))
		_world.add_child(tb)
		_buttons[id] = tb

	_view = TextureRect.new()
	_view.texture = _vp.get_texture()
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_view.stretch_mode = TextureRect.STRETCH_SCALE
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = WARP_SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	_view.material = _mat
	add_child(_view)

	# cahaya jendela (multiply), bergeser setengah parallax rak
	_light = TextureRect.new()
	_light.texture = GameAssets.get_texture(DIR + "light_mul.png")
	_light.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_light.stretch_mode = TextureRect.STRETCH_SCALE
	_light.size = Vector2(2061, 1462)
	_light.position = -(_light.size - Vector2(1920, 1080)) / 2.0
	_light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mul := CanvasItemMaterial.new()
	mul.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	_light.material = mul
	add_child(_light)
	# vinyet bola (multiply), diam di layar
	var vig := TextureRect.new()
	vig.texture = GameAssets.get_texture(DIR + "vignette_mul.png")
	vig.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vig.stretch_mode = TextureRect.STRETCH_SCALE
	vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vig.material = mul
	add_child(vig)
	_apply(true)


func _hover(tb: TextureButton, home: Vector2, on: bool) -> void:
	var t := tb.create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(tb, "scale", Vector2.ONE * (1.06 if on else 1.0), 0.16)
	t.tween_property(tb, "position:x", home.x - (14.0 if on else 0.0), 0.16)   # buku sedikit ditarik keluar rak
	if on:
		GameAudio.sfx("ui_hover", -6.0)


func _process(delta: float) -> void:
	_t += delta
	var vs := get_viewport_rect().size
	var mp := get_viewport().get_mouse_position()
	if vs.x > 0.0:
		_target = ((mp / vs) - Vector2(0.5, 0.5)) * 2.0
		_target = _target.clamp(Vector2(-1, -1), Vector2(1, 1))
	# sedikit "napas" supaya tetap hidup walau kursor diam / layar sentuh
	var idle := Vector2(sin(_t * 0.35), cos(_t * 0.27)) * 0.08
	_m = _m.lerp(_target + idle, clampf(delta * smooth, 0.0, 1.0))
	_apply(false)


func _apply(_instant: bool) -> void:
	if _world == null:
		return
	_world.position = -_m * PAN
	if _light != null:
		_light.position = -(_light.size - Vector2(1920, 1080)) / 2.0 - _m * PAN * 0.5
	_mat.set_shader_parameter("center", Vector2(0.5, 0.5) + _m * follow * 0.5)
	_mat.set_shader_parameter("strength", strength)
	_mat.set_shader_parameter("aspect", 1920.0 / 1080.0)


## Rumus lengkung yang sama dengan shader: posisi layar (0..1) -> posisi di SubViewport (0..1).
func warp(uv: Vector2) -> Vector2:
	var aspect := 1920.0 / 1080.0
	var c: Vector2 = Vector2(0.5, 0.5) + _m * follow * 0.5
	var d := uv - c
	d.x *= aspect
	var fx := aspect * 0.5 + absf(c.x - 0.5) * aspect
	var fy := 0.5 + absf(c.y - 0.5)
	var far := fx * fx + fy * fy
	var k := 1.0 - strength * (1.0 - clampf(d.dot(d) / far, 0.0, 1.0))
	d *= k
	d.x /= aspect
	return c + d


## Teruskan mouse ke SubViewport dengan posisi yang sudah dilengkungkan.
func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouse):
		return
	var e := event.duplicate() as InputEventMouse
	var uv := (event as InputEventMouse).position / size
	e.position = warp(uv) * Vector2(_vp.size)
	e.global_position = e.position
	_vp.push_input(e, true)
	accept_event()
