class_name CardEffectExecutor
extends RefCounted
## Menjalankan efek kartu setelah digambar (GDD "Drawing effect").
## Daftar kunci efek (dmg, shield, draw, dll) ada di card_database.gd.
## apply() adalah coroutine karena beberapa kartu menunggu pemain memilih kartu.

var bm: BattleManager
var tools: DrawingToolManager


func _init(p_bm: BattleManager, p_tools: DrawingToolManager) -> void:
	bm = p_bm
	tools = p_tools


## score = akurasi gambar 0.0 - 1.0. Efek kartu dikali persen tier akurasi:
## ofensif/defensif/debuff mengikuti persen tier, kartu buff tidak berubah tapi MISS kalau akurasi < BUFF_MISS_BELOW.
## boost = pengali dari tool gambar (Compass/Ruler). target = musuh untuk kartu single-target.
## Mengembalikan "MISS" kalau buff gagal, selain itu "".
func apply(card: CardData, score: float, boost: int = 1, target: EnemyInstance = null) -> String:
	var mult := DrawingRules.effect_multiplier(score)
	var fx: Dictionary = card.fx
	var is_buff := card.type == CardData.Type.BUFF
	if is_buff and DrawingRules.buff_misses(score):
		bm.request_presentation("text", bm.player, "MISS")
		return "MISS"
	var eff_scale := (1.0 if is_buff else mult) * boost
	if target == null or not target.is_alive():
		target = bm.current_target()

	# 1. Buang kartu dari tangan (Coret Brutal, Dinding Kurban)
	var discarded := 0
	if fx.has("discard"):
		discarded = await bm.discard_from_hand(int(fx["discard"]))

	if fx.has("ink_per_discard") and discarded > 0:
		# Kurban kartu: tiap kartu yang dibuang = Ink point
		var gain := discarded * int(fx["ink_per_discard"])
		bm.player.ink += gain
		bm.request_presentation("text", bm.player, "+%d Ink" % gain)
	_apply_damage(card, fx, eff_scale, discarded, target)
	_apply_shield(card, fx, eff_scale, discarded)
	_apply_buffs(fx, boost)
	_apply_debuffs(card, fx, eff_scale, target)
	_apply_special(fx, target)
	_apply_debuff_combo(card, fx, eff_scale, target)
	await _apply_draw(fx)
	await _apply_zero_cost_pick(fx)
	bm.check_end()
	return ""


func _targets(card: CardData, target: EnemyInstance) -> Array[EnemyInstance]:
	if card.hits_all_enemies():
		return bm.alive_enemies()
	var list: Array[EnemyInstance] = []
	if target != null:
		list.append(target)
	return list


# 2. Damage ke musuh. Tiap pukulan: +1 per Piercing, -1 per Inked (flat)
func _apply_damage(card: CardData, fx: Dictionary, eff_scale: float, discarded: int, target: EnemyInstance) -> void:
	var deals_dmg := false
	for k in fx:
		if str(k).begins_with("dmg"):
			deals_dmg = true
	if not deals_dmg:
		return
	var p := bm.player
	var pierce_stacks := p.stack("piercing")   # dihitung sekali sebelum stack terpakai
	var buff_stacks := 0
	for bk in StatusManager.BUFF_KEYS:
		buff_stacks += p.stack(bk)
	var full_pierce: bool = fx.get("full_pierce", false)   # kartu khusus: tembus shield penuh
	var counter_stacks := p.stack("counter")
	var total_taken := 0
	var enemies_hit := 0
	var hits := maxi(1, int(fx.get("hits", 1)))
	for e in _targets(card, target):
		var d := int(fx.get("dmg", 0))
		d += int(fx.get("held_dmg", 0)) * card.held_turns
		d += int(fx.get("dmg_per_shield_card", 0)) * bm.deck.count_in_hand(CardData.Type.DEFENSIVE)
		d += int(fx.get("dmg_per_piercing", 0)) * pierce_stacks
		d += int(fx.get("dmg_per_buff_stack", 0)) * buff_stacks                  # + per total stack buff (tidak habis)
		d += int(fx.get("dmg_piercing_sq", 0)) * pierce_stacks * pierce_stacks   # finisher: Piercing x Piercing
		d += roundi(float(fx.get("dmg_from_shield", 0.0)) * p.block)             # damage sebesar shield
		d += int(fx.get("dmg_per_inked", 0)) * e.stack("inked")
		d += int(fx.get("dmg_per_dried", 0)) * e.stack("dried")
		d += int(fx.get("dmg_per_counter", 0)) * counter_stacks                  # Ledakan Balas
		d += int(fx.get("dmg_per_fortified", 0)) * p.stack("fortified")          # Hantaman Benteng
		d += int(fx.get("dmg_per_debuff", 0)) * StatusEffectExecutor.debuff_stacks(e)   # per stack debuff musuh
		if fx.has("dmg_mult_below_half") and e.hp * 2 < e.max_hp:
			d = roundi(d * float(fx["dmg_mult_below_half"]))                     # bonus ke musuh HP < 50%
		if fx.has("dmg") and fx.has("discard_bonus"):
			d += int(fx["discard_bonus"]) * discarded
		d = maxi(0, roundi(d * eff_scale))
		if d > 0:
			d += tools.bonus_attack_damage()   # Pencil / Pen
			d = maxi(0, d + StatusEffectExecutor.outgoing_flat(p))   # +Piercing, -Inked tiap pukulan
		if d > 0:
			enemies_hit += 1
		for h in hits:
			total_taken += bm.deal_damage(p, e, d, true, full_pierce)
	if fx.get("consume_all_piercing", false):
		p.set_stack("piercing", 0)
	if fx.get("consume_counter", false) and counter_stacks > 0:
		p.set_stack("counter", 0)
	if fx.has("lifesteal") and total_taken > 0:
		# Pulih HP sebesar persen damage yang benar-benar masuk ke HP musuh
		var healed := p.heal(roundi(total_taken * float(fx["lifesteal"])))
		if healed > 0:
			bm.request_presentation("heal", p, healed)
	if fx.has("shield_per_enemy") and enemies_hit > 0:
		bm.gain_shield(p, int(fx["shield_per_enemy"]) * enemies_hit)


# 3. Shield. Dried Ink pada player: shield -5% per stack (dihitung di BattleManager.gain_shield)
func _apply_shield(card: CardData, fx: Dictionary, eff_scale: float, discarded: int) -> void:
	if not (fx.has("shield") or fx.has("held_shield") or fx.has("shield_per_offensive_card") or fx.has("shield_per_fortified") \
			or fx.has("shield_per_piercing")):
		return
	var p := bm.player
	var sh := int(fx.get("shield", 0))
	sh += int(fx.get("held_shield", 0)) * card.held_turns
	sh += int(fx.get("shield_per_offensive_card", 0)) * bm.deck.count_in_hand(CardData.Type.OFFENSIVE)
	sh += int(fx.get("shield_per_fortified", 0)) * p.stack("fortified")
	sh += int(fx.get("shield_per_piercing", 0)) * p.stack("piercing")   # survival deck Piercing
	if not fx.has("dmg") and fx.has("discard_bonus"):
		sh += int(fx["discard_bonus"]) * discarded
	bm.gain_shield(p, roundi(sh * eff_scale))


# 4. Stack status (buff) ke player
func _apply_buffs(fx: Dictionary, boost: int) -> void:
	var p := bm.player
	for key in StatusManager.BUFF_KEYS:
		if not fx.has(key):
			continue
		var n := int(fx[key]) * boost
		if key == "fortified" and p.block > 0:
			n += int(fx.get("fortified_if_shield", 0))
		if key == "new_ink" and p.hp * 2 < p.max_hp:
			n += int(fx.get("new_ink_low_hp", 0))
		if n > 0:
			n += tools.stack_bonus(key)   # drawing tool Layering Brush
		bm.add_status(p, key, n)


# 5. Stack debuff ke musuh (dikali persen akurasi, minimal 1)
func _apply_debuffs(card: CardData, fx: Dictionary, eff_scale: float, target: EnemyInstance) -> void:
	for key in ["inked", "dried", "vulnerable"]:
		if fx.has(key):
			var n := maxi(1, roundi(int(fx[key]) * eff_scale))
			for e in _targets(card, target):
				bm.add_status(e, key, n)


# 5b. Kombo debuff: gandakan debuff, lalu ledakkan (buang debuff -> damage)
func _apply_debuff_combo(card: CardData, fx: Dictionary, eff_scale: float, target: EnemyInstance) -> void:
	if fx.get("double_debuffs", false):
		for e in _targets(card, target):
			for k in StatusEffectExecutor.DETONATE_KEYS:
				if e.stack(k) > 0:
					bm.add_status(e, k, e.stack(k))
	if fx.has("detonate"):
		# Ledakkan: semua stack Inked / Dried / Rentan di musuh dibuang, tiap stack = N damage (tembus shield)
		var per := float(fx["detonate"]) * maxf(eff_scale, 0.5)
		for e in _targets(card, target):
			var n := StatusEffectExecutor.debuff_stacks(e)
			if n <= 0:
				continue
			for k in StatusEffectExecutor.DETONATE_KEYS:
				e.set_stack(k, 0)
			bm.request_presentation("detonate", e, n)
			bm.deal_damage(bm.player, e, roundi(per * n), false, true)


# 6. Efek khusus
func _apply_special(fx: Dictionary, target: EnemyInstance) -> void:
	var p := bm.player
	if fx.has("burst_buffs"):
		# Kumpulkan semua stack buff jadi damage, lalu semua buff dihapus
		var stacks := 0
		for key in StatusManager.BUFF_KEYS:
			stacks += p.stack(key)
			p.set_stack(key, 0)
		if stacks > 0 and target != null:
			bm.deal_damage(p, target, stacks * int(fx["burst_buffs"]))
	if fx.has("counter_release") and target != null and target.is_alive():
		# Lepas Counter sekarang: damage per stack, semua Counter habis
		var c := p.stack("counter")
		if c > 0:
			p.set_stack("counter", 0)
			bm.request_presentation("text", p, "Lepas Counter!")
			bm.deal_damage(p, target, c * int(fx["counter_release"]))
	if fx.has("double_counter"):
		p.set_stack("counter", p.stack("counter") * 2)
		bm.request_presentation("text", p, "Counter x2")
	if fx.has("hand_cost_minus"):
		for c in bm.deck.hand:
			c.ink_cost = maxi(0, c.ink_cost - int(fx["hand_cost_minus"]))
	if fx.has("double_stack"):
		# Gandakan 1 jenis buff, contoh "piercing"
		var dk := str(fx["double_stack"])
		if p.stack(dk) > 0:
			bm.add_status(p, dk, p.stack(dk))
	if fx.has("stack_all_buffs"):
		# +N ke tiap buff yang sudah dimiliki
		for key in StatusManager.BUFF_KEYS:
			if p.stack(key) > 0:
				bm.add_status(p, key, int(fx["stack_all_buffs"]))
	if fx.has("double_buffs"):
		for key in StatusManager.BUFF_KEYS:
			p.set_stack(key, p.stack(key) * 2)
		bm.request_presentation("text", p, "Buff x2")
	if fx.has("shield_tax"):
		p.block = maxi(0, p.block - roundi(p.block * float(fx["shield_tax"])))
	if fx.has("heal"):
		var healed := p.heal(int(fx["heal"]))
		if healed > 0:
			bm.request_presentation("heal", p, healed)
	if fx.has("hp_cost"):
		# Korban HP (tidak bisa membunuh pemain: sisa minimal 1 HP)
		var lost := mini(int(fx["hp_cost"]), p.hp - 1)
		if lost > 0:
			p.hp -= lost
			bm.request_presentation("text", p, "-%d HP" % lost)
	if fx.has("new_ink_to_ink"):
		# Semua New Ink ditukar jadi Ink point (N stack = 1 Ink)
		var per := maxi(1, int(fx["new_ink_to_ink"]))
		var gain := p.stack("new_ink") / per
		if gain > 0:
			p.set_stack("new_ink", p.stack("new_ink") - gain * per)
			p.ink += gain
			bm.request_presentation("text", p, "+%d Ink" % gain)
	if fx.has("ink"):
		p.ink += int(fx["ink"])
		bm.request_presentation("text", p, "+%d Ink" % int(fx["ink"]))
	match str(fx.get("passive", "")):
		"counter_each_turn":
			p.passive_counter_turn += 1
		"counter_on_hit":
			p.passive_counter_hit += 1
		"piercing_each_turn":
			p.passive_piercing_turn += int(fx.get("passive_amount", 1))
		"shield_each_turn", "new_ink_each_turn", "vulnerable_all_each_turn", "fortified_each_turn", "ink_each_turn":
			var pk := str(fx["passive"])
			p.passives[pk] = int(p.passives.get(pk, 0)) + int(fx.get("passive_amount", 1))


# 7. Tarik kartu
func _apply_draw(fx: Dictionary) -> void:
	if not fx.has("draw"):
		return
	var drawn := bm.deck.draw(int(fx["draw"]))
	if fx.has("draw_bonus_type"):
		var want := CardData.Type.OFFENSIVE if str(fx["draw_bonus_type"]) == "offensive" else CardData.Type.DEFENSIVE
		for c in drawn:
			if c.type == want:
				bm.deck.draw(1)
				break
	bm.state_changed.emit()
	if fx.has("draw_discard"):
		await bm.discard_from_hand(int(fx["draw_discard"]))


# 8. Pilih kartu: ink cost jadi 0
func _apply_zero_cost_pick(fx: Dictionary) -> void:
	if fx.has("zero_cost_pick") and not bm.deck.hand.is_empty():
		var chosen := await bm.pick_from_hand("Pilih 1 kartu: ink cost jadi 0", 1)
		for c in chosen:
			c.ink_cost = 0
