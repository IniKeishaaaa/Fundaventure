@tool
class_name RoomConfig
extends Resource
## Aturan satu tipe battle room (res://data/rooms/*.tres): musuh yang muncul, kesulitan gambar, reward.
## Sistem map/room lengkap dikerjakan sprint lain; untuk sekarang pemain memilih room setelah tiap battle.

enum Type { NORMAL, ELITE, BOSS }

@export var type: Type = Type.NORMAL
@export var display_name: String = "Battle"
@export_multiline var description: String = ""

@export_group("Musuh")
@export var boss_count: int = 0
@export var elite_count: int = 0
@export var normal_min: int = 1
@export var normal_max: int = 2
## Peluang +1 musuh normal tambahan (GDD elite room: kadang 1 elite + 2 normal)
@export_range(0.0, 1.0) var extra_normal_chance: float = 0.0
## Setelah Elite dikalahkan: jumlah musuh normal diganti angka ini (-1 = tidak berubah)
@export var post_elite_normal_min: int = -1
@export var post_elite_normal_max: int = -1
## Setelah Elite: peluang +1 musuh normal tambahan
@export_range(0.0, 1.0) var post_elite_extra_chance: float = 0.0

@export_group("Gambar")
## Toleransi jarak goresan dari garis panduan (persen ukuran bentuk). Makin kecil = makin sulit
@export_range(0.05, 0.5) var drawing_tolerance: float = 0.24

@export_group("Reward")
@export var gives_reward: bool = true
@export var droplets_min: int = 100
@export var droplets_max: int = 100
@export var card_choices: int = 3
@export var card_picks: int = 1
## Bobot rarity kartu khusus room ini. Kosong = pakai rarity_weights di run_config.tres
@export var card_rarity_weights: PackedInt32Array = []
## Peluang reward drawing tool muncul (1.0 = selalu)
@export_range(0.0, 1.0) var tool_chance: float = 0.5
@export var tool_choices: int = 3
@export var tool_picks: int = 1
## Peluang salah satu pilihan tool diganti tool evolve acak (GDD elite: chance sangat kecil)
@export_range(0.0, 1.0) var evolved_tool_chance: float = 0.0
## Heal setelah menang (persen max HP, 0 = tidak)
@export_range(0.0, 1.0, 0.01) var heal_percent_reward: float = 0.0
