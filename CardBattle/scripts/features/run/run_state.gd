class_name RunState
extends RefCounted
## State satu run yang hidup lintas scene (static, tanpa autoload): pola gambar, HP pemain,
## inventory, dan room yang sedang dimainkan. Dibersihkan saat run baru dimulai atau run berakhir.
## Tidak disimpan ke file (sesuai keputusan tim). Yang permanen hanya MetaProgress (Pure Ink & upgrade).
## Peta dungeon disimpan terpisah di autoload RunStateMap (dibuat tim map).

const RUN_CONFIG_PATH := "res://data/run_config.tres"
const STATUS_CONFIG_PATH := "res://data/status_config.tres"
const ROOM_PATHS := {
	RoomConfig.Type.NORMAL: "res://data/rooms/normal_battle.tres",
	RoomConfig.Type.ELITE: "res://data/rooms/elite_battle.tres",
	RoomConfig.Type.BOSS: "res://data/rooms/boss_battle.tres",
}
const ALL_SHAPES: Array[String] = ["line", "square", "triangle", "circle"]
const SHAPE_NAMES := {"line": "Garis", "square": "Kotak", "triangle": "Segitiga", "circle": "Lingkaran"}


## Nama pola gambar untuk ditampilkan ("circle" -> "Lingkaran").
static func shape_label(id: String) -> String:
	return str(SHAPE_NAMES.get(id, id))

static var active := false
static var shapes: Array[String] = []
static var inventory := RunInventory.new()
static var hp := 0
static var max_hp := 0
static var deck_packs: Array[String] = []   # id paket deck yang dipakai run ini
static var current_room: RoomConfig.Type = RoomConfig.Type.NORMAL
static var battles_won := 0
static var elite_defeated := false
## Mode run: "story" (run utama, outro saat Voura kalah), "tutorial" (stage pendek terpandu Morren),
## "arcade" (tanpa cerita, setelah Voura bisa lanjut ke putaran berikutnya yang lebih sulit).
static var mode := "story"
static var arcade_loop := 1           # putaran Arcade (1 = pertama)   # Elite sudah dikalahkan -> battle normal berikutnya lebih ramai
static var rooms_entered := 0
## Pure Ink yang didapat di run ini (sudah langsung masuk ke MetaProgress) + rinciannya untuk layar akhir.
static var pure_ink_earned := 0
static var pure_ink_breakdown: Dictionary = {}   # "Room dijelajahi" -> jumlah
## Hasil run terakhir untuk layar menang / kalah
static var last_run_won := false

static var _config: RunConfig
static var _status: StatusConfig


static func config() -> RunConfig:
	if _config == null:
		_config = load(RUN_CONFIG_PATH) as RunConfig
		if _config == null:
			push_error("RunState: %s tidak ditemukan, memakai angka default" % RUN_CONFIG_PATH)
			_config = RunConfig.new()
	return _config


static func status_config() -> StatusConfig:
	if _status == null:
		_status = load(STATUS_CONFIG_PATH) as StatusConfig
		if _status == null:
			_status = StatusConfig.new()
	return _status


static func room_config(type: RoomConfig.Type = current_room) -> RoomConfig:
	var room := load(ROOM_PATHS.get(type, ROOM_PATHS[RoomConfig.Type.NORMAL])) as RoomConfig
	return room if room != null else RoomConfig.new()


## Mulai run baru: inventory, HP, dan deck kembali ke awal.
static func start_new_run(selected_shapes: Array, pack_ids: Array = [], run_mode := "story") -> void:
	var cfg := config()
	mode = run_mode
	arcade_loop = 1
	shapes.assign(selected_shapes if not selected_shapes.is_empty() else ALL_SHAPES)
	inventory = RunInventory.new()
	inventory.max_slots = cfg.tool_slots
	inventory.droplets = cfg.starting_droplets
	for card in cfg.starter_deck:
		if card != null:
			inventory.deck.append(card.make_instance())
	# Paket deck yang dicentang di menu (data/decks/*.tres)
	deck_packs.clear()
	for pack in cfg.deck_packs:
		if pack != null and pack_ids.has(pack.id) and MetaProgress.is_pack_unlocked(pack):
			deck_packs.append(pack.id)
			for card in pack.cards:
				if card != null:
					inventory.deck.append(card.make_instance())
	max_hp = cfg.player_max_hp + MetaProgress.bonus_max_hp()   # + upgrade permanen
	hp = max_hp
	current_room = RoomConfig.Type.NORMAL
	battles_won = 0
	elite_defeated = false
	rooms_entered = 0
	pure_ink_earned = 0
	pure_ink_breakdown.clear()
	active = true
	var map := map_state()
	if map != null:
		map.new_run()   # run baru = peta baru


## Run selesai (kalah / boss dikalahkan / menyerah). Semua isi run dibuang, Pure Ink tetap.
## Statistik untuk layar akhir (pure_ink_earned, battles_won, ...) tetap bisa dibaca sampai run berikutnya.
static func end_run(won := false) -> void:
	if active and mode != "tutorial":
		MetaProgress.record_run(won)
	last_run_won = won
	active = false
	RunSave.delete_save()   # run yang sudah selesai tidak bisa dilanjutkan
	inventory = RunInventory.new()
	var map := map_state()
	if map != null:
		map.new_run()


## Tambah Pure Ink (langsung disimpan permanen). reason dipakai untuk rincian di layar akhir.
static func earn_pure_ink(n: int, reason: String) -> void:
	if n <= 0 or not active:
		return
	MetaProgress.add_pure_ink(n)
	pure_ink_earned += n
	pure_ink_breakdown[reason] = int(pure_ink_breakdown.get(reason, 0)) + n


## Dipanggil setiap kali pemain masuk ke room dari map.
static func on_room_entered() -> void:
	rooms_entered += 1
	earn_pure_ink(MetaProgress.config().per_room_entered, "Room dijelajahi")


## Dipanggil saat menang battle.
static func on_battle_won(room_type: RoomConfig.Type) -> void:
	battles_won += 1
	var mc := MetaProgress.config()
	match room_type:
		RoomConfig.Type.NORMAL:
			earn_pure_ink(mc.normal_battle_win, "Battle normal")
		RoomConfig.Type.ELITE:
			elite_defeated = true
			earn_pure_ink(mc.elite_battle_win, "Battle elite")
		RoomConfig.Type.BOSS:
			earn_pure_ink(mc.boss_battle_win, "Boss dikalahkan")


## Autoload peta (RunStateMap) kalau ada. Null saat test tanpa scene tree.
static func map_state() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	return tree.root.get_node_or_null("RunStateMap")


## Progres dalam peta 0.0 (awal) - 1.0 (boss). Dipakai safe room untuk besar heal.
static func map_progress() -> float:
	var map := map_state()
	if map == null or map.map_nodes.is_empty():
		return 0.0
	var node: Dictionary = map.current_node()
	var max_step := 1
	for n in map.map_nodes:
		max_step = maxi(max_step, int(n["step"]))
	return clampf(float(node.get("step", 0)) / float(max_step), 0.0, 1.0)


## Heal pemain (maks max_hp). Mengembalikan HP yang benar-benar pulih.
static func heal(amount: int) -> int:
	var before := hp
	hp = clampi(hp + amount, 0, max_hp)
	return hp - before


## Dipakai kalau scene battle dijalankan langsung dari editor (F6) tanpa lewat menu.
static func ensure_active() -> void:
	if not active:
		start_new_run(ALL_SHAPES)
