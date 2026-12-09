@tool
class_name DrawPad
extends Control

# Area menggambar di halaman kanan buku: menerima goresan mouse, menyimpan garis panduan,
# dan menghitung akurasi. Dipakai oleh BookUI (book_ui.gd).

signal changed
signal stroke_started    # pemain mulai menggores (klik ditekan)
signal stroke_finished   # pemain selesai menggores (klik dilepas)

var strokes: Array[PackedVector2Array] = []
var guide := PackedVector2Array()     # bentuk tertutup (garis panduan)
var samples := PackedVector2Array()   # titik-titik rapat di sepanjang garis panduan
var _drawing := false

# Canvas styling belongs to the drawing surface, not to the BookUI scene.
const GUIDE_COLOR := Color(0.35, 0.35, 0.45, 0.5)
const INK_COLOR := Color(0.1, 0.1, 0.18)
const STROKE_WIDTH := 3.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	mouse_exited.connect(_on_mouse_exited)

# Kalau kursor keluar saat menggores, goresan dianggap selesai
func _on_mouse_exited() -> void:
	if _drawing:
		_drawing = false
		stroke_finished.emit()

# points = sudut-sudut bentuk (dalam piksel pad), otomatis ditutup
func set_shape(points: PackedVector2Array) -> void:
	guide = points.duplicate()
	if points.size() > 0:
		guide.append(points[0])
	samples = PackedVector2Array()
	for i in range(guide.size() - 1):
		var a := guide[i]
		var b := guide[i + 1]
		var n := maxi(1, int(a.distance_to(b) / 4.0))
		for j in n:
			samples.append(a.lerp(b, float(j) / n))
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_drawing = true
			strokes.append(PackedVector2Array([_clamp(event.position)]))
			stroke_started.emit()
		else:
			if _drawing:
				_drawing = false
				queue_redraw()
				changed.emit()
				stroke_finished.emit()
			return
		queue_redraw()
		changed.emit()
	elif event is InputEventMouseMotion and _drawing and not strokes.is_empty():
		var s := strokes[strokes.size() - 1]
		s.append(_clamp(event.position))
		strokes[strokes.size() - 1] = s
		queue_redraw()

func _clamp(p: Vector2) -> Vector2:
	return p.clamp(Vector2.ZERO, size)

func clear_all() -> void:
	strokes.clear()
	queue_redraw()
	changed.emit()

# Akurasi 0.0 - 1.0 = (seberapa banyak garis panduan tertutup goresan)
#                     x (seberapa banyak goresan yang dekat garis panduan)
func score(tol: float) -> float:
	if strokes.is_empty() or samples.is_empty():
		return 0.0
	# Coverage: titik panduan yang dilewati goresan
	var hit := 0
	for p in samples:
		if _near_stroke(p, tol):
			hit += 1
	var coverage := float(hit) / samples.size()
	# Precision: titik goresan yang dekat garis panduan (supaya coret-coret tidak dapat nilai penuh)
	var total := 0
	var good := 0
	for s in strokes:
		for v in s:
			total += 1
			if _dist_to_guide(v) <= tol * 2.0:
				good += 1
	var precision := float(good) / maxi(1, total)
	return coverage * precision

func _near_stroke(p: Vector2, tol: float) -> bool:
	for s in strokes:
		if s.size() == 1:
			if s[0].distance_to(p) <= tol:
				return true
			continue
		for i in range(s.size() - 1):
			var c := Geometry2D.get_closest_point_to_segment(p, s[i], s[i + 1])
			if c.distance_to(p) <= tol:
				return true
	return false

func _dist_to_guide(v: Vector2) -> float:
	var best := INF
	for i in range(guide.size() - 1):
		var c := Geometry2D.get_closest_point_to_segment(v, guide[i], guide[i + 1])
		best = minf(best, c.distance_to(v))
	return best

func _draw() -> void:
	# bingkai tipis penanda area gambar
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.2), false, 1.0)
	# garis panduan yang harus diikuti
	if guide.size() > 1:
		draw_polyline(guide, GUIDE_COLOR, 2.5, true)
	for s in strokes:
		if s.size() == 1:
			draw_circle(s[0], STROKE_WIDTH * 0.5, INK_COLOR)
		elif s.size() > 1:
			draw_polyline(s, INK_COLOR, STROKE_WIDTH, true)
