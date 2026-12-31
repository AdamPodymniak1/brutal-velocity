@tool
class_name ClockArm
extends Node3D


const STEEL: Material = preload("res://materials/bunker_steel.tres")
const TRIM: Material = preload("res://materials/slide_hazard.tres")
const FLOOR: Material = preload("res://materials/bunker_planks.tres")
const NEAR := 80.0
const THICK := 0.7

@export var reach: float = 18.0
@export var tail: float = 6.0
@export var wide: float = 4.0
@export var hub: float = 3.6
@export var turn: float = 1.0
@export var swing_sec: float = 4.6
@export var rest_sec: float = 1.6
@export var shift_sec: float = 0.0
@export var post: float = 8.0
@export var wake_far: float = 0.0

var _player: PlayerController
var _body: AnimatableBody3D
var _tick: AudioStreamPlayer3D
var _angle: float = 0.0
var _clock: float = 0.0
var _was_still: bool = true
var _woken: bool = false


func _ready() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_body = AnimatableBody3D.new()
	_body.sync_to_physics = false
	_body.collision_layer = 1
	_body.collision_mask = 0
	_body.add_to_group(&"no_wallrun")
	add_child(_body)
	var whole := reach + tail
	var mid := Vector3(0.0, -THICK * 0.5, -(reach - tail) * 0.5)
	_add_shape(Vector3(wide, THICK, whole), mid)
	_add_box(Vector3(wide, THICK - 0.1, whole), mid, FLOOR)
	for s: float in [-1.0, 1.0]:
		_add_box(Vector3(0.3, THICK + 0.16, whole - 0.03), mid + Vector3(s * (wide * 0.5 - 0.1), 0.0, 0.0), STEEL)
	for z: float in [-reach + 0.2, tail - 0.2]:
		_add_box(Vector3(wide + 0.14, THICK + 0.04, 0.44), Vector3(0.0, -THICK * 0.5, z), TRIM)
	var n := int(whole / 3.4)
	for i in n:
		_add_box(Vector3(wide, 0.26, 0.26), Vector3(0.0, -THICK - 0.1, tail - whole * (float(i) + 0.5) / float(n)), STEEL)
	var disc := CylinderShape3D.new()
	disc.radius = hub
	disc.height = THICK
	var col := CollisionShape3D.new()
	col.shape = disc
	col.position.y = -THICK * 0.5 - 0.01
	_body.add_child(col)
	_add_round(hub, hub, THICK - 0.05, Vector3(0.0, -THICK * 0.5, 0.0), STEEL)
	_add_round(hub * 0.42, hub * 0.42, post, Vector3(0.0, -THICK - post * 0.5, 0.0), STEEL)
	for s: float in [-1.0, 1.0]:
		var bulb := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.26, 0.2, 0.26)
		bulb.mesh = bm
		var glow := StandardMaterial3D.new()
		glow.emission_enabled = true
		glow.emission = Color(1.0, 0.62, 0.30)
		glow.emission_energy_multiplier = 2.4
		bulb.material_override = glow
		bulb.position = Vector3(s * (wide * 0.5 - 0.12), 0.12, -reach + 0.4)
		_body.add_child(bulb)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.66, 0.36)
	lamp.omni_range = 11.0
	lamp.light_energy = 1.1
	lamp.position = Vector3(0.0, 1.2, -reach + 1.4)
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 60.0
	lamp.distance_fade_length = 20.0
	_body.add_child(lamp)
	_clock = fposmod(-shift_sec, (swing_sec + rest_sec) * 2.0)
	_angle = get_angle()
	_pose()
	if Engine.is_editor_hint():
		return
	add_to_group(&"clock_arms")
	add_to_group(&"resettable_set_pieces")
	_tick = AudioStreamPlayer3D.new()
	_tick.stream = load("res://assets/audio/world/cable_tension_loop.ogg")
	_tick.bus = KineticAudio.BUS_WORLD
	_tick.unit_size = 7.0
	_tick.max_distance = 60.0
	_tick.volume_db = -20.0
	_tick.pitch_scale = 0.7
	add_child(_tick)


func reset_set_piece() -> void:
	if wake_far <= 0.0:
		return
	_woken = false
	_clock = fposmod(-shift_sec, (swing_sec + rest_sec) * 2.0)
	_angle = get_angle()
	_pose()


func _add_shape(size: Vector3, at: Vector3) -> void:
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	col.position = at
	_body.add_child(col)


func _add_box(size: Vector3, at: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = MovingPaint.of(mat)
	mi.position = at
	_body.add_child(mi)


func _add_round(top: float, low: float, tall: float, at: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = top
	cyl.bottom_radius = low
	cyl.height = tall
	cyl.radial_segments = 20
	cyl.rings = 0
	mi.mesh = cyl
	mi.material_override = MovingPaint.of(mat)
	mi.position = at
	_body.add_child(mi)


func _pose() -> void:
	_body.rotation.y = _angle


func get_angle(ahead: float = 0.0) -> float:
	var whole := swing_sec + rest_sec
	var t := _clock + ahead
	var n := floorf(t / whole)
	var k := clampf((t - n * whole - rest_sec) / swing_sec, 0.0, 1.0)
	k = lerpf(k, smoothstep(0.0, 1.0, k), 0.7)
	return wrapf(turn * PI * (n + k), -PI, PI)


func is_still(ahead: float = 0.0) -> bool:
	return fposmod(_clock + ahead, swing_sec + rest_sec) < rest_sec


func _is_aboard(at: Vector3) -> bool:
	if _player.is_dead or not _player.is_on_floor() or at.y < -0.35 or at.y > 0.35:
		return false
	var on := at.rotated(Vector3.UP, -_angle)
	return Vector2(at.x, at.z).length() < hub + 0.2 or absf(on.x) < wide * 0.5 + 0.3 and on.z > -reach - 0.3 and on.z < tail + 0.3


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
		return
	if _player.console_open:
		return
	var at := to_local(_player.global_position)
	var close := at.length() < NEAR
	if close != _tick.playing:
		_tick.playing = close
	var was := _angle
	var ride := close and _is_aboard(at)
	if wake_far > 0.0 and not _woken:
		_woken = at.z < wake_far and at.z > -reach and absf(at.x) < 6.0 and absf(at.y) < 12.0
		return
	_clock = fposmod(_clock + delta, (swing_sec + rest_sec) * 2.0)
	if not close:
		return
	_angle = get_angle()
	var step := angle_difference(was, _angle)
	if is_still() != _was_still:
		_was_still = is_still()
		KineticAudio.play_world_3d("mech_latch_01" if _was_still else "mech_latch_02", global_position, -5.0 if _was_still else -9.0, 0.42 if _was_still else 0.6, 0.02, 14.0, 70.0, KineticAudio.BUS_WORLD)
	_pose()
	if not ride:
		return
	var to := at.rotated(Vector3.UP, step) - at
	_player.move_and_collide(global_basis * Vector3(to.x, 0.0, to.z))
