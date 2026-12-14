class_name MainMenu
extends Control
## Menu utama sederhana: Start -> pilih fundamental yang ingin dilatih -> mulai run (battle room normal).
## Pola yang dipilih memengaruhi battle: hanya pola itu yang muncul di buku gambar, dan drawing tool
## yang memperkuat pola lain (misal Compass untuk lingkaran) tidak muncul di reward.
## Menu lain (settings, upgrade permanen, deck) dikerjakan di sprint UI.

const SHAPES := [
	{"id": "line", "label": "Garis", "desc": "Goresan lurus. Diperkuat Ruler."},
	{"id": "square", "label": "Kotak", "desc": "Empat sisi lurus. Diperkuat Ruler."},
	{"id": "triangle", "label": "Segitiga", "desc": "Tiga sisi. Diperkuat Triangle Ruler."},
	{"id": "circle", "label": "Lingkaran", "desc": "Lengkungan penuh. Diperkuat Drawing Compass."},
]
const TEXT := Color("#f2eee5")
const MUTED := Color("#b9b4aa")

## Diset sebelum pindah ke scene ini supaya langsung membuka halaman difficulty (tombol "Run Baru").
static var open_on_difficulty := false

var _title_page: Control
var _difficulty_page: Control
var _upgrade_page: Control
var _upgrade_info: Label
var _upgrade_button: Button
var _pure_ink_label: Label
var _shape_checks: Dictionary = {}
var _status_label: Label


func _ready() -> void:
	_build_screen()
	_show_page(open_on_difficulty)
	open_on_difficulty = false


func _build_screen() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var font: Font = load(BattleConfig.GAME_FONT)
	if font != null:
		var t := Theme.new()
		t.default_font = font
		theme = t

	var background := ColorRect.new()
	background.color = Color("#17171d")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var bg_tex := GameAssets.get_texture(GameAssets.BG_TOP)
	if bg_tex != null:
		var bg := TextureRect.new()
		bg.texture = bg_tex
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.modulate = Color(0.35, 0.35, 0.4)
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(bg)

	_title_page = _build_title_page()
	add_child(_title_page)
	_difficulty_page = _build_difficulty_page()
	add_child(_difficulty_page)
	_upgrade_page = _build_upgrade_page()
	add_child(_upgrade_page)
	_upgrade_page.visible = false


func _page() -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var content := VBoxContainer.new()
	content.custom_minimum_size = Vector2(640, 0)
	content.add_theme_constant_override("separation", 18)
	center.add_child(content)
	center.set_meta("content", content)
	return content


func _label(text: String, font_size: int, color := TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


func _button(text: String, height := 56, font_size := 26) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, height)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font_size)
	return b


# ============================================================
# HALAMAN JUDUL
# ============================================================
func _build_title_page() -> Control:
	var content := _page()
	content.add_child(_label("FUNDAVENTURE", 84))
	content.add_child(_label("Learn To Draw From the Depth of Abyss", 26, MUTED))
	content.add_child(Control.new())
	var start := _button("Start")
	start.pressed.connect(func(): _show_page(true))
	content.add_child(start)
	var upgrade := _button("Upgrade (Pure Ink)", 50, 24)
	upgrade.pressed.connect(_show_upgrade)
	content.add_child(upgrade)
	var quit := _button("Keluar", 46, 22)
	quit.pressed.connect(func(): get_tree().quit())
	content.add_child(quit)
	return content.get_parent()


# ============================================================
# HALAMAN DIFFICULTY: pilih fundamental yang ingin dilatih
# ============================================================
func _build_difficulty_page() -> Control:
	var content := _page()
	content.add_child(_label("Pilih fundamental yang ingin dilatih", 40))
	content.add_child(_label("Hanya pola yang dicentang yang muncul saat memainkan kartu. Drawing tool untuk pola lain tidak akan muncul di run ini.", 19, MUTED))

	var options := GridContainer.new()
	options.columns = 2
	options.add_theme_constant_override("h_separation", 24)
	options.add_theme_constant_override("v_separation", 12)
	content.add_child(options)
	for shape in SHAPES:
		var box := VBoxContainer.new()
		box.custom_minimum_size = Vector2(300, 0)
		var check := CheckBox.new()
		check.text = str(shape["label"])
		check.button_pressed = true
		check.focus_mode = Control.FOCUS_NONE
		check.add_theme_font_size_override("font_size", 26)
		check.add_theme_color_override("font_color", TEXT)
		box.add_child(check)
		var desc := Label.new()
		desc.text = str(shape["desc"])
		desc.add_theme_font_size_override("font_size", 16)
		desc.add_theme_color_override("font_color", MUTED)
		box.add_child(desc)
		options.add_child(box)
		_shape_checks[str(shape["id"])] = check

	_status_label = _label("", 18, Color("#e3a36d"))
	content.add_child(_status_label)

	var start := _button("Mulai Run")
	start.pressed.connect(_on_start_pressed)
	content.add_child(start)
	var back := _button("Kembali", 46, 22)
	back.pressed.connect(func(): _show_page(false))
	content.add_child(back)
	return content.get_parent()


func _show_page(difficulty: bool) -> void:
	_title_page.visible = not difficulty
	_difficulty_page.visible = difficulty
	if _upgrade_page != null:
		_upgrade_page.visible = false
	if _status_label != null:
		_status_label.text = ""


# ============================================================
# HALAMAN UPGRADE PERMANEN (Pure Ink)
# ============================================================
func _build_upgrade_page() -> Control:
	MetaProgress.ensure_loaded()
	var content := _page()
	content.add_child(_label("Upgrade Permanen", 48))
	_pure_ink_label = _label("", 28, Color("#b8a0ff"))
	content.add_child(_pure_ink_label)
	content.add_child(_label("Pure Ink didapat dari menjelajah room dan menang battle, tetap tersimpan walau kalah.", 18, MUTED))
	content.add_child(Control.new())
	content.add_child(_label("Max HP", 32))
	_upgrade_info = _label("", 20, TEXT)
	content.add_child(_upgrade_info)
	_upgrade_button = _button("Beli")
	_upgrade_button.pressed.connect(func():
		MetaProgress.buy_max_hp()
		_refresh_upgrade())
	content.add_child(_upgrade_button)
	var back := _button("Kembali", 46, 22)
	back.pressed.connect(func(): _show_page(false))
	content.add_child(back)
	return content.get_parent()


func _show_upgrade() -> void:
	_title_page.visible = false
	_difficulty_page.visible = false
	_upgrade_page.visible = true
	_refresh_upgrade()


func _refresh_upgrade() -> void:
	var mc := MetaProgress.config()
	_pure_ink_label.text = "Pure Ink: %d" % MetaProgress.pure_ink
	var base := RunState.config().player_max_hp
	_upgrade_info.text = "Level %d / %d   -   Max HP awal run: %d (+%d)\n+%d HP per level" % [
		MetaProgress.max_hp_level, mc.max_hp_max_level, base + MetaProgress.bonus_max_hp(),
		MetaProgress.bonus_max_hp(), mc.max_hp_per_level]
	if MetaProgress.max_hp_maxed():
		_upgrade_button.text = "Sudah maksimal"
		_upgrade_button.disabled = true
	else:
		_upgrade_button.text = "Beli level %d  (%d Pure Ink)" % [MetaProgress.max_hp_level + 1, MetaProgress.max_hp_upgrade_cost()]
		_upgrade_button.disabled = not MetaProgress.can_buy_max_hp()


func _on_start_pressed() -> void:
	var selected: Array[String] = []
	for shape in SHAPES:
		var shape_id := str(shape["id"])
		var check: CheckBox = _shape_checks[shape_id]
		if check.button_pressed:
			selected.append(shape_id)
	if selected.is_empty():
		_status_label.text = "Pilih minimal satu pola gambar."
		return
	RunState.start_new_run(selected)   # juga mereset peta (RunStateMap.new_run)
	get_tree().change_scene_to_file(BattleConfig.MAP_SCENE)
