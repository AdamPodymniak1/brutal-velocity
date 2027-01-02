@tool
class_name ArrivalCar
extends CableCar


@export var come_from: Vector3 = Vector3(0.0, 8.0, -150.0)

var _rolled: float = 0.0


func _place_falling(left: float) -> void:
	var f := pow(left, 1.55)
	_car.position = come_from * f
	var sway := minf(left * 3.0, 1.0)
	_rolled += get_physics_process_delta_time()
	_car.rotation = Vector3(sin(_rolled * 0.9) * 0.010, 0.0, sin(_rolled * 0.62) * 0.018) * sway
	for wheel in _wheels:
		wheel.rotate_object_local(Vector3.UP, 0.4 * left)
