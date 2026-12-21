class_name ModalPanel
extends Control
## Dasar popup modal (latar gelap + panel bergaya buku). Popup lain cukup memanggil open_frame()
## lalu mengisi VBoxContainer yang dikembalikan.

const PANEL_BG := Color(0.13, 0.11, 0.18, 0.97)
const PANEL_BORDER := Color(0.85, 0.75, 0.5)
const MUTED := Color(1, 1, 1, 0.65)

var panel: PanelContainer
var content: VBoxContainer


func open_frame(title_text: String, z := 40) -> VBoxContainer:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = z
	mouse_filter = Control.MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_BG
	style.border_color = PANEL_BORDER
	style.set_border_width_all(3)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 14)
	panel.add_child(content)
	if title_text != "":
		content.add_child(make_label(title_text, 32, Color.WHITE, true))

	# Animasi muncul
	modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.2)
	return content


static func make_label(text: String, font_size := 18, color := Color.WHITE, centered := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if centered:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


static func make_button(text: String, min_size := Vector2(200, 46), font_size := 20) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font_size)
	return b


## Kartu yang diperbesar (untuk pilihan reward / inventory).
const BIG_CARD_LIFT := 0.4   # kartu besar di popup naik 40% dari kartu di tangan


static func make_big_card(card: CardData, scale_k := 1.4) -> Dictionary:
	var holder := VBoxContainer.new()
	holder.add_theme_constant_override("separation", 4)
	var box := Control.new()
	# ruang di atas kartu untuk efek naik saat disorot (supaya tidak menimpa judul popup)
	var room := (CardUI.HOVER_LIFT * BIG_CARD_LIFT + CardUI.CARD_SIZE.y * (CardUI.HOVER_SCALE - 1.0) / 2.0) * scale_k
	box.custom_minimum_size = CardUI.CARD_SIZE * scale_k + Vector2(0, room)
	var ui := CardUI.new()
	ui.setup(card, true)
	ui.hover_lift_mult = BIG_CARD_LIFT
	ui.size = CardUI.CARD_SIZE
	ui.pivot_offset = Vector2.ZERO
	ui.position = Vector2(0, room)
	ui.scale = Vector2.ONE * scale_k
	box.add_child(ui)
	holder.add_child(box)
	holder.add_child(make_label(Rarity.label(card.rarity), 16, Rarity.color(card.rarity), true))
	return {"root": holder, "card": ui}


func close() -> void:
	queue_free()
