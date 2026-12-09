class_name DeckManager
extends RefCounted
## Semua tumpukan kartu: draw pile, hand, discard pile, dan Fundalized pile.

var draw_pile: Array[CardData] = []      # Card in deck
var hand: Array[CardData] = []           # Card in hand
var discard_pile: Array[CardData] = []   # Discard pile
var fundalized_pile: Array[CardData] = []   # Fundalized yang sudah dipakai di room ini (tidak kembali ke deck)


# Deck awal + kartu hasil loot dari battle sebelumnya, lalu dikocok.
func build_for_battle() -> void:
	draw_pile = CardDatabase.build_starter_deck()
	LootStore.load_data()
	for card_name in LootStore.cards:
		# Kartu baru supaya tiap kartu loot adalah objek sendiri. Nama yang sudah tidak ada diabaikan.
		var c := CardDatabase.find_by_name(card_name)
		if c != null:
			draw_pile.append(c)
	draw_pile.shuffle()


# Aturan: kalau sisa deck <= 5, discard pile balik ke deck lalu dikocok.
func draw(count: int) -> Array[CardData]:
	var drawn: Array[CardData] = []
	if draw_pile.size() <= BattleConfig.RESHUFFLE_THRESHOLD:
		recycle_discard()
	for i in count:
		if draw_pile.is_empty():
			recycle_discard()
			if draw_pile.is_empty():
				break
		var card: CardData = draw_pile.pop_back()
		if hand.size() < BattleConfig.MAX_HAND:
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
