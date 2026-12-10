extends Control

@export var map_node_scene: PackedScene

# Total 12 ruangan/tahap dari KIRI ke KANAN.
# Tiap elemen = jumlah cabang pada tahap itu (total 12 tahap).
@export var lanes_per_step: Array[int] = [1, 2, 2, 2, 2, 1, 2, 2, 2, 2, 2, 1]

# Posisi 1-based untuk Elite (tahap ke-6 dari 12) dan Boss (tahap ke-12 dari 12)
@export var elite_step_number: int = 6
@export var boss_step_number: int = 12

# Bobot spawn ruangan random (bukan persentase)
@export var weight_battle: int = 60
@export var weight_event: int = 40
@export var weight_treasure: int = 30
@export var weight_safe: int = 20

# Ukuran tiap node & padding dalam polygon
@export var node_size: Vector2 = Vector2(92, 92)
@export var inner_y_padding: float = 24.0
@export var jitter_x: float = 10.0
@export var jitter_y: float = 14.0

# Tampilan garis jalur
@export var line_color: Color = Color(0.16, 0.15, 0.14, 0.9)
@export var line_width: float = 3.5
@export var dash_length: float = 14.0
@export var gap_length: float = 10.0

# Fallback jika Polygon2D belum ada
@export_range(0.0, 0.5) var fallback_margin_left: float = 0.25
@export_range(0.0, 0.5) var fallback_margin_right: float = 0.14
@export_range(0.0, 0.5) var fallback_margin_top: float = 0.26
@export_range(0.0, 0.5) var fallback_margin_bottom: float = 0.24

@onready var map_container: Control = $MapContainer
@onready var paths_layer: Control = $MapContainer/PathsLayer
@onready var nodes_layer: Control = $MapContainer/NodesLayer
@onready var map_polygon_guide: Polygon2D = get_node_or_null("MapContainer/MapPolygonGuide")

# Enum NodeType di map_node.gd:
# 0: BATTLE (Normal Battle Room)
# 1: ELITE (Elite Battle Room)
# 2: EVENT (Event Room)
# 3: SHOP (Shop Room)
# 4: TREASURE (Treasure Room)
# 5: REST (Safe Room)
# 6: BOSS (Boss Room)
const TYPE_BATTLE := 0
const TYPE_ELITE := 1
const TYPE_EVENT := 2
const TYPE_SHOP := 3
const TYPE_TREASURE := 4
const TYPE_REST := 5
const TYPE_BOSS := 6

const TOTAL_STEPS := 12

var _steps: Array = [] # Array of Array[TextureButton]; 12 elemen
var _edges: Array = [] # Array of Dictionary {from, to}

func _ready() -> void:
	await get_tree().process_frame
	generate_map()

func generate_map() -> void:
	if not map_node_scene:
		push_warning("map_node_scene belum diisi di Inspector DungeonMap!")
		return

	_clear_map()

	var rng := RandomNumberGenerator.new()
	rng.randomize()

	var step_lanes := _normalize_to_twelve_steps(lanes_per_step)
	var use_polygon := map_polygon_guide != null and map_polygon_guide.polygon.size() >= 3

	var left: float
	var right: float
	var fallback_top: float
	var fallback_bottom: float

	if use_polygon:
		var x_bounds := _get_polygon_x_bounds(map_polygon_guide)
		left = x_bounds.x + node_size.x * 0.4
		right = x_bounds.y - node_size.x * 0.4
		fallback_top = left
		fallback_bottom = right
	else:
		var area := map_container.size if (map_container and map_container.size.x > 0.0 and map_container.size.y > 0.0) else (
			size if (size.x > 0.0 and size.y > 0.0) else get_viewport_rect().size
		)
		left = area.x * fallback_margin_left
		right = area.x * (1.0 - fallback_margin_right)
		fallback_top = area.y * fallback_margin_top
		fallback_bottom = area.y * (1.0 - fallback_margin_bottom)

	var col_step := (right - left) / maxf(TOTAL_STEPS - 1, 1)

	# 1. Buat node per tahap (tahap 0..11 = ruangan 1..12, kiri -> kanan)
	var all_nodes: Array = []
	for s in range(TOTAL_STEPS):
		var step_num := s + 1
		var is_elite := (step_num == elite_step_number)
		var is_boss := (step_num == boss_step_number)
		var count: int = 1 if is_boss else maxi(step_lanes[s], 1)
		var row_nodes: Array = []

		for c in range(count):
			var node_instance := map_node_scene.instantiate() as TextureButton
			nodes_layer.add_child(node_instance)

			node_instance.set_anchors_preset(Control.PRESET_TOP_LEFT)
			node_instance.size = node_size

			var jx := 0.0 if (is_boss or s == 0) else rng.randf_range(-jitter_x, jitter_x)
			var cx := clampf(left + s * col_step + jx, left, right)

			var y_range := _get_polygon_y_bounds_at_x(map_polygon_guide, cx, fallback_top, fallback_bottom) if use_polygon else Vector2(fallback_top, fallback_bottom)
			var min_y := y_range.x + inner_y_padding
			var max_y := y_range.y - inner_y_padding
			if max_y < min_y:
				var mid := (y_range.x + y_range.y) * 0.5
				min_y = mid
				max_y = mid

			var lane_t := 0.5 if count == 1 else float(c) / float(count - 1)
			var jy := 0.0 if (is_boss or count == 1) else rng.randf_range(-jitter_y, jitter_y)
			var cy := clampf(lerpf(min_y, max_y, lane_t) + jy, min_y, max_y)

			node_instance.position = Vector2(cx, cy) - node_size * 0.5
			node_instance.floor_index = s
			node_instance.col_index = c
			node_instance.is_locked = (s != 0)
			node_instance.node_selected.connect(_on_node_selected)

			row_nodes.append(node_instance)
			all_nodes.append(node_instance)

		_steps.append(row_nodes)

	# 2. Terapkan aturan penempatan & bobot spawn ruangan
	_assign_room_types(all_nodes, rng)

	# 3. Hubungkan antar tahap (tanpa node yatim)
	for s in range(TOTAL_STEPS - 1):
		var current_row: Array = _steps[s]
		var next_row: Array = _steps[s + 1]

		for c in range(current_row.size()):
			var curr_node = current_row[c]
			var ratio := 0.5 if current_row.size() <= 1 else float(c) / float(current_row.size() - 1)
			var target_idx := clampi(roundi(ratio * max(next_row.size() - 1, 0)), 0, next_row.size() - 1)
			var candidates: Array = [target_idx]

			if target_idx - 1 >= 0 and rng.randf() < 0.4:
				candidates.append(target_idx - 1)
			if target_idx + 1 < next_row.size() and rng.randf() < 0.4:
				candidates.append(target_idx + 1)

			for idx in candidates:
				var target_node = next_row[idx]
				if not curr_node.next_nodes.has(target_node):
					curr_node.next_nodes.append(target_node)
					_edges.append({"from": curr_node, "to": target_node})

		for idx in range(next_row.size()):
			var target_node = next_row[idx]
			var has_incoming := false
			for curr_node in current_row:
				if curr_node.next_nodes.has(target_node):
					has_incoming = true
					break
			if not has_incoming:
				var fallback_ratio := 0.5 if next_row.size() <= 1 else float(idx) / float(next_row.size() - 1)
				var fallback_idx := clampi(roundi(fallback_ratio * max(current_row.size() - 1, 0)), 0, current_row.size() - 1)
				var fallback_node = current_row[fallback_idx]
				fallback_node.next_nodes.append(target_node)
				_edges.append({"from": fallback_node, "to": target_node})

	_draw_edges()

func _assign_room_types(all_nodes: Array, rng: RandomNumberGenerator) -> void:
	var assigned: Dictionary = {} # instance_id -> int

	# A. Ruangan dengan posisi tetap: Elite & Boss
	for n in all_nodes:
		var step_num: int = n.floor_index + 1
		if step_num == boss_step_number:
			assigned[n.get_instance_id()] = TYPE_BOSS
		elif step_num == elite_step_number:
			assigned[n.get_instance_id()] = TYPE_ELITE

# B. Shop Room: selalu 2 kali (1 sebelum Elite, 1 setelah Elite)
	var pre_elite_candidates: Array = []
	var post_elite_candidates: Array = []
	for n in all_nodes:
		var nid: int = n.get_instance_id()
		if assigned.has(nid):
			continue
		var step_num: int = n.floor_index + 1
		if step_num > 1 and step_num < elite_step_number:
			pre_elite_candidates.append(n)
		elif step_num > elite_step_number and step_num < boss_step_number:
			post_elite_candidates.append(n)

	if not pre_elite_candidates.is_empty():
		var shop1 = pre_elite_candidates[rng.randi_range(0, pre_elite_candidates.size() - 1)]
		assigned[shop1.get_instance_id()] = TYPE_SHOP

	if not post_elite_candidates.is_empty():
		var shop2 = post_elite_candidates[rng.randi_range(0, post_elite_candidates.size() - 1)]
		assigned[shop2.get_instance_id()] = TYPE_SHOP

	# C. Ruangan random berbobot (Safe Room dibatasi hanya sebelum Elite atau sebelum Boss)
	for n in all_nodes:
		var nid: int = n.get_instance_id()
		if assigned.has(nid):
			continue

		var step_num: int = n.floor_index + 1
		var can_be_safe := (step_num > 1 and step_num < elite_step_number) or (step_num > elite_step_number and step_num < boss_step_number)
		assigned[nid] = _roll_weighted_room(can_be_safe, rng)
	
	for n in all_nodes:
		n.node_type = assigned[n.get_instance_id()]

func _roll_weighted_room(allow_safe: bool, rng: RandomNumberGenerator) -> int:
	var pool: Array = []
	if weight_battle > 0:
		pool.append({"type": TYPE_BATTLE, "weight": weight_battle})
	if weight_event > 0:
		pool.append({"type": TYPE_EVENT, "weight": weight_event})
	if weight_treasure > 0:
		pool.append({"type": TYPE_TREASURE, "weight": weight_treasure})
	if allow_safe and weight_safe > 0:
		pool.append({"type": TYPE_REST, "weight": weight_safe})

	var total_weight := 0
	for item in pool:
		total_weight += int(item["weight"])

	if total_weight <= 0:
		return TYPE_BATTLE

	var pick := rng.randi_range(1, total_weight)
	var acc := 0
	for item in pool:
		acc += int(item["weight"])
		if pick <= acc:
			return int(item["type"])

	return TYPE_BATTLE

func _normalize_to_twelve_steps(input_lanes: Array[int]) -> Array[int]:
	var result: Array[int] = []
	for i in range(TOTAL_STEPS):
		if i < input_lanes.size():
			result.append(maxi(input_lanes[i], 1))
		else:
			result.append(1)
	result[elite_step_number - 1] = 1
	result[boss_step_number - 1] = 1
	return result

func _get_polygon_x_bounds(poly: Polygon2D) -> Vector2:
	var pts := poly.polygon
	var first_x: float = pts[0].x + poly.position.x
	var min_x := first_x
	var max_x := first_x
	for i in range(1, pts.size()):
		var px: float = pts[i].x + poly.position.x
		min_x = minf(min_x, px)
		max_x = maxf(max_x, px)
	return Vector2(min_x, max_x)

func _get_polygon_y_bounds_at_x(poly: Polygon2D, target_x: float, fallback_top: float, fallback_bottom: float) -> Vector2:
	var pts := poly.polygon
	if pts.size() < 3:
		return Vector2(fallback_top, fallback_bottom)

	var ys: Array[float] = []
	var count := pts.size()
	for i in range(count):
		var a: Vector2 = pts[i] + poly.position
		var b: Vector2 = pts[(i + 1) % count] + poly.position

		if (a.x <= target_x and b.x >= target_x) or (b.x <= target_x and a.x >= target_x):
			if absf(b.x - a.x) < 0.0001:
				ys.append(a.y)
				ys.append(b.y)
			else:
				var t := (target_x - a.x) / (b.x - a.x)
				ys.append(lerpf(a.y, b.y, t))

	if ys.size() < 2:
		return Vector2(fallback_top, fallback_bottom)

	var min_y := ys[0]
	var max_y := ys[0]
	for y_val in ys:
		min_y = minf(min_y, y_val)
		max_y = maxf(max_y, y_val)

	return Vector2(min_y, max_y)

func _draw_edges() -> void:
	for child in paths_layer.get_children():
		child.queue_free()

	for edge in _edges:
		var a: Control = edge["from"]
		var b: Control = edge["to"]
		_add_path(a.position + a.size * 0.5, b.position + b.size * 0.5)

func _add_path(from: Vector2, to: Vector2) -> void:
	var dir := to - from
	var length := dir.length()
	if length <= 0.0:
		return

	if dash_length <= 0.0:
		_add_line(from, to)
		return

	var unit := dir / length
	var d := 0.0
	while d < length:
		var seg_end := minf(d + dash_length, length)
		_add_line(from + unit * d, from + unit * seg_end)
		d += dash_length + gap_length

func _add_line(p1: Vector2, p2: Vector2) -> void:
	var line := Line2D.new()
	line.width = line_width
	line.default_color = line_color
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	line.points = PackedVector2Array([p1, p2])
	paths_layer.add_child(line)

func _on_node_selected(selected_node) -> void:
	print("Masuk ke Ruangan %d (tipe %d)" % [selected_node.floor_index + 1, selected_node.node_type])

	for row in _steps:
		for n in row:
			if n == selected_node:
				n.disabled = true
				n.modulate = Color(0.55, 1.0, 0.65, 1.0)
			elif n.floor_index == selected_node.floor_index:
				n.is_locked = true

	for next_n in selected_node.next_nodes:
		next_n.is_locked = false

func _clear_map() -> void:
	for child in nodes_layer.get_children():
		child.queue_free()
	for child in paths_layer.get_children():
		child.queue_free()
	_steps.clear()
	_edges.clear()
