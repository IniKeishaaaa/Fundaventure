class_name PlayerBattleData
extends Combatant
## Data pemain selama satu battle. HP diambil dari RunState dan dikembalikan saat battle selesai.

var ink := 3
var passive_counter_turn := 0   # kartu Fundalized "Balas Tetap": +1 Counter tiap akhir turn kalau punya shield
var passive_counter_hit := 0    # kartu Fundalized "Balas Dendam": +1 Counter tiap kena hit
var passive_piercing_turn := 0  # kartu Fundalized "Tajam Abadi": + Piercing tiap awal turn
## Pasif kartu Fundalized lain (awal turn): shield_each_turn, new_ink_each_turn, fortified_each_turn,
## vulnerable_all_each_turn (Rentan ke semua musuh). key -> jumlah
var passives := {}


func _init(p_hp: int = 100, p_max_hp: int = 100, p_ink: int = 3) -> void:
	display_name = "Nira"
	max_hp = maxi(1, p_max_hp)
	hp = clampi(p_hp, 1, max_hp)
	ink = p_ink


func is_player() -> bool:
	return true
