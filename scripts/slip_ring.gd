@tool
class_name SlipRing
extends Area3D


const COLOR_IDLE := Color(0.88, 0.82, 0.64)
const COLOR_SPENT := Color(0.26, 0.24, 0.21)
const REARM_SEC := 2.4
const CHAIN_MS := 3600

static var _chain: int = 0
static var _chain_ms: int = -100000

@export var radius: float = 3.4:
	set(v):
		radius = maxf(1.0, v)
		if is_inside_tree():
			_rebuild()
@export var gain: float = 2.5
@export var floor_speed: float = 22.0
@export var soft_cap: float = 36.0

var _mat: StandardMaterial3D
var _hoop: Node3D
var _spent_t: float = 0.0
var _pulse: float = 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	_rebuild()
	if Engine.is_editor_hint():
		return
	add_to_group(&"slip_rings")
	add_to_group(&"resettable_set_pieces")
	body_entered.connect(_on_body_entered)


func _rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_mat = StandardMaterial3D.new()
	_mat.roughness = 0.8
	_mat.emission_enabled = true
	_mat.emission_energy_multiplier = 0.22
	_mat.emission = COLOR_IDLE
	_mat.albedo_color = COLOR_IDLE
	_hoop = Node3D.new()
	add_child(_hoop)
	_hoop.add_child(_make_torus(radius - 0.10, radius + 0.10, _mat))
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.17, 0.18, 0.19)
	steel.roughness = 0.8
	add_child(_make_torus(radius + 0.16, radius + 0.52, steel))
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.52, 0.19, 0.15)
	red.roughness = 0.85
	for i in range(8):
		var clamp_mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.62, 0.72, 0.62)
		clamp_mi.mesh = bm
		clamp_mi.material_override = red
		var a := TAU * float(i) / 8.0
		clamp_mi.position = Vector3(cos(a), sin(a), 0.0) * (radius + 0.34)
		clamp_mi.rotation.z = a
		clamp_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		clamp_mi.visibility_range_end = 220.0
		add_child(clamp_mi)
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius + 0.5
	cyl.height = 2.4
	shape.shape = cyl
	shape.rotation_degrees.x = 90.0
	add_child(shape)


func _make_torus(inner: float, outer: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 20
	t.ring_segments = 6
	mi.mesh = t
	mi.material_override = mat
	mi.rotation_degrees.x = 90.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 320.0
	return mi


func reset_set_piece() -> void:
	_spent_t = 0.0
	_pulse = 0.0
	_show()


func _on_body_entered(body: Node3D) -> void:
	var player := body as PlayerController
	if player == null or player.is_dead or _spent_t > 0.0:
		return
	_spent_t = REARM_SEC
	_pulse = 1.0
	var now := Time.get_ticks_msec()
	_chain = _chain + 1 if now - _chain_ms < CHAIN_MS else 1
	_chain_ms = now
	player.ride_slipstream(gain, floor_speed, soft_cap, _chain)
	KineticAudio.play_world_3d("pneumatic_boost", global_position, 0.0, 1.0 + 0.09 * float(mini(_chain, 9)), 0.0, 24.0, 120.0, KineticAudio.BUS_WORLD)


func _show() -> void:
	if _hoop == null:
		return
	_hoop.scale = Vector3.ONE * (1.0 + 0.32 * _pulse)
	_mat.albedo_color = COLOR_SPENT.lerp(Color(1.0, 1.0, 1.0), _pulse) if _spent_t > 0.0 else COLOR_IDLE
	_mat.emission = _mat.albedo_color


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _spent_t <= 0.0:
		return
	_spent_t = maxf(0.0, _spent_t - delta)
	_pulse = maxf(0.0, _pulse - delta * 2.6)
	_show()
