class_name StatusEffectExecutor
extends RefCounted
## Aturan perhitungan status effect (tanpa UI). Berlaku sama untuk pemain dan musuh.
## Angka diambil dari RunState.status_config() (data/status_config.tres).


static func cfg() -> StatusConfig:
	return RunState.status_config()


## Awal giliran: New Ink dikonsumsi jadi heal. Mengembalikan jumlah HP yang pulih.
static func start_of_turn_heal(c: Combatant) -> int:
	var n := c.stack("new_ink")
	if n <= 0:
		return 0
	c.set_stack("new_ink", 0)
	return c.heal(n * cfg().new_ink_heal)


## Akhir giliran: Inked / Dried berkurang (kalau decay diaktifkan di config).
static func end_of_turn(c: Combatant) -> void:
	var decay := cfg().debuff_decay_per_turn
	if decay > 0:
		c.add_stack("inked", -decay)
		c.add_stack("dried", -decay)
		c.add_stack("vulnerable", -decay)


## Awal giliran pemilik: Fortified berkurang.
static func start_of_turn_decay(c: Combatant) -> void:
	var d := cfg().fortified_decay_per_turn
	if d > 0 and c.stack("fortified") > 0:
		c.add_stack("fortified", -d)


## Tambahan / pengurang flat tiap pukulan yang DIBERIKAN: +Piercing, -Inked.
static func outgoing_flat(c: Combatant) -> int:
	return c.stack("piercing") * cfg().piercing_damage_per_stack - c.stack("inked") * cfg().inked_per_stack


## Bagian damage yang menembus shield (Piercing: 10% per stack, maks 50%).
static func pierce_fraction(c: Combatant) -> float:
	if c == null:
		return 0.0
	return minf(cfg().piercing_pierce_max, c.stack("piercing") * cfg().piercing_pierce_per_stack)


## Rentan: tambahan flat tiap pukulan yang DITERIMA.
static func incoming_bonus(c: Combatant) -> int:
	return c.stack("vulnerable") * cfg().vulnerable_per_stack


## Jumlah semua stack debuff yang bisa diledakkan (Inked, Dried Ink, Rentan).
const DETONATE_KEYS := ["inked", "dried", "vulnerable"]


static func debuff_stacks(c: Combatant) -> int:
	var n := 0
	for k in DETONATE_KEYS:
		n += c.stack(k)
	return n


## Fortified: pengurang flat tiap pukulan yang DITERIMA.
static func incoming_reduction(c: Combatant) -> int:
	return c.stack("fortified") * cfg().fortified_reduce_per_stack


## Dried Ink: pengurang flat shield yang didapat.
static func shield_gain_penalty(c: Combatant) -> int:
	return c.stack("dried") * cfg().dried_per_stack


## Counter: balasan langsung tiap kali terkena serangan = stack x counter_damage_per_stack.
static func counter_damage(c: Combatant) -> int:
	return maxi(0, c.stack("counter")) * cfg().counter_damage_per_stack


## Stack Counter yang terpakai setelah membalas (25% dibulatkan ke atas, minimal 1).
static func counter_consume(c: Combatant) -> int:
	var n := c.stack("counter")
	if n <= 0:
		return 0
	return clampi(ceili(n * cfg().counter_consume_percent), cfg().counter_min_consume, n)
