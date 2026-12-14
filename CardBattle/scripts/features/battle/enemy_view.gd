class_name EnemyView
extends VBoxContainer
## Tampilan satu musuh di arena: intent, ikon status, nama, bar HP, lalu gambar musuh (paling bawah,
## supaya kaki semua musuh sejajar dengan garis pijakan). Klik = pilih musuh sebagai target kartu.

signal clicked(enemy: EnemyInstance)

const INTENT_COLOR := Color(1.0, 0.92, 0.75)
const TARGET_COLOR := Color(1.0, 0.85, 0.3)
const NAME_COLOR := Color(0.95, 0.93, 0.88)

var enemy: EnemyInstance
var visual: Control
var intent_label: Label
var info_label: Label
var status_row: StatusIconRow
var bar: HpBar

## Jarak antara bar HP dan kepala musuh (px). Besarkan supaya bar lebih ke atas.
const BAR_GAP := 18.0


func setup(p_enemy: EnemyInstance) -> void:
	enemy = p_enemy
	name = "Enemy_%d" % enemy.slot
	alignment = BoxContainer.ALIGNMENT_END
	size_flags_vertical = Control.SIZE_SHRINK_END
	add_theme_constant_override("separation", 2)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	gui_input.connect(_on_gui_input)

	intent_label = _label("", 17, INTENT_COLOR)
	intent_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intent_label.custom_minimum_size = Vector2(maxf(220.0, enemy.data.visual_size.x), 0)
	add_child(intent_label)
	status_row = StatusIconRow.new()
	add_child(status_row)
	info_label = _label("", 16, NAME_COLOR)
	add_child(info_label)

	bar = HpBar.new()
	bar.setup(BattleConfig.ENEMY_BAR_WIDTH)
	add_child(bar)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, BAR_GAP)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(gap)

	var tex: Texture2D = enemy.data.sprite
	if tex != null:
		var rect := TextureRect.new()
		rect.texture = tex
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rect.custom_minimum_size = fit_size(tex, enemy.data.visual_size)   # kaki tepat di garis pijakan
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		visual = rect
	else:
		visual = GameAssets.make_visual("", Color(0.8, 0.3, 0.3), enemy.data.visual_size)
	visual.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	visual.pivot_offset = visual.custom_minimum_size / 2.0
	add_child(visual)
	# Musuh terbang: ruang kosong di bawah gambar + gerak naik-turun pelan
	if enemy.data.float_height > 0.0:
		var air := Control.new()
		air.custom_minimum_size = Vector2(0, enemy.data.float_height)
		air.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(air)
		_start_bob.call_deferred()
	tooltip_text = "%s (%s)\n%s" % [enemy.display_name, EnemyData.category_label(enemy.category()), enemy.data.description]


## Gerak melayang naik-turun (hanya gambar, bar & teks diam). Container tidak mengatur
## posisi anak secara terus-menerus, jadi tween dipasang pada `position:y` relatif posisi awal.
func _start_bob() -> void:
	if not is_inside_tree() or visual == null:
		return
	await get_tree().process_frame
	var amp := enemy.data.bob_amplitude
	if amp <= 0.0:
		return
	var base_y := visual.position.y
	var tw := visual.create_tween().set_loops()
	tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(visual, "position:y", base_y - amp, 1.2)
	tw.tween_property(visual, "position:y", base_y, 1.2)


## Ukuran gambar yang muat di dalam `box` tanpa mengubah proporsi.
static func fit_size(tex: Texture2D, box: Vector2) -> Vector2:
	if tex == null or tex.get_width() <= 0 or tex.get_height() <= 0:
		return box
	var k := minf(box.x / tex.get_width(), box.y / tex.get_height())
	return Vector2(tex.get_width(), tex.get_height()) * k


## Sorotan saat kartu di-drag ke atas musuh ini.
func set_highlight(on: bool) -> void:
	if visual != null:
		visual.self_modulate = Color(1.0, 0.85, 0.55) if on else Color.WHITE


func _label(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func refresh(is_target: bool, show_intent: bool) -> void:
	if enemy == null:
		return
	visible = enemy.is_alive()
	var info := "> %s <" % enemy.display_name if is_target else enemy.display_name
	info_label.add_theme_color_override("font_color", TARGET_COLOR if is_target else NAME_COLOR)
	info_label.text = info
	status_row.update_status(enemy.status)
	var intents: Array[String] = []
	if show_intent:
		if enemy.stack("painted") > 0:
			intents.append("Painted: skip")
		else:
			for a in enemy.planned:
				intents.append(EnemyAI.intent_text(enemy, a))
	intent_label.text = "  |  ".join(intents)
	bar.set_value(enemy.hp, enemy.max_hp)
	bar.set_block(enemy.block)


func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit(enemy)
