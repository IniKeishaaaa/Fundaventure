class_name RoomBase
extends Control
## Dasar semua room non-battle (event, safe, treasure, shop).
## Tampilan ada di scene .tscn masing-masing room (node biasa: Panel, Label, Button, TextureRect),
## jadi bisa di-style / diganti gambar langsung di editor. Script hanya mencari node lewat
## nama unik (%NamaNode) dan mengisi teksnya.
##
## Node opsional di semua room (bar status kanan atas): %HpLabel, %DropletLabel, %PureInkLabel, %InventoryButton
## Pilihan bergambar (event / safe): %Option1 + %Option1Label, %Option2 + %Option2Label (lihat set_choice)

const HOVER_SCALE := 1.05          # tombol gambar membesar sedikit saat disorot
const HOVER_TINT := Color(1.0, 0.93, 0.8)

var _choice_cbs := {}


func _ready() -> void:
	RunState.ensure_active()   # scene dijalankan langsung (F6): mulai run dengan semua pola
	_apply_font()
	var inv_btn := get_node_or_null("%InventoryButton") as BaseButton
	if inv_btn != null:
		inv_btn.pressed.connect(open_inventory)
	_wire_hover(self)
	RunState.inventory.changed.connect(refresh_top_bar)
	refresh_top_bar()
	GameAudio.music(_music_key())
	_room_ready()
	if TutorialDirector.active() and _tutorial_script() != "":
		await get_tree().create_timer(0.4).timeout
		TutorialDirector.once(self, _tutorial_script(), {"dim": 0.3})


## Naskah penjelasan Morren untuk room ini di tutorial (data/story/<id>.tres). Kosong = tidak ada.
func _tutorial_script() -> String:
	return ""


## Kunci musik room ini (lihat data/audio_config.tres, field music_<kunci>). Kosong = hening.
func _music_key() -> String:
	return ""


## Diisi room turunan.
func _room_ready() -> void:
	pass


func _exit_tree() -> void:
	if RunState.inventory.changed.is_connected(refresh_top_bar):
		RunState.inventory.changed.disconnect(refresh_top_bar)


func refresh_top_bar() -> void:
	_set_text("%HpLabel", "%d/%d" % [RunState.hp, RunState.max_hp])
	_set_text("%DropletLabel", str(RunState.inventory.droplets))
	_set_text("%PureInkLabel", str(MetaProgress.pure_ink + RunState.pure_ink_earned))


## Tombol bergambar (TextureButton): sedikit membesar & menghangat saat disorot.
func _wire_hover(node: Node) -> void:
	for c in node.get_children():
		if c is TextureButton:
			var b := c as TextureButton
			b.pivot_offset = b.size / 2.0
			b.mouse_entered.connect(func():
				if not b.disabled:
					_tween_button(b, HOVER_SCALE, HOVER_TINT))
			b.mouse_exited.connect(func(): _tween_button(b, 1.0, Color.WHITE))
			b.pressed.connect(func(): GameAudio.sfx("page"))
		_wire_hover(c)


func _tween_button(b: Control, k: float, tint: Color) -> void:
	var t := b.create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(b, "scale", Vector2.ONE * k, 0.12)
	t.tween_property(b, "self_modulate", tint, 0.12)


## Pilihan bergambar nomor i (1 / 2). false kalau scene tidak punya %Option<i>.
func set_choice(i: int, text: String, cb: Callable) -> bool:
	var b := get_node_or_null("%%Option%d" % i) as BaseButton
	if b == null:
		return false
	_set_text("%%Option%dLabel" % i, text)
	b.visible = true
	b.disabled = false
	b.modulate = Color.WHITE
	_choice_cbs[i] = cb
	if not b.pressed.is_connected(_on_choice_pressed):
		b.pressed.connect(_on_choice_pressed.bind(i))
	return true


func has_choice_buttons() -> bool:
	return get_node_or_null("%Option1") != null


func hide_choice(i: int) -> void:
	var b := get_node_or_null("%%Option%d" % i) as CanvasItem
	if b != null:
		b.visible = false


## Kunci semua pilihan (setelah dipilih, menunggu hasil).
func lock_choices() -> void:
	for i in [1, 2, 3]:
		var b := get_node_or_null("%%Option%d" % i) as BaseButton
		if b != null:
			b.disabled = true
			b.modulate = Color(1, 1, 1, 0.7)


## Selesai: pilihan 1 jadi "Lanjut" (kembali ke map), pilihan lain disembunyikan.
func show_continue_choice() -> void:
	set_choice(1, "Lanjut", leave_room)
	for i in [2, 3]:
		hide_choice(i)


func _on_choice_pressed(i: int) -> void:
	var cb: Callable = _choice_cbs.get(i, Callable())
	if cb.is_valid():
		cb.call()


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
		GameTransition.go(BattleConfig.MENU_SCENE)


func _apply_font() -> void:
	if theme != null:
		return   # scene sudah punya theme sendiri
	var font: Font = load(BattleConfig.GAME_FONT)
	if font != null:
		var t := Theme.new()
		t.default_font = font
		theme = t
