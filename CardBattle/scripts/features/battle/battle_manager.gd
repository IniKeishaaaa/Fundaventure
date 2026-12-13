class_name BattleManager
extends RefCounted
## Pusat state & aturan battle: pemain, musuh, deck, target, dan resolusi damage/shield.
## Tidak memegang UI. Presentasi diminta lewat signal `presentation_requested`.

signal battle_ended(won: bool)
signal state_changed                          # minta UI di-refresh
signal enemy_added(enemy: EnemyInstance)      # musuh baru (summon boss)
signal presentation_requested(event_name: String, target: Combatant, payload: Variant)

var player: PlayerBattleData
var enemies: Array[EnemyInstance] = []
var deck: DeckManager
var room: RoomConfig
var game_over := false
var target_index := 0                    # musuh yang sedang ditarget kartu single-target
## Fungsi (title: String, count: int) -> Array untuk memilih kartu dari tangan (popup). Diisi controller.
var pick_handler := Callable()


func _init(p_player: PlayerBattleData, p_enemies: Array[EnemyInstance], p_deck: DeckManager, p_room: RoomConfig = null) -> void:
	player = p_player
	enemies = p_enemies
	deck = p_deck
	room = p_room if p_room != null else RoomConfig.new()
	for i in enemies.size():
		enemies[i].slot = i


# ============================================================
# MUSUH & TARGET
# ============================================================
func alive_enemies() -> Array[EnemyInstance]:
	var list: Array[EnemyInstance] = []
	for e in enemies:
		if e.is_alive():
			list.append(e)
	return list


func current_target() -> EnemyInstance:
	if target_index >= 0 and target_index < enemies.size() and enemies[target_index].is_alive():
		return enemies[target_index]
	var alive := alive_enemies()
	if alive.is_empty():
		return null
	target_index = enemies.find(alive[0])
	return alive[0]


func set_target(e: EnemyInstance) -> void:
	if e != null and e.is_alive():
		target_index = enemies.find(e)
		state_changed.emit()


func add_enemy(data: EnemyData) -> EnemyInstance:
	var e := EnemyInstance.create(data)
	e.slot = enemies.size()
	enemies.append(e)
	enemy_added.emit(e)
	return e


# ============================================================
# DAMAGE & SHIELD
# ============================================================
## Serangan dari `attacker` ke `target`. `amount` sudah termasuk pengali kartu & Inked.
## Urutan: Piercing (abaikan shield) -> Fortified (-50% selama punya shield) -> shield -> HP.
## is_attack = false untuk damage non-serangan (Counter, efek tool): tidak memakai Piercing
## dan tidak dicatat untuk Counter lawan (supaya tidak saling balas tanpa henti).
## force_pierce = true: tembus shield tanpa memakai stack (dipakai kartu ke semua musuh,
## karena 1 kartu hanya memakai 1 stack Piercing).
func deal_damage(attacker: Combatant, target: Combatant, amount: int, is_attack := true, force_pierce := false) -> int:
	if game_over or target == null or not target.is_alive():
		return 0
	amount = maxi(0, amount)
	var piercing := force_pierce
	if not piercing and is_attack and attacker != null and attacker.stack("piercing") > 0:
		piercing = true
		attacker.add_stack("piercing", -RunState.status_config().piercing_per_attack)
	if not piercing and target.block > 0 and target.stack("fortified") > 0:
		amount = StatusEffectExecutor.fortified_reduce(amount)
		target.add_stack("fortified", -1)
	var absorbed := 0 if piercing else mini(target.block, amount)
	target.block -= absorbed
	var taken := amount - absorbed
	target.hp = maxi(0, target.hp - taken)

	if is_attack and attacker != null and amount > 0:
		target.received_from[attacker] = int(target.received_from.get(attacker, 0)) + amount
	if target.is_player() and is_attack and amount > 0 and player.passive_counter_hit > 0:
		player.add_stack("counter", player.passive_counter_hit)

	if taken > 0:
		request_presentation("hit", target, taken)
	if absorbed > 0:
		request_presentation("shield", target, -1)
		if taken == 0:
			request_presentation("text", target, "Blok")
	if piercing:
		request_presentation("text", target, "Piercing!")
	if not target.is_alive():
		request_presentation("defeated", target, null)
	return taken


func gain_shield(c: Combatant, amount: int) -> int:
	var n := maxi(0, roundi(amount * StatusEffectExecutor.shield_gain_mult(c)))
	if n <= 0:
		return 0
	c.block += n
	request_presentation("shield", c, n)
	return n


func add_status(c: Combatant, key: String, n: int) -> void:
	if n == 0 or c == null or not c.is_alive():
		return
	if key == "painted":
		c.set_stack("painted", 1)   # Painted tidak bisa ditumpuk
	else:
		c.add_stack(key, n)
	request_presentation("text", c, "+%d %s" % [n, StatusManager.STATUS_NAMES.get(key, key)])


## Counter Atk milik `owner`: balas semua penyerang sesuai damage yang diterima, lalu semua stack habis.
func resolve_counter(owner: Combatant) -> void:
	if owner.received_from.is_empty():
		return
	if owner.stack("counter") > 0 and owner.is_alive():
		for attacker in owner.received_from:
			var c: Combatant = attacker
			if c == null or not c.is_alive():
				continue
			var dmg := StatusEffectExecutor.counter_damage(int(owner.received_from[attacker]), owner)
			if dmg > 0:
				request_presentation("text", owner, "Counter!")
				deal_damage(owner, c, dmg, false)
		owner.set_stack("counter", 0)
	owner.received_from.clear()


func request_presentation(event_name: String, target: Combatant, payload: Variant = null) -> void:
	presentation_requested.emit(event_name, target, payload)


func check_end() -> void:
	if game_over:
		return
	if alive_enemies().is_empty():
		game_over = true
		battle_ended.emit(true)
	elif not player.is_alive():
		game_over = true
		battle_ended.emit(false)


# ============================================================
# PILIH / BUANG KARTU
# ============================================================
# Popup pilih kartu dari tangan. Mengembalikan kartu yang dipilih.
func pick_from_hand(title_text: String, count: int) -> Array:
	if not pick_handler.is_valid():
		return deck.hand.slice(0, count)
	var chosen: Array = await pick_handler.call(title_text, count)
	return chosen


# Buang n kartu dari tangan. Kalau kartu di tangan <= n, semuanya langsung dibuang.
func discard_from_hand(n: int) -> int:
	n = mini(n, deck.hand.size())
	if n <= 0:
		return 0
	var chosen: Array
	if deck.hand.size() <= n:
		chosen = deck.hand.duplicate()
	else:
		chosen = await pick_from_hand("Buang %d kartu" % n, n)
	deck.discard_cards(chosen)
	state_changed.emit()
	return chosen.size()
