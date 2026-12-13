class_name Rarity
extends RefCounted
## Tingkat kelangkaan kartu & drawing tool. Satu sumber kebenaran untuk nama, warna,
## dan undian berbobot. Angka peluang/harga ada di data/run_config.tres (bisa diubah di Inspector).

enum Tier { COMMON, UNCOMMON, RARE, EPIC }

const NAMES := ["Common", "Uncommon", "Rare", "Epic"]
const COLORS := [
	Color(0.62, 0.62, 0.62),   # Common   : abu-abu
	Color(0.35, 0.75, 0.45),   # Uncommon : hijau
	Color(0.35, 0.55, 0.95),   # Rare     : biru
	Color(0.85, 0.45, 0.95),   # Epic     : ungu
]


static func label(t: int) -> String:
	return NAMES[clampi(t, 0, NAMES.size() - 1)]


static func color(t: int) -> Color:
	return COLORS[clampi(t, 0, COLORS.size() - 1)]


## Pilih satu item secara berbobot berdasarkan rarity-nya.
## items  : Array berisi objek yang punya properti `rarity` (CardData / DrawingToolData)
## weights: bobot per tier, contoh [60, 25, 12, 3]. Bobot dibagi rata ke item dalam tier yang sama,
##          jadi peluang sebuah TIER muncul tetap sesuai bobot walaupun jumlah item tiap tier berbeda.
static func pick_weighted(items: Array, weights: PackedInt32Array, rng: RandomNumberGenerator = null) -> Variant:
	if items.is_empty():
		return null
	var by_tier := {}
	for it in items:
		var t: int = int(it.rarity)
		if not by_tier.has(t):
			by_tier[t] = []
		by_tier[t].append(it)
	var total := 0
	for t in by_tier:
		total += _weight_of(weights, t)
	if total <= 0:
		return items[_randi(rng, items.size())]
	var roll := _randi(rng, total)
	for t in by_tier:
		roll -= _weight_of(weights, t)
		if roll < 0:
			var bucket: Array = by_tier[t]
			return bucket[_randi(rng, bucket.size())]
	return items[0]


## Ambil `count` item berbeda secara berbobot.
static func pick_many(items: Array, count: int, weights: PackedInt32Array, rng: RandomNumberGenerator = null) -> Array:
	var pool := items.duplicate()
	var out := []
	while out.size() < count and not pool.is_empty():
		var it = pick_weighted(pool, weights, rng)
		out.append(it)
		pool.erase(it)
	return out


static func _weight_of(weights: PackedInt32Array, t: int) -> int:
	return weights[t] if t >= 0 and t < weights.size() else 0


static func _randi(rng: RandomNumberGenerator, n: int) -> int:
	if n <= 0:
		return 0
	return (rng.randi() if rng != null else randi()) % n
