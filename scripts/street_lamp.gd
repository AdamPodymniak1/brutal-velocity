@tool
class_name StreetLamp
extends Node3D


const STEEL: Material = preload("res://materials/rust_steel.tres")
const TONE := Color(1.0, 0.72, 0.42)
const TALL := 5.4

@export var side: float = 1.0
@export var power: float = 1.7
@export var reach: float = 15.0

var lit: bool = true

var _bulb: StandardMaterial3D
var _light: OmniLight3D
var _flicker: float = 0.0


func _ready() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_bulb = StandardMaterial3D.new()
	_bulb.albedo_color = TONE
	_bulb.emission_enabled = true
	_bulb.emission = TONE
	_add(Vector3(0.18, TALL, 0.18), Vector3(0.0, TALL * 0.5, 0.0), STEEL)
	_add(Vector3(0.42, 0.5, 0.42), Vector3(0.0, 0.25, 0.0), STEEL)
	_add(Vector3(1.4, 0.12, 0.14), Vector3(-side * 0.6, TALL - 0.04, 0.0), STEEL)
	_add(Vector3(0.74, 0.14, 0.52), Vector3(-side * 1.1, TALL - 0.04, 0.0), STEEL)
	_add(Vector3(0.52, 0.16, 0.34), Vector3(-side * 1.1, TALL - 0.18, 0.0), _bulb)
	_light = OmniLight3D.new()
	_light.light_color = TONE
	_light.omni_range = reach
	_light.omni_attenuation = 1.1
	_light.position = Vector3(-side * 1.1, TALL - 0.8, 0.0)
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 130.0
	_light.distance_fade_length = 30.0
	add_child(_light)
	_shine(1.0)
	if not Engine.is_editor_hint():
		add_to_group(&"street_lamps")
	set_process(false)


func _add(size: Vector3, at: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	mi.position = at
	add_child(mi)


func _shine(amount: float) -> void:
	_light.light_energy = power * amount
	_bulb.emission_energy_multiplier = 2.4 * amount
	_bulb.albedo_color = TONE.lerp(Color(0.06, 0.06, 0.06), 1.0 - amount)


func burst(loud: bool) -> void:
	if not lit:
		return
	lit = false
	if not loud:
		_shine(0.0)
		return
	_flicker = 0.42
	set_process(true)


func light_up() -> void:
	lit = true
	set_process(false)
	_shine(1.0)


func _process(delta: float) -> void:
	_flicker -= delta
	_shine(1.9 if fmod(_flicker, 0.12) > 0.05 else 0.3)
	if _flicker > 0.0:
		return
	set_process(false)
	_shine(0.0)
	var at := _light.global_position + Vector3(0.0, 0.6, 0.0)
	KineticAudio.play_world_3d("lamp_burst_0%d" % randi_range(1, 2), at, -3.0, randf_range(0.9, 1.1), 0.03, 16.0, 120.0, KineticAudio.BUS_WORLD)
	var fx := ImpactFx.of(self)
	if fx != null:
		fx.sparks(at, 18, 7.0, Color(1.0, 0.72, 0.36), 0.06, 0.7)
