@tool
class_name LiftCar
extends Node3D


const STEEL: Material = preload("res://materials/rust_steel.tres")
const PANEL: Material = preload("res://materials/metal_cladding.tres")
const DARK: Material = preload("res://materials/dark_concrete.tres")
const CAR := Vector3(5.4, 3.8, 5.4)
const BUTTON := Vector3(0.0, 1.45, -2.6)
const REACH := Vector3(2.8, 4.6, 2.2)
const REACH_AT := Vector3(0.0, -0.2, 1.1)
const LEAF := Vector2(2.56, 1.1)
const FRONT := 2.36
const DEPTH := FRONT + CAR.z * 0.5
const MID := (FRONT - CAR.z * 0.5) * 0.5
const DOOR_SEC := 1.7
const START_SEC := 2.4
const TOP_SPEED := 8.5

@export var brings_player: bool = false
@export var steel: Material = STEEL

var _car: AnimatableBody3D
var _doors: Array[MeshInstance3D] = []
var _door_col: CollisionShape3D
var _switch: BunkerSwitch
var _director: Node
var _hum: AudioStreamPlayer3D
var _player: PlayerController
var _stand: Vector3 = Vector3.ZERO
var _t: float = -1.0
var _speed: float = 0.0
var _fall_from: float = 0.0
var _fall_t: float = -1.0
var _fall_sec: float = 6.0


func _ready() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_doors.clear()
	_car = AnimatableBody3D.new()
	_car.sync_to_physics = false
	_car.collision_layer = 1
	_car.collision_mask = 0
	_car.add_to_group(&"no_wallrun")
	add_child(_car)
	_build_shell()
	_door_col = _add_shape(Vector3(CAR.x, CAR.y, 0.2), Vector3(0.0, CAR.y * 0.5, FRONT))
	_door_col.disabled = true
	_pose_doors(0.0)
	_build_panel()
	_build_sill()
	if Engine.is_editor_hint():
		return
	_hum = AudioStreamPlayer3D.new()
	_hum.bus = KineticAudio.BUS_WORLD
	_hum.stream = load("res://assets/audio/world/cable_tension_loop.ogg")
	_hum.volume_db = -60.0
	_hum.max_distance = 60.0
	_car.add_child(_hum)


func _get_way() -> Vector3:
	return Vector3.UP


func _get_top_speed() -> float:
	return TOP_SPEED


func _get_button() -> Vector3:
	return BUTTON


func _get_top() -> float:
	return CAR.y


func _get_stand(at: Vector3) -> Vector3:
	return Vector3(clampf(at.x, -1.6, 1.6), 0.02, clampf(at.z, -1.3, 1.6))


func _build_shell() -> void:
	_add_solid(Vector3(CAR.x, 0.4, DEPTH), Vector3(0.0, -0.2, MID), DARK)
	_add_solid(Vector3(CAR.x, 0.3, DEPTH), Vector3(0.0, CAR.y + 0.15, MID), steel)
	_add_solid(Vector3(CAR.x, CAR.y, 0.2), Vector3(0.0, CAR.y * 0.5, -CAR.z * 0.5), PANEL)
	for s: float in [-1.0, 1.0]:
		_add_solid(Vector3(0.2, 1.1, DEPTH), Vector3(s * CAR.x * 0.5, 0.55, MID), PANEL)
		_add_shape(Vector3(0.2, CAR.y, DEPTH), Vector3(s * CAR.x * 0.5, CAR.y * 0.5, MID))
		for k in 5:
			_add_box(Vector3(0.09, CAR.y - 1.1, 0.09), Vector3(s * CAR.x * 0.5, CAR.y * 0.5 + 0.55, -CAR.z * 0.5 + 0.2 + float(k) * (DEPTH - 0.4) * 0.25), steel)
		_doors.append(_add_box(Vector3(LEAF.x, LEAF.y, 0.08), Vector3.ZERO, steel))
		_add_box(Vector3(0.22, CAR.y, 0.22), Vector3(s * CAR.x * 0.5, CAR.y * 0.5, FRONT - 0.012), steel)


func _build_sill() -> void:
	var sill := StaticBody3D.new()
	sill.collision_layer = 1
	sill.collision_mask = 0
	sill.add_to_group(&"no_wallrun")
	var size := Vector3(CAR.x + 0.2, 0.4, 0.40)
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
	sill.position = Vector3(0.0, -0.206, FRONT + 0.01 + size.z * 0.5)
	add_child(sill)


func _build_panel() -> void:
	_switch = BunkerSwitch.new()
	_switch.reach = REACH
	_switch.reach_at = REACH_AT
	_switch.rise = _get_top() - _get_button().y - BunkerSwitch.CASE.y * 0.5
	_switch.locked = true
	_switch.pushed.connect(press)
	_switch.position = _get_button()
	_car.add_child(_switch)
	if brings_player:
		_switch.hold_down()
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.80, 0.52)
	lamp.light_energy = 1.7
	lamp.omni_range = 8.0
	lamp.position = Vector3(0.0, CAR.y - 0.5, 0.0)
	_car.add_child(lamp)


func _add_box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = MovingPaint.of(mat)
	mi.position = pos
	_car.add_child(mi)
	return mi


func _add_shape(size: Vector3, pos: Vector3) -> CollisionShape3D:
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	col.position = pos
	_car.add_child(col)
	return col


func _add_solid(size: Vector3, pos: Vector3, mat: Material) -> void:
	_add_box(size, pos, mat)
	_add_shape(size, pos)


func _pose_doors(shut: float) -> void:
	for i in _doors.size():
		var s := -1.0 if i == 0 else 1.0
		_doors[i].position = Vector3(s * LEAF.x * 0.5, lerpf(CAR.y - LEAF.y * 0.5 - 0.03, LEAF.y * 0.5 + 0.02, shut), FRONT - 0.17)


func is_moving() -> bool:
	return _t >= 0.0


func get_ride_time() -> float:
	return maxf(_t, 0.0)


func can_press() -> bool:
	return not brings_player and _t < 0.0 and _player != null and not _player.is_dead and _director != null and bool(_director.call(&"can_start_lift"))


func press() -> void:
	if not can_press() or not _director.call(&"start_lift", self):
		return
	_switch.hold_down()
	_t = 0.0
	_stand = _get_stand(to_local(_player.global_position))
	_door_col.disabled = false
	KineticAudio.play_world_3d("blast_door_unlatch", global_position, -14.0, 0.85, 0.02, 14.0, 80.0, KineticAudio.BUS_WORLD)


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _player == null:
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
	if _director == null:
		var director := get_tree().get_first_node_in_group(&"tutorial_director")
		if director != null and director.has_method(&"start_lift"):
			_director = director
	if not brings_player:
		_switch.locked = not can_press()


func bring(player: PlayerController, height: float, sec: float) -> void:
	_player = player
	_fall_from = height
	_fall_sec = sec
	_fall_t = 0.0
	_stand = Vector3(0.0, 0.02, 0.4)
	_door_col.disabled = false
	_pose_doors(1.0)
	_place_falling(1.0)
	_hum.play()


func _place_falling(left: float) -> void:
	_car.position.y = _fall_from * left * left * (1.0 + 0.35 * (1.0 - left))


func drop_in() -> void:
	_fall_t = -1.0
	_car.position = Vector3.ZERO
	_door_col.disabled = true
	_pose_doors(0.0)
	_hum.stop()


func is_down() -> bool:
	return _fall_t < 0.0 or _fall_t >= _fall_sec


func _ride_down(delta: float) -> void:
	var before := _fall_t
	_fall_t += delta
	var left := 1.0 - clampf(_fall_t / _fall_sec, 0.0, 1.0)
	_place_falling(left)
	_hum.volume_db = lerpf(-34.0, -20.0, sqrt(left))
	if _fall_t < _fall_sec:
		_player.global_position = _car.to_global(_stand)
		return
	if before < _fall_sec:
		_car.position = Vector3.ZERO
		_player.global_position = _car.to_global(_stand)
		_player._shake_trauma = maxf(_player._shake_trauma, 0.45)
		_hum.stop()
		KineticAudio.play_world_3d("gate_slam_shut", global_position, -11.0, 0.8, 0.02, 14.0, 90.0, KineticAudio.BUS_WORLD)
	_pose_doors(1.0 - smoothstep(0.35, 0.35 + DOOR_SEC, _fall_t - _fall_sec))
	if _fall_t > _fall_sec + 0.35 + DOOR_SEC * 0.6:
		_door_col.disabled = true
	if _fall_t > _fall_sec + 0.35 + DOOR_SEC:
		_fall_t = -1.0


func _physics_process(delta: float) -> void:
	if not Engine.is_editor_hint() and _fall_t >= 0.0 and not _player.console_open:
		_ride_down(delta)
		return
	if Engine.is_editor_hint() or _t < 0.0 or _player.console_open:
		return
	var before := _t
	_t += delta
	_pose_doors(smoothstep(0.0, DOOR_SEC, _t))
	if before < DOOR_SEC and _t >= DOOR_SEC:
		KineticAudio.play_world_3d("gate_slam_shut", global_position, -17.0, 1.05, 0.02, 12.0, 70.0, KineticAudio.BUS_WORLD)
	if before < START_SEC and _t >= START_SEC:
		_player._shake_trauma = maxf(_player._shake_trauma, 0.35)
		KineticAudio.play_world_3d("struct_screech_03", global_position, -20.0, 0.6, 0.02, 20.0, 120.0, KineticAudio.BUS_WORLD)
		_hum.play()
	if _t >= START_SEC:
		_speed = move_toward(_speed, _get_top_speed(), delta * 3.4)
		_car.position += _get_way() * _speed * delta
		_hum.volume_db = lerpf(-40.0, -21.0, _speed / _get_top_speed())
	var goal := _car.to_global(_stand)
	_player.global_position = _player.global_position.lerp(goal, clampf(delta * 7.0, 0.0, 1.0)) if _t < START_SEC else goal


func fade_hum(left: float) -> void:
	if _hum != null and _t >= START_SEC:
		_hum.volume_linear = minf(_hum.volume_linear, 0.22 * left)
