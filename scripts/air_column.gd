@tool
class_name AirColumn
extends Node3D


const STEEL: Material = preload("res://materials/bunker_steel.tres")
const TRIM: Material = preload("res://materials/slide_hazard.tres")
const FOAM: Material = preload("res://materials/bunker_foam.tres")
const LIFT := 12.0
const POP := 10.5
const PULL := 120.0
const NEAR := 60.0
const AIR := 3.0
const TONE := Color(0.70, 0.80, 0.76)

@export var radius: float = 1.6
@export var until: float = 1000.0
@export var least: float = 2.2

var _player: PlayerController
var _run: ParticleProcessMaterial
var _bubbles: GPUParticles3D
var _spray: GPUParticles3D
var _foam: MeshInstance3D
var _low_lamp: OmniLight3D
var _top_lamp: OmniLight3D
var _check_t: float = 0.0
var _surface: float = -INF
var _on: bool = false


func _ready() -> void:
	process_physics_priority = 12
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_add_ring(radius * 0.72, radius * 0.86, 0.5, 0.25, STEEL)
	_add_ring(radius * 0.88, radius * 0.88, 0.16, 0.30, TRIM)
	_add_ring(radius * 1.05, radius * 1.15, 0.12, 0.06, STEEL)
	_run = ParticleProcessMaterial.new()
	_run.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_run.emission_box_extents = Vector3(radius * 0.62, 3.0, radius * 0.62)
	_run.direction = Vector3.UP
	_run.spread = 6.0
	_run.initial_velocity_min = 4.0
	_run.initial_velocity_max = 7.5
	_run.gravity = Vector3.ZERO
	_run.scale_min = 0.4
	_run.scale_max = 1.7
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.albedo_color = TONE * 0.42
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.billboard_keep_scale = true
	var quad := QuadMesh.new()
	quad.size = Vector2(0.10, 0.10)
	quad.material = look
	_bubbles = GPUParticles3D.new()
	_bubbles.amount = 220
	_bubbles.lifetime = 0.55
	_bubbles.local_coords = true
	_bubbles.process_material = _run
	_bubbles.draw_pass_1 = quad
	_bubbles.emitting = false
	_bubbles.visibility_aabb = AABB(Vector3(-3.0, -30.0, -3.0), Vector3(6.0, 60.0, 6.0))
	_bubbles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_bubbles)
	_spray = WaterDiver.make_spray(90, 0.6, 5.4, 38.0, Vector3(radius * 0.5, 0.03, radius * 0.5))
	add_child(_spray)
	_foam = MeshInstance3D.new()
	var disc := PlaneMesh.new()
	disc.size = Vector2.ONE * radius * 3.2
	_foam.mesh = disc
	_foam.material_override = FOAM
	_foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_foam.visible = false
	add_child(_foam)
	_low_lamp = _add_lamp(1.4, 11.0)
	_top_lamp = _add_lamp(0.9, 9.0)
	_low_lamp.position.y = 1.6


func _add_ring(top: float, low: float, tall: float, y: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = top
	cyl.bottom_radius = low
	cyl.height = tall
	cyl.radial_segments = 14
	cyl.rings = 0
	mi.mesh = cyl
	mi.material_override = MovingPaint.of(mat)
	mi.position.y = y
	add_child(mi)


func _add_lamp(power: float, far: float) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.light_color = TONE
	lamp.light_energy = power
	lamp.omni_range = far
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 45.0
	lamp.distance_fade_length = 15.0
	lamp.visible = false
	add_child(lamp)
	return lamp


func is_open() -> bool:
	return _on


func _look() -> void:
	_surface = WaterDiver.surface_at(get_tree(), global_position + Vector3(0.0, 0.6, 0.0))
	var deep := _surface - global_position.y
	_on = deep > least and _surface < global_position.y + until
	var close := _on and _player.global_position.distance_to(Vector3(global_position.x, minf(_player.global_position.y, _surface), global_position.z)) < NEAR
	_bubbles.emitting = close
	_spray.emitting = close
	_foam.visible = close
	_low_lamp.visible = close
	_top_lamp.visible = close
	if not close:
		return
	_run.emission_box_extents.y = deep * 0.5
	_bubbles.position.y = deep * 0.5 - 0.6
	_spray.position.y = deep + 0.05
	_foam.position.y = deep + 0.05
	_top_lamp.position.y = deep - 0.8


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
		return
	if _player.console_open:
		return
	_check_t -= delta
	if _check_t <= 0.0:
		_check_t = 0.1
		_look()
	if not _on or _player.is_dead:
		return
	var at := _player.global_position
	var off := Vector2(at.x - global_position.x, at.z - global_position.z)
	if off.length() > radius or at.y < global_position.y - 0.5 or at.y > _surface + 0.1:
		return
	if WaterDiver._only != null:
		WaterDiver._only.breath = maxf(0.0, WaterDiver._only.breath - delta * AIR)
	var goal := POP if at.y > _surface - 1.3 else LIFT
	_player.velocity.y = move_toward(_player.velocity.y, goal, PULL * delta)
	if _player.is_on_floor():
		_player.floor_snap_length = 0.0
		_player.global_position.y += 0.05
	if at.y > _surface - 1.3 and _player.double_jump_unlocked:
		_player.air_jumps_left = _player.air_jumps_max
