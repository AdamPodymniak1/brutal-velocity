class_name DeepGate
extends Node3D


const STEEL: Material = preload("res://materials/rust_steel.tres")
const PLATE: Material = preload("res://materials/metal_cladding.tres")
const DARK: Material = preload("res://materials/dark_concrete.tres")
const HAZARD: Material = preload("res://materials/slide_hazard.tres")
const LEAF := Vector3(2.62, 4.6, 0.46)
const LEAF_Z := 0.20
const TRAVEL := 2.56
const WHEEL_AT := Vector2(1.36, 2.35)
const BOLT_ROWS: Array[float] = [1.12, 3.58]
const BOLT_THROW := 0.78
const POCKET_X := Vector2(2.52, 5.46)
const POCKET_Z := Vector2(-0.16, 1.16)
const HEAD_Y := Vector2(4.68, 5.40)
const UNLOCK_SEC := 0.95
const SLIDE_SEC := 2.5

var _leaves: Array[AnimatableBody3D] = []
var _wheels: Array[Node3D] = []
var _bolts: Array[MeshInstance3D] = []
var _t: float = -1.0
var _step: int = 0


func _ready() -> void:
	for side: float in [-1.0, 1.0]:
		_build_leaf(side)
		_build_pocket(side)
	for y: float in BOLT_ROWS:
		_bolts.append(_add(_leaves[1], Vector3(1.24, 0.24, 0.20), Vector3(0.0, y, 0.56), STEEL))
	var mid := (HEAD_Y.x + HEAD_Y.y) * 0.5
	var deep := POCKET_Z.y - POCKET_Z.x
	var front := (POCKET_Z.x + POCKET_Z.y) * 0.5
	_add_solid(Vector3(POCKET_X.y * 2.0, HEAD_Y.y - HEAD_Y.x, deep), Vector3(0.0, mid, front), STEEL)
	_add(self, Vector3(POCKET_X.y * 2.0 + 0.1, 0.12, 0.10), Vector3(0.0, HEAD_Y.x + 0.10, POCKET_Z.y + 0.04), DARK)
	_add(self, Vector3(POCKET_X.y * 2.0 + 0.1, 0.12, 0.10), Vector3(0.0, HEAD_Y.y - 0.08, POCKET_Z.y + 0.04), DARK)
	_add(self, Vector3(POCKET_X.x * 2.0, 0.03, 0.62), Vector3(0.0, 0.015, LEAF_Z), STEEL)
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(0.50, 0.32, 0.16)
	glow.emission_enabled = true
	glow.emission = Color(0.80, 0.46, 0.20)
	glow.emission_energy_multiplier = 1.1
	glow.roughness = 1.0
	for x: float in [-1.5, 1.5]:
		_add(self, Vector3(0.62, 0.26, 0.10), Vector3(x, mid, POCKET_Z.y + 0.03), DARK)
		_add(self, Vector3(0.46, 0.13, 0.08), Vector3(x, mid, POCKET_Z.y + 0.08), glow)


func _build_leaf(side: float) -> void:
	var leaf := AnimatableBody3D.new()
	leaf.sync_to_physics = false
	leaf.collision_layer = 1
	leaf.collision_mask = 0
	leaf.add_to_group(&"no_wallrun")
	add_child(leaf)
	_leaves.append(leaf)
	var at := Vector3(side * LEAF.x * 0.5, LEAF.y * 0.5 + 0.03, LEAF_Z)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = LEAF
	shape.shape = box
	shape.position = at
	leaf.add_child(shape)
	var face := LEAF_Z + LEAF.z * 0.5
	_add(leaf, LEAF, at, PLATE)
	for y: float in [0.86, 1.74, 2.96, 3.84, 4.54]:
		_add(leaf, Vector3(LEAF.x - 0.02, 0.16, 0.10), Vector3(side * LEAF.x * 0.5, y, face + 0.05), STEEL)
	for x: float in [0.13, LEAF.x - 0.14]:
		_add(leaf, Vector3(0.24, LEAF.y - 0.10, 0.13), Vector3(side * x, LEAF.y * 0.5 + 0.03, face + 0.06), STEEL)
	_add(leaf, Vector3(LEAF.x - 0.04, 0.50, 0.12), Vector3(side * LEAF.x * 0.5, 0.33, face + 0.07), HAZARD)
	for y: float in BOLT_ROWS:
		_add(leaf, Vector3(0.20, 0.44, 0.26), Vector3(side * 0.40, y, face + 0.13), DARK)
	_add(leaf, Vector3(0.94, 0.94, 0.09), Vector3(side * WHEEL_AT.x, WHEEL_AT.y, face + 0.04), DARK)
	var wheel := Node3D.new()
	wheel.position = Vector3(side * WHEEL_AT.x, WHEEL_AT.y, face + 0.28)
	leaf.add_child(wheel)
	_wheels.append(wheel)
	_ring(wheel, 0.50, 0.06, Vector3.ZERO)
	for i in 3:
		var a := TAU * float(i) / 3.0 + 0.5
		var spoke := _add(wheel, Vector3(0.08, 0.50, 0.08), Vector3(cos(a), sin(a), 0.0) * 0.25, STEEL)
		spoke.rotation.z = a - PI * 0.5
	_add(leaf, Vector3(0.20, 0.20, 0.34), Vector3(side * WHEEL_AT.x, WHEEL_AT.y, face + 0.16), STEEL)


func _build_pocket(side: float) -> void:
	var wide := POCKET_X.y - POCKET_X.x
	var x := side * (POCKET_X.x + POCKET_X.y) * 0.5
	var tall := HEAD_Y.x
	_add_solid(Vector3(wide, tall, 0.14), Vector3(x, tall * 0.5, POCKET_Z.y - 0.07), PLATE)
	_add_solid(Vector3(0.14, tall, POCKET_Z.y - POCKET_Z.x), Vector3(side * (POCKET_X.y - 0.07), tall * 0.5, (POCKET_Z.x + POCKET_Z.y) * 0.5), STEEL)
	_add(self, Vector3(0.34, tall, 0.10), Vector3(side * (POCKET_X.x + 0.17), tall * 0.5, POCKET_Z.y + 0.04), HAZARD)
	_add(self, Vector3(0.24, tall, 0.10), Vector3(side * (POCKET_X.y - 0.11), tall * 0.5, POCKET_Z.y + 0.04), STEEL)
	for y: float in [0.16, 1.62, 3.10]:
		_add(self, Vector3(wide - 0.5, 0.20, 0.08), Vector3(x, y, POCKET_Z.y + 0.03), STEEL)
	for i in 7:
		_add(self, Vector3(0.12, 0.12, 0.07), Vector3(side * (POCKET_X.y - 0.11), 0.40 + float(i) * 0.64, POCKET_Z.y + 0.11), DARK)


func _add(parent: Node3D, size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = MovingPaint.of(mat)
	mi.position = at
	parent.add_child(mi)
	return mi


func _add_solid(size: Vector3, at: Vector3, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_to_group(&"no_wallrun")
	body.position = at
	add_child(body)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	_add(body, size, Vector3.ZERO, mat)


func _ring(parent: Node3D, radius: float, thick: float, at: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius - thick
	tm.outer_radius = radius + thick
	tm.rings = 18
	tm.ring_segments = 6
	mi.mesh = tm
	mi.material_override = MovingPaint.of(STEEL)
	mi.rotation.x = PI * 0.5
	mi.position = at
	parent.add_child(mi)


func open() -> void:
	if _t < 0.0:
		_t = 0.0


func open_now() -> void:
	_t = UNLOCK_SEC + SLIDE_SEC
	_step = 4
	_pose()


func get_gap() -> float:
	return _leaves[1].position.x * 2.0


func _say(key: String, vol: float, pitch: float) -> void:
	KineticAudio.play_world_3d(key, to_global(Vector3(0.0, 2.5, 0.6)), vol, pitch, 0.0, 18.0, 120.0, KineticAudio.BUS_WORLD)


func _pose() -> void:
	var turn := smoothstep(0.0, UNLOCK_SEC, _t) * 4.4
	_wheels[0].rotation.z = turn
	_wheels[1].rotation.z = -turn
	var slip := smoothstep(0.35 * UNLOCK_SEC, UNLOCK_SEC, _t) * BOLT_THROW
	for bolt in _bolts:
		bolt.position.x = slip
	var k := clampf((_t - UNLOCK_SEC) / SLIDE_SEC, 0.0, 1.0)
	var shift := TRAVEL * smoothstep(0.0, 1.0, k)
	_leaves[0].position.x = -shift
	_leaves[1].position.x = shift


func _physics_process(delta: float) -> void:
	if _t < 0.0 or _t > UNLOCK_SEC + SLIDE_SEC + 0.1:
		return
	_t += delta
	if _step == 0:
		_step = 1
		_say("mech_latch_01", 1.0, 0.62)
		_say("cable_creak_02", -3.0, 0.8)
	elif _step == 1 and _t > UNLOCK_SEC * 0.7:
		_step = 2
		_say("blast_door_unlatch", 1.0, 0.8)
	elif _step == 2 and _t > UNLOCK_SEC:
		_step = 3
		_say("struct_screech_02", -5.0, 0.66)
	elif _step == 3 and _t > UNLOCK_SEC + SLIDE_SEC * 0.92:
		_step = 4
		_say("gate_heavy_01", 0.0, 0.7)
	_pose()
