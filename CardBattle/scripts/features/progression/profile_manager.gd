class_name ProfileManager
extends RefCounted
## Profil save (seperti Elden Ring): 3 slot, tiap slot punya nama, progres permanen (MetaProgress)
## dan run yang sedang berjalan (RunSave) sendiri-sendiri.
##   user://fundaventure_profiles.cfg   -> daftar slot + slot yang terakhir di-load
##   user://profile_<n>.cfg              -> MetaProgress slot n (Pure Ink, upgrade, paket, cerita)
##   user://run_<n>.save                 -> run berjalan slot n
## "Start Game" memakai slot yang terakhir di-load. "Load Game" untuk memilih / menghapus slot.

const SLOT_COUNT := 3
const MAX_NAME_LENGTH := 16
const INDEX_PATH := "user://fundaventure_profiles.cfg"
const LEGACY_PROFILE := "user://fundaventure_profile.cfg"
const LEGACY_RUN := "user://fundaventure_run.save"

## Diganti test supaya tidak menyentuh save asli
static var base_dir := "user://"
static var current_slot := -1


static func profile_path(slot: int) -> String:
	return base_dir + "profile_%d.cfg" % slot


static func run_path(slot: int) -> String:
	return base_dir + "run_%d.save" % slot


static func index_path() -> String:
	return base_dir + "fundaventure_profiles.cfg" if base_dir != "user://" else INDEX_PATH


static func slot_exists(slot: int) -> bool:
	return FileAccess.file_exists(profile_path(slot))


static func has_any() -> bool:
	for i in SLOT_COUNT:
		if slot_exists(i):
			return true
	return false


static func first_empty_slot() -> int:
	for i in SLOT_COUNT:
		if not slot_exists(i):
			return i
	return -1


## Ringkasan slot untuk ditampilkan di layar Load Game.
static func slot_info(slot: int) -> Dictionary:
	var info := {"exists": false, "name": "", "pure_ink": 0, "story_cleared": false, "tutorial_done": false,
		"runs_won": 0, "has_run": false, "last_played": 0}
	var cf := ConfigFile.new()
	if cf.load(profile_path(slot)) != OK:
		return info
	info["exists"] = true
	info["name"] = str(cf.get_value("profile", "name", "Profil %d" % (slot + 1)))
	info["pure_ink"] = int(cf.get_value("profile", "pure_ink", 0))
	info["story_cleared"] = bool(cf.get_value("story", "story_cleared", false))
	info["tutorial_done"] = bool(cf.get_value("story", "tutorial_done", false))
	info["runs_won"] = int(cf.get_value("stats", "runs_won", 0))
	info["last_played"] = int(cf.get_value("profile", "last_played", 0))
	info["has_run"] = FileAccess.file_exists(run_path(slot))
	return info


static func last_slot() -> int:
	var cf := ConfigFile.new()
	if cf.load(index_path()) != OK:
		return -1
	var s := int(cf.get_value("profiles", "last_slot", -1))
	return s if s >= 0 and s < SLOT_COUNT and slot_exists(s) else -1


static func _set_last_slot(slot: int) -> void:
	var cf := ConfigFile.new()
	cf.load(index_path())
	cf.set_value("profiles", "last_slot", slot)
	cf.save(index_path())


## Pakai slot ini: MetaProgress & RunSave sekarang membaca / menulis file slot ini.
static func load_slot(slot: int) -> bool:
	if slot < 0 or slot >= SLOT_COUNT or not slot_exists(slot):
		return false
	current_slot = slot
	MetaProgress.save_path = profile_path(slot)
	MetaProgress._loaded = false
	MetaProgress.ensure_loaded()
	MetaProgress.last_played = int(Time.get_unix_time_from_system())
	MetaProgress.save()
	RunSave.save_path = run_path(slot)
	RunSave._map_snapshot = {}
	_set_last_slot(slot)
	return true


## Buat profil baru di slot ini (menimpa kalau ada), lalu langsung dipakai.
static func create(slot: int, profile_name: String) -> bool:
	if slot < 0 or slot >= SLOT_COUNT:
		return false
	var clean := profile_name.strip_edges().left(MAX_NAME_LENGTH)
	if clean == "":
		clean = "Nira"
	if FileAccess.file_exists(run_path(slot)):
		DirAccess.remove_absolute(_abs(run_path(slot)))
	MetaProgress.save_path = profile_path(slot)
	MetaProgress.reset_profile()          # tulis profil kosong
	MetaProgress.profile_name = clean
	MetaProgress.save()
	return load_slot(slot)


static func delete(slot: int) -> void:
	for p in [profile_path(slot), run_path(slot)]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(_abs(p))
	if current_slot == slot:
		current_slot = -1
	if last_slot() == -1:
		_set_last_slot(-1)


## Save lama (sebelum ada sistem profil) dipindah ke slot 1 supaya progres tidak hilang.
## Pemain lama dianggap sudah melewati intro & tutorial.
static func migrate_legacy() -> void:
	if base_dir != "user://" or has_any() or not FileAccess.file_exists(LEGACY_PROFILE):
		return
	DirAccess.copy_absolute(_abs(LEGACY_PROFILE), _abs(profile_path(0)))
	if FileAccess.file_exists(LEGACY_RUN):
		DirAccess.copy_absolute(_abs(LEGACY_RUN), _abs(run_path(0)))
	var cf := ConfigFile.new()
	if cf.load(profile_path(0)) == OK:
		cf.set_value("profile", "name", "Nira")
		cf.set_value("story", "intro_seen", true)
		cf.set_value("story", "tutorial_done", true)
		cf.save(profile_path(0))
	_set_last_slot(0)


static func _abs(p: String) -> String:
	return ProjectSettings.globalize_path(p) if p.begins_with("user://") else p
