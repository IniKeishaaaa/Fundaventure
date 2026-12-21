extends Node
## Autoload "AudioManager": musik per room (crossfade) + sound effect.
## Angka & file diatur di res://data/audio_config.tres.
##
##   AudioManager.play_music("normal_battle")   # kunci = nama field music_<kunci> di AudioConfig
##   AudioManager.stop_music()
##   AudioManager.play_sfx("hit")               # kunci = nama field sfx_<kunci>
##   AudioManager.start_draw_loop() / stop_draw_loop()

const CONFIG_PATH := "res://data/audio_config.tres"
const SETTINGS_PATH := "user://fundaventure_settings.cfg"
const SFX_VOICES := 8

## Volume pilihan pemain (0..1), diatur dari menu, disimpan di SETTINGS_PATH
var music_level := 0.8
var sfx_level := 0.8

var config: AudioConfig
var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _current_key := ""
var _sfx: Array[AudioStreamPlayer] = []
var _sfx_next := 0
var _draw: AudioStreamPlayer
var _last_sfx_time := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	config = load(CONFIG_PATH) if ResourceLoader.exists(CONFIG_PATH) else AudioConfig.new()
	_music_a = _player()
	_music_b = _player()
	for i in SFX_VOICES:
		_sfx.append(_player())
	_draw = _player()
	_load_settings()


func _load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS_PATH) == OK:
		music_level = clampf(float(cf.get_value("audio", "music", music_level)), 0.0, 1.0)
		sfx_level = clampf(float(cf.get_value("audio", "sfx", sfx_level)), 0.0, 1.0)


func save_settings() -> void:
	var cf := ConfigFile.new()
	cf.load(SETTINGS_PATH)
	cf.set_value("audio", "music", music_level)
	cf.set_value("audio", "sfx", sfx_level)
	cf.save(SETTINGS_PATH)


func _music_db() -> float:
	return config.music_volume_db + linear_to_db(maxf(music_level, 0.0001))


func _sfx_db() -> float:
	return config.sfx_volume_db + linear_to_db(maxf(sfx_level, 0.0001))


func set_music_level(v: float) -> void:
	music_level = clampf(v, 0.0, 1.0)
	if _music_a.playing:
		_music_a.volume_db = _music_db()


func set_sfx_level(v: float) -> void:
	sfx_level = clampf(v, 0.0, 1.0)


func _player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	add_child(p)
	return p


# ============================================================
# MUSIK
# ============================================================
func play_music(key: String) -> void:
	var stream: AudioStream = config.get("music_" + key) if config != null else null
	if key == _current_key and _music_a.playing:
		return
	_current_key = key
	if stream == null:
		stop_music()
		return
	_set_loop(stream)
	# crossfade: lagu lama (a) memudar, lagu baru di player b lalu ditukar
	var old := _music_a
	_music_a = _music_b
	_music_b = old
	_music_a.stream = stream
	_music_a.volume_db = -40.0
	_music_a.play()
	var t := maxf(0.05, config.music_fade)
	create_tween().tween_property(_music_a, "volume_db", _music_db(), t)
	if _music_b.playing:
		var tw := create_tween()
		tw.tween_property(_music_b, "volume_db", -40.0, t)
		tw.tween_callback(_music_b.stop)


func stop_music() -> void:
	_current_key = ""
	for p in [_music_a, _music_b]:
		if p.playing:
			var tw := create_tween()
			tw.tween_property(p, "volume_db", -40.0, maxf(0.05, config.music_fade * 0.6))
			tw.tween_callback(p.stop)


static func _set_loop(stream: AudioStream) -> void:
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamWAV:
		var w := stream as AudioStreamWAV
		if w.loop_mode == AudioStreamWAV.LOOP_DISABLED:
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_end = int(w.get_length() * w.mix_rate)


# ============================================================
# SOUND EFFECT
# ============================================================
## min_gap: jeda minimal (detik) sebelum sfx yang sama boleh bunyi lagi (supaya multi-hit tidak menumpuk)
func play_sfx(key: String, volume_offset_db := 0.0, min_gap := 0.05) -> void:
	if config == null:
		return
	var list = config.get("sfx_" + key)
	if not (list is Array) or (list as Array).is_empty():
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last_sfx_time.get(key, -10.0)) < min_gap:
		return
	_last_sfx_time[key] = now
	var stream: AudioStream = list[randi() % list.size()]
	if stream == null:
		return
	var p := _sfx[_sfx_next]
	_sfx_next = (_sfx_next + 1) % _sfx.size()
	p.stream = stream
	p.volume_db = _sfx_db() + volume_offset_db
	p.pitch_scale = randf_range(0.95, 1.05)
	p.play()


## Suara goresan selama menggambar: mulai di titik acak file, berulang sampai stop_draw_loop().
func start_draw_loop() -> void:
	if config == null or config.sfx_draw_loop.is_empty():
		return
	var stream: AudioStream = config.sfx_draw_loop[randi() % config.sfx_draw_loop.size()]
	if stream == null:
		return
	_set_loop(stream)
	_draw.stream = stream
	_draw.volume_db = _sfx_db() - 4.0
	_draw.play(randf() * maxf(0.0, stream.get_length() - 2.0))


func stop_draw_loop() -> void:
	if _draw.playing:
		var tw := create_tween()
		tw.tween_property(_draw, "volume_db", -40.0, 0.12)
		tw.tween_callback(_draw.stop)
