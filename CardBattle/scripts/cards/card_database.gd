@tool
class_name CardDatabase
extends RefCounted

# Daftar kartu sesuai GDD (Offensive 12, Defensive 10, Buff 16, Debuff 6).
# Setiap kartu dibuat sebagai instance BARU supaya tiap kartu di deck berdiri sendiri.
#
# Kunci "fx" yang dikenali battle.gd:
#   dmg, shield                  : angka dasar (dikali persen akurasi gambar)
#   dmg_per_shield_card          : + N dmg per kartu defensif di tangan
#   dmg_per_piercing             : + N dmg per stack piercing
#   dmg_per_inked / dmg_per_dried: + N dmg per stack inked / dried ink di musuh
#   shield_per_offensive_card    : + N shield per kartu ofensif di tangan
#   shield_per_fortified         : + N shield per stack fortified shield
#   discard, discard_bonus       : buang N kartu dari tangan, + bonus per kartu yang dibuang
#   held_dmg, held_shield        : remained, + N per turn kartu ditahan di tangan
#   held_cost                    : remained, ink cost -N per turn kartu ditahan
#   piercing, fortified, counter, new_ink : tambah stack ke player
#   fortified_if_shield, new_ink_low_hp   : bonus stack bersyarat
#   inked, dried                 : tambah stack ke musuh
#   draw, draw_bonus_type, draw_discard   : tarik kartu (+1 kalau ada kartu tipe tertentu / lalu buang N)
#   ink                          : tambah ink poin
#   shield_tax                   : kurangi persen shield (0.05 = 5%)
#   passive                      : "counter_each_turn" / "counter_on_hit"
#   burst_buffs                  : dmg per stack, semua buff dihapus
#   double_buffs                 : semua stack buff x2
#   zero_cost_pick               : pilih 1 kartu di tangan, ink cost jadi 0

static func _c(id: String, card_name: String, cost: int, type: CardData.Type, desc: String, detail: String, fx: Dictionary, remained := false, fundalized := false) -> CardData:
	var c := CardData.new()
	c.id = id
	c.display_name = card_name
	c.ink_cost = cost
	c.base_cost = cost
	c.type = type
	c.value = int(fx.get("dmg", fx.get("shield", 0)))
	c.description = desc
	c.detail = detail
	c.fx = fx
	c.remained = remained
	c.fundalized = fundalized
	c.icon_path = GameAssets.CARD_FOLDER + id + ".png"
	return c


# ===== OFENSIF =====
static func tebas() -> CardData:
	return _c("tebas", "Tebas", 1, CardData.Type.OFFENSIVE, "Beri 14 damage", "Dealt 14 dmg to 1 enemy", {"dmg": 14})

static func goresan() -> CardData:
	return _c("goresan", "Goresan", 1, CardData.Type.OFFENSIVE, "+5 shield, beri 4 damage", "Gain 5 shield and dealt 4 dmg to 1 enemy", {"shield": 5, "dmg": 4})

static func tusukan() -> CardData:
	return _c("tusukan", "Tusukan", 2, CardData.Type.OFFENSIVE, "Beri 22 damage", "Dealt 22 dmg to 1 enemy", {"dmg": 22})

static func tusuk_jaga() -> CardData:
	return _c("tusuk_jaga", "Tusuk Jaga", 2, CardData.Type.OFFENSIVE, "+14 shield, beri 15 damage", "Gain 14 shield and dealt 15 dmg to 1 enemy", {"shield": 14, "dmg": 15})

static func coret_brutal() -> CardData:
	return _c("coret_brutal", "Coret Brutal", 3, CardData.Type.OFFENSIVE, "38 dmg. Buang 2 kartu, +2 dmg tiap kartu", "Dealt 38 dmg to 1 enemy, discard 2 cards. Gain 2 dmg per discarded card", {"dmg": 38, "discard": 2, "discard_bonus": 2})

static func hujan_tinta() -> CardData:
	return _c("hujan_tinta", "Hujan Tinta", 1, CardData.Type.OFFENSIVE, "10 dmg ke semua musuh", "Dealt 10 dmg to all enemies", {"dmg": 10})

static func badai_tinta() -> CardData:
	return _c("badai_tinta", "Badai Tinta", 2, CardData.Type.OFFENSIVE, "19 dmg ke semua musuh", "Dealt 19 dmg to all enemies", {"dmg": 19})

static func sayat_tameng() -> CardData:
	return _c("sayat_tameng", "Sayat Tameng", 1, CardData.Type.OFFENSIVE, "4 dmg tiap kartu shield di tangan", "Dealt 4 dmg to 1 enemy for every shield card in hand", {"dmg_per_shield_card": 4})

static func tembus_tinta() -> CardData:
	return _c("tembus_tinta", "Tembus Tinta", 2, CardData.Type.OFFENSIVE, "15 dmg, +2 per Piercing", "Dealt 15 dmg to 1 enemy, +2 dmg per Piercing stack", {"dmg": 15, "dmg_per_piercing": 2})

static func tusuk_beruntun() -> CardData:
	return _c("tusuk_beruntun", "Tusuk Beruntun", 1, CardData.Type.OFFENSIVE, "2 dmg per Piercing", "Dealt 2 dmg for every Piercing stack", {"dmg_per_piercing": 2})

static func pena_dendam() -> CardData:
	return _c("pena_dendam", "Pena Dendam", 2, CardData.Type.OFFENSIVE, "20 dmg, +5 per turn ditahan. Remained", "Dealt 20 dmg to 1 enemy. If kept in hand, dmg +5 per turn. Remained", {"dmg": 20, "held_dmg": 5}, true)

static func sketsa_tunggu() -> CardData:
	return _c("sketsa_tunggu", "Sketsa Tunggu", 3, CardData.Type.OFFENSIVE, "30 dmg, cost -1 per turn ditahan. Remained", "Dealt 30 dmg to 1 enemy. If kept in hand, ink cost -1 per turn. Remained", {"dmg": 30, "held_cost": 1}, true)


# ===== DEFENSIF =====
static func perisai_tinta() -> CardData:
	return _c("perisai_tinta", "Perisai Tinta", 1, CardData.Type.DEFENSIVE, "Dapat 10 shield", "Gain 10 shield", {"shield": 10})

static func tameng_balas() -> CardData:
	return _c("tameng_balas", "Tameng Balas", 1, CardData.Type.DEFENSIVE, "+5 shield, beri 4 damage", "Gain 5 shield and dealt 4 dmg to 1 enemy", {"shield": 5, "dmg": 4})

static func dinding_tinta() -> CardData:
	return _c("dinding_tinta", "Dinding Tinta", 2, CardData.Type.DEFENSIVE, "Dapat 20 shield", "Gain 20 shield", {"shield": 20})

static func benteng() -> CardData:
	return _c("benteng", "Benteng", 2, CardData.Type.DEFENSIVE, "+14 shield, beri 15 damage", "Gain 14 shield and dealt 15 dmg to 1 enemy", {"shield": 14, "dmg": 15})

static func dinding_kurban() -> CardData:
	return _c("dinding_kurban", "Dinding Kurban", 3, CardData.Type.DEFENSIVE, "38 shield. Buang 2 kartu, +2 tiap kartu", "Gain 38 shield, discard 2 cards. Gain 2 shield per discarded card", {"shield": 38, "discard": 2, "discard_bonus": 2})

static func tembok_tumbuh() -> CardData:
	return _c("tembok_tumbuh", "Tembok Tumbuh", 2, CardData.Type.DEFENSIVE, "17 shield, +3 per turn ditahan. Remained", "Gain 17 shield. If kept in hand, shield +3 per turn. Remained", {"shield": 17, "held_shield": 3}, true)

static func tembok_hemat() -> CardData:
	return _c("tembok_hemat", "Tembok Hemat", 2, CardData.Type.DEFENSIVE, "24 shield, cost -1 per turn ditahan. Remained", "Gain 24 shield. If kept in hand, ink cost -1 per turn. Remained", {"shield": 24, "held_cost": 1}, true)

static func tameng_agresif() -> CardData:
	return _c("tameng_agresif", "Tameng Agresif", 1, CardData.Type.DEFENSIVE, "4 shield tiap kartu ofensif di tangan", "Gain 4 shield for every offensive card in hand", {"shield_per_offensive_card": 4})

static func baja_tinta() -> CardData:
	return _c("baja_tinta", "Baja Tinta", 2, CardData.Type.DEFENSIVE, "15 shield, +2 per Fortified", "Gain 15 shield, +2 shield per Fortified Shield stack", {"shield": 15, "shield_per_fortified": 2})

static func lapis_baja() -> CardData:
	return _c("lapis_baja", "Lapis Baja", 1, CardData.Type.DEFENSIVE, "2 shield per Fortified", "Gain 2 shield for every Fortified Shield stack", {"shield_per_fortified": 2})


# ===== BUFF =====
static func balas_tetap() -> CardData:
	return _c("balas_tetap", "Balas Tetap", 2, CardData.Type.BUFF, "Tiap turn +1 Counter kalau punya shield", "Gain 1 stack of Counter atk every turn if you have shield. Fundalized", {"passive": "counter_each_turn"}, false, true)

static func asah_tembus() -> CardData:
	return _c("asah_tembus", "Asah Tembus", 1, CardData.Type.BUFF, "+1 Piercing", "Gain 1 stack of Piercing", {"piercing": 1})

static func asah_baja() -> CardData:
	return _c("asah_baja", "Asah Baja", 1, CardData.Type.BUFF, "+1 Fortified Shield", "Gain 1 stack of Fortified shield", {"fortified": 1})

static func siap_balas() -> CardData:
	return _c("siap_balas", "Siap Balas", 1, CardData.Type.BUFF, "+1 Counter Atk", "Gain 1 stack of Counter atk", {"counter": 1})

static func tinta_baru() -> CardData:
	return _c("tinta_baru", "Tinta Baru", 0, CardData.Type.BUFF, "+1 New Ink", "Gain 1 stack of New ink", {"new_ink": 1})

static func tarik_dua() -> CardData:
	return _c("tarik_dua", "Tarik Dua", 0, CardData.Type.BUFF, "Tarik 2 kartu", "Draw 2 cards from deck", {"draw": 2})

static func tarik_pilih() -> CardData:
	return _c("tarik_pilih", "Tarik Pilih", 1, CardData.Type.BUFF, "Tarik 3 kartu, buang 1", "Draw 3 cards from deck and discard 1 card", {"draw": 3, "draw_discard": 1})

static func isi_tinta() -> CardData:
	return _c("isi_tinta", "Isi Tinta", 1, CardData.Type.BUFF, "+2 Ink poin", "Gain 2 ink poin", {"ink": 2})

static func intip_serang() -> CardData:
	return _c("intip_serang", "Intip Serang", 1, CardData.Type.BUFF, "Tarik 2, ada ofensif = tarik 1 lagi", "Draw 2 cards, if one of them is offensive, draw one more card", {"draw": 2, "draw_bonus_type": "offensive"})

static func intip_jaga() -> CardData:
	return _c("intip_jaga", "Intip Jaga", 1, CardData.Type.BUFF, "Tarik 2, ada defensif = tarik 1 lagi", "Draw 2 cards, if one of them is defensive, draw one more card", {"draw": 2, "draw_bonus_type": "defensive"})

static func tinta_pulih() -> CardData:
	return _c("tinta_pulih", "Tinta Pulih", 1, CardData.Type.BUFF, "+2 New Ink, HP < 50% +1 lagi", "Gain 2 stacks of New ink, if your health is below 50%, gain 1 more", {"new_ink": 2, "new_ink_low_hp": 1})

static func baja_ganda() -> CardData:
	return _c("baja_ganda", "Baja Ganda", 2, CardData.Type.BUFF, "+3 Fortified, punya shield +1 lagi", "Gain 3 stacks of Fortified shield, if you have shield, gain 1 more", {"fortified": 3, "fortified_if_shield": 1})

static func balas_dendam() -> CardData:
	return _c("balas_dendam", "Balas Dendam", 2, CardData.Type.BUFF, "Tiap kena hit +1 Counter", "Gain 1 stack of Counter atk every time you got hit. Fundalized", {"passive": "counter_on_hit"}, false, true)

static func ledakan_buff() -> CardData:
	return _c("ledakan_buff", "Ledakan Buff", 3, CardData.Type.BUFF, "Ubah semua stack buff jadi damage, buff hilang", "Accumulate all buffs, deal damage per stack, then remove all buffs", {"burst_buffs": 5})

static func gandakan() -> CardData:
	return _c("gandakan", "Gandakan Buff", 3, CardData.Type.BUFF, "Semua buff x2", "Double all of your buffs", {"double_buffs": true})

static func potong_biaya() -> CardData:
	return _c("potong_biaya", "Potong Biaya", 2, CardData.Type.BUFF, "Pilih 1 kartu, cost jadi 0", "Select one of your cards to turn its ink cost to 0", {"zero_cost_pick": true})


# ===== DEBUFF =====
static func cipratan() -> CardData:
	return _c("cipratan", "Cipratan", 1, CardData.Type.DEBUFF, "Musuh +1 Inked", "Give 1 enemy 1 stack of Inked", {"inked": 1})

static func tinta_kering() -> CardData:
	return _c("tinta_kering", "Tinta Kering", 1, CardData.Type.DEBUFF, "Musuh +1 Dried Ink", "Give 1 enemy 1 stack of Dried ink", {"dried": 1})

static func letupan_basah() -> CardData:
	return _c("letupan_basah", "Letupan Basah", 2, CardData.Type.DEBUFF, "2 dmg per Inked di musuh", "Dealt 2 dmg for every stack of Inked on enemy", {"dmg_per_inked": 2})

static func letupan_kering() -> CardData:
	return _c("letupan_kering", "Letupan Kering", 2, CardData.Type.DEBUFF, "2 dmg per Dried Ink di musuh", "Dealt 2 dmg for every stack of Dried ink on enemy", {"dmg_per_dried": 2})

static func siram_tinta() -> CardData:
	return _c("siram_tinta", "Siram Tinta", 2, CardData.Type.DEBUFF, "5 dmg ke semua musuh, +1 Inked", "Dealt 5 dmg to all enemies and give them 1 stack of Inked", {"dmg": 5, "inked": 1})

static func tukar_tameng() -> CardData:
	return _c("tukar_tameng", "Tukar Tameng", 1, CardData.Type.DEBUFF, "Ambil 5% shield, +1 Ink poin", "Take 5% of your shield, gain 1 ink poin", {"shield_tax": 0.05, "ink": 1})


# ===== DAFTAR KARTU =====
# Semua kartu (dipakai untuk pilihan loot dan mencari kartu berdasarkan nama)
static func all_cards() -> Array[CardData]:
	var list: Array[CardData] = []
	for c in [
		tebas(), goresan(), tusukan(), tusuk_jaga(), coret_brutal(), hujan_tinta(), badai_tinta(),
		sayat_tameng(), tembus_tinta(), tusuk_beruntun(), pena_dendam(), sketsa_tunggu(),
		perisai_tinta(), tameng_balas(), dinding_tinta(), benteng(), dinding_kurban(), tembok_tumbuh(),
		tembok_hemat(), tameng_agresif(), baja_tinta(), lapis_baja(),
		balas_tetap(), asah_tembus(), asah_baja(), siap_balas(), tinta_baru(), tarik_dua(), tarik_pilih(),
		isi_tinta(), intip_serang(), intip_jaga(), tinta_pulih(), baja_ganda(), balas_dendam(),
		ledakan_buff(), gandakan(), potong_biaya(),
		cipratan(), tinta_kering(), letupan_basah(), letupan_kering(), siram_tinta(), tukar_tameng(),
	]:
		list.append(c)
	return list


# Cari kartu baru (instance segar) berdasarkan display_name. null kalau tidak ada.
static func find_by_name(card_name: String) -> CardData:
	for c in all_cards():
		if c.display_name == card_name:
			return c
	return null


# Deck awal. GDD belum menentukan isi deck awal, jadi ini deck sementara yang bisa diubah.
static func build_starter_deck() -> Array[CardData]:
	var cards: Array[CardData] = []
	for i in 4:
		cards.append(tebas())
	for i in 2:
		cards.append(tusukan())
	for i in 4:
		cards.append(perisai_tinta())
	for i in 2:
		cards.append(dinding_tinta())
	cards.append(hujan_tinta())
	cards.append(goresan())
	cards.append(asah_tembus())
	cards.append(asah_baja())
	cards.append(siap_balas())
	cards.append(tinta_baru())
	cards.append(tarik_dua())
	cards.append(isi_tinta())
	cards.append(balas_tetap())
	cards.append(cipratan())
	cards.append(tinta_kering())
	return cards
