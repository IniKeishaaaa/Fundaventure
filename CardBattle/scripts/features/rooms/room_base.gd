class_name RoomBase
extends Control
## Dasar semua room non-battle (event, safe, treasure, shop).
## Tampilan ada di scene .tscn masing-masing room (node biasa: Panel, Label, Button, TextureRect),
## jadi bisa di-style / diganti gambar langsung di editor. Script hanya mencari node lewat
## nama unik (%NamaNode) dan mengisi teksnya.
##
## Node opsional di semua room (bar atas): %HpLabel, %DropletLabel, %PureInkLabel, %InventoryButton


func _ready() -> void:
	RunState.ensure_active()   # scene dijalankan langsung (F6): mulai run dengan semua pola
	_apply_font()
	var inv_btn := get_node_or_null("%InventoryButton") as BaseButton
	if inv_btn != null:
		inv_btn.pressed.connect(open_inventory)
	RunState.inventory.changed.connect(refresh_top_bar)
	refresh_top_bar()
	_room_ready()


## Diisi room turunan.
func _room_ready() -> void:
	pass


func _exit_tree() -> void:
	if RunState.inventory.changed.is_connected(refresh_top_bar):
		RunState.inventory.changed.disconnect(refresh_top_bar)


func refresh_top_bar() -> void:
	_set_text("%HpLabel", "HP %d / %d" % [RunState.hp, RunState.max_hp])
	_set_text("%DropletLabel", "Ink Droplet: %d" % RunState.inventory.droplets)
	_set_text("%PureInkLabel", "Pure Ink: %d (+%d run ini)" % [MetaProgress.pure_ink, RunState.pure_ink_earned])


func _set_text(path: String, value: String) -> void:
	var l := get_node_or_null(path)
	if l is Label or l is Button or l is RichTextLabel:
		l.text = value


func open_inventory() -> void:
	var popup := InventoryPopup.new()
	add_child(popup)
	popup.setup(RunState.inventory)


## Tampilkan popup hadiah dan tunggu sampai ditutup.
func show_bundle(bundle: Dictionary) -> void:
	var has_content := int(bundle.get("droplets", 0)) != 0 or not (bundle.get("granted", []) as Array).is_empty() \
		or not (bundle.get("groups", []) as Array).is_empty()
	if not has_content:
		return
	var popup := RewardPopup.new()
	add_child(popup)
	popup.setup_bundle(bundle, RunState.inventory)
	await popup.finished
	refresh_top_bar()


## Room selesai -> kembali ke map. Tanpa map (scene dites langsung) -> menu utama.
func leave_room() -> void:
	var map := RunState.map_state()
	if map != null and map.has_map:
		map.return_to_map()
	else:
		get_tree().change_scene_to_file(BattleConfig.MENU_SCENE)


func _apply_font() -> void:
	if theme != null:
		return   # scene sudah punya theme sendiri
	var font: Font = load(BattleConfig.GAME_FONT)
	if font != null:
		var t := Theme.new()
		t.default_font = font
		theme = t
