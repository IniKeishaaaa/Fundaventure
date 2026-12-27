class_name ShopRoom
extends RoomBase
## Shop room (GDD): 6 kartu + 3 drawing tool acak tiap masuk, harga & peluang muncul sesuai rarity.
## Bayar dengan Ink Droplet, tidak bisa menjual. Kartu masuk deck, tool masuk slot.
##
## Node (nama unik): %DescriptionLabel / %GreetingLabel, %ShopButton (buka buku toko), %SkipButton (NAH = pergi),
##   %ShopPopup (buku toko, isi: %CardsGrid, %ToolsGrid, %DetailName, %DetailRarity, %DetailDesc,
##   %DetailPrice, %BuyButton, %BackButton tutup buku). %LeaveButton lama tetap didukung.

const SHOP_CARD_SCALE := 1.18  # ukuran kartu di buku toko

const SOLD_COLOR := Color(0.4, 0.4, 0.4)

@export var config: ShopConfig

var items: Array = []           # Array[Dictionary] {"item": CardData/DrawingToolData, "price": int, "sold": bool, "ui": Control}
var _selected: Dictionary = {}


func _music_key() -> String:
	return "shop"


func _room_ready() -> void:
	if config == null:
		config = ShopConfig.new()
	_set_text("%GreetingLabel", config.greeting)
	_set_text("%DescriptionLabel", config.greeting)
	var popup := get_node_or_null("%ShopPopup") as CanvasItem
	if popup != null:
		popup.visible = false
	var open_btn := get_node_or_null("%ShopButton") as BaseButton
	if open_btn != null:
		open_btn.pressed.connect(open_shop)
	var back := get_node_or_null("%BackButton") as BaseButton
	if back != null:
		back.pressed.connect(close_shop)
	var skip := get_node_or_null("%SkipButton") as BaseButton
	if skip != null:
		skip.pressed.connect(leave_room)
	var cont := get_node_or_null("%ContinueButton") as CanvasItem
	if cont != null:
		cont.visible = false
	var buy := get_node_or_null("%BuyButton") as BaseButton
	if buy != null:
		buy.pressed.connect(_on_buy)
	var leave := get_node_or_null("%LeaveButton") as BaseButton
	if leave != null:
		leave.pressed.connect(leave_room)
	roll_stock()
	_build_items()
	_show_detail({})


func open_shop() -> void:
	var popup := get_node_or_null("%ShopPopup") as CanvasItem
	if popup == null:
		return
	popup.visible = true
	GameAudio.sfx("page")
	popup.modulate.a = 0.0
	create_tween().tween_property(popup, "modulate:a", 1.0, 0.18)


func close_shop() -> void:
	var popup := get_node_or_null("%ShopPopup") as CanvasItem
	if popup != null:
		popup.visible = false
	_set_text("%DescriptionLabel", config.greeting if _bought == 0 else "Terima kasih! Masih ada yang mau dibeli?")


var _bought := 0


## Isi toko (dipakai juga oleh test).
func roll_stock() -> void:
	items.clear()
	for c in RewardManager.roll_cards(config.card_count):
		items.append({"item": c, "price": _price(c), "sold": false, "ui": null})
	for t in RewardManager.roll_tools(config.tool_count, RunState.inventory, RunState.shapes):
		items.append({"item": t, "price": _price(t), "sold": false, "ui": null})


func refresh_top_bar() -> void:
	super.refresh_top_bar()
	_set_text("%DropletLabel", str(RunState.inventory.droplets))   # panel uang di kiri atas


func _price(item: Resource) -> int:
	return roundi(RewardManager.price_of(item) * config.price_multiplier)


func _build_items() -> void:
	var cards_grid := get_node_or_null("%CardsGrid")
	var tools_grid := get_node_or_null("%ToolsGrid")
	for entry in items:
		var item: Resource = entry["item"]
		var slot := VBoxContainer.new()
		slot.alignment = BoxContainer.ALIGNMENT_CENTER
		slot.add_theme_constant_override("separation", 4)
		var price := Label.new()
		price.text = "%d Ink Droplet" % entry["price"]
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		price.add_theme_font_size_override("font_size", 16)
		price.add_theme_color_override("font_color", Color(0.15, 0.35, 0.7))
		if item is CardData:
			var big := ModalPanel.make_big_card(item, SHOP_CARD_SCALE)
			var ui: CardUI = big["card"]
			ui.pressed.connect(_select.bind(entry))
			slot.add_child(big["root"])
			entry["ui"] = ui
			slot.add_child(price)
			if cards_grid != null:
				cards_grid.add_child(slot)
		else:
			var tui := ToolCardUI.new()
			tui.setup(item, "", RunState.inventory.stacks(item.id), false)
			tui.custom_minimum_size = Vector2(185, 150)
			tui.pressed.connect(_select.bind(entry))
			slot.add_child(tui)
			entry["ui"] = tui
			slot.add_child(price)
			if tools_grid != null:
				tools_grid.add_child(slot)
		entry["price_label"] = price


func _select(entry: Dictionary) -> void:
	_selected = entry
	_show_detail(entry)


func _show_detail(entry: Dictionary) -> void:
	var buy := get_node_or_null("%BuyButton") as BaseButton
	if entry.is_empty():
		_set_text("%DetailName", "Pilih barang")
		_set_text("%DetailRarity", "")
		_set_text("%DetailDesc", "Klik kartu atau drawing tool untuk melihat detail dan harganya.")
		_set_text("%DetailPrice", "")
		if buy != null:
			buy.disabled = true
		return
	var item: Resource = entry["item"]
	var is_card := item is CardData
	_set_text("%DetailName", item.display_name)
	_set_text("%DetailRarity", "%s - %s" % [Rarity.label(item.rarity), CardData.type_label(item.type) if is_card else "Drawing Tool"])
	var desc: String = (item.detail if item.detail != "" else item.description) if is_card else item.description
	if not is_card:
		desc += "\n\n" + _tool_status(item)
	_set_text("%DetailDesc", desc)
	_set_text("%DetailPrice", "Harga: %d Ink Droplet" % entry["price"])
	var rarity_label := get_node_or_null("%DetailRarity")
	if rarity_label is Label:
		rarity_label.add_theme_color_override("font_color", Rarity.color(item.rarity))
	if buy != null:
		buy.disabled = entry["sold"] or RunState.inventory.droplets < int(entry["price"]) \
			or (not is_card and RunState.inventory.check_tool(item.id) == RunInventory.ToolResult.MAXED)
		if buy is Button:
			buy.text = "Terjual" if entry["sold"] else ("Beli" if RunState.inventory.droplets >= int(entry["price"]) else "Droplet kurang")


func _tool_status(t: DrawingToolData) -> String:
	match RunState.inventory.check_tool(t.id):
		RunInventory.ToolResult.STACKED:
			return "Menambah stack (%d/%d)" % [RunState.inventory.stacks(t.id) + 1, t.max_stack]
		RunInventory.ToolResult.EVOLVED:
			return "Evolve: menggantikan %s" % RunState.inventory.base_of_evolved(t.id).display_name
		RunInventory.ToolResult.SLOTS_FULL:
			return "Slot penuh: kamu akan memilih tool yang dibuang"
		RunInventory.ToolResult.MAXED:
			return "Sudah maksimal"
	return "Masuk ke slot kosong"


func _on_buy() -> void:
	if _selected.is_empty() or _selected["sold"]:
		return
	var price: int = _selected["price"]
	var inv := RunState.inventory
	if inv.droplets < price:
		return
	var item: Resource = _selected["item"]
	if item is CardData:
		inv.add_card(item)
	else:
		var r := inv.add_tool(item.id)
		if r == RunInventory.ToolResult.SLOTS_FULL:
			var popup := ToolPickPopup.new()
			add_child(popup)
			popup.setup("Slot penuh: pilih tool yang dibuang untuk %s" % item.display_name, inv.owned_tools(), inv, true)
			var old: DrawingToolData = await popup.picked
			if old == null or not inv.replace_tool(old.id, item.id):
				return
		elif r == RunInventory.ToolResult.MAXED or r == RunInventory.ToolResult.INVALID:
			return
	inv.spend_droplets(price)
	_bought += 1
	GameAudio.sfx("coin")
	_selected["sold"] = true
	var ui: Control = _selected["ui"]
	if ui != null:
		ui.modulate = SOLD_COLOR
		if ui is BaseButton:
			ui.disabled = true
	var pl: Label = _selected.get("price_label")
	if pl != null:
		pl.text = "TERJUAL"
	refresh_top_bar()
	_show_detail(_selected)


func _tutorial_script() -> String:
	return "tut_shop"
