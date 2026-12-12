class_name DrawingToolDB
extends RefCounted

# Daftar drawing tool sesuai GDD (bagian "Drawing tool"). Tool hanya aktif di dalam dungeon.
# Kunci tiap tool:
#   name, desc   : nama dan penjelasan singkat
#   rarity       : 1-4 (makin besar makin langka)
#   price        : harga di shop
#   max_stack    : batas stack yang bisa dimiliki
#   evolves_to   : (opsional) id tool hasil evolusi. Evolusi terjadi saat stack mencapai max_stack
#   shapes       : (opsional) bentuk gambar yang diperkuat tool ini ("circle", "line", "square", "triangle")
#   boost_mult   : pengali efek kartu kalau tool aktif
#   boost_chance : peluang aktif per stack (tool evolved: peluang tetap)
#   evolved      : true = tidak jatuh sebagai loot biasa
const TOOLS := {
	"compass": {"name": "Drawing Compass", "desc": "Efek kartu x2 saat gambar lingkaran, peluang 5% per stack", "rarity": 1, "price": 100, "max_stack": 10, "evolves_to": "compass_r", "shapes": ["circle"], "boost_mult": 2, "boost_chance": 0.05},
	"ruler": {"name": "Ruler", "desc": "Efek kartu x2 saat gambar garis / kotak, peluang 5% per stack", "rarity": 1, "price": 100, "max_stack": 10, "evolves_to": "ruler_r", "shapes": ["line", "square"], "boost_mult": 2, "boost_chance": 0.05},
	"triangle_ruler": {"name": "Triangle Ruler", "desc": "Efek kartu x2 saat gambar segitiga, peluang 5% per stack", "rarity": 1, "price": 100, "max_stack": 10, "evolves_to": "triangle_ruler_r", "shapes": ["triangle"], "boost_mult": 2, "boost_chance": 0.05},
	"ink_bottle": {"name": "Ink Bottle", "desc": "+1 ink poin tiap turn", "rarity": 2, "price": 175, "max_stack": 3},
	"new_ink_bottle": {"name": "New Ink Bottle", "desc": "+1 New Ink di awal tiap turn", "rarity": 1, "price": 100, "max_stack": 5},
	"eraser": {"name": "Eraser", "desc": "Hapus debuff (Inked, Dried Ink) dari diri sendiri tiap 2 turn", "rarity": 2, "price": 100, "max_stack": 1},
	"pencil": {"name": "Pencil", "desc": "+5 damage tiap serangan", "rarity": 1, "price": 100, "max_stack": 99},
	"pen": {"name": "Pen", "desc": "+15 damage tiap serangan", "rarity": 2, "price": 175, "max_stack": 99},
	"drip_paint": {"name": "Drip Paint", "desc": "Serangan lanjutan tiap 3 kartu ofensif dipakai dalam satu turn", "rarity": 3, "price": 200, "max_stack": 3},
	"fill_tool": {"name": "Fill Tool", "desc": "+10 shield tiap 3 kartu defensif dipakai dalam satu turn", "rarity": 3, "price": 200, "max_stack": 3},
	"swift_hand": {"name": "Swift Hand", "desc": "Tarik 1 kartu tambahan di turn pertama", "rarity": 1, "price": 100, "max_stack": 99},
	"spray_paint": {"name": "Spray Paint", "desc": "Beri Inked ke musuh tiap 2 turn", "rarity": 2, "price": 175, "max_stack": 99},
	# ----- Evolved / high tool -----
	"compass_r": {"name": "Reinforced Compass", "desc": "Efek kartu x3 saat gambar lingkaran, peluang 80%", "rarity": 4, "price": 300, "max_stack": 1, "shapes": ["circle"], "boost_mult": 3, "boost_chance": 0.8, "evolved": true},
	"ruler_r": {"name": "Reinforced Ruler", "desc": "Efek kartu x3 saat gambar garis / kotak, peluang 80%", "rarity": 4, "price": 300, "max_stack": 1, "shapes": ["line", "square"], "boost_mult": 3, "boost_chance": 0.8, "evolved": true},
	"triangle_ruler_r": {"name": "Reinforced Triangle Ruler", "desc": "Efek kartu x3 saat gambar segitiga, peluang 80%", "rarity": 4, "price": 300, "max_stack": 1, "shapes": ["triangle"], "boost_mult": 3, "boost_chance": 0.8, "evolved": true},
	"undo": {"name": "Undo", "desc": "Efek aktif tool (Drip Paint, Fill Tool, Spray Paint, New Ink Bottle) terpicu sekali lagi", "rarity": 4, "price": 300, "max_stack": 1, "evolved": true},
}


static func get_def(id: String) -> Dictionary:
	return TOOLS.get(id, {})


static func display_name(id: String) -> String:
	return str(get_def(id).get("name", id))


# Tool yang bisa jatuh sebagai loot / dijual (bukan evolved)
static func lootable() -> Array[String]:
	var list: Array[String] = []
	for id in TOOLS:
		if not TOOLS[id].get("evolved", false):
			list.append(id)
	return list
