class_name StoryScene
extends Control
## Panggung dialog VN dengan latar gambar. Isi diatur lewat StoryScene.queue() sebelum pindah scene.
##   next: "tutorial_first_battle", "menu_story" (menu pilih deck untuk story run), "menu"

static var _pending := {}


static func queue(script_id: String, background: String, next: String, dark := false) -> void:
	_pending = {"script": script_id, "bg": background, "next": next, "dark": dark}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var p := _pending.duplicate()
	_pending = {}
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(black)
	var tex := GameAssets.get_texture(str(p.get("bg", "")))
	if tex != null:
		var bg := TextureRect.new()
		bg.texture = tex
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bg.modulate = Color(0.35, 0.33, 0.4) if bool(p.get("dark", false)) else Color.WHITE
		add_child(bg)
	GameAudio.music("map")
	await get_tree().process_frame
	await VNOverlay.play(self, str(p.get("script", "")), {"dim": 0.15})
	match str(p.get("next", "menu")):
		"tutorial_first_battle":
			TutorialDirector.enter_first_battle()
		"menu_story":
			MainMenu.open_on_difficulty = true
			GameTransition.go(BattleConfig.MENU_SCENE)
		_:
			GameTransition.go(BattleConfig.MENU_SCENE)
