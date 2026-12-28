@tool
class_name LiftCar
extends Node3D


const STEEL: Material = preload("res://materials/rust_steel.tres")
const PANEL: Material = preload("res://materials/metal_cladding.tres")
const DARK: Material = preload("res://materials/dark_concrete.tres")
const CAR := Vector3(5.4, 3.8, 5.4)
const BUTTON := Vector3(0.0, 1.45, -2.52)
const REACH := 3.4
const DOOR_SEC := 1.7
const START_SEC := 2.4
const TOP_SPEED := 8.5

@export var brings_player: bool = false

var _car: AnimatableBody3D
var _doors: Array[MeshInstance3D] = []
var _door_col: CollisionShape3D
var _button_mat: StandardMaterial3D
var _label: Label3D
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
	_add_solid(Vector3(CAR.x, 0.4, CAR.z), Vector3(0.0, -0.2, 0.0), DARK)
	_add_solid(Vector3(CAR.x, 0.3, CAR.z), Vector3(0.0, CAR.y + 0.15, 0.0), STEEL)
	_add_solid(Vector3(CAR.x, CAR.y, 0.2), Vector3(0.0, CAR.y * 0.5, -CAR.z * 0.5), PANEL)
	for s: float in [-1.0, 1.0]:
		_add_solid(Vector3(0.2, 1.1, CAR.z), Vector3(s * CAR.x * 0.5, 0.55, 0.0), PANEL)
		_add_shape(Vector3(0.2, CAR.y, CAR.z), Vector3(s * CAR.x * 0.5, CAR.y * 0.5, 0.0))
		for k in 5:
			_add_box(Vector3(0.09, CAR.y - 1.1, 0.09), Vector3(s * CAR.x * 0.5, CAR.y * 0.5 + 0.55, -CAR.z * 0.5 + 0.2 + float(k) * (CAR.z - 0.4) * 0.25), STEEL)
		_doors.append(_add_box(Vector3(CAR.x * 0.5, 1.2, 0.12), Vector3.ZERO, STEEL))
		_add_box(Vector3(0.22, CAR.y, 0.22), Vector3(s * CAR.x * 0.5, CAR.y * 0.5, CAR.z * 0.5), STEEL)
	_door_col = _add_shape(Vector3(CAR.x, CAR.y, 0.2), Vector3(0.0, CAR.y * 0.5, CAR.z * 0.5))
	_door_col.disabled = true
	_pose_doors(0.0)
	_add_box(Vector3(0.9, 1.3, 0.12), Vector3(BUTTON.x, BUTTON.y + 0.05, BUTTON.z - 0.04), DARK)
	_button_mat = StandardMaterial3D.new()
	_button_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_button_mat.albedo_color = Color(1.0, 0.72, 0.30)
	var knob := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.24
	disc.bottom_radius = 0.24
	disc.height = 0.14
	knob.mesh = disc
	knob.material_override = _button_mat
	knob.rotation.x = PI * 0.5
	knob.position = BUTTON + Vector3(0.0, 0.0, 0.08)
	_car.add_child(knob)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.80, 0.52)
	lamp.light_energy = 1.7
	lamp.omni_range = 8.0
	lamp.position = Vector3(0.0, CAR.y - 0.5, 0.0)
	_car.add_child(lamp)
	_label = Label3D.new()
	_label.font = WallSign.FONT
	_label.font_size = 72
	_label.pixel_size = 0.0045
	_label.outline_size = 14
	_label.position = BUTTON + Vector3(0.0, 0.95, 0.12)
	_label.visible = false
	_car.add_child(_label)
	if Engine.is_editor_hint():
		return
	_hum = AudioStreamPlayer3D.new()
	_hum.bus = KineticAudio.BUS_WORLD
	_hum.stream = load("res://assets/audio/world/cable_tension_loop.ogg")
	_hum.volume_db = -60.0
	_hum.max_distance = 60.0
	_car.add_child(_hum)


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
		_doors[i].position = Vector3(s * CAR.x * lerpf(0.72, 0.25, shut), 0.6, CAR.z * 0.5)


func is_moving() -> bool:
	return _t >= 0.0


func get_ride_time() -> float:
	return maxf(_t, 0.0)


func can_press() -> bool:
	if brings_player or _t >= 0.0 or _player == null or _player.is_dead:
		return false
	var at := to_local(_player.global_position)
	return absf(at.x) < CAR.x * 0.5 and absf(at.z) < CAR.z * 0.5 and at.distance_to(Vector3(BUTTON.x, at.y, BUTTON.z)) < REACH


func press() -> void:
	if not can_press():
		return
	var director := get_tree().get_first_node_in_group(&"tutorial_director")
	if director == null or not director.has_method(&"start_lift") or not director.call(&"start_lift", self):
		return
	_t = 0.0
	_stand = to_local(_player.global_position)
	_stand = Vector3(clampf(_stand.x, -1.6, 1.6), 0.02, clampf(_stand.z, -1.3, 1.6))
	_door_col.disabled = false
	_label.visible = false
	_button_mat.albedo_color = Color(1.0, 0.30, 0.16)
	KineticAudio.play_world_3d("mech_latch_01", to_global(BUTTON), -8.0, 0.9, 0.02, 10.0, 60.0, KineticAudio.BUS_WORLD)
	KineticAudio.play_world_3d("blast_door_unlatch", global_position, -14.0, 0.85, 0.02, 14.0, 80.0, KineticAudio.BUS_WORLD)


func _unhandled_input(event: InputEvent) -> void:
	if not Engine.is_editor_hint() and event.is_action_pressed(&"interact"):
		press()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _player == null:
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
		return
	_label.visible = can_press()
	if _label.visible:
		_label.text = "[%s] UP" % GameSettings.get_action_bind_label("interact")


func bring(player: PlayerController, height: float, sec: float) -> void:
	_player = player
	_fall_from = height
	_fall_sec = sec
	_fall_t = 0.0
	_stand = Vector3(0.0, 0.02, 0.4)
	_door_col.disabled = false
	_pose_doors(1.0)
	_car.position.y = height
	_hum.play()


func drop_in() -> void:
	_fall_t = -1.0
	_car.position.y = 0.0
	_door_col.disabled = true
	_pose_doors(0.0)
	_hum.stop()


func is_down() -> bool:
	return _fall_t < 0.0 or _fall_t >= _fall_sec


func _ride_down(delta: float) -> void:
	var before := _fall_t
	_fall_t += delta
	var left := 1.0 - clampf(_fall_t / _fall_sec, 0.0, 1.0)
	_car.position.y = _fall_from * left * left * (1.0 + 0.35 * (1.0 - left))
	_hum.volume_db = lerpf(-34.0, -20.0, sqrt(left))
	if _fall_t < _fall_sec:
		_player.global_position = _car.to_global(_stand)
		return
	if before < _fall_sec:
		_car.position.y = 0.0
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
		_speed = move_toward(_speed, TOP_SPEED, delta * 3.4)
		_car.position.y += _speed * delta
		_hum.volume_db = lerpf(-40.0, -21.0, _speed / TOP_SPEED)
	var goal := _car.to_global(_stand)
	_player.global_position = _player.global_position.lerp(goal, clampf(delta * 7.0, 0.0, 1.0)) if _t < START_SEC else goal


func fade_hum(left: float) -> void:
	if _hum != null and _t >= START_SEC:
		_hum.volume_linear = minf(_hum.volume_linear, 0.22 * left)
