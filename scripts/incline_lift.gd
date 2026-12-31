@tool
class_name InclineLift
extends LiftCar


const SLOPE_DEG := 31.0
const RUN_SPEED := 15.0
const NOSE := CAR.y - 0.3
const POST_X := 1.18

var _nose: Node3D
var _nose_col: CollisionShape3D


func _get_way() -> Vector3:
	return Vector3(0.0, -sin(deg_to_rad(SLOPE_DEG)), -cos(deg_to_rad(SLOPE_DEG)))


func _get_top_speed() -> float:
	return RUN_SPEED


func _get_button() -> Vector3:
	return Vector3(1.91, 1.45, -2.62)


func _get_top() -> float:
	return NOSE - 0.05


func _get_stand(at: Vector3) -> Vector3:
	return Vector3(clampf(at.x, -1.6, -0.5), 0.02, clampf(at.z, -1.5, 1.0))


func _build_nose() -> void:
	_nose = Node3D.new()
	_car.add_child(_nose)
	var wide := CAR.x * 0.5 + POST_X
	var mid := (POST_X - CAR.x * 0.5) * 0.5
	_nose_col = _add_shape(Vector3(wide, CAR.y, 0.16), Vector3(mid, CAR.y * 0.5, -CAR.z * 0.5))
	_add_box(Vector3(wide, 0.95, 0.16), Vector3(mid, 0.475, -CAR.z * 0.5), PANEL).reparent(_nose, false)
	for k in 2:
		_add_box(Vector3(0.07, NOSE - 0.95, 0.07), Vector3((float(k) - 2.0) * CAR.x * 0.245, NOSE * 0.5 + 0.475, -CAR.z * 0.5), steel).reparent(_nose, false)
	_add_solid(Vector3(CAR.x * 0.5 - POST_X, 0.95, 0.16), Vector3((CAR.x * 0.5 + POST_X) * 0.5, 0.475, -CAR.z * 0.5), PANEL)
	_add_shape(Vector3(CAR.x * 0.5 - POST_X, CAR.y, 0.16), Vector3((CAR.x * 0.5 + POST_X) * 0.5, CAR.y * 0.5, -CAR.z * 0.5))
	for x: float in [POST_X + 0.05, CAR.x * 0.49]:
		_add_box(Vector3(0.10, NOSE, 0.12), Vector3(x, NOSE * 0.5, -CAR.z * 0.5), steel)
	_add_box(Vector3(CAR.x, 0.10, 0.10), Vector3(0.0, NOSE - 0.05, -CAR.z * 0.5), steel)
	if not brings_player:
		return
	for k in 6:
		_add_solid(Vector3(CAR.x, 0.07, 0.07), Vector3(0.0, NOSE - 0.04, -CAR.z * 0.5 + 0.3 + float(k) * 0.5), steel)
	_add_shape(Vector3(CAR.x, 0.1, CAR.z * 0.6), Vector3(0.0, NOSE - 0.02, -CAR.z * 0.2))
	var sill := StaticBody3D.new()
	sill.collision_layer = 1
	sill.collision_mask = 0
	sill.add_to_group(&"no_wallrun")
	var size := Vector3(CAR.x + 0.2, 0.4, 0.6)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	sill.add_child(col)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = steel
	sill.add_child(mi)
	sill.position = Vector3(0.0, -0.206, -CAR.z * 0.5 - 0.09 - size.z * 0.5)
	add_child(sill)


func _place_falling(left: float) -> void:
	_car.position = -_get_way() * _fall_from * left * left * (1.0 + 0.35 * (1.0 - left))


func _pose_doors(shut: float) -> void:
	super._pose_doors(1.0 if brings_player else shut)
	if _nose == null or not brings_player:
		return
	_nose.position.y = (1.0 - shut) * (NOSE - 0.35)
	_nose_col.disabled = shut < 0.45


func drop_in() -> void:
	super.drop_in()
	_door_col.disabled = not brings_player


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if brings_player and not Engine.is_editor_hint() and _door_col.disabled:
		_door_col.disabled = false


func _build_shell() -> void:
	_add_solid(Vector3(CAR.x, 0.4, DEPTH), Vector3(0.0, -0.2, MID), DARK)
	_add_solid(Vector3(CAR.x, 0.2, CAR.z * 0.45), Vector3(0.0, CAR.y + 0.1, FRONT - CAR.z * 0.225), steel)
	_build_nose()
	for s: float in [-1.0, 1.0]:
		_add_solid(Vector3(0.16, 1.1, DEPTH), Vector3(s * CAR.x * 0.5, 0.55, MID), PANEL)
		_add_shape(Vector3(0.16, CAR.y, DEPTH), Vector3(s * CAR.x * 0.5, CAR.y * 0.5, MID))
		for post: Vector2 in [Vector2(-CAR.z * 0.5, NOSE), Vector2(0.0, CAR.y), Vector2(FRONT - 0.012, CAR.y)]:
			_add_box(Vector3(0.18, post.y, 0.18), Vector3(s * CAR.x * 0.5, post.y * 0.5, post.x), steel)
		_add_box(Vector3(0.12, 0.12, DEPTH), Vector3(s * CAR.x * 0.5, NOSE - 0.06, MID), steel)
		var wedge := _add_box(Vector3(0.5, 0.6, CAR.z * 1.12), Vector3(s * CAR.x * 0.36, -1.75, 0.1), steel)
		wedge.rotation.x = -deg_to_rad(SLOPE_DEG)
		_add_box(Vector3(0.34, 2.9, 0.34), Vector3(s * CAR.x * 0.36, -1.7, -CAR.z * 0.42), steel)
		_doors.append(_add_box(Vector3(LEAF.x, LEAF.y, 0.08), Vector3.ZERO, steel))
	var beam := SpotLight3D.new()
	beam.light_color = Color(1.0, 0.82, 0.56)
	beam.light_energy = 7.0
	beam.spot_range = 60.0
	beam.spot_angle = 34.0
	beam.position = Vector3(0.0, 0.7, -CAR.z * 0.5 - 0.3)
	beam.rotation.x = -deg_to_rad(SLOPE_DEG)
	_car.add_child(beam)
