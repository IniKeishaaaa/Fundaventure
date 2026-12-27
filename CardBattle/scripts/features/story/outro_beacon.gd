class_name OutroBeacon
extends Control
## Beacon di kejauhan (outro story): pilar cahaya putih lurus seperti beacon Minecraft. Disisipkan di
## belakang lapisan tanah battle, jadi tampak menembak keluar dari balik peta lalu naik sampai atas layar.

## Posisi kaki beacon (persen layar; y = 1 -> dari bawah layar, tertutup tanah) dan lebar pilar (px)
@export var anchor := Vector2(0.72, 1.0)
@export var beam_width := 34.0

var _t := 0.0
var _rise := 0.0          # 0..1 seberapa tinggi pilar sudah naik


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_t += delta
	if _t > 0.35:                      # sebentar bersinar di tanah, lalu menembak ke atas
		_rise = minf(1.0, _rise + delta * 1.2)
	queue_redraw()


func _draw() -> void:
	var base := Vector2(size.x * anchor.x, size.y * anchor.y)
	var top_y := lerpf(base.y, -20.0, _ease(_rise))
	var flicker := 1.0 + 0.06 * sin(_t * 9.0) + 0.03 * sin(_t * 23.0)
	var w := beam_width * flicker
	var h := base.y - top_y
	if h > 1.0:
		# cahaya luar (lebar, transparan) -> inti putih padat
		for i in 5:
			var gw := w * (4.2 - i * 0.7)
			draw_rect(Rect2(base.x - gw / 2.0, top_y, gw, h), Color(0.85, 0.95, 1.0, 0.05 + i * 0.035))
		draw_rect(Rect2(base.x - w / 2.0, top_y, w, h), Color(0.97, 0.99, 1.0, 0.92))
		draw_rect(Rect2(base.x - w * 0.22, top_y, w * 0.44, h), Color.WHITE)
	if anchor.y >= 0.99:
		return   # kaki beacon tertutup tanah: tidak ada blok cahaya melayang
	# blok cahaya di kaki beacon
	var glow := minf(1.0, _t * 3.0)
	for i in 6:
		var r := (18.0 + i * 16.0) * flicker
		draw_rect(Rect2(base.x - r, base.y - r * 0.35, r * 2.0, r * 0.7), Color(0.9, 0.97, 1.0, (0.3 - i * 0.045) * glow))
	draw_rect(Rect2(base.x - w * 0.8, base.y - w * 0.45, w * 1.6, w * 0.9), Color(1, 1, 1, glow))


static func _ease(v: float) -> float:
	return 1.0 - pow(1.0 - v, 3.0)
