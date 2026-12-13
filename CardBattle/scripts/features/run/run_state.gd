class_name RunState
extends RefCounted
## State satu run yang hidup lintas scene (static, tanpa autoload): pola gambar, HP pemain,
## inventory, dan room yang sedang dimainkan. Dibersihkan saat run baru dimulai atau run berakhir.
## Belum disimpan ke file: save/load run adalah bagian sprint progression.

const RUN_CONFIG_PATH := "res://data/run_config.tres"
const STATUS_CONFIG_PATH := "res://data/status_config.tres"
const ROOM_PATHS := {
	RoomConfig.Type.NORMAL: "res://data/rooms/normal_battle.tres",
	RoomConfig.Type.ELITE: "res://data/rooms/elite_battle.tres",
	RoomConfig.Type.BOSS: "res://data/rooms/boss_battle.tres",
}
const ALL_SHAPES: Array[String] = ["line", "square", "triangle", "circle"]

static var active := false
static var shapes: Array[String] = []
static var inventory := RunInventory.new()
static var hp := 0
static var max_hp := 0
static var current_room: RoomConfig.Type = RoomConfig.Type.NORMAL
static var battles_won := 0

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
static func start_new_run(selected_shapes: Array) -> void:
	var cfg := config()
	shapes.assign(selected_shapes if not selected_shapes.is_empty() else ALL_SHAPES)
	inventory = RunInventory.new()
	inventory.max_slots = cfg.tool_slots
	inventory.droplets = cfg.starting_droplets
	for card in cfg.starter_deck:
		if card != null:
			inventory.deck.append(card.make_instance())
	max_hp = cfg.player_max_hp
	hp = max_hp
	current_room = RoomConfig.Type.NORMAL
	battles_won = 0
	active = true


## Run selesai (kalah / boss dikalahkan). Semua isi run dibuang.
static func end_run() -> void:
	active = false
	inventory = RunInventory.new()
	battles_won = 0


## Dipakai kalau scene battle dijalankan langsung dari editor (F6) tanpa lewat menu.
static func ensure_active() -> void:
	if not active:
		start_new_run(ALL_SHAPES)
