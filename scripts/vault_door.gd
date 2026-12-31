class_name VaultDoor
extends Node3D


signal pressed
signal shut

const STEEL: Material = preload("res://materials/rust_steel.tres")
const PLATE: Material = preload("res://materials/metal_cladding.tres")
const DARK: Material = preload("res://materials/dark_concrete.tres")
const HAZARD: Material = preload("res://materials/slide_hazard.tres")
const CLOSE_SEC := 4.6
const DELAY := 0.55

@export var opening: Vector2 = Vector2(9.0, 7.4)
@export var thick: float = 1.5
@export var button_at: Vector3 = Vector3(8.35, 1.7, -6.5)
@export var sealed: bool = false

var armed: bool = true

var _leaves: Array[AnimatableBody3D] = []
var _switch: BunkerSwitch
var _t: float = -1.0
var _player: PlayerController
var _slammed: bool = false


func _ready() -> void:
	for s: float in [-1.0, 1.0]:
		var leaf := AnimatableBody3D.new()
		leaf.sync_to_physics = false
		leaf.collision_layer = 1
		leaf.collision_mask = 0
		leaf.add_to_group(&"no_wallrun")
		add_child(leaf)
		_leaves.append(leaf)
		var w := opening.x * 0.5 + 0.35
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(w, opening.y + 0.6, thick)
		shape.shape = box
		leaf.add_child(shape)
		_add(leaf, box.size, Vector3.ZERO, PLATE)
		for z: float in [-1.0, 1.0]:
			for y in 4:
				_add(leaf, Vector3(w - 0.3, 0.34, 0.14), Vector3(0.0, (float(y) - 1.5) * opening.y * 0.27, z * (thick * 0.5 + 0.05)), STEEL)
			_add(leaf, Vector3(0.5, opening.y + 0.4, 0.16), Vector3(-s * (w * 0.5 - 0.27), 0.0, z * (thick * 0.5 + 0.06)), HAZARD)
			for y in 7:
				for x in 2:
					_add(leaf, Vector3(0.2, 0.2, 0.12), Vector3((float(x) - 0.5) * (w - 0.8), (float(y) - 3.0) * opening.y * 0.145, z * (thick * 0.5 + 0.12)), STEEL)
		for y in 3:
			_add(leaf, Vector3(1.0, 0.42, 0.42), Vector3(-s * w * 0.5, (float(y) - 1.0) * opening.y * 0.30, 0.0), STEEL)
	_pose(1.0 if sealed else 0.0)
	_build_button()
	if sealed:
		armed = false
		_switch.hold_down()
		set_physics_process(false)


func _add(parent: Node3D, size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = MovingPaint.of(mat)
	mi.position = at
	parent.add_child(mi)
	return mi


func _build_button() -> void:
	_switch = BunkerSwitch.new()
	_switch.locked = true
	_switch.pushed.connect(press)
	_switch.position = button_at
	_switch.rotation.y = -PI * 0.5 * signf(button_at.x)
	add_child(_switch)


func _pose(k: float) -> void:
	var w := opening.x * 0.5 + 0.35
	for i in _leaves.size():
		var s := -1.0 if i == 0 else 1.0
		_leaves[i].position = Vector3(s * lerpf(w * 1.5 + 0.2, w * 0.5 - 0.02, k), opening.y * 0.5, 0.0)


func can_press() -> bool:
	return armed and _t < 0.0 and _player != null and not _player.is_dead


func press() -> void:
	if not can_press():
		return
	_t = 0.0
	_switch.hold_down()
	pressed.emit()


func get_closed() -> float:
	return clampf((_t - DELAY) / CLOSE_SEC, 0.0, 1.0)


func _physics_process(delta: float) -> void:
	if _player == null:
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
		return
	if _t < 0.0:
		_switch.locked = not can_press()
		return
	var before := _t
	_t += delta
	if before < DELAY and _t >= DELAY:
		KineticAudio.play_world_3d("blast_door_unlatch", global_position, 3.0, 0.72, 0.0, 26.0, 120.0, KineticAudio.BUS_WORLD)
		KineticAudio.play_world_3d("struct_screech_02", global_position, -4.0, 0.62, 0.0, 26.0, 120.0, KineticAudio.BUS_WORLD)
	var k := get_closed()
	_pose(smoothstep(0.0, 1.0, k) * 0.35 + k * 0.65)
	if k > 0.0 and k < 1.0:
		_player._shake_trauma = maxf(_player._shake_trauma, 0.16)
	if k >= 1.0 and not _slammed:
		_slammed = true
		_player._shake_trauma = 0.9
		KineticAudio.play_world_3d("gate_slam_shut", global_position, 5.0, 0.62, 0.0, 34.0, 160.0, KineticAudio.BUS_WORLD)
		KineticAudio.play_world_3d("slam_concrete_02", global_position, 2.0, 0.55, 0.0, 34.0, 160.0, KineticAudio.BUS_WORLD)
		shut.emit()
