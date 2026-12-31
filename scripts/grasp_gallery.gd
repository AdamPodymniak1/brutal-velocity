@tool
class_name GraspGallery
extends GraspPiece


enum Stage { REACHING, DARK, STARE, OPENING, OVER }

const HANDS := 150
const PRINTS := 190
const DARK_SEC := 7.45
const GONE_AT := 2.4
const LOOK_SEC := 0.32
const LOOK_LAST := 4.2
const OPEN_SEC := 1.42
const SLIT := 1.35
const PRINT: Shader = preload("res://shaders/grasp_print.gdshader")
const STEEL: Material = preload("res://materials/bunker_plate.tres")
const RIB: Material = preload("res://materials/bunker_steel.tres")
const TRIM: Material = preload("res://materials/slide_hazard.tres")

@export var hall: Vector3 = Vector3(9.0, 6.0, 58.0)
@export var door: Vector2 = Vector2(7.0, 5.0)
@export var channel: String = "gal"
@export var den: float = 9.0

var _stage: int = Stage.REACHING
var _limbs: GraspArms
var _prints: MultiMeshInstance3D
var _spot: PackedVector3Array = PackedVector3Array()
var _norm: PackedVector3Array = PackedVector3Array()
var _girth: PackedFloat32Array = PackedFloat32Array()
var _aim: PackedVector3Array = PackedVector3Array()
var _shutter: AnimatableBody3D
var _lift: float = 0.0
var _look_t: float = 0.0
var _clock: float = 0.0
var _touch_cd: float = 0.0
var _claps: int = 0
var _switches: Array[BunkerSwitch] = []


func _build() -> void:
	_shutter = AnimatableBody3D.new()
	_shutter.sync_to_physics = false
	_shutter.collision_layer = 1
	_shutter.collision_mask = 0
	_shutter.add_to_group(&"no_wallrun")
	_shutter.add_to_group(&"hollow")
	add_child(_shutter)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(door.x, door.y, 0.7)
	col.shape = box
	_shutter.add_child(col)
	_add_box(Vector3(door.x - 0.04, door.y, 0.5), Vector3.ZERO, STEEL, _shutter)
	for k in 6:
		_add_box(Vector3(door.x - 0.2, 0.2, 0.68), Vector3(0.0, -door.y * 0.5 + door.y * (float(k) + 0.5) / 6.0, 0.0), RIB, _shutter)
	_add_box(Vector3(door.x - 0.02, 0.36, 0.76), Vector3(0.0, -door.y * 0.5 + 0.2, 0.0), TRIM, _shutter)
	_pose_shutter()
	if Engine.is_editor_hint():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in HANDS + PRINTS:
		var z := -rng.randf_range(5.0, hall.z - 7.5)
		var wall := rng.randi() % 5
		if wall < 4:
			var s := -1.0 if wall < 2 else 1.0
			_spot.append(Vector3(s * hall.x * 0.5, 0.35 + pow(rng.randf(), 0.8) * (hall.y - 0.8), z))
			_norm.append(Vector3(-s, 0.0, 0.0))
		else:
			_spot.append(Vector3(rng.randf_range(-0.44, 0.44) * hall.x, hall.y, z))
			_norm.append(Vector3.DOWN)
		_girth.append(rng.randf_range(0.62, 1.15))
		_aim.append(_norm[-1])
	_limbs = GraspArms.new()
	add_child(_limbs)
	_limbs.setup(0, HANDS)
	_limbs.set_clear(0.7)
	_prints = MultiMeshInstance3D.new()
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	batch.mesh = quad
	batch.instance_count = HANDS + PRINTS
	for i in HANDS + PRINTS:
		var n := _norm[i]
		var up := Vector3(0.0, rng.randf_range(-0.5, 0.5), 1.0) if absf(n.x) > 0.5 else Vector3(rng.randf_range(-0.5, 0.5), 0.0, 1.0)
		if i < HANDS:
			up = Vector3(0.0, 1.0, rng.randf_range(-0.6, 0.6)) if absf(n.x) > 0.5 else up
		up = up.normalized()
		batch.set_instance_transform(i, Transform3D(Basis(up.cross(n), up, n).scaled(Vector3.ONE * _girth[i] * 0.95), _spot[i] + n * (0.012 + 0.0004 * float(i % 20))))
		batch.set_instance_custom_data(i, Color(rng.randf(), 0.0, 0.0, 0.0))
	_prints.multimesh = batch
	var mat := ShaderMaterial.new()
	mat.shader = PRINT
	mat.set_shader_parameter(&"sheet", GraspArms.SHEET)
	_prints.material_override = mat
	_prints.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_prints.visible = false
	add_child(_prints)


func _pose_shutter() -> void:
	_shutter.position = Vector3(0.0, door.y * 0.5 + _lift, -hall.z)


func is_revealed() -> bool:
	return _stage == Stage.OVER


func is_calm() -> bool:
	return _stage == Stage.REACHING


func open_now() -> void:
	if _stage == Stage.OVER:
		return
	_stage = Stage.OVER
	_lift = door.y - 0.15
	_pose_shutter()
	_limbs.visible = false
	_prints.visible = true
	for n in get_tree().get_nodes_in_group(&"gallery_lights"):
		(n as Node3D).visible = false


func reset_set_piece() -> void:
	if _stage == Stage.OPENING or _stage == Stage.STARE:
		open_now()
	elif _stage == Stage.DARK:
		_stage = Stage.REACHING
		_limbs.visible = true
		_prints.visible = false


func _move_hands(delta: float) -> void:
	if _limbs.global_position != global_position:
		_limbs.global_transform = global_transform
	var eye := to_local(_player.camera.global_position)
	if eye.z > 34.0 or eye.z < -hall.z - 24.0:
		return
	_touch_cd -= delta
	var touched := false
	for i in HANDS:
		var to := eye - _spot[i]
		var far := to.length()
		if far > 32.0:
			continue
		var close := smoothstep(11.0, 2.4, far)
		var want := (_norm[i] * (1.15 - 0.55 * close) + to / maxf(far, 0.1) * (0.35 + 0.75 * close) + Vector3(sin(_clock * 1.1 + float(i)), sin(_clock * 0.9 + float(i) * 2.0), sin(_clock * 1.3 + float(i) * 3.0)) * 0.10).normalized()
		_aim[i] = _aim[i].lerp(want, minf(1.0, delta * (1.6 + 4.0 * close))).normalized()
		if close > 0.55 and int(_clock * 7.0 + float(i)) % 9 == 0:
			_limbs.pose[i] = [0, 1, 2, 6, 7][(i + int(_clock * 7.0)) % 5]
			touched = touched or close > 0.8
		var size := _girth[i] * (1.0 + 0.22 * close)
		_limbs.place_loose(i, _spot[i] + _aim[i] * size * 0.62, _aim[i], size)
	if touched and _touch_cd <= 0.0:
		_touch_cd = randf_range(0.9, 2.0)
		KineticAudio.play_world_3d("grasp_crack_0%d" % (randi() % 3 + 1), _player.global_position + Vector3(randf_range(-3.0, 3.0), 2.0, randf_range(-3.0, 3.0)), -11.0, 0.9, 0.2, 12.0, 40.0, KineticAudio.BUS_WORLD)


func _is_pressed() -> bool:
	if _switches.is_empty():
		_switches = BunkerSwitch.find(get_tree(), channel)
	return not _switches.is_empty() and _switches[0].is_on()


func _physics_process(delta: float) -> void:
	if not _find_player() or _player.intro_locked:
		return
	_clock += delta
	var chase := GraspChase.of(self)
	match _stage:
		Stage.REACHING:
			_move_hands(delta)
			if _is_pressed():
				_go_dark(chase)
		Stage.DARK:
			_t += delta
			if _t >= GONE_AT and _limbs.visible:
				_limbs.visible = false
				_prints.visible = true
			if _t >= DARK_SEC:
				_wake(chase)
		Stage.STARE:
			_t += delta
			_watch(chase, delta)
		Stage.OPENING:
			_t += delta
			_open_up(chase, delta)
		Stage.OVER:
			if _lift < door.y - 0.15:
				_lift = minf(_lift + delta * 2.2, door.y - 0.15)
				_pose_shutter()


func _go_dark(chase: GraspChase) -> void:
	_stage = Stage.DARK
	_t = 0.0
	var lamp := chase.get_lamp() if chase != null else null
	if lamp != null:
		lamp.put_out()
	for n in get_tree().get_nodes_in_group(&"gallery_lights"):
		(n as Node3D).visible = false
	KineticAudio.play_flat("lamp_click", -2.0, 0.8)
	KineticAudio.play_flat("grasp_applause", 2.0, 1.0)


func _get_den() -> Vector3:
	return Vector3(0.0, hall.y * 0.52, -den)


func _wake(chase: GraspChase) -> void:
	_stage = Stage.STARE
	_t = 0.0
	_look_t = 0.0
	_claps = 0
	if chase == null:
		return
	var lamp := chase.get_lamp()
	if lamp != null:
		lamp.light(true)
	chase.lend(self)
	chase.body.visible = true
	chase.body.quiet = true
	chase.body.still_arms = true
	chase.body.open = 0.0
	chase.body.hunger = 0.0
	chase.body.wide = 0.94
	chase.body.squash = 1.0
	chase.body.ahead = Callable()
	chase.body.place(to_global(_get_den()), -global_basis.z)


func _watch(chase: GraspChase, delta: float) -> void:
	if chase == null:
		open_now()
		return
	var body := chase.body
	body.open = 0.0
	body.hunger = 0.0
	body.center = to_global(_get_den() + Vector3(0.0, sin(_t * 1.4) * 0.07, 0.0))
	if _claps < 2 and _t > [0.95, 2.5][_claps]:
		_claps += 1
		KineticAudio.play_world_3d("grasp_clap", body.center, 5.0, 1.0, 0.0, 30.0, 140.0, KineticAudio.BUS_WORLD)
	var cam := _player.camera
	var to := body.center - cam.global_position
	if (-cam.global_basis.z).dot(to.normalized()) > 0.90 and _t > 0.7:
		_look_t += delta
	if _look_t > LOOK_SEC or _t > LOOK_LAST or to.length() < 15.0:
		_stage = Stage.OPENING
		_t = 0.0
		body.quiet = false
		KineticAudio.play_world_3d("grasp_open", body.center, 6.0, 1.0, 0.0, 34.0, 160.0, KineticAudio.BUS_WORLD)


func _open_up(chase: GraspChase, delta: float) -> void:
	var body := chase.body
	var f := clampf(_t / OPEN_SEC, 0.0, 1.0)
	body.open = pow(f, 2.2) * 1.0 + 0.10 * sin(_t * 40.0) * f * (1.0 - f)
	body.wide = lerpf(0.94, 1.12, f)
	body.center = to_global(_get_den() + Vector3(sin(_t * 31.0) * 0.05 * f, 0.4 * f, 0.0))
	if f > 0.55 and body.still_arms:
		body.still_arms = false
		var lamp := chase.get_lamp()
		if lamp != null:
			lamp.stutter([Vector2(0.0, 0.05), Vector2(0.12, 0.10), Vector2(0.34, 0.04)] as Array[Vector2])
	_player._shake_trauma = maxf(_player._shake_trauma, 0.35 * f)
	if f > 0.72:
		if _lift <= 0.0:
			_sound("struct_screech_02", Vector3(0.0, 2.0, -hall.z), 1.0, 1.1, 24.0)
			_sound("mech_latch_01", Vector3(0.0, 2.0, -hall.z), 4.0, 0.7, 24.0)
		_lift = minf(_lift + delta * 2.6, SLIT)
		_pose_shutter()
	if f >= 1.0:
		_stage = Stage.OVER
		chase.release(self)
