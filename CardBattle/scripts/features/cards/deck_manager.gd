class_name DeckManager
extends RefCounted
## Semua tumpukan kartu dalam satu battle: draw pile, hand, discard pile, dan Fundalized pile.
## Deck diisi dari RunInventory (kartu milik run), jadi kartu loot otomatis ikut.

var draw_pile: Array[CardData] = []      # Card in deck
var hand: Array[CardData] = []           # Card in hand
var discard_pile: Array[CardData] = []   # Discard pile
var fundalized_pile: Array[CardData] = []   # Fundalized yang sudah dipakai di room ini (tidak kembali ke deck)
var max_hand := 15
var reshuffle_threshold := 0


func _init(p_max_hand := 15, p_reshuffle_threshold := 0) -> void:
	max_hand = p_max_hand
	reshuffle_threshold = p_reshuffle_threshold


func build_for_battle(cards: Array[CardData]) -> void:
	draw_pile = cards.duplicate()
	hand.clear()
	discard_pile.clear()
	fundalized_pile.clear()
	draw_pile.shuffle()


## Tarik kartu. Discard pile dikocok balik saat deck habis (atau sisa <= reshuffle_threshold).
func draw(count: int) -> Array[CardData]:
	var drawn: Array[CardData] = []
	for i in count:
		if draw_pile.size() <= reshuffle_threshold:
			recycle_discard()
		if draw_pile.is_empty():
			break
		var card: CardData = draw_pile.pop_back()
		if hand.size() < max_hand:
			hand.append(card)
			drawn.append(card)
		else:
			discard_pile.append(card)   # Tangan penuh: kartu langsung terbuang
	return drawn


func recycle_discard() -> void:
	if discard_pile.is_empty():
		return
	draw_pile.append_array(discard_pile)
	discard_pile.clear()
	draw_pile.shuffle()


# Akhir turn: kartu di tangan masuk discard, kecuali kartu Remained yang tetap di tangan.
func discard_hand_at_turn_end() -> void:
	var kept: Array[CardData] = []
	for c in hand:
		if c.remained:
			c.held_turns += 1
			c.ink_cost = maxi(0, c.base_cost - int(c.fx.get("held_cost", 0)) * c.held_turns)
			kept.append(c)
		else:
			c.reset_runtime()
			discard_pile.append(c)
	hand = kept


# Kartu yang sudah dimainkan: Fundalized masuk pile sendiri, sisanya ke discard.
func send_used(card: CardData) -> void:
	if card.fundalized:
		fundalized_pile.append(card)
	else:
		card.reset_runtime()
		discard_pile.append(card)


# Buang kartu-kartu tertentu dari tangan ke discard pile.
func discard_cards(cards: Array) -> void:
	for c in cards:
		hand.erase(c)
		c.reset_runtime()
		discard_pile.append(c)


func count_in_hand(t: CardData.Type) -> int:
	var n := 0
	for c in hand:
		if c.type == t:
			n += 1
	return n
