class_name RoomOptionRunner
extends RefCounted
## Menjalankan RoomOption: mengubah inventory / HP dan mengisi "bundle" untuk RewardPopup.
## apply() adalah coroutine karena beberapa efek meminta pemain memilih kartu / tool dulu.

const HIGH_RARITY_WEIGHTS := [0, 25, 50, 25]


static func new_bundle(title: String) -> Dictionary:
	return {"title": title, "droplets": 0, "granted": [], "groups": []}


## Opsi ini masuk akal untuk kondisi pemain sekarang?
static func is_available(o: RoomOption) -> bool:
	var inv := RunState.inventory
	match o.effect:
		RoomOption.Effect.REMOVE_CARD, RoomOption.Effect.REMOVE_CARD_GET_TWO:
			return inv.deck.size() > 1
		RoomOption.Effect.SWAP_TOOL, RoomOption.Effect.REMOVE_TOOL:
			return inv.used_slots() > 0
		RoomOption.Effect.ADD_FUNDALIZED:
			return not _cards_without(inv, "fundalized").is_empty()
		RoomOption.Effect.ADD_REMAINED:
			return not _cards_without(inv, "remained").is_empty()
		RoomOption.Effect.RANDOM_TOOL, RoomOption.Effect.PICK_TOOL:
			return not _tool_pool(inv).is_empty()
		RoomOption.Effect.RANDOM_EVOLVED_TOOL:
			return not _evolved_pool(inv).is_empty()
		RoomOption.Effect.HEAL_PERCENT:
			return true
	return true


## Jalankan satu opsi. host = Control tempat popup pilih kartu/tool ditampilkan.
static func apply(o: RoomOption, host: Control, bundle: Dictionary) -> void:
	var inv := RunState.inventory
	match o.effect:
		RoomOption.Effect.RANDOM_CARD:
			_give_random_cards(bundle, o.amount)
		RoomOption.Effect.RANDOM_TOOL:
			_give_random_tools(bundle, o.amount)
		RoomOption.Effect.PICK_CARD:
			var w: PackedInt32Array = PackedInt32Array(HIGH_RARITY_WEIGHTS) if o.high_rarity else RunState.config().rarity_weights
			(bundle["groups"] as Array).append({"kind": "card", "choices": RewardManager.roll_cards(o.choices, w),
				"picks": o.picks, "label": "Kartu"})
		RoomOption.Effect.PICK_TOOL:
			var tools := RewardManager.roll_tools(o.choices, inv, RunState.shapes)
			if not tools.is_empty():
				(bundle["groups"] as Array).append({"kind": "tool", "choices": tools, "picks": o.picks, "label": "Drawing Tool"})
		RoomOption.Effect.REMOVE_CARD:
			await _remove_card(host, bundle)
		RoomOption.Effect.REMOVE_CARD_GET_TWO:
			await _remove_card(host, bundle)
			_give_random_cards(bundle, o.amount)
		RoomOption.Effect.SWAP_TOOL:
			await _remove_tool(host, bundle, "Pilih drawing tool yang ditukar")
			var tools := RewardManager.roll_tools(o.choices, inv, RunState.shapes)
			if not tools.is_empty():
				(bundle["groups"] as Array).append({"kind": "tool", "choices": tools, "picks": 1, "label": "Drawing Tool baru"})
		RoomOption.Effect.REMOVE_TOOL:
			await _remove_tool(host, bundle, "Pilih drawing tool yang dihapus")
		RoomOption.Effect.REPLACE_ALL_CARDS:
			var n := inv.deck.size()
			inv.deck.clear()
			for c in RewardManager.roll_cards_any(n):
				inv.add_card(c)
			(bundle["granted"] as Array).append("Semua %d kartu ditukar dengan kartu acak" % n)
		RoomOption.Effect.ADD_FUNDALIZED:
			var list := _cards_without(inv, "fundalized")
			if not list.is_empty():
				var c: CardData = list[randi() % list.size()]
				c.fundalized = true
				(bundle["granted"] as Array).append("%s sekarang Fundalized (sekali per battle)" % c.display_name)
		RoomOption.Effect.ADD_REMAINED:
			var list := _cards_without(inv, "remained")
			if not list.is_empty():
				var c: CardData = list[randi() % list.size()]
				c.remained = true
				(bundle["granted"] as Array).append("%s sekarang Remained (tetap di tangan)" % c.display_name)
		RoomOption.Effect.GAIN_DROPLETS:
			inv.add_droplets(o.amount)
			bundle["droplets"] = int(bundle["droplets"]) + o.amount
		RoomOption.Effect.LOSE_DROPLETS:
			var lost := mini(o.amount, inv.droplets)
			inv.add_droplets(-lost)
			bundle["droplets"] = int(bundle["droplets"]) - lost
		RoomOption.Effect.LOSE_HP_PERCENT:
			var before := RunState.hp
			RunState.hp = maxi(1, RunState.hp - roundi(RunState.max_hp * o.amount / 100.0))
			(bundle["granted"] as Array).append("Kehilangan %d HP (%d/%d)" % [before - RunState.hp, RunState.hp, RunState.max_hp])
		RoomOption.Effect.HEAL_PERCENT:
			var healed := RunState.heal(roundi(RunState.max_hp * o.amount / 100.0))
			(bundle["granted"] as Array).append("Pulih %d HP (%d/%d)" % [healed, RunState.hp, RunState.max_hp])
		RoomOption.Effect.RANDOM_EVOLVED_TOOL:
			var pool := _evolved_pool(inv)
			if not pool.is_empty():
				_give_tool(bundle, pool[randi() % pool.size()])


# ============================================================
# Helper
# ============================================================
static func _give_random_cards(bundle: Dictionary, n: int) -> void:
	for c in RewardManager.roll_cards_any(n):
		RunState.inventory.add_card(c)
		(bundle["granted"] as Array).append("Kartu: %s (%s)" % [c.display_name, Rarity.label(c.rarity)])


static func _give_random_tools(bundle: Dictionary, n: int) -> void:
	for i in n:
		var pool := _tool_pool(RunState.inventory)
		if pool.is_empty():
			return
		_give_tool(bundle, Rarity.pick_weighted(pool, RunState.config().rarity_weights))


## Tool masuk langsung kalau bisa. Slot penuh -> jadi pilihan di popup (pemain memilih tool yang dibuang).
static func _give_tool(bundle: Dictionary, t: DrawingToolData) -> void:
	var r := RunState.inventory.add_tool(t.id)
	match r:
		RunInventory.ToolResult.ADDED, RunInventory.ToolResult.STACKED:
			(bundle["granted"] as Array).append("Drawing Tool: %s" % t.display_name)
		RunInventory.ToolResult.EVOLVED:
			(bundle["granted"] as Array).append("Drawing Tool evolve: %s" % t.display_name)
		RunInventory.ToolResult.SLOTS_FULL:
			(bundle["groups"] as Array).append({"kind": "tool", "choices": [t], "picks": 1, "label": "Drawing Tool (slot penuh)"})


static func _tool_pool(inv: RunInventory) -> Array:
	var pool: Array = []
	for t in DrawingToolDB.lootable(RunState.shapes):
		var r := inv.check_tool(t.id)
		if r != RunInventory.ToolResult.MAXED and r != RunInventory.ToolResult.INVALID:
			pool.append(t)
	return pool


static func _evolved_pool(inv: RunInventory) -> Array:
	var pool: Array = []
	for t in DrawingToolDB.all_tools():
		if t.is_evolved and t.matches_shapes(RunState.shapes) and not inv.has_tool(t.id):
			pool.append(t)
	return pool


static func _cards_without(inv: RunInventory, flag: String) -> Array:
	var list: Array = []
	for c in inv.deck:
		if not bool(c.get(flag)):
			list.append(c)
	return list


static func _remove_card(host: Control, bundle: Dictionary) -> void:
	var inv := RunState.inventory
	if inv.deck.size() <= 1:
		return
	var popup := CardPickPopup.new()
	host.add_child(popup)
	popup.setup("Pilih 1 kartu yang dihapus dari deck", inv.deck, 1)
	var chosen: Array = await popup.picked
	for c in chosen:
		inv.remove_card(c)
		(bundle["granted"] as Array).append("Dihapus: %s" % (c as CardData).display_name)


static func _remove_tool(host: Control, bundle: Dictionary, title: String) -> void:
	var inv := RunState.inventory
	if inv.used_slots() == 0:
		return
	var popup := ToolPickPopup.new()
	host.add_child(popup)
	popup.setup(title, inv.owned_tools(), inv)
	var t: DrawingToolData = await popup.picked
	if t != null:
		inv.remove_tool(t.id)
		(bundle["granted"] as Array).append("Dihapus: %s" % t.display_name)
