extends CanvasLayer
## Autoload "GameMenu": tombol Menu di pojok kanan atas (semua layar kecuali main menu & layar akhir run).
## Isi menu (kertas besar): volume musik & efek suara, Simpan Run, Simpan & ke Menu Utama, Selesaikan Run.
## Game di-pause selama menu terbuka.

const PAPER_BIG := "res://assets/textures/ui/menu/paper_big.png"
const PAPER_SMALL := "res://assets/textures/ui/menu/paper_small.png"
const INK := Color(0.12, 0.11, 0.16)
const BUTTON_SIZE := Vector2(110, 46)
## paper_big.png: kertas terlihat di x 38..699 dari lebar 871 -> pusatnya bergeser 7.7% ke kiri
const PAPER_SHIFT := 0.077

var _button: Button
var _root: Control
var _confirm: Control
var _status: Label
var _save_btn: Button
var _save_exit_btn: Button
var _end_btn: Button
var _font: Font


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = load(BattleConfig.GAME_FONT)
	_button = Button.new()
	_button.text = "Menu"
	_button.focus_mode = Control.FOCUS_NONE
	PaperUI.style_button(_button, 22)
	if _font != null:
		_button.add_theme_font_override("font", _font)
	_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_button.offset_left = -BUTTON_SIZE.x - 12.0
	_button.offset_right = -12.0
	_button.offset_top = 10.0
	_button.offset_bottom = 10.0 + BUTTON_SIZE.y
	_button.pressed.connect(open)
	add_child(_button)
	_build()
	_apply_tooltip_theme()
	if DevTools.ENABLED and OS.is_debug_build():
		add_child(DevTools.new())   # kode cheat & preset musuh untuk testing (lihat scripts/dev/dev_tools.gd)


## Tooltip semua layar (hover kartu, pita buku, dll): kertas terang, teks gelap, huruf lebih besar.
## Dipasang di tema default Godot (ThemeDB), jadi berlaku untuk semua tooltip yang tidak membuat panelnya sendiri.
func _apply_tooltip_theme() -> void:
	var th := ThemeDB.get_default_theme()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.98, 0.96, 0.91, 0.98)
	sb.border_color = Color(0.12, 0.11, 0.16)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 10
	sb.content_margin_bottom = 12
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 8
	th.set_stylebox("panel", "TooltipPanel", sb)
	th.set_font_size("font_size", "TooltipLabel", 24)
	th.set_color("font_color", "TooltipLabel", INK)
	th.set_color("font_shadow_color", "TooltipLabel", Color(0, 0, 0, 0))
	if _font != null:
		th.set_font("font", "TooltipLabel", _font)


func _process(_delta: float) -> void:
	var scene := get_tree().current_scene
	var path := scene.scene_file_path if scene != null else ""
	var should_hide := path == "" or path == BattleConfig.MENU_SCENE or path == BattleConfig.RUN_END_SCENE \
		or path == StoryFlow.INTRO_SCENE or path == StoryFlow.ENDING_SCENE or path == StoryFlow.STORY_SCENE
	_button.visible = not should_hide and not _root.visible
	if should_hide and _root.visible:
		close()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _button.visible:
		open()
		get_viewport().set_input_as_handled()


func _label(text: String, size: int, color := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if _font != null:
		l.add_theme_font_override("font", _font)
	return l


func _btn(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(380, 58)
	PaperUI.style_button(b, 26)
	b.pressed.connect(cb)
	return b


func _paper(path: String, size: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(path)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.custom_minimum_size = size
	t.size = size
	t.mouse_filter = Control.MOUSE_FILTER_STOP
	return t


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(dim)

	var paper_size := Vector2(800, 830)
	var paper := _paper(PAPER_BIG, paper_size)
	paper.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	# bagian kertas di gambar condong ke kiri (sisi kanan gambar transparan): geser gambarnya ke kanan
	# supaya kertasnya tepat di tengah layar, isi menu tetap di tengah kertas
	var shift := PAPER_SHIFT * paper_size.x
	paper.offset_left = -paper_size.x / 2.0 + shift
	paper.offset_right = paper_size.x / 2.0 + shift
	paper.offset_top = -paper_size.y / 2.0
	paper.offset_bottom = paper_size.y / 2.0
	_root.add_child(paper)

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 110 - shift
	box.offset_right = -110 - shift
	box.offset_top = 80
	box.offset_bottom = -80
	paper.add_child(box)
	box.add_child(_label("Menu", 52))

	box.add_child(_label("Musik", 26))
	box.add_child(_slider("music"))
	box.add_child(_label("Efek Suara", 26))
	box.add_child(_slider("sfx"))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 10)
	box.add_child(gap)
	for b in [_btn("Lanjutkan", close)]:
		box.add_child(b)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_save_btn = _btn("Simpan Run", _on_save)
	_save_exit_btn = _btn("Simpan & ke Menu Utama", _on_save_exit)
	_end_btn = _btn("Selesaikan Run", _on_end_pressed)
	for b in [_save_btn, _save_exit_btn, _end_btn]:
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(b)
	_status = _label("", 20, Color(0.2, 0.45, 0.25))
	box.add_child(_status)
	_build_confirm()


func _slider(kind: String) -> HSlider:
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.custom_minimum_size = Vector2(420, 36)
	s.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	s.focus_mode = Control.FOCUS_NONE
	var am := get_node_or_null("/root/AudioManager")
	if am != null:
		s.value = am.music_level if kind == "music" else am.sfx_level
	s.value_changed.connect(func(v: float):
		var a := get_node_or_null("/root/AudioManager")
		if a == null:
			return
		if kind == "music":
			a.set_music_level(v)
		else:
			a.set_sfx_level(v)
			a.play_sfx("card")
		a.save_settings())
	return s


func _build_confirm() -> void:
	_confirm = Control.new()
	_confirm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confirm.visible = false
	_root.add_child(_confirm)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confirm.add_child(dim)
	var sz := Vector2(620, 460)
	var paper := _paper(PAPER_SMALL, sz)
	paper.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	var shift := -0.045 * sz.x   # paper_small: kertasnya sedikit condong ke kanan di gambar
	paper.offset_left = -sz.x / 2.0 + shift
	paper.offset_right = sz.x / 2.0 + shift
	paper.offset_top = -sz.y / 2.0
	paper.offset_bottom = sz.y / 2.0
	_confirm.add_child(paper)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 16)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 70 - shift
	box.offset_right = -70 - shift
	box.offset_top = 60
	box.offset_bottom = -60
	paper.add_child(box)
	var t := _label("Selesaikan run sekarang?", 32)
	box.add_child(t)
	var d := _label("Run dianggap kalah. Pure Ink tetap didapat sesuai progres, dan save run dihapus.", 20)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(d)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	box.add_child(row)
	var yes := _btn("Ya, selesaikan", _on_end_confirmed)
	yes.custom_minimum_size = Vector2(220, 56)
	var no := _btn("Batal", func(): _confirm.visible = false)
	no.custom_minimum_size = Vector2(160, 56)
	row.add_child(yes)
	row.add_child(no)


func open() -> void:
	if _root.visible:
		return
	_status.text = ""
	var active := RunState.active
	_save_btn.disabled = not active
	_save_exit_btn.disabled = not active
	_end_btn.disabled = not active
	_confirm.visible = false
	_root.visible = true
	get_tree().paused = true


func close() -> void:
	_root.visible = false
	_confirm.visible = false
	get_tree().paused = false


func _on_save() -> void:
	if RunSave.save_run():
		_status.text = "Run tersimpan. Lanjutkan dari menu utama kapan saja."
	else:
		_status.text = "Gagal menyimpan run."


func _on_save_exit() -> void:
	if RunSave.save_run():
		close()
		GameTransition.go(BattleConfig.MENU_SCENE)
	else:
		_status.text = "Gagal menyimpan run."


func _on_end_pressed() -> void:
	_confirm.visible = true


func _on_end_confirmed() -> void:
	close()
	RunState.end_run(false)
	GameTransition.go(BattleConfig.RUN_END_SCENE)
