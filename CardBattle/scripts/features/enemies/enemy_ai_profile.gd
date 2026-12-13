@tool
class_name EnemyAIProfile
extends Resource
## Aturan AI satu kategori musuh (normal / elite / boss). Semua angka bisa diubah di Inspector.
##
## Alur (GDD tab Breakdown Enemy):
## - Tiap turn musuh melakukan beberapa aksi (normal: 2, elite: 2-3).
## - Ofensif: pemain HP penuh -> lebih sering serangan kuat; HP pemain makin tipis -> lebih sering light atk.
## - Defensif: hanya saat HP musuh di bawah `defensive_hp_threshold`, dan hanya kalau punya aksi defensif.
## - Spesial (buff/debuff/summon): peluang kecil `special_chance`, hanya kalau punya aksi spesial.

@export_range(1, 5) var min_actions: int = 2
@export_range(1, 5) var max_actions: int = 2
## Peluang tambahan +1 aksi (di atas max_actions tidak berlaku, ini dipakai di dalam rentang min-max)
@export_range(0.0, 1.0) var extra_action_chance: float = 0.0

@export_group("Defensif")
## Aksi defensif boleh dipakai saat HP musuh <= persen ini (0.5 = 50%)
@export_range(0.0, 1.0) var defensive_hp_threshold: float = 0.5
## Peluang memilih defensif di tiap slot aksi (saat syarat HP terpenuhi)
@export_range(0.0, 1.0) var defensive_chance: float = 0.5
## Maksimal aksi defensif per turn
@export var max_defensive_per_turn: int = 1

@export_group("Spesial")
@export_range(0.0, 1.0) var special_chance: float = 0.3
@export var max_special_per_turn: int = 1

@export_group("Pemilihan tier serangan")
## Bobot tier [light, medium, heavy] saat HP pemain PENUH
@export var tier_weights_full_hp: PackedInt32Array = [1, 3, 0]
## Bobot tier [light, medium, heavy] saat HP pemain hampir HABIS. Di antaranya dihitung bertahap
@export var tier_weights_low_hp: PackedInt32Array = [3, 1, 0]
