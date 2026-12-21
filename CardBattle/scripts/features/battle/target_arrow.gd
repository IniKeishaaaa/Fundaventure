class_name TargetArrow
extends Control
## Panah target untuk kartu serangan 1 musuh: kartu tetap di tangan, deretan titik melengkung dari
## kartu ke jari / mouse. Saat berada di atas musuh, ujung panah menempel ke tengah musuh itu (merah)
## dan penanda panah memantul muncul di atas kepalanya (TargetMarker).
##
## Perbaikan saat jarak pendek (kartu / jari dekat musuh): jumlah titik, tinggi lengkungan, dan ukuran
## kepala ikut mengecil sesuai jarak, titik tidak pernah menumpuk di kepala, dan arah kepala dikunci
## supaya tidak berbalik / berputar-putar.

const COLOR_IDLE := Color(0.95, 0.93, 0.88)
const COLOR_TARGET := Color(1.0, 0.32, 0.28)
const OUTLINE := Color(0.06, 0.05, 0.08)
const DOTS := 16              # jumlah titik maksimum
const DOT_SPACING := 30.0     # jarak minimum antar titik (px) -> jarak pendek = titik lebih sedikit
const DOT_MIN := 5.0          # radius titik pertama
const DOT_MAX := 11.0         # radius titik terakhir
const HEAD := 30.0            # ukuran kepala panah (maksimum)
const ARC_MAX := 260.0        # tinggi lengkungan maksimum
const ARC_RATIO := 0.45       # tinggi lengkungan = jarak x rasio ini
const MIN_DIST := 24.0        # lebih dekat dari ini: panah tidak digambar

var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _on_target := false
var _time := 0.0


func _ready() -> void:
	top_level = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 80
	visible = false


func show_arrow(from: Vector2, to: Vector2, on_target: bool) -> void:
	_from = from
	_to = to
	_on_target = on_target
	position = Vector2.ZERO
	size = get_viewport_rect().size
	visible = true
	queue_redraw()


func hide_arrow() -> void:
	visible = false


func _process(delta: float) -> void:
	if visible:
		_time += delta
		queue_redraw()


func _ctrl() -> Vector2:
	var dist := _from.distance_to(_to)
	var lift := minf(ARC_MAX, dist * ARC_RATIO)
	# Target di bawah titik awal (jarang): lengkungan dikecilkan supaya tidak membentuk simpul
	if _to.y > _from.y:
		lift *= 0.35
	return (_from + _to) / 2.0 + Vector2(0.0, -lift)


# Bezier kuadrat yang melengkung ke atas
func _point(t: float, ctrl: Vector2) -> Vector2:
	return _from.lerp(ctrl, t).lerp(ctrl.lerp(_to, t), t)


func _draw() -> void:
	var dist := _from.distance_to(_to)
	if dist < MIN_DIST:
		return
	var col := COLOR_TARGET if _on_target else COLOR_IDLE
	var ctrl := _ctrl()
	var head := minf(HEAD, dist * 0.35)

	# Arah kepala = turunan kurva di ujung (ctrl -> to). Kalau terlalu pendek, pakai arah from -> to.
	var dir := (_to - ctrl)
	if dir.length() < 4.0:
		dir = _to - _from
	dir = dir.normalized()

	# Titik berhenti sebelum pangkal kepala (tidak menumpuk di kepala)
	var head_base := _to - dir * head
	var curve_len := 0.0
	var prev := _from
	for i in range(1, 21):
		var p := _point(i / 20.0, ctrl)
		curve_len += prev.distance_to(p)
		prev = p
	var t_end := clampf(1.0 - (head + DOT_MAX) / maxf(curve_len, 1.0), 0.0, 0.95)
	var n := clampi(int(curve_len * t_end / DOT_SPACING) + 1, 1, DOTS)

	# titik bergerak pelan ke arah target
	var flow := fmod(_time * 1.6, 1.0)
	for pass_i in 2:
		for i in n:
			var f := (float(i) + flow) / float(n) if n > 1 else 0.0
			var t := t_end * f
			var p := _point(t, ctrl)
			var r := lerpf(DOT_MIN, DOT_MAX, f)
			if p.distance_to(head_base) < r + 2.0:
				continue
			if pass_i == 0:
				draw_circle(p, r + 3.0, OUTLINE)
			else:
				draw_circle(p, r, col)

	var side := dir.orthogonal()
	var tip := _to
	var base := head_base
	var poly := PackedVector2Array([tip, base + side * head * 0.75, base + dir * head * 0.2, base - side * head * 0.75])
	var outline := PackedVector2Array([tip + dir * 5.0, base + side * (head * 0.75 + 5.0) - dir * 3.0,
		base + dir * head * 0.2 - dir * 4.0, base - side * (head * 0.75 + 5.0) - dir * 3.0])
	draw_colored_polygon(outline, OUTLINE)
	draw_colored_polygon(poly, col)
