class_name BattleUI
extends RefCounted
## Membangun & memperbarui semua tampilan battle (background, karakter, HUD, bar HP, tangan, label).
## Dua mode: build() = UI dibuat script, bind_baked() = UI sudah jadi node scene (hasil "Bake To Scene").

var host: Control                 # node battle (induk semua UI)
var enemy_index := 0              # diisi controller sebelum build / bind_baked
var on_card_pressed: Callable     # dipanggil dengan CardUI saat kartu diklik

var hp_bar: ProgressBar           # bar cadangan (dipakai kalau gambar health tidak ada)
var health_rect: TextureRect
var shield_rect: TextureRect
var health_width := 0.0
var shield_width := 0.0
var player_label: Label
var enemy_label: Label
var message_label: Label
var hand_box: HBoxContainer
var restart_button: Button
var enemy_box: VBoxContainer
var enemy_visual: Control
var player_visual: Control
var enemy_bar: Control
var enemy_bar_fill: TextureRect
var book: BookUI
var droplet_label: Label
var tool_label: Label
var fundalized_ui: Control
var fundalized_pile_view: PileUI

var _health_used := Rect2()       # area berwarna pada gambar bar penuh (dihitung sekali)


func _init(p_host: Control) -> void:
	host = p_host


# ============================================================
# PEMBARUAN TAMPILAN
# ============================================================
func set_message(text: String) -> void:
	if message_label:
		message_label.text = text


func refresh(bm: BattleManager, max_ink: int) -> void:
	var p := bm.player
	var e := bm.enemy
	var d := bm.deck
	# Pita di sisi buku: 3 = ink, 4 = deck, 2 = discard
	book.set_ink(p.ink, max_ink)
	book.set_deck(d.draw_pile.size())
	book.set_discard(d.discard_pile.size())
	update_droplets()
	_update_tool_label()
	_update_hud_bars(p)
	_update_hp_bar(enemy_bar, enemy_bar_fill, float(e.hp) / float(maxi(1, e.max_hp)))

	player_label.text = "Player\nBlock %d" % p.block
	var player_fx := StatusManager.to_text(p.status)
	if player_fx != "":
		player_label.text += "\n" + player_fx
	enemy_label.text = e.enemy_name
	var enemy_fx := StatusManager.to_text(e.status)
	if enemy_fx != "":
		enemy_label.text += "\n" + enemy_fx

	if fundalized_pile_view != null and is_instance_valid(fundalized_pile_view):
		fundalized_pile_view.set_count(d.fundalized_pile.size())
		fundalized_ui.modulate = Color.WHITE if not d.fundalized_pile.is_empty() else Color(1, 1, 1, 0.6)
	_refresh_hand(d.hand, p.ink)


func _refresh_hand(hand: Array[CardData], ink: int) -> void:
	for child in hand_box.get_children():
		hand_box.remove_child(child)
		child.queue_free()
	var n := hand.size()
	var step := 110.0
	if n > 1:
		step = minf(110.0, (BattleConfig.HAND_WIDTH - CardUI.CARD_SIZE.x) / (n - 1))
	# Separation negatif = kartu bertumpuk (supaya 15 kartu muat di layar)
	hand_box.add_theme_constant_override("separation", int(step - 100.0))
	for card in hand:
		var card_ui := CardUI.new()
		card_ui.setup(card, card.ink_cost <= ink)
		card_ui.pressed.connect(on_card_pressed.bind(card_ui))
		hand_box.add_child(card_ui)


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


# Ganti gambar isi bar sesuai persentase (0.0 - 1.0) dan tempatkan di dalam bingkai.
func _update_hp_bar(bar: Control, fill: TextureRect, percent: float) -> void:
	if bar == null or fill == null:
		return
	var tex := GameAssets.get_health_texture(percent)
	if tex == null:
		return
	var holder_size := bar.custom_minimum_size
	var area := Rect2(holder_size * BattleConfig.ENEMY_FILL_AREA.position, holder_size * BattleConfig.ENEMY_FILL_AREA.size)
	var used := _health_used_rect()
	var k := area.size.x / used.size.x
	fill.texture = tex
	fill.size = tex.get_size() * k
	fill.position = Vector2(
		area.position.x - used.position.x * k,
		area.get_center().y - (used.position.y + used.size.y * 0.5) * k)


func _health_used_rect() -> Rect2:
	if _health_used.size.x > 0.0:
		return _health_used
	var full := GameAssets.get_health_texture(1.0)
	var rect := Rect2(Vector2.ZERO, full.get_size())
	var img := full.get_image()
	if img != null:
		var r := img.get_used_rect()
		if r.size.x > 0:
			rect = Rect2(r)
	_health_used = rect
	return rect


# Label jumlah ink droplet di pojok kanan atas. Dibuat lewat script supaya ikut jalan walau UI sudah di-bake.
func update_droplets() -> void:
	if droplet_label == null or not is_instance_valid(droplet_label) or not droplet_label.is_inside_tree():
		droplet_label = host.find_child("InkDropletLabel", true, false) as Label
	if droplet_label == null:
		droplet_label = Label.new()
		droplet_label.name = "InkDropletLabel"
		droplet_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		droplet_label.add_theme_font_size_override("font_size", 20)
		droplet_label.add_theme_color_override("font_color", Color(0.55, 0.75, 1.0))
		droplet_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		droplet_label.z_index = 2
		host.add_child(droplet_label)
		droplet_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		droplet_label.offset_left = -240
		droplet_label.offset_right = -20
		droplet_label.offset_top = 12
		droplet_label.offset_bottom = 42
	LootStore.load_data()
	droplet_label.text = "Ink Droplet: %d" % LootStore.ink_droplets


# Daftar drawing tool di kiri atas (di bawah HUD). Hanya dibuat saat game berjalan.
func _update_tool_label() -> void:
	if Engine.is_editor_hint():
		return
	if tool_label == null or not is_instance_valid(tool_label):
		tool_label = Label.new()
		tool_label.name = "ToolLabel"
		tool_label.add_theme_font_size_override("font_size", 15)
		tool_label.z_index = 2
		host.add_child(tool_label)
		tool_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		tool_label.offset_left = 12
		tool_label.offset_top = 150
	LootStore.load_data()
	var lines: Array[String] = []
	var tips: Array[String] = []
	var seen := {}
	for id in LootStore.tools:
		if seen.has(id) or not DrawingToolDB.TOOLS.has(id):
			continue
		seen[id] = true
		var n := LootStore.count_tool(id)
		var def := DrawingToolDB.get_def(id)
		lines.append(def["name"] if n <= 1 else "%s x%d" % [def["name"], n])
		tips.append("%s: %s" % [def["name"], def["desc"]])
	if lines.is_empty():
		tool_label.text = ""
		tool_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return
	tool_label.text = "Drawing Tool\n" + "\n".join(lines)
	tool_label.tooltip_text = "\n".join(tips)
	tool_label.mouse_filter = Control.MOUSE_FILTER_STOP   # supaya tooltip muncul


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
	btn.custom_minimum_size = CardUI.CARD_SIZE
	btn.tooltip_text = "Fundalized: kartu yang hanya bisa dimainkan sekali tiap room. Klik untuk melihat isinya."
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.z_index = BattleConfig.FUNDALIZED_PILE_Z
	host.add_child(btn)
	btn.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	btn.offset_right = -BattleConfig.FUNDALIZED_PILE_MARGIN.x
	btn.offset_left = btn.offset_right - CardUI.CARD_SIZE.x
	btn.offset_bottom = -BattleConfig.FUNDALIZED_PILE_MARGIN.y
	btn.offset_top = btn.offset_bottom - CardUI.CARD_SIZE.y
	btn.pressed.connect(on_pressed)
	fundalized_pile_view = PileUI.new()
	btn.add_child(fundalized_pile_view)
	fundalized_pile_view.setup("Fundalized", 0, CardUI.FUNDALIZED_COLOR)
	fundalized_ui = btn


# ============================================================
# MEMBANGUN UI DARI SCRIPT
# ============================================================
func build() -> void:
	_build_background()

	# --- Pesan di atas ---
	message_label = Label.new()
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.add_theme_font_size_override("font_size", 20)
	host.add_child(message_label)
	message_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	message_label.offset_top = 15
	message_label.offset_bottom = 55

	_build_stage()

	# --- Tengah bawah: kartu di tangan ---
	hand_box = HBoxContainer.new()
	hand_box.alignment = BoxContainer.ALIGNMENT_CENTER
	host.add_child(hand_box)
	hand_box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hand_box.offset_left = 150
	hand_box.offset_right = -160
	hand_box.offset_top = -190
	hand_box.offset_bottom = -10
	hand_box.z_index = 5   # kartu di tangan tampil di atas buku tertutup

	_build_player_hud()

	# --- Buku (tertutup saat idle, terbuka saat menggambar). Sinyalnya disambung controller. ---
	book = BookUI.new()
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
	var top_tex := GameAssets.get_texture(GameAssets.BG_TOP)
	if top_tex != null:
		var bg_top := TextureRect.new()
		bg_top.texture = top_tex
		bg_top.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg_top.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		host.add_child(bg_top)
		bg_top.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Lapisan 2: background_3, menempel di bawah layar
	var bottom_tex := GameAssets.get_texture(GameAssets.BG_BOTTOM)
	if bottom_tex != null:
		var bg_bottom := TextureRect.new()
		bg_bottom.texture = bottom_tex
		bg_bottom.expand_mode = TextureRect.EXPAND_FIT_HEIGHT_PROPORTIONAL
		bg_bottom.stretch_mode = TextureRect.STRETCH_SCALE
		bg_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
		host.add_child(bg_bottom)
		bg_bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		bg_bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN

	# Lapisan 3: background_2, menimpa semua background
	var overlay_tex := GameAssets.get_texture(GameAssets.BG_OVERLAY)
	if overlay_tex != null:
		var bg_overlay := TextureRect.new()
		bg_overlay.texture = overlay_tex
		bg_overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg_overlay.stretch_mode = TextureRect.STRETCH_SCALE
		bg_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		host.add_child(bg_overlay)
		bg_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


# Area karakter (player kiri, musuh kanan)
func _build_stage() -> void:
	var stage := HBoxContainer.new()
	stage.alignment = BoxContainer.ALIGNMENT_CENTER
	stage.add_theme_constant_override("separation", 320)
	host.add_child(stage)
	stage.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	stage.offset_top = 120   # naik/turunkan kedua angka (selisih tetap) untuk garis pijakan
	stage.offset_bottom = 430

	var player_box := VBoxContainer.new()
	var player_gap := Control.new()
	player_gap.custom_minimum_size = Vector2(0, 5)   # sama seperti musuh supaya kedua bar sejajar
	player_box.add_child(player_gap)
	player_visual = GameAssets.make_visual(GameAssets.PLAYER, Color(0.3, 0.6, 1.0), Vector2(160, 200))
	player_box.add_child(player_visual)
	player_label = Label.new()
	player_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	player_box.add_child(player_label)
	stage.add_child(player_box)

	enemy_box = VBoxContainer.new()
	var enemy_gap := Control.new()
	enemy_gap.custom_minimum_size = Vector2(0, 5)
	enemy_box.add_child(enemy_gap)
	enemy_visual = _make_enemy_visual()
	enemy_box.add_child(enemy_visual)
	# Bar HP musuh di atas kepala: anak dari gambar musuh, rata tengah, tepat di atasnya
	enemy_bar = _make_enemy_bar()
	enemy_bar_fill = enemy_bar.get_meta("fill")
	enemy_visual.add_child(enemy_bar)
	enemy_bar.position = Vector2(
		(BattleConfig.ENEMY_VISUAL_SIZE.x - enemy_bar.custom_minimum_size.x) / 2.0,
		-enemy_bar.custom_minimum_size.y) + BattleConfig.ENEMY_BAR_OFFSET
	enemy_label = Label.new()
	enemy_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	enemy_box.add_child(enemy_label)
	stage.add_child(enemy_box)


func _make_enemy_visual() -> Control:
	var e: Dictionary = GameAssets.enemy_list[enemy_index]
	return GameAssets.make_visual(e["image"], e["color"], BattleConfig.ENEMY_VISUAL_SIZE)


# Bar HP musuh: bingkai di belakang, isi bar (gambar folder healt) di depan.
func _make_enemy_bar() -> Control:
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

	var bar_w := BattleConfig.ENEMY_BAR_WIDTH
	var bar_h := 24.0
	var frame_tex := GameAssets.get_texture(BattleConfig.ENEMY_BAR_FRAME)
	if frame_tex != null:
		bar_h = bar_w * frame_tex.get_height() / frame_tex.get_width()
	holder.custom_minimum_size = Vector2(bar_w, bar_h)
	holder.size = holder.custom_minimum_size

	if frame_tex != null:
		var frame := TextureRect.new()
		frame.texture = frame_tex
		frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		frame.stretch_mode = TextureRect.STRETCH_SCALE
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.size = Vector2(bar_w, bar_h)
		holder.add_child(frame)

	var fill := TextureRect.new()
	fill.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fill.stretch_mode = TextureRect.STRETCH_SCALE
	fill.modulate = GameAssets.HEALTH_TINT   # warna darah merah
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(fill)
	holder.set_meta("fill", fill)   # supaya isi bar bisa diambil lagi oleh pemanggil
	return holder


func _build_player_hud() -> void:
	# ===== UKURAN & POSISI HUD =====
	var hud_width := 300.0            # memperbesar/memperkecil HUD (dulu 420)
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

	# --- 5 slot status (di bawah shield) ---
	var slot_size := Vector2(26, 20) * s
	var slot_gap := int(7 * s)
	var slots := HBoxContainer.new()
	slots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slots.add_theme_constant_override("separation", slot_gap)
	bars.add_child(slots)
	for i in 5:
		slots.add_child(GameAssets.make_visual("", Color(1, 1, 1, 0.15), slot_size))


# ============================================================
# BAKE: beri nama tetap ke node penting, lalu cari lagi berdasarkan nama
# ============================================================
func _name_nodes() -> void:
	message_label.name = "MessageLabel"
	enemy_box.get_parent().name = "Stage"
	enemy_box.name = "EnemyBox"
	enemy_visual.name = "EnemyVisual"
	enemy_label.name = "EnemyLabel"
	enemy_bar.name = "EnemyBar"
	enemy_bar_fill.name = "EnemyBarFill"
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


# Pengganti build() kalau UI sudah di-bake: cari node berdasarkan nama.
func bind_baked() -> void:
	message_label = host.find_child("MessageLabel", true, false) as Label
	enemy_box = host.find_child("EnemyBox", true, false) as VBoxContainer
	enemy_visual = host.find_child("EnemyVisual", true, false) as Control
	enemy_label = host.find_child("EnemyLabel", true, false) as Label
	enemy_bar = host.find_child("EnemyBar", true, false) as Control
	enemy_bar_fill = host.find_child("EnemyBarFill", true, false) as TextureRect
	player_visual = host.find_child("PlayerVisual", true, false) as Control
	player_label = host.find_child("PlayerLabel", true, false) as Label
	hand_box = host.find_child("HandBox", true, false) as HBoxContainer
	book = host.find_child("Book", true, false) as BookUI
	restart_button = host.find_child("RestartButton", true, false) as Button
	health_rect = host.find_child("HealthBar", true, false) as TextureRect
	shield_rect = host.find_child("ShieldBar", true, false) as TextureRect
	hp_bar = host.find_child("HpBar", true, false) as ProgressBar
	if hp_bar == null:
		hp_bar = ProgressBar.new()   # cadangan tersembunyi, tidak dimasukkan ke scene
		hp_bar.visible = false
	# Lebar bar dibaca dari node (diisi saat bake)
	health_width = health_rect.custom_minimum_size.x if health_rect != null else 0.0
	shield_width = shield_rect.custom_minimum_size.x if shield_rect != null else 0.0

	# Gambar musuh harus sesuai map yang sedang dimainkan, jadi diganti saat game berjalan
	# (di editor dibiarkan supaya node scene tidak berubah).
	if not Engine.is_editor_hint():
		var fresh := _make_enemy_visual()
		fresh.name = "EnemyVisual"
		var parent := enemy_visual.get_parent()
		var idx := enemy_visual.get_index()
		enemy_visual.remove_child(enemy_bar)
		parent.remove_child(enemy_visual)
		enemy_visual.queue_free()
		parent.add_child(fresh)
		parent.move_child(fresh, idx)
		fresh.add_child(enemy_bar)
		enemy_visual = fresh

	book.setup()   # isi buku dibangun script; sinyalnya disambung controller
