class_name CardDatabase
extends RefCounted
## Membaca semua kartu dari res://data/cards/*.tres.
## Menambah kartu baru: duplikat salah satu .tres di folder itu, ganti `id` (harus unik) dan isinya.
##
## Kunci "fx" yang dikenali CardEffectExecutor:
##   dmg, shield                  : angka dasar (dikali persen akurasi gambar)
##   all_enemies                  : true = dmg / debuff kena ke semua musuh
##   dmg_per_shield_card          : + N dmg per kartu defensif di tangan
##   dmg_per_piercing             : + N dmg per stack piercing
##   dmg_per_inked / dmg_per_dried: + N dmg per stack inked / dried ink di musuh target
##   shield_per_offensive_card    : + N shield per kartu ofensif di tangan
##   shield_per_fortified         : + N shield per stack fortified shield
##   discard, discard_bonus       : buang N kartu dari tangan, + bonus per kartu yang dibuang
##   held_dmg, held_shield        : remained, + N per turn kartu ditahan di tangan
##   held_cost                    : remained, ink cost -N per turn kartu ditahan
##   piercing, fortified, counter, new_ink : tambah stack ke player
##   fortified_if_shield, new_ink_low_hp   : bonus stack bersyarat
##   inked, dried                 : tambah stack ke musuh
##   draw, draw_bonus_type, draw_discard   : tarik kartu (+1 kalau ada kartu tipe tertentu / lalu buang N)
##   ink                          : tambah ink poin
##   shield_tax                   : kurangi persen shield (0.05 = 5%)
##   passive                      : "counter_each_turn" / "counter_on_hit"
##   burst_buffs                  : dmg per stack, semua buff dihapus
##   double_buffs                 : semua stack buff x2
##   zero_cost_pick               : pilih 1 kartu di tangan, ink cost jadi 0

const CARD_DIR := "res://data/cards/"

static var _cache: Dictionary = {}   # id -> CardData (template, jangan diubah saat battle)


static func _load_all() -> void:
	if not _cache.is_empty():
		return
	for file in ResourceLoader.list_directory(CARD_DIR):
		if not file.ends_with(".tres"):
			continue
		var card := load(CARD_DIR + file) as CardData
		if card == null or card.id == "":
			push_warning("CardDatabase: %s bukan CardData yang valid" % file)
			continue
		if _cache.has(card.id):
			push_warning("CardDatabase: id kartu ganda '%s' (%s)" % [card.id, file])
			continue
		_cache[card.id] = card


## Semua template kartu (urut berdasarkan id).
static func all_templates() -> Array[CardData]:
	_load_all()
	var list: Array[CardData] = []
	var ids := _cache.keys()
	ids.sort()
	for id in ids:
		list.append(_cache[id])
	return list


## Kartu baru (instance segar) berdasarkan id. null kalau tidak ada.
static func create(id: String) -> CardData:
	_load_all()
	var tpl: CardData = _cache.get(id)
	return tpl.make_instance() if tpl != null else null


static func template(id: String) -> CardData:
	_load_all()
	return _cache.get(id)
