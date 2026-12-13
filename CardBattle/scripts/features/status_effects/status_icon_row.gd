class_name StatusIconRow
extends HBoxContainer
## Deretan ikon status effect milik pemain / musuh. Hanya status dengan stack > 0 yang tampil.

var _icons: Dictionary = {}   # key -> StatusIcon


func _init() -> void:
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 6)
	mouse_filter = Control.MOUSE_FILTER_PASS
	custom_minimum_size = Vector2(0, StatusIcon.SIZE)


func update_status(status: Dictionary) -> void:
	for k in StatusManager.BUFF_KEYS + StatusManager.DEBUFF_KEYS:
		var n := int(status.get(k, 0))
		if n > 0:
			if not _icons.has(k):
				var icon := StatusIcon.new()
				icon.setup(k)
				add_child(icon)
				_icons[k] = icon
			(_icons[k] as StatusIcon).set_stacks(n)
		elif _icons.has(k):
			var old: StatusIcon = _icons[k]
			_icons.erase(k)
			old.queue_free()
	# urutan tetap: buff dulu, lalu debuff
	var i := 0
	for k in StatusManager.BUFF_KEYS + StatusManager.DEBUFF_KEYS:
		if _icons.has(k):
			move_child(_icons[k], i)
			i += 1
