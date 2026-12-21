class_name GameAudio
extends RefCounted
## Pintu masuk audio yang aman dipanggil dari mana saja (juga saat tes headless tanpa autoload).
## Meneruskan ke autoload "AudioManager" (scripts/autoload/audio_manager.gd).

static func _am() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("AudioManager") if tree != null else null


static func music(key: String) -> void:
	var am := _am()
	if am != null:
		am.play_music(key)


static func stop_music() -> void:
	var am := _am()
	if am != null:
		am.stop_music()


static func sfx(key: String, volume_offset_db := 0.0) -> void:
	var am := _am()
	if am != null:
		am.play_sfx(key, volume_offset_db)


static func draw_start() -> void:
	var am := _am()
	if am != null:
		am.start_draw_loop()


static func draw_stop() -> void:
	var am := _am()
	if am != null:
		am.stop_draw_loop()
