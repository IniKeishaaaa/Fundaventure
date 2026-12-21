class_name SpriteAnimRect
extends TextureRect
## TextureRect yang memutar animasi dari SpriteFrames (dipakai untuk idle animation Nira & musuh).
## Bisa dipakai di dalam Container seperti TextureRect biasa.
## Animasi dibuat dari spritesheet + JSON (Rigby) -> assets/animations/<nama>/<nama>_idle.tres

var frames: SpriteFrames
var anim := &"idle"
var _index := 0
var _time := 0.0


func setup(p_frames: SpriteFrames, p_anim := &"idle", random_start := true) -> void:
	frames = p_frames
	anim = p_anim
	if frames == null or not frames.has_animation(anim) or frames.get_frame_count(anim) == 0:
		set_process(false)
		return
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_index = randi() % frames.get_frame_count(anim) if random_start else 0
	texture = frames.get_frame_texture(anim, _index)
	set_process(true)


## Gambar pertama animasi (untuk menghitung ukuran).
static func first_frame(p_frames: SpriteFrames, p_anim := &"idle") -> Texture2D:
	if p_frames == null or not p_frames.has_animation(p_anim) or p_frames.get_frame_count(p_anim) == 0:
		return null
	return p_frames.get_frame_texture(p_anim, 0)


func _process(delta: float) -> void:
	var fps := frames.get_animation_speed(anim)
	if fps <= 0.0:
		return
	_time += delta
	var dur := frames.get_frame_duration(anim, _index) / fps
	while _time >= dur:
		_time -= dur
		_index = (_index + 1) % frames.get_frame_count(anim)
		if not frames.get_animation_loop(anim) and _index == 0:
			set_process(false)
			return
		texture = frames.get_frame_texture(anim, _index)
		dur = frames.get_frame_duration(anim, _index) / fps
