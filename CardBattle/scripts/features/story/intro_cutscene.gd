class_name IntroCutscene
extends Control
## Cutscene intro (diputar sekali saat profil baru pertama kali Start Game).
## Scene 1: kota dari bawah (parallax), Voura muncul, langit menggelap.
## Scene 2: benda-benda jadi bentuk dasar.  Scene 3: orang jatuh & jadi stickman.
## Scene 4: Nira jatuh, berubah sedikit.  Lalu hitam -> Nira bangun (VN) -> tutorial.
## Teks narasi bisa diubah di Inspector (narration_*).

@export_multiline var narration_1 := "Suatu hari, dunia berjalan seperti biasa."
@export_multiline var narration_2 := "Sampai suatu ketika, sesosok entitas tak dikenal datang... membawa petaka bagi dunia."
@export_multiline var narration_3 := "Entitas itu menyeret segalanya ke dalam Abyss. Rumah, jalan, dan benda-benda kehilangan wujudnya, hanya menyisakan bentuk dasar."
@export_multiline var narration_4 := "Manusia pun tak luput. Satu per satu mereka jatuh... dan berubah menjadi stickman."
@export_multiline var narration_5 := "Namun di antara jutaan manusia, masih tersisa satu harapan..."
@export_multiline var narration_6 := "...seorang artist yang kebetulan sedang artblock. Entah kenapa, dia tidak berubah separah yang lain."
## Pengali kecepatan seluruh cutscene (1 = normal, 0.5 = dua kali lebih lama)
@export_range(0.25, 3.0, 0.05) var speed := 1.0

const DIR := "res://assets/textures/story/intro/"
const SIZE := Vector2(1920, 1080)

var _stage: Control
var _caption: Label
var _cap_box: Panel
var _fade: ColorRect
var _skipped := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var font: Font = load(BattleConfig.GAME_FONT)
	if font != null:
		var th := Theme.new()
		th.default_font = font
		theme = th
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(black)
	_stage = Control.new()
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.clip_contents = true
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_cap_box = Panel.new()
	_cap_box.position = Vector2(120, 875)
	_cap_box.size = Vector2(1680, 150)
	_cap_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.5)
	sb.set_corner_radius_all(24)
	_cap_box.add_theme_stylebox_override("panel", sb)
	_cap_box.modulate.a = 0.0
	add_child(_cap_box)
	_caption = Label.new()
	_caption.position = Vector2(160, 870)
	_caption.size = Vector2(1600, 160)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.add_theme_font_size_override("font_size", 44)
	_caption.add_theme_color_override("font_color", Color(0.98, 0.97, 0.94))
	_caption.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_caption.add_theme_constant_override("outline_size", 10)
	_caption.modulate.a = 0.0
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_caption)
	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	var skip := Button.new()
	skip.text = "Lewati >>"
	skip.focus_mode = Control.FOCUS_NONE
	skip.position = Vector2(1680, 980)
	skip.size = Vector2(190, 56)
	skip.add_theme_font_size_override("font_size", 26)
	skip.modulate.a = 0.75
	skip.pressed.connect(_skip)
	add_child(skip)
	GameAudio.music("boss_battle")
	_sfx("drone", -6.0)
	_play()


func _skip() -> void:
	if _skipped:
		return
	_skipped = true
	_stop_ambience(0.3)
	StoryFlow.after_intro()


func _layer(file: String, pos := Vector2.ZERO, scale_k := 1.0) -> TextureRect:
	var r := TextureRect.new()
	r.texture = GameAssets.get_texture(DIR + file)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.size = SIZE
	r.pivot_offset = SIZE / 2.0
	r.position = pos
	r.scale = Vector2.ONE * scale_k
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(r)
	return r


func _clear_stage() -> void:
	for c in _stage.get_children():
		c.queue_free()


func _t(sec: float) -> float:
	return sec / speed


func _wait(sec: float) -> void:
	if not _skipped:
		await get_tree().create_timer(_t(sec)).timeout


func _fade_to(alpha: float, sec: float) -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", alpha, _t(sec))
	await tw.finished


func _say(text: String, hold: float) -> void:
	if _skipped:
		return
	_caption.text = text
	var tw := create_tween()
	tw.tween_property(_caption, "modulate:a", 1.0, _t(0.6))
	tw.parallel().tween_property(_cap_box, "modulate:a", 1.0, _t(0.6))
	tw.tween_interval(_t(hold))
	tw.tween_property(_caption, "modulate:a", 0.0, _t(0.6))
	tw.parallel().tween_property(_cap_box, "modulate:a", 0.0, _t(0.6))
	await tw.finished


## Gerak lambat (parallax): tiap lapisan bergeser dengan jarak berbeda.
func _drift(node: Control, offset: Vector2, sec: float, scale_to := -1.0) -> void:
	var tw := node.create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(node, "position", node.position + offset, _t(sec))
	if scale_to > 0.0:
		tw.tween_property(node, "scale", Vector2.ONE * scale_to, _t(sec))


func _play() -> void:
	await get_tree().process_frame
	# ---------- SCENE 1: kota dari bawah, Voura muncul ----------
	# urutan lapisan: langit -> Voura (menjulang di belakang) -> siluet kota (paling depan)
	var bg := _layer("s1_bg.png", Vector2.ZERO, 1.08)
	var voura := _layer("s1_voura.png", Vector2(0, -320), 1.1)
	voura.modulate.a = 0.0
	var city := _layer("s1_city.png", Vector2(0, 300), 1.12)
	_drift(bg, Vector2(-30, -20), 11.0)
	_drift(city, Vector2(-90, -250), 11.0)          # kota naik dari bawah, bergeser lebih jauh dari langit
	_sfx("whoosh", -6.0)
	await _fade_to(0.0, 1.2)
	await _say(narration_1, 2.6)
	if _skipped: return
	_sfx("rumble")
	_sfx("voura_groan", -2.0)
	_start_ambience()
	var tw := create_tween().set_parallel(true)
	tw.tween_property(voura, "modulate:a", 1.0, _t(2.2))
	tw.tween_property(voura, "position", Vector2(0, -150), _t(4.0)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(voura, "scale", Vector2.ONE * 1.05, _t(5.0))
	tw.tween_property(bg, "modulate", Color(0.45, 0.43, 0.5), _t(3.0))
	tw.tween_property(city, "modulate", Color(0.55, 0.5, 0.6), _t(3.0))
	await _say(narration_2, 3.4)
	if _skipped: return
	var dark := create_tween().set_parallel(true)
	dark.tween_property(bg, "modulate", Color(0.12, 0.1, 0.14), _t(1.6))
	dark.tween_property(city, "modulate", Color(0.05, 0.05, 0.07), _t(1.6))
	_sfx("impact", -4.0)
	_stop_ambience(2.5)
	await _wait(1.0)
	await _fade_to(1.0, 1.0)
	_clear_stage()
	# ---------- SCENE 2: benda jadi bentuk dasar ----------
	var far := _layer("things.png", Vector2(120, 80), 1.35)
	far.modulate = Color(1, 1, 1, 0.22)
	var near := _layer("things.png", Vector2(-60, 60), 1.0)
	_drift(far, Vector2(-40, -60), 9.0, 1.42)
	_drift(near, Vector2(80, -140), 9.0, 1.08)
	var spin := near.create_tween()
	spin.tween_property(near, "rotation", 0.06, _t(9.0))
	_sfx("whoosh", -8.0)
	await _fade_to(0.0, 1.0)
	_sfx("sparkle", -2.0)
	await _say(narration_3, 4.2)
	await _fade_to(1.0, 0.9)
	_clear_stage()
	if _skipped: return
	# ---------- SCENE 3: orang jatuh & berubah ----------
	var bits := _layer("things.png", Vector2(0, 160), 1.3)
	bits.modulate = Color(1, 1, 1, 0.18)
	var people := _layer("people.png", Vector2(0, -320), 1.0)
	people.modulate.a = 0.0
	_drift(bits, Vector2(0, -200), 9.0)                 # lapisan jauh naik pelan (kesan kamera ikut jatuh)
	var fall := create_tween().set_parallel(true)
	fall.tween_property(people, "position", Vector2(0, 140), _t(8.5)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(people, "modulate:a", 1.0, _t(1.5))
	_sfx("whoosh", -4.0)
	await _fade_to(0.0, 0.9)
	await _say(narration_4, 3.6)
	_sfx("impact", -2.0)
	_sfx("sparkle", -4.0)
	_flash()
	await _wait(0.8)
	await _fade_to(1.0, 0.9)
	_clear_stage()
	if _skipped: return
	# ---------- SCENE 4: Nira jatuh, berubah sedikit ----------
	var bits2 := _layer("things.png", Vector2(-80, 120), 1.25)
	bits2.modulate = Color(1, 1, 1, 0.15)
	var nira := _layer("nira_falling.png", Vector2(0, -420), 0.9)
	nira.rotation = -0.25
	_drift(bits2, Vector2(40, -240), 11.0, 1.32)
	var nf := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	nf.tween_property(nira, "position", Vector2(0, -30), _t(6.0))
	nf.tween_property(nira, "rotation", 0.12, _t(7.0))
	nf.tween_property(nira, "scale", Vector2.ONE * 1.05, _t(7.0))
	_sfx("whoosh", -4.0)
	await _fade_to(0.0, 1.0)
	await _say(narration_5, 2.8)
	if _skipped: return
	_flash(0.6)
	_sfx("sparkle")
	_sfx("chime", -6.0)
	var pop := create_tween()
	pop.tween_property(nira, "modulate", Color(1.4, 1.4, 1.4), _t(0.2))
	pop.tween_property(nira, "modulate", Color.WHITE, _t(0.8))
	await _say(narration_6, 3.6)
	await _wait(0.4)
	await _fade_to(1.0, 1.4)
	await _wait(0.6)
	if not _skipped:
		_skipped = true
		StoryFlow.after_intro()


var _amb: AudioStreamPlayer


## Dengung Voura (sfx_voura_ambience) selama Voura menguasai langit di scene 1, lalu memudar.
func _start_ambience() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if _skipped or am == null or am.config == null or am.config.sfx_voura_ambience.is_empty():
		return
	_amb = AudioStreamPlayer.new()
	_amb.stream = am.config.sfx_voura_ambience[0]
	_amb.volume_db = -40.0
	add_child(_amb)
	_amb.play()
	create_tween().tween_property(_amb, "volume_db", am._sfx_db() - 8.0, 1.5)


func _stop_ambience(fade: float) -> void:
	if _amb == null or not is_instance_valid(_amb):
		return
	var a := _amb
	_amb = null
	var t := create_tween()
	t.tween_property(a, "volume_db", -40.0, fade)
	t.tween_callback(a.queue_free)


## Efek suara cutscene (tidak bunyi lagi setelah dilewati). Nama sfx ada di data/audio_config.tres.
func _sfx(key: String, db := 0.0) -> void:
	if not _skipped:
		GameAudio.sfx(key, db)


func _flash(strength := 0.85) -> void:
	var f := ColorRect.new()
	f.color = Color(1, 1, 1, strength)
	f.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(f)
	var tw := f.create_tween()
	tw.tween_property(f, "color:a", 0.0, _t(0.7))
	tw.tween_callback(f.queue_free)
