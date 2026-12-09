class_name LootStore
extends RefCounted
# Penyimpanan loot yang didapat dari battle (disimpan di user://loot.cfg).
# Dipakai oleh battle.gd, tidak bergantung pada GameAssets.

const SAVE_PATH := "user://loot.cfg"


static var ink_droplets := 0          # mata uang ink droplet
static var cards: Array[String] = []  # display_name kartu yang didapat dari loot
static var tools: Array[String] = []  # drawing tool yang dimiliki
static var _loaded := false


static func load_data() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	ink_droplets = int(cfg.get_value("loot", "ink_droplets", 0))
	cards.assign(cfg.get_value("loot", "cards", []))
	tools.assign(cfg.get_value("loot", "tools", []))


static func save_data() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("loot", "ink_droplets", ink_droplets)
	cfg.set_value("loot", "cards", cards)
	cfg.set_value("loot", "tools", tools)
	cfg.save(SAVE_PATH)


# loot = {"ink": int, "card_name": String, "tool": String}
static func apply_loot(loot: Dictionary) -> void:
	load_data()
	ink_droplets += int(loot.get("ink", 0))
	var card_name: String = loot.get("card_name", "")
	if card_name != "":
		cards.append(card_name)
	var tool_name: String = loot.get("tool", "")
	if tool_name != "" and not tools.has(tool_name):
		tools.append(tool_name)
	save_data()


# Dipakai popup loot: tiap hadiah diklaim terpisah (ink otomatis, kartu & tool lewat pilihan pemain)
static func add_ink(amount: int) -> void:
	load_data()
	ink_droplets += amount
	save_data()


static func add_card(card_name: String) -> void:
	load_data()
	if card_name != "":
		cards.append(card_name)
		save_data()


# Tool disimpan sebagai id (lihat DrawingToolDB). Id yang sama muncul berulang = stack.
# Kalau stack mencapai batas dan tool punya evolusi, semua stack berubah jadi tool evolved.
static func add_tool(tool_id: String) -> void:
	load_data()
	var def := DrawingToolDB.get_def(tool_id)
	if def.is_empty() or count_tool(tool_id) >= int(def["max_stack"]):
		return
	tools.append(tool_id)
	var evo := str(def.get("evolves_to", ""))
	if evo != "" and count_tool(tool_id) >= int(def["max_stack"]) and count_tool(evo) == 0:
		tools.assign(tools.filter(func(t): return t != tool_id))
		tools.append(evo)
	save_data()


static func count_tool(tool_id: String) -> int:
	load_data()
	var n := 0
	for t in tools:
		if t == tool_id:
			n += 1
	return n


static func has_tool(tool_id: String) -> bool:
	return count_tool(tool_id) > 0
