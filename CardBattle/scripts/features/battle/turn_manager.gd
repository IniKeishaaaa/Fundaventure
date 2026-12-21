class_name TurnManager
extends RefCounted
## Alur giliran: awal turn pemain -> akhir turn pemain -> giliran tiap musuh -> awal turn berikutnya.
## end_turn() adalah coroutine: jeda antar aksi musuh memakai `wait` (Callable(seconds) dari controller)
## supaya tiap aksi terlihat. Di test tanpa scene, `wait` boleh dibiarkan kosong.

signal turn_started(turn: int)
signal player_turn_skipped            # pemain terkena Painted
signal enemy_phase_started
signal enemy_acting(enemy: EnemyInstance, action: EnemyAction)

const ACTION_DELAY := 0.55

var bm: BattleManager
var tools: DrawingToolManager
var draw_per_turn := 5
var turn_number := 0
var wait := Callable()   # func(seconds: float) -> await


func _init(p_bm: BattleManager, p_tools: DrawingToolManager, p_draw_per_turn := 5) -> void:
	bm = p_bm
	tools = p_tools
	draw_per_turn = p_draw_per_turn


func _pause(seconds: float) -> void:
	if wait.is_valid():
		await wait.call(seconds)


## Awal giliran pemain. Mengembalikan false kalau giliran pemain dilewati (Painted).
func start_turn() -> bool:
	if bm.game_over:
		return false
	turn_number += 1
	var p := bm.player                       # shield pemain habis di awal giliran berikutnya
	tools.reset_turn_counters()
	# Ink: kalau di bawah ink dasar -> di-reset ke ink dasar. Kalau di atasnya, sisa ink terbawa.
	p.ink = maxi(p.ink, tools.max_ink())
	var heal := StatusEffectExecutor.start_of_turn_heal(p)
	if heal > 0:
		bm.request_presentation("heal", p, heal)
	StatusEffectExecutor.start_of_turn_decay(p)   # Fortified -1
	tools.on_turn_start(turn_number)
	if p.passive_piercing_turn > 0:
		bm.add_status(p, "piercing", p.passive_piercing_turn)
	if int(p.passives.get("ink_each_turn", 0)) > 0:
		p.ink += int(p.passives["ink_each_turn"])   # pasif Sumber Tinta: Ink ekstra di atas ink dasar
	if int(p.passives.get("shield_each_turn", 0)) > 0:
		bm.gain_shield(p, int(p.passives["shield_each_turn"]))
	if int(p.passives.get("new_ink_each_turn", 0)) > 0:
		bm.add_status(p, "new_ink", int(p.passives["new_ink_each_turn"]))
	if int(p.passives.get("fortified_each_turn", 0)) > 0:
		bm.add_status(p, "fortified", int(p.passives["fortified_each_turn"]))
	if int(p.passives.get("vulnerable_all_each_turn", 0)) > 0:
		for e in bm.alive_enemies():
			bm.add_status(e, "vulnerable", int(p.passives["vulnerable_all_each_turn"]))
	bm.deck.draw(draw_per_turn + tools.bonus_draw(turn_number))
	for e in bm.alive_enemies():
		e.planned = EnemyAI.plan(e, bm)
	turn_started.emit(turn_number)
	bm.state_changed.emit()
	if p.stack("painted") > 0:
		p.set_stack("painted", 0)
		bm.request_presentation("text", p, "Painted!")
		player_turn_skipped.emit()
		return false
	return true


## Pemain mengakhiri giliran -> semua musuh bergiliran -> giliran pemain berikutnya dimulai.
## Mengembalikan hasil start_turn() untuk giliran berikutnya.
func end_turn() -> bool:
	if bm.game_over:
		return false
	var p := bm.player
	bm.deck.discard_hand_at_turn_end()
	if p.passive_counter_turn > 0 and p.block > 0:
		bm.add_status(p, "counter", p.passive_counter_turn)
	StatusEffectExecutor.end_of_turn(p)
	bm.state_changed.emit()

	# Counter Atk milik musuh membalas serangan pemain di giliran ini
	for e in bm.alive_enemies():
		bm.resolve_counter(e)
	bm.check_end()
	if bm.game_over:
		return false

	enemy_phase_started.emit()
	await _enemy_phase()
	if bm.game_over:
		return false

	# Counter Atk milik pemain membalas setelah giliran musuh selesai
	bm.resolve_counter(p)
	bm.check_end()
	if bm.game_over:
		return false
	await _pause(ACTION_DELAY * 0.5)
	return start_turn()


func _enemy_phase() -> void:
	var acting: Array[EnemyInstance] = bm.alive_enemies()   # musuh hasil summon baru beraksi turn depan
	for e in acting:
		if bm.game_over:
			return
		if not e.is_alive():
			continue
		e.block = 0   # shield musuh habis di awal gilirannya
		StatusEffectExecutor.start_of_turn_decay(e)   # Fortified -1
		e.turns_taken += 1
		var heal := StatusEffectExecutor.start_of_turn_heal(e)
		if heal > 0:
			bm.request_presentation("heal", e, heal)
		if e.stack("painted") > 0:
			e.set_stack("painted", 0)
			bm.request_presentation("text", e, "Painted: skip")
			e.planned.clear()
			bm.state_changed.emit()
			await _pause(ACTION_DELAY)
			continue
		var actions := e.planned.duplicate()
		e.planned.clear()
		for a in actions:
			if bm.game_over or not e.is_alive():
				break
			enemy_acting.emit(e, a)
			EnemyAI.execute(e, a, bm)
			bm.state_changed.emit()
			await _pause(ACTION_DELAY)
		StatusEffectExecutor.end_of_turn(e)
	bm.state_changed.emit()
