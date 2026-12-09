extends Control
## Minimal start screen for the current playable slice.
## Menu options beyond starting a run are intentionally left for the UI sprint.

const SHAPES := [
    {"id": "line", "label": "Garis"},
    {"id": "square", "label": "Kotak"},
    {"id": "triangle", "label": "Segitiga"},
    {"id": "circle", "label": "Lingkaran"},
]

var _shape_checks: Dictionary = {}
var _status_label: Label

func _ready() -> void:
    _build_screen()

func _build_screen() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

    var background := ColorRect.new()
    background.color = Color("#17171d")
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(background)

    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(center)

    var content := VBoxContainer.new()
    content.custom_minimum_size = Vector2(560, 0)
    content.add_theme_constant_override("separation", 16)
    center.add_child(content)

    var title := Label.new()
    title.text = "FUNDAVENTURE"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 48)
    title.add_theme_color_override("font_color", Color("#f2eee5"))
    content.add_child(title)

    var subtitle := Label.new()
    subtitle.text = "Learn To Draw From the Depth of Abyss"
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    subtitle.add_theme_font_size_override("font_size", 20)
    subtitle.add_theme_color_override("font_color", Color("#b9b4aa"))
    content.add_child(subtitle)

    var instruction := Label.new()
    instruction.text = "Pilih fundamental gambar untuk latihan run ini"
    instruction.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    instruction.add_theme_font_size_override("font_size", 18)
    instruction.add_theme_color_override("font_color", Color("#f2eee5"))
    content.add_child(instruction)

    var options := GridContainer.new()
    options.columns = 2
    options.add_theme_constant_override("h_separation", 28)
    options.add_theme_constant_override("v_separation", 8)
    content.add_child(options)

    for shape in SHAPES:
        var check := CheckButton.new()
        check.text = str(shape["label"])
        check.button_pressed = true
        check.add_theme_font_size_override("font_size", 18)
        check.add_theme_color_override("font_color", Color("#e4e0d8"))
        options.add_child(check)
        _shape_checks[str(shape["id"])] = check

    _status_label = Label.new()
    _status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _status_label.add_theme_color_override("font_color", Color("#e3a36d"))
    content.add_child(_status_label)

    var start_button := Button.new()
    start_button.text = "Mulai Run"
    start_button.custom_minimum_size = Vector2(0, 54)
    start_button.add_theme_font_size_override("font_size", 22)
    start_button.pressed.connect(_on_start_pressed)
    content.add_child(start_button)

    var quit_button := Button.new()
    quit_button.text = "Keluar"
    quit_button.custom_minimum_size = Vector2(0, 42)
    quit_button.pressed.connect(func() -> void: get_tree().quit())
    content.add_child(quit_button)

func _on_start_pressed() -> void:
    var selected: Array[String] = []
    for shape in SHAPES:
        var shape_id := str(shape["id"])
        var check: CheckButton = _shape_checks[shape_id]
        if check.button_pressed:
            selected.append(shape_id)

    if selected.is_empty():
        _status_label.text = "Pilih minimal satu pola gambar."
        return

    GameAssets.selected_shapes = selected
    GameAssets.shapes_chosen = true
    get_tree().change_scene_to_file(BattleConfig.BATTLE_SCENE)
