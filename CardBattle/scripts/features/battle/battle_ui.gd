class_name BattleUI
extends RefCounted
## Membangun & memperbarui semua tampilan battle (background, karakter, HUD, bar HP, tangan, label).
## Posisi elemen utama (buku, tangan, player, musuh, pesan, pile Fundalized) diambil dari node "Layout"
## di scenes/battle/battle.tscn (BattleLayout): geser kotaknya di editor untuk mengatur tampilan.

var host: Control                 # node battle (induk semua UI)
var on_card_pressed: Callable     # dipanggil dengan CardUI saat kartu diklik
var on_enemy_clicked: Callable    # dipanggil dengan EnemyInstance saat musuh diklik (pilih target)
var on_inventory_pressed: Callable
var on_card_drag_started: Callable    # (CardUI)
var on_card_drag_moved: Callable      # (CardUI, global_pos)
var on_card_drag_released: Callable   # (CardUI, global_pos)
var layout: BattleLayout          # node Layout di scene (boleh null -> posisi bawaan)
const PLAYER_BAR_WIDTH := 320.0
# Vignette merah saat HP rendah (shader: assets/shaders/low_hp_vignette.gdshader)
const LOW_HP_START := 0.35   # mulai muncul saat HP di bawah 35%
const LOW_HP_MAX := 0.85     # kekuatan maksimal (saat HP hampir habis)
## Ganti gambar background per room (diisi BattleController dari export scene). null = gambar bawaan.
var bg_top_override: Texture2D
var bg_bottom_override: Texture2D
var bg_overlay_override: Texture2D
var no_overlay := false
var ground_offset_y := 0.0   # lebar bar HP di atas Nira

var hp_bar: ProgressBar           # bar cadangan (dipakai kalau gambar health tidak ada)
var health_rect: TextureRect
var shield_rect: TextureRect
var health_width := 0.0
var shield_width := 0.0
var player_label: Label
var player_bar: HpBar
var player_status: StatusIconRow
var message_label: Label
var hand_box: Control            # kartu di tangan, diposisikan manual di dalam kotak Hand
var hand_hidden := false
var _hand_tween: Tween
var _hover_enemy: EnemyView
var restart_button: Button
var enemy_row: HBoxContainer      # semua EnemyView (dibuat ulang script tiap battle)
var enemy_views: Dictionary = {}  # EnemyInstance -> EnemyView
var player_visual: Control
var target_arrow: TargetArrow   # panah target kartu serangan 1 musuh
var target_marker: TargetMarker # panah memantul di atas musuh yang diincar
var low_hp_vignette: ColorRect
var book: BookUI
var droplet_label: Label
var inventory_button: Button
var tool_label: Label
var tool_slots: Array = []   # ToolSlot di HUD
var fundalized_ui: Control
var fundalized_pile_view: PileUI



func _init(p_host: Control) -> void:
	host = p_host


# ============================================================
# PEMBARUAN TAMPILAN
# ============================================================
func set_message(text: String) -> void:
	if message_label:
		message_label.text = text


func refresh(bm: BattleManager, max_ink: int, show_intents := true) -> void:
	var p := bm.player
	var d := bm.deck
	# Pita di sisi buku: 3 = ink, 4 = deck, 2 = discard
	book.set_ink(p.ink, max_ink)
	book.set_deck(d.draw_pile.size())
	book.set_discard(d.discard_pile.size())
	update_droplets()
	_update_tool_label()
	_update_hud_bars(p)

	player_label.text = "Nira"
	player_bar.set_value(p.hp, p.max_hp)
	player_bar.set_block(p.block)
	_update_low_hp(p)
	player_status.update_status(p.status)

	var target := bm.current_target()
	for e in enemy_views:
		var view: EnemyView = enemy_views[e]
		if is_instance_valid(view):
			view.refresh(e == target and bm.alive_enemies().size() > 1, show_intents)

	if fundalized_pile_view != null and is_instance_valid(fundalized_pile_view):
		fundalized_pile_view.set_count(d.fundalized_pile.size())
		fundalized_ui.modulate = Color.WHITE if not d.fundalized_pile.is_empty() else Color(1, 1, 1, 0.6)
	_refresh_hand(d.hand, p.ink, d.discard_pile)


# ============================================================
# MUSUH
# ============================================================
func build_enemies(enemies: Array[EnemyInstance]) -> void:
	for child in enemy_row.get_children():
		enemy_row.remove_child(child)
		child.queue_free()
	enemy_views.clear()
	for e in enemies:
		add_enemy_view(e)


func _update_low_hp(p: Combatant) -> void:
	if low_hp_vignette == null:
		return
	var r := p.hp_ratio()
	var k := 0.0
	if r < LOW_HP_START and p.hp > 0:
		k = lerpf(0.35, LOW_HP_MAX, 1.0 - r / LOW_HP_START)
	low_hp_vignette.visible = k > 0.0
	(low_hp_vignette.material as ShaderMaterial).set_shader_parameter("intensity", k)


## Titik tengah musuh (untuk ujung panah target) dan titik atas kepalanya (untuk penanda).
func target_center(e: EnemyInstance) -> Vector2:
	var v: EnemyView = enemy_views.get(e)
	if v == null or v.visual == null:
		return Vector2.ZERO
	if v.visual.has_method("fx_center"):
		return v.visual.call("fx_center")
	return v.visual.get_global_rect().get_center()


func target_top(e: EnemyInstance) -> Vector2:
	var v: EnemyView = enemy_views.get(e)
	if v == null or v.visual == null:
		return Vector2.ZERO
	if v is EnemyPartView:
		var sp: PartSprite = (v as EnemyPartView).sprite
		var r := sp.rect_in_body()
		return sp.get_parent().get_global_transform() * Vector2(r.get_center().x, r.position.y)
	var gr := v.visual.get_global_rect()
	return Vector2(gr.get_center().x, gr.position.y)


func add_enemy_view(e: EnemyInstance) -> void:
	var view: EnemyView
	var body_view: EnemyView = enemy_views.get(e.body) if e.is_part() else null
	if body_view != null and is_instance_valid(body_view) and body_view.visual != null:
		# Bagian boss: gambar ditumpuk di atas gambar tubuhnya
		var pv := EnemyPartView.new()
		pv.setup_part(e, body_view)
		view = pv
	else:
		view = EnemyView.new()
		enemy_row.add_child(view)
		view.setup(e)
	if on_enemy_clicked.is_valid():
		view.clicked.connect(on_enemy_clicked)
	enemy_views[e] = view


## Control yang mewakili pemain / musuh (dipakai VFX).
func view_for(c: Combatant) -> Control:
	if c == null:
		return null
	if c.is_player():
		return player_visual
	var view: EnemyView = enemy_views.get(c)
	return view.visual if view != null and is_instance_valid(view) else null


## Kartu di tangan dibuat ulang, tapi dengan animasi:
## - kartu yang tetap di tangan bergeser halus ke posisi barunya,
## - kartu baru (ditarik) terbang dari pita Deck,
## - kartu yang hilang dari tangan terbang ke pita Buang (atau memudar kalau tidak masuk discard).
func _refresh_hand(hand: Array[CardData], ink: int, discard: Array = []) -> void:
	# posisi lama tiap kartu (urut sesuai tangan sebelumnya)
	var old: Array = []
	for child in hand_box.get_children():
		if child is CardUI and not (child as CardUI).is_queued_for_deletion():
			old.append({"card": (child as CardUI).data, "pos": (child as CardUI).position, "used": false})
		hand_box.remove_child(child)
		child.queue_free()
	var area := hand_box.size
	var k := area.y / CardUI.CARD_SIZE.y          # tinggi kotak Hand = tinggi kartu
	var cw := CardUI.CARD_SIZE.x * k
	var n := hand.size()
	var gap := cw * 0.08
	var step := cw + gap
	if n > 1 and cw + step * (n - 1) > area.x:
		step = (area.x - cw) / (n - 1)               # kartu bertumpuk kalau tidak muat
	var total := cw + step * maxi(0, n - 1)
	var x0 := (area.x - total) / 2.0
	var deck_from := book.tab_center(4) - hand_box.global_position - Vector2(cw, area.y) / 2.0
	var drawn := 0
	for i in n:
		var card: CardData = hand[i]
		var card_ui := CardUI.new()
		card_ui.setup(card, card.ink_cost <= ink, k)
		card_ui.draggable = true
		var target := Vector2(x0 + step * i, 0)
		card_ui.position = target
		card_ui.pressed.connect(on_card_pressed.bind(card_ui))
		if on_card_drag_started.is_valid():
			card_ui.drag_started.connect(on_card_drag_started)
			card_ui.drag_moved.connect(on_card_drag_moved)
			card_ui.drag_released.connect(on_card_drag_released)
		hand_box.add_child(card_ui)
		var prev: Dictionary = {}
		for o in old:
			if not o["used"] and o["card"] == card:
				prev = o
				o["used"] = true
				break
		if prev.is_empty() and _limbo.has(card):
			# kartu kembali dari buku (menggambar dibatalkan): geser dari posisi lamanya, bukan dari deck
			prev = {"pos": _limbo[card]}
			_limbo.erase(card)
		if not prev.is_empty():
			if prev["pos"] != target:
				card_ui.position = prev["pos"]
				card_ui.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT) \
					.tween_property(card_ui, "position", target, 0.22)
		elif animate_hand:
			_animate_draw(card_ui, deck_from, target, drawn * DRAW_STAGGER)
			drawn += 1
	if animate_hand:
		var gone := 0
		for o in old:
			if o["used"]:
				continue
			if discard.has(o["card"]):
				_animate_discard(o["card"], o["pos"], k, true, gone * 0.06)   # langsung dibuang (akhir giliran)
				gone += 1
			else:
				_limbo[o["card"]] = o["pos"]   # sedang dimainkan (ada di buku): animasi buang menyusul
		# kartu yang tadi dimainkan sekarang sudah di discard -> terbang dari halaman buku ke pita Buang
		for c in _limbo.keys():
			if discard.has(c):
				var page := _r("BookDrawing").position + _r("BookDrawing/LeftPage").get_center()
				var from := page - hand_box.global_position - Vector2(cw, area.y) / 2.0
				_animate_discard(c, from, k, true, 0.0)
				_limbo.erase(c)
		if _limbo.size() > 12:
			_limbo.clear()   # kartu yang tidak pernah masuk discard (mis. Fundalized)
	_set_cards_interactive(not hand_hidden)


const DRAW_STAGGER := 0.07    # jeda antar kartu saat beberapa kartu ditarik sekaligus (detik)
const DRAW_TIME := 0.32
const DISCARD_TIME := 0.34
var animate_hand := true      # dimatikan di test / screenshot
var _limbo := {}              # kartu yang keluar dari tangan karena dimainkan -> posisi terakhirnya di tangan


## Kartu baru terbang dari pita Deck ke slotnya sambil membesar.
func _animate_draw(card_ui: CardUI, from: Vector2, target: Vector2, delay: float) -> void:
	card_ui.position = from
	card_ui.scale = Vector2.ONE * 0.35
	card_ui.pivot_offset = card_ui.size / 2.0
	card_ui.modulate.a = 0.0
	var t := card_ui.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(card_ui, "position", target, DRAW_TIME).set_delay(delay)
	t.tween_property(card_ui, "scale", Vector2.ONE, DRAW_TIME).set_delay(delay)
	t.tween_property(card_ui, "modulate:a", 1.0, DRAW_TIME * 0.4).set_delay(delay)
	if delay <= 0.0:
		GameAudio.sfx("card")


## Salinan kartu (tanpa input) yang terbang ke pita Buang lalu hilang.
func _animate_discard(card: CardData, local_pos: Vector2, k: float, to_discard: bool, delay: float) -> void:
	if card == null:
		return
	var ghost := CardUI.new()
	ghost.setup(card, true, k)
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.disabled = true
	ghost.z_index = 30
	host.add_child(ghost)
	ghost.global_position = hand_box.global_position + local_pos
	ghost.pivot_offset = ghost.size / 2.0
	var t := ghost.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	if to_discard:
		var dest := book.tab_center(2) - ghost.size / 2.0
		t.tween_property(ghost, "global_position", dest, DISCARD_TIME).set_delay(delay)
		t.tween_property(ghost, "scale", Vector2.ONE * 0.25, DISCARD_TIME).set_delay(delay)
		t.tween_property(ghost, "rotation", 0.5, DISCARD_TIME).set_delay(delay)
		t.tween_property(ghost, "modulate:a", 0.0, DISCARD_TIME * 0.35).set_delay(delay + DISCARD_TIME * 0.65)
	else:
		# Fundalized / kartu yang dibuang permanen: naik & memudar
		t.tween_property(ghost, "position:y", ghost.position.y - 80.0, 0.4).set_delay(delay)
		t.tween_property(ghost, "modulate", Color(1.0, 0.85, 0.4, 0.0), 0.4).set_delay(delay)
	t.chain().tween_callback(ghost.queue_free)


## Saat buku terbuka, kartu di tangan turun ke kotak HandDrawing (setengah keluar layar, tetap terlihat
## dan tidak bisa diklik). Setelah menggambar, kartu naik kembali ke kotak Hand. Hanya geser, tanpa fade.
func set_hand_hidden(hidden: bool, animate := true) -> void:
	hand_hidden = hidden
	var target := _r("HandDrawing").position if hidden else _r("Hand").position
	_set_cards_interactive(not hidden)
	if hidden:
		hand_box.z_index = 25   # di atas buku terbuka (z 20), jadi kartu tetap terlihat di bawah layar
	if _hand_tween != null:
		_hand_tween.kill()
	if not animate:
		hand_box.position = target
		hand_box.z_index = 25 if hidden else 5
		return
	_hand_tween = hand_box.create_tween()
	_hand_tween.set_trans(Tween.TRANS_CUBIC)
	_hand_tween.set_ease(Tween.EASE_OUT)
	_hand_tween.tween_property(hand_box, "position", target, 0.28)
	if not hidden:
		_hand_tween.tween_callback(func(): hand_box.z_index = 5)   # kembali di atas buku idle


func _set_cards_interactive(on: bool) -> void:
	for c in hand_box.get_children():
		if c is Control:
			(c as Control).mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE


## Musuh (hidup) di bawah titik layar ini, sekaligus disorot. null kalau tidak ada.
func enemy_at(global_pos: Vector2, highlight := true) -> EnemyInstance:
	var found: EnemyView = null
	for e in enemy_views:
		var view: EnemyView = enemy_views[e]
		if is_instance_valid(view) and view.is_visible_in_tree() and (e as EnemyInstance).is_alive() \
				and view.hit_test(global_pos):
			# Bagian boss (di atas gambar tubuh) lebih diutamakan daripada tubuhnya
			if found == null or view is EnemyPartView:
				found = view
	if highlight:
		clear_enemy_highlight()
		if found != null:
			found.set_highlight(true)
			_hover_enemy = found
	return found.enemy if found != null else null


func clear_enemy_highlight() -> void:
	if _hover_enemy != null and is_instance_valid(_hover_enemy):
		_hover_enemy.set_highlight(false)
	_hover_enemy = null


func _r(path: String) -> Rect2:
	return layout.rect(path) if layout != null and is_instance_valid(layout) else BattleLayout.default_rect(path)


# Ganti gambar bar health & shield sesuai persentase.
func _update_hud_bars(p: PlayerBattleData) -> void:
	var hp_percent := float(p.hp) / float(maxi(1, p.max_hp))
	if health_rect != null:
		_set_bar_image(health_rect, GameAssets.get_health_texture(hp_percent), health_width)
	else:
		hp_bar.max_value = p.max_hp
		hp_bar.value = p.hp
	if shield_rect != null:
		var shield_percent := float(p.block) / float(GameAssets.SHIELD_MAX_DISPLAY)
		_set_bar_image(shield_rect, GameAssets.get_shield_texture(shield_percent), shield_width)


func _set_bar_image(rect: TextureRect, tex: Texture2D, width: float) -> void:
	if tex == null:
		return
	rect.texture = tex
	rect.custom_minimum_size = Vector2(width, width * tex.get_height() / tex.get_width())


# Label Ink Droplet + tombol Inventory di pojok kanan atas. Dibuat lewat script supaya ikut jalan walau UI sudah di-bake.
func update_droplets() -> void:
	if Engine.is_editor_hint():
		return
	if droplet_label == null or not is_instance_valid(droplet_label):
		var box := HBoxContainer.new()
		box.name = "TopRightBox"
		box.alignment = BoxContainer.ALIGNMENT_END
		box.add_theme_constant_override("separation", 16)
		box.z_index = 2
		host.add_child(box)
		box.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		box.offset_left = -530
		box.offset_right = -125   # sisakan tempat untuk tombol Menu (autoload GameMenu)
		box.offset_top = 12
		box.offset_bottom = 52
		droplet_label = Label.new()
		droplet_label.name = "InkDropletLabel"
		droplet_label.add_theme_font_size_override("font_size", 25)
		droplet_label.add_theme_color_override("font_color", Color(0.55, 0.75, 1.0))
		droplet_label.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08))
		droplet_label.add_theme_constant_override("outline_size", 4)
		droplet_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		droplet_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(droplet_label)
		inventory_button = Button.new()
		inventory_button.name = "InventoryButton"
		inventory_button.text = "Inventory"
		inventory_button.focus_mode = Control.FOCUS_NONE
		inventory_button.custom_minimum_size = Vector2(130, 40)
		inventory_button.add_theme_font_size_override("font_size", 20)
		if on_inventory_pressed.is_valid():
			inventory_button.pressed.connect(on_inventory_pressed)
		box.add_child(inventory_button)
	droplet_label.text = "Ink Droplet: %d" % RunState.inventory.droplets


# Daftar drawing tool di kiri atas (di bawah HUD). Hanya dibuat saat game berjalan.
func _update_tool_label() -> void:
	if Engine.is_editor_hint():
		return
	if tool_label == null or not is_instance_valid(tool_label):
		tool_label = Label.new()
		tool_label.name = "ToolLabel"
		tool_label.add_theme_font_size_override("font_size", 19)
		tool_label.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08))
		tool_label.add_theme_constant_override("outline_size", 4)
		tool_label.z_index = 2
		host.add_child(tool_label)
		tool_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		tool_label.offset_left = 16
		tool_label.offset_top = 185
	var inv := RunState.inventory
	var owned := inv.owned_tools()
	for i in tool_slots.size():
		var t: DrawingToolData = owned[i] if i < owned.size() else null
		(tool_slots[i] as ToolSlot).set_tool(t, inv.stacks(t.id) if t != null else 0)
	if not tool_slots.is_empty():
		tool_label.visible = false   # ikon di slot HUD sudah menggantikan daftar teks
		return
	var lines: Array[String] = ["Drawing Tool %d/%d" % [inv.used_slots(), inv.max_slots]]
	var tips: Array[String] = []
	for t in inv.owned_tools():
		var n := inv.stacks(t.id)
		lines.append("- " + (t.display_name if not t.is_stackable() else "%s x%d" % [t.display_name, n]))
		tips.append("%s: %s" % [t.display_name, t.description])
	tool_label.text = "\n".join(lines)
	tool_label.tooltip_text = "\n".join(tips)
	tool_label.mouse_filter = Control.MOUSE_FILTER_STOP if not tips.is_empty() else Control.MOUSE_FILTER_IGNORE


# Pile Fundalized di pojok kanan bawah. Hanya dibuat saat game berjalan (bukan di editor).
func build_fundalized_pile(on_pressed: Callable) -> void:
	if Engine.is_editor_hint():
		return
	if fundalized_ui != null and is_instance_valid(fundalized_ui):
		return
	var btn := Button.new()
	btn.name = "FundalizedPile"
	btn.focus_mode = Control.FOCUS_NONE
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		btn.add_theme_stylebox_override(state, empty)
	btn.tooltip_text = "Fundalized: kartu yang hanya bisa dimainkan sekali tiap room. Klik untuk melihat isinya."
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.z_index = BattleConfig.FUNDALIZED_PILE_Z
	host.add_child(btn)
	var r := _r("FundalizedPile")
	btn.position = r.position
	btn.size = r.size
	btn.pressed.connect(on_pressed)
	fundalized_pile_view = PileUI.new()
	fundalized_pile_view.scale = r.size / CardUI.CARD_SIZE
	btn.add_child(fundalized_pile_view)
	fundalized_pile_view.setup("Fundalized", 0, CardUI.FUNDALIZED_COLOR)
	fundalized_ui = btn


# ============================================================
# MEMBANGUN UI DARI SCRIPT
# ============================================================
func build() -> void:
	_build_background()
	target_arrow = TargetArrow.new()
	host.add_child(target_arrow)
	target_marker = TargetMarker.new()
	host.add_child(target_marker)
	low_hp_vignette = ColorRect.new()
	low_hp_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	low_hp_vignette.z_index = 40
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/low_hp_vignette.gdshader")
	low_hp_vignette.material = mat
	host.add_child(low_hp_vignette)
	low_hp_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	low_hp_vignette.visible = false

	# --- Pesan info giliran (kotak Message di Layout) ---
	message_label = Label.new()
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	message_label.add_theme_font_size_override("font_size", 27)
	message_label.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08))
	message_label.add_theme_constant_override("outline_size", 6)
	host.add_child(message_label)
	var mr := _r("Message")
	message_label.position = mr.position
	message_label.size = mr.size
	message_label.z_index = 7
	message_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	message_label.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08))
	message_label.add_theme_constant_override("outline_size", 5)

	_build_stage()

	# --- Kartu di tangan (kotak Hand di Layout), tampil di atas buku idle ---
	hand_box = Control.new()
	hand_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(hand_box)
	var hr := _r("Hand")
	hand_box.position = hr.position
	hand_box.size = hr.size
	hand_box.z_index = 5   # kartu di tangan tampil di atas buku idle

	_build_player_hud()

	# --- Buku (tertutup saat idle, terbuka saat menggambar). Sinyalnya disambung controller. ---
	book = BookUI.new()
	book.layout = layout
	host.add_child(book)
	book.setup()

	# --- Tombol lanjut/ulang (muncul saat game selesai). Teks diatur controller. ---
	restart_button = Button.new()
	restart_button.text = "Main Lagi"
	restart_button.visible = false
	restart_button.custom_minimum_size = Vector2(200, 50)
	host.add_child(restart_button)
	restart_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	restart_button.z_index = 30   # selalu di atas buku
	_name_nodes()


func _build_background() -> void:
	# Background 3 lapisan: 1 -> 3 -> 2
	var bg := ColorRect.new()
	bg.color = Color(0.09, 0.08, 0.13)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Lapisan 1: background_1
	var top_tex := bg_top_override if bg_top_override != null else GameAssets.get_texture(GameAssets.BG_TOP)
	if top_tex != null:
		var bg_top := TextureRect.new()
		bg_top.texture = top_tex
		bg_top.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg_top.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		host.add_child(bg_top)
		bg_top.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Lapisan 2: background_3, menempel di bawah layar
	var bottom_tex := bg_bottom_override if bg_bottom_override != null else GameAssets.get_texture(GameAssets.BG_BOTTOM)
	if bottom_tex != null:
		var bg_bottom := TextureRect.new()
		bg_bottom.texture = bottom_tex
		bg_bottom.expand_mode = TextureRect.EXPAND_FIT_HEIGHT_PROPORTIONAL
		bg_bottom.stretch_mode = TextureRect.STRETCH_SCALE
		bg_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
		host.add_child(bg_bottom)
		bg_bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		bg_bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
		if ground_offset_y != 0.0:
			bg_bottom.offset_top += ground_offset_y
			bg_bottom.offset_bottom += ground_offset_y

	# Lapisan 3: background_2, menimpa semua background
	var overlay_tex: Texture2D = null if no_overlay else (bg_overlay_override if bg_overlay_override != null else GameAssets.get_texture(GameAssets.BG_OVERLAY))
	if overlay_tex != null:
		var bg_overlay := TextureRect.new()
		bg_overlay.texture = overlay_tex
		bg_overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg_overlay.stretch_mode = TextureRect.STRETCH_SCALE
		bg_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		host.add_child(bg_overlay)
		bg_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


# Area karakter: Nira di kotak PlayerArea, musuh di kotak EnemyArea. Semua rata bawah (garis pijakan = sisi bawah kotak).
func _build_stage() -> void:
	var pr := _r("PlayerArea")
	var player_box := VBoxContainer.new()
	player_box.alignment = BoxContainer.ALIGNMENT_END
	player_box.mouse_filter = Control.MOUSE_FILTER_PASS
	player_box.position = pr.position
	player_box.size = pr.size
	player_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	host.add_child(player_box)
	player_label = Label.new()
	player_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	player_label.add_theme_font_size_override("font_size", 22)
	player_label.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08))
	player_label.add_theme_constant_override("outline_size", 4)
	player_status = StatusIconRow.new()
	player_box.add_child(player_status)
	player_box.add_child(player_label)
	player_bar = HpBar.new()
	player_bar.setup(PLAYER_BAR_WIDTH, 21)
	player_box.add_child(player_bar)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 4)   # jarak bar HP ke kepala Nira
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	player_box.add_child(gap)
	# Ukuran gambar mengikuti proporsi aslinya supaya kaki Nira tepat di sisi bawah kotak
	var box := Vector2(pr.size.x, maxf(120.0, pr.size.y - 110.0))   # sisa tinggi untuk ikon status, nama, bar
	var idle: SpriteFrames = load(GameAssets.PLAYER_IDLE) if ResourceLoader.exists(GameAssets.PLAYER_IDLE) else null
	var idle_tex := SpriteAnimRect.first_frame(idle)
	if idle_tex != null:
		var anim := SpriteAnimRect.new()
		anim.setup(idle)
		anim.custom_minimum_size = EnemyView.fit_size(idle_tex, box)
		player_visual = anim
	else:
		player_visual = GameAssets.make_visual(GameAssets.PLAYER, Color(0.3, 0.6, 1.0), EnemyView.fit_size(GameAssets.get_texture(GameAssets.PLAYER), box))
	player_visual.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	player_box.add_child(player_visual)

	var er := _r("EnemyArea")
	enemy_row = HBoxContainer.new()
	enemy_row.alignment = BoxContainer.ALIGNMENT_CENTER
	enemy_row.add_theme_constant_override("separation", 36)
	enemy_row.position = er.position
	enemy_row.size = er.size
	enemy_row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	host.add_child(enemy_row)


func _build_player_hud() -> void:
	# ===== UKURAN & POSISI HUD =====
	var hud_width := 420.0            # memperbesar/memperkecil HUD (dulu 370)
	var hud_pos := Vector2(-40, 2)    # geser HUD. y lebih kecil = lebih ke atas, x negatif = lebih ke kiri
	var s := hud_width / 420.0        # skala otomatis untuk bar & slot di bawah

	var hud := Control.new()
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.position = hud_pos
	host.add_child(hud)

	# Gambar HUD (potret + bingkai bar), paling belakang
	var frame_tex := GameAssets.get_texture(GameAssets.PLAYER_HUD)
	if frame_tex != null:
		var frame := TextureRect.new()
		frame.texture = frame_tex
		frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		frame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		frame.custom_minimum_size = Vector2(hud_width, hud_width * frame_tex.get_height() / frame_tex.get_width())
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud.add_child(frame)
	else:
		hud.add_child(GameAssets.make_visual("", Color(0.3, 0.6, 1.0), Vector2(110, 110) * s))   # placeholder

	# ===== BAR: health (atas), shield (bawah health), lalu 5 slot status =====
	var bar_pos := Vector2(150, 68) * s
	health_width = 237.0 * s
	shield_width = health_width * 0.7   # 0.5 = setengah health, 1.0 = sama lebar

	var bars := VBoxContainer.new()
	bars.position = bar_pos
	bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bars.add_theme_constant_override("separation", int(4 * s))
	hud.add_child(bars)

	# --- Health ---
	var health_tex := GameAssets.get_health_texture(1.0)
	if health_tex != null:
		health_rect = TextureRect.new()
		health_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		health_rect.stretch_mode = TextureRect.STRETCH_SCALE
		health_rect.modulate = GameAssets.HEALTH_TINT
		health_rect.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		health_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bars.add_child(health_rect)
		_set_bar_image(health_rect, health_tex, health_width)
	else:
		# Cadangan: bar biasa berwarna merah kalau gambar health tidak ditemukan
		hp_bar = ProgressBar.new()
		hp_bar.show_percentage = false
		hp_bar.custom_minimum_size = Vector2(health_width, 27.0 * s)
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color(0.85, 0.1, 0.1)
		hp_bar.add_theme_stylebox_override("fill", fill)
		bars.add_child(hp_bar)
	# hp_bar tetap dibuat (tersembunyi) supaya tidak error kalau health_rect dipakai
	if hp_bar == null:
		hp_bar = ProgressBar.new()
		hp_bar.visible = false

	# --- Shield (kecil, di bawah health) ---
	var shield_tex := GameAssets.get_shield_texture(0.0)
	if shield_tex != null:
		shield_rect = TextureRect.new()
		shield_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shield_rect.stretch_mode = TextureRect.STRETCH_SCALE
		shield_rect.modulate = GameAssets.SHIELD_TINT
		shield_rect.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		shield_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bars.add_child(shield_rect)
		_set_bar_image(shield_rect, shield_tex, shield_width)

	# --- Slot drawing tool (di bawah shield): ikon tool + jumlah stack, hover = efek ---
	var slot_size := Vector2(38, 38) * s
	var slot_gap := int(6 * s)
	var slots := HBoxContainer.new()
	slots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slots.add_theme_constant_override("separation", slot_gap)
	bars.add_child(slots)
	tool_slots.clear()
	for i in maxi(5, RunState.inventory.max_slots if RunState.inventory != null else 5):
		var slot := ToolSlot.new()
		slot.setup(slot_size)
		slots.add_child(slot)
		tool_slots.append(slot)


# ============================================================
# Nama node (memudahkan debug di Remote scene tree)
# ============================================================
func _name_nodes() -> void:
	message_label.name = "MessageLabel"
	enemy_row.name = "EnemyRow"
	player_visual.get_parent().name = "PlayerBox"
	player_visual.name = "PlayerVisual"
	player_label.name = "PlayerLabel"
	hand_box.name = "HandBox"
	book.name = "Book"
	restart_button.name = "RestartButton"
	if health_rect != null:
		health_rect.name = "HealthBar"
		health_rect.get_parent().name = "Bars"
		health_rect.get_parent().get_parent().name = "PlayerHUD"
	if shield_rect != null:
		shield_rect.name = "ShieldBar"
	if hp_bar != null and hp_bar.is_inside_tree():
		hp_bar.name = "HpBar"
