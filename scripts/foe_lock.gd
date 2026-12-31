@tool
class_name FoeLock
extends Node3D


const STEEL: Material = preload("res://materials/bunker_steel.tres")
const PLATE: Material = preload("res://materials/bunker_plate.tres")
const TRIM: Material = preload("res://materials/slide_hazard.tres")
const WAITING := Color(1.0, 0.24, 0.11)
const DONE := Color(0.62, 0.92, 0.50)
const LIFT_SEC := 0.55
const STEP := 0.2

@export var arena_id: String = ""
@export var channel: String = ""
@export var wave: int = 0
@export var need: int = 5
@export var shield: Vector3 = Vector3(2.1, 2.5, 0.16)
@export var lamp_y: float = 1.72

var _body: AnimatableBody3D
var _bulbs: Array[StandardMaterial3D] = []
var _light: OmniLight3D
var _switch: BunkerSwitch
var _player: PlayerController
var _k: float = 0.0
var _fallen: int = 0
var _wait: float = 0.0


func _ready() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_bulbs.clear()
	_body = AnimatableBody3D.new()
	_body.sync_to_physics = false
	_body.collision_layer = 1
	_body.collision_mask = 0
	_body.add_to_group(&"no_wallrun")
	add_child(_body)
	_add_box(_body, shield, Vector3.ZERO, PLATE)
	for i in 6:
		_add_box(_body, Vector3(shield.x - 0.1, 0.10, shield.z + 0.08), Vector3(0.0, shield.y * (float(i) / 5.0 - 0.5) * 0.86, 0.0), STEEL)
	_add_box(_body, Vector3(shield.x + 0.02, 0.26, shield.z + 0.12), Vector3(0.0, 0.14 - shield.y * 0.5, 0.0), TRIM)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = shield
	col.shape = box
	_body.add_child(col)
	for x: float in [-1.0, 1.0]:
		_add_box(self, Vector3(0.18, shield.y * 1.9, 0.34), Vector3(x * (shield.x * 0.5 + 0.10), shield.y * 0.45, -0.10), STEEL)
	_add_box(self, Vector3(maxf(shield.x + 0.5, float(need) * 0.36 + 0.4), 0.46, 0.16), Vector3(0.0, lamp_y, 0.20), PLATE)
	for i in need:
		var mat := StandardMaterial3D.new()
		mat.emission_enabled = true
		var mi := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.11
		cyl.bottom_radius = 0.13
		cyl.height = 0.12
		cyl.radial_segments = 10
		mi.mesh = cyl
		mi.material_override = mat
		mi.rotation.x = PI * 0.5
		mi.position = Vector3((float(i) - float(need - 1) * 0.5) * 0.36, lamp_y, 0.32)
		add_child(mi)
		_bulbs.append(mat)
	_light = OmniLight3D.new()
	_light.omni_range = 9.0
	_light.light_energy = 1.4
	_light.position = Vector3(0.0, lamp_y, 1.1)
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 50.0
	_light.distance_fade_length = 15.0
	add_child(_light)
	_show()
	if not Engine.is_editor_hint():
		add_to_group(&"resettable_set_pieces")


func _add_box(to: Node3D, size: Vector3, at: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = MovingPaint.of(mat)
	mi.position = at
	to.add_child(mi)


func reset_set_piece() -> void:
	_k = 0.0
	_fallen = 0
	_wait = 0.0
	if _switch != null:
		_switch.locked = true
	_show()


func is_open() -> bool:
	return _fallen >= need


func _show() -> void:
	for i in _bulbs.size():
		var col := DONE if i < _fallen else WAITING
		_bulbs[i].albedo_color = col * 0.55
		_bulbs[i].emission = col
		_bulbs[i].emission_energy_multiplier = 2.6 if i < _fallen else 0.7
	_light.light_color = DONE if is_open() else WAITING
	_body.position = Vector3(0.0, shield.y * 0.98 * smoothstep(0.0, 1.0, _k), 0.0)


func _count() -> int:
	var n := 0
	for e: KineticEnemy in get_tree().get_nodes_in_group(&"kinetic_enemies"):
		if e.arena_id == arena_id and e.wave_index == wave and not e.is_alive:
			n += 1
	return mini(n, need)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _switch == null:
		for s in BunkerSwitch.find(get_tree(), channel):
			_switch = s
		if _switch != null:
			_switch.locked = true
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
		return
	if _player.console_open or _player.is_dead:
		return
	if is_open():
		if _k < 1.0:
			_k = minf(1.0, _k + delta / LIFT_SEC)
			_show()
			if _k >= 1.0:
				_switch.locked = false
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = STEP
	var now := _count()
	if now == _fallen:
		return
	_fallen = now
	_show()
	KineticAudio.play_world_3d("lamp_click", global_position, 3.0, 0.8 + 0.06 * float(now), 0.0, 26.0, 120.0, KineticAudio.BUS_WORLD)
	if is_open():
		KineticAudio.play_world_3d("blast_door_unlatch", global_position, 3.0, 0.9, 0.0, 30.0, 160.0, KineticAudio.BUS_WORLD)
