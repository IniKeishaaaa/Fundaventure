class_name EndingScene
extends Control
## Akhir cerita: layar putih memudar ke kota di awal intro, kali ini tanpa Voura. Lalu narasi penutup.

const DIR := "res://assets/textures/story/intro/"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := _layer("s1_bg.png", 1.08)
	var city := _layer("s1_city.png", 1.12)
	city.position = Vector2(0, 120)
	var white := ColorRect.new()
	white.color = Color.WHITE
	white.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(white)
	GameAudio.music("main_menu")
	GameAudio.sfx("sparkle")
	var tw := create_tween().set_parallel(true)
	tw.tween_property(white, "color:a", 0.0, 2.5)
	tw.tween_property(city, "position", Vector2(-40, 20), 12.0).set_trans(Tween.TRANS_SINE)
	tw.tween_property(bg, "position", Vector2(-15, -10), 12.0).set_trans(Tween.TRANS_SINE)
	await get_tree().create_timer(2.2).timeout
	await VNOverlay.play(self, "outro_end", {"dim": 0.0})
	var out := create_tween()
	out.tween_property(white, "color:a", 1.0, 1.2)
	await out.finished
	StoryFlow.after_ending()


func _layer(file: String, k: float) -> TextureRect:
	var r := TextureRect.new()
	r.texture = GameAssets.get_texture(DIR + file)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.size = Vector2(1920, 1080)
	r.pivot_offset = r.size / 2.0
	r.scale = Vector2.ONE * k
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	return r
