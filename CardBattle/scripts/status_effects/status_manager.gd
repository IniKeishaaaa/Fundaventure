class_name StatusManager
extends RefCounted
## Data & angka status effect (sesuai GDD, bagian "Status effect").

const PIERCING_DECAY := 1         # stack Piercing berkurang segini tiap turn pemain berakhir
const FORTIFIED_REDUCE := 5       # dmg yang diterima shield berkurang segini per stack Fortified
const COUNTER_PERCENT := 0.25     # Counter Atk: 25% dmg musuh dikembalikan per stack (hanya kalau punya shield)
const NEW_INK_HEAL := 5           # New Ink: heal segini per stack di awal turn berikutnya
const INKED_PERCENT := 0.05       # Inked: dmg yang diberikan -5% per stack
const DRIED_PERCENT := 0.05       # Dried Ink: shield yang didapat -5% per stack

const BUFF_KEYS := ["piercing", "fortified", "counter", "new_ink"]   # status yang dihitung "buff" player
const STATUS_NAMES := {
	"piercing": "Piercing", "fortified": "Fortified", "counter": "Counter", "new_ink": "New Ink",
	"inked": "Inked", "dried": "Dried Ink", "painted": "Painted",
}


static func new_player_status() -> Dictionary:
	return {"piercing": 0, "fortified": 0, "counter": 0, "new_ink": 0, "inked": 0, "dried": 0}


static func new_enemy_status() -> Dictionary:
	return {"inked": 0, "dried": 0, "painted": 0}


# Teks status yang sedang aktif, contoh: "Piercing 2  Counter 1"
static func to_text(status: Dictionary) -> String:
	var parts: Array[String] = []
	for k in status:
		if int(status[k]) > 0:
			parts.append("%s %d" % [STATUS_NAMES[k], int(status[k])])
	return "  ".join(parts)
