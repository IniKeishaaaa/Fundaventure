extends Node
## Menyimpan state 1 sesi run (progres map, pola gambar aktif, ink droplet, deck tambahan, dan drawing tools).

const SAVE_PATH := "user://run_save.cfg"

var stage_index := 0
var selected_shapes: Array[String] = ["line", "square", "triangle", "circle"]
var shapes_chosen := false

var ink_droplets := 0
var owned_card_ids: Array[String] = []
var owned_tools: Array[String] = []


func _ready() -> void:
	load_data()


func start_new_run(shapes: Array[String]) -> void:
	stage_index = 0
	selected_shapes = shapes if not shapes.is_empty() else ["line", "square", "triangle", "circle"]
	shapes_chosen = true
	owned_card_ids.clear()
	owned_tools.clear()
	save_data()


func is_last_stage() -> bool:
	return stage_index >= GameAssets.enemy_list.size() - 1


func advance_stage() -> void:
	stage_index = mini(stage_index + 1, GameAssets.enemy_list.size() - 1)
	save_data()


func reset_progress() -> void:
	stage_index = 0
	save_data()


func add_ink(amount: int) -> void:
	ink_droplets = maxi(0, ink_droplets + amount)
	save_data()


func add_card(card_id_or_name: String) -> void:
	if card_id_or_name == "":
		return
	var card := CardDatabase.find_card(card_id_or_name)
	owned_card_ids.append(card.id if card != null else card_id_or_name)
	save_data()


func add_tool(tool_id: String) -> void:
	var def := DrawingToolDB.get_def(tool_id)
	if def.is_empty() or is_tool_maxed(tool_id):
		return
	owned_tools.append(tool_id)
	var evo := str(def.get("evolves_to", ""))
	if evo != "" and count_tool(tool_id) >= int(def["max_stack"]) and count_tool(evo) == 0:
		owned_tools.assign(owned_tools.filter(func(t: String) -> bool: return t != tool_id))
		owned_tools.append(evo)
	save_data()


func count_tool(tool_id: String) -> int:
	var n := 0
	for t in owned_tools:
		if t == tool_id:
			n += 1
	return n


func has_tool(tool_id: String) -> bool:
	return count_tool(tool_id) > 0


## Mengecek apakah tool sudah penuh ATAU sudah berevolusi (mencegah tool dasar drop ulang setelah evolusi).
func is_tool_maxed(tool_id: String) -> bool:
	var def := DrawingToolDB.get_def(tool_id)
	if def.is_empty():
		return true
	var evo := str(def.get("evolves_to", ""))
	if evo != "" and has_tool(evo):
		return true
	return count_tool(tool_id) >= int(def.get("max_stack", 99))


func save_data() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "stage", stage_index)
	cfg.set_value("progress", "shapes", selected_shapes)
	cfg.set_value("loot", "ink_droplets", ink_droplets)
	cfg.set_value("loot", "cards", owned_card_ids)
	cfg.set_value("loot", "tools", owned_tools)
	cfg.save(SAVE_PATH)


func load_data() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	stage_index = clampi(int(cfg.get_value("progress", "stage", 0)), 0, GameAssets.enemy_list.size() - 1)
	var saved_shapes: Array = cfg.get_value("progress", "shapes", [])
	if not saved_shapes.is_empty():
		selected_shapes.assign(saved_shapes)
	ink_droplets = int(cfg.get_value("loot", "ink_droplets", 0))
	owned_card_ids.assign(cfg.get_value("loot", "cards", []))
	owned_tools.assign(cfg.get_value("loot", "tools", []))
