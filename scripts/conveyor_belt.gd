@tool
class_name ConveyorBelt
extends Node3D


const BELT: Shader = preload("res://shaders/conveyor_belt.gdshader")
const STEEL: Material = preload("res://materials/bunker_steel.tres")
const TRIM: Material = preload("res://materials/slide_hazard.tres")
const WOOD: Material = preload("res://materials/rust_corrugated.tres")
const DEEP := 0.9
const DROP_LONG := 4.5
const DROP_HIGH := 3.4

@export var size: Vector2 = Vector2(6.0, 40.0)
@export var pace: float = 6.0
@export var crate_every: float = 0.0
@export var crate_size: Vector3 = Vector3(2.4, 1.05, 1.5)
@export var crate_lanes: PackedFloat32Array = PackedFloat32Array([0.0])

var _player: PlayerController
var _crates: Array[AnimatableBody3D] = []
var _loop: AudioStreamPlayer3D
var _t: float = 0.0


func _ready() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_crates.clear()
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_to_group(&"no_wallrun")
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size.x, DEEP, size.y)
	col.shape = box
	col.position.y = -DEEP * 0.5
	body.add_child(col)
	add_child(body)
	var face := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = size
	face.mesh = plane
	var mat := ShaderMaterial.new()
	mat.shader = BELT
	mat.set_shader_parameter(&"belt_size", size)
	mat.set_shader_parameter(&"pace", pace)
	face.material_override = mat
	add_child(face)
	_add_box(self, Vector3(size.x - 0.5, 0.34, size.y - 0.8), Vector3(0.0, -DEEP + 0.17, 0.0), STEEL)
	for s: float in [-1.0, 1.0]:
		_add_box(self, Vector3(0.30, 0.52, size.y), Vector3(s * (size.x * 0.5 + 0.12), -0.22, 0.0), STEEL)
		_add_box(self, Vector3(0.12, 0.10, size.y), Vector3(s * (size.x * 0.5 + 0.12), 0.08, 0.0), TRIM)
		var drum := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.42
		cyl.bottom_radius = 0.42
		cyl.height = size.x
		cyl.radial_segments = 14
		drum.mesh = cyl
		drum.material_override = MovingPaint.of(STEEL)
		drum.rotation.z = PI * 0.5
		drum.position = Vector3(0.0, -0.43, s * (size.y * 0.5 - 0.10))
		add_child(drum)
	var n := maxi(2, int(size.y / 2.0))
	for i in n:
		_add_box(self, Vector3(size.x - 0.3, 0.16, 0.18), Vector3(0.0, -0.20, (float(i) + 0.5) / float(n) * size.y - size.y * 0.5), STEEL)
	if crate_every > 0.0:
		for i in int(size.y / crate_every):
			_crates.append(_make_crate(i))
	_place_crates()
	if Engine.is_editor_hint():
		return
	add_to_group(&"resettable_set_pieces")
	_loop = AudioStreamPlayer3D.new()
	_loop.stream = KineticAudio.get_loop("res://assets/audio/bunker/fan_loop.wav")
	_loop.bus = KineticAudio.BUS_WORLD
	_loop.unit_size = 7.0
	_loop.max_distance = 60.0
	_loop.volume_db = -8.0
	_loop.pitch_scale = 0.66
	add_child(_loop)
	_loop.play(randf() * 2.0)


func _add_box(to: Node3D, box_size: Vector3, at: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = box_size
	mi.mesh = bm
	mi.material_override = MovingPaint.of(mat)
	mi.position = at
	to.add_child(mi)


func _make_crate(i: int) -> AnimatableBody3D:
	var b := AnimatableBody3D.new()
	b.sync_to_physics = false
	b.collision_layer = 1
	b.collision_mask = 0
	b.add_to_group(&"no_wallrun")
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = crate_size
	col.shape = box
	col.position.y = crate_size.y * 0.5
	b.add_child(col)
	_add_box(b, crate_size * Vector3(0.97, 0.98, 0.97), Vector3(0.0, crate_size.y * 0.5, 0.0), WOOD)
	for x: float in [-1.0, 1.0]:
		_add_box(b, Vector3(0.18, crate_size.y + 0.02, crate_size.z + 0.04), Vector3(x * crate_size.x * 0.40, crate_size.y * 0.5, 0.0), STEEL)
	_add_box(b, Vector3(crate_size.x + 0.02, 0.22, crate_size.z + 0.05), Vector3(0.0, crate_size.y - 0.14, 0.0), TRIM)
	b.set_meta(&"lane", crate_lanes[i % crate_lanes.size()] * (size.x - crate_size.x) * 0.5)
	add_child(b)
	return b


func reset_set_piece() -> void:
	_t = 0.0
	_place_crates()


func _place_crates() -> void:
	var n := _crates.size()
	for i in n:
		var far := fposmod(_t * absf(pace) + float(i) * size.y / float(n), size.y)
		var z := far - size.y * 0.5 if pace < 0.0 else size.y * 0.5 - far
		var y := 0.0
		if far < DROP_LONG:
			var left := 1.0 - far / DROP_LONG
			y = DROP_HIGH * (1.0 - (1.0 - left) * (1.0 - left))
		elif far > size.y - 1.2:
			var over := far - size.y + 1.2
			y = -over * over * 1.6
		_crates[i].position = Vector3(float(_crates[i].get_meta(&"lane")), y, z)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
		return
	if _player.console_open:
		return
	_t += delta
	_place_crates()
	if _player.is_dead or not _player.is_on_floor():
		return
	var at := to_local(_player.global_position)
	if absf(at.x) < size.x * 0.5 + 0.2 and absf(at.z) < size.y * 0.5 + 0.1 and at.y > -0.3 and at.y < crate_size.y + 0.3:
		_player.move_and_collide(global_basis * Vector3(0.0, 0.0, -pace * delta))
