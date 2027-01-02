@tool
class_name WindSock
extends Node3D


const STEEL: Material = preload("res://materials/rust_steel.tres")
const RINGS := 5
const LONG := 2.1

@export var tall: float = 4.6
@export var blows: Vector3 = Vector3(1.0, 0.0, 0.0)

var _joints: Array[Node3D] = []
var _swivel: Node3D
var _storm: Blizzard
var _t: float = 0.0
var _lift: float = 0.0
var _seen: bool = false


func _ready() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_joints.clear()
	var pole := MeshInstance3D.new()
	var rod := CylinderMesh.new()
	rod.top_radius = 0.06
	rod.bottom_radius = 0.09
	rod.height = tall
	rod.radial_segments = 7
	pole.mesh = rod
	pole.material_override = STEEL
	pole.position.y = tall * 0.5
	add_child(pole)
	_swivel = Node3D.new()
	_swivel.position.y = tall - 0.12
	add_child(_swivel)
	_swivel.basis = Basis.looking_at(blows.normalized(), Vector3.UP)
	var paints: Array[StandardMaterial3D] = []
	for tone: Color in [Color(0.52, 0.12, 0.08), Color(0.70, 0.69, 0.64)]:
		var m := StandardMaterial3D.new()
		m.albedo_color = tone
		m.roughness = 0.95
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		paints.append(m)
	var at: Node3D = _swivel
	for i in RINGS:
		var joint := Node3D.new()
		joint.position.z = 0.0 if i == 0 else -LONG / RINGS
		at.add_child(joint)
		_joints.append(joint)
		var cuff := MeshInstance3D.new()
		var tube := CylinderMesh.new()
		tube.bottom_radius = lerpf(0.34, 0.15, float(i) / RINGS)
		tube.top_radius = lerpf(0.34, 0.15, float(i + 1) / RINGS)
		tube.height = LONG / RINGS + 0.03
		tube.radial_segments = 9
		tube.cap_top = false
		tube.cap_bottom = false
		cuff.mesh = tube
		cuff.material_override = paints[i % 2]
		cuff.rotation.x = -PI * 0.5
		cuff.position.z = -LONG / RINGS * 0.5
		joint.add_child(cuff)
		at = joint
	_pose()


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _storm == null or not is_instance_valid(_storm):
		_storm = get_tree().get_first_node_in_group(&"blizzards") as Blizzard
		return
	_t += delta
	var way := _storm.get_way_at(global_position)
	way = (global_basis.inverse() * way).slide(Vector3.UP)
	if way.length_squared() > 0.01:
		var want := Basis.looking_at(way.normalized(), Vector3.UP).get_rotation_quaternion()
		_swivel.quaternion = _swivel.quaternion.slerp(want, clampf(delta * 2.4, 0.0, 1.0)) if _seen else want
		_seen = true
	_lift = lerpf(_lift, maxf(0.34 * _storm.power, _storm.get_lift()), clampf(delta * 6.0, 0.0, 1.0))
	_pose()


func _pose() -> void:
	var droop := lerpf(1.25, 0.06, _lift)
	for i in _joints.size():
		var wave := sin(_t * lerpf(3.0, 17.0, _lift) - i * 1.1) * lerpf(0.02, 0.13, _lift)
		_joints[i].rotation.x = (-droop * 0.72 if i == 0 else -droop * 0.07) + wave
		_joints[i].rotation.y = wave * 0.7
