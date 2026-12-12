class_name LootStore
extends RefCounted
## Wrapper kompatibilitas yang meneruskan seluruh penyimpanan ke Autoload RunManager.

static var ink_droplets: int:
	get: return RunManager.ink_droplets
	set(v): RunManager.ink_droplets = v

static var cards: Array[String]:
	get: return RunManager.owned_card_ids

static var tools: Array[String]:
	get: return RunManager.owned_tools


static func load_data() -> void:
	RunManager.load_data()


static func save_data() -> void:
	RunManager.save_data()


static func add_ink(amount: int) -> void:
	RunManager.add_ink(amount)


static func add_card(card_id_or_name: String) -> void:
	RunManager.add_card(card_id_or_name)


static func add_tool(tool_id: String) -> void:
	RunManager.add_tool(tool_id)


static func count_tool(tool_id: String) -> int:
	return RunManager.count_tool(tool_id)


static func has_tool(tool_id: String) -> bool:
	return RunManager.has_tool(tool_id)


static func is_tool_maxed(tool_id: String) -> bool:
	return RunManager.is_tool_maxed(tool_id)
