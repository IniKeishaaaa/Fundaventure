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

	_apply_damage(card, fx, eff_scale, discarded, target)
	_apply_shield(card, fx, eff_scale, discarded)
	_apply_buffs(fx, boost)
	_apply_debuffs(card, fx, eff_scale, target)
	_apply_special(fx, target)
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


# 2. Damage ke musuh. Inked pada player: dmg -5% per stack
func _apply_damage(card: CardData, fx: Dictionary, eff_scale: float, discarded: int, target: EnemyInstance) -> void:
	var deals_dmg := false
	for k in fx:
		if str(k).begins_with("dmg"):
			deals_dmg = true
	if not deals_dmg:
		return
	var p := bm.player
	var piercing := p.stack("piercing") > 0
	var first := true
	for e in _targets(card, target):
		var d := int(fx.get("dmg", 0))
		d += int(fx.get("held_dmg", 0)) * card.held_turns
		d += int(fx.get("dmg_per_shield_card", 0)) * bm.deck.count_in_hand(CardData.Type.DEFENSIVE)
		d += int(fx.get("dmg_per_piercing", 0)) * p.stack("piercing")
		d += int(fx.get("dmg_per_inked", 0)) * e.stack("inked")
		d += int(fx.get("dmg_per_dried", 0)) * e.stack("dried")
		if fx.has("dmg") and fx.has("discard_bonus"):
			d += int(fx["discard_bonus"]) * discarded
		d = maxi(0, roundi(d * eff_scale * StatusEffectExecutor.outgoing_damage_mult(p)))
		if d > 0:
			d += tools.bonus_attack_damage()   # Pencil / Pen
		# 1 kartu = 1 stack Piercing, walaupun kena ke semua musuh
		bm.deal_damage(p, e, d, true, piercing and not first)
		first = false


# 3. Shield. Dried Ink pada player: shield -5% per stack (dihitung di BattleManager.gain_shield)
func _apply_shield(card: CardData, fx: Dictionary, eff_scale: float, discarded: int) -> void:
	if not (fx.has("shield") or fx.has("held_shield") or fx.has("shield_per_offensive_card") or fx.has("shield_per_fortified")):
		return
	var p := bm.player
	var sh := int(fx.get("shield", 0))
	sh += int(fx.get("held_shield", 0)) * card.held_turns
	sh += int(fx.get("shield_per_offensive_card", 0)) * bm.deck.count_in_hand(CardData.Type.OFFENSIVE)
	sh += int(fx.get("shield_per_fortified", 0)) * p.stack("fortified")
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
		bm.add_status(p, key, n)


# 5. Stack debuff ke musuh (dikali persen akurasi, minimal 1)
func _apply_debuffs(card: CardData, fx: Dictionary, eff_scale: float, target: EnemyInstance) -> void:
	for key in ["inked", "dried"]:
		if fx.has(key):
			var n := maxi(1, roundi(int(fx[key]) * eff_scale))
			for e in _targets(card, target):
				bm.add_status(e, key, n)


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
	if fx.has("double_buffs"):
		for key in StatusManager.BUFF_KEYS:
			p.set_stack(key, p.stack(key) * 2)
		bm.request_presentation("text", p, "Buff x2")
	if fx.has("shield_tax"):
		p.block = maxi(0, p.block - roundi(p.block * float(fx["shield_tax"])))
	if fx.has("ink"):
		p.ink += int(fx["ink"])
		bm.request_presentation("text", p, "+%d Ink" % int(fx["ink"]))
	match str(fx.get("passive", "")):
		"counter_each_turn":
			p.passive_counter_turn += 1
		"counter_on_hit":
			p.passive_counter_hit += 1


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
