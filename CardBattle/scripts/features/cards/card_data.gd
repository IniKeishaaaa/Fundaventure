@tool
class_name CardData
extends Resource
## Data satu kartu. Setiap kartu disimpan sebagai file .tres di res://data/cards/
## sehingga angka & rarity bisa diubah langsung di Inspector tanpa menyentuh kode.
## Daftar kunci `fx` yang dikenali CardEffectExecutor ada di card_database.gd.

# 4 tipe dasar kartu
enum Type { OFFENSIVE, DEFENSIVE, BUFF, DEBUFF }

@export var id: String = ""
@export var display_name: String = ""
@export var ink_cost: int = 1
@export var type: Type = Type.OFFENSIVE
## Rarity menentukan peluang muncul di reward/shop dan harga (lihat data/run_config.tres)
@export var rarity: Rarity.Tier = Rarity.Tier.COMMON
## Harga di shop. 0 = pakai harga default rarity dari run_config.tres
@export var price: int = 0
@export var value: int = 0
## Teks pendek yang muat di kartu
@export var description: String = ""
## Teks lengkap efek kartu (tooltip)
@export_multiline var detail: String = ""
@export var icon_path: String = ""
## Efek kartu. Contoh: {"dmg": 14}, {"shield": 10}, {"dmg": 10, "all_enemies": true}
@export var fx: Dictionary = {}
## Remained: tidak ikut dibuang saat end turn, efeknya berubah tiap turn di tangan
@export var remained: bool = false
## Fundalized: hanya sekali per battle room, setelah dipakai masuk ke pile Fundalized
@export var fundalized: bool = false

# Data runtime (per instance kartu, direset saat kartu masuk pile)
var base_cost: int = -1
var held_turns: int = 0


## Salinan baru untuk dipakai di deck/battle (tiap kartu di deck berdiri sendiri).
func make_instance() -> CardData:
	var c: CardData = duplicate()
	c.base_cost = ink_cost
	c.held_turns = 0
	return c


func reset_runtime() -> void:
	if base_cost >= 0:
		ink_cost = base_cost
	held_turns = 0


func hits_all_enemies() -> bool:
	return bool(fx.get("all_enemies", false))


## Kartu yang perlu memilih 1 musuh sebagai target.
func needs_target() -> bool:
	if hits_all_enemies():
		return false
	for k in fx:
		var key := str(k)
		if key.begins_with("dmg") or key in ["inked", "dried", "vulnerable", "detonate", "double_debuffs", "counter_release"]:
			return true
	return false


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
