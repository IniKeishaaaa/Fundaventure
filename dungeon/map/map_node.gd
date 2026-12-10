extends TextureButton

signal node_selected(map_node: TextureButton)

enum NodeType { BATTLE, ELITE, EVENT, SHOP, TREASURE, REST, BOSS }

@export var node_type: NodeType = NodeType.BATTLE:
	set(value):
		node_type = value
		_apply_node_type_visual()

@export var icon_textures: Dictionary = {}
@export var is_locked: bool = true:
	set(value):
		is_locked = value
		_update_state()

@export var bounce_peak_scale: float = 1.18
@export var hover_settle_scale: float = 1.06
@export var bounce_duration: float = 0.16
@export var return_duration: float = 0.14

@onready var hover_ring: CanvasItem = $HoverRing
@onready var destination_icon: TextureRect = $DestinationIcon
@onready var lock_icon: CanvasItem = $LockIcon

var floor_index: int = 0
var col_index: int = 0
var next_nodes: Array = []

var _initial_scale: Vector2 = Vector2.ONE
var _tween: Tween
var _has_captured_scale: bool = false

func _ready() -> void:
	if hover_ring:
		hover_ring.visible = false

	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	pressed.connect(_on_pressed)

	call_deferred("_capture_initial_state")
	_apply_node_type_visual()

func _capture_initial_state() -> void:
	if destination_icon and not _has_captured_scale:
		_initial_scale = destination_icon.scale
		_has_captured_scale = true
	_update_state()

func _apply_node_type_visual() -> void:
	if not is_node_ready() or not destination_icon:
		return
	if icon_textures.has(node_type) and icon_textures[node_type] != null:
		destination_icon.texture = icon_textures[node_type]

func _update_state() -> void:
	if not is_node_ready():
		return

	disabled = is_locked

	if lock_icon:
		lock_icon.visible = is_locked

	modulate = Color(0.6, 0.6, 0.6, 1.0) if is_locked else Color(1.0, 1.0, 1.0, 1.0)

	if is_locked:
		if hover_ring:
			hover_ring.visible = false
		_reset_to_initial_scale(0.1)

func _on_mouse_entered() -> void:
	if is_locked:
		return

	if not _has_captured_scale and destination_icon:
		_initial_scale = destination_icon.scale
		_has_captured_scale = true

	if hover_ring:
		hover_ring.visible = true

	_play_hover_bounce()

func _on_mouse_exited() -> void:
	if hover_ring:
		hover_ring.visible = false

	_reset_to_initial_scale(return_duration)

func _play_hover_bounce() -> void:
	if not destination_icon:
		return

	_kill_tween()
	var peak_vec := _initial_scale * bounce_peak_scale
	var settle_vec := _initial_scale * hover_settle_scale

	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_BACK)
	_tween.set_ease(Tween.EASE_OUT)
	_tween.tween_property(destination_icon, "scale", peak_vec, bounce_duration)
	_tween.tween_property(destination_icon, "scale", settle_vec, bounce_duration * 0.65)

func _reset_to_initial_scale(duration: float) -> void:
	if not destination_icon:
		return

	_kill_tween()
	var target_vec := _initial_scale if _has_captured_scale else destination_icon.scale

	if duration <= 0.0:
		destination_icon.scale = target_vec
		return

	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_SINE)
	_tween.set_ease(Tween.EASE_OUT)
	_tween.tween_property(destination_icon, "scale", target_vec, duration)

func _kill_tween() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()

func _process(_delta: float) -> void:
	if not destination_icon or not _has_captured_scale:
		return

	if not is_hovered() and destination_icon.scale != _initial_scale:
		if not (_tween and _tween.is_running()):
			destination_icon.scale = destination_icon.scale.lerp(_initial_scale, 0.25)
			if destination_icon.scale.distance_to(_initial_scale) < 0.005:
				destination_icon.scale = _initial_scale

func _on_pressed() -> void:
	if not is_locked:
		node_selected.emit(self)
