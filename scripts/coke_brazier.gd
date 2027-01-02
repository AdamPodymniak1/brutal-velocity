@tool
class_name CokeBrazier
extends Node3D


const STEEL: Material = preload("res://materials/rust_steel.tres")
const FLAME: Texture2D = preload("res://assets/sprites/fx/coke_flame.png")
const NEAR := 4.4
const FAR := 7.6
const FRAMES := 4
const TONE := Color(1.0, 0.56, 0.24)
const GLOW := 2.6
const TOP := 1.06
const TOUCH := 2.6
const TOUCH_SEC := 0.3

@export var can_go_out: bool = false
@export var starts_lit: bool = true

var _player: PlayerController
var _touch: float = 0.0
var lit: bool = true

var _heat: float = 1.0
var _clock: float = 0.0
var _fire: CokeFire
var _lamp: OmniLight3D
var _loop: AudioStreamPlayer3D
var _beat: int = -1


func _ready() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_build()
	lit = starts_lit
	_heat = 1.0 if lit else 0.0
	_clock = absf(position.x * 1.7 + position.z * 0.9)
	_show()
	if Engine.is_editor_hint():
		return
	add_to_group(&"braziers")
	add_to_group(&"resettable_set_pieces")
	_loop = KineticAudio.attach_loop_3d(self, "coke_loop", -13.0, 7.0, 40.0)


func _add(mesh: Mesh, mat: Material, at: Vector3, turn: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.rotation_degrees = turn
	add_child(mi)
	return mi


func _bar(size: Vector3, at: Vector3, turn: Vector3 = Vector3.ZERO) -> void:
	var box := BoxMesh.new()
	box.size = size
	_add(box, STEEL, at, turn)


func _build() -> void:
	for i in 12:
		var a := TAU * float(i) / 12.0
		_bar(Vector3(0.07, 0.72, 0.07), Vector3(sin(a) * 0.50, 0.66, cos(a) * 0.50), Vector3(0.0, rad_to_deg(a), 0.0))
	for y: float in [0.32, 0.66, 1.0]:
		var ring := TorusMesh.new()
		ring.inner_radius = 0.47
		ring.outer_radius = 0.56
		ring.rings = 14
		ring.ring_segments = 5
		_add(ring, STEEL, Vector3(0.0, y, 0.0))
	for i in 3:
		var a := TAU * (float(i) + 0.25) / 3.0
		_bar(Vector3(0.08, 0.46, 0.08), Vector3(sin(a) * 0.46, 0.20, cos(a) * 0.46), Vector3(0.0, rad_to_deg(a), 0.0))
	var coals := CylinderMesh.new()
	coals.top_radius = 0.47
	coals.bottom_radius = 0.47
	coals.height = 0.05
	coals.radial_segments = 9
	coals.rings = 1
	_add(coals, STEEL, Vector3(0.0, 0.34, 0.0))
	_fire = CokeFire.new()
	_fire.texture = FLAME
	_fire.hframes = FRAMES
	_fire.pixel_size = 1.55 / float(FLAME.get_height())
	_fire.position = Vector3(0.0, 1.06, 0.0)
	_fire.struck.connect(light_up)
	add_child(_fire)
	_lamp = OmniLight3D.new()
	_lamp.light_color = TONE
	_lamp.omni_range = 15.0
	_lamp.omni_attenuation = 1.25
	_lamp.light_specular = 0.2
	_lamp.position = Vector3(0.0, 2.1, 0.0)
	_lamp.distance_fade_enabled = true
	_lamp.distance_fade_begin = 90.0
	_lamp.distance_fade_length = 24.0
	add_child(_lamp)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var can := CylinderShape3D.new()
	can.radius = 0.52
	can.height = TOP
	col.shape = can
	col.position.y = TOP * 0.5
	body.add_child(col)
	add_child(body)


func get_warmth(at: Vector3) -> float:
	if not lit:
		return 0.0
	var gap := at.distance_to(global_position)
	return 1.0 - smoothstep(NEAR, FAR, gap)


func light_up() -> void:
	if lit:
		return
	lit = true
	KineticAudio.play_world_3d("coke_lit", global_position, -8.0, 1.0, 0.05, 12.0, 80.0, KineticAudio.BUS_WORLD)
	var fx := ImpactFx.of(self)
	if fx != null:
		fx.sparks(global_position + Vector3(0.0, 1.2, 0.0), 16, 7.0, Color(1.0, 0.6, 0.2), 0.06, 0.7)


func _mind_touch(delta: float) -> void:
	if lit:
		_touch = 0.0
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
		return
	var storm := get_tree().get_first_node_in_group(&"blizzards") as Blizzard
	var near := not _player.is_dead and (storm == null or storm.gust < 0.3) and _player.global_position.distance_to(global_position) < TOUCH
	_touch = _touch + delta if near else 0.0
	if _touch > TOUCH_SEC:
		light_up()


func put_out() -> void:
	if not lit or not can_go_out:
		return
	lit = false
	KineticAudio.play_world_3d("coke_out", global_position, -11.0, 1.0, 0.05, 12.0, 80.0, KineticAudio.BUS_WORLD)


func reset_set_piece() -> void:
	lit = starts_lit
	_heat = 1.0 if lit else 0.0


func _show() -> void:
	_fire.visible = _heat > 0.12
	_fire.frame = posmod(int(_clock * 10.0), FRAMES)
	_fire.scale = Vector3.ONE * lerpf(0.45, 1.0, _heat)
	_lamp.light_energy = GLOW * _heat * (0.90 + 0.10 * sin(_clock * 11.0) * sin(_clock * 4.3))


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_clock += delta
	_mind_touch(delta)
	_heat = move_toward(_heat, 1.0 if lit else 0.0, delta * 2.2)
	_show()
	if _loop != null:
		_loop.volume_db = lerpf(-50.0, -13.0, _heat)
