class_name StatusManager
extends RefCounted
## Daftar status effect & teksnya. Angka efek ada di data/status_config.tres (StatusConfig).

const BUFF_KEYS := ["piercing", "fortified", "counter", "new_ink"]
const DEBUFF_KEYS := ["inked", "dried", "painted"]
const STATUS_NAMES := {
	"piercing": "Piercing", "fortified": "Fortified", "counter": "Counter", "new_ink": "New Ink",
	"inked": "Inked", "dried": "Dried Ink", "painted": "Painted",
}
const STATUS_DESC := {
	"piercing": "Serangan mengabaikan shield lawan. 1 stack terpakai tiap serangan.",
	"fortified": "Selama punya shield, damage yang diterima berkurang 50%. 1 stack terpakai tiap kena pukulan.",
	"counter": "Setelah giliran lawan, balas 25% damage yang diterima x jumlah stack. Semua stack terpakai.",
	"new_ink": "Heal 5 HP per stack di awal giliran berikutnya.",
	"inked": "Damage yang diberikan -5% per stack.",
	"dried": "Shield yang didapat -5% per stack.",
	"painted": "Giliran berikutnya dilewati.",
}


static func new_status() -> Dictionary:
	var d := {}
	for k in BUFF_KEYS + DEBUFF_KEYS:
		d[k] = 0
	return d


static func is_buff(key: String) -> bool:
	return BUFF_KEYS.has(key)


# Teks status yang sedang aktif, contoh: "Piercing 2  Counter 1"
static func to_text(status: Dictionary, separator := "  ") -> String:
	var parts: Array[String] = []
	for k in BUFF_KEYS + DEBUFF_KEYS:
		if int(status.get(k, 0)) > 0:
			parts.append("%s %d" % [STATUS_NAMES[k], int(status[k])])
	return separator.join(parts)


static func tooltip(status: Dictionary) -> String:
	var parts: Array[String] = []
	for k in BUFF_KEYS + DEBUFF_KEYS:
		if int(status.get(k, 0)) > 0:
			parts.append("%s (%d): %s" % [STATUS_NAMES[k], int(status[k]), STATUS_DESC[k]])
	return "\n".join(parts)
