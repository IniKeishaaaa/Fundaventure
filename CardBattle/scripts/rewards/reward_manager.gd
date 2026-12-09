class_name RewardManager
extends RefCounted
## Loot setelah battle (ink droplet + pilihan kartu + drawing tool).


static func roll_loot(enemy_index: int) -> Dictionary:
	LootStore.load_data()
	var tool_id := _roll_tool_id()
	var loot := {
		"ink": randi_range(1, 3) + enemy_index,   # musuh map lebih tinggi = ink droplet lebih banyak
		"tool": tool_id,
		"tool_name": DrawingToolDB.display_name(tool_id),
	}
	loot["tool_new"] = not LootStore.has_tool(tool_id)
	# 3 pilihan kartu random (jenis kartunya berbeda-beda)
	var unique: Array[CardData] = CardDatabase.all_cards()
	unique.shuffle()
	loot["card_choices"] = unique.slice(0, 3)
	return loot


# Ink droplet 100% pasti dapat dan langsung disimpan. Kartu & tool disimpan saat pemain mengambilnya di popup.
static func present(host: Control, loot: Dictionary, on_claimed: Callable) -> void:
	LootStore.add_ink(int(loot["ink"]))
	var popup := LootPopup.new()
	host.add_child(popup)
	popup.setup(loot)
	popup.claimed.connect(on_claimed)


# Pilih drawing tool random. Tool langka lebih jarang muncul, tool yang stack-nya penuh dilewati.
static func _roll_tool_id() -> String:
	var pool: Array[String] = []
	for id in DrawingToolDB.lootable():
		if LootStore.count_tool(id) >= int(DrawingToolDB.get_def(id)["max_stack"]):
			continue
		for i in maxi(1, 5 - int(DrawingToolDB.get_def(id)["rarity"])):   # rarity 1 = 4 tiket, rarity 3 = 2 tiket
			pool.append(id)
	if pool.is_empty():
		return ""
	return pool[randi() % pool.size()]
