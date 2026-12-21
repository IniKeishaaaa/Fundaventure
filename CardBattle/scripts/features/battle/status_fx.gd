class_name StatusFX
extends Control
## Efek partikel sederhana (digambar kode, tanpa aset) untuk:
##   debuff()  : cipratan tinta jatuh ke target + target menggelap sesaat (Inked, Dried Ink, Painted)
##   buff()    : percikan naik + cincin (Piercing, Fortified, Counter, New Ink)
##   heal()    : tetes tinta hijau naik + cahaya lembut (New Ink memulihkan HP)
##   counter() : ledakan duri di pemilik Counter + tebasan kilat ke penyerang
## Warna per status ada di COLORS (bebas diubah).

const COLORS := {
	"inked": Color(0.12, 0.1, 0.2),
	"dried": Color(0.55, 0.38, 0.2),
	"painted": Color(0.95, 0.95, 0.98),
	"piercing": Color(1.0, 0.55, 0.25),
	"fortified": Color(0.55, 0.75, 1.0),
	"counter": Color(1.0, 0.3, 0.25),
	"new_ink": Color(0.4, 0.95, 0.55),
	"vulnerable": Color(0.95, 0.45, 0.2),
}
const DEBUFFS := ["inked", "dried", "vulnerable", "painted"]
const FX_Z := 60

var _parts: Array = []      # {pos, vel, r, col, life, max, kind}
var _rings: Array = []      # {pos, r, grow, col, life, max, w, spikes}
var _slashes: Array = []    # {a, b, col, life, max, w}
var _gravity := 0.0


static func _make(host: Control) -> StatusFX:
	var fx := StatusFX.new()
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.z_index = FX_Z
	fx.top_level = true
	fx.position = Vector2.ZERO
	fx.size = host.get_viewport_rect().size
	host.add_child(fx)
	return fx


static func is_debuff(key: String) -> bool:
	return key in DEBUFFS


## Cipratan tinta jatuh dari atas ke target, lalu target berkedip gelap.
static func debuff(host: Control, target: Control, center: Vector2, key: String) -> void:
	var col: Color = COLORS.get(key, Color(0.2, 0.15, 0.3))
	var fx := _make(host)
	fx._gravity = 900.0
	for i in 16:
		var start := center + Vector2(randf_range(-70, 70), randf_range(-170, -110))
		fx._parts.append({"pos": start, "vel": Vector2(randf_range(-40, 40), randf_range(120, 260)),
			"r": randf_range(5, 11), "col": col, "life": 0.0, "max": randf_range(0.45, 0.7), "kind": "drop"})
	fx._rings.append({"pos": center, "r": 20.0, "grow": 160.0, "col": col, "life": 0.0, "max": 0.45, "w": 7.0, "spikes": 0})
	if target != null and is_instance_valid(target):
		var tint := Color(0.55, 0.5, 0.7) if key != "painted" else Color(1.3, 1.3, 1.3)
		var tw := target.create_tween()
		tw.tween_property(target, "modulate", tint, 0.12)
		tw.tween_property(target, "modulate", Color.WHITE, 0.35)


## Percikan naik + cincin warna status.
static func buff(host: Control, center: Vector2, key: String) -> void:
	var col: Color = COLORS.get(key, Color(1, 0.9, 0.5))
	var fx := _make(host)
	fx._gravity = -60.0
	for i in 14:
		var ang := randf() * TAU
		var start := center + Vector2(cos(ang), sin(ang) * 0.5) * randf_range(30, 80)
		fx._parts.append({"pos": start, "vel": Vector2(randf_range(-20, 20), randf_range(-160, -80)),
			"r": randf_range(3, 7), "col": col, "life": 0.0, "max": randf_range(0.5, 0.85), "kind": "spark"})
	fx._rings.append({"pos": center, "r": 30.0, "grow": 110.0, "col": col, "life": 0.0, "max": 0.5, "w": 5.0, "spikes": 0})


## Tetes tinta hijau naik pelan + cahaya lembut (New Ink).
static func heal(host: Control, center: Vector2) -> void:
	var col: Color = COLORS["new_ink"]
	var fx := _make(host)
	fx._gravity = -30.0
	for i in 18:
		var start := center + Vector2(randf_range(-60, 60), randf_range(0, 90))
		fx._parts.append({"pos": start, "vel": Vector2(randf_range(-12, 12), randf_range(-140, -60)),
			"r": randf_range(4, 8), "col": col, "life": randf_range(-0.25, 0.0), "max": randf_range(0.7, 1.1), "kind": "drop_up"})
	fx._rings.append({"pos": center, "r": 50.0, "grow": 50.0, "col": Color(col, 0.6), "life": 0.0, "max": 0.8, "w": 14.0, "spikes": 0})


## Ledakan debuff: cincin oranye besar + percikan tinta gelap ke segala arah.
static func explode(host: Control, center: Vector2, stacks: int) -> void:
	var fx := _make(host)
	fx._gravity = 500.0
	var big := clampf(120.0 + stacks * 14.0, 140.0, 320.0)
	fx._rings.append({"pos": center, "r": 20.0, "grow": big * 2.2, "col": Color(1.0, 0.55, 0.2), "life": 0.0, "max": 0.45, "w": 12.0, "spikes": 0})
	fx._rings.append({"pos": center, "r": 10.0, "grow": big * 1.4, "col": Color(1.0, 0.9, 0.6), "life": 0.0, "max": 0.3, "w": 6.0, "spikes": 12})
	for i in clampi(10 + stacks * 2, 12, 36):
		var col := Color(0.12, 0.1, 0.2) if i % 2 == 0 else Color(0.95, 0.45, 0.2)
		fx._parts.append({"pos": center, "vel": Vector2.from_angle(randf() * TAU) * randf_range(180, 460),
			"r": randf_range(4, 10), "col": col, "life": 0.0, "max": randf_range(0.5, 0.8), "kind": "drop"})


## Counter: ledakan duri merah di pemilik + tebasan kilat ke penyerang.
static func counter(host: Control, from: Vector2, to: Vector2) -> void:
	var col: Color = COLORS["counter"]
	var fx := _make(host)
	fx._rings.append({"pos": from, "r": 30.0, "grow": 170.0, "col": col, "life": 0.0, "max": 0.4, "w": 6.0, "spikes": 10})
	fx._rings.append({"pos": from, "r": 10.0, "grow": 90.0, "col": Color(1, 0.85, 0.6), "life": 0.0, "max": 0.3, "w": 4.0, "spikes": 0})
	var dir := (to - from).normalized()
	var perp := Vector2(-dir.y, dir.x)
	for k in [-1, 0, 1]:
		fx._slashes.append({"a": from + perp * 18.0 * k, "b": to + perp * 18.0 * k, "col": col if k != 0 else Color(1, 0.95, 0.85),
			"life": -0.05 * absi(k), "max": 0.5, "w": 12.0 if k == 0 else 6.0})
	for i in 10:
		fx._parts.append({"pos": to, "vel": Vector2.from_angle(randf() * TAU) * randf_range(120, 300),
			"r": randf_range(3, 6), "col": col, "life": -0.12, "max": 0.45, "kind": "spark"})


func _process(delta: float) -> void:
	var alive := false
	for p in _parts:
		p["life"] = float(p["life"]) + delta
		if float(p["life"]) < 0.0:
			alive = true
			continue
		if float(p["life"]) < float(p["max"]):
			alive = true
			p["vel"] = (p["vel"] as Vector2) + Vector2(0, _gravity * delta)
			p["pos"] = (p["pos"] as Vector2) + (p["vel"] as Vector2) * delta
	for r in _rings:
		r["life"] = float(r["life"]) + delta
		if float(r["life"]) < float(r["max"]):
			alive = true
			r["r"] = float(r["r"]) + float(r["grow"]) * delta
	for s in _slashes:
		s["life"] = float(s["life"]) + delta
		if float(s["life"]) < float(s["max"]):
			alive = true
	queue_redraw()
	if not alive:
		queue_free()


func _draw() -> void:
	for r in _rings:
		var t := float(r["life"]) / float(r["max"])
		if t < 0.0 or t >= 1.0:
			continue
		var col: Color = r["col"]
		col.a *= 1.0 - t
		var rad := float(r["r"])
		if int(r["spikes"]) > 0:
			var n := int(r["spikes"])
			for i in n:
				var a := TAU * i / n + t
				var d := Vector2.from_angle(a)
				draw_line((r["pos"] as Vector2) + d * rad * 0.6, (r["pos"] as Vector2) + d * rad, col, float(r["w"]))
		else:
			draw_arc(r["pos"], rad, 0.0, TAU, 40, col, float(r["w"]) * (1.0 - t * 0.5))
	for s in _slashes:
		var t := float(s["life"]) / float(s["max"])
		if t < 0.0 or t >= 1.0:
			continue
		var col: Color = s["col"]
		col.a *= 1.0 - t
		var a: Vector2 = s["a"]
		var b: Vector2 = s["b"]
		var head := a.lerp(b, minf(1.0, t * 3.0))
		var tail := a.lerp(b, maxf(0.0, t * 3.0 - 0.6))
		draw_line(tail, head, col, float(s["w"]))
	for p in _parts:
		var t := float(p["life"]) / float(p["max"])
		if t < 0.0 or t >= 1.0:
			continue
		var col: Color = p["col"]
		col.a *= 1.0 - t * t
		var pos: Vector2 = p["pos"]
		var rad := float(p["r"]) * (1.0 - t * 0.4)
		draw_circle(pos, rad, col)
		if String(p["kind"]) in ["drop", "drop_up"]:
			var v: Vector2 = p["vel"]
			var tail := pos - v.normalized() * rad * 1.8
			draw_colored_polygon(PackedVector2Array([pos + v.orthogonal().normalized() * rad, tail, pos - v.orthogonal().normalized() * rad]), col)
		elif String(p["kind"]) == "spark":
			draw_circle(pos, rad * 0.45, Color(1, 1, 1, col.a))
