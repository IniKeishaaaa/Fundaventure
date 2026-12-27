class_name OptionRoom
extends RoomBase
## Event room & safe room (layout sama, beda pilihan & logika). Lihat GDD tab Breakdown Room.
## - Event: `option_count` opsi acak dari config, maksimal `max_harmful` yang merugikan, ada tombol Tinggalkan.
## - Safe : 1 opsi heal (besar heal tergantung progres map & HP) + 1 hadiah acak.
##
## Node yang dipakai (nama unik di scene):
##   %TitleLabel, %DescriptionLabel, %OptionsBox (wadah tombol), %OptionTemplate (Button contoh,
##   disembunyikan; style tombol ini = style semua opsi), %LeaveButton, %ContinueButton

@export var config: OptionRoomConfig

var _options: Array[RoomOption] = []
var _chosen := false


func _music_key() -> String:
	return "safe"


func _room_ready() -> void:
	if config == null:
		push_warning("OptionRoom: config belum diisi")
		config = OptionRoomConfig.new()
	_set_text("%TitleLabel", config.title)
	if not config.descriptions.is_empty():
		_set_text("%DescriptionLabel", config.descriptions[randi() % config.descriptions.size()])
	var template := get_node_or_null("%OptionTemplate") as Button
	if template != null:
		template.visible = false
	var leave := get_node_or_null("%LeaveButton") as BaseButton
	if leave != null:
		leave.visible = config.allow_leave
		leave.pressed.connect(leave_room)
	var cont := get_node_or_null("%ContinueButton") as BaseButton
	if cont != null:
		cont.visible = false
		cont.pressed.connect(leave_room)
	_options = roll_options(config)
	_build_buttons()


## Opsi yang ditawarkan (bisa dipakai test tanpa scene).
static func roll_options(cfg: OptionRoomConfig) -> Array[RoomOption]:
	var result: Array[RoomOption] = []
	var count := cfg.option_count
	if cfg.always_heal_option:
		var heal := RoomOption.new()
		heal.effect = RoomOption.Effect.HEAL_PERCENT
		heal.amount = cfg.roll_heal_percent(RunState.map_progress(), float(RunState.hp) / maxf(1.0, RunState.max_hp))
		result.append(heal)
		count -= 1
	var pool: Array = []
	for o in cfg.options:
		if o != null and RoomOptionRunner.is_available(o):
			pool.append(o)
	var harmful := 0
	while result.size() < cfg.option_count and count > 0 and not pool.is_empty():
		var pick: RoomOption = _weighted(pool)
		pool.erase(pick)
		if pick.harmful and harmful >= cfg.max_harmful:
			continue
		if pick.harmful:
			harmful += 1
		result.append(pick)
		count -= 1
	return result


static func _weighted(pool: Array) -> RoomOption:
	var total := 0
	for o in pool:
		total += maxi(0, o.weight)
	if total <= 0:
		return pool[randi() % pool.size()]
	var roll := randi() % total
	for o in pool:
		roll -= maxi(0, o.weight)
		if roll < 0:
			return o
	return pool[0]


func _build_buttons() -> void:
	if has_choice_buttons():
		for i in [1, 2, 3]:
			hide_choice(i)
		for i in _options.size():
			set_choice(i + 1, _options[i].label(), _on_option.bind(_options[i]))
		return
	var box := get_node_or_null("%OptionsBox")
	var template := get_node_or_null("%OptionTemplate") as Button
	if box == null:
		return
	for i in _options.size():
		var o := _options[i]
		var b: Button = template.duplicate() if template != null else Button.new()
		b.unique_name_in_owner = false
		b.name = "Option%d" % (i + 1)
		b.visible = true
		b.text = "%d.  %s" % [i + 1, o.label()]
		b.pressed.connect(_on_option.bind(o))
		box.add_child(b)


func _on_option(o: RoomOption) -> void:
	if _chosen:
		return
	_chosen = true
	lock_choices()
	var box := get_node_or_null("%OptionsBox")
	if box != null:
		for b in box.get_children():
			if b is BaseButton:
				b.disabled = true
	var leave := get_node_or_null("%LeaveButton") as Control
	if leave != null:
		leave.visible = false
	var bundle := RoomOptionRunner.new_bundle(o.label())
	await RoomOptionRunner.apply(o, self, bundle)
	await show_bundle(bundle)
	var lines: Array[String] = ["Kamu memilih: %s" % o.label()]
	for g in bundle["granted"]:
		lines.append("- %s" % g)
	if int(bundle["droplets"]) != 0:
		lines.append("- Ink Droplet %+d" % int(bundle["droplets"]))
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
	return "tut_safe"
