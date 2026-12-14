class_name EnemyInstance
extends Combatant
## Satu musuh yang hidup di battle, dibuat dari EnemyData.

var data: EnemyData
var attack := 0
var planned: Array[EnemyAction] = []    # intent: aksi yang akan dipakai di turn musuh berikutnya
var cooldowns: Dictionary = {}          # EnemyAction -> sisa turn
var turns_taken := 0
var slot := 0                           # posisi di arena (untuk UI)


static func create(p_data: EnemyData) -> EnemyInstance:
	var e := EnemyInstance.new()
	e.data = p_data
	e.display_name = p_data.display_name
	e.max_hp = maxi(1, roundi(p_data.max_hp * RunState.config().hp_scale(p_data.category)))
	e.hp = e.max_hp
	e.attack = p_data.attack
	return e


func category() -> EnemyData.Category:
	return data.category
