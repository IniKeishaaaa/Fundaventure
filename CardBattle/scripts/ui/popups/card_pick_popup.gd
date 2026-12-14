class_name CardPickPopup
extends Control
# Popup untuk memilih beberapa kartu dari tangan (dipakai kartu yang menyuruh buang kartu
# atau memilih kartu). Hasilnya dikirim lewat sinyal picked(chosen).
# Pakai: var p := CardPickPopup.new(); add_child(p); p.setup("Buang 2 kartu", hand, 2)
#        var chosen: Array = await p.picked

signal picked(chosen: Array)

const COLUMNS := 8
const CARD_GAP := 12

var _need := 1
var _cards: Array = []
var _chosen: Array = []
var _uis: Dictionary = {}   # CardData -> CardUI
var _confirm: Button
var _info: Label


func setup(title_text: String, cards: Array, count: int) -> void:
	_cards = cards.duplicate()
	_need = clampi(count, 1, maxi(1, _cards.size()))
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 50
	mouse_filter = Control.MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.75)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.13, 0.11, 0.18, 0.97)
	style.border_color = Color(0.85, 0.75, 0.5)
	style.set_border_width_all(3)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	panel.add_child(root)

	var title := Label.new()
	title.text = title_text
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	root.add_child(title)

	_info = Label.new()
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info.modulate = Color(1, 1, 1, 0.7)
	root.add_child(_info)

	# Margin atas supaya kartu yang naik saat disorot tidak terpotong scroll
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_top", 40)
	root.add_child(margin)

	var vp := get_viewport_rect().size
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var rows := ceili(float(maxi(1, _cards.size())) / COLUMNS)
	var content_h := rows * (CardUI.CARD_SIZE.y + CARD_GAP) + 10.0
	scroll.custom_minimum_size = Vector2(COLUMNS * (CardUI.CARD_SIZE.x + CARD_GAP) + 20.0, minf(content_h, vp.y - 300.0))
	margin.add_child(scroll)

	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", CARD_GAP)
	grid.add_theme_constant_override("v_separation", CARD_GAP)
	scroll.add_child(grid)
	for c in _cards:
		var ui := CardUI.new()
		ui.setup(c, true)
		ui.pressed.connect(_on_card_pressed.bind(c))
		grid.add_child(ui)
		_uis[c] = ui

	_confirm = Button.new()
	_confirm.text = "Konfirmasi"
	_confirm.custom_minimum_size = Vector2(180, 42)
	_confirm.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_confirm.pressed.connect(_on_confirm)
	root.add_child(_confirm)
	_update()


func _on_card_pressed(card: CardData) -> void:
	if _chosen.has(card):
		_chosen.erase(card)
	elif _chosen.size() < _need:
		_chosen.append(card)
	elif _need == 1:
		_chosen = [card]   # pilih 1 kartu: klik kartu lain langsung menggantikan
	_update()


func _update() -> void:
	for c in _uis:
		(_uis[c] as CardUI).set_selected(_chosen.has(c))
	_info.text = "Dipilih %d / %d" % [_chosen.size(), _need]
	_confirm.disabled = _chosen.size() != _need


func _on_confirm() -> void:
	_confirm.disabled = true
	picked.emit(_chosen.duplicate())
	queue_free()
