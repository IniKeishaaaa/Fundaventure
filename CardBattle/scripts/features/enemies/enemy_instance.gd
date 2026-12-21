class_name EnemyInstance
extends Combatant
## Satu musuh yang hidup di battle, dibuat dari EnemyData.

var data: EnemyData
var attack := 0
var planned: Array[EnemyAction] = []    # intent: aksi yang akan dipakai di turn musuh berikutnya
var cooldowns: Dictionary = {}          # EnemyAction -> sisa turn
var turns_taken := 0
var slot := 0                           # posisi di arena (untuk UI)
var body: EnemyInstance                 # kalau ini bagian tubuh boss: tubuh utamanya
var parts: Array[EnemyInstance] = []    # kalau ini boss berbagian: daftar bagiannya
var raging := false                      # boss sudah Mengamuk (semua alat pernah hancur)
var tuning: BossTuning                  # setting boss (dipakai tubuh & semua bagiannya)
var damage_mult := 1.0
var shield_mult := 1.0


static func create(p_data: EnemyData) -> EnemyInstance:
	var e := EnemyInstance.new()
	e.data = p_data
	e.display_name = p_data.display_name
	e.max_hp = maxi(1, roundi(p_data.max_hp * RunState.config().hp_scale(p_data.category)))
	e.hp = e.max_hp
	e.attack = p_data.attack
	return e


## Monster + semua bagian tubuhnya (EnemyData.parts), sudah saling terhubung. Tubuh selalu pertama.
static func create_group(p_data: EnemyData) -> Array[EnemyInstance]:
	var list: Array[EnemyInstance] = []
	var main := create(p_data)
	list.append(main)
	var t := p_data.tuning
	if t != null:
		main._apply_tuning(t, t.body_hp_mult)
	for pd in p_data.parts:
		if pd == null:
			continue
		var part := create(pd)
		part.body = main
		if t != null:
			part._apply_tuning(t, t.part_hp_mult)
		main.parts.append(part)
		list.append(part)
	return list


func _apply_tuning(t: BossTuning, hp_mult: float) -> void:
	tuning = t
	max_hp = maxi(1, roundi(max_hp * hp_mult))
	hp = max_hp
	damage_mult = t.damage_mult
	shield_mult = t.shield_mult


## Pengali damage yang diterima tubuh boss selama masih ada bagian hidup.
## Boss dengan BossTuning: resisten bertahap (makin sedikit alat, makin lemah) dan hilang saat Raging.
func damage_taken_while_parts() -> float:
	if tuning != null:
		return tuning.damage_taken(alive_parts().size(), parts.size(), raging)
	return data.damage_taken_while_parts


func is_part() -> bool:
	return body != null


func alive_parts() -> Array[EnemyInstance]:
	var list: Array[EnemyInstance] = []
	for p in parts:
		if p.is_alive():
			list.append(p)
	return list


func dead_parts() -> Array[EnemyInstance]:
	var list: Array[EnemyInstance] = []
	for p in parts:
		if not p.is_alive():
			list.append(p)
	return list


func category() -> EnemyData.Category:
	return data.category
