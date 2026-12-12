class_name PlayerBattleData
extends RefCounted
## Data player selama satu battle (HP, block, ink, status).

var hp := BattleConfig.PLAYER_START_HP
var max_hp := BattleConfig.PLAYER_START_HP
var block := 0
var ink := BattleConfig.BASE_INK
var status := StatusManager.new_player_status()
var passive_counter_turn := 0   # kartu Fundalized: +1 Counter tiap turn kalau punya shield
var passive_counter_hit := 0    # kartu Fundalized: +1 Counter tiap kena hit


func stack(key: String) -> int:
	return int(status.get(key, 0))


func add_stack(key: String, n: int) -> void:
	status[key] = stack(key) + n


func set_stack(key: String, n: int) -> void:
	status[key] = n


func heal(n: int) -> void:
	hp = mini(max_hp, hp + n)
