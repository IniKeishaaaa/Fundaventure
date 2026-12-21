extends CanvasLayer
## Autoload "SceneTransition": pindah scene dengan layar memudar ke gelap lalu terang lagi,
## sambil musik ruangan lama mengecil dan hilang. Pakai lewat GameTransition.go(path).

const FADE_OUT := 0.35
const FADE_IN := 0.35
const COLOR := Color(0.04, 0.035, 0.06)

var _rect: ColorRect
var _busy := false


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rect = ColorRect.new()
	_rect.color = Color(COLOR, 0.0)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_rect)


func go(path: String) -> void:
	if _busy:
		return
	_busy = true
	_rect.mouse_filter = Control.MOUSE_FILTER_STOP   # tahan klik selama transisi
	GameAudio.stop_music()
	var tw := create_tween()
	tw.tween_property(_rect, "color:a", 1.0, FADE_OUT)
	await tw.finished
	get_tree().paused = false
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await get_tree().process_frame
	var tw2 := create_tween()
	tw2.tween_property(_rect, "color:a", 0.0, FADE_IN)
	await tw2.finished
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false
