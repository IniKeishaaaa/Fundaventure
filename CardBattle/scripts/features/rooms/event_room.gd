class_name EventRoom
extends RoomBase
## Event room: satu skenario acak dengan 2 pilihan (GDD tab Breakdown Room, versi revisi):
##   1. Aksi (misal "Buka botolnya") -> hasil acak dari skenario, bisa positif atau negatif
##   2. Pergi -> tidak terjadi apa-apa
## Skenario & hasilnya diatur di data/rooms/event_room.tres (EventConfig).
##
## Node (nama unik): %TitleLabel, %DescriptionLabel, %OptionsBox, %OptionTemplate (Button contoh,
##   disembunyikan), %LeaveButton (disembunyikan, pilihan pergi ada di daftar opsi), %ContinueButton

@export var config: EventConfig

var scenario: EventScenario
var _chosen := false


func _music_key() -> String:
	return "event"


func _room_ready() -> void:
	if config == null:
		config = EventConfig.new()
	scenario = config.roll_scenario()
	_set_text("%TitleLabel", scenario.title if scenario.title != "" else config.title)
	_set_text("%DescriptionLabel", scenario.description)
	var leave := get_node_or_null("%LeaveButton") as Control
	if leave != null:
		leave.visible = false
	var cont := get_node_or_null("%ContinueButton") as BaseButton
	if cont != null:
		cont.visible = false
		cont.pressed.connect(leave_room)
	var template := get_node_or_null("%OptionTemplate") as Button
	if template != null:
		template.visible = false
	_add_option(1, scenario.accept_text, _on_accept)
	_add_option(2, scenario.leave_text, _on_leave)


func _add_option(n: int, text: String, cb: Callable) -> void:
	if set_choice(n, text, cb):
		return
	var box := get_node_or_null("%OptionsBox")
	var template := get_node_or_null("%OptionTemplate") as Button
	if box == null:
		return
	var b: Button = template.duplicate() if template != null else Button.new()
	b.unique_name_in_owner = false
	b.name = "Option%d" % n
	b.visible = true
	b.text = "%d.  %s" % [n, text]
	b.pressed.connect(cb)
	box.add_child(b)


func _lock_options() -> void:
	_chosen = true
	lock_choices()
	var box := get_node_or_null("%OptionsBox")
	if box != null:
		for b in box.get_children():
			if b is BaseButton:
				b.disabled = true


func _on_leave() -> void:
	if _chosen:
		return
	_lock_options()
	leave_room()


func _on_accept() -> void:
	if _chosen:
		return
	_lock_options()
	var o := config.roll_outcome(scenario)
	var lines: Array[String] = []
	if o == null:
		lines.append("Tidak terjadi apa-apa.")
	else:
		var bundle := RoomOptionRunner.new_bundle(scenario.title)
		await RoomOptionRunner.apply(o, self, bundle)
		if not o.harmful:
			for extra in config.good_bonus:
				if extra != null and RoomOptionRunner.is_available(extra):
					await RoomOptionRunner.apply(extra, self, bundle)
		await show_bundle(bundle)
		lines.append(o.text if o.text != "" else o.effect_label())
		lines.append("")
		for g in bundle["granted"]:
			lines.append("- %s" % g)
		if int(bundle["droplets"]) != 0:
			lines.append("- Ink Droplet %+d" % int(bundle["droplets"]))
		if (bundle["granted"] as Array).is_empty() and int(bundle["droplets"]) == 0:
			lines.append("- %s" % o.effect_label())
	_set_text("%DescriptionLabel", "\n".join(lines))
	refresh_top_bar()
	if has_choice_buttons():
		show_continue_choice()
		return
	var cont := get_node_or_null("%ContinueButton") as Control
	if cont != null:
		cont.visible = true
	else:
		leave_room()


func _tutorial_script() -> String:
	return "tut_event"
