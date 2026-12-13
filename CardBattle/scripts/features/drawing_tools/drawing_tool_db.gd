class_name DrawingToolDB
extends RefCounted
## Membaca semua drawing tool dari res://data/drawing_tools/*.tres.

const TOOL_DIR := "res://data/drawing_tools/"

static var _cache: Dictionary = {}   # id -> DrawingToolData


static func _load_all() -> void:
	if not _cache.is_empty():
		return
	for file in ResourceLoader.list_directory(TOOL_DIR):
		if not file.ends_with(".tres"):
			continue
		var t := load(TOOL_DIR + file) as DrawingToolData
		if t == null or t.id == "":
			push_warning("DrawingToolDB: %s bukan DrawingToolData yang valid" % file)
			continue
		_cache[t.id] = t


static func get_tool(id: String) -> DrawingToolData:
	_load_all()
	return _cache.get(id)


static func display_name(id: String) -> String:
	var t := get_tool(id)
	return t.display_name if t != null else id


static func all_tools() -> Array[DrawingToolData]:
	_load_all()
	var list: Array[DrawingToolData] = []
	var ids := _cache.keys()
	ids.sort()
	for id in ids:
		list.append(_cache[id])
	return list


## Tool yang ikut undian biasa (bukan versi evolve) dan cocok dengan pola gambar run ini.
static func lootable(selected_shapes: Array) -> Array[DrawingToolData]:
	var list: Array[DrawingToolData] = []
	for t in all_tools():
		if not t.is_evolved and t.matches_shapes(selected_shapes):
			list.append(t)
	return list
