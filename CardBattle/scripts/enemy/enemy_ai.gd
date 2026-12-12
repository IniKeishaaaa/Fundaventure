class_name EnemyAI
extends RefCounted
## Menentukan aksi musuh di gilirannya. Sekarang hanya: skip (Painted) atau serang.
## Kalau nanti musuh punya banyak aksi / intent, tambahkan di sini.

const ACTION_ATTACK := "attack"
const ACTION_SKIP := "skip"


static func decide(enemy: EnemyInstance) -> Dictionary:
	# Painted: giliran musuh dilewati
	if enemy.stack("painted") > 0:
		return {"type": ACTION_SKIP}
	return {"type": ACTION_ATTACK, "damage": StatusEffectExecutor.enemy_attack_damage(enemy)}
