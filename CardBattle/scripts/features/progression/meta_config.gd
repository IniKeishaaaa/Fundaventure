@tool
class_name MetaConfig
extends Resource
## Angka progression permanen (res://data/meta_config.tres): cara Pure Ink didapat & harga upgrade.

@export_group("Pure Ink per run")
## Tiap masuk ke sebuah room di map
@export var per_room_entered: int = 2
## Menang battle room normal / elite / boss
@export var normal_battle_win: int = 5
@export var elite_battle_win: int = 15
@export var boss_battle_win: int = 50

@export_group("Upgrade Max HP")
## + HP per level upgrade
@export var max_hp_per_level: int = 10
@export var max_hp_max_level: int = 10
## Harga level pertama, lalu naik sebesar cost_step tiap level: 30, 45, 60, ...
@export var max_hp_cost_base: int = 30
@export var max_hp_cost_step: int = 15


func max_hp_cost(current_level: int) -> int:
	return max_hp_cost_base + max_hp_cost_step * current_level
