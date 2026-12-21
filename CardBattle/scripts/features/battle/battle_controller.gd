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
	_setup_systems(enemy_list)
	_create_ui()
	ui.build_enemies(bm.enemies)
	ui.book.drawing_tolerance = room.drawing_tolerance
	ui.book.shape_pool = RunState.shapes
	deck.build_for_battle(RunState.inventory.battle_deck())
	await get_tree().process_frame   # tunggu layout supaya VFX tahu posisi karakter
	_begin_player_turn(turns.start_turn())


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
		"counter":
			fx.counter(target, payload as Combatant)
		"detonate":
			fx.detonate(target, int(payload))
		"rage":
			fx.rage(target)
		"defeated", "revived":
			_refresh_all()


func _on_enemy_added(e: EnemyInstance) -> void:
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
	var where := ""
	if card.hits_all_enemies():
		where = " (semua musuh)"
	elif card.needs_target() and pending_target != null:
		where = " (target: %s)" % pending_target.display_name
	ui.set_message("Gambar polanya di halaman kanan%s" % where)
	_refresh_all()


# score = akurasi gambar 0.0 - 1.0. Tier-nya (Perfect!, Keep it up!, ...) menentukan persen efek kartu (lihat DrawingRules)
func _on_book_confirmed(score: float) -> void:
	busy = true
	ui.set_hand_hidden(false)
	var tier: Dictionary = DrawingRules.tier_for(score)
	var cards := pending_cards.duplicate()
	pending_cards.clear()
	var result := ""
	var boost := tools.roll_shape_boost(ui.book.current_shape)   # tool compass / ruler: efek kartu x2 / x3
	for card in cards:
		player.ink -= card.ink_cost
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
