class_name DrawingToolManager
extends RefCounted
## Efek drawing tool (Ink Bottle, Compass, Ruler, Drip Paint, Fill Tool, Pencil, dll).
## Daftar & definisi tool ada di drawing_tool_db.gd, angka efek di BattleConfig.

var bm: BattleManager
var boost_text := ""      # info boost tool gambar terakhir (untuk pesan)
var _off_played := 0      # jumlah kartu ofensif dipakai di turn ini (Drip Paint)
var _def_played := 0      # jumlah kartu defensif dipakai di turn ini (Fill Tool)


func _init(p_bm: BattleManager) -> void:
	bm = p_bm


# Ink Bottle: +1 ink poin per stack
func max_ink() -> int:
	return BattleConfig.BASE_INK + LootStore.count_tool("ink_bottle")


func reset_turn_counters() -> void:
	_off_played = 0
	_def_played = 0


# Swift Hand: tarik lebih banyak di turn pertama
func bonus_draw(turn: int) -> int:
	return LootStore.count_tool("swift_hand") if turn == 1 else 0


# Pencil / Pen: +dmg tiap serangan
func bonus_attack_damage() -> int:
	return LootStore.count_tool("pencil") * BattleConfig.TOOL_PENCIL_DMG \
		+ LootStore.count_tool("pen") * BattleConfig.TOOL_PEN_DMG


# Tool yang aktif di awal turn
func on_turn_start(turn: int) -> void:
	if Engine.is_editor_hint():
		return
	trigger("new_ink_bottle")
	if turn % 2 == 0:
		trigger("eraser")
		trigger("spray_paint")


# Tool gambar (Compass, Ruler, Triangle Ruler): peluang melipatgandakan efek kartu sesuai bentuk yang digambar.
# Mengembalikan pengali (1 = tidak aktif). Teks info disimpan di boost_text.
func roll_shape_boost(shape: String) -> int:
	boost_text = ""
	var best := 1
	var best_name := ""
	for id in DrawingToolDB.TOOLS:
		var def: Dictionary = DrawingToolDB.TOOLS[id]
		var n := LootStore.count_tool(id)
		if n <= 0 or not def.has("shapes") or not (def["shapes"] as Array).has(shape):
			continue
		var stacks: float = 1.0 if def.get("evolved", false) else float(n)
		var chance: float = float(def["boost_chance"]) * stacks
		if randf() < chance and int(def["boost_mult"]) > best:
			best = int(def["boost_mult"])
			best_name = str(def["name"])
	if best > 1:
		boost_text = "  x%d (%s)" % [best, best_name]
		bm.request_presentation("text", "player", "x%d %s" % [best, best_name])
	return best


# Hitung kartu yang dipakai: Drip Paint (3 ofensif) dan Fill Tool (3 defensif) dalam satu turn
func count_card(card: CardData) -> void:
	if card.type == CardData.Type.OFFENSIVE:
		_off_played += 1
		if _off_played >= BattleConfig.TOOL_COMBO_COUNT:
			_off_played = 0
			trigger("drip_paint")
	elif card.type == CardData.Type.DEFENSIVE:
		_def_played += 1
		if _def_played >= BattleConfig.TOOL_COMBO_COUNT:
			_def_played = 0
			trigger("fill_tool")


# Jalankan efek tool. Kalau punya Undo, efek yang bisa diulang terpicu sekali lagi.
func trigger(id: String) -> void:
	if LootStore.count_tool(id) <= 0 or bm.game_over:
		return
	_effect(id)
	if BattleConfig.TOOL_REPEATABLE.has(id) and LootStore.count_tool("undo") > 0:
		_effect(id)


func _effect(id: String) -> void:
	var p := bm.player
	var e := bm.enemy
	var n := mini(LootStore.count_tool(id), int(DrawingToolDB.get_def(id).get("max_stack", 99)))
	match id:
		"new_ink_bottle":
			p.add_stack("new_ink", n)
		"eraser":
			if p.stack("inked") > 0 or p.stack("dried") > 0:
				p.set_stack("inked", 0)
				p.set_stack("dried", 0)
				bm.request_presentation("text", "player", "Eraser")
		"spray_paint":
			e.add_stack("inked", n)
			bm.request_presentation("text", "enemy", "+%d Inked" % n)
		"drip_paint":
			bm.damage_enemy(BattleConfig.TOOL_DRIP_DMG * n)
			bm.check_end()
		"fill_tool":
			bm.gain_shield(BattleConfig.TOOL_FILL_SHIELD * n)
