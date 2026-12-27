class_name VNOverlay
extends CanvasLayer
## Dialog gaya visual novel di atas scene apa pun (map, battle, ruangan, cutscene).
##   await VNOverlay.play(self, "intro_wake")              # naskah data/story/intro_wake.tres
##   await VNOverlay.play(self, script, {"dim": 0.0, "background": tex})
## Klik / Spasi / Enter: tampilkan kalimat penuh, lalu lanjut. Tombol "Lewati" melewati semua.
##
## MODE PANDUAN (tutorial): baris "@focus <kunci>" di naskah menyorot sesuatu di layar.
##   Layar lain digelapkan, bagian itu diberi bingkai, kamera di-zoom sedikit, dan kalimat
##   berikutnya muncul di bar melayang dengan potret pembicara. "@focus" kosong = kembali ke VN biasa.
##   Kunci diterjemahkan oleh opts["focus"] (Callable kunci -> Rect2 layar). Kunci "drag" =
##   demo kartu digeser ke musuh. opts["zoom_target"] = Control yang di-zoom (scene battle).

signal finished

const TEXT_SPEED := 48.0          # huruf per detik
const BLIP_EVERY := 3             # bunyi ketik tiap n huruf
const BOX_COLOR := Color(0.97, 0.96, 0.92, 0.97)
const INK := Color(0.12, 0.12, 0.18)
const INACTIVE := Color(0.5, 0.5, 0.56, 1.0)
const FOCUS_ZOOM := 1.07
const FOCUS_PAD := 14.0
const DIR := "res://assets/textures/story/"

## Potret: layer (path relatif DIR, %s = ekspresi), slot layar, potongan setengah badan (px gambar
## sumber), dan kotak kepala untuk bar panduan. Semua gambar sumber 1200x1600 kecuali Voura.
const SPEAKERS := {
	"nira": {"name": "Nira", "color": Color(0.35, 0.3, 0.6), "slot": "left", "default": "neutral",
		"crop": Rect2(150, 30, 840, 798), "head": Rect2(430, 70, 500, 500)},
	"morren": {"name": "Morren", "color": Color(0.85, 0.42, 0.1), "slot": "right", "default": "neutral",
		"crop": Rect2(240, 30, 840, 798), "head": Rect2(440, 50, 430, 430)},
	"shopkeeper": {"name": "Tuan Folio", "color": Color(0.22, 0.22, 0.26), "slot": "center", "default": "neutral",
		"crop": Rect2(404, 130, 452, 430), "head": Rect2(515, 150, 230, 230)},
	"voura": {"name": "Voura", "color": Color(0.45, 0.12, 0.2), "slot": "vbig", "default": "",
		"crop": Rect2(0, 0, 1100, 1100), "head": Rect2(380, 20, 380, 380)},
	"narrator": {"name": "", "color": INK, "slot": "", "default": ""},
}
## Posisi & ukuran slot di layar 1920x1080
const SLOTS := {
	"left": Rect2(30, 20, 800, 760),
	"right": Rect2(1090, 20, 800, 760),
	"center": Rect2(560, 40, 800, 760),
	# Mode Voura (naskah yang ada Voura-nya), sama seperti posisi di battle: Nira kiri, Morren agak
	# kecil di belakang Nira, Voura besar di kanan & terpotong tepi kanan layar.
	"vbig": Rect2(930, -60, 1240, 1240),
	"vright": Rect2(880, 20, 800, 760),
	"vfar": Rect2(650, 150, 660, 628),
}
## Ekspresi Morren -> [wajah, tangan]
const MORREN_POSE := {
	"neutral": ["normal", "wave"], "happy": ["normal", "wave"], "point": ["normal", "wave"],
	"surprised": ["normal", "wave"], "worried": ["think", "think"], "think": ["think", "think"],
}
const EMOTE_EXPR := ["surprised"]           # ekspresi yang memunculkan tanda "!"

var _root: Control
var _dim: ColorRect
var _box: Panel
var _name_tag: Panel
var _name_label: Label
var _text: Label
var _next_mark: Label
var _skip: Button
var _skip_tut: Button
var _g_skip: Button
var _g_skip_tut: Button
var _slots := {}               # nama slot -> Control (wadah potret)
var _slot_speaker := {}        # nama slot -> speaker yang sedang tampil
var _last_speaker := ""
var _typing := false
var _advance := false
var _skipping := false
var _char_t := 0.0
var _active_text: Label
var _last_blip := 0
var _opts := {}
var _voura_mode := false

# --- mode panduan ---
var _focus_key := ""
var _spot: ColorRect
var _spot_mat: ShaderMaterial
var _outline: Panel
var _outline2: Panel
var _guide: Panel
var _guide_face: Panel
var _guide_name: Label
var _guide_text: Label
var _guide_next: Label
var _pointer: Polygon2D
var _demo: Control
var _demo_tween: Tween
var _zoomed: Control
var _cur_r1 := Rect2()
var _cur_r2 := Rect2()
var _guide_target := Rect2()

const SPOT_SHADER := "shader_type canvas_item;
uniform vec4 r1 = vec4(0.0);
uniform vec4 r2 = vec4(0.0);
uniform vec2 screen = vec2(1920.0, 1080.0);
uniform float dim = 0.62;
uniform float feather = 16.0;
uniform float radius = 18.0;
float sd(vec2 p, vec4 r) {
	vec2 h = r.zw * 0.5;
	vec2 q = abs(p - (r.xy + h)) - h + radius;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
}
void fragment() {
	vec2 p = UV * screen;
	float d = 1e5;
	if (r1.z > 0.0) d = sd(p, r1);
	if (r2.z > 0.0) d = min(d, sd(p, r2));
	COLOR = vec4(0.02, 0.02, 0.06, smoothstep(0.0, feather, d) * dim);
}"


static func play(host: Node, script_or_id, opts := {}) -> void:
	var src: DialogueScript = script_or_id if script_or_id is DialogueScript else DialogueScript.by_id(str(script_or_id))
	if src == null or host == null or not host.is_inside_tree():
		return
	var vn := VNOverlay.new()
	host.add_child(vn)
	vn._build(opts)
	await vn._run(src.parse())
	vn.queue_free()


# ============================================================
# MEMBANGUN TAMPILAN
# ============================================================
func _build(opts: Dictionary) -> void:
	_opts = opts
	layer = int(opts.get("layer", 60))
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.gui_input.connect(_on_root_input)
	add_child(_root)
	var font: Font = load(BattleConfig.GAME_FONT)
	if font != null:
		var t := Theme.new()
		t.default_font = font
		_root.theme = t
	var bg_tex: Texture2D = opts.get("background", null)
	if bg_tex != null:
		var bg := TextureRect.new()
		bg.texture = bg_tex
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(bg)
	_dim = ColorRect.new()
	_dim.color = Color(0, 0, 0, float(opts.get("dim", 0.45)))
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_dim)

	# slot potret: tengah paling belakang, lalu kiri & kanan
	for s in ["vbig", "center", "vfar", "left", "right", "vright"]:
		var c := Control.new()
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.clip_contents = true
		var r: Rect2 = SLOTS[s]
		c.position = r.position
		c.size = r.size
		c.visible = false
		_root.add_child(c)
		_slots[s] = c

	_box = Panel.new()
	_box.position = Vector2(110, 770)
	_box.size = Vector2(1700, 270)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_theme_stylebox_override("panel", _paper(BOX_COLOR, 18))
	_root.add_child(_box)
	_name_tag = Panel.new()
	_name_tag.position = Vector2(150, 728)
	_name_tag.size = Vector2(300, 60)
	_name_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_name_tag)
	_name_label = _label(34, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_name_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_name_tag.add_child(_name_label)
	_text = _label(42, INK, HORIZONTAL_ALIGNMENT_LEFT)
	_text.position = Vector2(150, 805)
	_text.size = Vector2(1620, 200)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_root.add_child(_text)
	_next_mark = _label(30, INK, HORIZONTAL_ALIGNMENT_RIGHT)
	_next_mark.text = "v"
	_next_mark.position = Vector2(1720, 990)
	_next_mark.size = Vector2(60, 40)
	_root.add_child(_next_mark)
	_active_text = _text

	_build_guide()

	# tombol Lewati (percakapan ini) & Lewati Tutorial (semua penjelasan tutorial) di dalam kotak dialog
	var tut := bool(opts.get("tutorial", false))
	_skip = _skip_button("Lewati >>", Vector2(1660, 980), Vector2(136, 46), false)
	_root.add_child(_skip)
	_skip_tut = _skip_button("Lewati Tutorial", Vector2(1430, 980), Vector2(220, 46), true)
	_skip_tut.visible = tut
	_root.add_child(_skip_tut)
	_next_mark.position.x = 1360.0 if tut else 1590.0
	_g_skip = _skip_button("Lewati", Vector2.ZERO, Vector2(112, 40), false, 18)
	_guide.add_child(_g_skip)
	_g_skip_tut = _skip_button("Lewati Tutorial", Vector2.ZERO, Vector2(176, 40), true, 18)
	_g_skip_tut.visible = tut
	_guide.add_child(_g_skip_tut)


## Lapisan mode panduan: sorotan (shader), bingkai, bar melayang, panah, demo drag.
func _build_guide() -> void:
	_spot = ColorRect.new()
	_spot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_spot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = SPOT_SHADER
	_spot_mat = ShaderMaterial.new()
	_spot_mat.shader = sh
	_spot.material = _spot_mat
	_spot.visible = false
	_root.add_child(_spot)

	_outline = _make_outline()
	_outline2 = _make_outline()

	_demo = Control.new()
	_demo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_demo.visible = false
	_root.add_child(_demo)

	_pointer = Polygon2D.new()
	_pointer.color = BOX_COLOR
	_pointer.visible = false
	_root.add_child(_pointer)

	_guide = Panel.new()
	_guide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_guide.size = Vector2(880, 200)
	_guide.add_theme_stylebox_override("panel", _paper(BOX_COLOR, 22))
	_guide.visible = false
	_root.add_child(_guide)
	_guide_face = Panel.new()
	_guide_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_guide_face.position = Vector2(18, 18)
	_guide_face.size = Vector2(144, 144)
	_guide_face.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	_guide.add_child(_guide_face)
	_guide_name = _label(28, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	_guide_name.position = Vector2(184, 12)
	_guide_name.size = Vector2(400, 40)
	_guide.add_child(_guide_name)
	_guide_text = _label(30, INK, HORIZONTAL_ALIGNMENT_LEFT)
	_guide_text.position = Vector2(184, 54)
	_guide_text.size = Vector2(670, 116)
	_guide_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_guide_text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_guide.add_child(_guide_text)
	_guide_next = _label(26, INK, HORIZONTAL_ALIGNMENT_RIGHT)
	_guide_next.text = "v"
	_guide_next.position = Vector2(790, 140)
	_guide_next.size = Vector2(50, 34)
	_guide.add_child(_guide_next)


## Bingkai kuning berdenyut di sekeliling bagian yang disorot (tanpa isi, supaya warna asli terlihat).
func _make_outline() -> Panel:
	var o := Panel.new()
	o.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ob := StyleBoxFlat.new()
	ob.draw_center = false
	ob.set_border_width_all(5)
	ob.border_color = Color(1.0, 0.82, 0.3)
	ob.set_corner_radius_all(18)
	o.add_theme_stylebox_override("panel", ob)
	o.visible = false
	_root.add_child(o)
	var pulse := o.create_tween().set_loops()
	pulse.tween_property(o, "modulate:a", 0.45, 0.55).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(o, "modulate:a", 1.0, 0.55).set_trans(Tween.TRANS_SINE)
	return o


func _skip_button(text: String, pos: Vector2, sz: Vector2, all_tutorial: bool, font_size := 20) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.position = pos
	b.size = sz
	PaperUI.style_button(b, font_size, all_tutorial)
	b.pressed.connect(func():
		if all_tutorial:
			TutorialDirector.skip_tutorial = true   # sisa penjelasan tutorial tidak diputar lagi
		_skipping = true
		_advance = true)
	return b


static func _paper(color: Color, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_border_width_all(4)
	sb.border_color = Color(0.1, 0.1, 0.14)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 10
	return sb


func _label(font_size: int, color: Color, align: int) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


# ============================================================
# INPUT & KETIKAN
# ============================================================
func _on_root_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_advance = true
	elif event is InputEventScreenTouch and event.pressed:
		_advance = true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") or (event is InputEventKey and event.pressed and not event.echo \
			and event.keycode == KEY_SPACE):
		_advance = true
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	var mark := _guide_next if _focus_key != "" else _next_mark
	if mark != null:
		mark.visible = not _typing and fmod(Time.get_ticks_msec() / 450.0, 2.0) < 1.3
	if _typing:
		_char_t += delta * TEXT_SPEED
		var n := int(_char_t)
		_active_text.visible_characters = n
		if n - _last_blip >= BLIP_EVERY:
			_last_blip = n
			var ch := _active_text.text.substr(n - 1, 1) if n > 0 else " "
			if ch != " ":
				GameAudio.sfx("vn_blip", -14.0)
		if _active_text.visible_characters >= _active_text.get_total_character_count():
			_active_text.visible_characters = -1
			_typing = false


func _run(entries: Array) -> void:
	for e in entries:
		if str(e.get("speaker", "")) == "voura":
			_voura_mode = true
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.2)
	for e in entries:
		if _skipping:
			break
		match str(e["kind"]):
			"line":
				await _show_line(e)
			"wait":
				await get_tree().create_timer(float(e["value"])).timeout
			"shake":
				_shake(float(e["value"]) if str(e["value"]) != "" else 18.0)
			"sfx":
				GameAudio.sfx(str(e["value"]))
			"focus":
				await _unzoom_now()
				_set_focus(str(e["value"]).strip_edges())
	_set_focus("")
	var t := create_tween()
	t.tween_property(_root, "modulate:a", 0.0, 0.18)
	await t.finished
	finished.emit()


func _show_line(e: Dictionary) -> void:
	var sp: String = str(e["speaker"])
	var info: Dictionary = SPEAKERS.get(sp, SPEAKERS["narrator"])
	var expr := str(e["expr"]) if str(e["expr"]) != "" else str(info["default"])
	var nm := "???" if expr == "unknown" else str(info["name"])
	if _focus_key != "":
		_guide_line(sp, expr, nm, info)
	else:
		_set_portrait(sp, expr)
		_name_tag.visible = nm != ""
		_name_label.text = nm
		_name_tag.add_theme_stylebox_override("panel", _paper(info["color"], 12))
		_text.add_theme_color_override("font_color", INK if sp != "narrator" else Color(0.25, 0.25, 0.32))
	_active_text = _guide_text if _focus_key != "" else _text
	_active_text.text = str(e["text"])
	if _focus_key != "":
		_fit_guide()
	_active_text.visible_characters = 0
	_char_t = 0.0
	_last_blip = 0
	_typing = true
	_advance = false
	_last_speaker = sp
	while not _skipping:
		await get_tree().process_frame
		if _advance:
			_advance = false
			if _typing:
				_typing = false
				_active_text.visible_characters = -1
			else:
				GameAudio.sfx("vn_next", -6.0)
				break


# ============================================================
# POTRET (setengah badan, berlapis)
# ============================================================
func _layers(sp: String, expr: String) -> Array:
	match sp:
		"nira":
			var face := DIR + "nira/face_%s.png" % (expr if expr != "" else "neutral")
			if not ResourceLoader.exists(face):
				face = DIR + "nira/face_neutral.png"
			return [DIR + "nira/nira_base.png", face]
		"morren":
			var pose: Array = MORREN_POSE.get(expr, MORREN_POSE["neutral"])
			return [DIR + "morren/base.png", DIR + "morren/face_%s.png" % pose[0], DIR + "morren/hand_%s.png" % pose[1]]
		"shopkeeper":
			return [DIR + "shopkeeper/shopkeeper.png"]
		"voura":
			return [DIR + "voura/voura_vn.png"]
	return []


## Isi wadah (Control ber-clip) dengan layer potret, dipotong ke `crop` (px sumber).
func _fill(holder: Control, sp: String, expr: String, crop: Rect2, flip := false) -> void:
	var paths := _layers(sp, expr)
	var canvas: Control = holder.get_child(0) if holder.get_child_count() > 0 else null
	if canvas == null:
		canvas = Control.new()
		canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(canvas)
	var first: Texture2D = GameAssets.get_texture(paths[0]) if not paths.is_empty() else null
	var src_size := first.get_size() if first != null else Vector2(1200, 1600)
	var k := holder.size.x / crop.size.x
	if flip:
		crop.position.x = src_size.x - crop.position.x - crop.size.x   # potongan ikut dicerminkan
	canvas.position = -crop.position * k
	canvas.size = src_size * k
	while canvas.get_child_count() < paths.size():
		var r := TextureRect.new()
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_SCALE
		canvas.add_child(r)
	for i in canvas.get_child_count():
		var r := canvas.get_child(i) as TextureRect
		r.visible = i < paths.size()
		r.size = canvas.size
		r.flip_h = flip
		if i < paths.size():
			r.texture = GameAssets.get_texture(paths[i])


func _slot_for(sp: String) -> String:
	if _voura_mode and sp == "morren":
		return "vfar"
	return str((SPEAKERS.get(sp, {}) as Dictionary).get("slot", ""))


## Potret yang dicerminkan (saat ini tidak ada; disiapkan bila nanti perlu)
func _flipped(_sp: String) -> bool:
	return false


## Pembicara aktif terang & sedikit melompat, yang lain redup. Kanan bergantian Morren / Voura.
func _set_portrait(sp: String, expr: String) -> void:
	var slot := _slot_for(sp)
	if slot != "":
		var holder: Control = _slots[slot]
		var entering: bool = not holder.visible or _slot_speaker.get(slot, "") != sp
		_slot_speaker[slot] = sp
		_fill(holder, sp, expr, (SPEAKERS[sp] as Dictionary)["crop"], _flipped(sp))
		if entering:
			_enter(holder, slot)
		elif sp != _last_speaker:
			_hop(holder)
		if EMOTE_EXPR.has(expr):
			_emote(holder, sp)
	for s in _slots:
		_highlight(_slots[s], s == slot)


func _enter(holder: Control, slot: String) -> void:
	var home: Vector2 = (SLOTS[slot] as Rect2).position
	holder.visible = true
	holder.modulate = Color(1, 1, 1, 0)
	var dx := -70.0 if slot in ["left", "vfar"] else 70.0
	holder.position = home + Vector2(dx, 0)
	var t := holder.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(holder, "position", home, 0.28)
	t.tween_property(holder, "modulate:a", 1.0, 0.22)
	GameAudio.sfx("vn_enter", -6.0)


## Lompatan kecil saat giliran bicara (gaya Blue Archive)
func _hop(holder: Control, height := 16.0) -> void:
	var slot := ""
	for s in _slots:
		if _slots[s] == holder:
			slot = s
	var home: Vector2 = (SLOTS[slot] as Rect2).position if slot != "" else holder.position
	var t := holder.create_tween()
	t.tween_property(holder, "position:y", home.y - height, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(holder, "position:y", home.y, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _emote(holder: Control, sp: String) -> void:
	_hop(holder, 30.0)
	GameAudio.sfx("vn_emote", -3.0)
	var info: Dictionary = SPEAKERS[sp]
	var crop: Rect2 = info["crop"]
	var head: Rect2 = info["head"]
	var k := holder.size.x / crop.size.x
	if _flipped(sp):
		crop.position.x = 1200.0 - crop.position.x - crop.size.x
		head.position.x = 1200.0 - head.position.x - head.size.x
	var pos := holder.position + (head.position - crop.position) * k + Vector2(head.size.x * k * 0.92, 0)
	var l := _label(84, Color(0.95, 0.25, 0.2), HORIZONTAL_ALIGNMENT_CENTER)
	l.text = "!"
	l.add_theme_color_override("font_outline_color", Color.WHITE)
	l.add_theme_constant_override("outline_size", 14)
	l.size = Vector2(80, 100)
	l.position = pos.clamp(Vector2(10, 10), Vector2(1830, 900))
	l.pivot_offset = l.size / 2.0
	l.scale = Vector2(0.2, 0.2)
	_root.add_child(l)
	_root.move_child(l, _box.get_index())
	var t := l.create_tween()
	t.tween_property(l, "scale", Vector2(1.2, 1.2), 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(l, "scale", Vector2.ONE, 0.08)
	t.tween_interval(0.55)
	t.tween_property(l, "modulate:a", 0.0, 0.2)
	t.tween_callback(l.queue_free)


func _highlight(c: Control, active: bool) -> void:
	if not c.visible:
		return
	var t := c.create_tween()
	t.tween_property(c, "modulate", Color.WHITE if active else INACTIVE, 0.15)


func _shake(strength: float) -> void:
	var t := _root.create_tween()
	for i in 8:
		t.tween_property(_root, "position", Vector2(randf_range(-1, 1), randf_range(-1, 1)) * strength * (1.0 - i / 8.0), 0.04)
	t.tween_property(_root, "position", Vector2.ZERO, 0.04)
	GameAudio.sfx("hit")


# ============================================================
# MODE PANDUAN (@focus)
# ============================================================
func _resolve(key: String) -> Rect2:
	var cb: Callable = _opts.get("focus", Callable())
	if not cb.is_valid():
		return Rect2()
	var r = cb.call(key)
	if not (r is Rect2):
		return Rect2()
	# kalau scene masih ter-zoom, kembalikan ke koordinat tanpa zoom
	if _zoomed != null and is_instance_valid(_zoomed) and not _zoomed.scale.is_equal_approx(Vector2.ONE):
		var inv := _zoomed.get_global_transform().affine_inverse()
		return Rect2(inv * (r as Rect2).position + _zoomed.position, (r as Rect2).size / _zoomed.scale.x)
	return r


func _set_focus(key: String) -> void:
	var r1 := Rect2()
	var r2 := Rect2()
	if key == "drag":
		r1 = _resolve("card")
		r2 = _resolve("enemy")
	elif key != "":
		r1 = _resolve(key)
	if key != "" and r1.size == Vector2.ZERO:
		key = ""   # tidak ketemu di layar: kalimat tetap muncul, tanpa sorotan
	var was := _focus_key
	_focus_key = key
	_stop_demo()
	if key == "":
		_unzoom()
		_spot.visible = false
		_outline.visible = false
		_outline2.visible = false
		_guide.visible = false
		_pointer.visible = false
		_dim.visible = true
		_box.visible = true
		_text.visible = true
		_skip.visible = true
		_skip_tut.visible = bool(_opts.get("tutorial", false))
		for s in _slots:
			_slots[s].visible = _slot_speaker.has(s)
		_name_tag.visible = false
		_text.text = ""
		return
	# masuk mode panduan: sembunyikan kotak VN besar
	_dim.visible = false
	_box.visible = false
	_name_tag.visible = false
	_text.visible = false
	_next_mark.visible = false
	for s in _slots:
		_slots[s].visible = false
	_skip.visible = false
	_skip_tut.visible = false
	if r2.size == Vector2.ZERO:
		_zoom_to(r1)
		r1 = Rect2(r1.get_center() - r1.size * FOCUS_ZOOM / 2.0, r1.size * FOCUS_ZOOM)
	else:
		_unzoom()
	r1 = r1.grow(FOCUS_PAD)
	if r2.size != Vector2.ZERO:
		r2 = r2.grow(FOCUS_PAD)
	_spot_mat.set_shader_parameter("screen", _root.size if _root.size.x > 0 else Vector2(1920, 1080))
	var from1 := _cur_r1 if was != "" else Rect2(Vector2.ZERO, Vector2(1920, 1080)).grow(200)
	_spot.visible = true
	var step := func(v: float) -> void:
		var a := Rect2(from1.position.lerp(r1.position, v), from1.size.lerp(r1.size, v))
		_spot_mat.set_shader_parameter("r1", Vector4(a.position.x, a.position.y, a.size.x, a.size.y))
		_outline.position = a.position
		_outline.size = a.size
	var t := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_method(step, 0.0, 1.0, 0.35)
	_spot_mat.set_shader_parameter("r2", Vector4(r2.position.x, r2.position.y, r2.size.x, r2.size.y))
	_cur_r1 = r1
	_cur_r2 = r2
	_outline.visible = true
	_outline2.visible = r2.size != Vector2.ZERO
	_outline2.position = r2.position
	_outline2.size = r2.size
	GameAudio.sfx("chime", -6.0)
	_place_guide(r1 if r2.size == Vector2.ZERO else r1.merge(r2))
	if key == "drag":
		_start_demo(r1.get_center(), r2.get_center())


func _zoom_to(r: Rect2) -> void:
	var target: Control = _opts.get("zoom_target", null)
	if target == null or not is_instance_valid(target):
		return
	_zoomed = target
	target.pivot_offset = r.get_center() - target.global_position
	target.create_tween().tween_property(target, "scale", Vector2.ONE * FOCUS_ZOOM, 0.35) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Kembalikan zoom dulu (cepat) sebelum mencari posisi sorotan berikutnya, supaya posisinya akurat.
func _unzoom_now() -> void:
	if _zoomed == null or not is_instance_valid(_zoomed) or _zoomed.scale.is_equal_approx(Vector2.ONE):
		return
	var t := _zoomed.create_tween()
	t.tween_property(_zoomed, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_CUBIC)
	await t.finished
	_zoomed.scale = Vector2.ONE


func _unzoom() -> void:
	if _zoomed != null and is_instance_valid(_zoomed):
		var z := _zoomed
		z.create_tween().tween_property(z, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_CUBIC)
	_zoomed = null


## Bar melayang di dekat bagian yang disorot (atas kalau bagian itu di bawah layar, dan sebaliknya).
func _place_guide(r: Rect2) -> void:
	_guide_target = r
	_guide.size.y = 200.0
	_layout_guide()
	_guide.visible = true
	_guide.modulate.a = 0.0
	_guide.scale = Vector2(0.94, 0.94)
	var t := _guide.create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(_guide, "modulate:a", 1.0, 0.2)
	t.tween_property(_guide, "scale", Vector2.ONE, 0.25)


func _layout_guide() -> void:
	var r := _guide_target
	var sz := _guide.size
	_guide.pivot_offset = sz / 2.0
	_guide_next.position = Vector2(sz.x - (360.0 if _g_skip_tut.visible else 186.0), sz.y - 44.0)
	_g_skip.position = Vector2(sz.x - 132.0, sz.y - 54.0)
	_g_skip_tut.position = Vector2(sz.x - 316.0, sz.y - 54.0)
	var below := r.get_center().y < 540.0
	var y := r.end.y + 40.0 if below else r.position.y - sz.y - 40.0
	y = clampf(y, 20.0, 1080.0 - sz.y - 20.0)
	var x := clampf(r.get_center().x - sz.x / 2.0, 30.0, 1920.0 - sz.x - 30.0)
	_guide.position = Vector2(x, y)
	# panah kecil dari bar ke bagian yang disorot (kalau tidak tumpang tindih)
	var tip_x := clampf(r.get_center().x, x + 60.0, x + sz.x - 60.0)
	if below and y > r.end.y:
		_pointer.polygon = PackedVector2Array([Vector2(tip_x - 22, y + 4), Vector2(tip_x + 22, y + 4), Vector2(tip_x, y - 26)])
		_pointer.visible = true
	elif not below and y + sz.y < r.position.y:
		_pointer.polygon = PackedVector2Array([Vector2(tip_x - 22, y + sz.y - 4), Vector2(tip_x + 22, y + sz.y - 4), Vector2(tip_x, y + sz.y + 26)])
		_pointer.visible = true
	else:
		_pointer.visible = false


## Bar panduan memanjang mengikuti jumlah baris teks (tidak terpotong).
func _fit_guide() -> void:
	var lines := maxi(1, _guide_text.get_line_count())
	var text_h := lines * (_guide_text.get_line_height() + 4.0)
	_guide_text.size.y = text_h
	var h := maxf(200.0, 54.0 + text_h + 74.0)   # + baris tombol Lewati di bawah
	if not is_equal_approx(h, _guide.size.y):
		_guide.size.y = h
		_layout_guide()


func _guide_line(sp: String, expr: String, nm: String, info: Dictionary) -> void:
	var fsb := StyleBoxFlat.new()
	fsb.bg_color = Color(1, 1, 1)
	fsb.set_corner_radius_all(72)
	fsb.set_border_width_all(4)
	fsb.border_color = info["color"]
	_guide_face.add_theme_stylebox_override("panel", fsb)
	_guide_face.visible = sp != "narrator"
	if _guide_face.visible:
		var head: Rect2 = info.get("head", Rect2(0, 0, 400, 400))
		_fill(_guide_face, sp, expr, head)
	var x0 := 184.0 if _guide_face.visible else 28.0
	_guide_name.position.x = x0
	_guide_text.position.x = x0
	_guide_text.size.x = 850.0 - x0
	_guide_name.text = nm
	_guide_name.add_theme_color_override("font_color", info["color"])
	if sp != _last_speaker:
		var t := _guide_face.create_tween()
		t.tween_property(_guide_face, "position:y", 6.0, 0.08)
		t.tween_property(_guide_face, "position:y", 18.0, 0.12)


## Demo: kartu bayangan + kursor bergerak dari kartu ke musuh, berulang.
func _start_demo(from: Vector2, to: Vector2) -> void:
	for c in _demo.get_children():
		c.queue_free()
	_demo.visible = true
	var ghost := Panel.new()
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.size = Vector2(120, 170)
	ghost.pivot_offset = ghost.size / 2.0
	var gs := StyleBoxFlat.new()
	gs.bg_color = Color(1, 0.97, 0.88, 0.55)
	gs.set_border_width_all(4)
	gs.border_color = Color(1.0, 0.82, 0.3)
	gs.set_corner_radius_all(12)
	ghost.add_theme_stylebox_override("panel", gs)
	_demo.add_child(ghost)
	var cursor := Node2D.new()
	var arrow := PackedVector2Array([Vector2(0, 0), Vector2(0, 52), Vector2(13, 40), Vector2(23, 62),
		Vector2(32, 58), Vector2(22, 37), Vector2(38, 36)])
	var fill := Polygon2D.new()
	fill.polygon = arrow
	fill.color = Color.WHITE
	cursor.add_child(fill)
	var edge := Line2D.new()
	edge.points = arrow
	edge.closed = true
	edge.width = 4
	edge.default_color = INK
	cursor.add_child(edge)
	cursor.scale = Vector2(1.3, 1.3)
	var line := Line2D.new()
	line.width = 8
	line.default_color = Color(1.0, 0.82, 0.3, 0.85)
	_demo.add_child(line)
	_demo.add_child(cursor)   # kursor paling depan
	var mid := (from + to) / 2.0 + Vector2(0, -160)
	var step := func(v: float) -> void:
		var p := from.lerp(mid, v).lerp(mid.lerp(to, v), v)
		ghost.position = p - ghost.size / 2.0
		ghost.rotation = lerpf(0.0, -0.25, v)
		cursor.position = p + Vector2(-6, 6)
		var pts := PackedVector2Array()
		for i in 13:
			var u := v * i / 12.0
			pts.append(from.lerp(mid, u).lerp(mid.lerp(to, u), u))
		line.points = pts
	_demo_tween = _demo.create_tween().set_loops()
	_demo_tween.tween_method(step, 0.0, 1.0, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_demo_tween.tween_interval(0.45)


func _stop_demo() -> void:
	if _demo_tween != null and _demo_tween.is_valid():
		_demo_tween.kill()
	_demo_tween = null
	if _demo != null:
		_demo.visible = false
		for c in _demo.get_children():
			c.queue_free()


func _exit_tree() -> void:
	if _zoomed != null and is_instance_valid(_zoomed):
		_zoomed.scale = Vector2.ONE   # jaga-jaga: scene tidak tertinggal dalam keadaan zoom
