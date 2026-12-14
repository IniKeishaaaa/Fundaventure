@tool
class_name TreasureConfig
extends Resource
## Treasure room (res://data/rooms/treasure_room.tres).

@export_multiline var description: String = "Sebuah peti tergeletak di ujung lorong. Buka untuk melihat isinya."
@export var chests: Array[ChestData] = []


func roll_chest() -> ChestData:
	var total := 0
	for c in chests:
		total += maxi(0, c.weight)
	if total <= 0:
		return chests[0] if not chests.is_empty() else ChestData.new()
	var roll := randi() % total
	for c in chests:
		roll -= maxi(0, c.weight)
		if roll < 0:
			return c
	return chests[0]
