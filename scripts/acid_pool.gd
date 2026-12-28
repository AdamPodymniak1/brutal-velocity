@tool
class_name AcidPool
extends Area3D

const SURFACE_SHADER := preload("res://shaders/acid_pool.gdshader")
const MIST := Color(0.62, 0.62, 0.36, 0.17)
const DROPS := Color(0.44, 0.44, 0.13)
const MIST_RANGE := 42.0
const CLEAR_HEIGHT := 9.0
const HOP_TIME := 0.45
const RISE_TIME := 0.44
const LEDGE_HEIGHT := 8.8

@export var pool_size := Vector2(56.0, 38.0):
	set(v):
		pool_size = v
		if is_inside_tree():
			_build()
@export var damage := 18.0
@export var leap_speed := 26.0
@export var leap_drift := 9.0

var _swimmer: PlayerController
var _player: PlayerController
var _sunk := {}
var _tick := 0
var _mist_wait := 0.0
var _free_left := 0.0
var _hold_left := 0.0
var _hold_vel := Vector3.ZERO
var _after_hold := Vector3.ZERO


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	_build()
	if Engine.is_editor_hint():
		set_physics_process(false)
		return
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _build() -> void:
	for c in get_children(true):
		c.free()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(pool_size.x, 2.4, pool_size.y)
	shape.shape = box
	shape.position.y = -1.1
	add_child(shape, false, Node.INTERNAL_MODE_BACK)
	var plane := PlaneMesh.new()
	plane.size = pool_size
	var mat := ShaderMaterial.new()
	mat.shader = SURFACE_SHADER
	mat.set_shader_parameter(&"half_x", pool_size.x * 0.5)
	mat.set_shader_parameter(&"half_z", pool_size.y * 0.5)
	var surface := MeshInstance3D.new()
	surface.mesh = plane
	surface.material_override = mat
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(surface, false, Node.INTERNAL_MODE_BACK)


func _on_body_entered(body: Node3D) -> void:
	if body is PlayerController:
		_swimmer = body
		_player = body
		_burn()


func _on_body_exited(body: Node3D) -> void:
	if body == _swimmer:
		_swimmer = null


func _burn() -> void:
	if _swimmer.is_dead or _swimmer.noclip_mode:
		return
	var at := _swimmer.global_position
	_splash(at, 1.0)
	var rescued := _free_left > 0.0
	if not rescued:
		_swimmer.take_damage(damage, at + Vector3.DOWN, 0.0, "ACID")
	_free_left = 0.0
	if _swimmer.is_dead:
		return
	var out := Vector3.ZERO if rescued else _way_to_open_air(at)
	if out.length() > 0.5:
		_swimmer.leap_up(12.5 * HOP_TIME, 0.0)
		_free_left = 1.4
		_hold(out / HOP_TIME, HOP_TIME, Vector3.ZERO)
		return
	_swimmer.leap_up(leap_speed, leap_drift)
	var flat := Vector3(_swimmer.velocity.x, 0.0, _swimmer.velocity.z)
	if rescued:
		flat = -_swimmer.global_basis.z * leap_drift
	if rescued or _is_ledge_ahead(at, flat):
		_hold(Vector3.ZERO, RISE_TIME, flat.limit_length(leap_drift))


func _hold(flat: Vector3, time: float, after: Vector3) -> void:
	_hold_vel = flat
	_hold_left = time
	_after_hold = after
	_steer(flat)


func _steer(flat: Vector3) -> void:
	if _player != null and is_instance_valid(_player):
		_player.velocity.x = flat.x
		_player.velocity.z = flat.z


func _is_ledge_ahead(at: Vector3, flat: Vector3) -> bool:
	var start := Vector3(at.x, global_position.y, at.z)
	var reach := maxf(3.0, flat.length() * RISE_TIME)
	var gone := 1.0
	while gone <= reach:
		if not _is_open_above(start + flat.normalized() * gone, LEDGE_HEIGHT, 1.0):
			return true
		gone += 1.0
	return false


func _way_to_open_air(at: Vector3) -> Vector3:
	var start := Vector3(at.x, global_position.y, at.z)
	if _is_open_above(start):
		return Vector3.ZERO
	var half := pool_size * 0.5 - Vector2.ONE * 1.2
	for ring in range(1, 9):
		for k in 16:
			var step := Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 16.0) * ring * 1.6
			var spot := start + step
			var off := spot - global_position
			if absf(off.x) < half.x and absf(off.z) < half.y and _is_open_above(spot, CLEAR_HEIGHT, 3.2):
				return step
	return Vector3.ZERO


func _is_open_above(spot: Vector3, height := CLEAR_HEIGHT, width := 2.2) -> bool:
	var room := BoxShape3D.new()
	room.size = Vector3(width, height, width)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = room
	query.transform.origin = spot + Vector3.UP * (height * 0.5 + 0.4)
	query.collision_mask = 1
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _splash(at: Vector3, power: float) -> void:
	var fx := ImpactFx.of(self)
	var spot := Vector3(at.x, global_position.y + 0.1, at.z)
	fx.splash_up(spot, DROPS, power)
	for i in roundi(5.0 * power):
		fx.puff(spot + Vector3(randf_range(-1.2, 1.2), 0.3, randf_range(-1.2, 1.2)), Vector3(0.0, randf_range(1.0, 3.0), 0.0), randf_range(1.6, 3.2), randf_range(0.8, 1.6), Color(MIST.r, MIST.g, MIST.b, 0.45))
	KineticAudio.play_world_3d("acid_burn_01", spot, 2.0 * power, randf_range(0.92, 1.08), 0.05, 18.0, 120.0, KineticAudio.BUS_WORLD)


func _physics_process(delta: float) -> void:
	_free_left = maxf(0.0, _free_left - delta)
	if _hold_left > 0.0:
		_hold_left -= delta
		_steer(_hold_vel if _hold_left > 0.0 else _after_hold)
	elif _swimmer != null and _swimmer.velocity.y < 1.0:
		_burn()
	_tick += 1
	if _tick % 8 == 0:
		_sink_enemies()
	_mist_wait -= delta
	if _mist_wait <= 0.0:
		_mist_wait = randf_range(0.10, 0.22)
		_breathe()


func _sink_enemies() -> void:
	for n in get_tree().get_nodes_in_group(&"kinetic_enemies"):
		var e := n as KineticEnemy
		if e == null or not e.is_spawned:
			continue
		var off := e.global_position - global_position
		var id := e.get_instance_id()
		if absf(off.x) > pool_size.x * 0.5 or absf(off.z) > pool_size.y * 0.5 or off.y > 0.5 or off.y < -4.0:
			_sunk.erase(id)
			continue
		if _sunk.has(id):
			continue
		_sunk[id] = true
		_splash(e.global_position, 1.2)
		if e.is_alive:
			e.drown()


func _breathe() -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
		return
	var near := _player.global_position
	var half := pool_size * 0.5
	var off := near - global_position
	if absf(off.x) > half.x + MIST_RANGE or absf(off.z) > half.y + MIST_RANGE or absf(off.y) > MIST_RANGE:
		return
	var spot := global_position + Vector3(
		clampf(off.x + randf_range(-24.0, 24.0), -half.x + 1.5, half.x - 1.5),
		1.5,
		clampf(off.z + randf_range(-24.0, 24.0), -half.y + 1.5, half.y - 1.5)
	)
	ImpactFx.of(self).puff(spot, Vector3(randf_range(-0.4, 0.4), 0.7, randf_range(-0.4, 0.4)), randf_range(3.0, 5.5), randf_range(2.4, 4.0), MIST, 0.25)
