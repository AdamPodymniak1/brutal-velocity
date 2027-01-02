@tool
class_name CableCar
extends OpenLift


const CRUISE := 15.5
const ARM := 2.6
const SPANS := 5
const SAG := 5.0

@export var goal: Vector3 = Vector3(0.0, 80.0, -900.0)

var _gone: float = 0.0
var _wheels: Array[MeshInstance3D] = []
var _clack: float = 0.0
var _yawing: float = 0.0


func _get_top_speed() -> float:
	return CRUISE


func _get_way() -> Vector3:
	var at := _gone / maxf(goal.length(), 1.0)
	var next := (_gone + 1.0) / maxf(goal.length(), 1.0)
	return (_get_spot(next) - _get_spot(at)).normalized()


func _get_spot(f: float) -> Vector3:
	var span := fposmod(f * float(SPANS), 1.0)
	return goal * f - Vector3(0.0, sin(span * PI) * SAG, 0.0)


func _get_stand(_at: Vector3) -> Vector3:
	return Vector3(-0.9, 0.02, 0.4)


func _pull_cables() -> void:
	pass


func _build_shell() -> void:
	super()
	_wheels.clear()
	for cable in _cables:
		cable.queue_free()
	_cables.clear()
	_add_solid(Vector3(CAR.x + 0.3, 0.16, DEPTH + 0.3), Vector3(0.0, CAR.y + 0.08, MID), PANEL)
	for s: float in [-1.0, 1.0]:
		for z: float in [-1.3, 1.1]:
			_add_box(Vector3(0.16, 0.16, 2.9), Vector3(s * 1.0, CAR.y + ARM * 0.5, z * 0.55), steel).rotation.x = signf(z) * 1.13
		for z: float in [-0.9, 0.9]:
			var wheel := MeshInstance3D.new()
			var disc := CylinderMesh.new()
			disc.top_radius = 0.34
			disc.bottom_radius = 0.34
			disc.height = 0.18
			disc.radial_segments = 14
			wheel.mesh = disc
			wheel.material_override = MovingPaint.of(steel)
			wheel.rotation.z = PI * 0.5
			wheel.position = Vector3(s * Foodhouse.ROPE, CAR.y + ARM + 0.3, z)
			_car.add_child(wheel)
			_wheels.append(wheel)
	_add_box(Vector3(2.3, 0.22, 2.3), Vector3(0.0, CAR.y + ARM - 0.22, 0.0), steel)


func _physics_process(delta: float) -> void:
	super(delta)
	if Engine.is_editor_hint() or _t < START_SEC or _player == null or _player.console_open:
		return
	_gone += _speed * delta
	_yawing += delta
	var sway := minf(_speed / CRUISE, 1.0)
	_car.rotation = Vector3(sin(_yawing * 0.9) * 0.012, 0.0, sin(_yawing * 0.62) * 0.020) * sway
	for wheel in _wheels:
		wheel.rotate_object_local(Vector3.UP, _speed * delta / 0.34)
	_clack -= _speed * delta
	if _clack <= 0.0:
		_clack = 9.0
		KineticAudio.play_world_3d("cart_clack", _car.global_position + Vector3(0.0, CAR.y + ARM, 0.0), -15.0, 0.82, 0.08, 10.0, 70.0, KineticAudio.BUS_WORLD)
