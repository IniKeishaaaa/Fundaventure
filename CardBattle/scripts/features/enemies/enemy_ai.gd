class_name EnemyAI
extends RefCounted
## Memilih & menjalankan aksi musuh. Aturan pemilihan mengikuti EnemyAIProfile milik monster
## (data/enemies/ai/*.tres), aksi diambil dari EnemyData.actions.
##
## plan()    dipanggil di awal giliran pemain -> hasilnya ditampilkan sebagai intent di atas musuh.
## execute() dipanggil di giliran musuh untuk tiap aksi yang sudah direncanakan.


static func plan(enemy: EnemyInstance, bm: BattleManager) -> Array[EnemyAction]:
	# Boss berbagian: tubuh yang merencanakan semua aksi (lihat _plan_boss). Alat memakai rencana itu.
	if enemy.is_part() and enemy.body.tuning != null:
		return enemy.planned
	if enemy.tuning != null and not enemy.parts.is_empty():
		return _plan_boss(enemy, bm)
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

	# Boss berbagian: peluang memulihkan alat yang hancur (angka di BossTuning)
	var t := enemy.tuning
	if t != null and t.revive_enabled and enemy.parts.size() > 0 and not enemy.dead_parts().is_empty():
		var rv := t.revive_action()
		if not enemy.cooldowns.has(rv) and next_turn >= rv.min_turn and randf() < t.revive_chance:
			chosen.append(rv)
			if rv.cooldown > 0:
				enemy.cooldowns[rv] = rv.cooldown + 1
			count = maxi(0, count - 1)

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


## Boss berbagian (Voura): maks `actions_per_turn` aksi per turn untuk tubuh + semua alat.
## Urutan: Mengamuk (kalau semua alat hancur) -> heal / revive (hanya kalau masih ada sisa slot di atas
## jatah serangan minimal) -> maks `max_support_per_turn` aksi pendukung -> sisanya SERANGAN.
## - Selama Sabit ada: pendukung = buff Kuas (kadang). Sabit hancur: debuff Buku atau shield.
## - Shield tidak boleh dipakai 2 turn berturut-turut (`shield_rest_turns`).
## - Penyerang diundi: Sabit paling sering, lalu tubuh, lalu alat lain (semua alat punya serangan).
## Aksi disimpan di `planned` milik pelakunya (tubuh atau alat), jadi intent tampil di atas pelakunya.
static func _plan_boss(body: EnemyInstance, bm: BattleManager) -> Array[EnemyAction]:
	var t := body.tuning
	var turn := body.turns_taken + 1
	var members: Array[EnemyInstance] = [body]
	members.append_array(body.parts)
	for m in members:
		for a in m.cooldowns.keys():
			m.cooldowns[a] = int(m.cooldowns[a]) - 1
			if int(m.cooldowns[a]) <= 0:
				m.cooldowns.erase(a)
		m.planned.clear()
	var slots := t.rage_actions_per_turn if body.raging else t.actions_per_turn
	var min_attacks := mini(slots, t.rage_min_attacks if body.raging else t.min_attacks_per_turn)
	# Semua alat hancur & belum pernah Mengamuk -> Mengamuk dulu (heal + shield + semua alat pulih)
	if t.rage_enabled and not body.raging and body.alive_parts().is_empty() and not body.parts.is_empty():
		_assign(body, t.rage_action())
		slots -= 1
		min_attacks = mini(min_attacks, slots)

	var heal := t.heal_action()
	if slots > min_attacks and not body.cooldowns.has(heal) and turn >= heal.min_turn and randf() < t.heal_chance(body.hp_ratio()):
		_assign(body, heal)
		slots -= 1
	var rage_pending := t.rage_enabled and not body.raging
	if slots > min_attacks and t.revive_enabled and not body.dead_parts().is_empty() and not (rage_pending and body.alive_parts().is_empty()):
		var rv := t.revive_action()
		if not body.cooldowns.has(rv) and turn >= rv.min_turn and randf() < t.revive_chance_now(body.dead_parts().size(), body.parts.size()):
			_assign(body, rv)
			slots -= 1

	# Aksi pendukung (paling banyak max_support_per_turn, tidak memakan jatah serangan)
	var offensive := _part_with_role(body, "attack") != null
	var support := 0
	while slots > min_attacks and support < t.max_support_per_turn:
		var done := false
		if offensive:
			done = randf() < 0.5 and _boss_special(_part_with_role(body, "buff"), bm, turn, false)
		elif randf() < 0.75:
			var can_shield := turn - int(body.get_meta("last_shield_turn", -99)) > t.shield_rest_turns
			if randf() < 0.55 or not can_shield:
				done = _boss_special(_part_with_role(body, "debuff"), bm, turn, true)
			if not done and can_shield:
				var guard := _part_with_role(body, "defense")
				done = guard != null and _boss_pick(guard, _available(guard, bm, EnemyAction.Kind.DEFENSIVE, turn, guard.planned))
				if not done:
					done = _boss_pick(body, _available(body, bm, EnemyAction.Kind.DEFENSIVE, turn, body.planned))
				if done:
					body.set_meta("last_shield_turn", turn)
		if not done:
			break
		support += 1
		slots -= 1

	# Sisanya serangan
	var tries := 0
	while slots > 0 and tries < slots * 4:
		tries += 1
		if _boss_attack(body, _pick_attacker(body), bm, turn):
			slots -= 1
	return body.planned


## Siapa yang menyerang: Sabit (attack_part_share), sisanya tubuh (2x) atau alat lain yang masih hidup.
static func _pick_attacker(body: EnemyInstance) -> EnemyInstance:
	var scythe := _part_with_role(body, "attack")
	if scythe != null and randf() < body.tuning.attack_part_share:
		return scythe
	var pool: Array[EnemyInstance] = [body, body]
	for p in body.alive_parts():
		if p != scythe:
			pool.append(p)
	return pool[randi() % pool.size()]


static func _part_with_role(body: EnemyInstance, role: String) -> EnemyInstance:
	for p in body.alive_parts():
		if p.data.part_role == role:
			return p
	return null


static func _assign(who: EnemyInstance, a: EnemyAction) -> void:
	who.planned.append(a)
	if a.cooldown > 0:
		who.cooldowns[a] = a.cooldown + 1


static func _boss_pick(who: EnemyInstance, list: Array[EnemyAction]) -> bool:
	var a := _weighted(list)
	if a == null:
		return false
	_assign(who, a)
	return true


static func _boss_attack(body: EnemyInstance, who: EnemyInstance, bm: BattleManager, turn: int) -> bool:
	if who == null:
		who = body
	var profile: EnemyAIProfile = who.data.ai if who.data.ai != null else EnemyAIProfile.new()
	var a := _pick_attack(who, bm, profile, turn, who.planned)
	if a == null and who != body:
		return _boss_attack(body, body, bm, turn)
	if a == null:
		return false
	_assign(who, a)
	return true


## Aksi spesial alat: debuff ke pemain (to_player = true) atau buff ke boss.
static func _boss_special(part: EnemyInstance, bm: BattleManager, turn: int, to_player: bool) -> bool:
	if part == null:
		return false
	var list: Array[EnemyAction] = []
	for a in _available(part, bm, EnemyAction.Kind.SPECIAL, turn, part.planned):
		if (a.target == EnemyAction.Target.PLAYER) == to_player:
			list.append(a)
	return _boss_pick(part, list)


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
		if a.revive_part and enemy.dead_parts().is_empty():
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


## Damage satu pukulan (sudah termasuk +Piercing / -Inked milik musuh, flat).
static func attack_damage(enemy: EnemyInstance, a: EnemyAction) -> int:
	var raw := enemy.attack * a.atk_mult
	if a.bonus_status != "":
		raw += a.bonus_per_stack * enemy.stack(a.bonus_status)
	raw *= RunState.config().damage_scale(enemy.data.category) * enemy.damage_mult
	return maxi(0, roundi(raw) + StatusEffectExecutor.outgoing_flat(enemy))


## Shield musuh ikut skala HP kategorinya (run_config.tres).
static func scaled_shield(enemy: EnemyInstance, amount: int) -> int:
	return maxi(0, roundi(amount * RunState.config().hp_scale(enemy.data.category) * enemy.shield_mult))


## Teks intent singkat untuk UI, contoh "Serang 20", "Serang 12x3", "Perisai 65", "Buff", "Debuff".
static func intent_text(enemy: EnemyInstance, a: EnemyAction) -> String:
	var parts: Array[String] = []
	if a.is_attack():
		var d := attack_damage(enemy, a)
		parts.append("Serang %d" % d if a.hits <= 1 else "Serang %dx%d" % [d, a.hits])
	if a.shield > 0 or a.self_shield > 0:
		var all := a.shield_target == EnemyAction.Target.ALL_ALLIES
		parts.append(("Perisai %d (semua)" if all else "Perisai %d") % scaled_shield(enemy, a.shield + a.self_shield))
	if a.status != "":
		var sname: String = StatusManager.STATUS_NAMES.get(a.status, a.status)
		var who := ""
		match a.target:
			EnemyAction.Target.PLAYER: who = "ke Nira"
			EnemyAction.Target.SELF: who = "ke diri sendiri"
			EnemyAction.Target.ALL_ALLIES: who = "ke semua"
			EnemyAction.Target.BOSS_BODY: who = "ke %s" % (enemy.body.display_name if enemy.is_part() else enemy.display_name)
		parts.append("%s %d %s" % [sname, a.stacks, who] if a.status != "painted" else "%s %s" % [sname, who])
	if a.is_summon():
		parts.append("Panggil bantuan")
	if a.revive_part:
		parts.append("Pulihkan alat")
	if a.heal_percent > 0.0:
		parts.append("Pulih %d HP" % roundi(enemy.max_hp * a.heal_percent))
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
		if a.shield_target == EnemyAction.Target.ALL_ALLIES:
			for ally in bm.alive_enemies():
				bm.gain_shield(ally, scaled_shield(enemy, a.shield))
		else:
			bm.gain_shield(enemy, scaled_shield(enemy, a.shield))
	if a.boss_rage:
		bm.boss_rage(enemy)
	if a.revive_part:
		var n := 1
		if enemy.raging and enemy.tuning != null:
			n = enemy.tuning.rage_revive_count   # fase 2: pulihkan 2 alat sekaligus
		for i in n:
			if bm.revive_part(enemy, a.revive_hp_percent) == null:
				break
	if a.heal_percent > 0.0:
		var healed := enemy.heal(roundi(enemy.max_hp * a.heal_percent))
		if healed > 0:
			bm.request_presentation("heal", enemy, healed)
	if a.status != "" and a.stacks > 0:
		match a.target:
			EnemyAction.Target.PLAYER:
				bm.add_status(p, a.status, a.stacks)
			EnemyAction.Target.SELF:
				bm.add_status(enemy, a.status, a.stacks)
			EnemyAction.Target.ALL_ALLIES:
				for ally in bm.alive_enemies():
					bm.add_status(ally, a.status, a.stacks)
			EnemyAction.Target.BOSS_BODY:
				var who: EnemyInstance = enemy.body if enemy.is_part() and enemy.body.is_alive() else enemy
				bm.add_status(who, a.status, a.stacks)
	if a.is_summon():
		for i in a.summon_count:
			if bm.alive_enemies().size() >= a.max_allies:
				break
			bm.add_enemy(a.summon)
	bm.check_end()
