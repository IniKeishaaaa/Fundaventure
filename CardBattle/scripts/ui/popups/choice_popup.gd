class_name ChoicePopup
extends ModalPanel
## Popup pertanyaan dengan beberapa tombol. `chosen` membawa index tombol yang ditekan.
##   var p := ChoicePopup.new(); add_child(p); p.setup("Judul", "Teks", ["Ya", "Tidak"])
##   var i: int = await p.chosen

signal chosen(index: int)


func setup(title_text: String, body: String, options: Array) -> void:
	var box := open_frame(title_text, 60)
	var l := make_label(body, 22, MUTED, true)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(620, 0)
	box.add_child(l)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	for i in options.size():
		var b := make_button(str(options[i]), Vector2(260, 54), 22)
		b.pressed.connect(func():
			chosen.emit(i)
			queue_free())
		row.add_child(b)
