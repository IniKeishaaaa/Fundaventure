@tool
class_name BossTuning
extends Resource
## Setting balancing boss berbagian (contoh Voura: data/enemies/voura_tuning.tres).
## Buka file .tres-nya di Inspector Godot dan ubah angkanya. Berlaku untuk tubuh boss DAN semua bagiannya.
##
## Angka dasar tiap bagian (HP, attack, daftar aksi) tetap di file masing-masing:
##   data/enemies/voura.tres, voura_scythe.tres, voura_shield.tres, voura_book.tres, voura_brush.tres
## File ini mengalikan semuanya sekaligus, jadi untuk balancing cepat cukup ubah file ini.

@export_group("HP")
## Pengali HP tubuh boss (0.8 = -20%)
@export_range(0.1, 3.0, 0.05) var body_hp_mult: float = 0.8
## Pengali HP semua bagian / alat
@export_range(0.1, 3.0, 0.05) var part_hp_mult: float = 0.8

@export_group("Serangan")
## Pengali damage semua serangan (tubuh + alat)
@export_range(0.1, 3.0, 0.05) var damage_mult: float = 0.8
## Pengali shield yang dibuat boss / alatnya
@export_range(0.1, 3.0, 0.05) var shield_mult: float = 0.8

@export_group("Resisten (alat)")
## Damage yang diterima tubuh saat SEMUA alat masih hidup (0.5 = damage -50%).
## Tiap alat hancur, resisten berkurang rata sampai 1.0 (tanpa resisten) saat semua alat hancur.
## Contoh 4 alat & 0.5: 4 hidup -50%, 3 hidup -38%, 2 hidup -25%, 1 hidup -12%.
@export_range(0.0, 1.0, 0.05) var damage_taken_all_parts: float = 0.5

@export_group("Aksi per turn")
## Jumlah aksi boss per turn (tubuh + semua alat digabung). Alat tidak beraksi sendiri-sendiri.
@export_range(1, 5) var actions_per_turn: int = 2
## Peluang serangan dilakukan alat "attack" (Sabit) selama masih ada; sisanya dibagi tubuh & alat lain
@export_range(0.0, 1.0, 0.05) var attack_part_share: float = 0.6
## Minimal serangan tiap turn. Heal / revive / shield / buff / debuff tidak boleh memakan jatah ini.
@export_range(0, 5) var min_attacks_per_turn: int = 2
## Maks aksi pendukung (shield, buff, debuff) per turn. Heal & revive dihitung terpisah.
@export_range(0, 5) var max_support_per_turn: int = 1
## Setelah memakai aksi shield, tidak boleh shield lagi selama sekian turn (anti spam shield)
@export_range(0, 5) var shield_rest_turns: int = 1

@export_group("Heal HP tubuh")
@export var heal_enabled: bool = true
## HP yang dipulihkan (persen max HP tubuh)
@export_range(0.0, 1.0, 0.01) var heal_percent: float = 0.12
## Hanya mau heal kalau HP di bawah persen ini
@export_range(0.0, 1.0, 0.05) var heal_below_hp: float = 0.8
## Peluang heal = dasar + tambahan x (1 - HP%). Contoh HP 30%: 0.05 + 0.45 x 0.7 = 36%
@export_range(0.0, 1.0, 0.01) var heal_chance_base: float = 0.05
@export_range(0.0, 1.0, 0.01) var heal_chance_low_hp: float = 0.45
## Jeda (turn) sebelum bisa heal lagi
@export_range(0, 20) var heal_cooldown: int = 3
@export_range(1, 20) var heal_min_turn: int = 2

@export_group("Revive alat")
@export var revive_enabled: bool = true
## Peluang dasar tiap turn boss memulihkan 1 alat yang hancur (kalau ada alat hancur & tidak cooldown)
@export_range(0.0, 1.0, 0.01) var revive_chance: float = 0.1
## Tambahan peluang per alat yang hancur. Contoh 0.08: 1 hancur = 18%, 4 hancur = 42%
@export_range(0.0, 1.0, 0.01) var revive_chance_per_dead: float = 0.08
## HP alat yang dipulihkan (persen max HP alat)
@export_range(0.1, 1.0, 0.05) var revive_hp_percent: float = 0.5
## Jeda (turn) sebelum bisa memulihkan lagi
@export_range(0, 20) var revive_cooldown: int = 3
## Paling cepat bisa memulihkan di turn ke-
@export_range(1, 20) var revive_min_turn: int = 3

@export_group("Raging (semua alat hancur)")
## Semua alat hancur -> di awal gilirannya boss Mengamuk: heal + shield + semua alat pulih.
## Setelah itu resisten hilang dan aksi per turn bertambah. Hanya terjadi sekali per battle.
@export var rage_enabled: bool = true
## Heal HP tubuh (persen max HP)
@export_range(0.0, 1.0, 0.01) var rage_heal_percent: float = 0.3
## Shield yang didapat tubuh (angka langsung, tidak dikali shield_mult)
@export_range(0, 300) var rage_shield: int = 40
## HP alat yang dipulihkan saat Mengamuk (persen max HP alat)
@export_range(0.1, 1.0, 0.05) var rage_revive_hp_percent: float = 0.75
## Aksi per turn selama Raging (menggantikan actions_per_turn)
@export_range(1, 6) var rage_actions_per_turn: int = 3
## Minimal serangan per turn selama Raging
@export_range(0, 6) var rage_min_attacks: int = 3
## Selama Raging, satu aksi revive memulihkan sebanyak ini alat sekaligus
@export_range(1, 4) var rage_revive_count: int = 2

@export_group("Tampilan")
## Jarak tambahan senjata/alat dari tubuh (px di layar) supaya lebih gampang ditarget
@export_range(0.0, 120.0, 1.0) var part_spread: float = 30.0
## Tinggi gerak melayang (px)
@export_range(0.0, 40.0, 0.5) var float_amplitude: float = 9.0
## Lama satu kali naik / turun (detik)
@export_range(0.3, 5.0, 0.1) var float_period: float = 1.4
## Goyang miring kiri-kanan tubuh boss (derajat, 0 = tidak goyang)
@export_range(0.0, 10.0, 0.1) var sway_degrees: float = 1.5

var _revive_action: EnemyAction
var _rage_action: EnemyAction
var _heal_action: EnemyAction


## Semua alat hancur -> pasti memulihkan (saat tidak cooldown)
@export var revive_guaranteed_when_all_dead: bool = true


## Peluang revive sekarang (makin banyak alat hancur, makin sering).
func revive_chance_now(dead_count: int, total_parts := 0) -> float:
	if dead_count <= 0:
		return 0.0
	if revive_guaranteed_when_all_dead and total_parts > 0 and dead_count >= total_parts:
		return 1.0
	return clampf(revive_chance + revive_chance_per_dead * dead_count, 0.0, 1.0)


## Pengali damage yang diterima tubuh (resisten bertahap sesuai jumlah alat yang masih hidup).
func damage_taken(alive_count: int, total_parts: int, raging: bool) -> float:
	if raging or total_parts <= 0:
		return 1.0
	var dead := clampi(total_parts - alive_count, 0, total_parts)
	return lerpf(damage_taken_all_parts, 1.0, float(dead) / float(total_parts))


## Aksi "Mengamuk" (masuk Raging).
func rage_action() -> EnemyAction:
	if _rage_action == null:
		_rage_action = EnemyAction.new()
		_rage_action.display_name = "Mengamuk"
		_rage_action.kind = EnemyAction.Kind.SPECIAL
		_rage_action.boss_rage = true
	return _rage_action


## Aksi "Lahap Tinta" (heal HP tubuh) yang dipakai AI.
func heal_action() -> EnemyAction:
	if _heal_action == null:
		_heal_action = EnemyAction.new()
		_heal_action.display_name = "Lahap Tinta"
		_heal_action.kind = EnemyAction.Kind.SPECIAL
	_heal_action.heal_percent = heal_percent
	_heal_action.cooldown = heal_cooldown
	_heal_action.min_turn = heal_min_turn
	return _heal_action


## Peluang heal sekarang (makin tipis HP, makin sering).
func heal_chance(hp_ratio: float) -> float:
	if not heal_enabled or hp_ratio >= heal_below_hp:
		return 0.0
	return clampf(heal_chance_base + heal_chance_low_hp * (1.0 - hp_ratio), 0.0, 1.0)


## Aksi "Pulihkan Alat" yang dipakai AI (dibuat dari angka di atas).
func revive_action() -> EnemyAction:
	if _revive_action == null:
		_revive_action = EnemyAction.new()
		_revive_action.display_name = "Pulihkan Alat"
		_revive_action.kind = EnemyAction.Kind.SPECIAL
		_revive_action.revive_part = true
	_revive_action.revive_hp_percent = revive_hp_percent
	_revive_action.cooldown = revive_cooldown
	_revive_action.min_turn = revive_min_turn
	return _revive_action
