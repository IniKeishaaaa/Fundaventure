class_name DevTools
extends CanvasLayer
## DEV-TOOL untuk testing (hanya di editor / build debug). Dibuat otomatis oleh autoload GameMenu.
##
## Cara pakai (mirip cheat GTA San Andreas): KETIK kodenya kapan saja saat main (tanpa kotak teks),
## huruf besar/kecil sama saja. Tekan F1 untuk membuka panel daftar cheat + pilihan preset musuh.
##
##   HESOYAM    HP penuh + 30 shield + 1000 Ink Droplet
##   BAGUVIX    God mode: Nira tidak bisa kena damage (ketik lagi = mati)
##   INKALL     Ink tidak habis (ketik lagi = mati)
##   PERFECT    Semua gambar dihitung Perfect (ketik lagi = mati)
##   KILLALL    Kalahkan semua musuh di battle ini
##   HPONE      HP Nira jadi 1 (tes nyaris mati)
##   TOOLBOX    Dapat semua drawing tool (sebanyak slot yang muat)
##   CARDPACK   Dapat 3 kartu acak
##   SKIPROOM   Tinggalkan ruangan sekarang, kembali ke peta
##   UNLOCKALL  Story tamat + Arcade terbuka + intro/tutorial dianggap selesai
##   NORMALMODE / HARDMODE / BRUTALMODE / NIGHTMARE   Ganti preset musuh (berlaku mulai battle berikutnya)
##   CHEATSOFF  Matikan semua cheat
##
## Preset musuh: data/dev/presets/*.tres (angkanya bisa diubah di Inspector).

const ENABLED := true
const SETTINGS_PATH := "user://fundaventure_settings.cfg"
const PRESET_DIR := "res://data/dev/presets/"
const PRESETS := ["normal", "hard", "brutal", "nightmare"]
const INK := Color(0.12, 0.11, 0.16)

static var god := false
static var infinite_ink := false
static var always_perfect := false
static var preset_id := "normal"
static var _loaded := false
static var _preset_cache := {}

var _buffer := ""
var _codes := {}
var _toast: Label
var _badge: Label
var _panel: PanelContainer
var _panel_status: Label
var _font: Font


# ============================================================
# STATE (static, aman dipanggil dari mana saja, juga di tes headless)
# ============================================================
static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var cf := ConfigFile.new()
	if cf.load(SETTINGS_PATH) == OK:
		preset_id = str(cf.get_value("dev", "enemy_preset", "normal"))
		god = bool(cf.get_value("dev", "god", false))
		infinite_ink = bool(cf.get_value("dev", "infinite_ink", false))
		always_perfect = bool(cf.get_value("dev", "always_perfect", false))
	if not PRESETS.has(preset_id):
		preset_id = "normal"


static func save_state() -> void:
	var cf := ConfigFile.new()
	cf.load(SETTINGS_PATH)
	cf.set_value("dev", "enemy_preset", preset_id)
	cf.set_value("dev", "god", god)
	cf.set_value("dev", "infinite_ink", infinite_ink)
	cf.set_value("dev", "always_perfect", always_perfect)
	cf.save(SETTINGS_PATH)


static func preset(id := "") -> EnemyPreset:
	ensure_loaded()
	if id == "":
		id = preset_id
	if not _preset_cache.has(id):
		var path := PRESET_DIR + id + ".tres"
		_preset_cache[id] = load(path) if ResourceLoader.exists(path) else null
	return _preset_cache[id]


## Dipanggil battle saat musuh dibuat. Tutorial tidak terpengaruh.
static func apply_enemy_preset(list: Array) -> void:
	if not (ENABLED and OS.is_debug_build()) or TutorialDirector.active():
		return
	var p := preset()
	if p != null and not p.is_default():
		p.apply(list)


static func is_god() -> bool:
	ensure_loaded()
	return ENABLED and god and OS.is_debug_build()


static func is_infinite_ink() -> bool:
	ensure_loaded()
	return ENABLED and infinite_ink and OS.is_debug_build()


static func is_perfect() -> bool:
	ensure_loaded()
	return ENABLED and always_perfect and OS.is_debug_build()


# ============================================================
# NODE: input kode, toast, panel F1
# ============================================================
func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	ensure_loaded()
	_font = load(BattleConfig.GAME_FONT)
	_codes = {
		"HESOYAM": ["HP penuh + shield + 1000 Ink Droplet", _c_hesoyam],
		"BAGUVIX": ["God mode", _c_god],
		"INKALL": ["Ink tidak habis", _c_ink],
		"PERFECT": ["Gambar selalu Perfect", _c_perfect],
		"KILLALL": ["Kalahkan semua musuh", _c_killall],
		"HPONE": ["HP Nira jadi 1", _c_hpone],
		"TOOLBOX": ["Semua drawing tool", _c_toolbox],
		"CARDPACK": ["3 kartu acak", _c_cardpack],
		"SKIPROOM": ["Kembali ke peta", _c_skiproom],
		"UNLOCKALL": ["Story tamat + Arcade terbuka", _c_unlock],
		"NORMALMODE": ["Preset musuh: Normal", _c_preset.bind("normal")],
		"HARDMODE": ["Preset musuh: Hard", _c_preset.bind("hard")],
		"BRUTALMODE": ["Preset musuh: Brutal", _c_preset.bind("brutal")],
		"NIGHTMARE": ["Preset musuh: Nightmare", _c_preset.bind("nightmare")],
		"CHEATSOFF": ["Matikan semua cheat", _c_off],
	}
	_toast = _label(34, Color(1.0, 0.92, 0.55))
	_toast.add_theme_color_override("font_outline_color", Color.BLACK)
	_toast.add_theme_constant_override("outline_size", 10)
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.offset_top = 90
	_toast.offset_left = -600
	_toast.offset_right = 600
	_toast.offset_bottom = 150
	_toast.modulate.a = 0.0
	add_child(_toast)
	_badge = _label(18, Color(1.0, 0.85, 0.4))
	_badge.add_theme_color_override("font_outline_color", Color.BLACK)
	_badge.add_theme_constant_override("outline_size", 6)
	_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_badge.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_badge.offset_left = 12
	_badge.offset_top = -34
	_badge.offset_right = 900
	_badge.offset_bottom = -8
	add_child(_badge)
	_build_panel()
	_update_badge()


func _label(sz: int, color: Color) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", color)
	if _font != null:
		l.add_theme_font_override("font", _font)
	return l


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var k := event as InputEventKey
	if k.keycode == KEY_F1:
		_panel.visible = not _panel.visible
		_refresh_panel()
		get_viewport().set_input_as_handled()
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return   # sedang mengetik nama profil dll.
	if k.unicode < 32:
		return
	var ch := char(k.unicode).to_upper()
	if not ((ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9")):
		return
	_buffer = (_buffer + ch).right(16)
	for code in _codes:
		if _buffer.ends_with(code):
			_buffer = ""
			var msg = (_codes[code][1] as Callable).call()
			_show(str(msg) if msg != null and str(msg) != "" else "CHEAT AKTIF: " + str(_codes[code][0]))
			_update_badge()
			_refresh_panel()
			break


func _show(text: String) -> void:
	_toast.text = text
	_toast.modulate.a = 1.0
	var t := _toast.create_tween()
	t.tween_interval(1.8)
	t.tween_property(_toast, "modulate:a", 0.0, 0.5)
	GameAudio.sfx("chime", -6.0)


func _update_badge() -> void:
	var bits: Array[String] = []
	if preset_id != "normal":
		bits.append("Musuh: " + (preset().display_name if preset() != null else preset_id))
	if god:
		bits.append("God")
	if infinite_ink:
		bits.append("Ink tak habis")
	if always_perfect:
		bits.append("Perfect")
	_badge.text = ("DEV  |  " + "  |  ".join(bits)) if not bits.is_empty() else ""


# ============================================================
# PANEL F1
# ============================================================
func _build_panel() -> void:
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.98, 0.96, 0.91, 0.98)
	sb.border_color = INK
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(22)
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.position = Vector2(560, 80)
	_panel.custom_minimum_size = Vector2(800, 0)
	_panel.visible = false
	add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_panel.add_child(box)
	var title := _label(32, INK)
	title.text = "DEV TOOL  (F1 tutup)"
	box.add_child(title)
	_panel_status = _label(20, Color(0.35, 0.2, 0.1))
	_panel_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_panel_status)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	for id in PRESETS:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.text = preset(id).display_name if preset(id) != null else id
		b.custom_minimum_size = Vector2(170, 48)
		b.add_theme_font_size_override("font_size", 22)
		b.pressed.connect(func():
			_show(str(_c_preset(id)))
			_update_badge()
			_refresh_panel())
		row.add_child(b)
	var toggles := HBoxContainer.new()
	toggles.alignment = BoxContainer.ALIGNMENT_CENTER
	toggles.add_theme_constant_override("separation", 8)
	box.add_child(toggles)
	for pair in [["God", _c_god], ["Ink tak habis", _c_ink], ["Perfect", _c_perfect], ["Kill all", _c_killall], ["HP penuh", _c_hesoyam]]:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.text = pair[0]
		b.custom_minimum_size = Vector2(140, 44)
		b.add_theme_font_size_override("font_size", 20)
		var cb: Callable = pair[1]
		b.pressed.connect(func():
			var m = cb.call()
			_show(str(m) if m != null and str(m) != "" else "CHEAT AKTIF: " + pair[0])
			_update_badge()
			_refresh_panel())
		toggles.add_child(b)
	var list := _label(19, INK)
	list.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var lines: Array[String] = ["Ketik kodenya kapan saja saat main:"]
	for code in _codes:
		lines.append("%s  -  %s" % [code, _codes[code][0]])
	list.text = "\n".join(lines)
	box.add_child(list)


func _refresh_panel() -> void:
	if _panel_status == null:
		return
	var p := preset()
	_panel_status.text = "Preset musuh: %s\n%s\nGod: %s   Ink tak habis: %s   Perfect: %s" % [
		p.display_name if p != null else preset_id, p.description if p != null else "",
		"ON" if god else "off", "ON" if infinite_ink else "off", "ON" if always_perfect else "off"]


# ============================================================
# CHEAT
# ============================================================
func _battle() -> Node:
	var scene := get_tree().current_scene
	if scene == null:
		return null
	if scene.has_method("tutorial_focus"):
		return scene
	var found := scene.find_children("*", "Control", true, false)
	for n in found:
		if n.has_method("tutorial_focus"):
			return n
	return null


func _c_hesoyam() -> String:
	if RunState.active:
		RunState.hp = RunState.max_hp
		if RunState.inventory != null:
			RunState.inventory.add_droplets(1000)
	var bc := _battle()
	if bc != null and bc.player != null:
		bc.player.hp = bc.player.max_hp
		bc.player.block += 30
		bc.ui.update_droplets()
		bc._refresh_all()
	return ""


func _c_god() -> String:
	god = not god
	save_state()
	return "GOD MODE " + ("ON" if god else "OFF")


func _c_ink() -> String:
	infinite_ink = not infinite_ink
	save_state()
	var bc := _battle()
	if infinite_ink and bc != null and bc.player != null:
		bc.player.ink = maxi(bc.player.ink, bc.tools.max_ink())
		bc._refresh_all()
	return "INK TAK HABIS " + ("ON" if infinite_ink else "OFF")


func _c_perfect() -> String:
	always_perfect = not always_perfect
	save_state()
	return "SELALU PERFECT " + ("ON" if always_perfect else "OFF")


func _c_killall() -> String:
	var bc := _battle()
	if bc == null or bc.bm == null or bc.bm.game_over:
		return "Tidak sedang battle"
	var list: Array = bc.bm.alive_enemies().duplicate()
	list.reverse()   # alat dulu, tubuh boss terakhir
	for e in list:
		if e.is_alive():
			e.block = 0
			bc.bm.deal_damage(null, e, e.hp * 4 + 99999, false, true)
	bc.bm.check_end()
	return ""


func _c_hpone() -> String:
	var bc := _battle()
	if bc != null and bc.player != null:
		bc.player.hp = 1
		bc._refresh_all()
	elif RunState.active:
		RunState.hp = 1
	return ""


func _c_toolbox() -> String:
	if not RunState.active or RunState.inventory == null:
		return "Tidak sedang run"
	var n := 0
	for t in DrawingToolDB.all_tools():
		if t.is_evolved or RunState.inventory.has_tool(t.id):
			continue
		if RunState.inventory.free_slots() <= 0:
			break
		RunState.inventory.add_tool(t.id)
		n += 1
	var bc := _battle()
	if bc != null:
		bc._refresh_all()
	return "Dapat %d drawing tool" % n


func _c_cardpack() -> String:
	if not RunState.active or RunState.inventory == null:
		return "Tidak sedang run"
	var all := CardDatabase.all_templates()
	var names: Array[String] = []
	for i in 3:
		var c: CardData = all[randi() % all.size()]
		RunState.inventory.add_card(c)
		names.append(c.display_name)
	return "Dapat kartu: " + ", ".join(names)


func _c_skiproom() -> String:
	var map := RunState.map_state()
	if map != null and map.has_map:
		map.return_to_map()
		return ""
	return "Tidak ada peta"


func _c_unlock() -> String:
	MetaProgress.ensure_loaded()
	MetaProgress.intro_seen = true
	MetaProgress.tutorial_done = true
	MetaProgress.story_cleared = true
	MetaProgress.save()
	return "Story tamat & Arcade terbuka (profil ini)"


func _c_preset(id: String) -> String:
	preset_id = id
	save_state()
	var p := preset()
	return "PRESET MUSUH: %s (mulai battle berikutnya)" % (p.display_name if p != null else id)


func _c_off() -> String:
	god = false
	infinite_ink = false
	always_perfect = false
	save_state()
	return "Semua cheat dimatikan"
