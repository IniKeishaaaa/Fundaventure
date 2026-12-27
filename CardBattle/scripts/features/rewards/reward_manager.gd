class_name RewardManager
extends RefCounted
## Undian reward setelah battle (GDD tab Breakdown Room) dan undian item untuk shop.
## Rarity menentukan peluang muncul (bobot di data/run_config.tres, bisa ditimpa per room).
##
## Hasil roll_battle_reward():
##   droplets     : int
##   card_choices : Array[CardData] (template, pemain memilih card_picks buah)
##   card_picks   : int
##   tool_choices : Array[DrawingToolData]
##   tool_picks   : int


static func roll_battle_reward(room: RoomConfig, inventory: RunInventory, shapes: Array) -> Dictionary:
	var cfg := RunState.config()
	var reward := {
		"droplets": 0, "card_choices": [], "card_picks": 0, "tool_choices": [], "tool_picks": 0,
	}
	if not room.gives_reward:
		return reward
	reward["droplets"] = randi_range(room.droplets_min, maxi(room.droplets_min, room.droplets_max))
	var card_weights := room.card_rarity_weights if not room.card_rarity_weights.is_empty() else cfg.rarity_weights
	reward["card_choices"] = roll_cards(room.card_choices, card_weights)
	reward["card_picks"] = mini(room.card_picks, reward["card_choices"].size())
	if randf() < room.tool_chance:
		var tools := roll_tools(room.tool_choices, inventory, shapes)
		if randf() < room.evolved_tool_chance:
			_insert_random_evolved(tools, inventory, shapes)
		reward["tool_choices"] = tools
		reward["tool_picks"] = mini(room.tool_picks, tools.size())
	return reward


## Kartu bertema paket yang dicentang di awal run punya bobot x (1 + PACK_THEME_BIAS).
## 1.5 = 2.5x lebih sering. Paket "ofensif" juga menarik semua kartu serangan.
const PACK_THEME_BIAS := 1.5
const THEME_KEYS := {
	"benteng": ["shield", "held_shield", "fortified", "counter", "shield_per_fortified", "shield_per_offensive_card",
		"shield_per_enemy", "dmg_from_shield", "dmg_per_fortified", "dmg_per_shield_card", "counter_release",
		"double_counter", "consume_counter", "dmg_per_counter", "fortified_if_shield", "shield_tax",
		"shield_each_turn", "fortified_each_turn", "counter_each_turn", "counter_on_hit"],
	"ofensif": ["piercing", "dmg_per_piercing", "full_pierce", "consume_all_piercing", "shield_per_piercing",
		"piercing_each_turn", "hits", "held_dmg", "dmg_mult_below_half"],
	"defensif": ["new_ink", "heal", "lifesteal", "ink", "hp_cost", "new_ink_to_ink", "ink_per_discard",
		"new_ink_low_hp", "new_ink_each_turn", "ink_each_turn", "draw"],
	"debuff": ["inked", "dried", "vulnerable", "detonate", "double_debuffs", "dmg_per_debuff", "dmg_per_inked",
		"dmg_per_dried", "vulnerable_all_each_turn"],
}


## Tema kartu (benteng / ofensif / defensif / debuff) dari efeknya.
static func card_themes(card: CardData) -> Array:
	var out: Array = []
	var keys: Array = card.fx.keys()
	if card.fx.has("passive"):
		keys.append(str(card.fx["passive"]))
	for theme in THEME_KEYS:
		for k in THEME_KEYS[theme]:
			if keys.has(k):
				out.append(theme)
				break
	if card.type == CardData.Type.OFFENSIVE and not out.has("ofensif"):
		out.append("ofensif")
	if card.type == CardData.Type.DEBUFF and not out.has("debuff"):
		out.append("debuff")
	return out


## Tema dari paket yang dipakai run ini ("ofensif_advance" -> "ofensif").
static func run_themes() -> Array:
	var out: Array = []
	for id in RunState.deck_packs:
		var t := str(id).trim_suffix("_advance")
		if not out.has(t):
			out.append(t)
	return out


## `count` kartu berbeda, diundi berdasarkan rarity x tema paket pilihan.
static func roll_cards(count: int, weights: PackedInt32Array = PackedInt32Array()) -> Array:
	if weights.is_empty():
		weights = RunState.config().rarity_weights
	var themes := run_themes()
	if themes.is_empty():
		return Rarity.pick_many(CardDatabase.all_templates(), count, weights)
	var pool: Array = CardDatabase.all_templates().duplicate()
	var out: Array = []
	while out.size() < count and not pool.is_empty():
		var total := 0.0
		var w: Array = []
		for c in pool:
			var base := float(weights[clampi(c.rarity, 0, weights.size() - 1)])
			var fits := false
			for t in card_themes(c):
				if themes.has(t):
					fits = true
					break
			var x := base * (1.0 + PACK_THEME_BIAS if fits else 1.0)
			w.append(x)
			total += x
		if total <= 0.0:
			break
		var roll := randf() * total
		var idx := pool.size() - 1
		for i in pool.size():
			roll -= w[i]
			if roll <= 0.0:
				idx = i
				break
		out.append(pool[idx])
		pool.remove_at(idx)
	return out


## `count` kartu acak (boleh sama), diundi berdasarkan rarity. Untuk hadiah "dapat kartu random".
static func roll_cards_any(count: int, weights: PackedInt32Array = PackedInt32Array()) -> Array:
	if weights.is_empty():
		weights = RunState.config().rarity_weights
	var pool := CardDatabase.all_templates()
	var out: Array = []
	for i in count:
		out.append(Rarity.pick_weighted(pool, weights))
	return out


## `count` drawing tool berbeda untuk ditawarkan.
## - Hanya tool yang cocok dengan pola gambar run ini (Compass hanya kalau lingkaran dipilih, dst).
## - Tool yang stack-nya sudah penuh / tidak bisa di-stack dan sudah dimiliki tidak ditawarkan.
## - Versi evolve punya peluang ikut ditawarkan selama tool dasarnya dimiliki:
##   evolve_chance_per_stack (run_config.tres) x jumlah stack. 1 stack = 15%, 5 stack = 75%.
static func roll_tools(count: int, inventory: RunInventory, shapes: Array) -> Array:
	var offers: Array = []
	var per_stack := RunState.config().evolve_chance_per_stack
	for c in inventory.evolve_candidates():
		if offers.size() < count and randf() < minf(1.0, per_stack * int(c["stacks"])):
			offers.append(c["tool"])
	var pool: Array = []
	for t in DrawingToolDB.lootable(shapes):
		var r := inventory.check_tool(t.id)
		if r == RunInventory.ToolResult.MAXED or r == RunInventory.ToolResult.INVALID:
			continue
		if not offers.has(t):
			pool.append(t)
	offers.append_array(Rarity.pick_many(pool, count - offers.size(), RunState.config().rarity_weights))
	return offers


static func _insert_random_evolved(tools: Array, inventory: RunInventory, shapes: Array) -> void:
	var evolved: Array = []
	for t in DrawingToolDB.all_tools():
		if t.is_evolved and t.matches_shapes(shapes) and not inventory.has_tool(t.id) and not tools.has(t):
			evolved.append(t)
	if evolved.is_empty():
		return
	var pick = evolved[randi() % evolved.size()]
	if tools.is_empty():
		tools.append(pick)
	else:
		tools[tools.size() - 1] = pick


static func price_of(item: Resource) -> int:
	var p := int(item.get("price"))
	return p if p > 0 else RunState.config().price_for_rarity(int(item.get("rarity")))
