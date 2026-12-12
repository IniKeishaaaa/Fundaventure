class_name StatusEffectExecutor
extends RefCounted
## Aturan perhitungan status effect (tanpa UI). Semua fungsi static.


# Awal turn: New Ink dikonsumsi jadi heal. Mengembalikan jumlah heal.
static func start_of_turn_heal(p: PlayerBattleData) -> int:
	var heal := p.stack("new_ink") * StatusManager.NEW_INK_HEAL
	if heal > 0:
		p.heal(heal)
		p.set_stack("new_ink", 0)
	return heal


# Akhir turn pemain: passive Counter (kartu Fundalized) + Piercing berkurang.
static func end_of_turn(p: PlayerBattleData) -> void:
	if p.passive_counter_turn > 0 and p.block > 0:
		p.add_stack("counter", p.passive_counter_turn)
	p.set_stack("piercing", maxi(0, p.stack("piercing") - StatusManager.PIERCING_DECAY))


# Inked pada musuh: dmg musuh -5% per stack.
static func enemy_attack_damage(e: EnemyInstance) -> int:
	return maxi(0, roundi(e.attack * (1.0 - StatusManager.INKED_PERCENT * e.stack("inked"))))


# Fortified Shield: dmg yang diterima berkurang (dipanggil hanya kalau player punya shield).
static func reduce_by_fortified(dmg: int, p: PlayerBattleData) -> int:
	return maxi(0, dmg - StatusManager.FORTIFIED_REDUCE * p.stack("fortified"))


# Counter Atk: dmg musuh yang dikembalikan.
static func counter_reflect(raw_dmg: int, p: PlayerBattleData) -> int:
	return roundi(raw_dmg * StatusManager.COUNTER_PERCENT * p.stack("counter"))


# Inked pada player: dmg yang diberikan -5% per stack.
static func outgoing_damage_mult(p: PlayerBattleData) -> float:
	return 1.0 - StatusManager.INKED_PERCENT * p.stack("inked")


# Dried Ink pada player: shield yang didapat -5% per stack.
static func shield_gain_mult(p: PlayerBattleData) -> float:
	return 1.0 - StatusManager.DRIED_PERCENT * p.stack("dried")
