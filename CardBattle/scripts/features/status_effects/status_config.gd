@tool
class_name StatusConfig
extends Resource
## Angka status effect (res://data/status_config.tres). Aturan mengikuti GDD tab "Breakdown status effect".

## Piercing: tiap serangan mengabaikan shield target dan memakai 1 stack
@export var piercing_per_attack: int = 1
## Fortified Shield: selama masih punya shield, damage yang diterima berkurang segini (0.5 = 50%).
## Tiap pukulan yang dikurangi memakai 1 stack
@export_range(0.0, 1.0) var fortified_reduction: float = 0.5
## Counter Atk: damage diterima x persen ini x stack, dibalas setelah turn lawan selesai. Semua stack habis
@export_range(0.0, 2.0) var counter_percent: float = 0.25
## New Ink: heal per stack di awal turn berikutnya (stack habis)
@export var new_ink_heal: int = 5
## Inked: damage yang diberikan -persen ini per stack
@export_range(0.0, 1.0) var inked_percent: float = 0.05
## Dried Ink: shield yang didapat -persen ini per stack
@export_range(0.0, 1.0) var dried_percent: float = 0.05
## Batas maksimal pengurangan Inked / Dried Ink (0.5 = paling banyak -50%)
@export_range(0.0, 1.0) var debuff_cap: float = 0.5
## Inked / Dried Ink berkurang segini tiap akhir turn pemiliknya (0 = bertahan sampai battle selesai)
@export var debuff_decay_per_turn: int = 0
