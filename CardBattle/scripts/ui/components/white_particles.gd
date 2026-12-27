class_name WhiteParticles
extends Control
## Partikel putih melayang pelan ke atas (gaya layar judul NieR setelah tamat).
## Dua lapisan: titik kecil yang banyak + beberapa titik besar yang lembut.

@export var amount_small := 110
@export var amount_large := 26


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dot := _soft_dot()
	_add_layer(dot, amount_small, Vector2(0.04, 0.16), 0.85, Vector2(8, 30), 11.0)
	_add_layer(dot, amount_large, Vector2(0.25, 0.6), 0.28, Vector2(4, 14), 14.0)


func _soft_dot() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.35, Color(1, 1, 1, 0.8))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	return t


func _add_layer(tex: Texture2D, n: int, scale_range: Vector2, alpha: float, speed: Vector2, life: float) -> void:
	var p := CPUParticles2D.new()
	p.texture = tex
	p.amount = n
	p.lifetime = life
	p.preprocess = life
	p.position = Vector2(960, 560)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(1000, 600)
	p.direction = Vector2(0, -1)
	p.spread = 30.0
	p.gravity = Vector2(0, -3)
	p.initial_velocity_min = speed.x
	p.initial_velocity_max = speed.y
	p.scale_amount_min = scale_range.x
	p.scale_amount_max = scale_range.y
	p.angular_velocity_min = -10
	p.angular_velocity_max = 10
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0))
	ramp.set_color(1, Color(1, 1, 1, 0))
	ramp.add_point(0.25, Color(1, 1, 1, alpha))
	ramp.add_point(0.75, Color(1, 1, 1, alpha * 0.8))
	p.color_ramp = ramp
	add_child(p)
