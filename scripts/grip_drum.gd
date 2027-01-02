@tool
class_name GripDrum
extends Node3D


enum Way { ALONG, ACROSS }

const STEEL: Material = preload("res://materials/bunker_steel.tres")
const STEPS := 16
const RING := Vector2(0.34, 0.24)

@export var way: Way = Way.ALONG
@export var radius: float = 5.4
@export var long: float = 22.0
@export var strips: int = 2
@export var strip_deg: float = 62.0
@export var inside: bool = true
@export var turn_sec: float = 7.0
@export var phase_deg: float = 0.0
@export var steel: Material = STEEL

var _clock: float = 0.0
var _hub: Node3D
var _hum: AudioStreamPlayer3D
var _player: PlayerController


func _ready() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_hub = Node3D.new()
	add_child(_hub)
	if way == Way.ACROSS:
		rotation_degrees.y += 0.0
	for i in strips:
		_add_strip(TAU * float(i) / float(strips))
	_add_frame()
	_turn()
	if Engine.is_editor_hint():
		return
	add_to_group(&"resettable_set_pieces")
	_hum = KineticAudio.attach_loop_3d(self, "drum_turn", -12.0, 12.0, 70.0)


func _put(a: float, r: float, along: float) -> Vector3:
	return Vector3(sin(a) * r, -cos(a) * r, along) if way == Way.ALONG else Vector3(along, cos(a) * r, sin(a) * r)


func _add_strip(at: float) -> void:
	var wide := deg_to_rad(strip_deg)
	var count := maxi(2, int(strip_deg / 7.0))
	var edge_a := PackedVector3Array()
	var edge_b := PackedVector3Array()
	for i in count + 1:
		var a := at + wide * (float(i) / float(count) - 0.5)
		var p := _put(a, radius, long * 0.5)
		var q := _put(a, radius, -long * 0.5)
		edge_a.append(p)
		edge_b.append(q)
	var plate := GripPlate.new()
	plate.left = edge_a
	plate.right = edge_b
	plate.guarded = false
	plate.turning = true
	var mid := (edge_a[0] + edge_b[0]) * 0.5
	var out := (edge_b[0] - edge_a[0]).cross(edge_a[1] - edge_a[0])
	var hub_way := -Vector3(mid.x, mid.y, 0.0) if way == Way.ALONG else Vector3(0.0, mid.y, mid.z) * (-1.0 if inside else 1.0)
	if not inside and way == Way.ALONG:
		hub_way = -hub_way
	if out.dot(hub_way) < 0.0:
		plate.left = edge_b
		plate.right = edge_a
	plate.backing = 0.12
	plate.backing_skin = steel
	_hub.add_child(plate)


func _add_box(size: Vector3, at: Transform3D) -> void:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = MovingPaint.of(steel)
	mi.transform = at
	_hub.add_child(mi)


func _add_face(st: SurfaceTool, corners: Array[Vector3], out: Vector3) -> void:
	var order: Array[int] = [0, 1, 2, 0, 2, 3]
	if (corners[1] - corners[0]).cross(corners[2] - corners[0]).dot(out) > 0.0:
		order = [0, 2, 1, 0, 3, 2]
	for k in order:
		st.set_normal(out)
		st.add_vertex(corners[k])


func _add_rings(outer: float, rings: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var low := outer - RING.y * 0.5
	var high := outer + RING.y * 0.5
	var ahead := _put(0.0, 0.0, 1.0)
	for k in rings:
		var along := lerpf(-long * 0.5 + 0.2, long * 0.5 - 0.2, float(k) / float(rings - 1))
		var near := along - RING.x * 0.5
		var far := along + RING.x * 0.5
		for i in STEPS:
			var a := TAU * float(i) / float(STEPS)
			var b := TAU * float(i + 1) / float(STEPS)
			var out := _put((a + b) * 0.5, 1.0, 0.0)
			_add_face(st, [_put(a, high, near), _put(b, high, near), _put(b, high, far), _put(a, high, far)], out)
			_add_face(st, [_put(a, low, near), _put(b, low, near), _put(b, low, far), _put(a, low, far)], -out)
			_add_face(st, [_put(a, low, far), _put(b, low, far), _put(b, high, far), _put(a, high, far)], ahead)
			_add_face(st, [_put(a, low, near), _put(b, low, near), _put(b, high, near), _put(a, high, near)], -ahead)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = MovingPaint.of(steel)
	_hub.add_child(mi)


func _add_frame() -> void:
	var outer := radius + (0.46 if inside else -0.42)
	var rings := maxi(2, int(long / 6.0) + 1)
	_add_rings(outer, rings)
	if way == Way.ACROSS:
		for k in rings:
			var along := lerpf(-long * 0.5 + 0.2, long * 0.5 - 0.2, float(k) / float(rings - 1))
			for i in 4:
				_add_box(Vector3(0.26, outer * 2.0, 0.26), Transform3D(Basis(Vector3.RIGHT, PI * float(i) / 4.0), Vector3(along, 0.0, 0.0)))
		_add_box(Vector3(long + 2.0, 0.7, 0.7), Transform3D.IDENTITY)


func reset_set_piece() -> void:
	_clock = 0.0
	_turn()


func _turn() -> void:
	var a := deg_to_rad(phase_deg) + TAU * _clock / turn_sec
	_hub.rotation = Vector3(0.0, 0.0, a) if way == Way.ALONG else Vector3(a, 0.0, 0.0)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _player == null:
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
		return
	if _player.console_open:
		return
	_clock += delta
	_turn()
