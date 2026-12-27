class_name TutorialDirector
extends RefCounted
## Stage tutorial: peta tetap, musuh tetap, dan dialog Morren di momen tertentu.
## Urutan ruangan: Battle -> Event -> Treasure -> Battle 2 -> Shop -> Elite -> Safe -> Boss (Voura).
## Semua naskah ada di data/story/tut_*.tres.

const ROOM_ORDER := [0, 2, 4, 0, 3, 1, 5, 6]     # tipe node map_node.gd (0 battle, 2 event, ...)
const BOSS_HP_FLOOR := 0.85        # HP Voura tidak bisa turun di bawah 85% di tutorial
const BOSS_FATAL_TURN := 4          # awal giliran ke-4: Voura melancarkan serangan mematikan
const BOSS_TAUNT_TURN := 2
const SAVE_HP_PERCENT := 0.7        # Morren memulihkan HP ke 70% kalau pemain tumbang

## Kunci "@focus" yang dikenal battle (lihat battle_controller.gd tutorial_focus). "drag" = demo geser kartu.
const FOCUS_KEYS := ["hp", "hud", "tools", "status", "player", "enemy", "intent", "enemy_hp", "enemy_status",
	"hand", "card", "card_fundalized", "card_remained", "fundalized", "end_turn", "discard", "ink", "deck", "book",
	"droplets", "drag"]

## Kartu yang "ditemukan Morren" dan diberikan di battle 2 tutorial (contoh Fundalized & Remained)
const FOUND_CARDS := ["sumber_tinta", "tameng_siaga"]

## Dialog yang sudah diputar (supaya tidak berulang dalam satu tutorial)
static var seen := {}


static func active() -> bool:
	return RunState.active and RunState.mode == "tutorial"


static func reset() -> void:
	seen.clear()
	skip_tutorial = false


## Dialog cerita tutorial yang tetap diputar walau pemain menekan "Lewati Tutorial"
const STORY_IDS := ["tut_wake", "tut_boss_pre", "tut_boss_mid", "tut_boss_fatal", "tut_fall", "tut_abyss", "tut_saved"]
## true = pemain menekan "Lewati Tutorial": penjelasan Morren berikutnya dilewati (cerita tetap diputar)
static var skip_tutorial := false


## Putar naskah sekali saja per tutorial. Return true kalau diputar.
static func once(host: Node, id: String, opts := {}) -> bool:
	if not active() or seen.has(id):
		return false
	seen[id] = true
	if skip_tutorial and not STORY_IDS.has(id):
		return false
	var o := with_focus(host, opts)
	o["tutorial"] = not STORY_IDS.has(id)
	await VNOverlay.play(host, id, o)
	return true


## Scene yang punya tutorial_focus(kunci) -> Rect2 mendukung "@focus" (sorotan + zoom) di naskah.
static func with_focus(host: Node, opts := {}) -> Dictionary:
	var o := opts.duplicate()
	if host != null and host.has_method("tutorial_focus") and not o.has("focus"):
		o["focus"] = Callable(host, "tutorial_focus")
		if host is Control and not o.has("zoom_target"):
			o["zoom_target"] = host
	return o


## Peta tutorial: START + 8 ruangan berurutan (tanpa cabang).
static func build_map() -> void:
	var map := RunState.map_state()
	if map == null:
		return
	var nodes: Array = [{"step": 0, "lane": 0, "type": 7, "pos": Vector2(330, 470)}]
	var ys := [560, 660, 560, 700, 600, 520, 640, 580]
	for i in ROOM_ORDER.size():
		nodes.append({"step": i + 1, "lane": 0, "type": ROOM_ORDER[i], "pos": Vector2(480 + i * 168, ys[i])})
	var edges: Array = []
	for i in ROOM_ORDER.size():
		edges.append(Vector2i(i, i + 1))
	map.set_map(nodes, edges)


static func give_found_cards() -> void:
	if RunState.inventory == null:
		return
	var have := {}
	for c in RunState.inventory.deck:
		have[c.id] = true
	for id in FOUND_CARDS:
		if have.has(id):
			continue   # sudah pernah diberikan (mis. tutorial dilanjutkan dari save)
		var c := CardDatabase.template(id)
		if c != null:
			RunState.inventory.add_card(c)


## Masuk battle pertama langsung dari adegan bangun (tanpa membuka peta dulu).
static func enter_first_battle() -> void:
	var map := RunState.map_state()
	if map != null and map.has_map:
		map.enter_node(1)


## Musuh tutorial (dipanggil EncounterBuilder kalau mode tutorial).
static func encounter(room: RoomConfig) -> Array[EnemyData]:
	var list: Array[EnemyData] = []
	var id := "brawler"
	match room.type:
		RoomConfig.Type.ELITE:
			id = "empowered_brawler"
		RoomConfig.Type.BOSS:
			id = "voura"
		_:
			id = "brawler" if RunState.battles_won == 0 else "divine_circle"   # battle 2: musuh yang memberi Inked
	var d := EnemyDatabase.get_enemy(id)
	if d != null:
		list.append(d)
	return list


## Battle ke berapa (untuk memilih dialog): "b1", "b2", "elite", "boss"
static func battle_tag(room: RoomConfig) -> String:
	match room.type:
		RoomConfig.Type.ELITE:
			return "elite"
		RoomConfig.Type.BOSS:
			return "boss"
	return "b1" if RunState.battles_won == 0 else "b2"


## Penjelasan status (sekali per status) memakai deskripsi di StatusManager.
## Penjelasan status dari Morren (gaya keterangan, bukan rumus). Angka persisnya ada di tooltip ikon.
const STATUS_TUTORIAL := {
	"piercing": "Ini efek Piercing! Dengan efek ini seranganmu jadi lebih tajam: damage-nya bertambah, dan sebagian bisa menembus shield musuh.",
	"fortified": "Ini efek Fortified. Badanmu jadi lebih keras, jadi tiap pukulan yang kamu terima berkurang damage-nya. Efeknya pelan-pelan menipis tiap giliran.",
	"counter": "Ini efek Counter! Tiap kali kamu diserang, kamu otomatis membalas, bahkan kalau serangannya tertahan shield. Makin sering dipakai, makin habis.",
	"new_ink": "Ini efek New Ink. Tinta segar mengalir di badanmu, jadi di awal giliran berikutnya HP-mu pulih sedikit.",
	"inked": "Hati-hati, ini efek Inked. Tintanya menodai tanganmu, jadi seranganmu jadi lebih lemah untuk sementara.",
	"dried": "Ini efek Dried Ink. Tintamu mengering, jadi shield yang kamu dapat berkurang. Untungnya tidak bertahan lama.",
	"vulnerable": "Ini efek Rentan. Yang kena jadi lebih empuk, jadi tiap pukulan yang diterimanya makin sakit. Ada kartu yang bisa meledakkan efek ini!",
	"painted": "Gawat, ini efek Painted! Yang kena dicat sampai tidak bisa bergerak, jadi giliran berikutnya dilewati.",
}


## on_player: status itu menempel di Nira (sorot baris status Nira) atau di musuh.
static func status_script(key: String, on_player := true) -> DialogueScript:
	var nm := str(StatusManager.STATUS_NAMES.get(key, key))
	var s := DialogueScript.new()
	var bad := StatusManager.DEBUFF_KEYS.has(key)
	var expr := "worried" if bad == on_player else "happy"   # debuff di Nira / buff di musuh = cemas
	var who := "kamu" if on_player else "monster itu"
	var info := str(STATUS_TUTORIAL.get(key, StatusManager.STATUS_DESC.get(key, "")))
	var tail := "Arahkan kursor ke ikonnya kalau mau lihat angka persisnya."
	if not on_player:
		tail = ("Bagus, monster itu yang kena! " if bad else "Monster itu yang dapat efek ini, jadi waspada. ") + tail
	s.text = "@focus %s\nmorren:point: Lihat ikon baru di %s? Itu %s.\nmorren:%s: %s\nmorren:neutral: %s" % [
		"status" if on_player else "enemy_status", who, nm, expr, info, tail]
	return s
