class_name TreasureRoom
extends RoomBase
## Treasure room: tanpa pilihan, satu interaksi membuka peti, langsung dapat beberapa hadiah.
## Peti diundi berdasarkan rarity (Bronze / Silver / Gold) dari data/rooms/treasure_room.tres.
##
## Node (nama unik): %TitleLabel, %DescriptionLabel, %ChestButton (gambar peti, bisa diklik),
##   %OpenButton (OPEN), %SkipButton (NAH = pergi tanpa membuka), %ContinueButton (LANJUT, muncul setelah dibuka).
##   Node lama (opsional): %ChestLabel, %ChestVisual, %DropList, %NextButton

@export var config: TreasureConfig

var chest: ChestData
var _opened := false


func _music_key() -> String:
	return "treasure"


func _room_ready() -> void:
	if config == null:
		config = TreasureConfig.new()
	chest = config.roll_chest()
	_set_text("%TitleLabel", chest.display_name)
	_set_text("%DescriptionLabel", "%s\n\nKamu menemukan %s! Buka?" % [config.description, chest.display_name])
	var chest_btn := get_node_or_null("%ChestButton")
	if chest_btn is TextureButton and chest.texture != null:
		(chest_btn as TextureButton).texture_normal = chest.texture
	for n in ["%OpenButton"]:
		var ob := get_node_or_null(n) as BaseButton
		if ob != null:
			ob.pressed.connect(open_chest)
	var skip := get_node_or_null("%SkipButton") as BaseButton
	if skip != null:
		skip.pressed.connect(leave_room)
	var cont := get_node_or_null("%ContinueButton") as BaseButton
	if cont != null:
		cont.visible = false
		cont.pressed.connect(leave_room)
	_set_text("%ChestLabel", "%s\n(klik untuk membuka)" % chest.display_name)
	var vis := get_node_or_null("%ChestVisual")
	if vis is TextureRect and chest.texture != null:
		vis.texture = chest.texture
	elif vis is ColorRect:
		vis.color = chest.color
	var btn := get_node_or_null("%ChestButton") as BaseButton
	if btn != null:
		btn.pressed.connect(open_chest)
	var next := get_node_or_null("%NextButton") as BaseButton
	if next != null:
		next.disabled = true
		next.pressed.connect(leave_room)


## Hadiah dari peti: `item_count` opsi acak tanpa duplikat.
static func roll_items(c: ChestData) -> Array[RoomOption]:
	var pool: Array = []
	for o in c.items:
		if o != null and RoomOptionRunner.is_available(o):
			pool.append(o)
	pool.shuffle()
	var out: Array[RoomOption] = []
	for o in pool.slice(0, c.item_count):
		out.append(o)
	return out


func open_chest() -> void:
	if _opened:
		return
	_opened = true
	var btn := get_node_or_null("%ChestButton") as BaseButton
	if btn != null:
		btn.disabled = true
	for n in ["%OpenButton", "%SkipButton"]:
		var b := get_node_or_null(n) as CanvasItem
		if b != null:
			b.visible = false
	_set_text("%ChestLabel", "%s\n(terbuka)" % chest.display_name)
	var items: Array[RoomOption] = []
	for g in chest.guaranteed:
		if g != null and RoomOptionRunner.is_available(g):
			items.append(g)
	items.append_array(roll_items(chest))
	var bundle := RoomOptionRunner.new_bundle(chest.display_name)
	for o in items:
		await RoomOptionRunner.apply(o, self, bundle)
	await show_bundle(bundle)
	var list := get_node_or_null("%DropList")
	if list != null:
		for o in items:
			var l := Label.new()
			l.text = "- " + o.label()
			l.add_theme_font_size_override("font_size", 20)
			list.add_child(l)
		for g in bundle["granted"]:
			var l2 := Label.new()
			l2.text = "   " + str(g)
			l2.add_theme_font_size_override("font_size", 16)
			l2.modulate = Color(1, 1, 1, 0.75)
			list.add_child(l2)
	var lines: Array[String] = ["Isi %s:" % chest.display_name]
	for g in bundle["granted"]:
		lines.append("- %s" % g)
	if int(bundle["droplets"]) != 0:
		lines.append("- Ink Droplet %+d" % int(bundle["droplets"]))
	if lines.size() == 1:
		for o in items:
			lines.append("- " + o.label())
	_set_text("%DescriptionLabel", "\n".join(lines))
	var next := get_node_or_null("%NextButton") as BaseButton
	if next != null:
		next.disabled = false
	var cont := get_node_or_null("%ContinueButton") as CanvasItem
	if cont != null:
		cont.visible = true
	refresh_top_bar()


func _tutorial_script() -> String:
	return "tut_treasure"
