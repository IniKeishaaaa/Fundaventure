class_name BattleManager
extends RefCounted
## Pusat state & aturan battle: menyimpan player, musuh, deck, dan aksi dasar
## (damage, shield, cek menang/kalah, buang kartu). Presentation dikirim lewat signal.

signal battle_ended(won: bool)
signal state_changed          # minta UI di-refresh
signal presentation_requested(event_name: String, target: String, payload: Variant)

var player: PlayerBattleData
var enemy: EnemyInstance
var deck: DeckManager
var game_over := false
# Fungsi (title: String, count: int) -> Array untuk memilih kartu dari tangan (popup). Diisi controller.
var pick_handler := Callable()


func _init(p_player: PlayerBattleData, p_enemy: EnemyInstance, p_deck: DeckManager) -> void:
	player = p_player
	enemy = p_enemy
	deck = p_deck


func damage_enemy(amount: int) -> void:
	# Piercing mengabaikan perisai musuh. Saat ini musuh belum punya shield, jadi dmg langsung ke HP.
	enemy.hp = maxi(0, enemy.hp - amount)
	request_presentation("hit", "enemy", amount)   # VFX ditangani adapter presentasi


func gain_shield(amount: int) -> void:
	player.block += amount
	request_presentation("shield", "player", amount)


func request_presentation(event_name: String, target: String, payload: Variant = null) -> void:
	presentation_requested.emit(event_name, target, payload)


func check_end() -> void:
	if game_over:
		return
	if enemy.hp <= 0:
		game_over = true
		battle_ended.emit(true)
	elif player.hp <= 0:
		game_over = true
		battle_ended.emit(false)


# Popup pilih kartu dari tangan. Mengembalikan kartu yang dipilih.
func pick_from_hand(title_text: String, count: int) -> Array:
	var chosen: Array = await pick_handler.call(title_text, count)
	return chosen


# Buang n kartu dari tangan. Kalau kartu di tangan <= n, semuanya langsung dibuang.
# Mengembalikan jumlah kartu yang dibuang.
func discard_from_hand(n: int) -> int:
	n = mini(n, deck.hand.size())
	if n <= 0:
		return 0
	var chosen: Array
	if deck.hand.size() <= n:
		chosen = deck.hand.duplicate()
	else:
		chosen = await pick_from_hand("Buang %d kartu" % n, n)
	deck.discard_cards(chosen)
	state_changed.emit()
	return chosen.size()
