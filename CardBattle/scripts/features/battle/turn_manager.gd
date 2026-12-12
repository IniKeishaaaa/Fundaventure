class_name TurnManager
extends RefCounted
## Alur giliran: mulai turn pemain, akhiri turn, giliran musuh.

signal turn_started(turn: int)

var bm: BattleManager
var tools: DrawingToolManager
var turn_number := 0


func _init(p_bm: BattleManager, p_tools: DrawingToolManager) -> void:
	bm = p_bm
	tools = p_tools


func start_turn() -> void:
	turn_number += 1
	tools.reset_turn_counters()
	bm.player.ink = tools.max_ink()   # Ink kembali ke 3 tiap turn (+ Ink Bottle)
	var heal := StatusEffectExecutor.start_of_turn_heal(bm.player)
	if heal > 0:
		bm.request_presentation("text", "player", "+%d HP" % heal)
	tools.on_turn_start(turn_number)
	bm.deck.draw(BattleConfig.DRAW_PER_TURN + tools.bonus_draw(turn_number))
	turn_started.emit(turn_number)


func end_turn() -> void:
	bm.deck.discard_hand_at_turn_end()
	StatusEffectExecutor.end_of_turn(bm.player)
	_enemy_turn()
	if bm.game_over:
		return
	start_turn()


func _enemy_turn() -> void:
	var p := bm.player
	var e := bm.enemy
	var action := EnemyAI.decide(e)
	if action["type"] == EnemyAI.ACTION_SKIP:
		e.set_stack("painted", 0)   # Painted tidak bisa ditumpuk
		bm.request_presentation("text", "enemy", "SKIP")
		return

	var raw: int = action["damage"]
	var had_shield := p.block > 0
	var dmg := raw
	if had_shield:
		dmg = StatusEffectExecutor.reduce_by_fortified(dmg, p)
	var absorbed := mini(p.block, dmg)
	var taken := dmg - absorbed
	p.hp = maxi(0, p.hp - taken)
	p.block = 0
	if taken > 0:
		bm.request_presentation("hit", "player", taken)         # VFX + getar + angka damage di player
	if absorbed > 0:
		bm.request_presentation("shield", "player", -1)           # VFX: block menahan serangan
		if taken == 0:
			bm.request_presentation("text", "player", "0")      # semua serangan tertahan

	# Counter Atk: kembalikan dmg ke musuh, hanya kalau tadi punya shield
	if had_shield and p.stack("counter") > 0:
		var reflect := StatusEffectExecutor.counter_reflect(raw, p)
		if reflect > 0:
			bm.damage_enemy(reflect)
	# Kartu Fundalized "Balas Dendam": +Counter tiap kena serangan
	if p.passive_counter_hit > 0:
		p.add_stack("counter", p.passive_counter_hit)
	bm.check_end()
