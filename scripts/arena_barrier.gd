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
@export var bounds_center: Vector3 = Vector3.ZERO:
	set(v):
		bounds_center = v
		if is_inside_tree():
			_rebuild_containment()
@export var bounds_size: Vector3 = Vector3.ZERO:
	set(v):
		bounds_size = v
		if is_inside_tree():
			_rebuild_containment()

var _is_open: bool = false
var _engaged: bool = false
var _col: CollisionShape3D
var _exit_area: Area3D
var _cage_body: StaticBody3D
var _exit_wall_body: StaticBody3D
var _strip_mat: StandardMaterial3D
var _locked_gate: MeshInstance3D
var _locked_gate_mat: ShaderMaterial
var _open_beacon: MeshInstance3D
var _open_beacon_mat: StandardMaterial3D
var _open_arch: MeshInstance3D
var _open_fx_t: float = 0.0
var _gate_prox_smooth: float = 0.0
var _check_accum: float = 0.0
var _boundary_warn_cd: float = 0.0
var _player: PlayerController


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_rebuild_visuals()
	_rebuild_containment()
	if not Engine.is_editor_hint():
		add_to_group(&"arena_barriers")
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
		# Defer initial status check so sibling KineticEnemy and WaveArena nodes register in their groups first!
		call_deferred(&"_refresh_status", false)


func _rebuild_visuals() -> void:
	for child in get_children():
		if child == _cage_body or child == _exit_wall_body:
			continue
		remove_child(child)
		child.queue_free()

	_strip_mat = StandardMaterial3D.new()
	_strip_mat.albedo_color = Color(0.68, 0.16, 0.18)
	_strip_mat.emission_enabled = true
	_strip_mat.emission = Color(0.78, 0.16, 0.18)
	_strip_mat.emission_energy_multiplier = 2.4
	_strip_mat.roughness = 0.25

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
	lm.size = Vector3(barrier_size.x, 0.45, 0.72)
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

	_open_beacon_mat = StandardMaterial3D.new()
	_open_beacon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_open_beacon_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_open_beacon_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_open_beacon_mat.albedo_color = Color(0.84, 0.88, 0.86, 0.18)
	_open_beacon_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_open_beacon = MeshInstance3D.new()
	var b_cyl := CylinderMesh.new()
	b_cyl.top_radius = 0.85
	b_cyl.bottom_radius = 2.4
	b_cyl.height = 75.0
	b_cyl.radial_segments = 16
	_open_beacon.mesh = b_cyl
	_open_beacon.material_override = _open_beacon_mat
	_open_beacon.position = Vector3(0.0, 37.5, 0.0)
	_open_beacon.visible = false
	add_child(_open_beacon)

	_open_arch = MeshInstance3D.new()
	var a_box := BoxMesh.new()
	a_box.size = Vector3(barrier_size.x * 0.92, barrier_size.y * 0.94, 0.28)
	_open_arch.mesh = a_box
	_open_arch.material_override = _open_beacon_mat
	_open_arch.position = Vector3(0.0, barrier_size.y * 0.47, 0.0)
	_open_arch.visible = false
	add_child(_open_arch)

	_col = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = barrier_size
	_col.shape = bs
	_col.position = Vector3(0.0, barrier_size.y * 0.5, 0.0)
	add_child(_col)

	if not Engine.is_editor_hint():
		_exit_area = Area3D.new()
		_exit_area.name = "ArenaExitClearArea"
		_exit_area.collision_layer = 0
		_exit_area.collision_mask = 2
		_exit_area.body_entered.connect(_on_exit_body_entered)
		add_child(_exit_area)

		var ex_col := CollisionShape3D.new()
		var ex_box := BoxShape3D.new()
		ex_box.size = Vector3(barrier_size.x + 28.0, barrier_size.y + 30.0, 14.0)
		ex_col.shape = ex_box
		ex_col.position = Vector3(0.0, barrier_size.y * 0.5 + 6.0, -5.5)
		_exit_area.add_child(ex_col)


func _rebuild_containment() -> void:
	if _cage_body != null and is_instance_valid(_cage_body):
		remove_child(_cage_body)
		_cage_body.queue_free()
		_cage_body = null
	if _exit_wall_body != null and is_instance_valid(_exit_wall_body):
		remove_child(_exit_wall_body)
		_exit_wall_body.queue_free()
		_exit_wall_body = null

	if bounds_size.x <= 1.0 or bounds_size.y <= 1.0 or bounds_size.z <= 1.0:
		return

	_cage_body = StaticBody3D.new()
	_cage_body.name = "ArenaContainmentCage"
	_cage_body.top_level = true
	_cage_body.collision_layer = 0
	_cage_body.collision_mask = 0
	_cage_body.visible = false
	add_child(_cage_body)
	_cage_body.global_position = bounds_center

	_exit_wall_body = StaticBody3D.new()
	_exit_wall_body.name = "ArenaExitCurtain"
	_exit_wall_body.top_level = true
	_exit_wall_body.collision_layer = 1
	_exit_wall_body.collision_mask = 0
	_exit_wall_body.visible = false
	add_child(_exit_wall_body)
	_exit_wall_body.global_position = bounds_center

	var hx := bounds_size.x * 0.5
	var hy := bounds_size.y * 0.5
	var hz := bounds_size.z * 0.5
	var thick := 1.6

	var wall_specs: Array = [
		[Vector3(-hx - thick * 0.5, 0.0, 0.0), Vector3(thick, bounds_size.y, bounds_size.z)],
		[Vector3(hx + thick * 0.5, 0.0, 0.0), Vector3(thick, bounds_size.y, bounds_size.z)],
		[Vector3(0.0, 0.0, hz + thick * 0.5), Vector3(bounds_size.x, bounds_size.y, thick)],
		[Vector3(0.0, hy + thick * 0.5, 0.0), Vector3(bounds_size.x, thick, bounds_size.z)],
	]

	var exit_col := CollisionShape3D.new()
	var exit_bs := BoxShape3D.new()
	exit_bs.size = Vector3(bounds_size.x + 24.0, bounds_size.y + 18.0, thick)
	exit_col.shape = exit_bs
	exit_col.position = Vector3(0.0, 4.0, -hz - thick * 0.5)
	_exit_wall_body.add_child(exit_col)

	for spec in wall_specs:
		var pos: Vector3 = spec[0]
		var sz: Vector3 = spec[1]
		var col := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = sz
		col.shape = bs
		col.position = pos
		_cage_body.add_child(col)


func _set_cage_active(active: bool) -> void:
	if _cage_body != null and is_instance_valid(_cage_body):
		_cage_body.collision_layer = 1 if active else 0
		_cage_body.visible = false


func _set_exit_curtain_active(active: bool) -> void:
	if _exit_wall_body != null and is_instance_valid(_exit_wall_body):
		_exit_wall_body.collision_layer = 1 if active else 0
		_exit_wall_body.visible = false


func activate_arena_containment(changed_arena_id: String) -> void:
	if changed_arena_id != arena_id or _is_open:
		return
	_engaged = true
	_set_cage_active(true)


func _on_exit_body_entered(body: Node3D) -> void:
	if not _is_open or not _engaged:
		return
	if body is PlayerController:
		var p := body as PlayerController
		if not p.perks.is_empty():
			p.clear_perks()
		_engaged = false


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _boundary_warn_cd > 0.0:
		_boundary_warn_cd = maxf(0.0, _boundary_warn_cd - delta)
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
		if _player == null:
			return
	if bounds_size.x <= 1.0 or bounds_size.y <= 1.0 or bounds_size.z <= 1.0:
		return

	if _engaged and not _is_open:
		var hx := bounds_size.x * 0.5 - 1.15
		var hy := bounds_size.y * 0.5 - 2.1
		var hz := bounds_size.z * 0.5 - 1.15
		var rel := _player.global_position - bounds_center
		var clamped := false
		if rel.x < -hx:
			rel.x = -hx
			_player.velocity.x = maxf(absf(_player.velocity.x) * 0.55, 10.0)
			clamped = true
		elif rel.x > hx:
			rel.x = hx
			_player.velocity.x = -maxf(absf(_player.velocity.x) * 0.55, 10.0)
			clamped = true
		if rel.z < -hz:
			rel.z = -hz
			_player.velocity.z = maxf(absf(_player.velocity.z) * 0.55, 10.0)
			clamped = true
		elif rel.z > hz:
			rel.z = hz
			_player.velocity.z = -maxf(absf(_player.velocity.z) * 0.55, 10.0)
			clamped = true
		if rel.y > hy:
			rel.y = hy
			_player.velocity.y = minf(_player.velocity.y, -4.0)
			clamped = true
		if clamped:
			_player.global_position = bounds_center + rel
			if _boundary_warn_cd <= 0.0:
				_boundary_warn_cd = 0.85
				_player.shockwave_triggered.emit(0.32, _player.global_position)
	elif _is_open and _engaged:
		var rel_open := _player.global_position - bounds_center
		var outside := (
			absf(rel_open.x) > bounds_size.x * 0.5 + 1.5
			or absf(rel_open.z) > bounds_size.z * 0.5 + 1.5
			or rel_open.y > bounds_size.y * 0.5 + 2.0
		)
		if outside:
			if not _player.perks.is_empty():
				_player.clear_perks()
			_engaged = false


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _is_open:
		_open_fx_t += delta
		if _open_beacon_mat != null:
			var pulse := 0.12 + 0.07 * sin(_open_fx_t * 3.4)
			_open_beacon_mat.albedo_color = Color(0.86, 0.90, 0.88, pulse)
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
		_strip_mat.emission_energy_multiplier = lerpf(1.6, 3.8, _gate_prox_smooth)


func check_arena_cleared(changed_arena_id: String) -> void:
	if changed_arena_id == arena_id:
		_refresh_status(true)


func reset_barrier() -> void:
	_is_open = false
	_engaged = false
	_open_fx_t = 0.0
	_gate_prox_smooth = 0.0
	collision_layer = 1
	_set_cage_active(false)
	_set_exit_curtain_active(true)
	if _strip_mat != null:
		_strip_mat.albedo_color = Color(0.68, 0.16, 0.18)
		_strip_mat.emission = Color(0.78, 0.16, 0.18)
		_strip_mat.emission_energy_multiplier = 2.4
	if _locked_gate != null:
		_locked_gate.visible = false
	if _locked_gate_mat != null:
		_locked_gate_mat.set_shader_parameter(&"proximity", 0.0)
	if _open_beacon != null:
		_open_beacon.visible = false
	if _open_arch != null:
		_open_arch.visible = false
	# Defer so WaveArena.reset_trigger() and KineticEnemy.reset_enemy() finish before checking!
	call_deferred(&"_refresh_status", false)


func _lock_arena_perks() -> void:
	if bounds_size.x <= 1.0 or bounds_size.y <= 1.0 or bounds_size.z <= 1.0:
		return
	var hx := bounds_size.x * 0.5 + 8.0
	var hy := bounds_size.y * 0.5 + 12.0
	var hz := bounds_size.z * 0.5 + 12.0
	for n in get_tree().get_nodes_in_group(&"perk_pickups"):
		var pk := n as PerkPickup
		if pk == null or not is_instance_valid(pk):
			continue
		var rel := pk.global_position - bounds_center
		if absf(rel.x) <= hx and absf(rel.y) <= hy and absf(rel.z) <= hz:
			pk.set_arena_locked_out(true)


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
		_set_cage_active(false)
		_set_exit_curtain_active(false)
		if _strip_mat != null:
			_strip_mat.albedo_color = Color(0.86, 0.90, 0.88)
			_strip_mat.emission = Color(0.86, 0.90, 0.88)
			_strip_mat.emission_energy_multiplier = 2.4
		if _locked_gate != null:
			_locked_gate.visible = false
		if _locked_gate_mat != null:
			_locked_gate_mat.set_shader_parameter(&"proximity", 0.0)
		if _open_beacon != null:
			_open_beacon.visible = true
		if _open_arch != null:
			_open_arch.visible = true
		if allow_open_feedback:
			_lock_arena_perks()
			var p := get_tree().root.find_child("Player", true, false) as PlayerController
			if p != null:
				if not p.perks.is_empty():
					p.clear_perks()
				p.on_arena_cleared(global_position + Vector3(0.0, barrier_size.y * 0.5, 0.0))
