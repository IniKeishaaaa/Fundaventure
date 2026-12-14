class_name Combatant
extends RefCounted
## Dasar pemain & musuh di battle: HP, shield (block), dan stack status.
## Aturan perhitungan status ada di StatusEffectExecutor, mutasi battle di BattleManager.

var display_name := ""
var hp := 1
var max_hp := 1
var block := 0
var status: Dictionary = StatusManager.new_status()
## Damage yang diterima dari tiap penyerang sejak Counter terakhir (Combatant -> int). Untuk Counter Atk.
var received_from: Dictionary = {}


func is_player() -> bool:
	return false


func is_alive() -> bool:
	return hp > 0


func stack(key: String) -> int:
	return int(status.get(key, 0))


func add_stack(key: String, n: int) -> void:
	status[key] = maxi(0, stack(key) + n)


func set_stack(key: String, n: int) -> void:
	status[key] = maxi(0, n)


func heal(n: int) -> int:
	var before := hp
	hp = mini(max_hp, hp + n)
	return hp - before


func hp_ratio() -> float:
	return float(hp) / float(maxi(1, max_hp))
