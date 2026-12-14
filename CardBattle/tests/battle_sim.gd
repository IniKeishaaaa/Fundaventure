extends SceneTree
## Test & simulasi battle tanpa UI (Sprint 8-9: "Pisahkan test balancing dari scene UI").
##
## Jalankan dari folder proyek:
##   godot --headless --script res://tests/battle_sim.gd
## Opsional: tambahkan `-- runs=200 accuracy=0.75` setelah perintah di atas.
##
## Bagian 1 memeriksa aturan GDD (status effect, ink, deck, inventory, evolve).
## Bagian 2 memainkan battle otomatis dengan bot sederhana dan mencetak statistik balancing.

var failures := 0
var checks := 0


func _init() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	MetaProgress.save_path = "user://test_profile.cfg"   # jangan ubah save asli pemain
	MetaProgress.reset_profile()
	_rule_tests()
	await _room_tests()
	for k in ["normal_hp_scale", "elite_hp_scale", "boss_hp_scale", "normal_damage_scale", "elite_damage_scale", "boss_damage_scale"]:
		if args.has(k):
			RunState.config().set(k, float(args[k]))
	if args.has("player_hp"):
		RunState.config().player_max_hp = int(args["player_hp"])
	var runs := int(args.get("runs", "60"))
	var acc := float(args.get("accuracy", "0.8"))
	for t in [RoomConfig.Type.NORMAL, RoomConfig.Type.ELITE, RoomConfig.Type.BOSS]:
		await _simulate(t, runs, acc)
	await _simulate_run(maxi(10, runs / 3), acc)
	print("\n%d/%d pemeriksaan aturan lulus" % [checks - failures, checks])
	quit(1 if failures > 0 else 0)


func _check(cond: bool, label: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		print("  GAGAL: ", label)


# ============================================================
# 1. ATURAN
# ============================================================
func _make_bm(enemy_ids: Array, hp := 300) -> BattleManager:
	var p := PlayerBattleData.new(hp, hp, 3)
	var list: Array[EnemyInstance] = []
	for id in enemy_ids:
		list.append(EnemyInstance.create(EnemyDatabase.get_enemy(id)))
	return BattleManager.new(p, list, DeckManager.new())


func _rule_tests() -> void:
	print("== Aturan GDD ==")
	RunState.start_new_run(["line", "square", "triangle", "circle"])
	var cfg := RunState.config()
	var saved := cfg.duplicate()
	cfg.set_all_scales(1.0, 1.0)   # aturan dicek dengan angka GDD apa adanya
	_check(CardDatabase.all_templates().size() == 44, "44 kartu terbaca dari data/cards")
	_check(EnemyDatabase.by_category(EnemyData.Category.NORMAL).size() == 3, "3 monster normal")
	_check(EnemyDatabase.by_category(EnemyData.Category.ELITE).size() == 3, "3 monster elite")
	_check(EnemyDatabase.by_category(EnemyData.Category.BOSS).size() == 1, "1 boss")

	# Piercing: tembus shield, 1 stack per serangan
	var bm := _make_bm(["brawler"])
	var e := bm.enemies[0]
	e.block = 50
	bm.player.add_stack("piercing", 2)
	bm.deal_damage(bm.player, e, 20)
	_check(e.hp == e.max_hp - 20 and e.block == 50, "Piercing mengabaikan shield")
	_check(bm.player.stack("piercing") == 1, "Piercing berkurang 1 tiap serangan")

	# Fortified: -50% selama punya shield, 1 stack per pukulan
	bm = _make_bm(["brawler"])
	var p := bm.player
	p.block = 5
	p.add_stack("fortified", 1)
	bm.deal_damage(bm.enemies[0], p, 20)
	_check(p.hp == p.max_hp - 5 and p.block == 0, "Fortified: 20 dmg -> 10, shield 5 menahan 5")
	_check(p.stack("fortified") == 0, "Fortified memakai 1 stack")
	bm.deal_damage(bm.enemies[0], p, 20)
	_check(p.hp == p.max_hp - 25, "Tanpa shield, Fortified tidak berlaku")

	# Counter: 25% x stack dari damage yang diterima, semua stack habis
	bm = _make_bm(["brawler"])
	p = bm.player
	p.add_stack("counter", 4)
	bm.deal_damage(bm.enemies[0], p, 100)
	bm.resolve_counter(p)
	_check(bm.enemies[0].hp == bm.enemies[0].max_hp - 100, "Counter 4 stack x 25% x 100 = 100 dmg")
	_check(p.stack("counter") == 0, "Counter: semua stack terpakai")

	# Inked & Dried
	bm = _make_bm(["brawler"])
	p = bm.player
	p.add_stack("dried", 2)
	_check(bm.gain_shield(p, 100) == 90, "Dried Ink 2 stack: shield -10%")
	bm.enemies[0].add_stack("inked", 2)
	var a := EnemyAction.new()
	a.atk_mult = 4.0
	_check(EnemyAI.attack_damage(bm.enemies[0], a) == 18, "Inked 2 stack: 20 dmg -> 18")

	# New Ink
	p.hp = 100
	p.add_stack("new_ink", 3)
	_check(StatusEffectExecutor.start_of_turn_heal(p) == 15 and p.stack("new_ink") == 0, "New Ink 3 stack: heal 15")

	# Ink: di bawah 3 di-reset ke 3, di atasnya terbawa
	bm = _make_bm(["brawler"])
	var tools := DrawingToolManager.new(bm, RunState.inventory, 3)
	var turns := TurnManager.new(bm, tools)
	bm.deck.build_for_battle(RunState.inventory.battle_deck())
	bm.player.ink = 1
	turns.start_turn()
	_check(bm.player.ink == 3, "Ink di bawah 3 kembali ke 3")
	bm.player.ink = 5
	turns.start_turn()
	_check(bm.player.ink == 5, "Ink di atas 3 tetap terbawa")
	_check(not bm.enemies[0].planned.is_empty(), "Musuh punya intent setelah turn pemain dimulai")

	# Painted pada pemain melewati giliran
	bm.player.set_stack("painted", 1)
	_check(turns.start_turn() == false and bm.player.stack("painted") == 0, "Painted melewati giliran pemain")

	# Inventory: 5 slot, stack, evolve
	var inv := RunInventory.new()
	inv.max_slots = 5
	for id in ["pencil", "pen", "eraser", "ink_bottle", "spray_paint"]:
		inv.add_tool(id)
	_check(inv.add_tool("fill_tool") == RunInventory.ToolResult.SLOTS_FULL, "Slot tool penuh di 5")
	_check(inv.add_tool("pencil") == RunInventory.ToolResult.STACKED and inv.used_slots() == 5, "Stack tidak memakai slot baru")
	_check(inv.add_tool("eraser") == RunInventory.ToolResult.MAXED, "Eraser tidak bisa di-stack")
	inv.replace_tool("pen", "drawing_compass")
	var compass_slot := inv.tool_order.find("drawing_compass")
	for i in 4:
		inv.add_tool("drawing_compass")
	_check(inv.stacks("drawing_compass") == 5, "Compass mencapai max stack 5")
	_check(inv.evolve_ready().size() == 1, "Versi evolve terbuka setelah stack penuh")
	var offers := RewardManager.roll_tools(3, inv, ["circle"])
	_check(offers.has(DrawingToolDB.get_tool("reinforced_compass")), "Versi evolve pasti ditawarkan")
	_check(inv.add_tool("reinforced_compass") == RunInventory.ToolResult.EVOLVED, "Evolve menggantikan Compass")
	_check(not inv.has_tool("drawing_compass") and inv.tool_order.find("reinforced_compass") == compass_slot, "Evolve di slot yang sama")

	# Difficulty memengaruhi drawing tool
	var only_line := DrawingToolDB.lootable(["line"])
	var has_compass := false
	for t in only_line:
		if t.id == "drawing_compass":
			has_compass = true
	_check(not has_compass, "Compass tidak muncul kalau lingkaran tidak dipilih")

	# Reset run
	RunState.inventory.add_droplets(500)
	RunState.end_run()
	RunState.start_new_run(["line"])
	_check(RunState.inventory.droplets == 0 and RunState.inventory.deck.size() == RunState.config().starter_deck.size(), "Run baru mereset inventory")
	for k in ["normal_hp_scale", "elite_hp_scale", "boss_hp_scale", "normal_damage_scale", "elite_damage_scale", "boss_damage_scale"]:
		cfg.set(k, saved.get(k))


# ============================================================
# 1b. ROOM & PROGRESSION
# ============================================================
func _room_tests() -> void:
	print("== Room & Pure Ink ==")
	RunState.start_new_run(RunState.ALL_SHAPES)
	var ev: OptionRoomConfig = load("res://data/rooms/event_room.tres")
	var ok_count := true
	var ok_harm := true
	for i in 200:
		var opts := OptionRoom.roll_options(ev)
		if opts.size() != 3:
			ok_count = false
		var harm := 0
		for o in opts:
			if o.harmful:
				harm += 1
		if harm > 1:
			ok_harm = false
	_check(ok_count, "Event selalu 3 opsi")
	_check(ok_harm, "Event maksimal 1 opsi merugikan")

	var sf: OptionRoomConfig = load("res://data/rooms/safe_room.tres")
	var s_opts := OptionRoom.roll_options(sf)
	_check(s_opts.size() == 2 and s_opts[0].effect == RoomOption.Effect.HEAL_PERCENT, "Safe room: 2 opsi, salah satunya heal")
	var low := 0
	var high := 0
	for i in 100:
		low += sf.roll_heal_percent(0.0, 1.0)
		high += sf.roll_heal_percent(1.0, 0.1)
	_check(high > low, "Safe room: heal lebih besar saat HP rendah & dekat boss")

	var tr: TreasureConfig = load("res://data/rooms/treasure_room.tres")
	var counts_ok := true
	for c in tr.chests:
		if TreasureRoom.roll_items(c).size() != c.item_count:
			counts_ok = false
	_check(counts_ok, "Treasure: jumlah hadiah sesuai jenis peti (2 / 3 / 3)")

	var shop := ShopRoom.new()
	shop.config = load("res://data/rooms/shop_room.tres")
	shop.roll_stock()
	var cards := 0
	var tools := 0
	for e in shop.items:
		if e["item"] is CardData:
			cards += 1
		else:
			tools += 1
	_check(cards == 6 and tools == 3, "Shop: 6 kartu + 3 drawing tool")
	shop.free()

	var bundle := RoomOptionRunner.new_bundle("t")
	var lose := RoomOption.new()
	lose.effect = RoomOption.Effect.LOSE_DROPLETS
	lose.amount = 100
	RunState.inventory.droplets = 40
	await RoomOptionRunner.apply(lose, null, bundle)
	_check(RunState.inventory.droplets == 0 and bundle["droplets"] == -40, "Kehilangan droplet tidak sampai minus")
	RunState.hp = 10
	var heal := RoomOption.new()
	heal.effect = RoomOption.Effect.HEAL_PERCENT
	heal.amount = 50
	await RoomOptionRunner.apply(heal, null, bundle)
	_check(RunState.hp == 10 + RunState.max_hp / 2, "Heal 50% Max HP")

	# Pure Ink & upgrade permanen
	MetaProgress.reset_profile()
	RunState.start_new_run(RunState.ALL_SHAPES)
	RunState.on_room_entered()
	RunState.on_battle_won(RoomConfig.Type.ELITE)
	_check(MetaProgress.pure_ink == 17 and RunState.pure_ink_earned == 17, "Pure Ink: +2 room, +15 elite")
	RunState.end_run(false)
	_check(MetaProgress.pure_ink == 17, "Pure Ink tetap tersimpan walau kalah")
	MetaProgress.add_pure_ink(100)
	var cost := MetaProgress.max_hp_upgrade_cost()
	_check(MetaProgress.buy_max_hp() and MetaProgress.pure_ink == 117 - cost, "Beli upgrade Max HP")
	RunState.start_new_run(RunState.ALL_SHAPES)
	_check(RunState.max_hp == RunState.config().player_max_hp + 10, "Max HP run baru +10 dari upgrade")
	MetaProgress._loaded = false
	MetaProgress.pure_ink = 0
	MetaProgress.ensure_loaded()
	_check(MetaProgress.pure_ink == 117 - cost and MetaProgress.max_hp_level == 1, "Profile tersimpan ke file & terbaca ulang")
	MetaProgress.reset_profile()


# ============================================================
# 2. SIMULASI BALANCING
# ============================================================
func _simulate(room_type: RoomConfig.Type, runs: int, acc: float) -> void:
	var room := RunState.room_config(room_type)
	var wins := 0
	var turns_total := 0
	var hp_left_total := 0
	for i in runs:
		RunState.start_new_run(RunState.ALL_SHAPES)
		var res: Dictionary = await _play_battle(room, acc, RunState.max_hp)
		if res["won"]:
			wins += 1
			hp_left_total += int(res["hp"])
		turns_total += int(res["turns"])
	print("\n== %s (deck awal, akurasi ~%d%%, HP %d) ==" % [room.display_name, roundi(acc * 100), RunState.max_hp])
	print("  menang %d/%d (%d%%) | rata-rata %.1f turn | sisa HP saat menang %.0f" % [
		wins, runs, roundi(100.0 * wins / runs), float(turns_total) / runs,
		float(hp_left_total) / maxi(1, wins)])


## Satu run penuh: normal x4, elite, normal x2, elite, boss. Mengambil reward secara acak.
func _simulate_run(runs: int, acc: float) -> void:
	var plan := [RoomConfig.Type.NORMAL, RoomConfig.Type.NORMAL, RoomConfig.Type.NORMAL, RoomConfig.Type.ELITE,
		RoomConfig.Type.NORMAL, RoomConfig.Type.NORMAL, RoomConfig.Type.ELITE, RoomConfig.Type.BOSS]
	var reached := {}
	var cleared := 0
	for i in runs:
		RunState.start_new_run(RunState.ALL_SHAPES)
		var step := 0
		for rt in plan:
			var room := RunState.room_config(rt)
			var res: Dictionary = await _play_battle(room, acc, RunState.hp)
			if not res["won"]:
				break
			RunState.hp = int(res["hp"])
			var reward := RewardManager.roll_battle_reward(room, RunState.inventory, RunState.shapes)
			RunState.inventory.add_droplets(reward["droplets"])
			for c in (reward["card_choices"] as Array).slice(0, reward["card_picks"]):
				RunState.inventory.add_card(c)
			for t in (reward["tool_choices"] as Array).slice(0, reward["tool_picks"]):
				RunState.inventory.add_tool(t.id)
			step += 1
		reached[step] = int(reached.get(step, 0)) + 1
		if step == plan.size():
			cleared += 1
	print("\n== Run penuh (8 battle, HP terbawa, tanpa heal) ==")
	print("  run selesai (boss kalah) %d/%d. Distribusi battle yang dimenangkan: %s" % [cleared, runs, str(reached)])


func _play_battle(room: RoomConfig, acc: float, hp: int) -> Dictionary:
	var cfg := RunState.config()
	var list: Array[EnemyInstance] = []
	for d in EncounterBuilder.build(room):
		list.append(EnemyInstance.create(d))
	var deck := DeckManager.new(cfg.max_hand, cfg.reshuffle_threshold)
	deck.build_for_battle(RunState.inventory.battle_deck())
	var bm := BattleManager.new(PlayerBattleData.new(hp, RunState.max_hp, cfg.base_ink), list, deck, room)
	var tools := DrawingToolManager.new(bm, RunState.inventory, cfg.base_ink)
	var effects := CardEffectExecutor.new(bm, tools)
	var turns := TurnManager.new(bm, tools, cfg.draw_per_turn)
	var shapes := RunState.shapes
	var active := turns.start_turn()
	while not bm.game_over and turns.turn_number < 60:
		if active:
			await _bot_turn(bm, effects, tools, acc, shapes)
		if bm.game_over:
			break
		active = await turns.end_turn()
	return {"won": bm.game_over and bm.player.is_alive(), "turns": turns.turn_number, "hp": bm.player.hp}


## Bot: tahan serangan yang diumumkan musuh dengan shield, sisanya serang musuh dengan HP terendah.
func _bot_turn(bm: BattleManager, effects: CardEffectExecutor, tools: DrawingToolManager, acc: float, shapes: Array) -> void:
	var incoming := 0
	for e in bm.alive_enemies():
		for a in e.planned:
			if a.is_attack():
				incoming += EnemyAI.attack_damage(e, a) * a.hits
	var guard := 0
	while not bm.game_over and guard < 20:
		guard += 1
		var best: CardData = null
		var best_score := -1.0
		for c in bm.deck.hand:
			if c.ink_cost > bm.player.ink:
				continue
			var s := 1.0
			var fx := c.fx
			if fx.has("shield") and bm.player.block < incoming:
				s += 3.0 + float(fx["shield"]) / 10.0
			if fx.has("dmg"):
				s += 2.0 + float(fx["dmg"]) / 10.0
			if c.type == CardData.Type.BUFF:
				s += 1.5
			if c.ink_cost == 0:
				s += 1.0
			s /= float(maxi(1, c.ink_cost))
			if s > best_score:
				best_score = s
				best = c
		if best == null:
			break
		var low: EnemyInstance = null
		for e in bm.alive_enemies():
			if low == null or e.hp < low.hp:
				low = e
		bm.set_target(low)
		var score := clampf(acc + randf_range(-0.15, 0.15), 0.0, 1.0)
		bm.player.ink -= best.ink_cost
		bm.deck.hand.erase(best)
		await effects.apply(best, score, tools.roll_shape_boost(shapes[randi() % shapes.size()]), low)
		tools.count_card(best)
		bm.deck.send_used(best)
		bm.check_end()
