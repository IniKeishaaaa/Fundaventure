class_name ToolPickPopup
extends ModalPanel
## Pilih 1 drawing tool milik pemain (untuk dihapus / ditukar). Hasil lewat sinyal picked.

signal picked(tool: DrawingToolData)


## allow_cancel = true: ada tombol Batal (picked mengirim null).
func setup(title_text: String, tools: Array, inventory: RunInventory, allow_cancel := false) -> void:
	var root := open_frame(title_text, 55)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	root.add_child(row)
	for item in tools:
		var t: DrawingToolData = item
		var ui := ToolCardUI.new()
		ui.setup(t, "Pilih", inventory.stacks(t.id))
		ui.pressed.connect(func():
			picked.emit(t)
			close())
		row.add_child(ui)
	if allow_cancel:
		var cancel := make_button("Batal", Vector2(160, 42), 18)
		cancel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cancel.pressed.connect(func():
			picked.emit(null)
			close())
		root.add_child(cancel)
