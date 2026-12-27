class_name StatusManager
extends RefCounted
## Daftar status effect & teksnya. Angka efek ada di data/status_config.tres (StatusConfig).

const BUFF_KEYS := ["piercing", "fortified", "counter", "new_ink"]
const DEBUFF_KEYS := ["inked", "dried", "vulnerable", "painted"]
const STATUS_NAMES := {
	"piercing": "Piercing", "fortified": "Fortified", "counter": "Counter", "new_ink": "New Ink",
	"inked": "Inked", "dried": "Dried Ink", "vulnerable": "Rentan", "painted": "Painted",
}
const STATUS_DESC := {
	"piercing": "Tiap pukulan +1 damage per stack, dan 10% damage per stack menembus shield (maks 50%). Bertahan sampai battle selesai.",
	"fortified": "Tiap pukulan yang diterima -1 damage per stack. Berkurang 1 tiap awal giliran.",
	"counter": "Tiap kena serangan (meski diblok), balas 3 damage per stack. Lalu stack berkurang 25% (min 1).",
	"new_ink": "Heal 5 HP per stack di awal giliran berikutnya.",
	"inked": "Tiap pukulan yang diberikan -1 damage per stack. Berkurang 1 tiap akhir giliran.",
	"dried": "Tiap dapat shield, shield -2 per stack. Berkurang 1 tiap akhir giliran.",
	"vulnerable": "Tiap pukulan yang diterima +1 damage per stack. Berkurang 1 tiap akhir giliran. Bisa diledakkan kartu Ledakkan.",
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
