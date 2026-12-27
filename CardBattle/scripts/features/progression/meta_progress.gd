class_name MetaProgress
extends RefCounted
## Progression PERMANEN satu profil (tersimpan di file, tetap ada setelah game ditutup):
## Pure Ink, upgrade Max HP, paket yang dibeli, dan progres cerita.
## File per slot: user://profile_<n>.cfg (dipilih ProfileManager.load_slot).
## Windows: %APPDATA%/Godot/app_userdata/Fundaventure/

const DEFAULT_SAVE_PATH := "user://fundaventure_profile.cfg"
## Bisa diganti (dipakai test supaya tidak mengubah save asli)
static var save_path := DEFAULT_SAVE_PATH
const CONFIG_PATH := "res://data/meta_config.tres"

static var pure_ink := 0
static var max_hp_level := 0
static var runs_played := 0
static var runs_won := 0
static var unlocked_packs: Array = []   # id paket deck Advance yang sudah dibeli
# --- profil & cerita (per slot, lihat ProfileManager) ---
static var profile_name := ""
static var last_played := 0
static var intro_seen := false        # cutscene intro sudah diputar
static var tutorial_done := false     # stage tutorial sudah selesai (jatuh ke Abyss)
static var story_cleared := false     # Voura sudah dikalahkan di story mode -> Arcade terbuka
static var arcade_best_loop := 0      # putaran Arcade tertinggi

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
	profile_name = str(cf.get_value("profile", "name", ""))
	last_played = int(cf.get_value("profile", "last_played", 0))
	intro_seen = bool(cf.get_value("story", "intro_seen", false))
	tutorial_done = bool(cf.get_value("story", "tutorial_done", false))
	story_cleared = bool(cf.get_value("story", "story_cleared", false))
	arcade_best_loop = int(cf.get_value("story", "arcade_best_loop", 0))


static func save() -> void:
	var cf := ConfigFile.new()
	cf.set_value("profile", "pure_ink", pure_ink)
	cf.set_value("profile", "max_hp_level", max_hp_level)
	cf.set_value("stats", "runs_played", runs_played)
	cf.set_value("stats", "runs_won", runs_won)
	cf.set_value("profile", "unlocked_packs", unlocked_packs)
	cf.set_value("profile", "name", profile_name)
	cf.set_value("profile", "last_played", last_played)
	cf.set_value("story", "intro_seen", intro_seen)
	cf.set_value("story", "tutorial_done", tutorial_done)
	cf.set_value("story", "story_cleared", story_cleared)
	cf.set_value("story", "arcade_best_loop", arcade_best_loop)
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
	profile_name = ""
	last_played = 0
	intro_seen = false
	tutorial_done = false
	story_cleared = false
	arcade_best_loop = 0
	_loaded = true
	save()
