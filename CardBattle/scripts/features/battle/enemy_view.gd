class_name EnemyView
extends VBoxContainer

const RAGE_TINT := Color(1.0, 0.72, 0.72)   # warna tubuh boss saat Mengamuk
## Tampilan satu musuh di arena: ikon intent, ikon status, nama, bar HP, lalu gambar musuh (paling bawah,
## supaya kaki semua musuh sejajar dengan garis pijakan). Klik = pilih musuh sebagai target kartu.
## Hover ikon intent / gambar musuh = panel detail (HP, shield, status, aksi berikutnya).
##
## Boss berbagian (EnemyData.parts, contoh Voura): header dibuat ringkas (intent di samping bar) dan
## tiap bagian tampil sebagai EnemyPartView: gambarnya ditumpuk di atas gambar tubuh, kotak info-nya
## (bar HP + intent) di kiri/kanan gambar.

signal clicked(enemy: EnemyInstance)

const TARGET_COLOR := Color(1.0, 0.85, 0.3)
const NAME_COLOR := Color(0.95, 0.93, 0.88)
const NAME_FONT := 21
## Jarak antara bar HP dan kepala musuh (px). Besarkan supaya bar lebih ke atas.
const BAR_GAP := 14.0
## Lebar kotak info bagian boss di kiri/kanan gambar
const PART_INFO_WIDTH := 170.0

var enemy: EnemyInstance
var visual: Control
var intent_row: HBoxContainer
var info_label: Label
var status_row: StatusIconRow
var bar: HpBar
var part_views: Array = []        # EnemyPartView (hanya boss berbagian)
var _intent_key := ""
## true = tetap tampil walau sudah mati (animasi Voura kalah di outro)
var force_visible := false


func setup(p_enemy: EnemyInstance) -> void:
	enemy = p_enemy
	name = "Enemy_%d" % enemy.slot
	alignment = BoxContainer.ALIGNMENT_END
	size_flags_vertical = Control.SIZE_SHRINK_END
	add_theme_constant_override("separation", 3)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	gui_input.connect(_on_gui_input)
	tooltip_text = " "

	intent_row = _make_intent_row()
	status_row = StatusIconRow.new()
	info_label = _label("", NAME_FONT, NAME_COLOR)
	bar = HpBar.new()
	bar.setup(BattleConfig.ENEMY_BAR_WIDTH, BattleConfig.ENEMY_BAR_FONT)

	if enemy.data.parts.is_empty():
		add_child(intent_row)
		add_child(status_row)
		add_child(info_label)
		add_child(bar)
		_fit_header.call_deferred()
	else:
		_build_compact_header()
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, BAR_GAP)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(gap)

	var tex: Texture2D = enemy.data.sprite
	var idle_tex := SpriteAnimRect.first_frame(enemy.data.idle_frames)
	if idle_tex != null:
		var anim := SpriteAnimRect.new()
		anim.setup(enemy.data.idle_frames)
		anim.custom_minimum_size = fit_size(idle_tex, enemy.data.visual_size)
		visual = anim
	elif tex != null:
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
	if not enemy.data.parts.is_empty():
		# ruang di kiri & kanan gambar untuk kotak info bagian
		custom_minimum_size.x = visual.custom_minimum_size.x + PART_INFO_WIDTH * 2.0
	# Musuh terbang: ruang kosong di bawah gambar + gerak naik-turun pelan
	if enemy.data.float_height > 0.0:
		var air := Control.new()
		air.custom_minimum_size = Vector2(0, enemy.data.float_height)
		air.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(air)
		_start_bob.call_deferred()
	elif enemy.data.tuning != null:
		# Boss melayang (angka di BossTuning)
		_start_bob.call_deferred(enemy.data.tuning.float_amplitude, enemy.data.tuning.float_period)
		_start_sway.call_deferred(enemy.data.tuning.sway_degrees, enemy.data.tuning.float_period * 1.7)


## Header ringkas: [intent] [status / nama / bar]. Dipakai boss berbagian, dan musuh tinggi yang
## ikon intent-nya akan terpotong di atas layar.
func _build_compact_header() -> void:
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 10)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(head)
	move_child(head, 0)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 2)
	status_row.custom_minimum_size = Vector2.ZERO   # baris status hanya makan tempat kalau ada isinya
	for c in [intent_row, status_row, info_label, bar]:
		if c.get_parent() != null:
			c.get_parent().remove_child(c)
	head.add_child(intent_row)
	head.add_child(col)
	col.add_child(status_row)
	col.add_child(info_label)
	col.add_child(bar)


## Batas atas layar untuk header musuh (di bawahnya ada judul ruangan).
const HEADER_MIN_Y := 96.0

func _fit_header() -> void:
	if not is_inside_tree():
		return
	for i in 3:   # tunggu container selesai mengatur posisi
		await get_tree().process_frame
	if is_instance_valid(self) and visual != null and visual.size.y > 0.0 \
			and intent_row.get_global_rect().position.y < HEADER_MIN_Y:
		_build_compact_header()


## Bagian tubuh boss (dipanggil BattleUI setelah view tubuh dibuat).
func add_part_view(part_view: EnemyPartView) -> void:
	part_views.append(part_view)
	_layout_parts.call_deferred()


func _make_intent_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.custom_minimum_size = Vector2(0, IntentIcon.SIZE + 18)
	return row


## Gerak melayang naik-turun (hanya gambar, bar & teks diam). Container tidak mengatur
## posisi anak secara terus-menerus, jadi tween dipasang pada `position:y` relatif posisi awal.
func _start_bob(amp := -1.0, period := 1.2) -> void:
	if not is_inside_tree() or visual == null:
		return
	await get_tree().process_frame
	if amp < 0.0:
		amp = enemy.data.bob_amplitude
	if amp <= 0.0:
		return
	var base_y := visual.position.y
	var tw := visual.create_tween().set_loops()
	tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(visual, "position:y", base_y - amp, period)
	tw.tween_property(visual, "position:y", base_y, period)


## Goyang miring pelan (boss melayang).
func _start_sway(degrees: float, period: float) -> void:
	if degrees <= 0.0 or not is_inside_tree() or visual == null:
		return
	await get_tree().process_frame
	visual.pivot_offset = visual.size / 2.0
	var tw := visual.create_tween().set_loops()
	tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(visual, "rotation_degrees", degrees, period)
	tw.tween_property(visual, "rotation_degrees", -degrees, period)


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


## Titik layar ini mengenai musuh ini? (dipakai saat kartu di-drag)
func hit_test(global_pos: Vector2) -> bool:
	return get_global_rect().grow(10).has_point(global_pos)


func _label(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08))
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func refresh(is_target: bool, show_intent: bool) -> void:
	if enemy == null:
		return
	visible = enemy.is_alive() or force_visible
	info_label.add_theme_color_override("font_color", TARGET_COLOR if is_target else NAME_COLOR)
	var shown := enemy.display_name + (" (Mengamuk)" if enemy.raging else "")
	info_label.text = "> %s <" % shown if is_target else shown
	if visual != null:
		visual.self_modulate = RAGE_TINT if enemy.raging else Color.WHITE
	status_row.update_status(enemy.status)
	_update_intents(show_intent)
	bar.set_value(enemy.hp, enemy.max_hp)
	bar.set_block(enemy.block)
	if not part_views.is_empty():
		_layout_parts.call_deferred()


# Ikon intent dibuat ulang hanya kalau isinya berubah (supaya hover/tooltip tidak berkedip)
func _update_intents(show_intent: bool) -> void:
	var items: Array = []
	if show_intent and enemy.is_alive():
		if enemy.stack("painted") > 0:
			items.append(["skip", ""])
		else:
			for a in enemy.planned:
				items.append([IntentIcon.kind_of(a), IntentIcon.value_of(enemy, a)])
	var key := str(items)
	if key == _intent_key:
		return
	_intent_key = key
	for c in intent_row.get_children():
		intent_row.remove_child(c)
		c.queue_free()
	for it in items:
		var icon := IntentIcon.new()
		icon.setup(it[0], it[1], build_detail_panel, _intent_size())
		intent_row.add_child(icon)


func _intent_size() -> float:
	return IntentIcon.SIZE


# ============================================================
# PANEL DETAIL (hover)
# ============================================================
func _make_custom_tooltip(_for_text: String) -> Object:
	return build_detail_panel()


func build_detail_panel() -> Control:
	var panel := PanelContainer.new()
	# latar kertas berasal dari tema tooltip global (PaperUI), panel ini transparan
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)
	if enemy == null:
		return panel

	_line(box, "%s  (%s)" % [enemy.display_name, EnemyData.category_label(enemy.category())], 28, Color(1.0, 0.9, 0.6))
	var hp_line := "HP %d / %d" % [enemy.hp, enemy.max_hp]
	if enemy.block > 0:
		hp_line += "    Shield %d" % enemy.block
	_line(box, hp_line, 24, Color.WHITE)
	if enemy.data.description != "":
		_line(box, enemy.data.description, 22, Color(0.8, 0.8, 0.85), true)
	if not enemy.parts.is_empty():
		var alive := enemy.alive_parts().size()
		var txt := "Alat tersisa: %d / %d" % [alive, enemy.parts.size()]
		if alive > 0:
			txt += "  (damage ke %s -%d%%)" % [enemy.display_name, roundi((1.0 - enemy.damage_taken_while_parts()) * 100.0)]
		_line(box, txt, 22, Color(0.6, 0.9, 0.9))

	var st := StatusManager.tooltip(enemy.status)
	if st != "":
		_line(box, "Status:", 24, Color(1.0, 0.9, 0.6))
		_line(box, st, 21, Color(0.9, 0.9, 0.9), true)

	_line(box, "Aksi berikutnya:", 24, Color(1.0, 0.9, 0.6))
	if enemy.stack("painted") > 0:
		_line(box, "- Painted: giliran dilewati", 23, Color.WHITE)
	elif enemy.planned.is_empty():
		_line(box, "- (tidak ada)", 23, Color(0.75, 0.75, 0.75))
	for a in enemy.planned:
		_line(box, "- %s: %s" % [a.display_name, EnemyAI.intent_text(enemy, a)], 23, Color.WHITE)
	return panel


func _line(box: VBoxContainer, text: String, font_size: int, color: Color, wrap := false) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", PaperUI.ink(color))
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(440, 0)
	box.add_child(l)


# ============================================================
# BAGIAN BOSS
# ============================================================
## Kotak info tiap bagian ditaruh di kiri / kanan gambarnya; yang sesisi tidak boleh bertumpuk.
func _layout_parts() -> void:
	if not is_inside_tree() or visual == null:
		return
	await get_tree().process_frame
	for side in [-1, 1]:
		var list: Array = []
		for pv in part_views:
			if is_instance_valid(pv) and pv.enemy.data.part_info_side == side:
				list.append(pv)
		list.sort_custom(func(a, b): return a.part_rect().get_center().y < b.part_rect().get_center().y)
		var min_y := -INF
		for pv in list:
			var r: Rect2 = pv.part_rect()
			var sz: Vector2 = pv.get_combined_minimum_size()
			# kotak menempel di sisi luar alat, sejajar tengah alat
			var x := r.position.x - sz.x - 24.0 if side < 0 else r.end.x + 24.0
			x = clampf(x, -PART_INFO_WIDTH - 60.0, visual.size.x + 60.0 - sz.x + PART_INFO_WIDTH)
			var y := maxf(r.get_center().y - sz.y / 2.0, min_y)
			pv.position = Vector2(x, y)
			pv.size = sz
			min_y = y + sz.y + 8.0
			# garis penghubung: dari sisi kotak (dekat bar) ke tepi alat
			if pv.leader != null:
				var bar_y: float = y + sz.y * 0.45
				var a := Vector2(x + sz.x + 2.0 if side < 0 else x - 2.0, bar_y)
				var b := Vector2(r.position.x + r.size.x * 0.25 if side < 0 else r.end.x - r.size.x * 0.25, clampf(bar_y, r.position.y + 10.0, r.end.y - 10.0))
				pv.leader.points = PackedVector2Array([a, b])


func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit(enemy)
