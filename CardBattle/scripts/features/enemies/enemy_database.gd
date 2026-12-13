class_name EnemyDatabase
extends RefCounted
## Membaca semua monster dari res://data/enemies/*.tres.

const ENEMY_DIR := "res://data/enemies/"

static var _cache: Dictionary = {}   # id -> EnemyData


static func _load_all() -> void:
	if not _cache.is_empty():
		return
	for file in ResourceLoader.list_directory(ENEMY_DIR):
		if not file.ends_with(".tres"):
			continue
		var e := load(ENEMY_DIR + file) as EnemyData
		if e == null or e.id == "":
			continue
		_cache[e.id] = e


static func get_enemy(id: String) -> EnemyData:
	_load_all()
	return _cache.get(id)


static func by_category(category: EnemyData.Category, spawnable_only := true) -> Array[EnemyData]:
	_load_all()
	var list: Array[EnemyData] = []
	var ids := _cache.keys()
	ids.sort()
	for id in ids:
		var e: EnemyData = _cache[id]
		if e.category == category and (e.spawn_in_rooms or not spawnable_only):
			list.append(e)
	return list
