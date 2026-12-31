@tool
class_name LiveCable
extends LaserGate


const ARCS := 11
const SPARK := Color(0.80, 0.90, 1.0)
const COPPER := Color(0.52, 0.30, 0.16)

@export var sag: float = 0.16
@export var swing_deg: float = 0.0

static var _rubber: StandardMaterial3D
static var _copper: StandardMaterial3D
static var _china: StandardMaterial3D
static var _arc_mat: StandardMaterial3D

var _arcs: MultiMesh
var _arc_node: MultiMeshInstance3D
var _jolt_t: float = 0.0
var _burn: MeshInstance3D


static func make_paint() -> void:
	if _rubber != null:
		return
	_rubber = _plain(Color(0.07, 0.065, 0.06), 0.8)
	_copper = _plain(COPPER, 0.35)
	_copper.metallic = 0.6
	_china = _plain(Color(0.62, 0.56, 0.46), 0.4)
	_arc_mat = StandardMaterial3D.new()
	_arc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_arc_mat.albedo_color = SPARK


static func _plain(col: Color, rough: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = rough
	return mat


static func make_arcs(count: int) -> MultiMesh:
	make_paint()
	var arcs := MultiMesh.new()
	arcs.transform_format = MultiMesh.TRANSFORM_3D
	var bit := BoxMesh.new()
	bit.size = Vector3.ONE
	arcs.mesh = bit
	arcs.instance_count = count
	return arcs


static func put_arc(arcs: MultiMesh, i: int, a: Vector3, b: Vector3, thick: float) -> void:
	var line := b - a
	var far := maxf(line.length(), 0.01)
	var up := line / far
	var side := up.cross(Vector3(0.37, 0.21, 0.90)).normalized()
	arcs.set_instance_transform(i, Transform3D(Basis(side * thick, up * far, side.cross(up) * thick), (a + b) * 0.5))


func _get_label() -> String:
	return "THE LIVE CABLE"


func _get_drop(f: float) -> Vector3:
	var down := sag * 4.0 * f * (1.0 - f)
	return Vector3(0.0, -down, 0.0) if swing_deg == 0.0 else Vector3(down * 0.4, 0.0, 0.0)


func _get_at(f: float) -> Vector3:
	return span * (f - 0.5) + _get_drop(f)


func _build() -> void:
	make_paint()
	_rig = Node3D.new()
	add_child(_rig)
	var way := span.normalized()
	var steps := 8
	for i in steps:
		var a := _get_at(float(i) / steps)
		var b := _get_at(float(i + 1) / steps)
		var bare := i >= 2 and i <= 5
		var bit := CylinderMesh.new()
		bit.top_radius = 0.035 if bare else 0.075
		bit.bottom_radius = bit.top_radius
		bit.height = a.distance_to(b) + 0.04
		bit.radial_segments = 6
		bit.rings = 1
		var up := (b - a).normalized()
		var side := up.cross(Vector3(0.31, 0.2, 0.93)).normalized()
		_add_mesh(bit, _copper if bare else _rubber, Vector3.ZERO, _rig).transform = Transform3D(Basis(side, up, side.cross(up)), (a + b) * 0.5)
	for s: float in [-1.0, 1.0]:
		if swing_deg != 0.0 and signf(way.y) != s:
			continue
		var at := span * 0.5 * s
		for k in 3:
			var cup := CylinderMesh.new()
			cup.top_radius = 0.17 - 0.03 * float(k)
			cup.bottom_radius = cup.top_radius
			cup.height = 0.09
			cup.radial_segments = 10
			var up := way * s
			var side := up.cross(Vector3(0.31, 0.2, 0.93)).normalized()
			_add_mesh(cup, _china, Vector3.ZERO, _rig).transform = Transform3D(Basis(side, up, side.cross(up)), at - way * s * (0.10 + 0.13 * float(k)))
		_add_box(Vector3.ONE * 0.46 - way.abs() * 0.3, MovingPaint.of(STEEL), at, _rig)
	if Engine.is_editor_hint():
		return
	_arcs = make_arcs(ARCS)
	_arc_node = MultiMeshInstance3D.new()
	_arc_node.multimesh = _arcs
	_arc_node.material_override = _arc_mat
	_arc_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rig.add_child(_arc_node)
	_glow = OmniLight3D.new()
	_glow.light_color = Color(0.72, 0.84, 1.0)
	_glow.omni_range = 9.0
	_glow.distance_fade_enabled = true
	_glow.distance_fade_begin = 60.0
	_glow.distance_fade_length = 20.0
	_rig.add_child(_glow)
	_loop = AudioStreamPlayer3D.new()
	_loop.stream = KineticAudio.get_loop("res://assets/audio/bunker/laser_loop.wav")
	_loop.bus = KineticAudio.BUS_WORLD
	_loop.unit_size = 5.0
	_loop.max_distance = 34.0
	_loop.volume_db = -8.0
	_rig.add_child(_loop)
	_loop.play(randf() * 2.0)


func _place(t: float) -> void:
	if swing_deg == 0.0:
		_rig.position = get_offset(t)
		return
	var turn := deg_to_rad(swing_deg) * sin(TAU * (t / period + phase))
	var top := span * 0.5 * signf(span.y)
	_rig.rotation.z = turn
	_rig.position = top - _rig.basis * top


func _get_ends() -> PackedVector3Array:
	var drop := _get_drop(0.5) * 0.6
	return PackedVector3Array([_rig.transform * (span * -0.5 + drop), _rig.transform * (span * 0.5 + drop)])


func _show(lit: bool, warned: bool, _time: float) -> void:
	if _loop.stream_paused == lit:
		_loop.stream_paused = not lit
	_jolt_t -= get_physics_process_delta_time()
	if _jolt_t > 0.0:
		return
	_jolt_t = randf_range(0.03, 0.06)
	var alive := lit or warned and randf() < 0.35
	_arc_node.visible = alive
	_glow.light_energy = randf_range(1.3, 3.0) if lit else (0.8 if alive else 0.0)
	if not alive:
		return
	var from := _get_at(0.0)
	for i in ARCS:
		var f := float(i + 1) / float(ARCS)
		var to := _get_at(f) + (Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * (0.20 if lit else 0.08) if i < ARCS - 1 else Vector3.ZERO)
		put_arc(_arcs, i, from, to, randf_range(0.022, 0.05))
		from = to
