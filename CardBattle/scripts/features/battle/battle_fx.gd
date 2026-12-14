class_name BattleFX
extends RefCounted
## Efek visual battle: VFX (lewat BattleVFX), getar karakter, getar layar.
## view_of = Callable(Combatant) -> Control, diisi controller untuk mencari tampilan pemain/musuh.
##
## Karakter ada di dalam container, dan container selalu mengembalikan "position".
## Karena itu getarnya memakai rotation (tidak diatur container), bukan position.

const HEAL_COLOR := Color(0.45, 1.0, 0.55)

var host: Control            # node battle (tempat VFX ditaruh)
var view_of := Callable()

var _shake_tweens := {}      # target -> tween getar yang sedang berjalan
var _screen_shake_tween: Tween
var _screen_base_position := Vector2.ZERO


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
	_number(_view(c), value)

func heal(c: Combatant, amount: int) -> void:
	var v := _view(c)
	if v != null:
		BattleVFX.number(host, _center_of(v), "+%d HP" % amount)


# ----- Implementasi -----
func _center_of(c: Control) -> Vector2:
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
		BattleVFX.number(host, _center_of(target), "-%d" % amount)


# amount > 0: angka block ("+10") ikut muncul di target
func _shield(target: Control, amount: int) -> void:
	if target == null:
		return
	BattleVFX.shield(host, _center_of(target))
	if amount > 0:
		BattleVFX.number(host, _center_of(target), "+%d" % amount)


func _number(target: Control, text: String) -> void:
	if target == null:
		return
	BattleVFX.number(host, _center_of(target), text)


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
	target.pivot_offset = pivot / 2.0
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
