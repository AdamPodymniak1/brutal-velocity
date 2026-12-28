@tool
class_name ArenaBarrier
extends StaticBody3D


const ARENA_GATE_SHADER: Shader = preload("res://shaders/arena_gate.gdshader")

@export var arena_id: String = "c3_arena_1"
@export var barrier_size: Vector3 = Vector3(16.0, 12.0, 1.2):
	set(v):
		barrier_size = v
		if is_inside_tree():
			_rebuild_visuals()
@export var barrier_label: String = "ARENA LOCKED"
@export var gate_reveal_far: float = 46.0
@export var gate_reveal_near: float = 14.0

var _is_open: bool = false
var _col: CollisionShape3D
const LOCKED_PAINT := Color(0.50, 0.17, 0.14)
const OPEN_PAINT := Color(0.40, 0.52, 0.40)

var _strip_mat: StandardMaterial3D
var _locked_gate: MeshInstance3D
var _locked_gate_mat: ShaderMaterial
var _open_beacon: Node3D
var _open_fx_t: float = 0.0
var _gate_prox_smooth: float = 0.0
var _check_accum: float = 0.0
var _player: PlayerController


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_rebuild_visuals()
	if not Engine.is_editor_hint():
		add_to_group(&"arena_barriers")
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
		# Defer initial status check so sibling KineticEnemy and WaveArena nodes register in their groups first!
		call_deferred(&"_refresh_status", false)


func _rebuild_visuals() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_strip_mat = StandardMaterial3D.new()
	_strip_mat.albedo_color = LOCKED_PAINT
	_strip_mat.emission_enabled = true
	_strip_mat.emission = LOCKED_PAINT
	_strip_mat.emission_energy_multiplier = 0.15
	_strip_mat.roughness = 0.85

	var hw := barrier_size.x * 0.48
	var h := barrier_size.y
	for sx: float in [-1.0, 1.0]:
		var strip := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.42, h, 0.65)
		strip.mesh = sm
		strip.material_override = _strip_mat
		strip.position = Vector3(sx * hw, h * 0.5, 0.0)
		add_child(strip)

	var lintel := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(barrier_size.x, 0.52, 0.74)
	lintel.mesh = lm
	lintel.material_override = _strip_mat
	lintel.position = Vector3(0.0, h, 0.0)
	add_child(lintel)

	_locked_gate_mat = ShaderMaterial.new()
	_locked_gate_mat.shader = ARENA_GATE_SHADER
	_locked_gate_mat.set_shader_parameter(&"gate_size", Vector2(barrier_size.x, barrier_size.y))
	_locked_gate_mat.set_shader_parameter(&"proximity", 0.60 if Engine.is_editor_hint() else 0.0)

	_locked_gate = MeshInstance3D.new()
	_locked_gate.name = "LockedGateField"
	var g_quad := QuadMesh.new()
	g_quad.size = Vector2(maxf(barrier_size.x - 0.5, 1.0), maxf(barrier_size.y - 0.2, 1.0))
	_locked_gate.mesh = g_quad
	_locked_gate.material_override = _locked_gate_mat
	_locked_gate.position = Vector3(0.0, barrier_size.y * 0.5, 0.0)
	_locked_gate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_locked_gate.visible = not _is_open
	add_child(_locked_gate)

	_open_beacon = Node3D.new()
	_open_beacon.name = "ExitLamp"
	_open_beacon.position = Vector3(0.0, h - 0.80, 0.0)
	_open_beacon.visible = _is_open
	add_child(_open_beacon)
	var box_mat := StandardMaterial3D.new()
	box_mat.albedo_color = Color(0.16, 0.30, 0.20)
	box_mat.roughness = 0.7
	box_mat.emission_enabled = true
	box_mat.emission = Color(0.22, 0.46, 0.28)
	box_mat.emission_energy_multiplier = 0.55
	var lamp_box := MeshInstance3D.new()
	var lb := BoxMesh.new()
	lb.size = Vector3(3.4, 1.0, 0.5)
	lamp_box.mesh = lb
	lamp_box.material_override = box_mat
	_open_beacon.add_child(lamp_box)
	for side: float in [-1.0, 1.0]:
		var face := Node3D.new()
		face.rotation.y = 0.0 if side > 0.0 else PI
		face.add_child(WallSign.make_text("WYJŚCIE", Vector2(2.9, 0.62), Vector3(0.0, 0.0, 0.26), WallSign.CREAM, 0.2))
		_open_beacon.add_child(face)
	var exit_light := OmniLight3D.new()
	exit_light.light_color = Color(0.70, 0.92, 0.70)
	exit_light.light_energy = 1.6
	exit_light.omni_range = 13.0
	exit_light.position.y = -0.8
	_open_beacon.add_child(exit_light)

	_col = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = barrier_size
	_col.shape = bs
	_col.position = Vector3(0.0, barrier_size.y * 0.5, 0.0)
	add_child(_col)


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _is_open:
		_open_fx_t += delta
		return
	_update_locked_gate_proximity(delta)
	_check_accum += delta
	if _check_accum >= 0.25:
		_check_accum = 0.0
		_refresh_status(true)


func _update_locked_gate_proximity(delta: float) -> void:
	if _locked_gate == null or _locked_gate_mat == null:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
	var target_prox := 0.0
	if _player != null and is_instance_valid(_player):
		var local_p := to_local(_player.global_position + Vector3(0.0, 1.0, 0.0))
		var hw := barrier_size.x * 0.5
		var clamped_x := clampf(local_p.x, -hw, hw)
		var clamped_y := clampf(local_p.y, 0.0, barrier_size.y)
		var closest := Vector3(clamped_x, clamped_y, 0.0)
		var dist := local_p.distance_to(closest)
		target_prox = 1.0 - smoothstep(gate_reveal_near, gate_reveal_far, dist)
	_gate_prox_smooth = lerpf(_gate_prox_smooth, target_prox, clampf(8.5 * delta, 0.0, 1.0))
	_locked_gate.visible = _gate_prox_smooth > 0.008
	_locked_gate_mat.set_shader_parameter(&"proximity", _gate_prox_smooth)
	if _strip_mat != null:
		_strip_mat.emission_energy_multiplier = lerpf(0.10, 0.30, _gate_prox_smooth)


func check_arena_cleared(changed_arena_id: String) -> void:
	if changed_arena_id == arena_id:
		_refresh_status(true)


func is_open() -> bool:
	return _is_open


func reset_barrier() -> void:
	_is_open = false
	_open_fx_t = 0.0
	_gate_prox_smooth = 0.0
	collision_layer = 1
	if _strip_mat != null:
		_strip_mat.albedo_color = LOCKED_PAINT
		_strip_mat.emission = LOCKED_PAINT
		_strip_mat.emission_energy_multiplier = 0.15
	if _locked_gate != null:
		_locked_gate.visible = false
	if _locked_gate_mat != null:
		_locked_gate_mat.set_shader_parameter(&"proximity", 0.0)
	if _open_beacon != null:
		_open_beacon.visible = false
	# Defer so WaveArena.reset_trigger() and KineticEnemy.reset_enemy() finish before checking!
	call_deferred(&"_refresh_status", false)


func _refresh_status(allow_open_feedback: bool) -> void:
	# If a WaveArena manages this arena_id, never open until ALL waves are completed!
	for wn in get_tree().get_nodes_in_group(&"wave_arenas"):
		var wa := wn as WaveArena
		if wa != null and wa.arena_id == arena_id:
			if not wa.is_completed():
				return

	var remaining := 0
	for n in get_tree().get_nodes_in_group(&"kinetic_enemies"):
		var e := n as KineticEnemy
		if e != null and e.arena_id == arena_id and e.is_alive and not e.is_minor_enemy():
			remaining += 1

	if remaining <= 0 and not _is_open:
		_is_open = true
		for n in get_tree().get_nodes_in_group(&"kinetic_enemies"):
			var em := n as KineticEnemy
			if em != null and em.arena_id == arena_id and em.is_alive and em.is_minor_enemy():
				em._die_mite_pop()
		collision_layer = 0
		if _strip_mat != null:
			_strip_mat.albedo_color = OPEN_PAINT
			_strip_mat.emission = OPEN_PAINT
			_strip_mat.emission_energy_multiplier = 0.15
		if _locked_gate != null:
			_locked_gate.visible = false
		if _locked_gate_mat != null:
			_locked_gate_mat.set_shader_parameter(&"proximity", 0.0)
		if _open_beacon != null:
			_open_beacon.visible = true
		if allow_open_feedback:
			var p := get_tree().root.find_child("Player", true, false) as PlayerController
			if p != null:
				p.on_arena_cleared(global_position + Vector3(0.0, barrier_size.y * 0.5, 0.0))
