@tool
extends Control
## Koordinator battle (script untuk root scenes/battle/battle.tscn).
## Tugasnya hanya menyambungkan sistem + menangani input pemain.
## Logic ada di: BattleManager, TurnManager, DeckManager, CardEffectExecutor,
## DrawingToolManager, StatusEffectExecutor, EnemyAI. Tampilan di: BattleUI, BattleFX, EnemyView.
##
## Room yang dimainkan = RunState.current_room (normal / elite / boss). Data musuh, reward, dan
## kesulitan gambar diambil dari data/rooms/*.tres. Angka run ada di data/run_config.tres.

# ===== SISTEM =====
var player: PlayerBattleData
var deck: DeckManager
var fx: BattleFX
var bm: BattleManager
var tools: DrawingToolManager
var effects: CardEffectExecutor
var turns: TurnManager
var ui: BattleUI
var room: RoomConfig

# ===== STATE PEMILIHAN KARTU / BUKU =====
var pending_cards: Array[CardData] = []   # kartu yang sedang ada di buku
var hand_backup: Array[CardData] = []     # isi tangan sebelum buku dibuka (untuk Batal)
var pending_target: EnemyInstance         # target kartu yang sedang digambar
var busy := false                         # true selagi efek kartu / giliran musuh diproses
var _pile_popup: Control                  # popup daftar pile yang sedang terbuka

# ===== ROOM =====
## Tipe battle room scene ini. Diatur di scene normal / elite / boss battle room
## (scenes/dungeon/rooms/...). Musuh & reward diambil dari data/rooms/<tipe>_battle.tres.
@export var room_type: RoomConfig.Type = RoomConfig.Type.NORMAL
@export_group("Background (kosong = gambar bawaan)")
@export var background_top: Texture2D
@export var background_bottom: Texture2D
@export var background_overlay: Texture2D
## Centang supaya tidak memakai overlay bawaan (contoh arena boss)
@export var no_overlay: bool = false
## Geser gambar ground ke bawah (px, layar 1920x1080) supaya permukaannya pas dengan kaki karakter
@export var ground_offset_y: float = 0.0
@export_group("")

# ===== TAMPILAN =====
# Posisi buku, kartu di tangan, Nira, musuh, pesan, dan pile Fundalized diatur dari node "Layout"
# (lihat battle_layout.gd). Di editor, geser kotak di dalam Layout dan preview battle ikut berubah.
var layout: BattleLayout
var _dragging_card: CardUI


func _ready() -> void:
	if Engine.is_editor_hint():
		_setup_editor_preview()
		return
	_setup_runtime()


func _setup_editor_preview() -> void:
	# Editor membangun preview UI (tanpa mengocok deck / memulai giliran) supaya posisi
	# kotak Layout langsung terlihat hasilnya. Preview dibangun ulang tiap kotak digeser.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_apply_font()
	room = RoomConfig.new()
	layout = get_node_or_null("Layout") as BattleLayout
	if layout != null and not layout.layout_changed.is_connected(_rebuild_editor_preview):
		layout.layout_changed.connect(_rebuild_editor_preview)
	_rebuild_editor_preview()


func _rebuild_editor_preview() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	for child in get_children():
		if child != layout and child.owner == null:   # hanya node buatan script (bukan node scene)
			remove_child(child)
			child.queue_free()
	var no_enemies: Array[EnemyInstance] = []
	_setup_systems(no_enemies)
	_create_ui()
	ui.refresh(bm, 3)
	if layout != null:
		move_child(layout, -1)   # kotak panduan di atas preview supaya mudah dipilih


func _setup_runtime() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	RunState.ensure_active()   # scene dijalankan langsung (F6): mulai run dengan semua pola
	RunState.current_room = room_type
	room = RunState.room_config(room_type)
	GameAudio.music(["normal_battle", "elite_battle", "boss_battle"][clampi(int(room_type), 0, 2)])
	layout = get_node_or_null("Layout") as BattleLayout
	_apply_font()
	var enemy_list: Array[EnemyInstance] = []
	for d in EncounterBuilder.build(room):
		enemy_list.append_array(EnemyInstance.create_group(d))
	if RunState.mode == "arcade" and RunState.arcade_loop > 1:
		# Arcade: tiap putaran musuh makin kuat
		for e in enemy_list:
			e.max_hp = roundi(e.max_hp * StoryFlow.arcade_hp_mult())
			e.hp = e.max_hp
			e.damage_mult *= StoryFlow.arcade_damage_mult()
	DevTools.apply_enemy_preset(enemy_list)   # dev-tool: preset kesulitan musuh untuk testing
	_setup_systems(enemy_list)
	_create_ui()
	ui.build_enemies(bm.enemies)
	ui.book.drawing_tolerance = room.drawing_tolerance
	ui.book.shape_pool = RunState.shapes
	if TutorialDirector.active() and TutorialDirector.battle_tag(room) == "b2":
		TutorialDirector.give_found_cards()   # Morren memberi kartu Fundalized & Remained temuannya
	deck.build_for_battle(RunState.inventory.battle_deck())
	if TutorialDirector.active() and TutorialDirector.battle_tag(room) == "b2":
		# taruh kartu temuan Morren di atas deck supaya langsung terambil dan bisa dijelaskan
		for c in deck.draw_pile.duplicate():
			if c.id in TutorialDirector.FOUND_CARDS:
				deck.draw_pile.erase(c)
				deck.draw_pile.append(c)
	await get_tree().process_frame   # tunggu layout supaya VFX tahu posisi karakter
	if TutorialDirector.active():
		_setup_tutorial()
	var first_active := turns.start_turn()
	if TutorialDirector.active():
		busy = true
		_refresh_all()
		await get_tree().create_timer(1.1).timeout   # tunggu animasi kartu ditarik selesai (sorotan tutorial)
		await TutorialDirector.once(self, {"b1": "tut_b1_start", "b2": "tut_b2_start", "elite": "tut_elite", "boss": "tut_boss_pre"}[_tut_tag])
	elif _story_boss():
		# Story mode: Nira berhadapan lagi dengan Voura
		busy = true
		_refresh_all()
		await get_tree().create_timer(0.8).timeout
		await VNOverlay.play(self, "story_boss_pre", {"dim": 0.3})
	_begin_player_turn(first_active)


func _setup_systems(enemy_list: Array[EnemyInstance]) -> void:
	var cfg := RunState.config()
	# Max HP run (sudah termasuk upgrade Max HP dari Pure Ink). Dulu pakai cfg.player_max_hp -> upgrade hilang.
	var run_max := RunState.max_hp if RunState.active and RunState.max_hp > 0 else cfg.player_max_hp + MetaProgress.bonus_max_hp()
	player = PlayerBattleData.new(RunState.hp if RunState.active else run_max, run_max, cfg.base_ink)
	deck = DeckManager.new(cfg.max_hand, cfg.reshuffle_threshold)
	fx = BattleFX.new(self)
	bm = BattleManager.new(player, enemy_list, deck, room)
	bm.presentation_requested.connect(_on_presentation_requested)
	bm.pick_handler = _pick_from_hand
	bm.state_changed.connect(_refresh_all)
	bm.battle_ended.connect(_on_battle_ended)
	bm.enemy_added.connect(_on_enemy_added)
	tools = DrawingToolManager.new(bm, RunState.inventory, cfg.base_ink)
	effects = CardEffectExecutor.new(bm, tools)
	turns = TurnManager.new(bm, tools, cfg.draw_per_turn)
	turns.wait = _wait
	turns.turn_started.connect(_on_turn_started)
	turns.enemy_phase_started.connect(func(): ui.set_message("Giliran musuh..."))
	turns.enemy_acting.connect(func(e: EnemyInstance, a: EnemyAction): ui.set_message("%s: %s" % [e.display_name, a.display_name]))


func _wait(seconds: float) -> void:
	if is_inside_tree():
		await get_tree().create_timer(seconds).timeout


func _on_presentation_requested(event_name: String, target: Combatant, payload: Variant) -> void:
	match event_name:
		"hit":
			GameAudio.sfx("hit")
			fx.hit(target, int(payload))
		"shield":
			GameAudio.sfx("shield")
			fx.shield(target, int(payload))
		"heal":
			fx.heal(target, int(payload))
		"text":
			fx.text(target, str(payload))
		"status":
			fx.status(target, str(payload))
			if TutorialDirector.active() and not TutorialDirector.seen.has("status_" + str(payload)):
				TutorialDirector.seen["status_" + str(payload)] = true   # Morren menjelaskan status ini
				_story_queue.append(TutorialDirector.status_script(str(payload), target == null or target.is_player()))
				if target != null and not target.is_player():
					_tut_status_enemy = target as EnemyInstance
		"counter":
			fx.counter(target, payload as Combatant)
		"blocked":
			GameAudio.sfx("shield")
			fx.blocked(target)
		"detonate":
			fx.detonate(target, int(payload))
		"rage":
			fx.rage(target)
			if target is EnemyInstance and (target as EnemyInstance).data.id == "voura":
				GameAudio.sfx("voura_groan")
		"defeated", "revived":
			if event_name == "defeated" and target is EnemyInstance:
				var de := target as EnemyInstance
				if de.is_part() and de.body.data.id == "voura":
					GameAudio.sfx("voura_groan", -6.0)   # Voura mengerang saat alatnya hancur
				elif not de.is_part() and de.data.id == "voura" and _story_boss():
					# story: Voura tidak menghilang saat mati, tetap di tempat sampai animasi outro
					var dv: EnemyView = ui.enemy_views.get(de)
					if dv != null:
						dv.force_visible = true
			_refresh_all()
			if event_name == "defeated" and _story_boss() and target is EnemyInstance:
				var part := target as EnemyInstance
				if part.is_part() and part.body.is_alive() and not part.body.raging \
						and part.body.alive_parts().is_empty() and not _story_seen.has("rage"):
					_story_seen["rage"] = true    # semua alat Voura hancur -> VN sebelum Mengamuk
					_story_queue.append("story_voura_rage")


func _on_enemy_added(e: EnemyInstance) -> void:
	if not e.is_part():
		DevTools.apply_enemy_preset([e])   # musuh panggilan juga ikut preset dev
	ui.add_enemy_view(e)
	_refresh_all()


# Membuat UI (posisi dari node Layout) lalu menyambungkan sinyalnya.
func _create_ui() -> void:
	ui = BattleUI.new(self)
	ui.layout = layout
	ui.bg_top_override = background_top
	ui.bg_bottom_override = background_bottom
	ui.bg_overlay_override = background_overlay
	ui.no_overlay = no_overlay
	ui.ground_offset_y = ground_offset_y
	ui.on_card_pressed = _on_card_pressed
	ui.on_enemy_clicked = _on_enemy_clicked
	ui.on_inventory_pressed = _open_inventory
	ui.on_card_drag_started = _on_card_drag_started
	ui.on_card_drag_moved = _on_card_drag_moved
	ui.on_card_drag_released = _on_card_drag_released
	ui.build()
	fx.view_of = ui.view_for

	ui.book.confirmed.connect(_on_book_confirmed)
	ui.book.cancelled.connect(_on_book_cancelled)
	ui.book.skip_pressed.connect(_on_end_turn_pressed)   # pita 1 = end turn
	ui.book.deck_pressed.connect(func(): _open_pile_popup("Card in deck", deck.draw_pile, "Urutan kartu diacak"))
	ui.book.discard_pressed.connect(func(): _open_pile_popup("Discard pile", deck.discard_pile, "Kembali ke deck saat deck habis"))
	ui.restart_button.visible = false
	ui.build_fundalized_pile(func(): _open_pile_popup("Fundalized", deck.fundalized_pile, "Dimainkan sekali per room. Tidak kembali ke deck"))


# Pasang font ke semua teks. Semua UI anak node ini, jadi otomatis ikut tema.
func _apply_font() -> void:
	var font: Font = load(BattleConfig.GAME_FONT)
	if font == null:
		return
	var t := Theme.new()
	t.default_font = font
	theme = t


func _refresh_all() -> void:
	if ui == null:
		return
	ui.refresh(bm, tools.max_ink())


# ============================================================
# ALUR TURN
# ============================================================
func _on_turn_started(turn: int) -> void:
	ui.set_message("%s - Turn %d - Giliran kamu. Klik musuh untuk memilih target." % [room.display_name, turn] \
		if bm.alive_enemies().size() > 1 else "%s - Turn %d - Giliran kamu" % [room.display_name, turn])


## Dipanggil setelah start_turn(). active = false berarti giliran pemain dilewati (Painted).
func _begin_player_turn(active: bool) -> void:
	while not active and not bm.game_over:
		busy = true
		ui.book.set_skip_enabled(false)
		ui.set_message("Nira terkena Painted! Giliran dilewati...")
		_refresh_all()
		await _wait(1.2)
		active = await turns.end_turn()
	if not bm.game_over and TutorialDirector.active():
		busy = true
		await _tutorial_turn_start()
	elif not bm.game_over and _story_boss() and not _story_queue.is_empty():
		busy = true
		await _flush_story()
	busy = false
	if not bm.game_over:
		ui.book.set_skip_enabled(true)
	_refresh_all()


func _on_end_turn_pressed() -> void:
	if bm.game_over or busy or ui.book.is_open:
		return
	busy = true
	ui.book.set_skip_enabled(false)
	_refresh_all()
	var active: bool = await turns.end_turn()
	_begin_player_turn(active)


func _on_enemy_clicked(e: EnemyInstance) -> void:
	if bm.game_over or ui.book.is_open:
		return
	bm.set_target(e)


# ============================================================
# PILIH KARTU -> (TARGET) -> BUKU NAIK & TERBUKA -> GAMBAR -> SELESAI
# - Drag kartu single-target ke musuh  : musuh itu jadi target
# - Drag kartu lain ke atas (lepas di luar tangan) : kartu dimainkan
# - Klik kartu : dimainkan ke target yang sedang dipilih (klik musuh untuk ganti target)
# ============================================================
func _can_play(card: CardData) -> bool:
	if bm.game_over or busy or ui.book == null or ui.book.is_open:
		return false
	if card.ink_cost > player.ink:
		ui.set_message("Ink poin tidak cukup!")
		return false
	return true


func _on_card_pressed(card_ui: CardUI) -> void:
	if card_ui.was_dragged:
		return   # klik ini sebenarnya drag, sudah ditangani _on_card_drag_released
	if not _can_play(card_ui.data):
		return
	_play_card(card_ui.data, bm.current_target())


func _on_card_drag_started(card_ui: CardUI) -> void:
	_dragging_card = card_ui
	var card := card_ui.data
	if card.needs_target():
		ui.set_message("Arahkan %s ke musuh yang ingin diserang" % card.display_name)
	else:
		ui.set_message("Lepas %s di atas arena untuk memakainya" % card.display_name)


func _on_card_drag_moved(card_ui: CardUI, global_pos: Vector2) -> void:
	if card_ui.data.needs_target():
		var e := ui.enemy_at(global_pos)
		if card_ui.arrow_mode:
			# ujung panah menempel ke musuh yang diincar + penanda memantul di atas kepalanya
			var end := ui.target_center(e) if e != null else global_pos
			ui.target_arrow.show_arrow(card_ui.arrow_origin(), end, e != null)
			if e != null:
				ui.target_marker.show_at(ui.target_top(e))
			else:
				ui.target_marker.hide_marker()
		if e != null:
			ui.set_message("Lepas untuk memakai %s ke %s" % [card_ui.data.display_name, e.display_name])


func _on_card_drag_released(card_ui: CardUI, global_pos: Vector2) -> void:
	_dragging_card = null
	ui.target_arrow.hide_arrow()
	ui.target_marker.hide_marker()
	var card := card_ui.data
	var target := ui.enemy_at(global_pos, false)
	ui.clear_enemy_highlight()
	var above_hand := global_pos.y < ui.hand_box.global_position.y - 20.0
	var ok := false
	if card.needs_target():
		if target == null and above_hand and bm.alive_enemies().size() == 1:
			target = bm.alive_enemies()[0]   # cuma satu musuh: lepas di mana saja di atas tangan
		ok = target != null
	else:
		ok = above_hand or target != null
	if not ok or not _can_play(card):
		card_ui.snap_back()
		if not ok:
			_on_turn_started(turns.turn_number)
		return
	if target != null:
		bm.target_index = bm.enemies.find(target)
	_play_card(card, target if target != null else bm.current_target())


func _play_card(card: CardData, target: EnemyInstance) -> void:
	GameAudio.sfx("card")
	GameAudio.sfx("page", -2.0)
	pending_target = target
	# Kartu keluar dari tangan sementara, buku naik & terbuka untuk kartu ini
	hand_backup = deck.hand.duplicate()
	pending_cards.assign([card])
	deck.hand.erase(card)
	ui.book.set_skip_enabled(false)
	ui.book.open(pending_cards)
	ui.set_hand_hidden(true)   # kartu di tangan turun selama menggambar
	if TutorialDirector.active() and _tut_tag == "b1":
		TutorialDirector.once(self, "tut_b1_draw", {"dim": 0.2})
	var where := ""
	if card.hits_all_enemies():
		where = " (semua musuh)"
	elif card.needs_target() and pending_target != null:
		where = " (target: %s)" % pending_target.display_name
	ui.set_message("Gambar polanya di halaman kanan%s" % where)
	_refresh_all()


# score = akurasi gambar 0.0 - 1.0. Tier-nya (Perfect!, Keep it up!, ...) menentukan persen efek kartu (lihat DrawingRules)
func _on_book_confirmed(score: float) -> void:
	if DevTools.is_perfect():
		score = 1.0
	busy = true
	ui.set_hand_hidden(false)
	var tier: Dictionary = DrawingRules.tier_for(score)
	var cards := pending_cards.duplicate()
	pending_cards.clear()
	var result := ""
	var boost := tools.roll_shape_boost(ui.book.current_shape)   # tool compass / ruler: efek kartu x2 / x3
	for card in cards:
		player.ink -= card.ink_cost
		if DevTools.is_infinite_ink():
			player.ink = maxi(player.ink, tools.max_ink())
		_refresh_all()
		result = await effects.apply(card, score, boost, pending_target)   # bisa menunggu popup pilih kartu
		tools.count_card(card)
		deck.send_used(card)   # Fundalized -> pile sendiri, lainnya -> discard
	busy = false
	bm.check_end()
	if not bm.game_over:
		if result == "MISS":
			ui.set_message("%s  Buff gagal (MISS)" % tier["label"])
		else:
			ui.set_message("%s  Efek kartu %d%%%s" % [tier["label"], roundi(float(tier["mult"]) * 100.0), tools.boost_text])
		ui.book.set_skip_enabled(true)
	_refresh_all()
	if _story_boss() and not bm.game_over and not _story_queue.is_empty():
		busy = true
		await _flush_story()
		busy = false
	if TutorialDirector.active() and not bm.game_over:
		busy = true
		if _tut_tag == "b1" and not TutorialDirector.seen.has("tut_b1_ink"):
			await _wait(0.8)   # tunggu buku menutup & pita kembali ke tempatnya (supaya sorotan pas)
			await TutorialDirector.once(self, "tut_b1_ink", {"dim": 0.25})
		await _flush_story()
		busy = false


func _on_book_cancelled() -> void:
	ui.set_hand_hidden(false)
	deck.hand = hand_backup.duplicate()   # kartu kembali ke tangan seperti semula
	pending_cards.clear()
	ui.book.set_skip_enabled(true)
	_on_turn_started(turns.turn_number)
	_refresh_all()


# Popup pilih kartu dari tangan (dipakai BattleManager lewat pick_handler).
func _pick_from_hand(title_text: String, count: int) -> Array:
	var popup := CardPickPopup.new()
	add_child(popup)
	popup.setup(title_text, deck.hand, count)
	var chosen: Array = await popup.picked
	return chosen


# ============================================================
# POPUP PILE & INVENTORY
# ============================================================
func _open_pile_popup(title_text: String, cards: Array, note: String = "") -> void:
	if busy or ui.book == null or ui.book.is_open:
		return
	if _pile_popup != null and is_instance_valid(_pile_popup):
		return
	var popup := PilePopup.new()
	add_child(popup)
	popup.setup(title_text, cards, note)
	_pile_popup = popup


func _open_inventory() -> void:
	if ui.book != null and ui.book.is_open:
		return
	RunState.hp = player.hp if not bm.game_over else RunState.hp
	var popup := InventoryPopup.new()
	add_child(popup)
	popup.setup(RunState.inventory)


# ============================================================
# AKHIR BATTLE: REWARD -> PILIH ROOM / AKHIR RUN
# ============================================================
func _on_battle_ended(won: bool) -> void:
	busy = true
	ui.book.set_skip_enabled(false)
	_refresh_all()
	await _wait(0.8)
	if won and TutorialDirector.active():
		await TutorialDirector.once(self, {"b1": "tut_b1_win", "b2": "tut_b2_win"}.get(_tut_tag, ""))
	if not won:
		RunState.hp = 0
		ui.set_message("KALAH...")
		await _wait(0.6)
		_finish_run(false)
		return
	RunState.hp = player.hp
	RunState.on_battle_won(room.type)   # + Pure Ink sesuai tipe room
	if room.type == RoomConfig.Type.BOSS:
		ui.set_message("Voura dikalahkan!")
		await _wait(0.6)
		if RunState.mode == "story":
			await _play_outro()
			return
		if RunState.mode == "arcade" and await _ask_arcade_continue():
			return
		_finish_run(true)
		return
	ui.set_message("MENANG!")
	var reward := RewardManager.roll_battle_reward(room, RunState.inventory, RunState.shapes)
	RunState.inventory.add_droplets(int(reward["droplets"]))
	ui.update_droplets()
	var bundle := RewardPopup.from_battle_reward(reward)
	if room.heal_percent_reward > 0.0:
		var before := RunState.hp
		RunState.hp = mini(RunState.max_hp, RunState.hp + roundi(RunState.max_hp * room.heal_percent_reward))
		if RunState.hp > before:
			(bundle["granted"] as Array).append("Pulih %d HP" % (RunState.hp - before))
	var popup := RewardPopup.new()
	add_child(popup)
	popup.setup_bundle(bundle, RunState.inventory)
	await popup.finished
	_refresh_all()
	_return_to_map()


## Kembali ke map (sistem map tim). Tanpa map (scene dites langsung): menu utama.
func _return_to_map() -> void:
	var map := RunState.map_state()
	if map != null and map.has_map:
		map.return_to_map()
	else:
		GameTransition.go(BattleConfig.MENU_SCENE)


## Run berakhir: simpan statistik, lalu buka layar menang / kalah.
func _finish_run(victory: bool) -> void:
	RunState.end_run(victory)
	GameTransition.go(BattleConfig.RUN_END_SCENE)


# ============================================================
# CERITA: tutorial (panduan Morren), outro story, lanjut Arcade
# ============================================================
var _tut_tag := ""                  # "b1", "b2", "elite", "boss"
var _story_queue: Array = []        # dialog yang menunggu diputar (penjelasan status, Morren menolong)
var _tut_status_enemy: EnemyInstance  # musuh yang baru kena status (untuk sorotan "enemy_status")
var _story_seen := {}                 # dialog story yang sudah diputar di battle ini


## Battle boss di story mode (bukan tutorial / arcade): ada VN Nira & Voura.
func _story_boss() -> bool:
	return RunState.mode == "story" and room != null and room.type == RoomConfig.Type.BOSS


## Kotak di layar untuk "@focus <kunci>" di naskah tutorial (lihat VNOverlay). Rect2() = tidak ada.
func tutorial_focus(key: String) -> Rect2:
	if ui == null:
		return Rect2()
	var enemy: EnemyInstance = null
	var alive := bm.alive_enemies()
	if key == "enemy_status" and _tut_status_enemy != null and alive.has(_tut_status_enemy):
		enemy = _tut_status_enemy
	elif not alive.is_empty():
		enemy = alive[0]
	var view: EnemyView = ui.enemy_views.get(enemy) if enemy != null else null
	match key:
		"hp":
			return _union_rect([ui.health_rect, ui.shield_rect])
		"hud":
			return _union_rect([ui.health_rect, ui.shield_rect, ui.player_status] + ui.tool_slots)
		"tools":
			return _union_rect(ui.tool_slots)
		"status":
			return _union_rect([ui.player_status])
		"player":
			return _union_rect([ui.player_visual])
		"enemy":
			return _union_rect([view.visual]) if view != null else Rect2()
		"intent":
			return _union_rect([view.intent_row]) if view != null else Rect2()
		"enemy_hp":
			return _union_rect([view.bar]) if view != null else Rect2()
		"enemy_status":
			return _union_rect([view.status_row]) if view != null else Rect2()
		"hand":
			return _union_rect([ui.hand_box])
		"card":
			# kartu serangan pertama di tangan (yang bisa digeser ke musuh)
			var first: Control = null
			for c in ui.hand_box.get_children():
				if c is CardUI and not (c as CardUI).is_queued_for_deletion():
					if first == null:
						first = c
					if (c as CardUI).data.needs_target():
						return (c as CardUI).get_global_rect()
			return first.get_global_rect() if first != null else Rect2()
		"card_fundalized", "card_remained":
			# kartu Fundalized / Remained pertama di tangan; tidak ada -> seluruh tangan
			for c in ui.hand_box.get_children():
				if c is CardUI and not (c as CardUI).is_queued_for_deletion():
					var cd := (c as CardUI).data
					if (key == "card_fundalized" and cd.fundalized) or (key == "card_remained" and cd.remained):
						return (c as CardUI).get_global_rect()
			return _union_rect([ui.hand_box])
		"fundalized":
			return _union_rect([ui.fundalized_ui])
		"end_turn":
			return ui.book.tab_rect(1)
		"discard":
			return ui.book.tab_rect(2)
		"ink":
			return ui.book.tab_rect(3)
		"deck":
			return ui.book.tab_rect(4)
		"book":
			return ui.book.pad_rect()
		"droplets":
			return _union_rect([ui.droplet_label])
	return Rect2()


static func _union_rect(nodes: Array) -> Rect2:
	var out := Rect2()
	for n in nodes:
		if n is Control and is_instance_valid(n) and (n as Control).is_visible_in_tree():
			var r := (n as Control).get_global_rect()
			if r.size.x <= 1.0 or r.size.y <= 1.0:
				continue
			out = r if out.size == Vector2.ZERO else out.merge(r)
	return out


func _setup_tutorial() -> void:
	_tut_tag = TutorialDirector.battle_tag(room)
	bm.protect_hp_percent = TutorialDirector.SAVE_HP_PERCENT   # tutorial: tidak bisa kalah
	if _tut_tag == "boss":
		bm.boss_hp_floor = TutorialDirector.BOSS_HP_FLOOR         # Voura tidak bisa dikalahkan
	bm.player_saved.connect(func():
		_story_queue.append("tut_saved")
		fx.heal(player, 0))


func _flush_story() -> void:
	while not _story_queue.is_empty() and is_inside_tree():
		var s = _story_queue.pop_front()
		var is_story := s is String and (TutorialDirector.STORY_IDS.has(s) or str(s).begins_with("story_"))
		var tut := TutorialDirector.active() and not is_story   # penjelasan tutorial (bisa "Lewati Tutorial")
		if tut and TutorialDirector.skip_tutorial:
			continue
		await VNOverlay.play(self, s, TutorialDirector.with_focus(self, {"dim": 0.3, "tutorial": tut}))
		_refresh_all()


## Awal giliran pemain di tutorial: dialog yang tertunda, dan naskah boss Voura.
func _tutorial_turn_start() -> void:
	await _flush_story()
	if _tut_tag != "boss":
		return
	var turn := turns.turn_number
	if turn == TutorialDirector.BOSS_TAUNT_TURN:
		await TutorialDirector.once(self, "tut_boss_mid", {"dim": 0.3})
	elif turn >= TutorialDirector.BOSS_FATAL_TURN:
		await _tutorial_fatal()


## Serangan mematikan Voura: Nira & Morren jatuh ke Abyss yang lebih dalam.
func _tutorial_fatal() -> void:
	bm.game_over = true
	ui.book.set_skip_enabled(false)
	await VNOverlay.play(self, "tut_boss_fatal", TutorialDirector.with_focus(self, {"dim": 0.35}))
	var body: EnemyInstance = bm.enemies[0] if not bm.enemies.is_empty() else null
	if body != null:
		fx.rage(body)
	var flash := ColorRect.new()
	flash.color = Color(0, 0, 0, 0)
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.z_index = 200
	add_child(flash)
	var t := create_tween()
	t.tween_property(flash, "color", Color(1, 1, 1, 0.9), 0.12)
	t.tween_property(flash, "color", Color(0, 0, 0, 1), 0.9)
	await t.finished
	await VNOverlay.play(self, "tut_fall", {"dim": 0.0})
	StoryFlow.finish_tutorial()


## Outro story: Voura mengerang (berkedip putih-hitam), meledak, jatuh ke dasar, tanah bergetar,
## Nira & Morren melihat beacon di kejauhan, lalu layar memutih.
func _play_outro() -> void:
	busy = true
	ui.book.set_skip_enabled(false)
	ui.set_hand_hidden(true)
	var body: EnemyInstance = bm.enemies[0] if not bm.enemies.is_empty() else null
	var ev: EnemyView = ui.enemy_views.get(body) if body != null else null
	if ev != null:
		ev.force_visible = true
		ev.visible = true
	await VNOverlay.play(self, "story_voura_defeat", {"dim": 0.3})
	var vis: Control = ui.view_for(body) if body != null else null
	if ev != null and vis != null:
		await _voura_agony(ev, vis)
		_voura_explode(vis.get_global_rect().get_center())
		var fall := ev.create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		fall.tween_property(ev, "position:y", ev.position.y + 1000.0, 2.0)
		fall.tween_property(ev, "rotation", 0.55, 2.0)
		fall.tween_property(ev, "modulate", Color(0.2, 0.2, 0.25, 0.0), 2.0)
	GameAudio.sfx("rumble")
	for i in 6:
		fx._shake_screen(12.0 + i * 3.0)
		await _wait(0.35)
	await VNOverlay.play(self, "outro_quake", {"dim": 0.25})
	# beacon putih lurus dari kejauhan, lalu layar memutih
	var beacon := OutroBeacon.new()
	add_child(beacon)
	if ui.bg_top_node != null and is_instance_valid(ui.bg_top_node):
		move_child(beacon, ui.bg_top_node.get_index() + 1)   # di belakang tanah & karakter
	else:
		beacon.z_index = 150
	GameAudio.sfx("chime")
	GameAudio.sfx("whoosh", -4.0)
	await _wait(2.6)
	var white := ColorRect.new()
	white.color = Color(1, 1, 1, 0)
	white.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	white.z_index = 210
	add_child(white)
	GameAudio.sfx("sparkle")
	var t := create_tween()
	t.tween_property(white, "color:a", 1.0, 2.0)
	await t.finished
	RunState.end_run(true)
	GameTransition.go(StoryFlow.ENDING_SCENE)


## Voura mengerang kesakitan: gemetar makin hebat sambil berkedip putih / hitam.
func _voura_agony(ev: Control, vis: Control) -> void:
	GameAudio.sfx("rumble")
	GameAudio.sfx("voura_agony")
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;\nuniform vec4 flash : source_color = vec4(1.0, 1.0, 1.0, 0.0);\nvoid fragment() { COLOR.rgb = mix(COLOR.rgb, flash.rgb, flash.a); }"
	var mat := ShaderMaterial.new()
	mat.shader = sh
	vis.material = mat
	var home := ev.position
	var steps := 22
	for i in steps:
		var k := float(i) / steps
		mat.set_shader_parameter("flash", Color(1, 1, 1, 1) if i % 2 == 0 else Color(0.02, 0.02, 0.04, 1))
		ev.position = home + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * (4.0 + 22.0 * k)
		if i % 5 == 0:
			fx._shake_screen(4.0 + 10.0 * k)
			GameAudio.sfx("hit", -8.0)
		await _wait(lerpf(0.13, 0.05, k))   # kedipan makin cepat
	mat.set_shader_parameter("flash", Color(1, 1, 1, 1))
	ev.position = home


## Ledakan: kilat putih, cincin kejut, dan serpihan tinta beterbangan.
func _voura_explode(center: Vector2) -> void:
	GameAudio.sfx("impact")
	GameAudio.sfx("voura_groan", 2.0)
	fx._shake_screen(30.0)
	var burst := CPUParticles2D.new()
	burst.position = center
	burst.z_index = 160
	burst.one_shot = true
	burst.explosiveness = 1.0
	burst.amount = 140
	burst.lifetime = 1.4
	burst.spread = 180.0
	burst.direction = Vector2.UP
	burst.initial_velocity_min = 350.0
	burst.initial_velocity_max = 950.0
	burst.gravity = Vector2(0, 700)
	burst.damping_min = 40.0
	burst.damping_max = 90.0
	burst.scale_amount_min = 6.0
	burst.scale_amount_max = 16.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 1))
	ramp.set_color(1, Color(0.3, 0.2, 0.55, 0.0))
	ramp.add_point(0.35, Color(0.55, 0.4, 0.9, 1.0))
	burst.color_ramp = ramp
	add_child(burst)
	burst.emitting = true
	get_tree().create_timer(2.0).timeout.connect(burst.queue_free)
	var ring := Panel.new()
	var rs := StyleBoxFlat.new()
	rs.draw_center = false
	rs.set_border_width_all(10)
	rs.border_color = Color(1, 1, 1, 0.9)
	rs.set_corner_radius_all(400)
	ring.add_theme_stylebox_override("panel", rs)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.size = Vector2(800, 800)
	ring.pivot_offset = ring.size / 2.0
	ring.position = center - ring.size / 2.0
	ring.scale = Vector2(0.05, 0.05)
	ring.z_index = 159
	add_child(ring)
	var rt := ring.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	rt.tween_property(ring, "scale", Vector2(1.6, 1.6), 0.7)
	rt.tween_property(ring, "modulate:a", 0.0, 0.7)
	rt.chain().tween_callback(ring.queue_free)
	var flash := ColorRect.new()
	flash.color = Color(1, 1, 1, 0.95)
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.z_index = 170
	add_child(flash)
	var ft := flash.create_tween()
	ft.tween_property(flash, "color:a", 0.0, 0.6)
	ft.tween_callback(flash.queue_free)


## Arcade: setelah Voura, lanjut ke putaran berikutnya (deck tetap, musuh makin kuat)?
func _ask_arcade_continue() -> bool:
	var next := RunState.arcade_loop + 1
	MetaProgress.arcade_best_loop = maxi(MetaProgress.arcade_best_loop, RunState.arcade_loop)
	MetaProgress.save()
	var popup := ChoicePopup.new()
	add_child(popup)
	popup.setup("Putaran %d selesai!" % RunState.arcade_loop,
		"Lanjut ke putaran %d? Deck & alat gambar tetap, HP pulih 30%%, tapi musuh makin kuat (HP +25%%, damage +15%% tiap putaran)." % next,
		["Lanjut ke putaran %d" % next, "Selesai"])
	var pick: int = await popup.chosen
	if pick != 0:
		return false
	RunState.arcade_loop = next
	RunState.hp = mini(RunState.max_hp, RunState.hp + roundi(RunState.max_hp * 0.3))
	RunState.elite_defeated = false
	var map := RunState.map_state()
	if map != null:
		map.new_run()      # peta baru untuk putaran berikutnya
	GameTransition.go(BattleConfig.MAP_SCENE)
	return true

