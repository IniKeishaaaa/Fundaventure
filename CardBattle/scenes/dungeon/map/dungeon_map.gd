extends Control

@export var map_node_scene: PackedScene

# ---- Struktur peta (mengikuti dokumen "Sistem Map") ----
# Total ruangan = 12 -> 10 random (termasuk 2 Shop) + Elite + Boss.
# Node START (ikon player) ditambahkan di luar hitungan ini, jadi total node = 13.
@export var total_rooms: int = 12
# Jumlah tahap (kolom) dari KIRI ke KANAN, termasuk kolom START. Tahap terakhir selalu Boss.
@export var total_steps: int = 8
# Maksimal cabang (node) dalam satu tahap
@export var max_lanes: int = 3
# Minimal cabang di tahap biasa (selain START, Elite, Boss). Kalau total_rooms tidak cukup untuk
# total_steps dengan cabang sebanyak ini, jumlah tahap otomatis dikurangi (total_rooms tetap).
@export var min_lanes: int = 2
# Rata-rata cabang yang dituju saat tahap dikurangi otomatis (2.25 -> 20 ruangan = 11 tahap)
@export var target_avg_lanes: float = 2.25
# Posisi Elite (1-based). Otomatis dibatasi supaya ada tahap sebelum & sesudahnya.
@export var elite_step_number: int = 4

# ---- Zona penempatan ----
# Shop: 1x dalam N tahap tepat sebelum Elite, 1x dalam N tahap tepat sesudah Elite
@export var shop_zone_steps: int = 2
# Safe Room: hanya dalam N tahap tepat sebelum Elite dan N tahap tepat sebelum Boss
@export var safe_zone_steps: int = 2
@export var max_safe_per_zone: int = 1

# Bobot spawn ruangan random (bukan persentase)
@export var weight_battle: int = 60
@export var weight_event: int = 40
@export var weight_treasure: int = 30
@export var weight_safe: int = 20

# Ukuran node & penempatan acak
@export var node_size: Vector2 = Vector2(92, 92)
@export var min_node_distance: float = 150.0 # jarak minimum antar node; makin besar, garis jalur makin kelihatan
@export var inner_y_padding: float = 24.0
@export var jitter_x: float = 30.0 # geser horizontal acak dari kolom tahapnya
@export var placement_attempts: int = 60

# Tampilan garis jalur
@export var line_color: Color = Color(0.16, 0.15, 0.14, 0.9)
@export var line_color_available: Color = Color(0.95, 0.6, 0.1, 1.0) # jalur yang bisa dipilih sekarang
@export var line_color_walked: Color = Color(0.2, 0.7, 0.35, 1.0)    # jalur yang sudah dilewati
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
const TYPE_BATTLE := 0
const TYPE_ELITE := 1
const TYPE_EVENT := 2
const TYPE_SHOP := 3
const TYPE_TREASURE := 4
const TYPE_REST := 5
const TYPE_BOSS := 6
const TYPE_START := 7 # ikon player, bukan ruangan

var _step_count: int = 8  # jumlah tahap efektif (tahap terakhir = Boss)
var _elite_step: int = 4   # posisi Elite efektif (1-based)

var _views: Dictionary = {} # id -> TextureButton (hanya tampilan; data asli ada di RunStateMap)

# Batas area penempatan (dihitung sekali per generate)
var _left: float = 0.0
var _right: float = 0.0
var _fallback_top: float = 0.0
var _fallback_bottom: float = 0.0
var _use_polygon: bool = false



func _ready() -> void:
	GameAudio.music("map")   # kosong di data/audio_config.tres = hening
	await get_tree().process_frame

	# Peta dibuat SEKALI per run. Kalau sudah ada (mis. kembali dari battle), pakai yang tersimpan.
	if not RunStateMap.has_map:
		_generate_map_data()
	_build_view()
	RunSave.capture_map_snapshot()   # keadaan ini yang disimpan kalau pemain memilih "Simpan Run"
	if TutorialDirector.active():
		TutorialDirector.once(self, "tut_map", {"dim": 0.25})   # Morren memberi peta

# Debug: tekan R untuk membuat run baru + peta baru (hanya di debug build)
func _unhandled_input(event: InputEvent) -> void:
	if OS.is_debug_build() and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		RunStateMap.new_run()
		_generate_map_data()
		_build_view()

# =====================================================================
# 1. GENERATE DATA (posisi, tipe, jalur) -> disimpan ke RunState
# =====================================================================

func _generate_map_data() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()

	_calc_bounds()
	_setup_structure()

	var step_lanes := _build_step_lanes(rng)
	var col_step := (_right - _left) / maxf(_step_count - 1, 1)

	var map_nodes: Array = []
	var step_ids: Array = [] # step_ids[s] = daftar id node di tahap s, urut dari atas ke bawah

	# A. Penempatan: x mengikuti kolom tahap (kiri -> kanan). Node satu tahap dibagi rata dari atas
	#    ke bawah (lajur), lalu digeser sedikit acak supaya tidak kaku. Urutan lajur = urutan vertikal,
	#    jadi jalur antar tahap tidak saling silang.
	var jx := minf(jitter_x, col_step * 0.18)
	for s in range(_step_count):
		var is_boss := (s + 1 == _step_count)
		var count: int = 1 if is_boss else maxi(step_lanes[s], 1)
		var base_x := left_for_step(s, col_step)
		var ids: Array = []
		for c in range(count):
			var px := base_x
			if s != 0 and not is_boss:
				px = clampf(base_x + rng.randf_range(-jx, jx), _left, _right)
			var yr := _y_range_at(px)
			var band := (yr.y - yr.x) / float(count)
			var py := yr.x + band * (c + 0.5)
			if count > 1:
				py += rng.randf_range(-band * 0.18, band * 0.18)
			elif s != 0 and not is_boss:
				py += rng.randf_range(-(yr.y - yr.x) * 0.08, (yr.y - yr.x) * 0.08)
			ids.append(map_nodes.size())
			map_nodes.append({"step": s, "lane": c, "type": -1, "pos": Vector2(px, py)})
		step_ids.append(ids)

	# B. Tipe ruangan
	_assign_room_types(map_nodes, rng)
	_report_map(map_nodes)

	# C. Jalur antar tahap (tanpa node yatim)
	var edges := _generate_edges(map_nodes, step_ids, rng)

	RunStateMap.set_map(map_nodes, edges)

func left_for_step(s: int, col_step: float) -> float:
	return _left + s * col_step

func _random_point(base_x: float, is_fixed: bool, rng: RandomNumberGenerator) -> Vector2:
	var px := base_x
	if not is_fixed:
		px += rng.randf_range(-jitter_x, jitter_x)
	px = clampf(px, _left, _right)

	var yr := _y_range_at(px)
	var py := (yr.x + yr.y) * 0.5 if is_fixed else rng.randf_range(yr.x, yr.y)
	return Vector2(px, py)

func _nearest_distance(p: Vector2, map_nodes: Array) -> float:
	var nearest := INF
	for n in map_nodes:
		nearest = minf(nearest, p.distance_to(n["pos"]))
	return nearest

func _calc_bounds() -> void:
	_use_polygon = map_polygon_guide != null and map_polygon_guide.polygon.size() >= 3

	if _use_polygon:
		var xb := _get_polygon_x_bounds(map_polygon_guide)
		_left = xb.x + node_size.x * 0.4
		_right = xb.y - node_size.x * 0.4

		var pts := map_polygon_guide.polygon
		var min_y: float = pts[0].y + map_polygon_guide.position.y
		var max_y := min_y
		for i in range(1, pts.size()):
			var py: float = pts[i].y + map_polygon_guide.position.y
			min_y = minf(min_y, py)
			max_y = maxf(max_y, py)
		_fallback_top = min_y
		_fallback_bottom = max_y
	else:
		var area := map_container.size if (map_container and map_container.size.x > 0.0 and map_container.size.y > 0.0) else (
			size if (size.x > 0.0 and size.y > 0.0) else get_viewport_rect().size
		)
		_left = area.x * fallback_margin_left
		_right = area.x * (1.0 - fallback_margin_right)
		_fallback_top = area.y * fallback_margin_top
		_fallback_bottom = area.y * (1.0 - fallback_margin_bottom)

# Rentang y yang boleh dipakai pada posisi x tertentu (sudah dikurangi padding)
func _y_range_at(px: float) -> Vector2:
	var yr := Vector2(_fallback_top, _fallback_bottom)
	if _use_polygon:
		yr = _get_polygon_y_bounds_at_x(map_polygon_guide, px, _fallback_top, _fallback_bottom)

	var lo := yr.x + inner_y_padding
	var hi := yr.y - inner_y_padding
	if hi < lo:
		var mid := (yr.x + yr.y) * 0.5
		lo = mid
		hi = mid
	return Vector2(lo, hi)

func _setup_structure() -> void:
	_step_count = maxi(total_steps, 5)
	# Tahap biasa harus punya >= min_lanes cabang. Kalau ruangan tidak cukup, kurangi jumlah tahap
	# (START, Elite, Boss = 3 tahap berisi 1 node).
	var flex_nodes := (total_rooms + 1) - 3
	var lanes_min := clampi(min_lanes, 1, maxi(max_lanes, 1))
	if 3 + floori(float(flex_nodes) / lanes_min) < _step_count:
		var avg := clampf(target_avg_lanes, float(lanes_min), float(maxi(max_lanes, 1)))
		_step_count = maxi(5, 3 + int(floor(flex_nodes / avg)))
	# Elite butuh >=1 tahap sebelum (selain tahap awal) dan >=1 tahap sesudah sebelum Boss.
	# Kalau tahap dikurangi otomatis, posisi Elite ikut diskalakan.
	var elite := elite_step_number
	if _step_count != maxi(total_steps, 5):
		elite = roundi(float(elite_step_number) * _step_count / float(maxi(total_steps, 5)))
	_elite_step = clampi(elite, 3, _step_count - 2)

# Jumlah node per tahap. Tahap awal (START), Elite & Boss selalu 1 node. Tahap 2 minimal 2 node
# (jalur mulai bercabang tepat setelah START). Sisanya dibagi acak sampai total node = total_rooms + 1 (START).
func _build_step_lanes(rng: RandomNumberGenerator) -> Array[int]:
	var lane_cap := maxi(max_lanes, 1)

	var lanes: Array[int] = []
	for i in range(_step_count):
		var step_num := i + 1
		var fixed := i == 0 or step_num == _elite_step or step_num == _step_count
		lanes.append(1 if fixed else clampi(min_lanes, 1, lane_cap))
	if lane_cap >= 2:
		lanes[1] = maxi(lanes[1], 2)

	# Tahap yang jumlah node-nya boleh bertambah (bukan awal, Elite, Boss)
	var flexible_steps: Array[int] = []
	for i in range(1, _step_count):
		var step_num := i + 1
		if step_num != _elite_step and step_num != _step_count:
			flexible_steps.append(i)

	var current_total := 0
	for n in lanes:
		current_total += n
	var wanted_extra := (total_rooms + 1) - current_total # +1 = node START

	var max_extra := 0
	for i in flexible_steps:
		max_extra += lane_cap - lanes[i]

	if wanted_extra < 0 or wanted_extra > max_extra:
		push_warning("total_rooms=%d tidak muat di %d tahap dengan max_lanes=%d. Dibatasi otomatis (ubah total_steps / max_lanes)." % [total_rooms, _step_count, lane_cap])

	var extra := clampi(wanted_extra, 0, max_extra)
	while extra > 0:
		var pick: int = flexible_steps[rng.randi_range(0, flexible_steps.size() - 1)]
		if lanes[pick] < lane_cap:
			lanes[pick] += 1
			extra -= 1

	return lanes

# ---------------------------------------------------------------------
# Aturan tipe ruangan (Sistem Map)
# ---------------------------------------------------------------------

# Zona = rentang nomor tahap 1-based (inklusif). Tahap 1 (awal) tidak dipakai Shop/Safe.
func _pre_elite_range(zone: int) -> Vector2i:
	return Vector2i(maxi(2, _elite_step - maxi(zone, 1)), _elite_step - 1)

func _post_elite_range(zone: int) -> Vector2i:
	return Vector2i(_elite_step + 1, mini(_step_count - 1, _elite_step + maxi(zone, 1)))

func _pre_boss_range(zone: int) -> Vector2i:
	return Vector2i(maxi(_elite_step + 1, _step_count - maxi(zone, 1)), _step_count - 1)

func _in_range(step_num: int, r: Vector2i) -> bool:
	return step_num >= r.x and step_num <= r.y

func _assign_room_types(all_nodes: Array, rng: RandomNumberGenerator) -> void:
	# A. Posisi tetap: Boss (tahap terakhir) & Elite
	for n in all_nodes:
		var step_num: int = n["step"] + 1
		if step_num == 1:
			n["type"] = TYPE_START # ikon player, bukan ruangan
		elif step_num == _step_count:
			n["type"] = TYPE_BOSS
		elif step_num == _elite_step:
			n["type"] = TYPE_ELITE

	# B. Shop: selalu 2x -> 1 di area sebelum Elite, 1 di area sesudah Elite (posisi acak di zona)
	_place_in_range(all_nodes, _pre_elite_range(shop_zone_steps), TYPE_SHOP, rng)
	_place_in_range(all_nodes, _post_elite_range(shop_zone_steps), TYPE_SHOP, rng)

	# C. Sisanya: bobot spawn (Battle, Event, Treasure, Safe).
	#    Safe Room hanya boleh di zona sebelum Elite & sebelum Boss, maks max_safe_per_zone per zona.
	var safe_pre_elite := _pre_elite_range(safe_zone_steps)
	var safe_pre_boss := _pre_boss_range(safe_zone_steps)
	var safe_count: Array[int] = [0, 0]

	var pending: Array = []
	for n in all_nodes:
		if n["type"] == -1:
			pending.append(n)
	_shuffle(pending, rng) # urutan acak supaya jatah Safe Room tidak selalu jatuh ke node yang sama

	for n in pending:
		var step_num: int = n["step"] + 1
		var zone_idx := -1
		if _in_range(step_num, safe_pre_elite):
			zone_idx = 0
		elif _in_range(step_num, safe_pre_boss):
			zone_idx = 1

		var allow_safe: bool = zone_idx != -1 and safe_count[zone_idx] < max_safe_per_zone
		var rolled := _roll_weighted_room(allow_safe, rng)
		if rolled == TYPE_REST:
			safe_count[zone_idx] += 1
		n["type"] = rolled

func _place_in_range(all_nodes: Array, step_range: Vector2i, room_type: int, rng: RandomNumberGenerator) -> void:
	var candidates: Array = []
	for n in all_nodes:
		var step_num: int = n["step"] + 1
		if n["type"] == -1 and _in_range(step_num, step_range):
			candidates.append(n)

	if candidates.is_empty():
		push_warning("Tidak ada node kosong untuk ruangan tipe %d di tahap %d-%d." % [room_type, step_range.x, step_range.y])
		return

	candidates[rng.randi_range(0, candidates.size() - 1)]["type"] = room_type

func _shuffle(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp

# Cetak ringkasan + cek pelanggaran aturan di panel Output (berguna saat tes dengan tombol R)
func _report_map(map_nodes: Array) -> void:
	var counts := {}
	var problems: Array[String] = []
	var shops_pre := 0
	var shops_post := 0
	var safe_pre_elite := 0
	var safe_pre_boss := 0
	var zone_a := _pre_elite_range(safe_zone_steps)
	var zone_b := _pre_boss_range(safe_zone_steps)
	var shop_a := _pre_elite_range(shop_zone_steps)
	var shop_b := _post_elite_range(shop_zone_steps)

	for n in map_nodes:
		var t: int = n["type"]
		var step_num: int = n["step"] + 1
		counts[t] = int(counts.get(t, 0)) + 1

		if t == TYPE_SHOP:
			if _in_range(step_num, shop_a):
				shops_pre += 1
			elif _in_range(step_num, shop_b):
				shops_post += 1
			else:
				problems.append("Shop di luar zona (tahap %d)" % step_num)
		elif t == TYPE_REST:
			if _in_range(step_num, zone_a):
				safe_pre_elite += 1
			elif _in_range(step_num, zone_b):
				safe_pre_boss += 1
			else:
				problems.append("Safe Room di luar zona (tahap %d)" % step_num)

	if map_nodes.size() != total_rooms + 1:
		problems.append("total node %d (target %d = %d ruangan + START) - cek total_steps / max_lanes" % [map_nodes.size(), total_rooms + 1, total_rooms])
	if int(counts.get(TYPE_ELITE, 0)) != 1:
		problems.append("Elite harus tepat 1")
	if int(counts.get(TYPE_BOSS, 0)) != 1:
		problems.append("Boss harus tepat 1")
	if shops_pre != 1 or shops_post != 1:
		problems.append("Shop harus 1 sebelum & 1 sesudah Elite (sekarang %d / %d)" % [shops_pre, shops_post])
	if safe_pre_elite > max_safe_per_zone or safe_pre_boss > max_safe_per_zone:
		problems.append("Safe Room melebihi batas per zona")

	print("[Map] total=%d | battle=%d event=%d treasure=%d shop=%d safe=%d elite=%d boss=%d | %s" % [
		map_nodes.size(),
		int(counts.get(TYPE_BATTLE, 0)), int(counts.get(TYPE_EVENT, 0)), int(counts.get(TYPE_TREASURE, 0)),
		int(counts.get(TYPE_SHOP, 0)), int(counts.get(TYPE_REST, 0)),
		int(counts.get(TYPE_ELITE, 0)), int(counts.get(TYPE_BOSS, 0)),
		"semua aturan terpenuhi" if problems.is_empty() else "; ".join(PackedStringArray(problems))])
	for msg in problems:
		push_warning("[Map] " + msg)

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

# ---------------------------------------------------------------------
# Jalur
# ---------------------------------------------------------------------

# Jalur antar dua tahap = "tangga" dari lajur paling atas ke paling bawah. Tiap langkah maju satu
# lajur di tahap ini ATAU di tahap berikutnya, jadi: semua node punya jalur masuk & keluar, jalur
# tidak pernah saling silang, dan cabangnya maksimal.
func _generate_edges(map_nodes: Array, step_ids: Array, rng: RandomNumberGenerator) -> Array:
	var edges: Array = []
	for s in range(_step_count - 1):
		var cur: Array = step_ids[s]
		var nxt: Array = step_ids[s + 1]
		var i := 0
		var j := 0
		edges.append(Vector2i(cur[0], nxt[0]))
		while i < cur.size() - 1 or j < nxt.size() - 1:
			var can_i := i < cur.size() - 1
			var can_j := j < nxt.size() - 1
			if can_i and (not can_j or rng.randf() < 0.5):
				i += 1
			else:
				j += 1
			edges.append(Vector2i(cur[i], nxt[j]))
	return edges

func _edge_crosses(a: int, b: int, edges: Array, map_nodes: Array) -> bool:
	var pa: Vector2 = map_nodes[a]["pos"]
	var pb: Vector2 = map_nodes[b]["pos"]
	for e in edges:
		if e.x == a or e.y == b:
			continue
		if map_nodes[e.x]["step"] != map_nodes[a]["step"]:
			continue
		if Geometry2D.segment_intersects_segment(pa, pb, map_nodes[e.x]["pos"], map_nodes[e.y]["pos"]) != null:
			return true
	return false

# =====================================================================
# 2. BUILD TAMPILAN dari data RunState (dipakai juga saat kembali dari ruangan)
# =====================================================================

func _build_view() -> void:
	if not map_node_scene:
		push_warning("map_node_scene belum diisi di Inspector DungeonMap!")
		return

	_clear_view()

	var avail: Array = RunStateMap.available_ids()
	var reachable: Dictionary = RunStateMap.reachable_ids()

	# Node
	for id in range(RunStateMap.map_nodes.size()):
		var d: Dictionary = RunStateMap.map_nodes[id]
		var inst := map_node_scene.instantiate() as TextureButton
		nodes_layer.add_child(inst)

		inst.set_anchors_preset(Control.PRESET_TOP_LEFT)
		inst.size = node_size
		inst.position = (d["pos"] as Vector2) - node_size * 0.5

		inst.floor_index = d["step"]
		inst.col_index = d["lane"]
		inst.node_type = d["type"]
		inst.is_current = (id == RunStateMap.current_id)
		inst.set_meta("map_id", id)
		var is_done: bool = RunStateMap.visited.has(id)
		var is_start: bool = (d["type"] == TYPE_START)

		# Lock icon HANYA untuk node yang sudah tidak bisa dicapai (jalur tidak dipilih / terlewat).
		# Node yang belum waktunya tapi masih bisa dicapai: tanpa lock, hanya belum bisa diklik.
		inst.is_locked = not is_start and not is_done and not avail.has(id) and not reachable.has(id)
		inst.is_visited = is_done and not is_start
		inst.is_available = avail.has(id)
		inst.node_selected.connect(_on_node_selected)

		_views[id] = inst

	for e in RunStateMap.map_edges:
		_views[e.x].next_nodes.append(_views[e.y])

	# Garis
	for e in RunStateMap.map_edges:
		var a: Control = _views[e.x]
		var b: Control = _views[e.y]
		var col := line_color
		var w := line_width

		if RunStateMap.visited.has(e.x) and RunStateMap.visited.has(e.y):
			col = line_color_walked
			w = line_width + 1.5
		elif e.x == RunStateMap.current_id and avail.has(e.y):
			col = line_color_available
			w = line_width + 1.5

		_add_path(a.position + a.size * 0.5, b.position + b.size * 0.5, col, w)

func _on_node_selected(selected_node: Control) -> void:
	var id: int = selected_node.get_meta("map_id")
	print("Masuk ke Ruangan %d (tipe %d)" % [selected_node.floor_index + 1, selected_node.node_type])

	# true  -> pindah ke scene ruangan; petanya tersimpan di RunStateMap
	# false -> scene ruangan belum dibuat: anggap selesai, langsung lanjut di peta
	if not RunStateMap.enter_node(id):
		_build_view()

func _clear_view() -> void:
	for child in nodes_layer.get_children():
		nodes_layer.remove_child(child)
		child.queue_free()
	for child in paths_layer.get_children():
		paths_layer.remove_child(child)
		child.queue_free()
	_views.clear()

func _add_path(from: Vector2, to: Vector2, color: Color, width: float) -> void:
	var dir := to - from
	var length := dir.length()
	if length <= 0.0:
		return

	if dash_length <= 0.0:
		_add_line(from, to, color, width)
		return

	var unit := dir / length
	var d := 0.0
	while d < length:
		var seg_end := minf(d + dash_length, length)
		_add_line(from + unit * d, from + unit * seg_end, color, width)
		d += dash_length + gap_length

func _add_line(p1: Vector2, p2: Vector2, color: Color, width: float) -> void:
	var line := Line2D.new()
	line.width = width
	line.default_color = color
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	line.points = PackedVector2Array([p1, p2])
	paths_layer.add_child(line)

# ---------------------------------------------------------------------
# Helper polygon
# ---------------------------------------------------------------------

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


func _on_button_back_pressed() -> void:
	RunSave.save_run()   # kembali ke menu: run tetap bisa dilanjutkan
	GameTransition.go(BattleConfig.MENU_SCENE)

	


func _on_button_inventory_pressed() -> void:
	var popup := InventoryPopup.new()
	add_child(popup)
	popup.setup(RunState.inventory) # Replace with function body.
