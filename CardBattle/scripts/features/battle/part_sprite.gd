class_name PartSprite
extends TextureRect
## Gambar bagian boss yang ditumpuk di atas gambar tubuh. Hanya piksel yang tidak transparan
## yang bisa di-hover / diklik, jadi bagian yang berdekatan tidak saling menghalangi.

var detail_source: Callable
var _mask: BitMap
var _used := Rect2()
var _base_offset := Vector2.ZERO   # geseran menjauh dari tubuh (tanpa gerak melayang)


func setup(tex: Texture2D, p_detail: Callable) -> void:
	texture = tex
	detail_source = p_detail
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = " "
	if tex != null:
		var img := tex.get_image()
		if img != null:
			if img.is_compressed():
				img.decompress()
			_mask = BitMap.new()
			_mask.create_from_image_alpha(img, 0.2)
			var r := img.get_used_rect()
			_used = Rect2(r)


func _tex_scale() -> Vector2:
	if texture == null or texture.get_width() <= 0:
		return Vector2.ONE
	return size / Vector2(texture.get_width(), texture.get_height())


## Kotak piksel tidak transparan, dalam koordinat lokal sprite.
func used_rect_local() -> Rect2:
	var k := _tex_scale()
	return Rect2(_used.position * k, _used.size * k)


## Kotak bagian dalam koordinat gambar tubuh (sudah termasuk jarak dari tubuh, tanpa gerak melayang).
func rect_in_body() -> Rect2:
	var r := used_rect_local()
	r.position += _base_offset
	return r


## Geser bagian menjauh dari tengah tubuh sejauh `spread` px, lalu melayang naik-turun sendiri
## (fase acak supaya tiap alat tidak bergerak bersamaan).
func start_float(spread: float, amp: float, period: float, body_visual: Control) -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	var center := body_visual.size / 2.0
	var dir := (used_rect_local().get_center() - center)
	dir = dir.normalized() if dir.length() > 1.0 else Vector2.UP
	_base_offset = dir * spread
	position = _base_offset
	if amp <= 0.0:
		return
	await get_tree().create_timer(randf_range(0.0, period)).timeout
	if not is_inside_tree():
		return
	var tw := create_tween().set_loops()
	tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(self, "position:y", _base_offset.y - amp, period)
	tw.tween_property(self, "position:y", _base_offset.y + amp * 0.4, period)


## Titik tengah bagian (dipakai VFX & getar).
func fx_center() -> Vector2:
	return get_global_transform() * used_rect_local().get_center()


func fx_half_height() -> float:
	return used_rect_local().size.y * get_global_transform().get_scale().y * 0.5


func fx_pivot() -> Vector2:
	return used_rect_local().get_center()


func _has_point(point: Vector2) -> bool:
	if _mask == null:
		return Rect2(Vector2.ZERO, size).has_point(point)
	var k := _tex_scale()
	var p := Vector2i((point / k).floor())
	var ms := _mask.get_size()
	if p.x < 0 or p.y < 0 or p.x >= ms.x or p.y >= ms.y:
		return false
	return _mask.get_bitv(p)


func hit_global(global_pos: Vector2) -> bool:
	if not is_visible_in_tree():
		return false
	return _has_point(get_global_transform().affine_inverse() * global_pos)


func _make_custom_tooltip(_for_text: String) -> Object:
	return detail_source.call() if detail_source.is_valid() else null
