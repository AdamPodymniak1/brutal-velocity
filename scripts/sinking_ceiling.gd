@tool
class_name SinkingCeiling
extends Node3D


const PLATE: Material = preload("res://materials/bunker_plate.tres")
const STEEL: Material = preload("res://materials/bunker_steel.tres")
const TRIM: Material = preload("res://materials/slide_hazard.tres")
const LABEL := "THE CEILING"
const THICK := 2.4
const HOLD_SEC := 1.6
const LIFT_PACE := 3.0
const CRUSH := 0.80
const SCRAPE_SEC := 1.4

@export var size: Vector2 = Vector2(7.0, 60.0)
@export var high: float = 5.0
@export var low: float = 0.4
@export var sec: float = 6.0
@export var lead: float = 3.0
@export var wake: Vector3 = Vector3(8.0, 8.0, 5.0)
@export var skin: Material
@export var beams: PackedVector2Array = PackedVector2Array()

var _player: PlayerController
var _body: AnimatableBody3D
var _bulb: StandardMaterial3D
var _lamps: Array[OmniLight3D] = []
var _grind: AudioStreamPlayer3D
var _run_t: float = -1.0
var _rest_t: float = 0.0
var _y: float = 0.0
var _groan_t: float = 0.0
var _down: bool = false


func _ready() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_lamps.clear()
	_body = AnimatableBody3D.new()
	_body.sync_to_physics = false
	_body.collision_layer = 1
	_body.collision_mask = 0
	_body.add_to_group(&"no_wallrun")
	add_child(_body)
	_add_solid(Vector3(size.x, THICK, size.y), Vector3(0.0, THICK * 0.5, 0.0), skin if skin != null else PLATE)
	var ribs := maxi(2, int(size.y / 4.0))
	for i in ribs + 1:
		_add_box(Vector3(size.x - 0.02, 0.16, 0.34), Vector3(0.0, -0.05, lerpf(-size.y * 0.5 + 0.2, size.y * 0.5 - 0.2, float(i) / float(ribs))), STEEL)
	for s: float in [-1.0, 1.0]:
		_add_box(Vector3(0.3, 0.12, size.y - 0.2), Vector3(s * (size.x * 0.5 - 0.4), -0.03, 0.0), TRIM)
		_add_box(Vector3(size.x - 0.02, 0.7, 0.1), Vector3(0.0, 0.35, s * (size.y * 0.5 + 0.02)), TRIM)
	for beam in beams:
		_add_solid(Vector3(size.x - 0.04, beam.y, 0.8), Vector3(0.0, -beam.y * 0.5, size.y * 0.5 - beam.x), STEEL)
		_add_box(Vector3(size.x - 0.02, 0.3, 0.86), Vector3(0.0, -beam.y + 0.14, size.y * 0.5 - beam.x), TRIM)
	_bulb = StandardMaterial3D.new()
	_bulb.emission_enabled = true
	_bulb.albedo_color = Color(0.3, 0.06, 0.04)
	_bulb.emission = Color(1.0, 0.20, 0.10)
	_bulb.emission_energy_multiplier = 0.2
	var n := maxi(2, int(size.y / 16.0))
	for i in n:
		var at := Vector3(0.0, -0.13, size.y * 0.5 - size.y * (float(i) + 0.5) / float(n))
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.7, 0.12, 0.3)
		mi.mesh = bm
		mi.material_override = _bulb
		mi.position = at
		_body.add_child(mi)
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(1.0, 0.26, 0.14)
		lamp.omni_range = 12.0
		lamp.light_energy = 0.35
		lamp.position = at - Vector3(0.0, 0.3, 0.0)
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 50.0
		lamp.distance_fade_length = 15.0
		_body.add_child(lamp)
		_lamps.append(lamp)
	_y = high
	_pose()
	if Engine.is_editor_hint():
		return
	add_to_group(&"resettable_set_pieces")
	add_to_group(&"sinking_ceilings")
	_grind = AudioStreamPlayer3D.new()
	_grind.stream = load("res://assets/audio/world/cable_tension_loop.ogg")
	_grind.bus = KineticAudio.BUS_WORLD
	_grind.unit_size = 9.0
	_grind.max_distance = 70.0
	_grind.volume_db = -13.0
	_grind.pitch_scale = 0.62
	add_child(_grind)


func _add_box(box: Vector3, at: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = box
	mi.mesh = bm
	mi.material_override = MovingPaint.of(mat)
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.add_child(mi)


func _add_solid(box: Vector3, at: Vector3, mat: Material) -> void:
	_add_box(box, at, mat)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box
	col.shape = shape
	col.position = at
	_body.add_child(col)


func _pose() -> void:
	_body.position.y = _y


func reset_set_piece() -> void:
	_run_t = -1.0
	_rest_t = 0.0
	_y = high
	_down = false
	if _grind != null:
		_grind.stop()
	_pose()


func get_height() -> float:
	return _y


func _is_under(at: Vector3) -> bool:
	return absf(at.x) < size.x * 0.5 and absf(at.z) < size.y * 0.5 + 0.3 and at.y > -1.5 and at.y < high


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
		return
	if _player.console_open:
		return
	var at := to_local(_player.global_position)
	if _run_t < 0.0:
		if _y < high:
			_y = minf(high, _y + LIFT_PACE * delta)
			_pose()
		var gate := Vector3(at.x, at.y - 2.0, at.z - size.y * 0.5 - lead).abs()
		if not _player.is_dead and gate.x < wake.x * 0.5 and gate.y < wake.y * 0.5 and gate.z < wake.z * 0.5:
			_run_t = 0.0
			_down = false
			_grind.play()
			_groan_t = 0.0
			KineticAudio.play_world_3d("blast_door_unlatch", _player.global_position + Vector3(0.0, 3.0, 0.0), 0.0, 0.55, 0.0, 24.0, 120.0, KineticAudio.BUS_WORLD)
			_player._shake_trauma = maxf(_player._shake_trauma, 0.45)
		return
	_run_t += delta
	_grind.position = Vector3(0.0, 0.0, clampf(at.z, -size.y * 0.5, size.y * 0.5))
	var beat := 0.4 + 0.6 * absf(sin(_run_t * 4.6))
	_bulb.emission_energy_multiplier = 3.2 * beat
	for lamp in _lamps:
		lamp.light_energy = 1.5 * beat
	if not _down:
		_y = maxf(low, high - (high - low) * _run_t / sec)
		_pose()
		_groan_t -= delta
		if _groan_t <= 0.0:
			_groan_t = SCRAPE_SEC
			KineticAudio.play_world_3d("metal_moan_0%d" % randi_range(1, 2), _player.global_position + Vector3(0.0, 2.0, -4.0), -8.0, 1.05, 0.06, 16.0, 80.0, KineticAudio.BUS_WORLD)
			_player._shake_trauma = maxf(_player._shake_trauma, 0.16)
		if _y <= low:
			_down = true
			_grind.stop()
			KineticAudio.play_world_3d("press_slam", global_position + global_basis * Vector3(0.0, 0.0, clampf(at.z, -size.y * 0.5, size.y * 0.5)), 2.0, 0.7, 0.0, 24.0, 130.0, KineticAudio.BUS_WORLD)
			_player._shake_trauma = maxf(_player._shake_trauma, 0.5)
	else:
		_rest_t += delta
	if not _player.is_dead and _is_under(at) and _y - at.y < CRUSH:
		_player.take_damage(400.0, _player.global_position + Vector3.UP, 0.0, LABEL)
	if _down and _rest_t > HOLD_SEC:
		_run_t = -1.0
		_rest_t = 0.0
		_bulb.emission_energy_multiplier = 0.2
		for lamp in _lamps:
			lamp.light_energy = 0.35
