@tool
class_name StatusConfig
extends Resource
## Angka status effect (res://data/status_config.tres). Semua status bersifat FLAT (angka tetap per stack),
## bukan persen, kecuali tembus shield Piercing.

@export_group("Piercing (buff)")
## +damage tiap pukulan per stack Piercing (stack bertahan sampai battle selesai)
@export var piercing_damage_per_stack: int = 1
## Bagian damage yang menembus shield per stack (0.1 = 10%)
@export_range(0.0, 1.0, 0.01) var piercing_pierce_per_stack: float = 0.1
## Batas maksimal tembus shield
@export_range(0.0, 1.0, 0.05) var piercing_pierce_max: float = 0.5

@export_group("Fortified (buff)")
## Tiap pukulan yang diterima -segini per stack (tidak perlu shield)
@export var fortified_reduce_per_stack: int = 1
## Stack Fortified berkurang segini tiap awal giliran pemiliknya
@export var fortified_decay_per_turn: int = 1

@export_group("Counter (buff)")
## Balasan setelah giliran lawan = damage diterima x persen ini + flat x stack. Semua stack habis.
@export_range(0.0, 3.0, 0.05) var counter_percent: float = 1.0
## Damage tambahan per stack Counter
@export var counter_flat_per_stack: int = 2

@export_group("New Ink (buff)")
## Heal per stack di awal turn berikutnya (stack habis)
@export var new_ink_heal: int = 5

@export_group("Debuff")
## Inked: tiap pukulan yang diberikan -segini per stack
@export var inked_per_stack: int = 1
## Dried Ink: tiap kali dapat shield, shield -segini per stack
@export var dried_per_stack: int = 2
## Rentan: tiap pukulan yang diterima +segini per stack
@export var vulnerable_per_stack: int = 1
## Inked / Dried Ink berkurang segini tiap akhir giliran pemiliknya (0 = bertahan sampai battle selesai)
@export var debuff_decay_per_turn: int = 1
