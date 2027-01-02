class_name Blizzard
extends Node3D


const SNOW: Shader = preload("res://shaders/blizzard_snow.gdshader")
const FLAKES := 3400
const SPAN := Vector3(46.0, 26.0, 46.0)
const PERIOD := 9.0
const HOWL_AT := 3.6
const BLOW_AT := 5.4
const BLOW_SEC := 2.7
const SOFT := 0.35
const ROOMS := 32
const SHOVE := 7.4
const LEE := 9.0
const CALM_WIND := 12.0
const STORM_WIND := 22.0
const GUST_WIND := 46.0
const PALE := Color(0.80, 0.87, 0.91)
const ENTRY := 2.9
const LEAVE_SEC := 1.6
const NEAR_BOX := 26.0

var power: float = 0.0
var gust: float = 0.0
var dread: float = 0.0
var way: Vector3 = Vector3(-1.0, 0.0, 0.28).normalized()
var in_lee: bool = false
var clock: float = 0.0
var rooms_from: PackedVector3Array = PackedVector3Array()
var rooms_to: PackedVector3Array = PackedVector3Array()
var push_from: PackedVector3Array = PackedVector3Array()
var push_to: PackedVector3Array = PackedVector3Array()
var push_way: PackedVector3Array = PackedVector3Array()
var push_at: PackedFloat32Array = PackedFloat32Array()
var held: bool = false

var _player: PlayerController
var _snow: GPUParticles3D
var _mat: ShaderMaterial
var _howled: int = -1
var _turn: Vector3 = Vector3(-1.0, 0.0, 0.28).normalized()
var _pick_t: float = 0.0
var _section: int = -1
var _gone_t: float = 0.0


func setup(player: PlayerController) -> void:
	_player = player


func _ready() -> void:
	add_to_group(&"resettable_set_pieces")
	add_to_group(&"blizzards")
	process_physics_priority = 12
	_mat = ShaderMaterial.new()
	_mat.shader = SNOW
	_mat.set_shader_parameter(&"span", SPAN)
	var skin := StandardMaterial3D.new()
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skin.albedo_color = PALE
	skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	var flake := QuadMesh.new()
	flake.size = Vector2.ONE
	flake.material = skin
	_snow = GPUParticles3D.new()
	_snow.amount = FLAKES
	_snow.lifetime = 600.0
	_snow.explosiveness = 1.0
	_snow.local_coords = false
	_snow.process_material = _mat
	_snow.draw_pass_1 = flake
	_snow.visibility_aabb = AABB(Vector3.ONE * -4000.0, Vector3.ONE * 8000.0)
	_snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_snow.fixed_fps = 0
	_snow.interpolate = false
	add_child(_snow)


func reset_set_piece() -> void:
	clock = 0.0
	gust = 0.0
	_howled = -1
	_section = -1
	_gone_t = 0.0


func get_wait() -> float:
	return fposmod(BLOW_AT - fposmod(clock, PERIOD), PERIOD)


static func get_force(at: float) -> float:
	var t := fposmod(at, PERIOD) - BLOW_AT
	return smoothstep(0.0, SOFT, t) * (1.0 - smoothstep(BLOW_SEC, BLOW_SEC + 0.6, t))


func get_lift() -> float:
	var t := fposmod(clock, PERIOD)
	return maxf(gust, smoothstep(HOWL_AT, BLOW_AT, t) * 0.55 * (1.0 if t < BLOW_AT + BLOW_SEC else 0.0)) * minf(power * 1.5, 1.0)


func find_push(at: Vector3) -> int:
	for i in push_from.size():
		if at.x > push_from[i].x and at.y > push_from[i].y and at.z > push_from[i].z and at.x < push_to[i].x and at.y < push_to[i].y and at.z < push_to[i].z:
			return i
	return -1


func get_way_at(at: Vector3) -> Vector3:
	var best := NEAR_BOX
	var out := _turn
	for i in push_from.size():
		var gap := at.distance_to(at.clamp(push_from[i], push_to[i]))
		if gap <= 0.0:
			return push_way[i]
		if gap < best:
			best = gap
			out = push_way[i]
	return out


func _begin(i: int) -> void:
	_section = i
	_gone_t = 0.0
	_howled = -1
	clock = push_at[i] if i < push_at.size() else ENTRY


func _pick_rooms(at: Vector3) -> void:
	var order: Array = []
	for i in rooms_from.size():
		var near := at.clamp(rooms_from[i], rooms_to[i])
		var gap := near.distance_squared_to(at)
		if gap < 1100.0:
			order.append([gap, i])
	order.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var lo := PackedVector3Array()
	var hi := PackedVector3Array()
	for k in mini(order.size(), ROOMS):
		lo.append(rooms_from[order[k][1]])
		hi.append(rooms_to[order[k][1]])
	_mat.set_shader_parameter(&"rooms", lo.size())
	lo.resize(ROOMS)
	hi.resize(ROOMS)
	_mat.set_shader_parameter(&"room_lo", lo)
	_mat.set_shader_parameter(&"room_hi", hi)


func _process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	_snow.visible = power > 0.01
	_snow.speed_scale = 1.0 if not _player.console_open else 0.0
	var eye := _player.camera.global_position
	_pick_t -= delta
	if _pick_t <= 0.0:
		_pick_t = 0.22
		_pick_rooms(eye)
	var i := find_push(_player.global_position)
	_turn = _turn.lerp(push_way[i] if i >= 0 else way, clampf(delta * 1.6, 0.0, 1.0)).normalized()
	var pace := lerpf(lerpf(CALM_WIND, STORM_WIND, power), GUST_WIND, gust)
	_mat.set_shader_parameter(&"hub", eye + _player.velocity * 0.12)
	_mat.set_shader_parameter(&"wind", _turn * pace + Vector3(0.0, -2.8 - pace * 0.10, 0.0))
	_mat.set_shader_parameter(&"carry", _player.velocity * 0.8)
	_mat.set_shader_parameter(&"thick", clampf(0.10 + power * 0.72 + gust * 0.5, 0.0, 1.0))


func _physics_process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player) or _player.console_open or power < 0.3:
		gust = 0.0
		return
	if not held:
		var now := find_push(_player.global_position)
		if now >= 0 and now != _section and not _player.is_dead:
			_begin(now)
		_gone_t = 0.0 if now >= 0 else _gone_t + delta
		if _section < 0 or _gone_t > LEAVE_SEC and gust <= 0.01:
			_section = -1
			clock = 0.0
			gust = move_toward(gust, 0.0, delta / SOFT)
			return
	clock += delta
	gust = move_toward(gust, get_force(clock), delta / SOFT)
	var beat := int(clock / PERIOD)
	if _howled != beat and fposmod(clock, PERIOD) >= HOWL_AT:
		_howled = beat
		KineticAudio.play_flat("gust_0%d" % (1 + beat % 2), -15.0 - 9.0 * dread, 1.0)
	_blow(delta)


func is_indoors(at: Vector3) -> bool:
	for i in rooms_from.size():
		if at.x > rooms_from[i].x and at.y > rooms_from[i].y and at.z > rooms_from[i].z and at.x < rooms_to[i].x and at.y < rooms_to[i].y and at.z < rooms_to[i].z:
			return true
	return false


func _blow(delta: float) -> void:
	in_lee = false
	if _player.is_dead:
		return
	var i := find_push(_player.global_position)
	if i < 0:
		return
	var body := _player.global_position + Vector3(0.0, 1.0, 0.0)
	if is_indoors(body):
		in_lee = true
		return
	var q := PhysicsRayQueryParameters3D.create(body, body - push_way[i] * LEE, 1)
	q.collide_with_areas = false
	in_lee = not get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	if gust <= 0.0 or in_lee or _player.grip.on or _player._active_rail != null or _player._ridden_rocket != null or _player.grapple_mode != PlayerController.GrappleMode.NONE:
		return
	_player.move_and_collide(push_way[i] * SHOVE * gust * delta)
	_player._shake_trauma = maxf(_player._shake_trauma, 0.16 * gust)
