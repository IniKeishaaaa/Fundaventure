class_name IntentIcon
extends Control
## Ikon aksi musuh berikutnya (di atas kepala musuh). Angka damage / shield tampil di ikon.
## Hover: panel detail musuh (lihat EnemyView.build_detail_panel).
## Ikon sementara digambar kode. Mau pakai gambar? isi TEXTURES dengan path PNG per jenis.

const SIZE := 58.0
const TEXTURES := {
	# contoh: "attack": path PNG ikon serang (kunci: attack, defend, buff, debuff, summon, revive, skip)
}
const COLORS := {
	"attack": Color(0.82, 0.24, 0.22),
	"defend": Color(0.28, 0.5, 0.86),
	"buff": Color(0.3, 0.68, 0.38),
	"debuff": Color(0.5, 0.3, 0.68),
	"summon": Color(0.85, 0.6, 0.2),
	"revive": Color(0.25, 0.7, 0.7),
	"heal": Color(0.3, 0.75, 0.45),
	"skip": Color(0.45, 0.45, 0.5),
	"rage": Color(0.6, 0.05, 0.08),
}

var kind := "attack"
var value_text := ""
var detail_source: Callable   # -> Control (panel detail musuh)
var _tex: Texture2D


func setup(p_kind: String, p_value: String, p_detail: Callable, icon_size := SIZE) -> void:
	kind = p_kind
	value_text = p_value
	detail_source = p_detail
	custom_minimum_size = Vector2(icon_size, icon_size)
	size = custom_minimum_size
	pivot_offset = size / 2.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_HELP
	tooltip_text = " "   # supaya _make_custom_tooltip dipanggil
	if TEXTURES.has(kind):
		_tex = GameAssets.get_texture(TEXTURES[kind])
	mouse_entered.connect(func(): scale = Vector2.ONE * 1.12)
	mouse_exited.connect(func(): scale = Vector2.ONE)
	queue_redraw()


## Jenis ikon dari aksi musuh.
static func kind_of(a: EnemyAction) -> String:
	if a.is_attack():
		return "attack"
	if a.boss_rage:
		return "rage"
	if a.revive_part:
		return "revive"
	if a.heal_percent > 0.0:
		return "heal"
	if a.is_summon():
		return "summon"
	if a.shield > 0 or a.self_shield > 0:
		return "defend"
	if a.status != "":
		return "debuff" if a.target == EnemyAction.Target.PLAYER else "buff"
	return "buff"


## Angka singkat di ikon: "12", "6x3", shield "25".
static func value_of(enemy: EnemyInstance, a: EnemyAction) -> String:
	if a.is_attack():
		var d := EnemyAI.attack_damage(enemy, a)
		return str(d) if a.hits <= 1 else "%dx%d" % [d, a.hits]
	if a.shield > 0 or a.self_shield > 0:
		return str(EnemyAI.scaled_shield(enemy, a.shield + a.self_shield))
	if a.status != "" and a.status != "painted":
		return str(a.stacks)
	if a.heal_percent > 0.0:
		return str(roundi(enemy.max_hp * a.heal_percent))
	return ""


func _draw() -> void:
	var s := size.x
	var c := Vector2(s, s) / 2.0
	var r := s / 2.0
	var col: Color = COLORS.get(kind, Color.GRAY)
	draw_circle(c, r, Color(0.05, 0.05, 0.08))
	draw_circle(c, r - 3.0, col)
	draw_circle(c, r - 3.0, Color(1, 1, 1, 0.12), false, 2.0)
	if _tex != null:
		draw_texture_rect(_tex, Rect2(Vector2(4, 4), Vector2(s - 8, s - 8)), false)
	else:
		_draw_symbol(c, r * 0.55)
	if value_text != "":
		var font := get_theme_default_font()
		var fs := int(s * 0.46)
		var w := font.get_string_size(value_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		# angka di pil gelap, di bawah-tengah ikon
		var pill := Rect2(c.x - w / 2.0 - 6.0, s - fs * 0.55, w + 12.0, fs * 0.95)
		draw_style_box(_pill_style(), pill)
		var pos := Vector2(c.x - w / 2.0, pill.position.y + fs * 0.76)
		draw_string_outline(font, pos, value_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(0.05, 0.05, 0.08))
		draw_string(font, pos, value_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)


func _pill_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.07, 0.1, 0.92)
	sb.border_color = Color(0.95, 0.92, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	return sb


# Simbol sederhana putih di tengah ikon
func _draw_symbol(c: Vector2, k: float) -> void:
	var w := Color.WHITE
	var lw := maxf(2.0, k * 0.22)
	match kind:
		"rage":   # tanda seru besar
			draw_line(c + Vector2(0, -k), c + Vector2(0, k * 0.35), w, lw * 1.6)
			draw_circle(c + Vector2(0, k * 0.8), lw * 1.0, w)
		"attack":   # pedang miring
			draw_line(c + Vector2(-k, k), c + Vector2(k * 0.8, -k * 0.8), w, lw * 1.3)
			draw_line(c + Vector2(-k * 0.75, k * 0.15), c + Vector2(-k * 0.15, k * 0.75), w, lw)
			draw_circle(c + Vector2(-k, k), lw * 0.9, w)
		"defend":   # perisai
			var pts := PackedVector2Array([c + Vector2(-k * 0.8, -k * 0.8), c + Vector2(k * 0.8, -k * 0.8),
				c + Vector2(k * 0.8, 0), c + Vector2(0, k), c + Vector2(-k * 0.8, 0)])
			draw_colored_polygon(pts, w)
		"buff":     # panah naik
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -k), c + Vector2(k * 0.85, 0), c + Vector2(-k * 0.85, 0)]), w)
			draw_rect(Rect2(c + Vector2(-k * 0.3, 0), Vector2(k * 0.6, k)), w)
		"debuff":   # panah turun
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, k), c + Vector2(k * 0.85, 0), c + Vector2(-k * 0.85, 0)]), w)
			draw_rect(Rect2(c + Vector2(-k * 0.3, -k), Vector2(k * 0.6, k)), w)
		"summon", "heal":   # tanda tambah
			draw_rect(Rect2(c + Vector2(-k * 0.25, -k), Vector2(k * 0.5, k * 2)), w)
			draw_rect(Rect2(c + Vector2(-k, -k * 0.25), Vector2(k * 2, k * 0.5)), w)
		"revive":   # lingkaran panah
			draw_arc(c, k * 0.8, -PI * 0.2, PI * 1.5, 24, w, lw)
			draw_colored_polygon(PackedVector2Array([c + Vector2(k * 0.95, -k * 0.2), c + Vector2(k * 0.35, -k * 0.55), c + Vector2(k * 1.1, -k * 0.85)]), w)
		_:          # skip: dua garis zzz
			draw_line(c + Vector2(-k, -k * 0.4), c + Vector2(k, -k * 0.4), w, lw)
			draw_line(c + Vector2(-k, k * 0.4), c + Vector2(k, k * 0.4), w, lw)


func _make_custom_tooltip(_for_text: String) -> Object:
	if detail_source.is_valid():
		return detail_source.call()
	return null
