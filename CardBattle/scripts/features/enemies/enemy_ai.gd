class_name EnemyAI
extends RefCounted
## Memilih & menjalankan aksi musuh. Aturan pemilihan mengikuti EnemyAIProfile milik monster
## (data/enemies/ai/*.tres), aksi diambil dari EnemyData.actions.
##
## plan()    dipanggil di awal giliran pemain -> hasilnya ditampilkan sebagai intent di atas musuh.
## execute() dipanggil di giliran musuh untuk tiap aksi yang sudah direncanakan.


static func plan(enemy: EnemyInstance, bm: BattleManager) -> Array[EnemyAction]:
	var chosen: Array[EnemyAction] = []
	var profile: EnemyAIProfile = enemy.data.ai if enemy.data.ai != null else EnemyAIProfile.new()
	var next_turn := enemy.turns_taken + 1

	# Cooldown berkurang 1 tiap musuh merencanakan turn baru
	for a in enemy.cooldowns.keys():
		enemy.cooldowns[a] = int(enemy.cooldowns[a]) - 1
		if int(enemy.cooldowns[a]) <= 0:
			enemy.cooldowns.erase(a)

	var count := profile.min_actions
	while count < profile.max_actions and randf() < profile.extra_action_chance:
		count += 1

	var def_used := 0
	var special_used := 0
	for i in count:
		var pick: EnemyAction = null
		var defensives := _available(enemy, bm, EnemyAction.Kind.DEFENSIVE, next_turn, chosen)
		var specials := _available(enemy, bm, EnemyAction.Kind.SPECIAL, next_turn, chosen)
		if not defensives.is_empty() and def_used < profile.max_defensive_per_turn \
				and enemy.hp_ratio() <= profile.defensive_hp_threshold and randf() < profile.defensive_chance:
			pick = _weighted(defensives)
			def_used += 1
		elif not specials.is_empty() and special_used < profile.max_special_per_turn \
				and randf() < profile.special_chance:
			pick = _weighted(specials)
			special_used += 1
		if pick == null:
			pick = _pick_attack(enemy, bm, profile, next_turn, chosen)
		if pick == null:
			continue
		chosen.append(pick)
		if pick.cooldown > 0:
			enemy.cooldowns[pick] = pick.cooldown + 1
	return chosen


## Aksi yang boleh dipakai: tidak cooldown, sudah lewat min_turn, summon belum penuh.
static func _available(enemy: EnemyInstance, bm: BattleManager, kind: EnemyAction.Kind, turn: int, already: Array[EnemyAction]) -> Array[EnemyAction]:
	var list: Array[EnemyAction] = []
	for a in enemy.data.actions_of(kind):
		if enemy.cooldowns.has(a) or turn < a.min_turn:
			continue
		if a.cooldown > 0 and already.has(a):
			continue
		if a.is_summon() and bm.alive_enemies().size() >= a.max_allies:
			continue
		list.append(a)
	return list


## Serangan dipilih per tier. Bobot tier bergeser dari `tier_weights_full_hp` (HP pemain penuh)
## ke `tier_weights_low_hp` (HP pemain hampir habis).
static func _pick_attack(enemy: EnemyInstance, bm: BattleManager, profile: EnemyAIProfile, turn: int, already: Array[EnemyAction]) -> EnemyAction:
	var attacks := _available(enemy, bm, EnemyAction.Kind.OFFENSIVE, turn, already)
	if attacks.is_empty():
		return null
	var by_tier := {}
	for a in attacks:
		if not by_tier.has(a.tier):
			by_tier[a.tier] = []
		by_tier[a.tier].append(a)
	var hp_ratio := bm.player.hp_ratio()
	var total := 0.0
	var tier_w := {}
	for t in by_tier:
		var full := float(profile.tier_weights_full_hp[t]) if t < profile.tier_weights_full_hp.size() else 1.0
		var low := float(profile.tier_weights_low_hp[t]) if t < profile.tier_weights_low_hp.size() else 1.0
		var w := maxf(0.0, lerpf(low, full, hp_ratio))
		tier_w[t] = w
		total += w
	var chosen_tier: int = by_tier.keys()[0]
	if total > 0.0:
		var roll := randf() * total
		for t in tier_w:
			roll -= tier_w[t]
			if roll <= 0.0:
				chosen_tier = t
				break
	var bucket: Array[EnemyAction] = []
	bucket.assign(by_tier[chosen_tier])
	return _weighted(bucket)


static func _weighted(list: Array[EnemyAction]) -> EnemyAction:
	if list.is_empty():
		return null
	var total := 0
	for a in list:
		total += maxi(0, a.weight)
	if total <= 0:
		return list[randi() % list.size()]
	var roll := randi() % total
	for a in list:
		roll -= maxi(0, a.weight)
		if roll < 0:
			return a
	return list[0]


## Damage satu pukulan (sudah termasuk Inked milik musuh).
static func attack_damage(enemy: EnemyInstance, a: EnemyAction) -> int:
	var raw := enemy.attack * a.atk_mult
	if a.bonus_status != "":
		raw += a.bonus_per_stack * enemy.stack(a.bonus_status)
	raw *= RunState.config().damage_scale(enemy.data.category)
	return maxi(0, roundi(raw * StatusEffectExecutor.outgoing_damage_mult(enemy)))


## Shield musuh ikut skala HP kategorinya (run_config.tres).
static func scaled_shield(enemy: EnemyInstance, amount: int) -> int:
	return maxi(0, roundi(amount * RunState.config().hp_scale(enemy.data.category)))


## Teks intent singkat untuk UI, contoh "Serang 20", "Serang 12x3", "Perisai 65", "Buff", "Debuff".
static func intent_text(enemy: EnemyInstance, a: EnemyAction) -> String:
	var parts: Array[String] = []
	if a.is_attack():
		var d := attack_damage(enemy, a)
		parts.append("Serang %d" % d if a.hits <= 1 else "Serang %dx%d" % [d, a.hits])
	if a.shield > 0 or a.self_shield > 0:
		parts.append("Perisai %d" % scaled_shield(enemy, a.shield + a.self_shield))
	if a.status != "":
		parts.append("Debuff" if a.target == EnemyAction.Target.PLAYER else "Buff")
	if a.is_summon():
		parts.append("Panggil bantuan")
	return " + ".join(parts) if not parts.is_empty() else a.display_name


## Jalankan satu aksi musuh.
static func execute(enemy: EnemyInstance, a: EnemyAction, bm: BattleManager) -> void:
	if bm.game_over or not enemy.is_alive():
		return
	var p := bm.player
	if a.is_attack():
		for i in a.hits:
			if bm.game_over or not p.is_alive():
				break
			bm.deal_damage(enemy, p, attack_damage(enemy, a))
		if a.self_shield > 0:
			bm.gain_shield(enemy, scaled_shield(enemy, a.self_shield))
	if a.shield > 0:
		bm.gain_shield(enemy, scaled_shield(enemy, a.shield))
	if a.status != "" and a.stacks > 0:
		match a.target:
			EnemyAction.Target.PLAYER:
				bm.add_status(p, a.status, a.stacks)
			EnemyAction.Target.SELF:
				bm.add_status(enemy, a.status, a.stacks)
			EnemyAction.Target.ALL_ALLIES:
				for ally in bm.alive_enemies():
					bm.add_status(ally, a.status, a.stacks)
	if a.is_summon():
		for i in a.summon_count:
			if bm.alive_enemies().size() >= a.max_allies:
				break
			bm.add_enemy(a.summon)
	bm.check_end()
