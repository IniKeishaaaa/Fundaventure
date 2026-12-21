class_name RunInventory
extends RefCounted
## Isi inventory selama satu run: kartu (tanpa batas), drawing tool (slot terbatas), Ink Droplet.
## Di-reset setiap run baru / kalah (lihat RunState). Tidak menyimpan Pure Ink (progression permanen).

signal changed

enum ToolResult {
	ADDED,        # tool baru masuk slot kosong
	STACKED,      # stack tool yang sudah dimiliki bertambah
	EVOLVED,      # tool lama (stack penuh) diganti versi evolve di slot yang sama
	SLOTS_FULL,   # tidak ada slot kosong -> pemain harus mengganti salah satu tool
	MAXED,        # tool sudah dimiliki dan stack-nya penuh / tidak bisa di-stack
	INVALID,
}

var deck: Array[CardData] = []
var tool_order: Array[String] = []     # urutan slot (id tool)
var tool_stacks: Dictionary = {}       # id -> jumlah stack
var droplets := 0
var max_slots := 5


# ============================================================
# KARTU
# ============================================================
func add_card(card: CardData) -> void:
	if card == null:
		return
	deck.append(card.make_instance())
	changed.emit()


func remove_card(card: CardData) -> void:
	deck.erase(card)
	changed.emit()


## Salinan deck untuk satu battle (instance baru, supaya efek runtime tidak mengubah deck run).
func battle_deck() -> Array[CardData]:
	var list: Array[CardData] = []
	for c in deck:
		list.append(c.make_instance())
	return list


# ============================================================
# DRAWING TOOL
# ============================================================
func stacks(id: String) -> int:
	return int(tool_stacks.get(id, 0))


func has_tool(id: String) -> bool:
	return stacks(id) > 0


func used_slots() -> int:
	return tool_order.size()


func free_slots() -> int:
	return maxi(0, max_slots - used_slots())


func owned_tools() -> Array[DrawingToolData]:
	var list: Array[DrawingToolData] = []
	for id in tool_order:
		var t := DrawingToolDB.get_tool(id)
		if t != null:
			list.append(t)
	return list


## Tool dasar yang dimiliki dan sedang menahan tool evolve ini (null kalau tidak ada).
func base_of_evolved(evolved_id: String) -> DrawingToolData:
	for id in tool_order:
		var t := DrawingToolDB.get_tool(id)
		if t != null and t.evolves_to == evolved_id:
			return t
	return null


## Versi evolve yang bisa muncul: tool dasarnya dimiliki (berapa pun stack-nya).
## Hasil: Array of {"tool": DrawingToolData (versi evolve), "stacks": stack tool dasar}
func evolve_candidates() -> Array:
	var list: Array = []
	for id in tool_order:
		var t := DrawingToolDB.get_tool(id)
		if t == null or t.evolves_to == "":
			continue
		var evo := DrawingToolDB.get_tool(t.evolves_to)
		if evo != null and not has_tool(evo.id):
			list.append({"tool": evo, "stacks": stacks(id)})
	return list


## Cek tanpa mengubah apa pun: apa yang terjadi kalau tool ini diambil.
func check_tool(id: String) -> ToolResult:
	var t := DrawingToolDB.get_tool(id)
	if t == null:
		return ToolResult.INVALID
	if has_tool(id):
		return ToolResult.STACKED if stacks(id) < t.max_stack else ToolResult.MAXED
	# Versi evolve-nya sudah dimiliki -> versi biasa tidak bisa diambil lagi
	if t.evolves_to != "" and has_tool(t.evolves_to):
		return ToolResult.MAXED
	if t.is_evolved and base_of_evolved(id) != null:
		return ToolResult.EVOLVED
	if free_slots() <= 0:
		return ToolResult.SLOTS_FULL
	return ToolResult.ADDED


## Ambil tool. Kalau hasilnya SLOTS_FULL / MAXED, inventory tidak berubah
## (UI menawarkan replace_tool atau melewatkan tool).
func add_tool(id: String) -> ToolResult:
	var result := check_tool(id)
	match result:
		ToolResult.ADDED:
			tool_order.append(id)
			tool_stacks[id] = 1
		ToolResult.STACKED:
			tool_stacks[id] = stacks(id) + 1
		ToolResult.EVOLVED:
			var base := base_of_evolved(id)
			var idx := tool_order.find(base.id)
			tool_order[idx] = id
			tool_stacks.erase(base.id)
			tool_stacks[id] = 1
		_:
			return result
	changed.emit()
	return result


## Buang tool lama, masukkan tool baru di slot yang sama.
func replace_tool(old_id: String, new_id: String) -> bool:
	var idx := tool_order.find(old_id)
	if idx < 0 or DrawingToolDB.get_tool(new_id) == null or has_tool(new_id):
		return false
	tool_order[idx] = new_id
	tool_stacks.erase(old_id)
	tool_stacks[new_id] = 1
	changed.emit()
	return true


func remove_tool(id: String) -> void:
	tool_order.erase(id)
	tool_stacks.erase(id)
	changed.emit()


# ============================================================
# INK DROPLET
# ============================================================
func add_droplets(n: int) -> void:
	droplets = maxi(0, droplets + n)
	changed.emit()


func spend_droplets(n: int) -> bool:
	if n > droplets:
		return false
	droplets -= n
	changed.emit()
	return true
