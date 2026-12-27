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
## Tutorial: HP pemain dipulihkan ke persen ini saat tumbang (0 = mati seperti biasa)
var protect_hp_percent := 0.0
## Tutorial: HP tubuh boss tidak bisa turun di bawah persen ini (0 = normal)
var boss_hp_floor := 0.0
signal player_saved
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
## Satu pukulan dari `attacker` ke `target`. `amount` sudah termasuk bonus flat penyerang
## (+Piercing, -Inked: lihat StatusEffectExecutor.outgoing_flat, dihitung oleh kartu / AI).
## Urutan: Fortified target (-flat per pukulan) -> tubuh boss berbagian -> tembus shield (Piercing
## penyerang 10%/stack, maks 50%) -> sisanya kena shield -> HP.
## is_attack = false untuk damage non-serangan (Counter, efek tool): tanpa Fortified / tembus,
## dan tidak dicatat untuk Counter lawan (supaya tidak saling balas tanpa henti).
## full_pierce = true: seluruh damage menembus shield.
func deal_damage(attacker: Combatant, target: Combatant, amount: int, is_attack := true, full_pierce := false) -> int:
	if game_over or target == null or not target.is_alive():
		return 0
	amount = maxi(0, amount)
	if target == player and DevTools.is_god():
		amount = 0   # dev-tool: god mode
	if is_attack and amount > 0:
		amount += StatusEffectExecutor.incoming_bonus(target)   # Rentan
		amount = maxi(0, amount - StatusEffectExecutor.incoming_reduction(target))
	# Boss berbagian: tubuh menerima damage lebih kecil selama bagiannya masih hidup
	if target is EnemyInstance and not (target as EnemyInstance).alive_parts().is_empty():
		amount = roundi(amount * (target as EnemyInstance).damage_taken_while_parts())
	var frac := 1.0 if full_pierce else (StatusEffectExecutor.pierce_fraction(attacker) if is_attack else 0.0)
	var pierced := roundi(amount * frac) if target.block > 0 else 0
	var absorbed := mini(target.block, amount - pierced)
	target.block -= absorbed
	var taken := amount - absorbed
	var hp_before := target.hp
	target.hp = maxi(0, target.hp - taken)
	# Tutorial: pemain tidak bisa kalah (Morren memulihkan HP), Voura tidak bisa dikalahkan
	if target == player and player.hp <= 0 and protect_hp_percent > 0.0:
		player.hp = maxi(1, roundi(player.max_hp * protect_hp_percent))
		player_saved.emit()
	if boss_hp_floor > 0.0 and target is EnemyInstance and (target as EnemyInstance).tuning != null:
		target.hp = maxi(target.hp, roundi(target.max_hp * boss_hp_floor))

	if is_attack and attacker != null and amount > 0:
		target.received_from[attacker] = int(target.received_from.get(attacker, 0)) + amount
	if target.is_player() and is_attack and player.passive_counter_hit > 0:
		player.add_stack("counter", player.passive_counter_hit)

	if taken > 0:
		request_presentation("hit", target, mini(taken, hp_before))   # angka = HP yang benar-benar hilang
	elif is_attack and absorbed == 0:
		# Serangan habis diredam Fortified: tetap ada animasi pukulan + teks, bukan diam saja
		request_presentation("blocked", target, null)
	if absorbed > 0:
		request_presentation("shield", target, -1)
		if taken == 0:
			request_presentation("text", target, "Blok")
	if pierced > 0 and absorbed > 0:
		request_presentation("text", target, "Tembus %d" % pierced)
	# Counter: tiap serangan yang mengenai pemilik Counter langsung dibalas (meski damage-nya 0)
	if is_attack and attacker != null and attacker != target and target.is_alive() and attacker.is_alive() \
			and target.stack("counter") > 0:
		var back := StatusEffectExecutor.counter_damage(target)
		var used := StatusEffectExecutor.counter_consume(target)
		target.add_stack("counter", -used)
		request_presentation("text", target, "Counter!")
		request_presentation("counter", target, attacker)
		deal_damage(target, attacker, back, false)
	if not target.is_alive() and target is EnemyInstance and (target as EnemyInstance).is_part():
		_queue_rage((target as EnemyInstance).body)
	if not target.is_alive():
		# Tubuh boss kalah -> semua bagiannya ikut hancur
		if target is EnemyInstance:
			for part in (target as EnemyInstance).parts:
				if part.is_alive():
					part.hp = 0
					request_presentation("defeated", part, null)
		request_presentation("defeated", target, null)
	return taken


## Alat terakhir hancur -> boss akan Mengamuk di awal gilirannya (niat langsung terlihat di atas kepalanya).
func _queue_rage(body: EnemyInstance) -> void:
	if body == null or not body.is_alive() or body.raging or body.tuning == null or not body.tuning.rage_enabled:
		return
	if not body.alive_parts().is_empty():
		return
	var rage := body.tuning.rage_action()
	if body.planned.has(rage):
		return
	body.planned.push_front(rage)
	request_presentation("text", body, "Mulai marah...")
	state_changed.emit()


## Raging: heal besar + shield + semua alat pulih. Setelah ini resisten hilang & aksi per turn bertambah.
func boss_rage(body: EnemyInstance) -> void:
	if body == null or not body.is_alive() or body.raging:
		return
	var t := body.tuning
	body.raging = true
	request_presentation("rage", body, null)
	var healed := body.heal(roundi(body.max_hp * t.rage_heal_percent))
	if healed > 0:
		request_presentation("heal", body, healed)
	gain_shield(body, t.rage_shield)
	for part in body.dead_parts():
		_restore_part(part, t.rage_revive_hp_percent)
	state_changed.emit()


func _restore_part(part: EnemyInstance, hp_percent: float) -> void:
	part.hp = maxi(1, roundi(part.max_hp * hp_percent))
	part.block = 0
	part.status = StatusManager.new_status()
	part.received_from.clear()
	part.planned.clear()
	request_presentation("revived", part, null)
	request_presentation("text", part, "Pulih!")


## Hidupkan lagi 1 bagian tubuh boss yang sudah hancur (acak). Mengembalikan bagian itu (null kalau tidak ada).
func revive_part(boss: EnemyInstance, hp_percent: float) -> EnemyInstance:
	var dead := boss.dead_parts()
	if dead.is_empty() or not boss.is_alive():
		return null
	# pilih acak berbobot (EnemyData.revive_weight): Sabit paling sering, lalu Perisai, lalu Kuas & Buku
	var total := 0
	for d in dead:
		total += maxi(0, d.data.revive_weight)
	var part: EnemyInstance = dead[randi() % dead.size()]
	if total > 0:
		var roll := randi() % total
		for d in dead:
			roll -= maxi(0, d.data.revive_weight)
			if roll < 0:
				part = d
				break
	_restore_part(part, hp_percent)
	return part


func gain_shield(c: Combatant, amount: int) -> int:
	var n := maxi(0, amount - StatusEffectExecutor.shield_gain_penalty(c))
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
	request_presentation("status", c, key)


## Counter sekarang membalas langsung di deal_damage. Di sini hanya catatan serangan giliran ini yang dibersihkan.
func resolve_counter(owner: Combatant) -> void:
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
