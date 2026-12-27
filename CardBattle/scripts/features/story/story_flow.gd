class_name StoryFlow
extends RefCounted
## Alur cerita satu profil:
##   profil baru -> intro (cutscene) -> bangun + Morren (VN) -> stage tutorial (8 ruangan tetap)
##   -> kalah dari Voura, jatuh ke Abyss (VN) -> pilih deck -> story run
##   -> Voura dikalahkan -> outro -> Arcade terbuka.

const INTRO_SCENE := "res://scenes/story/intro_cutscene.tscn"
const STORY_SCENE := "res://scenes/story/story_scene.tscn"
const ENDING_SCENE := "res://scenes/story/ending_scene.tscn"
const BG_NORMAL := "res://assets/textures/Backgrounds/background_1.png"
const BG_ABYSS := "res://assets/textures/Backgrounds/boss/bg_boss.png"
const TUTORIAL_DROPLETS := 150      # cukup untuk mencoba beli 1 barang di toko tutorial


## Dipanggil setelah profil dipilih / dibuat (Start Game).
static func continue_profile() -> void:
	MetaProgress.ensure_loaded()
	if not MetaProgress.intro_seen:
		GameTransition.go(INTRO_SCENE)
	elif not MetaProgress.tutorial_done:
		if RunSave.has_save() and RunSave.load_run():
			GameTransition.go(BattleConfig.MAP_SCENE)   # lanjutkan tutorial yang tersimpan
		else:
			start_tutorial()
	else:
		GameTransition.go(BattleConfig.MENU_SCENE)


static func after_intro() -> void:
	MetaProgress.intro_seen = true
	MetaProgress.save()
	start_tutorial()


## Stage tutorial: deck dasar, semua pola, peta tetap 8 ruangan. Dimulai dengan Nira bangun.
static func start_tutorial() -> void:
	RunSave.delete_save()
	RunState.start_new_run(RunState.ALL_SHAPES, [], "tutorial")
	RunState.inventory.droplets = maxi(RunState.inventory.droplets, TUTORIAL_DROPLETS)
	TutorialDirector.reset()
	TutorialDirector.build_map()
	StoryScene.queue("tut_wake", BG_NORMAL, "tutorial_first_battle")
	GameTransition.go(STORY_SCENE)


## Dipanggil setelah serangan mematikan Voura di boss tutorial.
static func finish_tutorial() -> void:
	MetaProgress.tutorial_done = true
	MetaProgress.save()
	RunState.end_run(false)        # mode tutorial: tidak dihitung kalah
	StoryScene.queue("tut_abyss", BG_ABYSS, "menu_story", true)
	GameTransition.go(STORY_SCENE)


## Outro selesai (Voura dikalahkan di story mode).
static func after_ending() -> void:
	var first := not MetaProgress.story_cleared
	MetaProgress.story_cleared = true
	MetaProgress.save()
	if first:
		StoryScene.queue("arcade_unlocked", BG_NORMAL, "menu")
		GameTransition.go(STORY_SCENE)
	else:
		GameTransition.go(BattleConfig.MENU_SCENE)


static func arcade_unlocked() -> bool:
	MetaProgress.ensure_loaded()
	return MetaProgress.story_cleared


## Pengali musuh di Arcade: tiap putaran HP +25%, damage +15%.
static func arcade_hp_mult() -> float:
	return 1.0 + 0.25 * maxf(0.0, RunState.arcade_loop - 1) if RunState.mode == "arcade" else 1.0


static func arcade_damage_mult() -> float:
	return 1.0 + 0.15 * maxf(0.0, RunState.arcade_loop - 1) if RunState.mode == "arcade" else 1.0
