class_name EnemyPartView
extends EnemyView
## Satu bagian tubuh boss (contoh: Sabit / Perisai / Buku / Kuas milik Voura).
## Gambarnya ditumpuk di atas gambar tubuh (kanvas sama besar), kotak info (nama, intent, bar HP,
## status) ditaruh di kiri/kanan gambar oleh EnemyView._layout_parts(). Punya HP sendiri dan bisa
## jadi target kartu: klik / drag ke gambar bagiannya (hanya piksel yang tidak transparan).

const PART_NAME_FONT := 18
const PART_INTENT_SIZE := 46.0

var body_view: EnemyView
var sprite: PartSprite
var leader: Line2D   # garis penghubung kotak info -> alat


func setup_part(p_enemy: EnemyInstance, p_body_view: EnemyView) -> void:
	enemy = p_enemy
	body_view = p_body_view
	name = "Part_%d" % enemy.slot
	add_theme_constant_override("separation", 2)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	gui_input.connect(_on_gui_input)
	tooltip_text = " "

	# Kotak ringkas: [intent] [nama / bar HP], status di bawahnya
	info_label = _label("", PART_NAME_FONT, NAME_COLOR)
	intent_row = _make_intent_row()
	intent_row.custom_minimum_size = Vector2(0, PART_INTENT_SIZE + 12)
	bar = HpBar.new()
	bar.setup(BattleConfig.PART_BAR_WIDTH, 17)
	status_row = StatusIconRow.new()
	status_row.custom_minimum_size = Vector2.ZERO
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 1)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# nama + bar di sisi yang dekat alat, intent di sisi luar
	if enemy.data.part_info_side < 0:
		row.add_child(intent_row)
		row.add_child(col)
	else:
		row.add_child(col)
		row.add_child(intent_row)
	col.add_child(info_label)
	col.add_child(bar)
	add_child(status_row)
	mouse_entered.connect(func(): set_highlight(true))
	mouse_exited.connect(func(): set_highlight(false))

	# Gambar bagian, menutupi gambar tubuh persis
	leader = Line2D.new()
	leader.width = 3.0
	leader.default_color = Color(0.12, 0.1, 0.16, 0.85)
	leader.antialiased = true
	body_view.visual.add_child(leader)
	sprite = PartSprite.new()
	sprite.setup(enemy.data.sprite, build_detail_panel)
	sprite.gui_input.connect(_on_gui_input)
	body_view.visual.add_child(sprite)
	sprite.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var t: BossTuning = enemy.tuning
	if t == null and enemy.body != null:
		t = enemy.body.data.tuning   # boss tanpa tuning (preset Voura OG): gerak melayang tetap sama
	if t != null:
		sprite.start_float.call_deferred(t.part_spread, t.float_amplitude, t.float_period, body_view.visual)
	visual = sprite
	body_view.visual.add_child(self)
	body_view.add_part_view(self)


func refresh(is_target: bool, show_intent: bool) -> void:
	super.refresh(is_target, show_intent)
	if sprite != null:
		sprite.visible = enemy.is_alive()
	if leader != null:
		leader.visible = enemy.is_alive()


func _intent_size() -> float:
	return PART_INTENT_SIZE


## Kotak gambar bagian (piksel tidak transparan) dalam koordinat gambar tubuh.
func part_rect() -> Rect2:
	return sprite.rect_in_body() if sprite != null else Rect2()


func hit_test(global_pos: Vector2) -> bool:
	if not visible:
		return false
	if get_global_rect().has_point(global_pos):
		return true
	return sprite != null and sprite.hit_global(global_pos)


func set_highlight(on: bool) -> void:
	if sprite != null:
		sprite.self_modulate = Color(1.0, 0.85, 0.55) if on else Color.WHITE
