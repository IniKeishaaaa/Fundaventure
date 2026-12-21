class_name DrawingToolManager
extends RefCounted
## Menjalankan efek drawing tool milik run selama battle.
## Definisi & angka tiap tool ada di res://data/drawing_tools/*.tres (DrawingToolData).

var bm: BattleManager
var inventory: RunInventory
var base_ink := 3
var boost_text := ""      # info boost tool gambar terakhir (untuk pesan)
var _off_played := 0      # kartu ofensif dipakai di turn ini (Drip Paint)
var _def_played := 0      # kartu defensif dipakai di turn ini (Fill Tool)
var _all_played := 0      # semua kartu dipakai di turn ini (tool ink combo)
var _undo_used := false   # Undo hanya sekali per turn


func _init(p_bm: BattleManager, p_inventory: RunInventory, p_base_ink := 3) -> void:
	bm = p_bm
	inventory = p_inventory
	base_ink = p_base_ink


func _tools_with(effect: DrawingToolData.Effect) -> Array[DrawingToolData]:
	var list: Array[DrawingToolData] = []
	for t in inventory.owned_tools():
		if t.effect == effect:
			list.append(t)
	return list


func _sum_value(effect: DrawingToolData.Effect) -> int:
	var total := 0
	for t in _tools_with(effect):
		total += t.value * inventory.stacks(t.id)
	return total


# Ink Bottle: + ink dasar per stack
func max_ink() -> int:
	return base_ink + _sum_value(DrawingToolData.Effect.BONUS_INK)


func reset_turn_counters() -> void:
	_off_played = 0
	_def_played = 0
	_all_played = 0
	_undo_used = false


# Swift Hand: tarik lebih banyak di turn pertama
func bonus_draw(turn: int) -> int:
	return _sum_value(DrawingToolData.Effect.FIRST_TURN_DRAW) if turn == 1 else 0


## Layering Brush: stack tambahan saat kartu memberi status ini.
func stack_bonus(key: String) -> int:
	var total := 0
	for t in _tools_with(DrawingToolData.Effect.STACK_AMPLIFY):
		if t.status_keys.has(key):
			total += t.value * inventory.stacks(t.id)
	return total


# Pencil / Pen: +dmg tiap serangan
func bonus_attack_damage() -> int:
	return _sum_value(DrawingToolData.Effect.ATTACK_BONUS)


# Tool yang aktif di awal turn pemain
func on_turn_start(turn: int) -> void:
	for t in inventory.owned_tools():
		match t.effect:
			DrawingToolData.Effect.NEW_INK, DrawingToolData.Effect.CLEANSE, DrawingToolData.Effect.SPRAY, \
					DrawingToolData.Effect.TURN_START_STACK:
				if t.interval_turns <= 1 or turn % t.interval_turns == 0:
					trigger(t)


## Tool gambar (Compass, Ruler, Triangle Ruler + versi Reinforced): peluang melipatgandakan
## efek kartu sesuai bentuk yang digambar. Mengembalikan pengali (1 = tidak aktif).
func roll_shape_boost(shape: String) -> int:
	boost_text = ""
	var best := 1
	var best_name := ""
	for t in _tools_with(DrawingToolData.Effect.SHAPE_BOOST):
		if not t.boosts_shape(shape):
			continue
		var n := inventory.stacks(t.id)
		var chance: float = t.boost_chance if t.is_evolved else t.boost_chance * n
		if randf() < chance and t.boost_mult > best:
			best = t.boost_mult
			best_name = t.display_name
	if best > 1:
		boost_text = "  x%d (%s)" % [best, best_name]
		bm.request_presentation("text", bm.player, "x%d %s" % [best, best_name])
	return best


## Hitung kartu yang dipakai: Drip Paint (kartu ofensif) & Fill Tool (kartu defensif) dalam satu turn.
func count_card(card: CardData) -> void:
	_all_played += 1
	for t in _tools_with(DrawingToolData.Effect.CARD_COMBO_INK):
		if t.combo_count > 0 and _all_played % t.combo_count == 0:
			trigger(t)
	if card.type == CardData.Type.OFFENSIVE:
		_off_played += 1
		for t in _tools_with(DrawingToolData.Effect.OFFENSIVE_COMBO):
			if t.combo_count > 0 and _off_played % t.combo_count == 0:
				trigger(t)
	elif card.type == CardData.Type.DEFENSIVE:
		_def_played += 1
		for t in _tools_with(DrawingToolData.Effect.DEFENSIVE_COMBO):
			if t.combo_count > 0 and _def_played % t.combo_count == 0:
				trigger(t)


## Jalankan efek tool. Kalau punya Undo, efek pertama yang aktif di turn ini terpicu sekali lagi.
func trigger(t: DrawingToolData) -> void:
	if bm.game_over or not inventory.has_tool(t.id):
		return
	if not _effect(t):
		return
	if not _undo_used and not _tools_with(DrawingToolData.Effect.UNDO).is_empty():
		_undo_used = true
		bm.request_presentation("text", bm.player, "Undo!")
		_effect(t)


## Mengembalikan true kalau efek benar-benar terjadi.
func _effect(t: DrawingToolData) -> bool:
	var p := bm.player
	var n := inventory.stacks(t.id)
	match t.effect:
		DrawingToolData.Effect.NEW_INK:
			bm.add_status(p, "new_ink", t.value * n)
			return true
		DrawingToolData.Effect.CLEANSE:
			var had := false
			for k in StatusManager.DEBUFF_KEYS:
				if p.stack(k) > 0:
					p.set_stack(k, 0)
					had = true
			if had:
				bm.request_presentation("text", p, t.display_name)
			return had
		DrawingToolData.Effect.SPRAY:
			for e in bm.alive_enemies():
				bm.add_status(e, "inked", t.value * n)
			return true
		DrawingToolData.Effect.OFFENSIVE_COMBO:
			var target := bm.current_target()
			if target == null:
				return false
			bm.request_presentation("text", p, t.display_name)
			bm.deal_damage(p, target, t.value * n)
			bm.check_end()
			return true
		DrawingToolData.Effect.DEFENSIVE_COMBO:
			bm.gain_shield(p, t.value * n)
			return true
		DrawingToolData.Effect.CARD_COMBO_INK:
			p.ink += t.value * n
			bm.request_presentation("text", p, "+%d Ink (%s)" % [t.value * n, t.display_name])
			return true
		DrawingToolData.Effect.TURN_START_STACK:
			var any := false
			for key in t.status_keys:
				bm.add_status(p, key, t.value * n)
				any = true
			return any
	return false
