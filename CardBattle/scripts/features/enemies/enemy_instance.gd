class_name EnemyInstance
extends RefCounted
## Data satu musuh di battle. Dibuat dari GameAssets.enemy_list.

var index := 0
var enemy_name := ""
var hp := 60
var max_hp := 60
var attack := 8
var status := StatusManager.new_enemy_status()


static func from_index(i: int) -> EnemyInstance:
	var inst := EnemyInstance.new()
	inst.index = clampi(i, 0, GameAssets.enemy_list.size() - 1)
	var data: Dictionary = GameAssets.enemy_list[inst.index]
	inst.enemy_name = data["name"]
	inst.max_hp = data["hp"]
	inst.hp = inst.max_hp
	inst.attack = data["attack"]
	return inst


func stack(key: String) -> int:
	return int(status.get(key, 0))


func add_stack(key: String, n: int) -> void:
	status[key] = stack(key) + n


func set_stack(key: String, n: int) -> void:
	status[key] = n
