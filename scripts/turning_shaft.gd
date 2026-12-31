@tool
class_name TurningShaft
extends Node3D


const STEEL: Material = preload("res://materials/bunker_steel.tres")
const PLATE: Material = preload("res://materials/bunker_plate.tres")
const TRIM: Material = preload("res://materials/slide_hazard.tres")

@export var radius: float = 3.2
@export var length: float = 30.0
@export var drift: float = 5.0
@export var fins: int = 0
@export var fin_high: float = 0.62

var _player: PlayerController
var _drum: Node3D
var _loop: AudioStreamPlayer3D
var _blades: AnimatableBody3D
var _swept: float = 0.0


func _ready() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_to_group(&"no_wallrun")
	var col := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	var pts := PackedVector3Array()
	for i in 32:
		var a := TAU * float(i) / 32.0
		for z: float in [-0.5, 0.5]:
			pts.append(Vector3(sin(a) * radius, cos(a) * radius, z * length))
	hull.points = pts
	col.shape = hull
	body.add_child(col)
	add_child(body)
	_drum = Node3D.new()
	add_child(_drum)
	_add_drum(radius, length, 0.0, PLATE, 32)
	var ribs := 10
	for i in ribs:
		var a := TAU * float(i) / float(ribs)
		var turn := Basis(Vector3(0.0, 0.0, 1.0), a)
		var mi := _add_box(Vector3(0.40, 0.05, length - 1.6), Vector3.ZERO, TRIM if i % 5 == 0 else STEEL)
		mi.transform = Transform3D(turn, turn * Vector3(0.0, radius + 0.005, 0.0))
	var rings := maxi(2, int(length / 7.0))
	for i in rings:
		_add_drum(radius + 0.04, 0.5, (float(i) + 0.5) / float(rings) * length - length * 0.5, STEEL, 32)
	for s: float in [-1.0, 1.0]:
		_add_drum(radius + 0.05, 0.7, s * (length * 0.5 - 0.36), TRIM, 32)
		_add_drum(radius * 0.34, 3.4, s * (length * 0.5 + 1.5), STEEL, 14)
	_build_fins()
	if Engine.is_editor_hint():
		return
	add_to_group(&"resettable_set_pieces")
	_loop = AudioStreamPlayer3D.new()
	_loop.stream = KineticAudio.get_loop("res://assets/audio/bunker/hum_loop.wav")
	_loop.bus = KineticAudio.BUS_WORLD
	_loop.unit_size = 9.0
	_loop.max_distance = 70.0
	_loop.volume_db = -7.0
	_loop.pitch_scale = 0.7
	add_child(_loop)
	_loop.play(randf() * 2.0)


func _build_fins() -> void:
	if fins <= 0:
		return
	_blades = AnimatableBody3D.new()
	_blades.sync_to_physics = false
	_blades.collision_layer = 1
	_blades.collision_mask = 0
	_blades.add_to_group(&"no_wallrun")
	add_child(_blades)
	for i in fins:
		var turn := Basis(Vector3(0.0, 0.0, 1.0), TAU * (float(i) + 0.5) / float(fins))
		var size := Vector3(0.30, fin_high + 0.3, length - 2.4)
		var at := Transform3D(turn, turn * Vector3(0.0, radius + fin_high * 0.5 - 0.15, 0.0))
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		col.shape = box
		col.transform = at
		_blades.add_child(col)
		_add_box(size, Vector3.ZERO, PLATE).transform = at
		_add_box(Vector3(0.36, 0.20, size.z + 0.06), Vector3.ZERO, TRIM).transform = Transform3D(turn, turn * Vector3(0.0, radius + fin_high - 0.07, 0.0))


func reset_set_piece() -> void:
	_swept = 0.0


func get_fin_angle(i: int, ahead: float = 0.0) -> float:
	return wrapf(TAU * (float(i) + 0.5) / float(fins) + _swept - drift / radius * ahead, -PI, PI)


func _add_drum(r: float, long: float, z: float, mat: Material, sides: int) -> void:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = r
	cyl.bottom_radius = r
	cyl.height = long
	cyl.radial_segments = sides
	cyl.rings = 1
	mi.mesh = cyl
	mi.material_override = MovingPaint.of(mat)
	mi.rotation.x = PI * 0.5
	mi.position.z = z
	_drum.add_child(mi)


func _add_box(size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = MovingPaint.of(mat)
	mi.position = at
	_drum.add_child(mi)
	return mi


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
		return
	if _player.console_open:
		return
	_swept = wrapf(_swept - drift / radius * delta, -PI, PI)
	_drum.rotation.z = _swept
	if _blades != null:
		_blades.rotation.z = _swept
	if _player.is_dead or not _player.is_on_floor():
		return
	var at := to_local(_player.global_position)
	if absf(at.z) > length * 0.5 + 0.3 or at.y < 0.0 or absf(Vector2(at.x, at.y).length() - radius) > 0.7:
		return
	var out := Vector2(at.x, at.y).normalized()
	_player.move_and_collide(global_basis * Vector3(out.y, -out.x, 0.0) * drift * delta)
