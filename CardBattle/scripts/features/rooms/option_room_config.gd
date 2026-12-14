@tool
class_name OptionRoomConfig
extends Resource
## Event room & safe room (res://data/rooms/event_room.tres, safe_room.tres).

@export var title: String = "Event"
## Teks keterangan acak yang tampil di panel atas
@export_multiline var descriptions: PackedStringArray = []
## Jumlah opsi acak yang ditawarkan
@export var option_count: int = 3
## Maksimal opsi merugikan dalam satu event
@export var max_harmful: int = 1
## Pemain boleh keluar tanpa memilih
@export var allow_leave: bool = true
@export var options: Array[RoomOption] = []

@export_group("Safe room: pilihan heal")
## true = salah satu pilihan selalu heal (safe room)
@export var always_heal_option: bool = false
## Persen heal, dari kecil ke besar (GDD: 20, 35, 50, 70)
@export var heal_tiers: PackedInt32Array = [20, 35, 50, 70]
## Seberapa besar pengaruh progres map (makin dekat boss = heal makin besar)
@export_range(0.0, 1.0) var heal_progress_weight: float = 0.5
## Seberapa besar pengaruh HP yang hilang (HP makin rendah = heal makin besar)
@export_range(0.0, 1.0) var heal_missing_hp_weight: float = 0.5
## Acak tambahan supaya tidak selalu sama
@export_range(0.0, 0.5) var heal_randomness: float = 0.12


## Pilih tier heal (persen) dari progres map & HP pemain.
func roll_heal_percent(progress: float, hp_ratio: float) -> int:
	if heal_tiers.is_empty():
		return 30
	var total_w := maxf(0.001, heal_progress_weight + heal_missing_hp_weight)
	var score := (progress * heal_progress_weight + (1.0 - hp_ratio) * heal_missing_hp_weight) / total_w
	score = clampf(score + randf_range(-heal_randomness, heal_randomness), 0.0, 0.999)
	return heal_tiers[int(score * heal_tiers.size())]
