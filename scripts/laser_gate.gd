@tool
class_name LaserGate
extends BunkerRig


const STEEL: Material = preload("res://materials/bunker_steel.tres")
const TRIM: Material = preload("res://materials/slide_hazard.tres")
const LABEL := "THE LASER"
const WARN_SEC := 0.40
const TOUCH := 0.36

@export var span: Vector3 = Vector3(6.0, 0.0, 0.0)
@export var travel: Vector3 = Vector3.ZERO
@export var period: float = 2.4
@export var phase: float = 0.25
@export var on_sec: float = 0.0
@export var off_sec: float = 0.0
@export var hurt: float = 400.0
@export var glows: bool = true

static var _core_mat: StandardMaterial3D
static var _haze_mat: StandardMaterial3D

var _rig: Node3D
var _core: MeshInstance3D
var _haze: MeshInstance3D
var _glow: OmniLight3D
var _hurt_cd: float = 0.0
var _loop: AudioStreamPlayer3D


static func _make_paint() -> void:
	if _core_mat != null:
		return
	_core_mat = StandardMaterial3D.new()
	_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_core_mat.albedo_color = Color(1.0, 0.42, 0.20)
	_haze_mat = StandardMaterial3D.new()
	_haze_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_haze_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_haze_mat.albedo_color = Color(0.82, 0.18, 0.08, 0.20)


func _build() -> void:
	_make_paint()
	_rig = Node3D.new()
	add_child(_rig)
	var way := span.normalized()
	var steel := MovingPaint.of(STEEL)
	for s: float in [-1.0, 1.0]:
		var at := span * 0.5 * s
		var box := Vector3(0.42, 0.42, 0.42) - way.abs() * 0.14
		_add_box(box, steel, at - way * s * 0.14, _rig)
		_add_box(Vector3.ONE * 0.2, TRIM, at - way * s * 0.32, _rig)
		if travel.length() > 0.1:
			_add_box(Vector3.ONE * 0.13 + travel.abs() + travel.abs().normalized() * 0.5, STEEL, at - way * s * 0.03)
	var side := Vector3.ONE - way.abs()
	_core = _add_box(span.abs() + side * 0.055, _core_mat, Vector3.ZERO, _rig)
	_haze = _add_box(span.abs() + side * 0.17, _haze_mat, Vector3.ZERO, _rig)
	for m: MeshInstance3D in [_core, _haze]:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not glows or Engine.is_editor_hint():
		return
	_glow = OmniLight3D.new()
	_glow.light_color = Color(1.0, 0.36, 0.16)
	_glow.omni_range = 6.5
	_glow.light_energy = 0.7
	_glow.distance_fade_enabled = true
	_glow.distance_fade_begin = 45.0
	_glow.distance_fade_length = 15.0
	_rig.add_child(_glow)
	_loop = AudioStreamPlayer3D.new()
	_loop.stream = KineticAudio.get_loop("res://assets/audio/bunker/laser_loop.wav")
	_loop.bus = KineticAudio.BUS_WORLD
	_loop.unit_size = 4.0
	_loop.max_distance = 26.0
	_loop.volume_db = -9.0
	_rig.add_child(_loop)
	_loop.play(randf() * 2.0)


func get_offset(t: float) -> Vector3:
	return travel * 0.5 * sin(TAU * (t / period + phase))


func is_on(t: float) -> bool:
	return off_sec <= 0.0 or fposmod(t + phase * (on_sec + off_sec), on_sec + off_sec) >= off_sec


func _get_cycle() -> float:
	return on_sec + off_sec if off_sec > 0.0 else (period if travel != Vector3.ZERO else 0.0)


func _run(delta: float) -> void:
	if _player.global_position.distance_to(global_position) > 110.0:
		return
	_hurt_cd = maxf(0.0, _hurt_cd - delta)
	var t := get_clock()
	_place(t)
	var lit := is_on(t)
	_show(lit, not lit and is_on(t + WARN_SEC), t)
	if not lit or _hurt_cd > 0.0 or _player.is_dead:
		return
	var ends := _get_ends()
	var feet := to_local(_player.global_position + Vector3(0.0, 0.18, 0.0))
	var high := (_player.slide_collider_height if _player._is_sliding else 1.72) - 0.18
	var head := to_local(_player.global_position + Vector3(0.0, high, 0.0))
	var near := Geometry3D.get_closest_points_between_segments(feet, head, ends[0], ends[1])
	if near[0].distance_to(near[1]) > TOUCH:
		return
	_hurt_cd = 0.7
	_player._shake_trauma = maxf(_player._shake_trauma, 0.7)
	KineticAudio.play_world_3d("laser_burn", _player.global_position, 0.0, 1.0, 0.05, 12.0, 60.0, KineticAudio.BUS_WORLD)
	_player.take_damage(hurt, to_global(near[1]), 6.0, _get_label())


func _get_label() -> String:
	return LABEL


func _place(t: float) -> void:
	_rig.position = get_offset(t)


func _get_ends() -> PackedVector3Array:
	return PackedVector3Array([_rig.position - span * 0.5, _rig.position + span * 0.5])


func _show(lit: bool, warned: bool, t: float) -> void:
	_core.visible = lit or warned and int(t * 34.0) % 2 == 0
	_haze.visible = lit
	if _glow != null:
		_glow.visible = lit
