class_name EncounterBuilder
extends RefCounted
## Menentukan musuh yang muncul di satu battle room berdasarkan RoomConfig.
## GDD: normal room 1-2 musuh normal; elite room 1 elite + 1 normal (kadang +1 normal); boss room boss saja.


static func build(room: RoomConfig) -> Array[EnemyData]:
	var list: Array[EnemyData] = []
	_add_random(list, EnemyData.Category.BOSS, room.boss_count)
	_add_random(list, EnemyData.Category.ELITE, room.elite_count)
	var normals := randi_range(room.normal_min, maxi(room.normal_min, room.normal_max))
	if randf() < room.extra_normal_chance:
		normals += 1
	_add_random(list, EnemyData.Category.NORMAL, normals)
	if list.is_empty():
		_add_random(list, EnemyData.Category.NORMAL, 1)   # cadangan: room tanpa musuh tidak valid
	return list


static func _add_random(list: Array[EnemyData], category: EnemyData.Category, count: int) -> void:
	var pool := EnemyDatabase.by_category(category)
	if pool.is_empty():
		return
	for i in count:
		list.append(pool[randi() % pool.size()])
