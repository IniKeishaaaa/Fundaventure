@tool
extends Control
## Koordinator battle (script untuk root scenes/battle/battle.tscn).
## Tugasnya hanya menyambungkan sistem + menangani input pemain.
## Logic ada di: BattleManager, TurnManager, DeckManager, CardEffectExecutor,
## DrawingToolManager, StatusEffectExecutor, EnemyAI. Tampilan di: BattleUI, BattleFX.
##
## Map yang dimainkan = GameAssets.selected_enemy_index (0 = map 1).
## Angka pengaturan ada di battle_config.gd.

# ===== SISTEM =====
var player: PlayerBattleData
var enemy: EnemyInstance
var deck: DeckManager
var fx: BattleFX
var bm: BattleManager
var tools: DrawingToolManager
var effects: CardEffectExecutor
var turns: TurnManager
var ui: BattleUI

# ===== STATE PEMILIHAN KARTU / BUKU =====
var pending_cards: Array[CardData] = []   # kartu yang sedang ada di buku
var hand_backup: Array[CardData] = []     # isi tangan sebelum buku dibuka (untuk Batal)
var busy := false                         # true selagi efek kartu diproses (menunggu popup pilih kartu)
var _pile_popup: Control                  # popup daftar pile yang sedang terbuka

# ===== ALAT EDITOR: UBAH UI BUATAN SCRIPT JADI NODE SCENE =====
# Centang "Bake To Scene" di Inspector, lalu simpan scene (Ctrl+S).
# Setelah itu semua node UI muncul di Scene tree dan bisa digeser/diubah ukurannya di viewport.
# "Unbake To Scene" mengembalikan ke mode lama (UI dibangun script lagi).
@export_group("Alat Editor")
@export var bake_to_scene := false:
	set(v):
		if v and Engine.is_editor_hint() and is_inside_tree():
			_bake_to_scene.call_deferred()
@export var unbake_to_scene := false:
	set(v):
		if v and Engine.is_editor_hint() and is_inside_tree():
			_unbake_to_scene.call_deferred()
@export_storage var baked := false   # tersimpan di scene, tidak tampil di Inspector


func _ready() -> void:
	if Engine.is_editor_hint():
		_setup_editor_preview()
		return
	_setup_runtime()


func _setup_editor_preview() -> void:
	# Editor tetap membangun UI agar fitur Bake To Scene dapat dipakai,
	# tetapi tidak membaca save, mengocok deck, atau memulai giliran.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_apply_font()
	_setup_systems()
	_create_ui(baked and get_child_count() > 0)


func _setup_runtime() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	GameAssets.load_progress()   # Baca progres map yang tersimpan
	if not GameAssets.shapes_chosen:
		if ResourceLoader.exists(BattleConfig.MENU_SCENE):
			# Belum memilih pola: ke main menu dulu, nanti kembali ke sini
			get_tree().change_scene_to_file.call_deferred(BattleConfig.MENU_SCENE)
			return
		push_error("Battle: scene main menu tidak ditemukan di '%s'. Cek MENU_SCENE di battle_config.gd." % BattleConfig.MENU_SCENE)
		GameAssets.shapes_chosen = true   # battle tetap jalan dengan semua pola aktif
	_apply_font()
	_setup_systems()
	_create_ui(baked and get_child_count() > 0)
	deck.build_for_battle()
	turns.start_turn()
	_refresh_all()


func _setup_systems() -> void:
	player = PlayerBattleData.new()
	enemy = EnemyInstance.from_index(GameAssets.selected_enemy_index)
	deck = DeckManager.new()
	fx = BattleFX.new(self)
	bm = BattleManager.new(player, enemy, deck)
	bm.presentation_requested.connect(_on_presentation_requested)
	bm.pick_handler = _pick_from_hand
	bm.state_changed.connect(_refresh_all)
	bm.battle_ended.connect(_on_battle_ended)
	tools = DrawingToolManager.new(bm)
	effects = CardEffectExecutor.new(bm, tools)
	turns = TurnManager.new(bm, tools)
	turns.turn_started.connect(_on_turn_started)


func _on_presentation_requested(event_name: String, target: String, payload: Variant) -> void:
	match event_name:
		"hit":
			if target == "player":
				fx.hit_player(int(payload))
			else:
				fx.hit_enemy(int(payload))
		"shield":
			fx.shield_player(int(payload))
		"text":
			if target == "player":
				fx.text_player(str(payload))
			else:
				fx.text_enemy(str(payload))


# Membuat UI (dari script atau dari node scene hasil bake) lalu menyambungkan sinyalnya.
func _create_ui(use_baked: bool) -> void:
	ui = BattleUI.new(self)
	ui.enemy_index = enemy.index
	ui.on_card_pressed = _on_card_pressed
	if use_baked:
		ui.bind_baked()
	else:
		ui.build()
	fx.player_target = ui.player_visual
	fx.enemy_target = ui.enemy_visual

	ui.book.confirmed.connect(_on_book_confirmed)
	ui.book.cancelled.connect(_on_book_cancelled)
	ui.book.skip_pressed.connect(_on_end_turn_pressed)   # pita 1 = skip turn
	ui.book.deck_pressed.connect(func(): _open_pile_popup("Card in deck", deck.draw_pile, "Urutan kartu diacak"))
	ui.book.discard_pressed.connect(func(): _open_pile_popup("Discard pile", deck.discard_pile, "Kembali ke deck saat deck hampir habis"))
	ui.restart_button.pressed.connect(func(): get_tree().reload_current_scene())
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
	ui.refresh(bm, tools.max_ink())


# ============================================================
# ALUR TURN
# ============================================================
func _on_turn_started(_turn: int) -> void:
	ui.set_message("Map %d - Giliran kamu" % (enemy.index + 1))


func _on_end_turn_pressed() -> void:
	if bm.game_over or busy or ui.book.is_open:
		return
	turns.end_turn()
	_refresh_all()


# ============================================================
# PILIH KARTU -> BUKU TERBUKA -> GAMBAR -> SELESAI
# Satu kartu = satu gambar. Klik kartu, buku langsung terbuka untuk kartu itu saja.
# ============================================================
func _on_card_pressed(card_ui: CardUI) -> void:
	if bm.game_over or busy or ui.book == null or ui.book.is_open:
		return
	var card := card_ui.data
	if card.ink_cost > player.ink:
		ui.set_message("Ink poin tidak cukup!")
		return
	# Kartu keluar dari tangan sementara, buku dibuka untuk kartu ini saja
	hand_backup = deck.hand.duplicate()
	pending_cards.assign([card])
	deck.hand.erase(card)
	ui.book.set_skip_enabled(false)
	ui.book.open(pending_cards)
	ui.hand_box.visible = false   # sembunyikan kartu selama buku terbuka (supaya tidak mengintip di bawah buku)
	ui.set_message("Gambar bentuknya di halaman kanan, lalu tekan Selesai")
	_refresh_all()


# score = akurasi gambar 0.0 - 1.0. Tier-nya (Perfect!, Keep it up!, ...) menentukan persen efek kartu (lihat DrawingRules)
func _on_book_confirmed(score: float) -> void:
	busy = true
	ui.hand_box.visible = true
	var tier: Dictionary = DrawingRules.tier_for(score)
	var cards := pending_cards.duplicate()
	pending_cards.clear()
	var result := ""
	var boost := tools.roll_shape_boost(ui.book.current_shape)   # tool compass / ruler: efek kartu x2 / x3
	for card in cards:
		player.ink -= card.ink_cost
		_refresh_all()
		result = await effects.apply(card, score, boost)   # bisa menunggu popup pilih kartu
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
	ui.hand_box.visible = true
	deck.hand = hand_backup.duplicate()   # kartu kembali ke tangan seperti semula
	pending_cards.clear()
	ui.book.set_skip_enabled(true)
	ui.set_message("Map %d - Giliran kamu" % (enemy.index + 1))
	_refresh_all()


# Popup pilih kartu dari tangan (dipakai BattleManager lewat pick_handler).
func _pick_from_hand(title_text: String, count: int) -> Array:
	var popup := CardPickPopup.new()
	add_child(popup)
	popup.setup(title_text, deck.hand, count)
	var chosen: Array = await popup.picked
	return chosen


# ============================================================
# POPUP PILE (Card in deck, Discard pile, Fundalized)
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


# ============================================================
# AKHIR BATTLE + LOOT
# ============================================================
func _on_battle_ended(won: bool) -> void:
	_finish("MENANG!" if won else "KALAH...", won)


func _finish(text: String, won: bool) -> void:
	ui.book.set_skip_enabled(false)
	if won:
		if GameAssets.is_last_stage():
			# Semua map sudah selesai: progres balik ke map 1
			GameAssets.reset_progress()
			text += " Semua map selesai!"
			ui.restart_button.text = "Mulai dari Map 1"
		else:
			# Naik ke map selanjutnya dan simpan progres
			GameAssets.advance_stage()
			ui.restart_button.text = "Map Selanjutnya"
	else:
		# Kalah: balik ke map 1 dan simpan
		GameAssets.reset_progress()
		ui.restart_button.text = "Main Lagi (Map 1)"
	ui.message_label.text = text
	if won:
		# Menang: popup loot dulu, tombol lanjut muncul setelah loot diambil
		ui.restart_button.visible = false
		var loot := RewardManager.roll_loot(enemy.index)
		RewardManager.present(self, loot, func(): ui.restart_button.visible = true)
		ui.update_droplets()
	else:
		ui.restart_button.visible = true


# ============================================================
# ALAT EDITOR: BAKE / UNBAKE
# ============================================================
func _bake_to_scene() -> void:
	var root := get_tree().edited_scene_root
	if root == null or baked or get_child_count() == 0:
		return
	_set_owner_recursive(self, root)
	baked = true
	notify_property_list_changed()
	print("[Battle] UI sudah jadi node scene. Simpan scene (Ctrl+S), lalu geser node-nya di viewport.")


# Memberi "owner" ke tiap node supaya ikut tersimpan di file scene.
func _set_owner_recursive(node: Node, root: Node) -> void:
	for child in node.get_children():
		if str(child.name).contains("@"):
			child.name = child.get_class()   # nama otomatis "@..." tidak aman disimpan
		child.owner = root
		if child == ui.book or child == ui.hand_box:
			continue   # isi buku & kartu di tangan selalu dibuat ulang oleh script
		_set_owner_recursive(child, root)


func _unbake_to_scene() -> void:
	if not baked:
		return
	for child in get_children():
		remove_child(child)
		child.queue_free()
	baked = false
	notify_property_list_changed()
	_create_ui(false)
	_refresh_all()
	print("[Battle] Kembali ke mode lama: UI dibangun oleh script.")
