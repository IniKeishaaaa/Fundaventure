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
