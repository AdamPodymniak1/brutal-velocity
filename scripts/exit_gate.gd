@tool
class_name ExitGate
extends Node3D


const STEEL: Material = preload("res://materials/bunker_steel.tres")
const PLATE: Material = preload("res://materials/bunker_plate.tres")
const DARK: Material = preload("res://materials/bunker_concrete.tres")
const TRIM: Material = preload("res://materials/slide_hazard.tres")
const THICK := 1.2
const LAP := 0.45
const NEAR_FACE := 0.22
const LOW := 0.05
const UNLOCK_SEC := 1.5
const CRACK_SEC := 1.1
const CRACK := 0.045
const SWING := PI * 0.5
const SWING_SEC := 5.4
const PASS_GAP := 2.0
const BAR := Vector3(4.6, 0.52, 0.34)
const BAR_HOME := 2.62
const FLAKES := 260

@export var channel: String = ""
@export var hole: Vector2 = Vector2(10.0, 9.0)

var _leaves: Array[AnimatableBody3D] = []
var _bars: Array[MeshInstance3D] = []
var _t: float = -1.0
var _step: int = 0
var _gust: GPUParticles3D
var haste: float = 1.0


func _ready() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_leaves.clear()
	_bars.clear()
	for side: float in [-1.0, 1.0]:
		_build_leaf(side)
	var turn := 1.0
	for y: float in [0.24, 0.5, 0.76]:
		_build_bar(_leaves[1 if turn > 0.0 else 0], turn, hole.y * y)
		turn = -turn
	for side: float in [-1.0, 1.0]:
		for y: float in [0.14, 0.5, 0.86]:
			_add(self, Vector3(1.5, 0.56, 0.20), Vector3(side * (_get_reach() + 0.84), hole.y * y, 0.34), STEEL)
			_add_hinge(self, Vector3(side * _get_reach(), hole.y * y, 0.0), 0.62)
	_pose()
	if Engine.is_editor_hint():
		return
	_build_gust()
	_find_switch.call_deferred()


func _find_switch() -> void:
	for s in BunkerSwitch.find(get_tree(), channel):
		s.pushed.connect(open)


func _get_reach() -> float:
	return hole.x * 0.5 + LAP


func _build_bar(leaf: Node3D, side: float, high: float) -> void:
	var z := NEAR_FACE + 0.30
	var bar := _add(leaf, BAR, Vector3(-side * _get_reach(), high, z), STEEL)
	bar.set_meta(&"side", side)
	_bars.append(bar)
	for other in _leaves:
		var s := float(other.get_meta(&"side"))
		for x: float in [1.0, 2.1, 4.2] if s == side else [1.0]:
			for lip: float in [-1.0, 1.0]:
				_add(other, Vector3(0.26, 0.10, 0.50), Vector3(s * (x - _get_reach()), high + lip * 0.34, NEAR_FACE + 0.24), DARK)
			_add(other, Vector3(0.26, 0.78, 0.08), Vector3(s * (x - _get_reach()), high, NEAR_FACE + 0.52), DARK)


func _add_hinge(parent: Node3D, at: Vector3, high: float) -> void:
	var mi := MeshInstance3D.new()
	var pin := CylinderMesh.new()
	pin.top_radius = 0.19
	pin.bottom_radius = 0.19
	pin.height = high
	pin.radial_segments = 9
	pin.rings = 1
	mi.mesh = pin
	mi.material_override = MovingPaint.of(STEEL)
	mi.position = at
	parent.add_child(mi)


func _build_leaf(side: float) -> void:
	var leaf := AnimatableBody3D.new()
	leaf.sync_to_physics = false
	leaf.collision_layer = 1
	leaf.collision_mask = 0
	leaf.add_to_group(&"no_wallrun")
	leaf.set_meta(&"side", side)
	add_child(leaf)
	_leaves.append(leaf)
	var wide := _get_reach() - 0.24
	var size := Vector3(wide, hole.y + 0.34, THICK)
	var deep := NEAR_FACE - THICK * 0.5
	var mid := Vector3(-side * (wide * 0.5 + 0.24), LOW + size.y * 0.5, deep)
	leaf.position = Vector3(side * _get_reach(), 0.0, 0.0)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = mid
	leaf.add_child(shape)
	_add(leaf, size - Vector3(0.0, 0.0, 0.44), mid, PLATE)
	for face: float in [-1.0, 1.0]:
		var z := deep + face * (THICK * 0.5 - 0.11)
		for k in 6:
			_add(leaf, Vector3(wide - 0.06, 0.34, 0.24), Vector3(mid.x, 0.9 + float(k) * (size.y - 1.5) / 5.0, z), STEEL)
		for k in 4:
			_add(leaf, Vector3(0.42, size.y - 0.1, 0.32), Vector3(-side * (0.50 + float(k) * (wide - 0.5) / 3.0), mid.y, z), STEEL)
		_add(leaf, Vector3(wide - 0.05, 0.62, 0.30), Vector3(mid.x, LOW + 0.33, z), TRIM)
	for k in 5:
		_add(leaf, Vector3(0.10, 0.62, THICK + 0.05), Vector3(-side * (_get_reach() - 0.036), 1.1 + float(k) * (size.y - 1.9) / 4.0, deep), DARK)


func _add(parent: Node3D, size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = MovingPaint.of(mat)
	mi.position = at
	parent.add_child(mi)
	return mi


func _build_gust() -> void:
	_gust = GPUParticles3D.new()
	_gust.amount = FLAKES
	_gust.lifetime = 2.6
	_gust.emitting = false
	_gust.visibility_aabb = AABB(Vector3(-16.0, -4.0, -10.0), Vector3(32.0, 18.0, 40.0))
	var way := ParticleProcessMaterial.new()
	way.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	way.emission_box_extents = Vector3(1.6, hole.y * 0.5, 0.6)
	way.direction = Vector3(0.0, -0.05, 1.0)
	way.spread = 17.0
	way.initial_velocity_min = 7.0
	way.initial_velocity_max = 15.0
	way.gravity = Vector3(0.0, -2.2, 0.0)
	way.damping_min = 2.0
	way.damping_max = 5.0
	way.scale_min = 0.5
	way.scale_max = 1.5
	_gust.process_material = way
	var flake := QuadMesh.new()
	flake.size = Vector2.ONE * 0.05
	flake.material = SnowFall.make_flake()
	_gust.draw_pass_1 = flake
	_gust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gust.position = Vector3(0.0, hole.y * 0.5, -0.5)
	add_child(_gust)


func open() -> void:
	if _t < 0.0:
		_t = 0.0


func open_now() -> void:
	_t = UNLOCK_SEC + CRACK_SEC + SWING_SEC
	_step = 6
	_pose()


func shut_now() -> void:
	_t = -1.0
	_step = 0
	_pose()


func get_gap() -> float:
	return minf(hole.x, _get_reach() * (1.0 - cos(_leaves[1].rotation.y)) * 2.0)


func is_opening() -> bool:
	return _t >= UNLOCK_SEC


func get_share() -> float:
	return clampf(get_gap() / hole.x, 0.0, 1.0)


func _pose() -> void:
	var t := maxf(_t, 0.0)
	var slip := smoothstep(0.2, UNLOCK_SEC, t)
	for bar in _bars:
		bar.position.x = float(bar.get_meta(&"side")) * (slip * BAR_HOME - _get_reach())
	var crack := smoothstep(0.0, 0.35, t - UNLOCK_SEC) * CRACK
	var k := clampf((t - UNLOCK_SEC - CRACK_SEC) / SWING_SEC, 0.0, 1.0)
	var turn := crack + (SWING - CRACK) * k * k * (3.0 - 2.0 * k)
	for leaf in _leaves:
		leaf.rotation.y = -float(leaf.get_meta(&"side")) * turn


func _say(key: String, vol: float, pitch: float) -> void:
	KineticAudio.play_world_3d(key, to_global(Vector3(0.0, 3.0, 1.0)), vol, pitch, 0.0, 26.0, 160.0, KineticAudio.BUS_WORLD)


func _shake(power: float) -> void:
	var player := get_tree().root.find_child("Player", true, false) as PlayerController
	if player != null and player.global_position.distance_to(global_position) < 40.0:
		player._shake_trauma = maxf(player._shake_trauma, power)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or _t < 0.0 or _t > UNLOCK_SEC + CRACK_SEC + SWING_SEC + 0.2:
		return
	_t += delta * haste
	if _step == 0:
		_step = 1
		_say("mech_latch_01", 3.0, 0.5)
		_say("cable_creak_02", 0.0, 0.7)
	elif _step == 1 and _t > UNLOCK_SEC * 0.55:
		_step = 2
		_say("blast_door_unlatch", 3.0, 0.7)
	elif _step == 2 and _t > UNLOCK_SEC:
		_step = 3
		_say("gate_slam_shut", 0.0, 0.8)
		_say("struct_screech_01", -4.0, 0.7)
		_shake(0.5)
		if _gust != null:
			_gust.emitting = true
	elif _step == 3 and _t > UNLOCK_SEC + CRACK_SEC:
		_step = 4
		_say("struct_screech_02", -3.0, 0.52)
		_shake(0.35)
	elif _step == 4 and _t > UNLOCK_SEC + CRACK_SEC + SWING_SEC * 0.45:
		_step = 5
		_say("cable_creak_01", 0.0, 0.6)
	elif _step == 5 and _t > UNLOCK_SEC + CRACK_SEC + SWING_SEC * 0.96:
		_step = 6
		_say("gate_heavy_01", 2.0, 0.6)
		_shake(0.4)
		if _gust != null:
			_gust.emitting = false
	_pose()
