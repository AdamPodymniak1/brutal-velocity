class_name WaterDiver
extends Node


const GROUP := &"deep_waters"
const LABEL := "THE WATER"
const AIR_SEC := 6.5
const GASP_AFTER := 1.1
const WADE := Vector2(0.45, 1.35)
const WADE_PACE := Vector2(24.0, 8.8)
const SWIM_FROM := 1.25
const SWIM_DOWN := -6.5
const SINK := -1.3
const SWIM_PULL := 34.0
const SPRAY_TONE := Color(0.50, 0.53, 0.45)
const STRIDE := 2.5
const QUIET := -60.0
const UNDER_DB := -11.0

var breath: float = 0.0
var sunk: bool = false

var _player: PlayerController
var _lens: WaterLens
var _under: AudioStreamPlayer
var _wake: GPUParticles3D
var _burst: GPUParticles3D
var _beat_t: float = 0.0
var _was_deep: float = -1.0
var _walked: float = 0.0
var _splash_cd: float = 0.0
var _muffled: bool = false

static var _only: WaterDiver = null


static func of(tree: SceneTree) -> WaterDiver:
	if is_instance_valid(_only) and not _only.is_queued_for_deletion():
		return _only
	_only = WaterDiver.new()
	_only.name = "WaterDiver"
	(tree.current_scene if tree.current_scene != null else tree.root).add_child.call_deferred(_only)
	return _only


static func surface_at(tree: SceneTree, at: Vector3) -> float:
	var best := -INF
	for body in tree.get_nodes_in_group(GROUP):
		best = maxf(best, body.get_surface(at))
	return best


static func make_spray(count: int, life: float, push: float, wide: float, from: Vector3) -> GPUParticles3D:
	var run := ParticleProcessMaterial.new()
	run.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	run.emission_box_extents = from
	run.direction = Vector3.UP
	run.spread = wide
	run.initial_velocity_min = push * 0.35
	run.initial_velocity_max = push
	run.gravity = Vector3(0.0, -14.0, 0.0)
	run.scale_min = 0.4
	run.scale_max = 1.5
	var look := StandardMaterial3D.new()
	look.albedo_color = SPRAY_TONE
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.billboard_keep_scale = true
	look.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	look.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var quad := QuadMesh.new()
	quad.size = Vector2(0.055, 0.055)
	quad.material = look
	var spray := GPUParticles3D.new()
	spray.amount = count
	spray.lifetime = life
	spray.local_coords = false
	spray.process_material = run
	spray.draw_pass_1 = quad
	spray.emitting = false
	spray.visibility_aabb = AABB(Vector3(-6.0, -4.0, -6.0), Vector3(12.0, 9.0, 12.0))
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return spray


func _ready() -> void:
	process_physics_priority = 10
	add_to_group(&"resettable_set_pieces")
	_wake = make_spray(70, 0.55, 4.4, 55.0, Vector3(0.45, 0.05, 0.45))
	add_child(_wake)
	_burst = make_spray(150, 0.85, 6.6, 50.0, Vector3(0.5, 0.05, 0.5))
	_burst.one_shot = true
	_burst.explosiveness = 0.94
	add_child(_burst)
	_under = AudioStreamPlayer.new()
	_under.stream = KineticAudio.get_loop("res://assets/audio/bunker/under_loop.wav")
	_under.bus = KineticAudio.BUS_AMBIENCE
	_under.volume_db = QUIET
	add_child(_under)
	_lens = WaterLens.new()
	add_child(_lens)


func _exit_tree() -> void:
	if _only == self:
		_only = null
	KineticAudio.set_water_muffle(0.0)


func reset_set_piece() -> void:
	breath = 0.0
	sunk = false
	_was_deep = -1.0
	_beat_t = 0.0
	_wake.emitting = false
	_under.stop()
	_under.volume_db = QUIET
	_lens.clear()
	_muffle(false)


func soak(much: float) -> void:
	_lens.soak(much)


func _muffle(on: bool) -> void:
	if on == _muffled:
		return
	_muffled = on
	KineticAudio.set_water_muffle(1.0 if on else 0.0)


func _get_surface(at: Vector3) -> float:
	return surface_at(get_tree(), at)


func _is_wet(at: Vector3) -> bool:
	for body in get_tree().get_nodes_in_group(GROUP):
		if body.has_method(&"is_wet") and body.is_wet(at):
			return true
	return false


func _physics_process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
		return
	if _player.console_open:
		return
	if _player.is_dead:
		_wake.emitting = false
		return
	var at := _player.global_position
	var surface := _get_surface(at)
	_wade(at, surface, delta)
	_swim(surface - at.y, delta)
	_dive(delta)


func _wade(at: Vector3, surface: float, delta: float) -> void:
	var depth := surface - at.y if surface > -INF else -9.0
	var flat := Vector2(_player.velocity.x, _player.velocity.z)
	var speed := flat.length()
	var limit := lerpf(WADE_PACE.x, WADE_PACE.y, clampf(inverse_lerp(WADE.x, WADE.y, depth), 0.0, 1.0))
	if depth > WADE.x and speed > limit:
		flat = flat.normalized() * move_toward(speed, limit, 46.0 * delta)
		_player.velocity.x = flat.x
		_player.velocity.z = flat.y
	_splash_cd -= delta
	var foot := Vector3(at.x, maxf(at.y, minf(surface, at.y + 3.0)) + 0.04, at.z)
	if _was_deep < 0.0 and depth >= 0.0 and _splash_cd <= 0.0 and (speed > 6.0 or _player.velocity.y < -4.0):
		_splash_cd = 0.6
		_burst.global_position = foot + Vector3(flat.x, 0.0, flat.y) * 0.05
		_burst.restart()
		_burst.emitting = true
		_lens.soak(0.55)
		KineticAudio.play_world_3d("splash_big", at, -12.0, 1.0, 0.08, 9.0, 60.0, KineticAudio.BUS_WORLD)
	_was_deep = depth
	var wet := depth > -0.02 and depth < 1.5
	if not wet and depth <= -0.02 and _player.is_on_floor():
		wet = _is_wet(at)
	var stir := wet and speed > 3.0
	if _wake.emitting != stir:
		_wake.emitting = stir
	_wake.global_position = foot + Vector3(flat.x, 0.0, flat.y) * 0.03
	if not stir:
		return
	_walked += speed * delta
	if _walked > STRIDE:
		_walked = 0.0
		KineticAudio.play_world_3d("splash_step_0%d" % randi_range(1, 3), at, -17.0, 1.0, 0.12, 8.0, 40.0, KineticAudio.BUS_WORLD)


func _swim(depth: float, delta: float) -> void:
	if depth < SWIM_FROM or _player.is_on_floor():
		return
	var want := SWIM_DOWN if Input.is_action_pressed(&"slide") else SINK
	var rise := _player.velocity.y + _player.gravity * delta
	_player.velocity.y = move_toward(rise, want, SWIM_PULL * (2.4 if rise < want - 5.0 else 1.0) * delta)


func _dive(delta: float) -> void:
	var camera := _player.camera
	var surface := _get_surface(camera.global_position)
	var under := camera.global_position.y < surface
	breath = breath + delta if under else maxf(0.0, breath - delta * 1.8)
	if sunk and not under and breath > GASP_AFTER:
		KineticAudio.play_flat("lung_gasp", -8.0)
		KineticAudio.play_flat("splash_out", -14.0)
	sunk = under
	var choke := clampf(inverse_lerp(0.22, 1.0, breath / AIR_SEC), 0.0, 1.0)
	_muffle(under)
	if under and not _under.playing:
		_under.play()
	_under.volume_db = move_toward(_under.volume_db, UNDER_DB if under else QUIET, delta * (240.0 if under else 160.0))
	if _under.playing and _under.volume_db <= QUIET + 1.0 and not under:
		_under.stop()
	if choke > 0.0:
		_beat_t -= delta
		if _beat_t <= 0.0:
			_beat_t = lerpf(0.95, 0.40, choke)
			_lens.thump()
			KineticAudio.play_flat("lung_beat", lerpf(-10.0, -1.0, choke))
	else:
		_beat_t = 0.0
	_lens.show_depth(camera, surface if surface > -INF else -9000.0, surface > -INF, choke, delta)
	if breath > AIR_SEC:
		_player._shake_trauma = 1.0
		_player.take_damage(400.0, _player.global_position, 0.0, LABEL)
