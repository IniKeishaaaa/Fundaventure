@tool
class_name EventConfig
extends Resource
## Event room (res://data/rooms/event_room.tres): daftar skenario & peluang hasil positif.

@export var title: String = "Event"
## Peluang hasil positif saat pemain memilih aksi (0.65 = 65% positif, 35% negatif)
@export_range(0.0, 1.0) var positive_chance: float = 0.65
@export var scenarios: Array[EventScenario] = []
## Bonus yang selalu ikut kalau hasilnya positif (supaya hadiah event setara Treasure room)
@export var good_bonus: Array[RoomOption] = []


func roll_scenario() -> EventScenario:
	var total := 0
	for s in scenarios:
		total += maxi(0, s.weight)
	if total <= 0:
		return scenarios[0] if not scenarios.is_empty() else EventScenario.new()
	var roll := randi() % total
	for s in scenarios:
		roll -= maxi(0, s.weight)
		if roll < 0:
			return s
	return scenarios[0]


## Hasil acak: positif dengan peluang positive_chance, lalu acak berbobot di dalam kelompoknya.
## Hasil yang tidak mungkin dijalankan (misal hapus tool padahal tidak punya) dilewati.
func roll_outcome(s: EventScenario) -> RoomOption:
	var good: Array = []
	var bad: Array = []
	for o in s.outcomes:
		if o != null and RoomOptionRunner.is_available(o):
			(bad if o.harmful else good).append(o)
	var pool := good if (randf() < positive_chance and not good.is_empty()) or bad.is_empty() else bad
	if pool.is_empty():
		return null
	return OptionRoom._weighted(pool)
