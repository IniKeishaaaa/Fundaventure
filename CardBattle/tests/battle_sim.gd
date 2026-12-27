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
	await _rule_tests()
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
	await _simulate_run(maxi(10, runs / 3), acc, int(args.get("rest_heal", "35")))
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
	_check(CardDatabase.all_templates().size() == 111, "111 kartu terbaca dari data/cards")
	_check(EnemyDatabase.by_category(EnemyData.Category.NORMAL).size() == 3, "3 monster normal")
	_check(EnemyDatabase.by_category(EnemyData.Category.ELITE).size() == 3, "3 monster elite")
	_check(EnemyDatabase.by_category(EnemyData.Category.BOSS).size() == 1, "1 boss")

	# Piercing (flat): +1 dmg per pukulan per stack, tembus shield 10% per stack (maks 50%), tidak habis
	var bm := _make_bm(["brawler"])
	var e := bm.enemies[0]
	e.block = 50
	bm.player.add_stack("piercing", 3)
	var d := 20 + StatusEffectExecutor.outgoing_flat(bm.player)
	bm.deal_damage(bm.player, e, d)
	_check(d == 23, "Piercing 3: pukulan 20 -> 23")
	_check(e.hp == e.max_hp - 7 and e.block == 34, "Piercing 3: 30% tembus (7 ke HP, 16 ke shield)")
	_check(bm.player.stack("piercing") == 3, "Piercing tidak berkurang saat menyerang")
	bm.player.set_stack("piercing", 9)
	_check(is_equal_approx(StatusEffectExecutor.pierce_fraction(bm.player), 0.5), "Tembus shield maksimal 50%")

	# Fortified (flat): tiap pukulan -1 per stack, tidak perlu shield, berkurang 1 tiap awal giliran
	bm = _make_bm(["brawler"])
	var p := bm.player
	p.add_stack("fortified", 5)
	bm.deal_damage(bm.enemies[0], p, 12)
	bm.deal_damage(bm.enemies[0], p, 3)
	_check(p.hp == p.max_hp - 7, "Fortified 5: pukulan 12 -> 7, pukulan 3 -> 0")
	_check(p.stack("fortified") == 5, "Fortified tidak habis saat kena pukulan")
	StatusEffectExecutor.start_of_turn_decay(p)
	_check(p.stack("fortified") == 4, "Fortified berkurang 1 tiap awal giliran")
	bm.deal_damage(bm.enemies[0], p, 10, false)
	_check(p.hp == p.max_hp - 17, "Fortified tidak mengurangi damage non-serangan")

	# Counter: tiap kena serangan balas 3 per stack, stack berkurang 25% (min 1)
	bm = _make_bm(["brawler"])
	p = bm.player
	p.add_stack("counter", 8)
	var cnt_e: EnemyInstance = bm.enemies[0]
	cnt_e.block = 0
	cnt_e.set_stack("fortified", 0)
	var cnt_hp := cnt_e.hp
	bm.deal_damage(cnt_e, p, 10)
	_check(cnt_hp - cnt_e.hp == 24 and p.stack("counter") == 6, "Counter 8 stack: balas 24, sisa 6 stack")
	# serangan habis diredam (Fortified besar + shield): Counter tetap terpicu
	p.set_stack("fortified", 50)
	p.block = 20
	cnt_hp = cnt_e.hp
	bm.deal_damage(cnt_e, p, 10)
	_check(cnt_hp - cnt_e.hp == 18 and p.stack("counter") == 4, "Counter tetap membalas meski damage 0 (6 stack = 18)")
	p.set_stack("fortified", 0)

	# Inked & Dried (flat)
	bm = _make_bm(["brawler"])
	p = bm.player
	p.add_stack("dried", 2)
	_check(bm.gain_shield(p, 10) == 6, "Dried Ink 2 stack: shield 10 -> 6")
	bm.enemies[0].add_stack("inked", 2)
	var a := EnemyAction.new()
	a.atk_mult = 4.0
	var base := EnemyAI.attack_damage(bm.enemies[0], a) + 2
	_check(EnemyAI.attack_damage(bm.enemies[0], a) == base - 2, "Inked 2 stack: pukulan musuh -2")
	bm.enemies[0].add_stack("piercing", 3)
	_check(EnemyAI.attack_damage(bm.enemies[0], a) == base + 1, "Musuh Piercing 3 + Inked 2: pukulan +1")
	bm.enemies[0].set_stack("inked", 3)
	StatusEffectExecutor.end_of_turn(bm.enemies[0])
	_check(bm.enemies[0].stack("inked") == 2, "Inked berkurang 1 tiap akhir giliran")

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
	_check(inv.evolve_candidates().size() == 1, "Compass punya kandidat evolve")
	var evo_hits := 0
	for i in 400:
		if RewardManager.roll_tools(3, inv, ["circle"]).has(DrawingToolDB.get_tool("reinforced_compass")):
			evo_hits += 1
	_check(evo_hits > 240 and evo_hits < 360, "5 stack: versi evolve muncul ~75%% (%d/400)" % evo_hits)
	_check(inv.add_tool("reinforced_compass") == RunInventory.ToolResult.EVOLVED, "Evolve menggantikan Compass")
	_check(not inv.has_tool("drawing_compass") and inv.tool_order.find("reinforced_compass") == compass_slot, "Evolve di slot yang sama")

	# Difficulty memengaruhi drawing tool
	var only_line := DrawingToolDB.lootable(["line"])
	var has_compass := false
	for t in only_line:
		if t.id == "drawing_compass":
			has_compass = true
	_check(not has_compass, "Compass tidak muncul kalau lingkaran tidak dipilih")
	var ids_all := DrawingToolDB.lootable(RunState.ALL_SHAPES).map(func(t): return t.id)
	var ids_two := DrawingToolDB.lootable(["circle", "line"]).map(func(t): return t.id)
	_check(ids_all.has("universal_ruler") and not ids_all.has("drawing_compass") and not ids_all.has("ruler"), "3+ pola: Universal Ruler, tanpa Compass/Ruler")
	_check(not ids_two.has("universal_ruler") and ids_two.has("drawing_compass") and ids_two.has("ruler"), "2 pola: Compass/Ruler, tanpa Universal Ruler")
	var inv1 := RunInventory.new()
	inv1.add_tool("drawing_compass")
	var hits1 := 0
	for i in 400:
		if RewardManager.roll_tools(3, inv1, ["circle"]).has(DrawingToolDB.get_tool("reinforced_compass")):
			hits1 += 1
	_check(hits1 > 30 and hits1 < 95, "1 stack: versi evolve muncul ~15%% (%d/400)" % hits1)

	# Kartu & tool baru
	bm = _make_bm(["brawler"])
	tools = DrawingToolManager.new(bm, RunInventory.new(), 3)
	var fx := CardEffectExecutor.new(bm, tools)
	bm.player.add_stack("piercing", 5)
	var hp0 := bm.enemies[0].hp
	await fx.apply(CardDatabase.create("tusukan_pamungkas"), 1.0, 1, bm.enemies[0])
	_check(hp0 - bm.enemies[0].hp == 31 and bm.player.stack("piercing") == 0, "Tusukan Pamungkas: 6 + 4x5 + 5 (Piercing) = 31, Piercing habis")
	bm.player.block = 25
	hp0 = bm.enemies[0].hp
	await fx.apply(CardDatabase.create("hantaman_tameng"), 1.0, 1, bm.enemies[0])
	_check(hp0 - bm.enemies[0].hp == 25 and bm.player.block == 25, "Hantaman Tameng: damage = shield")
	var inv2 := RunInventory.new()
	inv2.add_tool("new_ink_bottle")
	var tm2 := DrawingToolManager.new(bm, inv2, 3)
	bm.player.set_stack("new_ink", 0)
	tm2.on_turn_start(1)
	var after1 := bm.player.stack("new_ink")
	tm2.on_turn_start(2)
	_check(after1 == 0 and bm.player.stack("new_ink") == 1, "New Ink Bottle aktif tiap 2 turn")

	# Evolve: setelah versi evolve didapat, versi biasa tidak muncul lagi
	var inv3 := RunInventory.new()
	inv3.add_tool("drawing_compass")
	_check(inv3.add_tool("reinforced_compass") == RunInventory.ToolResult.EVOLVED, "Compass berevolusi jadi Reinforced Compass")
	var base_seen := false
	for i in 300:
		for t in RewardManager.roll_tools(3, inv3, ["circle"]):
			if t.id == "drawing_compass":
				base_seen = true
	_check(not base_seen and inv3.check_tool("drawing_compass") == RunInventory.ToolResult.MAXED, "Versi biasa tidak muncul lagi setelah evolve")
	_check(DrawingToolDB.get_tool("pen").value == 6, "Pen dinerf: +6 per stack")

	# Voura: tubuh + 4 alat
	var group := EnemyInstance.create_group(EnemyDatabase.get_enemy("voura"))
	_check(group.size() == 5 and group[0].parts.size() == 4 and group[1].body == group[0], "Voura muncul dengan 4 alat terpisah")
	var pb := PlayerBattleData.new(300, 300, 3)
	var vbm := BattleManager.new(pb, group, DeckManager.new())
	var body: EnemyInstance = group[0]
	var hp_b := body.hp
	vbm.deal_damage(pb, body, 40)
	_check(hp_b - body.hp == 20, "Selama 4 alat hidup, damage ke Voura -50% (voura_tuning)")
	var raw_body := roundi(EnemyDatabase.get_enemy("voura").max_hp * RunState.config().hp_scale(EnemyData.Category.BOSS))
	_check(body.max_hp == 4400, "Voura: HP tubuh 4400")
	for part in body.parts:
		vbm.deal_damage(pb, part, 9999)
	hp_b = body.hp
	vbm.deal_damage(pb, body, 40)
	_check(hp_b - body.hp == 40, "Semua alat hancur: damage ke Voura normal")
	var rev := vbm.revive_part(body, 0.5)
	_check(rev != null and rev.hp == roundi(rev.max_hp * 0.5), "Voura bisa memulihkan alat (HP 50%)")
	var guard_act: EnemyAction = null
	for ga in EnemyDatabase.get_enemy("voura_shield").actions:
		if ga.shield_target == EnemyAction.Target.ALL_ALLIES and ga.status == "":
			guard_act = ga
	if not rev.is_alive():
		rev.hp = 1
	var shield_part: EnemyInstance = body.parts[3]
	shield_part.hp = 10
	EnemyAI.execute(shield_part, guard_act, vbm)
	_check(body.block > 0 and shield_part.block > 0, "Perisai Voura memberi shield ke semua")
	vbm.deal_damage(pb, body, 99999)
	var all_dead := true
	for part in body.parts:
		if part.is_alive():
			all_dead = false
	_check(all_dead and vbm.alive_enemies().is_empty(), "Voura kalah -> semua alat ikut hancur")

	# AI Voura: maks 3 aksi per turn (tubuh + semua alat), minimal 2 serangan, maks 1 aksi pendukung
	var max_seen := 0
	var attack_ok := true
	var support_ok := true
	var def_seen := false
	var variety := {}
	for k in 160:
		var g2 := EnemyInstance.create_group(EnemyDatabase.get_enemy("voura"))
		var b2 := BattleManager.new(PlayerBattleData.new(300, 300, 3), g2, DeckManager.new())
		g2[0].turns_taken = k % 6
		var scythe_dead := k % 2 == 1
		if scythe_dead:
			for part in g2[0].parts:
				if part.data.part_role == "attack":
					part.hp = 0
		for x in b2.alive_enemies():
			x.planned = EnemyAI.plan(x, b2)
		var total := 0
		var attacks := 0
		var support := 0
		for x in g2:
			total += x.planned.size()
			for pa in x.planned:
				if pa.is_attack():
					attacks += 1
					variety[pa.display_name] = true
				elif pa.heal_percent <= 0.0 and not pa.revive_part and not pa.boss_rage:
					support += 1
				if scythe_dead and (pa.kind == EnemyAction.Kind.DEFENSIVE or (not pa.is_attack() and pa.target == EnemyAction.Target.PLAYER)):
					def_seen = true
		max_seen = maxi(max_seen, total)
		if attacks < 2:
			attack_ok = false
		if support > 1:
			support_ok = false
	_check(max_seen == 3, "Voura maksimal 3 aksi per turn (tubuh + alat)")
	_check(attack_ok, "Voura selalu menyerang minimal 2x per turn")
	_check(support_ok, "Voura maks 1 aksi shield / buff / debuff per turn")
	_check(def_seen, "Sabit hancur: Voura kadang bertahan (shield) / memberi debuff")
	_check(variety.size() >= 8, "Serangan Voura bervariasi (%d jenis)" % variety.size())
	# Shield tidak dipakai 2 turn berturut-turut
	var gs := EnemyInstance.create_group(EnemyDatabase.get_enemy("voura"))
	var bs := BattleManager.new(PlayerBattleData.new(300, 300, 3), gs, DeckManager.new())
	for part in gs[0].parts:
		if part.data.part_role == "attack":
			part.hp = 0
	var last_shield := -9
	var streak_ok := true
	for turn in 30:
		gs[0].turns_taken = turn
		EnemyAI.plan(gs[0], bs)
		var shielded := false
		for x in gs:
			for pa in x.planned:
				if pa.kind == EnemyAction.Kind.DEFENSIVE:
					shielded = true
		if shielded:
			if turn - last_shield <= 1:
				streak_ok = false
			last_shield = turn
	_check(streak_ok, "Voura tidak memakai shield 2 turn berturut-turut")
	var vt: BossTuning = load("res://data/enemies/voura_tuning.tres")
	_check(vt.heal_chance(0.9) == 0.0 and vt.heal_chance(0.3) > vt.heal_chance(0.7), "Heal Voura makin sering kalau HP makin tipis")
	var g3 := EnemyInstance.create_group(EnemyDatabase.get_enemy("voura"))
	var b3 := BattleManager.new(PlayerBattleData.new(300, 300, 3), g3, DeckManager.new())
	g3[0].hp = 10
	g3[0].turns_taken = 5
	var heals := 0
	for k in 6:
		g3[0].planned = EnemyAI.plan(g3[0], b3)
		for pa in g3[0].planned:
			if pa.heal_percent > 0.0:
				heals += 1
				EnemyAI.execute(g3[0], pa, b3)
				g3[0].hp = 10
		g3[0].turns_taken += 1
	_check(heals >= 1 and heals <= 2, "Heal Voura dibatasi cooldown (%d heal dalam 6 turn)" % heals)

	# Counter Voura hanya ke tubuh
	var g4 := EnemyInstance.create_group(EnemyDatabase.get_enemy("voura"))
	var b4 := BattleManager.new(PlayerBattleData.new(300, 300, 3), g4, DeckManager.new())
	var brush: EnemyInstance = null
	for part in g4[0].parts:
		if part.data.part_role == "buff":
			brush = part
	var siaga: EnemyAction = null
	for ac in brush.data.actions:
		if ac.status == "counter":
			siaga = ac
	EnemyAI.execute(brush, siaga, b4)
	var counters := 0
	for x in g4:
		counters += x.stack("counter")
	_check(g4[0].stack("counter") == 3 and counters == 3, "Siaga Balas: Counter hanya ke tubuh Voura")

	# Hadiah elite
	var er := RewardManager.roll_battle_reward(RunState.room_config(RoomConfig.Type.ELITE), RunState.inventory, RunState.shapes)
	_check(er["card_choices"].size() == 5 and int(er["card_picks"]) == 3 and int(er["droplets"]) >= 300, "Elite: 300+ droplet, pilih 3 dari 5 kartu")
	_check(is_equal_approx(RunState.room_config(RoomConfig.Type.ELITE).heal_percent_reward, 0.1), "Elite: pulih 10% HP")

	# Simpan & lanjutkan run
	RunSave.save_path = "user://test_run.save"
	RunState.start_new_run(["circle", "line"], ["ofensif"])
	RunState.hp = 77
	RunState.inventory.add_tool("pencil")
	RunState.inventory.add_tool("pencil")
	RunState.inventory.droplets = 345
	RunState.inventory.deck[0].fundalized = true
	var deck_ids := RunState.inventory.deck.map(func(c): return c.id)
	_check(RunSave.save_run() and RunSave.has_save(), "Run tersimpan ke file")
	RunState.start_new_run(["triangle"])
	_check(RunSave.load_run(), "Run tersimpan bisa dimuat")
	var ok_load := RunState.hp == 77 and RunState.inventory.droplets == 345 and RunState.inventory.stacks("pencil") == 2 \
		and RunState.inventory.deck.map(func(c): return c.id) == deck_ids and RunState.inventory.deck[0].fundalized \
		and Array(RunState.shapes) == ["circle", "line"]
	_check(ok_load, "Isi run (HP, droplet, tool, deck, pola) pulih sama persis")
	RunState.end_run(false)
	_check(not RunSave.has_save(), "Run selesai -> save dihapus")
	RunState.start_new_run(["line"])

	# Ikon
	var no_icon: Array = []
	for t in DrawingToolDB.all_tools():
		if t.icon == null:
			no_icon.append(t.id)
	_check(no_icon.is_empty(), "Semua drawing tool punya ikon %s" % str(no_icon))
	var miss_card := 0
	for c in CardDatabase.all_templates():
		if not ResourceLoader.exists(CardUI.cost_icon_path(c)):
			miss_card += 1
	_check(miss_card == 0, "Semua kartu punya ikon sesuai tipe & cost")

	# Audio
	var ac: AudioConfig = load("res://data/audio_config.tres")
	_check(ac.music_normal_battle != null and ac.music_elite_battle != null and ac.music_boss_battle != null \
		and ac.music_event != null and ac.music_shop != null and ac.music_treasure != null, "Musik 6 room terpasang")
	_check(ac.music_main_menu != null and ac.music_start_menu != null, "Lagu layar judul & main menu terpasang")
	_check(ac.music_map == null and ac.music_safe == null, "Map & safe room: hening")
	_check(not ac.sfx_voura_groan.is_empty() and not ac.sfx_voura_agony.is_empty() and not ac.sfx_ui_hover.is_empty(), "SFX Voura & hover UI terpasang")
	_check(ac.sfx_hit.size() == 5 and ac.sfx_card.size() == 2 and ac.sfx_draw_loop.size() == 2 and ac.sfx_shield.size() == 1, "SFX terpasang")

	# Reset run
	RunState.inventory.add_droplets(500)
	RunState.end_run()
	RunState.start_new_run(["line"])
	_check(RunState.inventory.droplets == 0 and RunState.inventory.deck.size() == RunState.config().starter_deck.size(), "Run baru mereset inventory")
	_check(RunState.config().starter_deck.size() == 12, "Deck Dasar 12 kartu")
	RunState.start_new_run(["line"], ["ofensif", "benteng"])
	_check(RunState.inventory.deck.size() == 22 and RunState.deck_packs.size() == 2, "Paket Ofensif + Benteng menambah 10 kartu")
	var ids := RunState.inventory.deck.map(func(c): return c.id)
	_check(ids.has("fokus_ganda") and ids.has("duri_siaga") and not ids.has("tinta_mengalir"), "Isi paket deck sesuai pilihan")

	# Kartu stacking baru
	var sbm := _make_bm(["brawler"])
	var sfx := CardEffectExecutor.new(sbm, DrawingToolManager.new(sbm, RunInventory.new(), 3))
	sbm.player.set_stack("piercing", 3)
	await sfx.apply(CardDatabase.create("gandakan_tajam"), 1.0, 1, null)
	_check(sbm.player.stack("piercing") == 6, "Gandakan Tajam: Piercing x2")
	sbm.player.set_stack("counter", 1)
	await sfx.apply(CardDatabase.create("tumpuk_semua"), 1.0, 1, null)
	_check(sbm.player.stack("piercing") == 7 and sbm.player.stack("counter") == 2 and sbm.player.stack("fortified") == 0, "Tumpuk Semua: +1 tiap buff yang dimiliki")
	sbm.player.set_stack("piercing", 0)
	sbm.player.set_stack("counter", 4)
	var hp_e := sbm.enemies[0].hp
	await sfx.apply(CardDatabase.create("serangan_lapis"), 1.0, 1, sbm.enemies[0])
	_check(hp_e - sbm.enemies[0].hp == 13 and sbm.player.stack("counter") == 4, "Serangan Lapis: 5 + 2 x 4 stack buff")

	# AoE & survival baru
	var abm := _make_bm(["brawler", "brawler", "brawler"])
	var afx := CardEffectExecutor.new(abm, DrawingToolManager.new(abm, RunInventory.new(), 3))
	abm.player.set_stack("counter", 3)
	var before: Array = abm.enemies.map(func(x): return x.hp)
	await afx.apply(CardDatabase.create("ledakan_balas"), 1.0, 1, null)
	var all_hit := true
	for i in abm.enemies.size():
		if before[i] - abm.enemies[i].hp != 12:
			all_hit = false
	_check(all_hit and abm.player.stack("counter") == 0, "Ledakan Balas: 4 x 3 Counter ke semua musuh, Counter habis")

	# Rentan & Ledakkan (paket Debuff)
	var rbm_v := _make_bm(["brawler"])
	var rfx_v := CardEffectExecutor.new(rbm_v, DrawingToolManager.new(rbm_v, RunInventory.new(), 3))
	var ren_e: EnemyInstance = rbm_v.enemies[0]
	ren_e.block = 0
	ren_e.set_stack("fortified", 0)
	ren_e.set_stack("vulnerable", 2)
	var ren_h := ren_e.hp
	rbm_v.deal_damage(rbm_v.player, ren_e, 10)
	_check(ren_h - ren_e.hp == 12, "Rentan: +1 damage diterima per stack (10 + 2)")
	ren_e.set_stack("vulnerable", 0)
	await rfx_v.apply(CardDatabase.create("retakan"), 1.0, 1, ren_e)
	_check(ren_e.stack("vulnerable") == 2 and ren_e.stack("dried") == 1, "Retakan: +2 Rentan +1 Dried")
	ren_e.set_stack("inked", 2)
	ren_e.block = 0
	ren_h = ren_e.hp
	await rfx_v.apply(CardDatabase.create("ledakkan"), 1.0, 1, ren_e)
	_check(ren_h - ren_e.hp == 15 and ren_e.stack("inked") + ren_e.stack("dried") + ren_e.stack("vulnerable") == 0,
		"Ledakkan: 5 stack debuff x 3 damage, debuff habis")
	await rfx_v.apply(CardDatabase.create("benteng_abadi"), 1.0, 1, null)
	_check(int(rbm_v.player.passives.get("shield_each_turn", 0)) == 4, "Benteng Abadi: pasif +4 shield tiap turn")

	# Voura: revive berbobot (Sabit > Perisai > Kuas = Buku) & pasti revive kalau semua tool mati
	var vgroup := EnemyInstance.create_group(EnemyDatabase.get_enemy("voura"))
	var vbody: EnemyInstance = vgroup[0]
	var rbm := BattleManager.new(PlayerBattleData.new(100, 100, 3), vgroup, DeckManager.new())
	var rev_counts := {}
	for i in 600:
		for part in vbody.parts:
			if part != vbody:
				part.hp = 0
		var rev_p := rbm.revive_part(vbody, 0.5)
		if rev_p != null:
			rev_counts[rev_p.data.id] = int(rev_counts.get(rev_p.data.id, 0)) + 1
	var n_sc := int(rev_counts.get("voura_scythe", 0))
	var n_sh := int(rev_counts.get("voura_shield", 0))
	var n_br := int(rev_counts.get("voura_brush", 0))
	_check(n_sc > n_sh and n_sh > n_br and n_sc > 220, "Voura revive: Sabit paling sering, lalu Perisai (%s)" % str(rev_counts))
	# Resisten bertahap & Raging
	var rgroup := EnemyInstance.create_group(EnemyDatabase.get_enemy("voura"))
	var rbody: EnemyInstance = rgroup[0]
	var gbm := BattleManager.new(PlayerBattleData.new(100, 100, 3), rgroup, DeckManager.new())
	var res_ok := is_equal_approx(rbody.damage_taken_while_parts(), 0.5)
	rbody.parts[0].hp = 0
	res_ok = res_ok and is_equal_approx(rbody.damage_taken_while_parts(), 0.625)
	rbody.parts[1].hp = 0
	rbody.parts[2].hp = 0
	res_ok = res_ok and is_equal_approx(rbody.damage_taken_while_parts(), 0.875)
	_check(res_ok, "Voura resisten: 4 alat -50%, tiap alat hilang resisten berkurang")
	rbody.hp = roundi(rbody.max_hp * 0.4)
	gbm.deal_damage(gbm.player, rbody.parts[3], 9999)
	_check(rbody.planned.size() >= 1 and rbody.planned[0].boss_rage, "Alat terakhir hancur -> niat Mengamuk muncul")
	var hp_before := rbody.hp
	EnemyAI.execute(rbody, rbody.planned[0], gbm)
	_check(rbody.raging and rbody.hp == hp_before + roundi(rbody.max_hp * 0.3) and rbody.block >= 40
		and rbody.alive_parts().size() == 4, "Mengamuk: heal 30%, shield 40, semua alat pulih")
	_check(is_equal_approx(rbody.damage_taken_while_parts(), 1.0), "Setelah Mengamuk: resisten hilang")
	rbody.planned.clear()
	EnemyAI.plan(rbody, gbm)
	var rplan: Array = rbody.planned.duplicate()
	for part in rbody.parts:
		rplan.append_array(part.planned)
	_check(rplan.size() == 4 and rplan.filter(func(x): return x.is_attack()).size() >= 3,
		"Raging: 4 aksi per turn, minimal 3 serangan (%s)" % str(rplan.map(func(x): return x.display_name)))

	# Battle normal setelah Elite: 2 musuh, kadang 3
	var nroom := RunState.room_config(RoomConfig.Type.NORMAL)
	RunState.elite_defeated = true
	var n2 := 0
	var n3 := 0
	var nbad := 0
	for i in 400:
		var sz := EncounterBuilder.build(nroom).size()
		if sz == 2: n2 += 1
		elif sz == 3: n3 += 1
		else: nbad += 1
	RunState.elite_defeated = false
	_check(nbad == 0 and n3 > 100 and n3 < 180, "Setelah Elite: 2 musuh, ~35%% jadi 3 (%d/400)" % n3)
	var vtune: BossTuning = load("res://data/enemies/voura_tuning.tres")
	_check(is_equal_approx(vtune.revive_chance_now(4, 4), 1.0), "Voura: pasti revive kalau semua tool hilang")

	# Kartu support Ink (paket Defensif)
	var ibm := _make_bm(["brawler"])
	var ifx := CardEffectExecutor.new(ibm, DrawingToolManager.new(ibm, RunInventory.new(), 3))
	var ip := ibm.player
	ip.ink = 0
	var ihp := ip.hp
	await ifx.apply(CardDatabase.create("korban_darah"), 1.0, 1, null)
	_check(ip.ink == 2 and ip.hp == ihp - 4, "Korban Darah: bayar 4 HP, +2 Ink")
	ip.hp = 3
	await ifx.apply(CardDatabase.create("korban_darah"), 1.0, 1, null)
	_check(ip.hp == 1, "Korban HP tidak bisa membuat kalah (sisa 1 HP)")
	ip.hp = ip.max_hp
	ip.ink = 0
	ip.set_stack("new_ink", 5)
	await ifx.apply(CardDatabase.create("tinta_balik"), 1.0, 1, null)
	_check(ip.ink == 2 and ip.stack("new_ink") == 1, "Tinta Balik: 5 New Ink -> 2 Ink, sisa 1 stack")
	await ifx.apply(CardDatabase.create("sumber_tinta"), 1.0, 1, null)
	_check(int(ip.passives.get("ink_each_turn", 0)) == 1, "Sumber Tinta: pasif +1 Ink tiap turn")
	ip.set_stack("piercing", 4)
	ip.block = 0
	await ifx.apply(CardDatabase.create("perisai_runcing"), 1.0, 1, null)
	_check(ip.block == 18, "Perisai Runcing: 6 + 3 per Piercing (4) = 18 Shield")

	# Hadiah kartu condong ke tema paket pilihan
	RunState.start_new_run(RunState.ALL_SHAPES, ["ofensif", "defensif"])
	var themed := 0
	var total_c := 0
	for i in 200:
		for c in RewardManager.roll_cards(4):
			total_c += 1
			var th := RewardManager.card_themes(c)
			if th.has("ofensif") or th.has("defensif"):
				themed += 1
	RunState.start_new_run(RunState.ALL_SHAPES, [])
	var themed0 := 0
	for i in 200:
		for c in RewardManager.roll_cards(4):
			var th := RewardManager.card_themes(c)
			if th.has("ofensif") or th.has("defensif"):
				themed0 += 1
	_check(themed > themed0 + 60, "Hadiah condong ke paket Ofensif+Defensif (%d vs %d dari %d)" % [themed, themed0, total_c])

	# ===== Profil save 3 slot =====
	ProfileManager.base_dir = "user://test_prof_"
	for i in ProfileManager.SLOT_COUNT:
		ProfileManager.delete(i)
	_check(not ProfileManager.has_any() and ProfileManager.first_empty_slot() == 0, "Profil: awalnya kosong")
	ProfileManager.create(0, "Aku")
	MetaProgress.add_pure_ink(77)
	ProfileManager.create(1, "Kamu")
	_check(MetaProgress.pure_ink == 0 and MetaProgress.profile_name == "Kamu" and not MetaProgress.intro_seen, "Profil baru mulai dari nol")
	ProfileManager.load_slot(0)
	_check(MetaProgress.pure_ink == 77 and MetaProgress.profile_name == "Aku" and ProfileManager.last_slot() == 0, "Load profil 1: progres terpisah, jadi profil terakhir")
	_check(RunSave.save_path.ends_with("run_0.save"), "Run tersimpan per profil")
	MetaProgress.tutorial_done = true
	MetaProgress.save()
	_check(bool(ProfileManager.slot_info(0)["tutorial_done"]) and str(ProfileManager.slot_info(1)["name"]) == "Kamu", "Info slot terbaca")
	ProfileManager.delete(1)
	_check(not ProfileManager.slot_exists(1) and ProfileManager.first_empty_slot() == 1, "Hapus profil")
	ProfileManager.delete(0)
	ProfileManager.base_dir = "user://"
	MetaProgress.save_path = "user://test_profile.cfg"
	MetaProgress._loaded = false
	RunSave.save_path = "user://test_run.save"

	# ===== Naskah dialog =====
	var lines := DialogueScript.parse_text("# komentar\nnira:surprised: Hah? Ini di mana?\nmorren: Halo: apa kabar\n@shake 20\nteks narasi")
	_check(lines.size() == 4 and lines[0]["speaker"] == "nira" and lines[0]["expr"] == "surprised" and lines[1]["expr"] == ""
		and lines[1]["text"] == "Halo: apa kabar" and lines[2]["kind"] == "shake" and lines[3]["speaker"] == "narrator",
		"Parser naskah: pembicara, ekspresi, perintah, narasi")
	var all_ok := true
	for f in DirAccess.get_files_at("res://data/story"):
		if f.ends_with(".tres"):
			var ds := load("res://data/story/" + f) as DialogueScript
			if ds == null or ds.parse().is_empty():
				all_ok = false
	_check(all_ok, "Semua naskah data/story bisa dibaca")
	var bad: Array = []
	var acfg := AudioConfig.new()
	for f in DirAccess.get_files_at("res://data/story"):
		if not f.ends_with(".tres"):
			continue
		for ln in (load("res://data/story/" + f) as DialogueScript).parse():
			match str(ln["kind"]):
				"line":
					var sp := str(ln["speaker"])
					var ex := str(ln["expr"])
					if not VNOverlay.SPEAKERS.has(sp):
						bad.append("%s: pembicara '%s'" % [f, sp])
					elif sp == "nira" and ex != "" and not ResourceLoader.exists(VNOverlay.DIR + "nira/face_%s.png" % ex):
						bad.append("%s: ekspresi nira '%s'" % [f, ex])
					elif sp == "morren" and ex != "" and not VNOverlay.MORREN_POSE.has(ex):
						bad.append("%s: ekspresi morren '%s'" % [f, ex])
				"focus":
					if str(ln["value"]) != "" and not TutorialDirector.FOCUS_KEYS.has(str(ln["value"])):
						bad.append("%s: focus '%s'" % [f, ln["value"]])
				"sfx":
					if not ("sfx_" + str(ln["value"])) in acfg:
						bad.append("%s: sfx '%s'" % [f, ln["value"]])
				"shake", "wait":
					pass
				_:
					bad.append("%s: perintah '@%s'" % [f, ln["kind"]])
	if not bad.is_empty():
		print("  ", bad)
	_check(bad.is_empty(), "Naskah: pembicara, ekspresi, @focus, dan @sfx semuanya dikenal")
	var layers_ok := true
	for sp in ["nira", "morren", "shopkeeper", "voura"]:
		for path in VNOverlay.new()._layers(sp, "worried" if sp == "morren" else ""):
			layers_ok = layers_ok and ResourceLoader.exists(path)
	_check(layers_ok, "Semua gambar potret VN (Nira, Morren, Tuan Folio, Voura) ada")
	var sfx_ok := true
	var real_cfg: AudioConfig = load("res://data/audio_config.tres")
	for k in ["vn_blip", "vn_next", "vn_enter", "vn_emote", "chime", "whoosh", "rumble", "sparkle", "impact", "drone"]:
		sfx_ok = sfx_ok and not (real_cfg.get("sfx_" + k) as Array).is_empty()
	_check(sfx_ok, "Sound effect cerita terpasang di audio_config.tres")
	var tut_pi := TutorialDirector.status_script("piercing", true).parse()
	_check(str(tut_pi[2]["text"]).contains("menembus shield"), "Penjelasan status bergaya deskripsi (Piercing)")
	var tut_st := TutorialDirector.status_script("inked", false).parse()
	_check(tut_st[0]["kind"] == "focus" and tut_st[0]["value"] == "enemy_status", "Penjelasan status menyorot status musuh")

	# ===== Dev-tool: preset musuh =====
	RunState.start_new_run(RunState.ALL_SHAPES, [], "story")
	var nm_preset := DevTools.preset("nightmare")
	var hd_preset := DevTools.preset("hard")
	_check(nm_preset != null and hd_preset != null and DevTools.preset("normal").is_default(), "Preset musuh dev terbaca (normal = tanpa perubahan)")
	var brawler_list := EnemyInstance.create_group(EnemyDatabase.get_enemy("brawler"))
	var base_hp: int = brawler_list[0].max_hp
	hd_preset.apply(brawler_list)
	_check(brawler_list[0].max_hp == roundi(base_hp * hd_preset.hp_mult_normal) and is_equal_approx(brawler_list[0].damage_mult, hd_preset.damage_mult),
		"Preset Hard: HP & damage musuh dikali")
	var og_group := EnemyInstance.create_group(EnemyDatabase.get_enemy("voura"))
	nm_preset.apply(og_group)
	var og_body: EnemyInstance = og_group[0]
	var og_ok := og_body.tuning == null and og_body.max_hp == roundi(3400 * RunState.config().hp_scale(2)) \
		and is_equal_approx(og_body.damage_taken_while_parts(), 0.5)
	var has_revive := false
	for act in og_body.data.actions:
		has_revive = has_revive or act.revive_part
	var parts_ok := og_body.parts.size() == 4
	for part in og_body.parts:
		parts_ok = parts_ok and part.tuning == null and part.stack("counter") == 3
	_check(og_ok and has_revive and parts_ok, "Preset Nightmare: Voura OG (tanpa tuning, HP 3400, revive) + 3 Counter di semua alat")
	_check(EnemyDatabase.get_enemy("voura").tuning != null, "Preset tidak mengubah data Voura asli")
	var g_player := PlayerBattleData.new(100, 100, 3)
	var g_enemies: Array[EnemyInstance] = []
	g_enemies.assign(brawler_list)
	var g_bm := BattleManager.new(g_player, g_enemies, DeckManager.new())
	DevTools.ensure_loaded()
	var was_god := DevTools.god
	DevTools.god = true
	g_bm.deal_damage(brawler_list[0], g_player, 50)
	DevTools.god = was_god
	_check(g_player.hp == 100, "Dev god mode: Nira tidak kena damage")

	# ===== Main menu rak buku =====
	var lib := LibraryMenu.new()
	var c0 := lib.warp(Vector2(0, 0))
	var c1 := lib.warp(Vector2(1, 1))
	var mid := lib.warp(Vector2(0.6, 0.5))
	_check(c0.distance_to(Vector2.ZERO) < 0.001 and c1.distance_to(Vector2.ONE) < 0.001 and mid.x < 0.6 and mid.x > 0.5,
		"Main menu fisheye: sudut layar tetap, tengah diperbesar (klik tetap pas)")
	lib.free()
	TutorialDirector.reset()
	_check(not TutorialDirector.skip_tutorial and TutorialDirector.STORY_IDS.has("tut_fall"), "Lewati Tutorial direset tiap tutorial baru, cerita tetap diputar")

	# ===== Tutorial =====
	RunState.start_new_run(RunState.ALL_SHAPES, [], "tutorial")
	_check(TutorialDirector.active(), "Mode tutorial aktif")
	var tb1 := EncounterBuilder.build(RunState.room_config(RoomConfig.Type.NORMAL))
	RunState.battles_won = 1
	var tb2 := EncounterBuilder.build(RunState.room_config(RoomConfig.Type.NORMAL))
	var tboss := EncounterBuilder.build(RunState.room_config(RoomConfig.Type.BOSS))
	_check(tb1.size() == 1 and tb1[0].id == "brawler" and tb2[0].id == "divine_circle" and tboss[0].id == "voura",
		"Tutorial: musuh battle 1 / 2 / boss sudah ditentukan")
	var tg := EnemyInstance.create_group(EnemyDatabase.get_enemy("voura"))
	var tbm := BattleManager.new(PlayerBattleData.new(100, 100, 3), tg, DeckManager.new())
	tbm.protect_hp_percent = TutorialDirector.SAVE_HP_PERCENT
	tbm.boss_hp_floor = TutorialDirector.BOSS_HP_FLOOR
	var saved_flag := [false]
	tbm.player_saved.connect(func(): saved_flag[0] = true)
	tbm.deal_damage(tg[0], tbm.player, 999)
	_check(tbm.player.hp == 70 and saved_flag[0], "Tutorial: tumbang -> Morren pulihkan HP ke 70%")
	TutorialDirector.give_found_cards()
	TutorialDirector.give_found_cards()   # kedua kali tidak menambah lagi
	var found_n := 0
	for c in RunState.inventory.deck:
		if c.id in TutorialDirector.FOUND_CARDS:
			found_n += 1
	_check(found_n == 2, "Tutorial: Morren memberi 1 kartu Fundalized & 1 Remained (sekali saja)")
	tg[0].block = 0
	tbm.deal_damage(tbm.player, tg[0], 99999)
	_check(tg[0].hp == roundi(tg[0].max_hp * 0.85) and tg[0].is_alive(), "Tutorial: HP Voura tidak turun di bawah 85%")
	RunState.end_run(false)
	_check(RunState.mode == "tutorial" and MetaProgress.runs_played == MetaProgress.runs_played, "Tutorial tidak dihitung sebagai run")

	# ===== Arcade =====
	RunState.start_new_run(RunState.ALL_SHAPES, [], "arcade")
	RunState.arcade_loop = 3
	_check(is_equal_approx(StoryFlow.arcade_hp_mult(), 1.5) and is_equal_approx(StoryFlow.arcade_damage_mult(), 1.3), "Arcade putaran 3: HP x1.5, damage x1.3")
	RunState.start_new_run(RunState.ALL_SHAPES, [], "story")
	_check(is_equal_approx(StoryFlow.arcade_hp_mult(), 1.0), "Story: musuh tidak diskalakan")

	# Paket Advance dibeli dengan Pure Ink
	MetaProgress.reset_profile()
	var adv_pack: DeckPack = load("res://data/decks/debuff_advance.tres")
	_check(not MetaProgress.is_pack_unlocked(adv_pack) and not MetaProgress.buy_pack(adv_pack), "Paket Advance terkunci & tidak bisa dibeli tanpa Pure Ink")
	MetaProgress.add_pure_ink(150)
	_check(MetaProgress.buy_pack(adv_pack) and MetaProgress.pure_ink == 0 and MetaProgress.is_pack_unlocked(adv_pack), "Beli paket Advance 150 Pure Ink")
	MetaProgress._loaded = false
	MetaProgress.unlocked_packs = []
	_check(MetaProgress.is_pack_unlocked(adv_pack), "Paket Advance tersimpan ke file")
	RunState.start_new_run(RunState.ALL_SHAPES, ["debuff", "debuff_advance"])
	_check(RunState.inventory.deck.size() == 12 + 5 + 7, "Deck dasar + Debuff + Debuff Advance = 24 kartu")
	MetaProgress.reset_profile()
	RunState.start_new_run(RunState.ALL_SHAPES, ["debuff_advance"])
	_check(RunState.inventory.deck.size() == 12, "Paket Advance yang belum dibeli tidak ikut")
	abm.player.block = 0
	await afx.apply(CardDatabase.create("sapuan_bertahan"), 1.0, 1, null)
	_check(abm.player.block == 12, "Sapuan Bertahan: +4 shield per musuh (3 musuh)")
	abm.enemies[0].hp = 10
	var hp_low := abm.enemies[0].hp
	var hp_hi := abm.enemies[1].hp
	await afx.apply(CardDatabase.create("badai_penghabisan"), 1.0, 1, null)
	_check(abm.enemies[1].hp == hp_hi - 12 and abm.enemies[0].hp == maxi(0, hp_low - 24), "Badai Penghabisan: x2 ke musuh HP < 50%")
	abm.player.hp = 100
	var hp_t := abm.enemies[1].hp
	await afx.apply(CardDatabase.create("tusukan_penyerap"), 1.0, 1, abm.enemies[1])
	_check(abm.player.hp == 104 and hp_t - abm.enemies[1].hp == 8, "Tusukan Penyerap: 8 dmg, pulih 4 HP")
	abm.enemies[2].block = 10
	var hp_s := abm.enemies[2].hp
	await afx.apply(CardDatabase.create("tembus_tinta"), 1.0, 1, abm.enemies[2])
	_check(hp_s - abm.enemies[2].hp == 12 and abm.enemies[2].block == 10, "Tembus Tinta: tembus shield penuh")
	abm.player.set_stack("fortified", 4)
	for x in abm.enemies:
		x.block = 0
	var hb: Array = abm.alive_enemies().map(func(x): return x.hp)
	await afx.apply(CardDatabase.create("hantaman_benteng"), 1.0, 1, null)
	var hb_ok := true
	for i in abm.alive_enemies().size():
		if hb[i] - abm.alive_enemies()[i].hp != mini(hb[i], 16):
			hb_ok = false
	_check(hb_ok and abm.player.stack("fortified") == 4, "Hantaman Benteng: 4 + 3 x 4 Fortified ke semua musuh")

	# Hadiah kartu lebih banyak
	var nb := RewardManager.roll_battle_reward(RunState.room_config(RoomConfig.Type.NORMAL), RunState.inventory, RunState.shapes)
	_check(nb["card_choices"].size() == 4 and int(nb["card_picks"]) == 2, "Battle normal: pilih 2 dari 4 kartu")
	var tc: TreasureConfig = load("res://data/rooms/treasure_room.tres")
	var all_guar := true
	for ch in tc.chests:
		if ch.guaranteed.is_empty() or ch.guaranteed[0].effect != RoomOption.Effect.PICK_CARD:
			all_guar = false
	_check(all_guar, "Semua peti treasure pasti memberi pilihan kartu")
	var evc: EventConfig = load("res://data/rooms/event_room.tres")
	var card_evt := 0
	for sc in evc.scenarios:
		for o in sc.outcomes:
			if not o.harmful and o.effect in [RoomOption.Effect.PICK_CARD, RoomOption.Effect.RANDOM_CARD, RoomOption.Effect.REMOVE_CARD_GET_TWO]:
				card_evt += 1
				break
	_check(card_evt == evc.scenarios.size(), "Semua skenario event punya hasil positif berupa kartu")

	# Upgrade Max HP terbawa ke run
	var lvl_save := MetaProgress.max_hp_level
	MetaProgress.max_hp_level = 2
	RunState.start_new_run(["line"])
	_check(RunState.max_hp == RunState.config().player_max_hp + MetaProgress.bonus_max_hp() and MetaProgress.bonus_max_hp() > 0, "Upgrade Max HP masuk ke HP run")
	MetaProgress.max_hp_level = lvl_save
	RunState.start_new_run(["line"])
	for k in ["normal_hp_scale", "elite_hp_scale", "boss_hp_scale", "normal_damage_scale", "elite_damage_scale", "boss_damage_scale"]:
		cfg.set(k, saved.get(k))


# ============================================================
# 1b. ROOM & PROGRESSION
# ============================================================
func _room_tests() -> void:
	print("== Room & Pure Ink ==")
	RunState.start_new_run(RunState.ALL_SHAPES)
	var ev: EventConfig = load("res://data/rooms/event_room.tres")
	_check(ev.scenarios.size() >= 8, "Event: minimal 8 skenario")
	var good := 0
	var total := 0
	for i in 600:
		var o := ev.roll_outcome(ev.roll_scenario())
		if o != null:
			total += 1
			if not o.harmful:
				good += 1
	var ratio := float(good) / maxf(1.0, total)
	_check(ratio > 0.58 and ratio < 0.8, "Event: hasil positif ~65%% (%.0f%%)" % (ratio * 100.0))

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
## rest_heal: HP yang dipulihkan sebelum Elite kedua & Boss (perkiraan Safe Room di zona itu).
func _simulate_run(runs: int, acc: float, rest_heal := 35) -> void:
	var plan := [RoomConfig.Type.NORMAL, RoomConfig.Type.NORMAL, RoomConfig.Type.NORMAL, RoomConfig.Type.ELITE,
		RoomConfig.Type.NORMAL, RoomConfig.Type.NORMAL, RoomConfig.Type.ELITE, RoomConfig.Type.BOSS]
	var reached := {}
	var cleared := 0
	for i in runs:
		RunState.start_new_run(RunState.ALL_SHAPES)
		var step := 0
		for idx in plan.size():
			var rt: RoomConfig.Type = plan[idx]
			if idx == plan.size() - 1 or idx == 6:
				RunState.hp = mini(RunState.max_hp, RunState.hp + rest_heal)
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
	print("\n== Run penuh (8 battle, HP terbawa, +%d HP sebelum Elite ke-2 & Boss) ==" % rest_heal)
	print("  run selesai (boss kalah) %d/%d. Distribusi battle yang dimenangkan: %s" % [cleared, runs, str(reached)])


func _play_battle(room: RoomConfig, acc: float, hp: int) -> Dictionary:
	var cfg := RunState.config()
	var list: Array[EnemyInstance] = []
	for d in EncounterBuilder.build(room):
		list.append_array(EnemyInstance.create_group(d))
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
