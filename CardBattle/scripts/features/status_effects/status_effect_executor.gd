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


## Inked: pengali damage yang diberikan.
static func outgoing_damage_mult(c: Combatant) -> float:
	return 1.0 - minf(cfg().debuff_cap, cfg().inked_percent * c.stack("inked"))


## Dried Ink: pengali shield yang didapat.
static func shield_gain_mult(c: Combatant) -> float:
	return 1.0 - minf(cfg().debuff_cap, cfg().dried_percent * c.stack("dried"))


## Counter Atk: damage balasan dari total damage yang diterima.
static func counter_damage(received: int, c: Combatant) -> int:
	return roundi(received * cfg().counter_percent * c.stack("counter"))


## Fortified: damage setelah dikurangi (dipanggil hanya kalau target punya shield & stack fortified).
static func fortified_reduce(amount: int) -> int:
	return roundi(amount * (1.0 - cfg().fortified_reduction))
