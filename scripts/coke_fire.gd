class_name CokeFire
extends PropSprite25D


signal struck


func _ready() -> void:
	billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	alpha_scissor_threshold = 0.5
	shaded = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not Engine.is_editor_hint():
		_make_target()
		set_notify_transform(true)


func get_extent() -> Vector2:
	return Vector2(1.5, 2.2)


func get_kind() -> String:
	return ""


func take_hit(_amount: float, _at: Vector3, _push: Vector3) -> bool:
	struck.emit()
	return false


func reset_set_piece() -> void:
	pass


func _process(_delta: float) -> void:
	pass
