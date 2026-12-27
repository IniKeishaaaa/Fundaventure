class_name RunSave
extends RefCounted
## Simpan / lanjutkan run (1 slot: user://fundaventure_run.save).
## Yang disimpan = keadaan run saat terakhir di MAP (HP, deck, drawing tool, droplet, peta, progres).
## Disimpan dari tengah ruangan -> saat dilanjutkan pemain kembali ke map sebelum ruangan itu.
## Mulai run baru menimpa save lama (save lama tetap ada sampai run baru disimpan / selesai).

const DEFAULT_PATH := "user://fundaventure_run.save"
static var save_path := DEFAULT_PATH
static var _map_snapshot: Dictionary = {}   # diambil tiap kali map dibuka


## Dipanggil map saat dibuka: simpan keadaan run di memori (belum ke file).
static func capture_map_snapshot() -> void:
	if RunState.active:
		_map_snapshot = snapshot()


static func snapshot() -> Dictionary:
	var inv := RunState.inventory
	var deck: Array = []
	for c in inv.deck:
		deck.append({"id": c.id, "fundalized": c.fundalized, "remained": c.remained})
	var data := {
		"version": 1,
		"shapes": Array(RunState.shapes),
		"hp": RunState.hp, "max_hp": RunState.max_hp,
		"deck_packs": Array(RunState.deck_packs),
		"battles_won": RunState.battles_won, "rooms_entered": RunState.rooms_entered,
		"elite_defeated": RunState.elite_defeated,
		"mode": RunState.mode, "arcade_loop": RunState.arcade_loop,
		"pure_ink_earned": RunState.pure_ink_earned, "pure_ink_breakdown": RunState.pure_ink_breakdown.duplicate(),
		"deck": deck, "tool_order": inv.tool_order.duplicate(), "tool_stacks": inv.tool_stacks.duplicate(),
		"droplets": inv.droplets, "max_slots": inv.max_slots,
	}
	var map := RunState.map_state()
	if map != null:
		data["map"] = {"has_map": map.has_map, "nodes": map.map_nodes.duplicate(true), "edges": map.map_edges.duplicate(),
			"visited": map.visited.duplicate(), "current_id": map.current_id}
	return data


static func has_save() -> bool:
	return FileAccess.file_exists(save_path)


## Tulis keadaan run (keadaan map terakhir) ke file. Return true kalau berhasil.
static func save_run() -> bool:
	if not RunState.active:
		return false
	var data := _map_snapshot if not _map_snapshot.is_empty() else snapshot()
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(var_to_str(data))
	return true


static func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path) if save_path.begins_with("user://") else save_path)
	_map_snapshot = {}


## Baca save & pulihkan run. Return true kalau berhasil (lalu buka map).
static func load_run() -> bool:
	if not has_save():
		return false
	var f := FileAccess.open(save_path, FileAccess.READ)
	if f == null:
		return false
	var data = str_to_var(f.get_as_text())
	if not (data is Dictionary) or int(data.get("version", 0)) != 1:
		return false
	var shapes: Array = data.get("shapes", RunState.ALL_SHAPES)
	RunState.start_new_run(shapes, data.get("deck_packs", []), str(data.get("mode", "story")))
	RunState.arcade_loop = int(data.get("arcade_loop", 1))
	var inv := RunState.inventory
	inv.deck.clear()
	for c in data.get("deck", []):
		var t := CardDatabase.template(str(c.get("id", "")))
		if t == null:
			continue
		var card := t.make_instance()
		card.fundalized = bool(c.get("fundalized", false))
		card.remained = bool(c.get("remained", false))
		inv.deck.append(card)
	inv.tool_order.clear()
	for id in data.get("tool_order", []):
		if DrawingToolDB.get_tool(str(id)) != null:
			inv.tool_order.append(str(id))
	inv.tool_stacks = (data.get("tool_stacks", {}) as Dictionary).duplicate()
	inv.droplets = int(data.get("droplets", 0))
	inv.max_slots = int(data.get("max_slots", inv.max_slots))
	RunState.hp = int(data.get("hp", RunState.hp))
	RunState.max_hp = int(data.get("max_hp", RunState.max_hp))
	RunState.battles_won = int(data.get("battles_won", 0))
	RunState.elite_defeated = bool(data.get("elite_defeated", false))
	RunState.rooms_entered = int(data.get("rooms_entered", 0))
	RunState.pure_ink_earned = int(data.get("pure_ink_earned", 0))
	RunState.pure_ink_breakdown = (data.get("pure_ink_breakdown", {}) as Dictionary).duplicate()
	var map := RunState.map_state()
	var m: Dictionary = data.get("map", {})
	if map != null and not m.is_empty():
		map.has_map = bool(m.get("has_map", false))
		map.map_nodes = (m.get("nodes", []) as Array).duplicate(true)
		map.map_edges = (m.get("edges", []) as Array).duplicate()
		map.visited = (m.get("visited", []) as Array).duplicate()
		map.current_id = int(m.get("current_id", -1))
	inv.changed.emit()
	_map_snapshot = data
	return true
