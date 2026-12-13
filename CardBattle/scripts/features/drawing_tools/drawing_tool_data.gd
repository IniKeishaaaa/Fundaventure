@tool
class_name DrawingToolData
extends Resource
## Data satu drawing tool (res://data/drawing_tools/*.tres). Semua angka bisa diubah di Inspector.
##
## Aturan stack & evolve:
## - max_stack = 1  -> tidak bisa di-stack.
## - max_stack > 1  -> bisa di-stack, tetap memakai 1 slot inventory.
## - evolves_to     -> setelah stack mencapai max_stack, versi evolve mulai bisa muncul di reward/shop.
##                     Saat diambil, semua stack tool ini diganti versi evolve di slot yang sama.
## - is_evolved     -> tool hasil evolve; tidak ikut undian biasa.

enum Effect {
	SHAPE_BOOST,     # Compass / Ruler / Triangle Ruler: peluang efek kartu xN untuk bentuk tertentu
	BONUS_INK,       # Ink Bottle: +value ink dasar per stack
	NEW_INK,         # New Ink Bottle: +value New Ink tiap awal turn per stack
	CLEANSE,         # Eraser: hapus debuff dari diri sendiri tiap `interval_turns`
	ATTACK_BONUS,    # Pencil / Pen: +value dmg tiap serangan per stack
	OFFENSIVE_COMBO, # Drip Paint: serangan lanjutan value dmg per stack tiap `combo_count` kartu ofensif
	DEFENSIVE_COMBO, # Fill Tool: +value shield per stack tiap `combo_count` kartu defensif
	FIRST_TURN_DRAW, # Swift Hand: +value kartu di turn pertama per stack
	SPRAY,           # Spray Paint: +value Inked ke semua musuh tiap `interval_turns` per stack
	UNDO,            # Undo: efek drawing tool terakhir yang aktif terpicu sekali lagi (1x per turn)
}

@export var id: String = ""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var rarity: Rarity.Tier = Rarity.Tier.COMMON
## Harga di shop. 0 = pakai harga default rarity dari run_config.tres
@export var price: int = 0
@export var effect: Effect = Effect.ATTACK_BONUS
@export_range(1, 99) var max_stack: int = 1
## Angka efek utama (dmg, shield, ink, stack status, jumlah kartu) per stack
@export var value: int = 0

@export_group("Shape boost")
## Bentuk yang diperkuat: line, square, triangle, circle. Tool ini hanya muncul kalau
## salah satu bentuknya dipilih di menu difficulty.
@export var shapes: PackedStringArray = []
@export var boost_mult: int = 2
## Peluang aktif per stack (0.05 = 5%). Untuk tool evolve: peluang tetap.
@export_range(0.0, 1.0) var boost_chance: float = 0.05

@export_group("Timing")
@export var interval_turns: int = 0
@export var combo_count: int = 0

@export_group("Evolve")
## id tool hasil evolve (kosong = tidak bisa evolve)
@export var evolves_to: String = ""
@export var is_evolved: bool = false


func is_stackable() -> bool:
	return max_stack > 1


## Tool ini cocok dengan pola gambar yang dipilih pemain?
func matches_shapes(selected: Array) -> bool:
	if shapes.is_empty():
		return true
	for s in shapes:
		if selected.has(s):
			return true
	return false
