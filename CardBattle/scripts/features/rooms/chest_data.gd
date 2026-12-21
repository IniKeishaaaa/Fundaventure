@tool
class_name ChestData
extends Resource
## Satu jenis peti treasure (Bronze / Silver / Gold).

@export var display_name: String = "Bronze Chest"
@export var color: Color = Color(0.72, 0.45, 0.25)
## Gambar peti (kosong = kotak warna placeholder)
@export var texture: Texture2D
## Peluang muncul (bobot, bukan persen). Makin langka = makin kecil
@export var weight: int = 60
## Jumlah hadiah yang diambil acak dari `items` (tanpa duplikat)
@export var item_count: int = 2
@export var items: Array[RoomOption] = []
## Hadiah yang SELALU didapat dari peti ini (di luar `items` acak). Contoh: pilih 1 dari 3 kartu rarity tinggi.
@export var guaranteed: Array[RoomOption] = []
