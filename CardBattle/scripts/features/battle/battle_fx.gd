class_name BattleFX
extends RefCounted
## Efek visual battle: VFX (lewat BattleVFX), getar karakter, getar layar.
## view_of = Callable(Combatant) -> Control, diisi controller untuk mencari tampilan pemain/musuh.
##
## Karakter ada di dalam container, dan container selalu mengembalikan "position".
## Karena itu getarnya memakai rotation (tidak diatur container), bukan position.

const HEAL_COLOR := Color(0.45, 1.0, 0.55)

# ===== ANGKA DAMAGE (bebas kamu ubah) =====
const DMG_FONT := 44
const DMG_LINGER := 0.9                      # lama angka diam sebelum memudar (detik)
const DMG_RADIUS := Vector2(60.0, 130.0)     # jarak acak angka dari tengah target (min, max)
const DMG_COLOR_ENEMY := Color(1, 1, 1)      # damage ke musuh
const DMG_COLOR_PLAYER := Color(1.0, 0.5, 0.45)   # damage ke Nira
const TOTAL_FONT := 52
const TOTAL_COLOR := Color(1.0, 0.78, 0.18)   # kuning-oranye, hanya angka (tanpa kata "Total")
const TOTAL_WINDOW := 1.4                    # pukulan dalam jeda ini dijumlah jadi satu "Total"
const TOTAL_LINGER := 1.6                    # lama label Total tampil setelah pukulan terakhir

# ===== TEKS INFO (buff / debuff / shield / heal) =====
# Teks yang muncul berdekatan di target yang sama tidak lagi menumpuk di satu titik:
# tiap teks berikutnya muncul sedikit lebih lambat (FLOAT_DELAY) dan di posisi lain (FLOAT_SLOTS).
const FLOAT_DELAY := 0.16                    # jeda antar teks di target yang sama (detik)
const FLOAT_RESET := 0.9                     # lewat jeda ini tanpa teks baru, urutan mulai lagi dari slot 0
const FLOAT_SLOTS := [Vector2(0, -30), Vector2(-125, 15), Vector2(125, 15), Vector2(-125, -60), Vector2(125, -60),
	Vector2(0, 65), Vector2(-125, 80), Vector2(125, 80)]
const SHIELD_TEXT_COLOR := Color(0.62, 0.82, 1.0)
const INK_TEXT_COLOR := Color(0.6, 0.85, 1.0)
# warna teks per status (lebih terang dari warna partikelnya supaya terbaca di outline gelap)
const STATUS_TEXT_COLORS := {
	"piercing": Color(1.0, 0.62, 0.3),
	"fortified": Color(0.55, 0.78, 1.0),
	"counter": Color(1.0, 0.38, 0.32),
	"new_ink": Color(0.45, 1.0, 0.6),
	"inked": Color(0.72, 0.58, 1.0),
	"dried": Color(0.98, 0.76, 0.45),
	"vulnerable": Color(1.0, 0.48, 0.62),
	"painted": Color(0.95, 0.95, 0.98),
}

var host: Control            # node battle (tempat VFX ditaruh)
var view_of := Callable()

var _shake_tweens := {}      # target -> tween getar yang sedang berjalan
var _screen_shake_tween: Tween
var _screen_base_position := Vector2.ZERO
var _totals := {}            # target Control -> {"sum", "count", "label", "time"}
var _float_slots := {}       # target Control -> {"n": jumlah teks beruntun, "time": waktu teks terakhir}


func _init(p_host: Control) -> void:
	host = p_host
	_screen_base_position = host.position


func _view(c: Combatant) -> Control:
	if c == null or not view_of.is_valid():
		return null
	var v = view_of.call(c)
	return v if v is Control and is_instance_valid(v) and (v as Control).is_visible_in_tree() else null


# ----- API dipakai controller (dari signal presentation_requested BattleManager) -----
func hit(c: Combatant, amount: int = -1) -> void:
	_attack(_view(c), amount)

func shield(c: Combatant, amount: int = -1) -> void:
	_shield(_view(c), amount)

func text(c: Combatant, value: String) -> void:
	_float(_view(c), value, text_color(value))

func heal(c: Combatant, amount: int) -> void:
	var v := _view(c)
	if v != null:
		StatusFX.heal(host, _center_of(v))
		_float(v, "+%d HP" % amount, STATUS_TEXT_COLORS["new_ink"])


## Efek saat dapat status: debuff = cipratan tinta jatuh, buff = percikan naik.
func status(c: Combatant, key: String) -> void:
	var v := _view(c)
	if v == null:
		return
	if StatusFX.is_debuff(key):
		StatusFX.debuff(host, v, _center_of(v), key)
	else:
		StatusFX.buff(host, _center_of(v), key)


## Ledakkan: semua debuff di musuh meledak.
func detonate(c: Combatant, stacks: int) -> void:
	var v := _view(c)
	if v == null:
		return
	StatusFX.explode(host, _center_of(v), stacks)
	_shake_screen(minf(14.0, 4.0 + stacks))
	GameAudio.sfx("hit")


## Boss Mengamuk: ledakan tinta merah, layar bergetar, tulisan besar.
func rage(c: Combatant) -> void:
	var v := _view(c)
	if v == null:
		return
	StatusFX.explode(host, _center_of(v), 14)
	_shake_screen(16.0)
	GameAudio.sfx("hit")
	BattleVFX.number(host, _center_of(v) + Vector2(0, 60), "MENGAMUK!", 64, Color(1.0, 0.3, 0.25), 1.4, 0.0)


## Serangan yang habis diredam (Fortified): efek pukulan kecil + teks "Diredam".
func blocked(c: Combatant) -> void:
	var v := _view(c)
	if v == null:
		return
	BattleVFX.attack(host, _center_of(v))
	_float(v, "Diredam", STATUS_TEXT_COLORS["fortified"])


## Counter: ledakan duri di pemilik + tebasan kilat ke penyerang.
func counter(owner: Combatant, attacker: Combatant) -> void:
	var a := _view(owner)
	var b := _view(attacker)
	if a == null or b == null:
		return
	StatusFX.counter(host, _center_of(a), _center_of(b))
	_shake_screen(6.0)


# ----- Implementasi -----
func _center_of(c: Control) -> Vector2:
	if c.has_method("fx_center"):
		return c.call("fx_center")   # bagian boss: titik tengah gambar bagiannya
	return c.get_global_rect().get_center()


# amount >= 0: angka damage ("-6") ikut muncul di target
func _attack(target: Control, amount: int) -> void:
	if target == null:
		return
	BattleVFX.attack(host, _center_of(target))
	_hit_shake(target)
	if amount >= BattleConfig.SHAKE_SCREEN_MIN_DMG:
		_shake_screen(BattleConfig.SHAKE_SCREEN_POWER)   # serangan besar: layar ikut bergetar
	if amount >= 0:
		_damage_number(target, amount)


# Angka damage muncul acak di sekitar target (tidak tepat di tengah), diam sebentar, lalu memudar.
# Kalau target kena beberapa kali berturut-turut, label "Total" ikut muncul di atasnya.
func _damage_number(target: Control, amount: int) -> void:
	var to_player := view_of.is_valid() and target == _player_view()
	var ang := randf_range(-PI * 0.95, -PI * 0.05) if randf() < 0.75 else randf_range(0.0, TAU)
	var pos := _center_of(target) + Vector2.from_angle(ang) * randf_range(DMG_RADIUS.x, DMG_RADIUS.y)
	BattleVFX.number(host, pos, "-%d" % amount, DMG_FONT, DMG_COLOR_PLAYER if to_player else DMG_COLOR_ENEMY, DMG_LINGER, 0.0)
	_add_total(target, amount)


func _player_view() -> Control:
	return host.get("ui").player_visual if host.get("ui") != null else null


func _add_total(target: Control, amount: int) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var t: Dictionary = _totals.get(target, {})
	if t.is_empty() or now - float(t["time"]) > TOTAL_WINDOW:
		if t.has("label") and is_instance_valid(t["label"]):
			(t["label"] as Label).queue_free()
		t = {"sum": 0, "count": 0, "label": null, "time": now}
	t["sum"] = int(t["sum"]) + amount
	t["count"] = int(t["count"]) + 1
	t["time"] = now
	_totals[target] = t
	if int(t["count"]) < 2:
		return
	var lbl: Label = t["label"]
	if lbl == null or not is_instance_valid(lbl):
		lbl = Label.new()
		lbl.z_index = BattleVFX.FX_Z + 2
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_size_override("font_size", TOTAL_FONT)
		lbl.add_theme_color_override("font_color", TOTAL_COLOR)
		lbl.add_theme_color_override("font_outline_color", BattleVFX.INK)
		lbl.add_theme_constant_override("outline_size", 12)
		host.add_child(lbl)
		t["label"] = lbl
	lbl.text = "%d" % int(t["sum"])
	lbl.reset_size()
	lbl.pivot_offset = lbl.size / 2.0
	var half: float = target.call("fx_half_height") if target.has_method("fx_half_height") else target.get_global_rect().size.y * 0.5
	var top := _center_of(target) - Vector2(0, half + 20.0)
	lbl.position = top - host.global_position - lbl.size / 2.0
	lbl.modulate.a = 1.0
	lbl.scale = Vector2.ONE * 1.25
	var old_tw = t.get("tween")
	if old_tw is Tween and (old_tw as Tween).is_valid():
		(old_tw as Tween).kill()
	var tw := lbl.create_tween()
	t["tween"] = tw
	tw.tween_property(lbl, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(TOTAL_LINGER)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.4)
	tw.tween_callback(func():
		if is_instance_valid(lbl):
			lbl.queue_free()
		_totals.erase(target))


# amount > 0: angka block ("+10") ikut muncul di target
func _shield(target: Control, amount: int) -> void:
	if target == null:
		return
	BattleVFX.shield(host, _center_of(target))
	if amount > 0:
		_float(target, "+%d Shield" % amount, SHIELD_TEXT_COLOR)


## Warna teks info sesuai isinya (nama status, Ink, shield, dsb.).
static func text_color(value: String) -> Color:
	for key in StatusManager.STATUS_NAMES:
		if value.contains(str(StatusManager.STATUS_NAMES[key])):
			return STATUS_TEXT_COLORS.get(key, BattleVFX.PAPER)
	if value.contains("Ink"):
		return INK_TEXT_COLOR
	if value.begins_with("Blok") or value.begins_with("Tembus") or value.contains("Shield"):
		return SHIELD_TEXT_COLOR
	if value.contains("Pulih") or value.contains("HP"):
		return STATUS_TEXT_COLORS["new_ink"]
	return BattleVFX.PAPER


## Teks info di target: tiap teks beruntun di target yang sama diberi jeda dan posisi berbeda,
## jadi tidak menumpuk di satu titik.
func _float(target: Control, value: String, color: Color, font_size := 36) -> void:
	if target == null:
		return
	var now := Time.get_ticks_msec() / 1000.0
	var slot: Dictionary = _float_slots.get(target, {"n": 0, "time": -100.0})
	if now - float(slot["time"]) > FLOAT_RESET:
		slot["n"] = 0
	var n := int(slot["n"])
	slot["n"] = n + 1
	slot["time"] = now
	_float_slots[target] = slot
	var off: Vector2 = FLOAT_SLOTS[n % FLOAT_SLOTS.size()]
	off.y -= 30.0 * float(n / FLOAT_SLOTS.size())
	var delay := FLOAT_DELAY * float(mini(n, 6))
	var spawn := func():
		if is_instance_valid(target) and is_instance_valid(host):
			BattleVFX.number(host, _center_of(target) + off, value, font_size, color, 0.75, 0.0)
	if delay <= 0.0:
		spawn.call()
	else:
		host.get_tree().create_timer(delay).timeout.connect(spawn)


func _hit_shake(target: Control) -> void:
	if target == null or not target.is_inside_tree():
		return
	# Hentikan getar sebelumnya di target yang sama supaya tidak bertumpuk
	if _shake_tweens.has(target):
		var old: Tween = _shake_tweens[target]
		if old != null and old.is_valid():
			old.kill()
	var pivot := target.size
	if pivot.x <= 0.0 or pivot.y <= 0.0:
		pivot = target.custom_minimum_size
	target.pivot_offset = target.call("fx_pivot") if target.has_method("fx_pivot") else pivot / 2.0
	target.rotation = 0.0
	target.self_modulate = Color.WHITE   # self_modulate: hanya gambar target yang berkedip, bar HP (anak node) tidak

	var tw := target.create_tween()
	_shake_tweens[target] = tw
	tw.set_parallel(true)
	tw.tween_property(target, "self_modulate", BattleConfig.HIT_FLASH_COLOR, 0.05)
	tw.tween_property(target, "self_modulate", Color.WHITE, 0.2).set_delay(0.05)
	# Getar kiri-kanan, makin lama makin kecil
	var steps := 6
	var step_time := BattleConfig.SHAKE_DURATION / steps
	for i in steps:
		var falloff := 1.0 - float(i) / steps
		var dir := 1.0 if i % 2 == 0 else -1.0
		tw.tween_property(target, "rotation", deg_to_rad(BattleConfig.SHAKE_ANGLE) * falloff * dir, step_time).set_delay(step_time * i)
	tw.tween_property(target, "rotation", 0.0, 0.05).set_delay(BattleConfig.SHAKE_DURATION)
	tw.finished.connect(func():
		if is_instance_valid(target):
			target.rotation = 0.0
			target.self_modulate = Color.WHITE
		_shake_tweens.erase(target))


# Getar seluruh layar (node battle bukan anak container, jadi aman memakai position)
func _shake_screen(power: float = 5.0) -> void:
	if power <= 0.0 or not host.is_inside_tree():
		return
	if _screen_shake_tween != null and _screen_shake_tween.is_valid():
		_screen_shake_tween.kill()
	host.position = _screen_base_position
	_screen_shake_tween = host.create_tween()
	for i in 5:
		var falloff := 1.0 - float(i) / 5.0
		var off := Vector2(randf_range(-power, power), randf_range(-power, power)) * falloff
		_screen_shake_tween.tween_property(host, "position", _screen_base_position + off, 0.03)
	_screen_shake_tween.tween_property(host, "position", _screen_base_position, 0.03)
