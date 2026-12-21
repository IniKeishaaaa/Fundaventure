class_name TargetMarker
extends Control
## Panah merah memantul di atas musuh yang sedang diincar kartu serangan 1 musuh.

const COLOR := Color(1.0, 0.32, 0.28)
const OUTLINE := Color(0.06, 0.05, 0.08)
const W := 44.0
const H := 40.0

var _anchor := Vector2.ZERO
var _time := 0.0


func _ready() -> void:
	top_level = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 79
	visible = false
	size = Vector2(W + 16, H + 40)


## anchor = titik tengah atas musuh (global)
func show_at(anchor: Vector2) -> void:
	if not visible:
		_time = 0.0
	_anchor = anchor
	visible = true


func hide_marker() -> void:
	visible = false


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	var bounce := absf(sin(_time * 6.0)) * 14.0
	position = _anchor - Vector2(size.x / 2.0, size.y + bounce)
	queue_redraw()


func _draw() -> void:
	var cx := size.x / 2.0
	var tip := Vector2(cx, size.y - 4.0)
	var pts := PackedVector2Array([tip, Vector2(cx - W / 2.0, tip.y - H * 0.55), Vector2(cx - W * 0.2, tip.y - H * 0.55),
		Vector2(cx - W * 0.2, tip.y - H), Vector2(cx + W * 0.2, tip.y - H), Vector2(cx + W * 0.2, tip.y - H * 0.55), Vector2(cx + W / 2.0, tip.y - H * 0.55)])
	var out := PackedVector2Array()
	var center := Vector2(cx, tip.y - H * 0.5)
	for p in pts:
		out.append(center + (p - center) * 1.18)
	draw_colored_polygon(out, OUTLINE)
	draw_colored_polygon(pts, COLOR)
