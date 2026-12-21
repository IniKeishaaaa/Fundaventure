@tool
class_name EnemyAction
extends Resource
## Satu aksi musuh (serang / perisai / buff / debuff / panggil bantuan).
## Disimpan di dalam EnemyData.actions sehingga bisa diubah per monster lewat Inspector.
## GDD: aksi musuh dibagi 3 -> Ofensif, Defensif, Spesial (buff/debuff/summon).

enum Kind { OFFENSIVE, DEFENSIVE, SPECIAL }
## Tier serangan. AI memilih tier berdasarkan HP pemain (lihat EnemyAIProfile).
enum Tier { LIGHT, MEDIUM, HEAVY }
enum Target {
	PLAYER,       # kena ke pemain
	SELF,         # diri sendiri
	ALL_ALLIES,   # semua musuh yang masih hidup (termasuk diri sendiri)
	BOSS_BODY,    # tubuh boss (dipakai alat boss; kalau bukan alat = diri sendiri)
}

@export var display_name: String = "Serang"
@export var kind: Kind = Kind.OFFENSIVE

@export_group("Serangan")
@export var tier: Tier = Tier.LIGHT
## Damage = atk musuh x atk_mult (+ bonus stack). 0 = aksi tanpa damage
@export var atk_mult: float = 0.0
## Jumlah pukulan (tiap pukulan memakai rumus damage di atas)
@export_range(1, 10) var hits: int = 1
## Damage tambahan per stack status milik musuh sendiri. Contoh Mercenary: + 1 x stack piercing
@export var bonus_status: String = ""
@export var bonus_per_stack: int = 0
## Serangan ke pemain DAN memberi shield ke diri sendiri (dipakai boss)
@export var self_shield: int = 0

@export_group("Perisai")
@export var shield: int = 0
## Siapa yang mendapat shield: SELF = diri sendiri, ALL_ALLIES = semua musuh hidup (PLAYER tidak dipakai)
@export var shield_target: Target = Target.SELF

@export_group("Status")
## Kunci status: piercing, fortified, counter, new_ink, inked, dried, painted
@export var status: String = ""
@export var stacks: int = 0
@export var target: Target = Target.PLAYER

@export_group("Summon")
@export var summon: EnemyData
@export var summon_count: int = 1
## Batas jumlah musuh hidup di arena. Summon tidak dipakai kalau sudah penuh
@export var max_allies: int = 3

@export_group("Revive (boss)")
## Hidupkan lagi 1 bagian tubuh yang sudah hancur (contoh: Voura memulihkan alatnya)
@export var revive_part: bool = false
## Boss masuk Raging: heal besar + shield + semua alat pulih (angka di BossTuning, grup Raging)
@export var boss_rage: bool = false
## HP bagian yang dihidupkan (persen dari max HP)
@export_range(0.1, 1.0, 0.05) var revive_hp_percent: float = 0.5
## Pulihkan HP diri sendiri (persen dari max HP, 0 = tidak)
@export_range(0.0, 1.0, 0.01) var heal_percent: float = 0.0

@export_group("AI")
## Bobot saat AI memilih di antara aksi sejenis. Makin besar = makin sering
@export var weight: int = 10
## Setelah dipakai, aksi ini tidak bisa dipilih lagi selama sekian turn musuh
@export var cooldown: int = 0
## Aksi baru boleh dipakai mulai turn ke-sekian
@export var min_turn: int = 1


func is_attack() -> bool:
	return atk_mult > 0.0


func is_summon() -> bool:
	return summon != null
