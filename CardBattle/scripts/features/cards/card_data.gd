@tool
class_name CardData
extends Resource

# 4 tipe dasar kartu
enum Type { OFFENSIVE, DEFENSIVE, BUFF, DEBUFF }

@export var id: String = ""
@export var display_name: String = ""
@export var ink_cost: int = 1
@export var type: Type = Type.OFFENSIVE
@export var value: int = 0
@export var description: String = ""
@export var icon_path: String = ""

# Teks lengkap efek kartu (tooltip). description = versi pendek yang muat di kartu.
@export var detail: String = ""
# Efek kartu (dibaca battle.gd). Contoh kunci: dmg, shield, piercing, draw, ink, discard, ...
@export var fx: Dictionary = {}
# Remained: tidak ikut dibuang saat end turn, efeknya berubah tiap turn di tangan
@export var remained: bool = false
# Fundalized: hanya sekali per room, setelah dipakai masuk ke pile Fundalized
@export var fundalized: bool = false

# Data runtime (per instance kartu, direset saat kartu masuk pile)
var base_cost: int = -1
var held_turns: int = 0


func reset_runtime() -> void:
	if base_cost >= 0:
		ink_cost = base_cost
	held_turns = 0


static func type_label(t: Type) -> String:
	match t:
		Type.OFFENSIVE:
			return "Ofensif"
		Type.DEFENSIVE:
			return "Defensif"
		Type.BUFF:
			return "Buff"
		Type.DEBUFF:
			return "Debuff"
	return ""


static func type_color(t: Type) -> Color:
	match t:
		Type.OFFENSIVE:
			return Color(1.0, 0.55, 0.55)
		Type.DEFENSIVE:
			return Color(0.55, 0.75, 1.0)
		Type.BUFF:
			return Color(0.6, 1.0, 0.6)
		Type.DEBUFF:
			return Color(0.8, 0.6, 1.0)
	return Color.WHITE
