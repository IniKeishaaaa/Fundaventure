class_name RunEndPopup
extends ModalPanel
## Akhir run: kalah, atau boss dikalahkan. Semua isi run (kartu, tool, Ink Droplet) di-reset.

signal new_run_pressed
signal menu_pressed


func setup(victory: bool, battles_won: int, droplets: int, deck_size: int) -> void:
	var root := open_frame("RUN SELESAI!" if victory else "Nira kalah...")
	var msg := "Voura berhasil dikalahkan! Dunia Nira kembali." if victory \
		else "Abyss terlalu dalam kali ini. Coba lagi dengan run baru."
	root.add_child(make_label(msg, 20, Color.WHITE, true))
	root.add_child(make_label("Battle dimenangkan: %d   -   Kartu di deck: %d   -   Ink Droplet: %d" % [battles_won, deck_size, droplets], 17, MUTED, true))
	root.add_child(make_label("Kartu, drawing tool, dan Ink Droplet di-reset untuk run berikutnya.", 16, MUTED, true))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	root.add_child(row)
	var again := make_button("Run Baru")
	again.pressed.connect(func(): new_run_pressed.emit())
	again.pressed.connect(RunStateMap.new_run)
	row.add_child(again)
	var menu := make_button("Menu Utama")
	menu.pressed.connect(func(): menu_pressed.emit())
	row.add_child(menu)
