@tool
class_name CraneLoad
extends BunkerRig


enum Cargo { SLAB, CRATE, DRUMS }

const STEEL: Material = preload("res://materials/bunker_steel.tres")
const STONE: Material = preload("res://materials/bunker_concrete.tres")
const TRIM: Material = preload("res://materials/slide_hazard.tres")
const RUST: Material = preload("res://materials/rust_steel.tres")
const LABEL := "THE CRANE"

@export var arm: float = 14.0
@export var load_size: Vector3 = Vector3(3.4, 3.4, 3.0)
@export var swing_deg: float = 46.0
@export var period: float = 2.8
@export var phase: float = 0.25
@export var cargo: Cargo = Cargo.SLAB

var _bar: Node3D
var _was: float = 0.0


func _build() -> void:
	_bar = Node3D.new()
	add_child(_bar)
	var steel := MovingPaint.of(STEEL)
	_add_box(Vector3(1.8, 0.9, 1.5), TRIM, Vector3(0.0, 0.45, 0.0))
	var drum := CylinderMesh.new()
	drum.top_radius = 0.42
	drum.bottom_radius = 0.42
	drum.height = 1.9
	drum.radial_segments = 12
	_add_mesh(drum, STEEL, Vector3(0.0, 0.0, 0.0)).rotation.z = PI * 0.5
	var top := -arm + load_size.y * 0.5
	var chain := MultiMesh.new()
	chain.transform_format = MultiMesh.TRANSFORM_3D
	var link := TorusMesh.new()
	link.inner_radius = 0.075
	link.outer_radius = 0.15
	link.rings = 8
	link.ring_segments = 5
	chain.mesh = link
	var long := -top - 1.7
	chain.instance_count = maxi(2, int(long / 0.27))
	for i in chain.instance_count:
		chain.set_instance_transform(i, Transform3D(Basis(Vector3.UP, PI * 0.5 * float(i % 2)) * Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(1.0, 1.0, 1.35)), Vector3(0.0, -0.27 * float(i), 0.0)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = chain
	mi.material_override = steel
	_bar.add_child(mi)
	_add_box(Vector3(0.7, 0.55, 0.36), TRIM, Vector3(0.0, top + 1.55, 0.0), _bar)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_add_sling(Vector3(0.0, top + 1.35, 0.0), Vector3(x * load_size.x * 0.44, top, z * load_size.z * 0.42), steel)
	_build_cargo(Vector3(0.0, -arm, 0.0))
	if lamp and not Engine.is_editor_hint():
		_add_lamp(Vector3(0.0, top + 1.05, 0.0), Color(1.0, 0.70, 0.36), 11.0, 2.2, _bar).position = Vector3(0.0, top + 0.6, load_size.z * 0.5 + 2.0)


func _add_sling(a: Vector3, b: Vector3, mat: Material) -> void:
	var rope := CylinderMesh.new()
	rope.top_radius = 0.035
	rope.bottom_radius = 0.035
	rope.height = a.distance_to(b)
	rope.radial_segments = 5
	var up := (b - a).normalized()
	var side := up.cross(Vector3(0.1, 0.0, 1.0)).normalized()
	_add_mesh(rope, mat, Vector3.ZERO, _bar).transform = Transform3D(Basis(side, up, side.cross(up)), (a + b) * 0.5)


func _build_cargo(at: Vector3) -> void:
	if cargo == Cargo.SLAB:
		_add_box(load_size, MovingPaint.of(STONE), at, _bar)
		for s: float in [-1.0, 1.0]:
			_add_box(Vector3(0.24, load_size.y + 0.1, load_size.z + 0.1), TRIM, at + Vector3(s * load_size.x * 0.36, 0.0, 0.0), _bar)
	elif cargo == Cargo.CRATE:
		_add_box(load_size * 0.97, MovingPaint.of(RUST), at, _bar)
		for s: float in [-1.0, 1.0]:
			for k: float in [-1.0, 1.0]:
				_add_box(Vector3(0.24, load_size.y, 0.24), TRIM, at + Vector3(s * load_size.x * 0.47, 0.0, k * load_size.z * 0.47), _bar)
			_add_box(Vector3(load_size.x, 0.24, load_size.z), TRIM, at + Vector3(0.0, s * load_size.y * 0.47, 0.0), _bar)
	else:
		var wide := load_size.x / 3.0
		for i in 3:
			for k in 2:
				var tin := CylinderMesh.new()
				tin.top_radius = minf(wide, load_size.z * 0.5) * 0.49
				tin.bottom_radius = tin.top_radius
				tin.height = load_size.y * 0.92
				tin.radial_segments = 12
				_add_mesh(tin, MovingPaint.of(RUST), at + Vector3((float(i) - 1.0) * wide, 0.0, (float(k) - 0.5) * load_size.z * 0.5), _bar)
		for s: float in [-0.46, 0.0, 0.46]:
			_add_box(Vector3(load_size.x, 0.14, load_size.z), TRIM, at + Vector3(0.0, s * load_size.y, 0.0), _bar)


func get_angle(t: float) -> float:
	return deg_to_rad(swing_deg) * sin(TAU * (t / period + phase))


func _get_cycle() -> float:
	return period


func _run(_delta: float) -> void:
	var gap := _player.global_position.distance_to(global_position)
	if gap > 130.0:
		return
	var now := get_angle(get_clock())
	_bar.rotation.z = now
	if signf(now) != signf(_was) and gap < 60.0:
		KineticAudio.play_world_3d("hammer_pass", _bar.to_global(Vector3(0.0, -arm, 0.0)), 0.0, randf_range(0.92, 1.06), 0.0, 12.0, 70.0, KineticAudio.BUS_WORLD)
	_was = now
	if _player.is_dead:
		return
	var chest := _bar.to_local(_player.global_position + Vector3(0.0, 0.45 if _player._is_sliding else 0.9, 0.0)) + Vector3(0.0, arm, 0.0)
	if absf(chest.x) > load_size.x * 0.5 + 0.32 or absf(chest.y) > load_size.y * 0.5 + 0.7 or absf(chest.z) > load_size.z * 0.5 + 0.32:
		return
	KineticAudio.play_world_3d("press_slam", _player.global_position, 1.0, 1.2, 0.0, 12.0, 80.0, KineticAudio.BUS_WORLD)
	_player._shake_trauma = 1.0
	_player.take_damage(400.0, _bar.to_global(Vector3(0.0, -arm, 0.0)), 24.0, LABEL)
