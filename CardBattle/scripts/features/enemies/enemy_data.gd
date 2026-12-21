@tool
class_name EnemyData
extends Resource
## Data satu monster (res://data/enemies/*.tres). Ubah HP, atk, aksi, dan AI di Inspector.

enum Category { NORMAL, ELITE, BOSS }

@export var id: String = ""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var category: Category = Category.NORMAL
@export var sprite: Texture2D
## Idle animation (SpriteFrames, animasi "idle"). Kalau diisi, dipakai menggantikan `sprite`.
@export var idle_frames: SpriteFrames
## Ukuran gambar di layar battle
@export var visual_size: Vector2 = Vector2(190, 190)
## Musuh terbang: jarak gambar dari garis pijakan (px). 0 = berdiri di tanah
@export var float_height: float = 0.0
## Besar gerak naik-turun saat terbang (px). 0 = diam
@export var bob_amplitude: float = 0.0
@export var max_hp: int = 100
@export var attack: int = 5
@export var actions: Array[EnemyAction] = []
@export var ai: EnemyAIProfile
## Bisa muncul acak di room sesuai kategorinya (matikan untuk monster khusus summon)
@export var spawn_in_rooms: bool = true

@export_group("Bagian tubuh (boss)")
## Bagian terpisah yang muncul bersama monster ini (contoh: 4 alat Voura). Tiap bagian = monster sendiri
## dengan HP, aksi, dan AI sendiri. Gambarnya ditumpuk di atas gambar monster ini (kanvas harus sama besar).
@export var parts: Array[EnemyData] = []
## Pengali damage yang diterima monster ini selama masih ada bagian yang hidup (0.5 = damage -50%)
@export_range(0.0, 1.0, 0.05) var damage_taken_while_parts: float = 0.5
## Setting balancing boss (pengali HP/damage, revive, jarak & gerak melayang alat). Contoh: data/enemies/voura_tuning.tres
@export var tuning: BossTuning
## Peran bagian ini untuk AI boss: attack (selama ada, boss mode ofensif), defense (shield),
## debuff (debuff ke pemain), buff (buff ke boss & alatnya)
@export_enum("attack", "defense", "debuff", "buff") var part_role: String = "attack"
## Bobot dipilih saat boss memulihkan alat (makin besar makin sering dipulihkan duluan)
@export_range(0, 100) var revive_weight: int = 1
## Posisi kotak info (bar HP, intent) bagian ini: -1 = kiri gambar, 1 = kanan gambar
@export_range(-1, 1) var part_info_side: int = 1


func actions_of(kind: EnemyAction.Kind) -> Array[EnemyAction]:
	var list: Array[EnemyAction] = []
	for a in actions:
		if a != null and a.kind == kind:
			list.append(a)
	return list


static func category_label(c: Category) -> String:
	match c:
		Category.NORMAL:
			return "Normal"
		Category.ELITE:
			return "Elite"
		Category.BOSS:
			return "Boss"
	return ""
