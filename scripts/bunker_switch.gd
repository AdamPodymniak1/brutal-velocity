@tool
class_name BunkerSwitch
extends Node3D


signal pushed

const GROUP := &"bunker_switches"
const TRIM: Material = preload("res://materials/slide_hazard.tres")
const PAINT: Texture2D = preload("res://assets/textures/interior/peeling_paint.png")
const STEEL: Material = preload("res://materials/bunker_steel.tres")
const PLATE: Material = preload("res://materials/bunker_plate.tres")
const WAITING := Color(1.0, 0.24, 0.11)
const DONE := Color(0.62, 0.92, 0.50)
const OUT := Color(0.09, 0.09, 0.08)
const CASE := Vector3(1.56, 2.04, 0.62)
const CAP_AT := Vector3(0.0, -0.06, 0.0)
const CAP_OUT := 0.30
const CAP_IN := 0.05
const REST := 0.35
const FLASH_SEC := 0.85
const TICKS := 5
const TRAIL_STEP := 5.0
const TRAIL_PACE := 46.0

@export var channel: String = ""
@export var also: String = ""
@export var reach: Vector3 = Vector3(4.4, 4.6, 3.6)
@export var reach_at: Vector3 = Vector3(0.0, -0.2, 1.2)
@export var keeps: bool = true
@export var hold_sec: float = 0.0
@export var sunk: float = 0.0
@export var rise: float = 2.6
@export var flush: bool = false
@export var ghost: float = 0.0
@export var trail: PackedVector3Array = PackedVector3Array()

var locked: bool = false

var _player: PlayerController
var _on: bool = false
var _left: float = 0.0
var _rest_t: float = 0.0
var _t: float = 0.0
var _since: float = 99.0
var _deep: float = 0.0
var _haunt_t: float = 0.0
var _cap: Node3D
var _cap_mat: StandardMaterial3D
var _bulb: StandardMaterial3D
var _ring: StandardMaterial3D
var _ticks: Array[StandardMaterial3D] = []
var _light: OmniLight3D
var _dots: Array[MeshInstance3D] = []
var _dot_at: PackedFloat32Array = PackedFloat32Array()
var _dot_len: float = 0.0
var _dot_on: StandardMaterial3D
var _dot_off: StandardMaterial3D


static func find(tree: SceneTree, want: String) -> Array[BunkerSwitch]:
	var out: Array[BunkerSwitch] = []
	for n in tree.get_nodes_in_group(GROUP):
		var s := n as BunkerSwitch
		if s != null and (s.channel == want or want != "" and s.also == want):
			out.append(s)
	return out


func _ready() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_ticks.clear()
	_dots.clear()
	_dot_at.clear()
	_build_case()
	_build_cap()
	_build_lamps()
	_build_trail()
	_light = OmniLight3D.new()
	_light.omni_range = 16.0
	_light.position = Vector3(0.0, 0.5, 1.9)
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 90.0
	_light.distance_fade_length = 30.0
	add_child(_light)
	if not flush:
		_build_body()
	_deep = 0.0
	_show(0.0)
	if not Engine.is_editor_hint():
		add_to_group(GROUP)
		add_to_group(&"resettable_set_pieces")


func _glass() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.emission_enabled = true
	m.roughness = 0.4
	return m


func _add_box(size: Vector3, at: Vector3, mat: Material, plain: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat if plain else MovingPaint.of(mat)
	mi.position = at
	add_child(mi)
	return mi


func _add_disc(front: float, back: float, deep: float, at: Vector3, mat: Material, to: Node3D = null, plain: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = front
	cyl.bottom_radius = back
	cyl.height = deep
	cyl.radial_segments = 20
	cyl.rings = 0
	mi.mesh = cyl
	mi.material_override = mat if plain else MovingPaint.of(mat)
	mi.rotation.x = PI * 0.5
	mi.position = at
	(to if to != null else self).add_child(mi)
	return mi


func _build_case() -> void:
	var back := -CASE.z if flush else 0.0
	var face := back + CASE.z
	var mid := back + CASE.z * 0.5
	_add_box(CASE, Vector3(0.0, 0.0, mid), PLATE)
	for x: float in [-1.0, 1.0]:
		_add_box(Vector3(0.20, CASE.y + 0.06, CASE.z + 0.04), Vector3(x * (CASE.x * 0.5 - 0.04), 0.0, mid + 0.02), STEEL)
		for y: float in [-1.0, 1.0]:
			_add_disc(0.055, 0.065, 0.06, Vector3(x * (CASE.x * 0.5 - 0.04), y * (CASE.y * 0.5 - 0.22), face + 0.05), STEEL)
	for y: float in [-1.0, 1.0]:
		_add_box(Vector3(CASE.x + 0.20, 0.20, CASE.z + 0.09), Vector3(0.0, y * (CASE.y * 0.5 - 0.01), mid + 0.045), TRIM)
	_add_disc(0.57, 0.63, 0.10, CAP_AT + Vector3(0.0, 0.0, face + 0.02), STEEL)
	if not flush:
		_add_disc(0.50, 0.55, 0.12, CAP_AT + Vector3(0.0, 0.0, face + 0.06), STEEL)
	if not flush and trail.size() < 2 and rise > 0.0:
		for x: float in [-0.40, 0.40]:
			var tube := _add_disc(0.075, 0.075, rise, Vector3(x, CASE.y * 0.5 + rise * 0.5, sunk + 0.10), STEEL)
			tube.rotation = Vector3.ZERO


func _build_cap() -> void:
	var face := 0.0 if flush else CASE.z + 0.06
	_ring = _glass()
	var glow := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.425
	torus.outer_radius = 0.535
	torus.rings = 24
	torus.ring_segments = 8
	glow.mesh = torus
	glow.material_override = _ring
	glow.rotation.x = PI * 0.5
	glow.position = CAP_AT + Vector3(0.0, 0.0, face + 0.07)
	add_child(glow)
	_cap = Node3D.new()
	add_child(_cap)
	_cap.position = CAP_AT + Vector3(0.0, 0.0, face)
	_cap_mat = _glass()
	_cap_mat.albedo_texture = PAINT
	_cap_mat.uv1_triplanar = true
	_cap_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	_add_disc(0.43, 0.43, 0.36, Vector3(0.0, 0.0, -0.18), _cap_mat, _cap, true)
	_add_disc(0.30, 0.43, 0.07, Vector3(0.0, 0.0, 0.035), _cap_mat, _cap, true)


func _build_lamps() -> void:
	var face := 0.0 if flush else CASE.z
	if hold_sec > 0.0:
		_add_box(Vector3(1.16, 0.16, 0.04), Vector3(0.0, 0.74, face + 0.02), STEEL)
		for i in TICKS:
			var m := _glass()
			_ticks.append(m)
			_add_box(Vector3(0.18, 0.10, 0.05), Vector3((float(i) - float(TICKS - 1) * 0.5) * 0.22, 0.74, face + 0.045), m, true)
	_bulb = _glass()
	if flush:
		_add_disc(0.10, 0.12, 0.05, Vector3(0.0, 0.93, 0.05), _bulb, null, true)
		return
	var top := CASE.y * 0.5
	var out := sunk + (CASE.z - sunk) * 0.5 + 0.06
	_add_box(Vector3(0.56, 0.12, 0.50), Vector3(0.0, top + 0.06, out), STEEL)
	var dome := _add_disc(0.13, 0.19, 0.36, Vector3(0.0, top + 0.30, out), _bulb, null, true)
	dome.rotation = Vector3.ZERO
	for x: float in [-1.0, 1.0]:
		_add_box(Vector3(0.035, 0.46, 0.035), Vector3(x * 0.23, top + 0.33, out), STEEL)
		_add_box(Vector3(0.035, 0.46, 0.035), Vector3(0.0, top + 0.33, out + x * 0.23), STEEL)
	_add_box(Vector3(0.50, 0.04, 0.05), Vector3(0.0, top + 0.56, out), STEEL)
	_add_box(Vector3(0.05, 0.04, 0.50), Vector3(0.0, top + 0.575, out), STEEL)


func _build_trail() -> void:
	if trail.size() < 2:
		return
	_dot_on = _glass()
	_dot_on.albedo_color = DONE * 0.6
	_dot_on.emission = DONE
	_dot_on.emission_energy_multiplier = 3.2
	_dot_off = _glass()
	_dot_off.albedo_color = OUT
	_dot_off.emission = WAITING
	_dot_off.emission_energy_multiplier = 0.10
	_dot_len = 0.0
	for i in trail.size() - 1:
		var a := trail[i]
		var b := trail[i + 1]
		var ln := a.distance_to(b)
		var way := (b - a) / maxf(ln, 0.01)
		_add_box(Vector3(maxf(absf(b.x - a.x), 0.07), maxf(absf(b.y - a.y), 0.07), maxf(absf(b.z - a.z), 0.07)), (a + b) * 0.5, STEEL)
		_add_box(Vector3(0.13, 0.13, 0.13), b, STEEL)
		var n := maxi(1, int(ln / TRAIL_STEP))
		for k in n:
			var s := (float(k) + 0.5) / float(n) * ln
			_dots.append(_add_box(Vector3(0.20, 0.24, 0.26), a + way * s, _dot_off, true))
			_dot_at.append(_dot_len + s)
		_dot_len += ln


func _build_body() -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_to_group(&"no_wallrun")
	body.add_to_group(&"hollow")
	add_child(body)
	var top := CASE.y * 0.5 + 0.55
	var low := -CASE.y * 0.5
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(CASE.x + 0.12, top - low, CASE.z + 0.16)
	col.shape = box
	col.position = Vector3(0.0, (top + low) * 0.5, CASE.z * 0.5 + 0.06)
	body.add_child(col)


func is_on() -> bool:
	return _on


func get_left() -> float:
	if not _on:
		return 0.0
	return clampf(_left / hold_sec, 0.0, 1.0) if hold_sec > 0.0 else 1.0


func get_left_sec() -> float:
	return _left if _on and hold_sec > 0.0 else INF if _on else 0.0


func reset_set_piece() -> void:
	if keeps and hold_sec <= 0.0:
		return
	_on = false
	_left = 0.0
	_rest_t = 0.0
	_since = 99.0


func hold_down() -> void:
	if not _on:
		_since = 99.0
	_on = true
	locked = true


func press() -> void:
	var fresh := not _on
	_on = true
	_left = hold_sec
	_rest_t = REST
	if fresh or _since > 0.8:
		_since = 0.0
	var at := global_position
	KineticAudio.play_world_3d("mech_latch_02", at, 3.0, 0.62, 0.03, 20.0, 110.0, KineticAudio.BUS_WORLD)
	KineticAudio.play_world_3d("metal_clank_01", at, 1.0, 0.60, 0.04, 18.0, 100.0, KineticAudio.BUS_WORLD)
	if fresh and _player != null:
		KineticAudio.play_world_3d("gate_slam_shut", at, -6.0, 1.35, 0.03, 20.0, 110.0, KineticAudio.BUS_WORLD)
		if _player.global_position.distance_to(at) < 9.0:
			_player._shake_trauma = maxf(_player._shake_trauma, 0.42)


func _pop() -> void:
	_on = false
	_since = 99.0
	KineticAudio.play_world_3d("mech_latch_01", global_position, -2.0, 0.7, 0.03, 16.0, 90.0, KineticAudio.BUS_WORLD)


func _is_touched() -> bool:
	var at := to_local(_player.global_position + Vector3(0.0, 0.9, 0.0)) - reach_at
	return absf(at.x) < reach.x * 0.5 and absf(at.y) < reach.y * 0.5 and absf(at.z) < reach.z * 0.5


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
		return
	if _player.console_open:
		return
	_t += delta
	_since += delta
	_rest_t = maxf(_rest_t - delta, 0.0)
	_haunt(delta)
	if _on and hold_sec > 0.0:
		_left -= delta
		if _left <= 0.0:
			_pop()
	if not locked and not _player.is_dead and _rest_t <= 0.0 and (not _on or hold_sec > 0.0) and _is_touched():
		press()
		pushed.emit()
	_show(delta)


func _haunt(delta: float) -> void:
	if _haunt_t > 0.0:
		_haunt_t -= delta
		if _haunt_t <= 0.0 and _on:
			_pop()
		return
	if ghost <= 0.0 or _on or _player.is_dead:
		return
	if global_position.distance_to(_player.global_position) < ghost:
		ghost = 0.0
		_haunt_t = 1.3
		press()


func _paint(mat: StandardMaterial3D, col: Color, power: float) -> void:
	mat.albedo_color = col * 0.55
	mat.emission = col
	mat.emission_energy_multiplier = power


func _show(delta: float) -> void:
	_deep = move_toward(_deep, 1.0 if _on else 0.0, delta / (0.05 if _on else 0.22))
	var face := 0.0 if flush else CASE.z + 0.06
	_cap.position.z = face + lerpf(CAP_OUT, CAP_IN, _deep)
	var col := DONE if _on else WAITING
	var hurry := _on and hold_sec > 0.0 and _left < 1.4
	var beat := 0.80 + 0.20 * sin(_t * 2.4)
	if hurry:
		beat = 1.0 if int(_t * 7.0) % 2 == 0 else 0.35
	elif _on:
		beat = 1.0
	elif locked:
		beat = 0.12
	var burst := clampf(1.0 - _since / FLASH_SEC, 0.0, 1.0) if _on else 0.0
	burst *= burst
	_paint(_bulb, col, (1.7 if _on else 1.6) * beat + burst * 3.0)
	_paint(_ring, col, (1.5 if _on else 0.5) * beat + burst * 2.5)
	_cap_mat.albedo_color = Color(0.26, 0.50, 0.24) if _on else Color(0.74, 0.14, 0.10)
	_cap_mat.emission = col
	_cap_mat.emission_energy_multiplier = (0.34 if _on else 0.18) * beat + burst * 0.9
	_light.light_color = col
	_light.light_energy = (0.7 if hurry else 0.12 if locked and not _on else 0.75) + burst * 4.2
	_light.omni_range = 16.0 + burst * 12.0
	for i in _ticks.size():
		var lit := _on and get_left() * float(TICKS) > float(i) + 0.02
		_paint(_ticks[i], DONE if lit else OUT, 2.2 if lit else 0.0)
	if _dots.is_empty():
		return
	var ahead := _since * TRAIL_PACE
	var from := (1.0 - get_left()) * _dot_len if hold_sec > 0.0 else -1.0
	for i in _dots.size():
		var lit := _on and _dot_at[i] < ahead and _dot_at[i] > from
		_dots[i].material_override = _dot_on if lit else _dot_off
