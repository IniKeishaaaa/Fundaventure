extends Node
## AUTOLOAD: Project > Project Settings > Globals (Autoload) > tambah script ini dengan nama "RunState".
##
## Menyimpan peta dungeon + progres selama SATU run, supaya saat pindah scene
## (map -> battle -> map) petanya tidak dibuat ulang.

const MAP_SCENE := "res://scenes/dungeon/map/dungeon_map.tscn"

# Tipe node (urutan sama dengan enum NodeType di map_node.gd) -> scene ruangan.
# SESUAIKAN path-nya dengan proyekmu. Kalau file belum ada, ruangan itu dilewati
# (ada warning di Output) supaya kamu tetap bisa tes peta.
# Battle dipisah jadi 3 scene (asset beda per tipe). Room lain punya scene & logika sendiri.
const BATTLE_ROOM := "res://scenes/dungeon/rooms/battle_room/normal_battle_room.tscn"
const ELIT_ROOM := "res://scenes/dungeon/rooms/elite_battle_room/elite_battle_room.tscn"
const EVENT_ROOM := "res://scenes/dungeon/rooms/event_room/event_room.tscn"
const SHOP_ROOM := "res://scenes/dungeon/rooms/shop_room/shop_room.tscn"
const TREASURE_ROOM := "res://scenes/dungeon/rooms/treasure_room/treasure_room.tscn"
const SAFE_ROOM := "res://scenes/dungeon/rooms/safe_room/safe_room.tscn"
const BOSS_ROOM := "res://scenes/dungeon/rooms/boss_room/boss_battle_room.tscn"

# Dipakai kalau scene untuk suatu tipe ruangan belum ada (supaya semua node tetap bisa dites).
# Isi "" kalau mau ruangan yang belum ada dilewati saja.
const FALLBACK_ROOM := BATTLE_ROOM

const ROOM_SCENES := {
	0: BATTLE_ROOM,   # BATTLE
	1: ELIT_ROOM,     # ELITE
	2: EVENT_ROOM,    # EVENT
	3: SHOP_ROOM,     # SHOP
	4: TREASURE_ROOM, # TREASURE
	5: SAFE_ROOM,     # REST / SAFE
	6: BOSS_ROOM,     # BOSS
}

const TYPE_START := 7 # NodeType.START di map_node.gd (ikon player, bukan ruangan)

var has_map: bool = false
var map_nodes: Array = []   # tiap elemen: {"step": int, "lane": int, "type": int, "pos": Vector2}; index = id node
var map_edges: Array = []   # tiap elemen: Vector2i(from_id, to_id)
var visited: Array = []     # id node yang sudah dimasuki (urut)
var current_id: int = -1    # posisi player sekarang (awalnya node START)

func new_run() -> void:
	has_map = false
	map_nodes.clear()
	map_edges.clear()
	visited.clear()
	current_id = -1

func set_map(nodes_data: Array, edges_data: Array) -> void:
	map_nodes = nodes_data
	map_edges = edges_data
	visited.clear()
	current_id = -1
	has_map = true

	# Node START = posisi awal player: langsung jadi posisi sekarang & dianggap sudah dilewati
	for id in range(map_nodes.size()):
		if map_nodes[id]["type"] == TYPE_START:
			current_id = id
			visited.append(id)
			break

## id node yang boleh diklik sekarang (langkah berikutnya dari posisi player)
func available_ids() -> Array:
	var result: Array = []
	if current_id == -1:
		return result
	for e in map_edges:
		if e.x == current_id:
			result.append(e.y)
	return result

## semua id node yang MASIH bisa dicapai dari posisi sekarang (langsung maupun lewat beberapa langkah).
## Node yang tidak ada di sini (dan belum dilewati) = jalur tidak dipilih / terlewat -> diberi lock icon.
func reachable_ids() -> Dictionary:
	var result: Dictionary = {}
	if current_id == -1:
		return result
	var stack: Array = [current_id]
	while not stack.is_empty():
		var id: int = stack.pop_back()
		for e in map_edges:
			if e.x == id and not result.has(e.y):
				result[e.y] = true
				stack.append(e.y)
	return result

## data node yang sedang dimasuki (berguna untuk scene ruangan, mis. tipe/tahap untuk tingkat kesulitan)
func current_node() -> Dictionary:
	if current_id < 0 or current_id >= map_nodes.size():
		return {}
	return map_nodes[current_id]

## Dipanggil peta saat node diklik. Return true kalau pindah ke scene ruangan,
## false kalau scene ruangannya belum ada (node tetap dianggap selesai).
func enter_node(id: int) -> bool:
	if id < 0 or id >= map_nodes.size():
		return false
	if map_nodes[id]["type"] == TYPE_START:
		return false

	current_id = id
	if not visited.has(id):
		visited.append(id)
	RunState.on_room_entered()   # + Pure Ink tiap masuk room

	var room_type: int = map_nodes[id]["type"]
	var path: String = ROOM_SCENES.get(room_type, "")
	if path == "" or not ResourceLoader.exists(path):
		if FALLBACK_ROOM != "" and ResourceLoader.exists(FALLBACK_ROOM):
			push_warning("RunState: scene ruangan tipe %d belum ada (%s) - pakai FALLBACK_ROOM." % [room_type, path])
			path = FALLBACK_ROOM
		else:
			push_warning("RunState: scene ruangan tipe %d belum ada (%s) - dilewati." % [room_type, path])
			return false

	get_tree().change_scene_to_file(path)
	return true

## Panggil dari scene ruangan kalau ruangan SELESAI (menang battle, selesai pilih event, dst).
func return_to_map() -> void:
	get_tree().change_scene_to_file(MAP_SCENE)

## Panggil kalau run berakhir (kalah, atau boss kalah). Peta direset; run berikutnya dapat peta baru.
func end_run(next_scene_path: String = "") -> void:
	new_run()
	if next_scene_path != "" and ResourceLoader.exists(next_scene_path):
		get_tree().change_scene_to_file(next_scene_path)
