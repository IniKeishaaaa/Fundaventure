@tool
class_name RunConfig
extends Resource
## Angka dasar satu run (res://data/run_config.tres). Ubah di Inspector untuk balancing.

@export_group("Player")
@export var player_max_hp: int = 300
## Ink poin dasar. Kalau ink pemain di bawah angka ini, awal turn di-reset ke angka ini.
## Kalau di atasnya (misal dari kartu +ink), sisa ink tetap terbawa.
@export var base_ink: int = 3
@export var draw_per_turn: int = 5
@export var max_hand: int = 15
## Discard pile dikocok balik ke deck saat sisa kartu di deck <= angka ini (0 = saat habis)
@export var reshuffle_threshold: int = 0

@export_group("Skala musuh")
## Pengali HP & shield musuh per kategori. Angka di data/enemies/*.tres tetap sama dengan tabel GDD;
## skala ini dipakai untuk balancing cepat tanpa mengubah tiap monster. 1.0 = angka GDD apa adanya.
@export_range(0.05, 3.0, 0.01) var normal_hp_scale: float = 1.0
@export_range(0.05, 3.0, 0.01) var elite_hp_scale: float = 1.0
@export_range(0.05, 3.0, 0.01) var boss_hp_scale: float = 1.0
## Pengali damage serangan musuh per kategori. 1.0 = angka GDD apa adanya.
@export_range(0.05, 3.0, 0.01) var normal_damage_scale: float = 1.0
@export_range(0.05, 3.0, 0.01) var elite_damage_scale: float = 1.0
@export_range(0.05, 3.0, 0.01) var boss_damage_scale: float = 1.0

@export_group("Inventory")
## Slot drawing tool. Tool yang di-stack tetap memakai 1 slot
@export var tool_slots: int = 5
@export var starting_droplets: int = 0
## Deck awal run (boleh berisi kartu yang sama berkali-kali)
@export var starter_deck: Array[CardData] = []
## Paket deck tambahan yang bisa dicentang di menu sebelum run (tiap paket menambah kartunya ke deck awal)
@export var deck_packs: Array[DeckPack] = []

## Peluang versi evolve drawing tool muncul di reward/shop, per stack tool dasarnya (0.15 = 15%)
@export_range(0.0, 1.0) var evolve_chance_per_stack: float = 0.15

@export_group("Rarity")
## Bobot peluang muncul per rarity [Common, Uncommon, Rare, Epic] untuk reward & shop
@export var rarity_weights: PackedInt32Array = [60, 25, 12, 3]
## Harga default per rarity [Common, Uncommon, Rare, Epic] kalau item tidak punya harga sendiri
@export var rarity_prices: PackedInt32Array = [100, 175, 200, 300]


func hp_scale(category: int) -> float:
	return [normal_hp_scale, elite_hp_scale, boss_hp_scale][clampi(category, 0, 2)]


func damage_scale(category: int) -> float:
	return [normal_damage_scale, elite_damage_scale, boss_damage_scale][clampi(category, 0, 2)]


## Semua skala diset ke angka yang sama (dipakai test aturan).
func set_all_scales(hp: float, dmg: float) -> void:
	normal_hp_scale = hp; elite_hp_scale = hp; boss_hp_scale = hp
	normal_damage_scale = dmg; elite_damage_scale = dmg; boss_damage_scale = dmg


func price_for_rarity(r: int) -> int:
	return rarity_prices[r] if r >= 0 and r < rarity_prices.size() else 100
