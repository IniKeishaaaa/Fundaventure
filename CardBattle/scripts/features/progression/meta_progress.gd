class_name MetaProgress
extends RefCounted
## Progression PERMANEN (tersimpan di file, tetap ada setelah game ditutup):
## Pure Ink dan level upgrade Max HP. Run yang sedang berjalan TIDAK disimpan.
## File: user://fundaventure_profile.cfg  (Windows: %APPDATA%/Godot/app_userdata/<nama proyek>/)

const DEFAULT_SAVE_PATH := "user://fundaventure_profile.cfg"
## Bisa diganti (dipakai test supaya tidak mengubah save asli)
static var save_path := DEFAULT_SAVE_PATH
const CONFIG_PATH := "res://data/meta_config.tres"

static var pure_ink := 0
static var max_hp_level := 0
static var runs_played := 0
static var runs_won := 0
static var unlocked_packs: Array = []   # id paket deck Advance yang sudah dibeli

static var _loaded := false
static var _config: MetaConfig


static func config() -> MetaConfig:
	if _config == null:
		_config = load(CONFIG_PATH) as MetaConfig
		if _config == null:
			_config = MetaConfig.new()
	return _config


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var cf := ConfigFile.new()
	if cf.load(save_path) != OK:
		return   # belum ada save: mulai dari 0
	pure_ink = int(cf.get_value("profile", "pure_ink", 0))
	max_hp_level = int(cf.get_value("profile", "max_hp_level", 0))
	runs_played = int(cf.get_value("stats", "runs_played", 0))
	runs_won = int(cf.get_value("stats", "runs_won", 0))
	unlocked_packs = cf.get_value("profile", "unlocked_packs", [])


static func save() -> void:
	var cf := ConfigFile.new()
	cf.set_value("profile", "pure_ink", pure_ink)
	cf.set_value("profile", "max_hp_level", max_hp_level)
	cf.set_value("stats", "runs_played", runs_played)
	cf.set_value("stats", "runs_won", runs_won)
	cf.set_value("profile", "unlocked_packs", unlocked_packs)
	var err := cf.save(save_path)
	if err != OK:
		push_warning("MetaProgress: gagal menyimpan profile (%d)" % err)


## Pure Ink langsung disimpan saat didapat, jadi tidak hilang walau run berakhir kalah.
static func add_pure_ink(n: int) -> void:
	ensure_loaded()
	pure_ink = maxi(0, pure_ink + n)
	save()


static func bonus_max_hp() -> int:
	ensure_loaded()
	return max_hp_level * config().max_hp_per_level


static func max_hp_upgrade_cost() -> int:
	ensure_loaded()
	return config().max_hp_cost(max_hp_level)


static func max_hp_maxed() -> bool:
	ensure_loaded()
	return max_hp_level >= config().max_hp_max_level


static func can_buy_max_hp() -> bool:
	return not max_hp_maxed() and pure_ink >= max_hp_upgrade_cost()


static func buy_max_hp() -> bool:
	if not can_buy_max_hp():
		return false
	pure_ink -= max_hp_upgrade_cost()
	max_hp_level += 1
	save()
	return true


## Paket deck bisa dipakai? (terbuka dari awal, atau sudah dibeli)
static func is_pack_unlocked(pack: DeckPack) -> bool:
	ensure_loaded()
	return pack.unlocked_by_default or unlocked_packs.has(pack.id)


static func can_buy_pack(pack: DeckPack) -> bool:
	return not is_pack_unlocked(pack) and pure_ink >= pack.price_pure_ink


static func buy_pack(pack: DeckPack) -> bool:
	if not can_buy_pack(pack):
		return false
	pure_ink -= pack.price_pure_ink
	unlocked_packs.append(pack.id)
	save()
	return true


static func record_run(won: bool) -> void:
	ensure_loaded()
	runs_played += 1
	if won:
		runs_won += 1
	save()


## Hapus semua progress permanen (untuk testing).
static func reset_profile() -> void:
	pure_ink = 0
	max_hp_level = 0
	runs_played = 0
	runs_won = 0
	unlocked_packs = []
	_loaded = true
	save()
