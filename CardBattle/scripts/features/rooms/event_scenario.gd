@tool
class_name EventScenario
extends Resource
## Satu skenario event room, contoh: "Kamu menemukan botol misterius". Pemain memilih:
##   1. accept_text (misal "Buka botolnya") -> 1 hasil acak dari `outcomes` (bisa positif / negatif)
##   2. leave_text  (misal "Biarkan saja")  -> pergi tanpa efek

@export var title: String = "Event"
@export_multiline var description: String = ""
@export var accept_text: String = "Ambil"
@export var leave_text: String = "Tinggalkan"
## Hasil yang mungkin. `harmful` = hasil negatif, `text` = cerita hasilnya, `weight` = bobot
@export var outcomes: Array[RoomOption] = []
## Muncul acak berdasarkan bobot
@export var weight: int = 10
