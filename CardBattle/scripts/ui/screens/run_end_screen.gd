class_name RunEndScreen
extends Control
## Layar MENANG / KALAH di akhir run. Menampilkan statistik run dan Pure Ink yang didapat
## (Pure Ink sudah tersimpan permanen saat didapat). Tampilan ada di run_end_screen.tscn.
##
## Node (nama unik): %TitleLabel, %MessageLabel, %StatsLabel, %PureInkList (VBoxContainer),
##   %TotalPureInkLabel, %NewRunButton, %MenuButton

@export var win_title := "RUN SELESAI!"
@export var lose_title := "Nira kalah..."
@export_multiline var win_message := "Voura berhasil dikalahkan. Dunia Nira kembali berwarna."
@export_multiline var lose_message := "Abyss terlalu dalam kali ini. Pure Ink yang terkumpul tetap tersimpan."


func _ready() -> void:
	var won := RunState.last_run_won
	_set_label("%TitleLabel", win_title if won else lose_title)
	_set_label("%MessageLabel", win_message if won else lose_message)
	_set_label("%StatsLabel", "Room dijelajahi: %d   -   Battle dimenangkan: %d" % [RunState.rooms_entered, RunState.battles_won])
	var list := get_node_or_null("%PureInkList")
	if list != null:
		for reason in RunState.pure_ink_breakdown:
			var l := Label.new()
			l.text = "%s:  +%d" % [reason, int(RunState.pure_ink_breakdown[reason])]
			l.add_theme_font_size_override("font_size", 22)
			list.add_child(l)
		if RunState.pure_ink_breakdown.is_empty():
			var l2 := Label.new()
			l2.text = "Tidak ada Pure Ink di run ini."
			list.add_child(l2)
	_set_label("%TotalPureInkLabel", "Pure Ink didapat: +%d     Total Pure Ink: %d" % [RunState.pure_ink_earned, MetaProgress.pure_ink])
	var a := get_node_or_null("%NewRunButton") as BaseButton
	if a != null:
		a.pressed.connect(func():
			MainMenu.open_on_difficulty = true
			get_tree().change_scene_to_file(BattleConfig.MENU_SCENE))
	var b := get_node_or_null("%MenuButton") as BaseButton
	if b != null:
		b.pressed.connect(func():
			MainMenu.open_on_difficulty = false
			get_tree().change_scene_to_file(BattleConfig.MENU_SCENE))
	if won:
		var t := get_node_or_null("%TitleLabel") as Label
		if t != null:
			t.add_theme_color_override("font_color", Color(1.0, 0.88, 0.5))


func _set_label(path: String, value: String) -> void:
	var l := get_node_or_null(path)
	if l is Label:
		l.text = value
