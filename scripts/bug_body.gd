class_name BugBody
extends Node3D


const ROPES := 16
const RACK_AT := Vector3(0.0, 0.42, 0.50)
const HEAD_AT := Vector3(0.0, -0.06, -1.72)
const TAIL_AT := Vector3(0.0, 0.10, 1.74)

var launcher: bool = false
var legs: BugLegs
var flare: float = 0.0
var jaw: float = 0.0
var glare: float = 0.25
var rear: float = 0.0
var aim: float = 0.0
var loaded: int = 16
var shake: float = 0.0
var head_part: BugPart
var tail_part: BugPart
var dead: bool = false

var _spine: Node3D
var _head: Node3D
var _tail: Node3D
var _rack: Node3D
var _rockets: MultiMesh
var _doors: Array[Node3D] = []
var _jaws: Array[Node3D] = []
var _ropes: SinewString
var _eye_mat: StandardMaterial3D
var _lamp: SpotLight3D
var _head_vel: Vector3 = Vector3.ZERO
var _tail_vel: Vector3 = Vector3.ZERO
var _lean: Vector2 = Vector2.ZERO
var _prior: Vector3 = Vector3.ZERO
var _t: float = 0.0
var _flare: float = 0.0
var _jaw: float = 0.0
var _aim: float = 0.0
var _rear: float = 0.0
var _glare: float = 0.0
var _jolt: Vector3 = Vector3.ZERO
var _fall: Array[Vector3] = []


func setup(is_launcher: bool, enemy: KineticEnemy) -> void:
	launcher = is_launcher
	top_level = true
	var kind := "rack" if launcher else "car"
	_spine = _piece("%s_body" % kind)
	_head = _piece("%s_head" % kind)
	_tail = _piece("%s_tail" % kind)
	_eye_mat = StandardMaterial3D.new()
	_eye_mat.albedo_color = Color(0.30, 0.28, 0.22)
	_eye_mat.emission_enabled = true
	_eye_mat.emission = Color(1.0, 0.80, 0.48) if not launcher else Color(1.0, 0.62, 0.34)
	for s: float in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.19
		ball.height = 0.26
		ball.radial_segments = 10
		ball.rings = 5
		eye.mesh = ball
		eye.material_override = _eye_mat
		eye.position = Vector3(s * 0.50, -0.02, -0.73) if not launcher else Vector3(s * 0.52, 0.14, -0.70)
		_head.add_child(eye)
		var jaw_node := Node3D.new()
		jaw_node.position = Vector3(s * 0.62, -0.36, -0.52)
		jaw_node.add_child(_mesh("jaw"))
		jaw_node.scale.x = s
		_head.add_child(jaw_node)
		_jaws.append(jaw_node)
		var door := Node3D.new()
		door.position = Vector3(s * 0.82, 0.02, -0.52) if not launcher else Vector3(s * 0.80, 0.10, -0.98)
		var skin := _mesh("%s_door" % kind)
		skin.scale = Vector3(s, 1.0, 1.0 if not launcher else 0.72)
		door.add_child(skin)
		_spine.add_child(door)
		_doors.append(door)
	_lamp = SpotLight3D.new()
	_lamp.light_color = Color(1.0, 0.86, 0.62)
	_lamp.spot_range = 26.0
	_lamp.spot_angle = 30.0
	_lamp.light_energy = 0.0
	_lamp.shadow_enabled = false
	_lamp.position = Vector3(0.0, 0.0, -0.9)
	_head.add_child(_lamp)
	if launcher:
		_rack = Node3D.new()
		_rack.position = RACK_AT
		_rack.add_child(_mesh("rack_rails"))
		_rockets = MultiMesh.new()
		_rockets.transform_format = MultiMesh.TRANSFORM_3D
		_rockets.mesh = BugArt.get_part("rocket")
		_rockets.instance_count = 16
		for i in 16:
			_rockets.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(1.0, 1.0, 1.5)), get_rail(i)))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = _rockets
		_rack.add_child(mi)
		_spine.add_child(_rack)
	_ropes = SinewString.new()
	add_child(_ropes)
	_ropes.setup(ROPES)
	legs = BugLegs.new()
	add_child(legs)
	head_part = _zone(enemy, 0.8)
	tail_part = _zone(enemy, 0.9)


static func get_rail(i: int) -> Vector3:
	return Vector3(-0.77 + 0.22 * float(i % 8), 0.19 if i < 8 else -0.19, -0.25)


func get_muzzle(i: int) -> Vector3:
	return _rack.global_transform * (get_rail(i) + Vector3(0.0, 0.0, -1.2)) if _rack != null else _head.global_position


func get_rack_way() -> Vector3:
	return -_rack.global_basis.z if _rack != null else Vector3.UP


func get_tail() -> Vector3:
	return _tail.global_transform * Vector3(0.0, 1.1, 0.8)


func get_head() -> Vector3:
	return _head.global_position


func _zone(enemy: KineticEnemy, share: float) -> BugPart:
	var part := BugPart.new()
	part.bug = enemy
	part.share = share
	add_child(part)
	return part


func _mesh(key: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = BugArt.get_part(key)
	return mi


func _piece(key: String) -> Node3D:
	var node := Node3D.new()
	node.top_level = true
	node.add_child(_mesh(key))
	add_child(node)
	return node


func wake(core: Vector3, facing: Basis) -> void:
	dead = false
	visible = true
	flare = 0.0
	jaw = 0.0
	glare = 0.25
	rear = 0.0
	aim = 0.0
	loaded = 16
	_spine.global_transform = Transform3D(facing, core)
	_head.global_transform = Transform3D(facing, core + facing * HEAD_AT)
	_tail.global_transform = Transform3D(facing, core + facing * TAIL_AT)
	_head_vel = Vector3.ZERO
	_tail_vel = Vector3.ZERO
	_prior = Vector3.ZERO
	legs.wake(core, facing)
	set_zones(true)


func set_zones(on: bool) -> void:
	head_part.is_spawned = on
	tail_part.is_spawned = on


func hide_all() -> void:
	visible = false
	set_zones(false)
	legs.rest()


func jolt(push: Vector3) -> void:
	_jolt += push.limit_length(30.0) * 0.010
	_head_vel += push.limit_length(30.0) * 0.18
	_tail_vel += push.limit_length(30.0) * 0.14
	legs.flinch(push)


func die(push: Vector3) -> void:
	dead = true
	set_zones(false)
	legs.limp = true
	_lamp.light_energy = 0.0
	_fall = [Vector3(push.x * 0.16, 3.0, push.z * 0.16), Vector3(push.x * 0.34 + randf_range(-3.0, 3.0), 6.5, push.z * 0.34 + randf_range(-3.0, 3.0)), Vector3(push.x * 0.28 + randf_range(-3.0, 3.0), 5.0, push.z * 0.28 + randf_range(-3.0, 3.0))]


func update(delta: float, core: Vector3, facing: Basis, vel: Vector3, look: Vector3) -> void:
	_t += delta
	_flare = lerpf(_flare, flare, clampf(delta * 12.0, 0.0, 1.0))
	_jaw = lerpf(_jaw, jaw, clampf(delta * 16.0, 0.0, 1.0))
	_aim = lerpf(_aim, aim, clampf(delta * 5.0, 0.0, 1.0))
	_rear = lerpf(_rear, rear, clampf(delta * 9.0, 0.0, 1.0))
	_glare = lerpf(_glare, glare, clampf(delta * 14.0, 0.0, 1.0))
	_jolt = _jolt.lerp(Vector3.ZERO, clampf(delta * 8.0, 0.0, 1.0))
	var push := (vel - _prior) / maxf(delta, 0.001)
	_prior = vel
	var local := facing.inverse() * push
	_lean = _lean.lerp(Vector2(clampf(local.z * 0.004, -0.22, 0.22), clampf(-local.x * 0.004, -0.2, 0.2)), clampf(delta * 6.0, 0.0, 1.0))
	var pace := clampf(Vector2(vel.x, vel.z).length() / 8.0, 0.0, 1.4)
	var bob := sin(_t * 15.0) * 0.07 * pace + sin(_t * 1.9) * 0.05
	var rattle := Vector3(sin(_t * 71.0), sin(_t * 83.0), sin(_t * 67.0)) * 0.035 * shake
	var spine := Transform3D(facing * Basis.from_euler(Vector3(_lean.x + _jolt.z * 0.4 - _rear * 0.16, 0.0, _lean.y + sin(_t * 7.5) * 0.045 * pace)), core + Vector3(0.0, bob, 0.0) + rattle + _jolt)
	_spine.global_transform = spine
	var to := look - _head.global_position
	var flat := facing.inverse() * to
	var yaw := clampf(atan2(-flat.x, -flat.z), -0.9, 0.9)
	var pitch := clampf(atan2(flat.y, Vector2(flat.x, flat.z).length()), -0.6, 0.6)
	var want := facing * Basis.from_euler(Vector3(pitch * 0.8 + sin(_t * 2.6) * 0.03, yaw * 0.85, sin(_t * 1.7) * 0.06 + sin(_t * 60.0) * 0.03 * shake))
	_follow(_head, spine * (HEAD_AT + Vector3(-yaw * 0.5, pitch * 0.35 - 0.12 * _rear, 0.10 * absf(yaw))), want, true, delta)
	_follow(_tail, spine * (TAIL_AT + Vector3(0.0, 0.75 * _rear, -0.55 * _rear)), facing * Basis.from_euler(Vector3(0.10 + _rear * 0.85 + sin(_t * 2.1) * 0.03, 0.0, sin(_t * 7.5 + 1.0) * 0.05 * pace)), false, delta)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		_doors[i].rotation = Vector3(0.0, s * (0.06 + _flare * 1.05), -s * _flare * 0.55) + Vector3(0.0, s * sin(_t * 48.0) * 0.07 * _flare, 0.0)
		_jaws[i].rotation.y = -s * (_jaw * 0.75 - 0.12 + sin(_t * 9.0 + s) * 0.04)
	_eye_mat.emission_energy_multiplier = 0.5 + _glare * 3.4 * (0.82 + 0.18 * signf(sin(_t * 37.0) * sin(_t * 11.0)))
	_lamp.light_energy = maxf(0.0, _glare - 0.3) * 5.0
	if _rack != null:
		_rack.rotation.x = 0.04 + _aim * 0.72 + sin(_t * 55.0) * 0.012 * shake
		for i in 16:
			var on := i < loaded
			_rockets.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(1.0, 1.0, 1.5) if on else Vector3.ONE * 0.001), get_rail(i)))
	head_part.global_position = _head.global_position + Vector3(0.0, -0.1, 0.0)
	tail_part.global_position = _tail.global_position
	_tie(1.0)
	legs.update(delta, core, facing, vel)


func _follow(node: Node3D, at: Vector3, want: Basis, is_head: bool, delta: float) -> void:
	var vel := _head_vel if is_head else _tail_vel
	var pull := 190.0 if is_head else 120.0
	vel += ((at - node.global_position) * pull - vel * (17.0 if is_head else 12.0)) * delta
	var next := node.global_position + vel * delta
	if next.distance_to(at) > 0.75:
		next = at + (next - at).limit_length(0.75)
	if is_head:
		_head_vel = vel
	else:
		_tail_vel = vel
	node.global_transform = Transform3D(node.global_basis.orthonormalized().slerp(want.orthonormalized(), clampf(delta * (11.0 if is_head else 7.0), 0.0, 1.0)), next)


func _tie(hold: float) -> void:
	var a := _spine.global_transform
	var h := _head.global_transform
	var b := _tail.global_transform
	for i in 6:
		var ang := TAU * float(i) / 6.0 + 0.4
		var ring := Vector3(cos(ang) * 0.46, sin(ang) * 0.30 - 0.08, 0.0)
		if hold <= 0.0:
			_ropes.hide_row(i)
			_ropes.hide_row(6 + i)
			continue
		_ropes.lay(i, a * (ring + Vector3(0.0, 0.0, -0.86)), h * (ring * 0.9 + Vector3(0.0, 0.0, 0.55)), 0.085 if i % 2 == 0 else 0.055, 0.05 * float(i % 3), 0.01 + 0.03 * shake, _t)
		_ropes.lay(6 + i, a * (ring + Vector3(0.0, 0.0, 0.88 if not launcher else 1.24)), b * (ring * 0.9 + Vector3(0.0, 0.0, -0.52)), 0.095 if i % 2 == 0 else 0.06, 0.06 * float(i % 3), 0.01 + 0.03 * shake, _t + 3.0)
	for i in 4:
		var s := -1.0 if i % 2 == 0 else 1.0
		var z := -0.5 if i < 2 else 0.6
		if hold <= 0.0:
			_ropes.hide_row(12 + i)
		else:
			_ropes.lay(12 + i, a * Vector3(s * 0.50, 0.66 if not launcher else 0.0, z * 0.6), a * Vector3(s * 0.86, -0.50, z), 0.05, -0.16, 0.01, _t)
	_ropes.push()


func update_dead(delta: float, floor_y: float, sunk: float) -> void:
	_t += delta
	_eye_mat.emission_energy_multiplier = maxf(0.0, _eye_mat.emission_energy_multiplier - delta * 2.5)
	_lamp.light_energy = 0.0
	var parts: Array[Node3D] = [_spine, _head, _tail]
	for i in 3:
		var node := parts[i]
		_fall[i].y -= 30.0 * delta
		var at := node.global_position + _fall[i] * delta
		var ground := floor_y + 0.52
		if at.y < ground:
			at.y = ground
			if _fall[i].y < -4.0:
				KineticAudio.play_world_3d("metal_slam_01", at, -5.0, randf_range(0.8, 1.1), 0.05, 16.0, 90.0, KineticAudio.BUS_WORLD)
				ImpactFx.of(self).dust(at, Vector3.UP, 5, 0.6)
			_fall[i] = Vector3(_fall[i].x * 0.86, absf(_fall[i].y) * 0.22, _fall[i].z * 0.86)
			if _fall[i].y < 1.0:
				_fall[i].y = 0.0
		else:
			node.rotate_object_local(Vector3(0.7, 0.2 * float(i), 0.5 - 0.5 * float(i)).normalized(), delta * 1.9)
		node.global_position = at - Vector3(0.0, sunk, 0.0)
	_flare = lerpf(_flare, 1.0, delta * 3.0)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		_doors[i].rotation = Vector3(0.0, s * _flare * 1.1, -s * _flare * 0.8)
	_tie(1.0 if _spine.global_position.distance_to(_head.global_position) < 3.6 else 0.0)
	legs.update(delta, _spine.global_position, _spine.global_basis.orthonormalized(), Vector3.ZERO)
