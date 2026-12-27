@tool
class_name EnemyPreset
extends Resource
## Preset kesulitan musuh untuk TESTING (data/dev/presets/*.tres). Pilih lewat dev-tool
## (ketik kode cheat, lihat scripts/dev/dev_tools.gd) atau ubah angkanya di Inspector.
## Berlaku untuk semua battle di luar tutorial, di atas skala kesulitan run yang biasa.

@export var display_name: String = "Normal"
@export_multiline var description: String = ""

@export_group("HP & damage")
@export_range(0.1, 10.0, 0.05) var hp_mult_normal: float = 1.0
@export_range(0.1, 10.0, 0.05) var hp_mult_elite: float = 1.0
@export_range(0.1, 10.0, 0.05) var hp_mult_boss: float = 1.0
## Pengali damage semua serangan musuh
@export_range(0.1, 10.0, 0.05) var damage_mult: float = 1.0
## Pengali shield yang dibuat musuh
@export_range(0.1, 10.0, 0.05) var shield_mult: float = 1.0

@export_group("Perilaku")
## Tambahan aksi per turn untuk musuh normal & elite (boss: lihat grup Boss)
@export_range(0, 4) var extra_actions: int = 0
## Tambahan peluang dapat 1 aksi lagi (di atas aturan AI biasa)
@export_range(0.0, 1.0, 0.05) var extra_action_chance: float = 0.0
## 0 = normal, 1 = selalu pilih serangan terberat yang tersedia
@export_range(0.0, 1.0, 0.05) var aggression: float = 0.0
## Tambahan peluang memakai buff / debuff / summon
@export_range(0.0, 1.0, 0.05) var special_chance_bonus: float = 0.0
## Tambahan peluang memakai aksi bertahan (negatif = makin jarang bertahan)
@export_range(-1.0, 1.0, 0.05) var defensive_chance_bonus: float = 0.0
## Status yang dimiliki semua musuh di awal battle. Contoh: {"piercing": 2, "fortified": 2}
@export var start_status: Dictionary = {}
## Shield semua musuh di awal battle
@export_range(0, 500) var start_shield: int = 0

@export_group("Boss")
## Tambahan aksi per turn boss (normal & saat Mengamuk)
@export_range(0, 4) var boss_actions_bonus: int = 0
## Tambahan peluang boss memulihkan alat
@export_range(0.0, 1.0, 0.01) var revive_chance_bonus: float = 0.0
## Voura versi awal (saat alat & revive pertama kali ditambahkan): HP 3400, alat 1000/1100/800/800,
## tiap alat beraksi sendiri-sendiri, revive alat (cooldown 3), resisten tetap -50%, belum ada Mengamuk.
@export var voura_og: bool = false
## Voura OG ikut dikali pengali HP & damage preset ini (false = angka OG apa adanya)
@export var voura_og_use_mults: bool = false
## Status tambahan untuk semua alat Voura di awal battle. Contoh: {"counter": 3}
@export var voura_part_status: Dictionary = {}

const VOURA_OG_BODY_HP := 3400
const VOURA_OG_PART_HP := {"voura_scythe": 1000, "voura_shield": 1100, "voura_book": 800, "voura_brush": 800}


func is_default() -> bool:
	return hp_mult_normal == 1.0 and hp_mult_elite == 1.0 and hp_mult_boss == 1.0 and damage_mult == 1.0 \
		and shield_mult == 1.0 and extra_actions == 0 and extra_action_chance == 0.0 and aggression == 0.0 \
		and special_chance_bonus == 0.0 and defensive_chance_bonus == 0.0 and start_status.is_empty() \
		and start_shield == 0 and boss_actions_bonus == 0 and revive_chance_bonus == 0.0 and not voura_og \
		and voura_part_status.is_empty()


## Terapkan ke musuh yang baru dibuat (satu battle). Tubuh boss selalu sebelum alat-alatnya.
func apply(list: Array) -> void:
	var tuned := {}   # BossTuning lama -> salinan yang sudah diubah (dipakai bersama tubuh & alat)
	for e in list:
		if not (e is EnemyInstance):
			continue
		var inst := e as EnemyInstance
		var body := inst.body if inst.is_part() else inst
		if voura_og and body.data.id == "voura":
			_apply_voura_og(inst)
			if not voura_og_use_mults:
				_apply_start(inst)
				continue
		var mult: float = [hp_mult_normal, hp_mult_elite, hp_mult_boss][clampi(int(inst.data.category), 0, 2)]
		inst.max_hp = maxi(1, roundi(inst.max_hp * mult))
		inst.hp = inst.max_hp
		inst.damage_mult *= damage_mult
		inst.shield_mult *= shield_mult
		_apply_ai(inst)
		if inst.tuning != null and (boss_actions_bonus > 0 or revive_chance_bonus > 0.0):
			if not tuned.has(inst.tuning):
				var t: BossTuning = inst.tuning.duplicate()
				t.actions_per_turn += boss_actions_bonus
				t.rage_actions_per_turn += boss_actions_bonus
				t.revive_chance = clampf(t.revive_chance + revive_chance_bonus, 0.0, 1.0)
				tuned[inst.tuning] = t
			inst.tuning = tuned[inst.tuning]
		_apply_start(inst)


func _apply_start(inst: EnemyInstance) -> void:
	for k in start_status:
		inst.status[k] = int(inst.status.get(k, 0)) + int(start_status[k])
	if inst.is_part() and inst.body.data.id == "voura":
		for k in voura_part_status:
			inst.status[k] = int(inst.status.get(k, 0)) + int(voura_part_status[k])
	inst.block += start_shield


func _apply_ai(inst: EnemyInstance) -> void:
	if extra_actions == 0 and extra_action_chance == 0.0 and aggression == 0.0 \
			and special_chance_bonus == 0.0 and defensive_chance_bonus == 0.0:
		return
	var d: EnemyData = inst.data.duplicate()
	var ai: EnemyAIProfile = d.ai.duplicate() if d.ai != null else EnemyAIProfile.new()
	if inst.tuning == null:   # boss bertuning: jumlah aksi diatur grup Boss
		ai.min_actions = mini(5, ai.min_actions + extra_actions)
		ai.max_actions = mini(5, ai.max_actions + extra_actions)
	ai.extra_action_chance = clampf(ai.extra_action_chance + extra_action_chance, 0.0, 1.0)
	ai.special_chance = clampf(ai.special_chance + special_chance_bonus, 0.0, 1.0)
	ai.defensive_chance = clampf(ai.defensive_chance + defensive_chance_bonus, 0.0, 1.0)
	if aggression > 0.0:
		ai.tier_weights_full_hp = _aggressive(ai.tier_weights_full_hp)
		ai.tier_weights_low_hp = _aggressive(ai.tier_weights_low_hp)
	d.ai = ai
	inst.data = d


## Geser bobot tier [light, medium, heavy] ke arah serangan berat.
func _aggressive(w: PackedInt32Array) -> PackedInt32Array:
	var target := [0.0, 1.0, 4.0]
	var out := PackedInt32Array()
	for i in 3:
		var base := float(w[i]) if i < w.size() else 0.0
		out.append(maxi(0, roundi(lerpf(base * 4.0, target[i] * 4.0, aggression))))
	return out


## Voura OG: alat beraksi sendiri (tanpa BossTuning), HP & resisten versi awal, aksi "Pulihkan Alat".
func _apply_voura_og(inst: EnemyInstance) -> void:
	var cfg := RunState.config()
	var d: EnemyData = inst.data.duplicate()
	inst.tuning = null
	inst.damage_mult = 1.0
	inst.shield_mult = 1.0
	if inst.is_part():
		var og := int(VOURA_OG_PART_HP.get(d.id, d.max_hp))
		inst.max_hp = maxi(1, roundi(og * cfg.hp_scale(int(d.category))))
	else:
		inst.max_hp = maxi(1, roundi(VOURA_OG_BODY_HP * cfg.hp_scale(int(d.category))))
		d.damage_taken_while_parts = 0.5
		var revive := EnemyAction.new()
		revive.display_name = "Pulihkan Alat"
		revive.kind = EnemyAction.Kind.SPECIAL
		revive.revive_part = true
		revive.revive_hp_percent = 0.5
		revive.cooldown = 3
		revive.min_turn = 3
		var acts: Array[EnemyAction] = []
		acts.append_array(d.actions)
		acts.append(revive)
		d.actions = acts
		var ai: EnemyAIProfile = d.ai.duplicate() if d.ai != null else EnemyAIProfile.new()
		ai.special_chance = 0.25          # angka ai_voura versi awal
		d.ai = ai
	inst.hp = inst.max_hp
	inst.data = d
