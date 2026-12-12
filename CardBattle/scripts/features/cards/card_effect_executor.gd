class_name CardEffectExecutor
extends RefCounted
## Menjalankan efek kartu setelah digambar (GDD "Drawing effect").
## Daftar kunci efek (dmg, shield, draw, dll) ada di card_database.gd.
## Fungsi apply() adalah coroutine karena beberapa kartu menunggu pemain memilih kartu.

var bm: BattleManager
var tools: DrawingToolManager


func _init(p_bm: BattleManager, p_tools: DrawingToolManager) -> void:
	bm = p_bm
	tools = p_tools


# score = akurasi gambar 0.0 - 1.0. Efek kartu dikali persen tier akurasi:
# ofensif/defensif/debuff mengikuti persen tier, kartu buff tidak berubah tapi MISS kalau akurasi < BUFF_MISS_BELOW.
# Mengembalikan "MISS" kalau buff gagal, selain itu "".
func apply(card: CardData, score: float, boost: int = 1) -> String:
	var mult := float(DrawingRules.tier_for(score)["mult"])
	var fx: Dictionary = card.fx
	var is_buff := card.type == CardData.Type.BUFF
	if is_buff and score < DrawingRules.BUFF_MISS_BELOW:
		bm.request_presentation("text", "player", "MISS")
		return "MISS"
	var eff_scale := (1.0 if is_buff else mult) * boost

	# 1. Buang kartu dari tangan (Coret Brutal, Dinding Kurban)
	var discarded := 0
	if fx.has("discard"):
		discarded = await bm.discard_from_hand(int(fx["discard"]))

	_apply_damage(card, fx, eff_scale, discarded)
	_apply_shield(card, fx, eff_scale, discarded)
	_apply_buffs(fx, boost)
	_apply_debuffs(fx, eff_scale)
	_apply_special(fx)
	await _apply_draw(fx)
	await _apply_zero_cost_pick(fx)
	return ""


# 2. Damage ke musuh. Inked pada player: dmg -5% per stack
func _apply_damage(card: CardData, fx: Dictionary, eff_scale: float, discarded: int) -> void:
	var deals_dmg := false
	for k in fx:
		if str(k).begins_with("dmg"):
			deals_dmg = true
	if not deals_dmg:
		return
	var p := bm.player
	var e := bm.enemy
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
	bm.damage_enemy(d)


# 3. Shield. Dried Ink pada player: shield -5% per stack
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
	sh = maxi(0, roundi(sh * eff_scale * StatusEffectExecutor.shield_gain_mult(p)))
	bm.gain_shield(sh)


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
		p.add_stack(key, n)
		bm.request_presentation("text", "player", "+%d %s" % [n, StatusManager.STATUS_NAMES[key]])


# 5. Stack debuff ke musuh (dikali persen akurasi, minimal 1)
func _apply_debuffs(fx: Dictionary, eff_scale: float) -> void:
	for key in ["inked", "dried"]:
		if fx.has(key):
			var n := maxi(1, roundi(int(fx[key]) * eff_scale))
			bm.enemy.add_stack(key, n)
			bm.request_presentation("text", "enemy", "+%d %s" % [n, StatusManager.STATUS_NAMES[key]])


# 6. Efek khusus
func _apply_special(fx: Dictionary) -> void:
	var p := bm.player
	if fx.has("burst_buffs"):
		# Kumpulkan semua stack buff jadi damage, lalu semua buff dihapus
		var stacks := 0
		for key in StatusManager.BUFF_KEYS:
			stacks += p.stack(key)
			p.set_stack(key, 0)
		bm.damage_enemy(stacks * int(fx["burst_buffs"]))
	if fx.has("double_buffs"):
		for key in StatusManager.BUFF_KEYS:
			p.set_stack(key, p.stack(key) * 2)
	if fx.has("shield_tax"):
		p.block = maxi(0, p.block - roundi(p.block * float(fx["shield_tax"])))
	if fx.has("ink"):
		p.ink += int(fx["ink"])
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
	if fx.has("draw_discard"):
		await bm.discard_from_hand(int(fx["draw_discard"]))


# 8. Pilih kartu: ink cost jadi 0
func _apply_zero_cost_pick(fx: Dictionary) -> void:
	if fx.has("zero_cost_pick") and not bm.deck.hand.is_empty():
		var chosen := await bm.pick_from_hand("Pilih 1 kartu: ink cost jadi 0", 1)
		for c in chosen:
			c.ink_cost = 0
