@tool
class_name OpenLift
extends LiftCar


const RAIL_H := 1.05
const PANEL_X := 1.95

@export var tower: float = 7.0

var _cables: Array[MeshInstance3D] = []


func _get_stand(_at: Vector3) -> Vector3:
	return Vector3(-0.7, 0.02, 0.5)


func _get_button() -> Vector3:
	return Vector3(PANEL_X, 1.32, -2.6)


func _process(delta: float) -> void:
	super(delta)
	_pull_cables()


func _pull_cables() -> void:
	var long := maxf(tower - CAR.y - _car.position.y, 0.1)
	for cable in _cables:
		cable.scale.y = long
		cable.position.y = CAR.y + long * 0.5


func _build_shell() -> void:
	_cables.clear()
	var half := CAR.x * 0.5
	var back := -CAR.z * 0.5
	_add_solid(Vector3(CAR.x, 0.4, DEPTH), Vector3(0.0, -0.2, MID), DARK)
	for x: float in [-half, half]:
		for z: float in [back, FRONT]:
			_add_box(Vector3(0.20, CAR.y, 0.20), Vector3(x, CAR.y * 0.5, z), steel)
		_add_box(Vector3(0.16, 0.22, DEPTH), Vector3(x, CAR.y - 0.1, MID), steel)
		_add_box(Vector3(0.10, 0.12, DEPTH), Vector3(x, RAIL_H, MID), steel)
		_add_box(Vector3(0.07, 0.07, DEPTH), Vector3(x, RAIL_H * 0.5, MID), steel)
		_add_shape(Vector3(0.2, CAR.y, DEPTH), Vector3(x, CAR.y * 0.5, MID))
		_doors.append(_add_box(Vector3(LEAF.x, LEAF.y, 0.08), Vector3.ZERO, steel))
	for z: float in [back, FRONT]:
		_add_box(Vector3(CAR.x, 0.22, 0.16), Vector3(0.0, CAR.y - 0.1, z), steel)
	for z: float in [-1.2, 0.9]:
		_add_box(Vector3(CAR.x, 0.14, 0.12), Vector3(0.0, CAR.y - 0.08, z), steel)
	_add_box(Vector3(CAR.x, 0.12, 0.10), Vector3(0.0, RAIL_H, back), steel)
	_add_box(Vector3(CAR.x, 0.07, 0.07), Vector3(0.0, RAIL_H * 0.5, back), steel)
	_add_shape(Vector3(CAR.x, CAR.y, 0.2), Vector3(0.0, CAR.y * 0.5, back))
	_add_box(Vector3(1.44, 2.5, 0.12), Vector3(PANEL_X, 1.25, back + 0.10), PANEL)
	for x: float in [-half + 0.7, half - 0.7]:
		_cables.append(_add_box(Vector3(0.09, 1.0, 0.09), Vector3(x, CAR.y, 0.0), DARK))
	_pull_cables()


func _build_panel() -> void:
	super()
	_switch.reach = Vector3(5.2, 4.6, 2.4)
	_switch.reach_at = Vector3(-PANEL_X, 0.0, 1.2)
	_switch.rise = 0.0
