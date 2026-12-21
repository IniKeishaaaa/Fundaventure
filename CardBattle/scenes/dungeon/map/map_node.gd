extends TextureButton

signal node_selected(map_node: TextureButton)

enum NodeType { BATTLE, ELITE, EVENT, SHOP, TREASURE, REST, BOSS, START } # START = ikon player (tidak bisa diklik)

@export var node_type: NodeType = NodeType.BATTLE:
	set(value):
		node_type = value
		_apply_node_type_visual()

@export var icon_textures: Dictionary = {}

# Warna node yang belum bisa dipilih (belum waktunya, tapi masih bisa dicapai): sedikit gelap.
# Begitu bisa dipilih, warnanya kembali terang.
@export var waiting_modulate: Color = Color(0.78, 0.78, 0.78, 1.0)

# Ukuran ikon player (node START) SAJA. Gambar dipaksa muat di kotak ini lalu diskalakan oleh
# scale DestinationIcon (0.65), jadi ukuran tampil = nilai ini x 0.65. Kecilkan/besarkan sesuai selera.
@export var start_icon_size: Vector2 = Vector2(100, 100)

# Terkunci = jalur tidak dipilih / node sudah terlewat -> muncul lock icon
@export var is_locked: bool = true:
	set(value):
		is_locked = value
		_update_state()

# Node yang sudah dilewati di run ini: tidak bisa diklik lagi, ikon digelapkan sedikit
@export var is_visited: bool = false:
	set(value):
		is_visited = value
		_update_state()

# Node tempat player berdiri sekarang -> ikonnya diganti ikon player
@export var is_current: bool = false:
	set(value):
		is_current = value
		_apply_node_type_visual()
		_update_state()

# Node yang bisa diklik sekarang (langkah berikutnya dari posisi player).
# Node yang belum waktunya (tapi masih bisa dicapai) tidak bisa diklik, tetapi TANPA lock icon.
@export var is_available: bool = false:
	set(value):
		is_available = value
		_update_state()

@export var bounce_peak_scale: float = 1.18
## Hover lebih jelas: ring berwarna + cahaya lembut di belakang ikon
@export var hover_color: Color = Color(0.95, 0.45, 0.12)
@export var hover_glow_color: Color = Color(1.0, 0.85, 0.35, 0.45)
@export var hover_ring_scale: float = 1.25
var _hovering := false
var _hover_t := 0.0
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

	# START yang sudah ditinggalkan player: ikonnya hilang
	if node_type == NodeType.START and not is_current:
		destination_icon.visible = false
		return

	destination_icon.visible = true
	var shown_type: int = NodeType.START if is_current else node_type
	if icon_textures.has(shown_type) and icon_textures[shown_type] != null:
		destination_icon.texture = icon_textures[shown_type]
	_fit_destination_icon()

# Sekarang berlaku untuk node mana pun yang sedang jadi posisi player
func _fit_destination_icon() -> void:
	if not destination_icon or not is_current:
		return
	destination_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	destination_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	destination_icon.set_anchors_preset(Control.PRESET_TOP_LEFT)
	destination_icon.size = start_icon_size
	destination_icon.position = (size - start_icon_size) * 0.5 # tengah node
	destination_icon.pivot_offset = start_icon_size * 0.5

func _update_state() -> void:
	if not is_node_ready():
		return

	# Node START (ikon player): hanya penanda posisi, tidak bisa diklik, tanpa lock
	if node_type == NodeType.START or is_current:
		disabled = true
		if lock_icon:
			lock_icon.visible = false
		modulate = Color(1.0, 1.0, 1.0, 1.0)
		if hover_ring:
			hover_ring.visible = false
		return

	disabled = not _is_interactive()

	if lock_icon:
		lock_icon.visible = is_locked and not is_visited

	if is_visited:
		modulate = Color(0.7, 0.7, 0.7, 1.0) # digelapkan sedikit
	elif is_locked:
		modulate = Color(0.6, 0.6, 0.6, 1.0)
	elif not is_available:
		modulate = waiting_modulate # belum bisa dipilih -> sedikit gelap
	else:
		modulate = Color(1.0, 1.0, 1.0, 1.0) # bisa dipilih -> terang

	if disabled:
		if hover_ring:
			hover_ring.visible = false
		_reset_to_initial_scale(0.1)

func _is_interactive() -> bool:
	return node_type != NodeType.START and is_available and not is_locked and not is_visited

func _on_mouse_entered() -> void:
	if not _is_interactive():
		return

	if not _has_captured_scale and destination_icon:
		_initial_scale = destination_icon.scale
		_has_captured_scale = true

	# ring gambar lama (garis hitam tipis) diganti ring oranye yang digambar di _draw()
	if hover_ring:
		hover_ring.visible = false
	_hovering = true
	_hover_t = 0.0
	queue_redraw()

	_play_hover_bounce()

func _on_mouse_exited() -> void:
	if hover_ring:
		hover_ring.visible = false
	_hovering = false
	queue_redraw()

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

## Cahaya lembut di belakang ikon saat disorot (digambar di bawah ikon & ring).
func _draw() -> void:
	if not _hovering:
		return
	# pusat & ukuran diambil dari ikon yang terlihat (bisa lebih besar dari kotak node)
	var c := size / 2.0
	var r := minf(size.x, size.y) * 0.5 * hover_ring_scale
	if destination_icon != null and destination_icon.visible and destination_icon.texture != null:
		var icon_size := destination_icon.size * destination_icon.scale
		var tex_size := destination_icon.texture.get_size()
		var fit := minf(icon_size.x / tex_size.x, icon_size.y / tex_size.y)
		if destination_icon.expand_mode == TextureRect.EXPAND_KEEP_SIZE:
			icon_size = tex_size * destination_icon.scale
			fit = destination_icon.scale.x
		c = get_global_transform().affine_inverse() * (destination_icon.get_global_transform() * (destination_icon.size / 2.0))
		r = maxf(tex_size.x, tex_size.y) * fit * 0.5 * hover_ring_scale * 1.0
	var pulse := 1.0 + 0.06 * sin(_hover_t * 6.0)
	for i in 4:
		var k := 1.0 - i * 0.18
		draw_circle(c, r * k * pulse, Color(hover_glow_color, hover_glow_color.a * (0.35 + i * 0.2)))
	# ring oranye tebal, berputar pelan, dengan celah seperti goresan pensil
	var rr := r * 1.02 * pulse
	var rot := _hover_t * 1.2
	draw_arc(c, rr, rot, rot + TAU * 0.82, 48, Color(0.15, 0.08, 0.05, 0.6), 9.0, true)
	draw_arc(c, rr, rot, rot + TAU * 0.82, 48, hover_color, 5.5, true)


func _process(delta: float) -> void:
	if _hovering:
		_hover_t += delta
		queue_redraw()
	if not destination_icon or not _has_captured_scale:
		return

	if not is_hovered() and destination_icon.scale != _initial_scale:
		if not (_tween and _tween.is_running()):
			destination_icon.scale = destination_icon.scale.lerp(_initial_scale, 0.25)
			if destination_icon.scale.distance_to(_initial_scale) < 0.005:
				destination_icon.scale = _initial_scale

func _on_pressed() -> void:
	if _is_interactive():
		node_selected.emit(self)
